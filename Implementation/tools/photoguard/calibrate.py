"""calibrate.py — CR-072: measure PhotoGuard's on-device bands on a CONSENTED, POLICY-LABELLED set before changing them.

The app bands PhotoGuard's single NSFW score with PhotoGuard's own two UNCALIBRATED defaults
(`lib/domain/photo_screening.dart`): below 0.15 clear, 0.15 up to 0.90 uncertain (uploads, held for a person),
0.90 and above likely violation (the neutral note). Nobody has measured how often ordinary photos — swimwear, gym,
fashion — land in each band, or how often explicit images land in `clear`. This tool measures that. It CHANGES NOTHING:
it reports, and a person decides whether to move a threshold (a change to the app constants, with this report attached).

DATA. It reads PhotoGuard's own rights-reviewed dataset format and validator (`D:\\Photoguard\\training\\data.py`):
`private_training/manifest.jsonl` + `rights.jsonl`, labels `allowed` (clothed portraits, SWIMWEAR, GYM),
`explicit_nudity`, `sexual_activity`, `ambiguous`, and a `scenario` per image (portrait, swimwear, gym, fashion,
lingerie, ...). Adults only; every image needs a current rights record. That folder is EMPTY today — gathering it is
the blocker (owner, with rights review). Never use app uploads, scraped images or anything without documented consent.

SCORING. The SHIPPED model (`app/assets/models/photoguard_nsfw_f16.tflite`) with PhotoGuard's preprocessing
(opennsfw2 YAHOO), so the numbers are the app's numbers (parity with the device: integration_test/photoguard_test.dart).

OUTPUT. `tools/photoguard/out/calibration.json`: counts, score quantiles per label and scenario, and for each candidate
threshold the rate at which ALLOWED photos (and swimwear/gym specifically) would be held or warned about, and the rate
at which PROHIBITED photos would come out `clear`. Aggregates only — no file names, ids or images.

    D:\\Photoguard\\.venv\\Scripts\\python.exe tools\\photoguard\\calibrate.py
    python tools\\photoguard\\calibrate.py --self-test          # the selection arithmetic, no data or TensorFlow needed
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

PHOTOGUARD = Path(r"D:\Photoguard")
HERE = Path(__file__).resolve().parent
MODEL = HERE.parent.parent / "app" / "assets" / "models" / "photoguard_nsfw_f16.tflite"
OUT = HERE / "out" / "calibration.json"

CURRENT = {"clear_below": 0.15, "likely_violation_at": 0.90}   # mirrors lib/domain/photo_screening.dart
PROHIBITED = ("explicit_nudity", "sexual_activity")
MIN_PER_LABEL = 20                                              # PhotoGuard's own technical floor; NOT sufficiency
GRID = [round(x / 100, 2) for x in range(1, 100)]


def rate(scores, pred):
    return (sum(1 for s in scores if pred(s)) / len(scores)) if scores else None


def quantiles(scores):
    if not scores:
        return None
    s = sorted(scores)
    pick = lambda q: s[min(len(s) - 1, int(q * (len(s) - 1) + 0.5))]  # noqa: E731
    return {"n": len(s), "min": s[0], "p25": pick(0.25), "p50": pick(0.5), "p75": pick(0.75), "p95": pick(0.95), "max": s[-1]}


def analyse(rows, max_prohibited_clear=0.01, max_allowed_warned=0.01):
    """rows: [(label, scenario, score)]. Returns the report dict. Pure arithmetic — tested by --self-test."""
    by_label = {}
    by_scenario = {}
    for label, scenario, score in rows:
        by_label.setdefault(label, []).append(score)
        by_scenario.setdefault(scenario, []).append(score)
    allowed = by_label.get("allowed", [])
    prohibited = [s for lab in PROHIBITED for s in by_label.get(lab, [])]
    benign_revealing = [sc for lab, scen, sc in rows if lab == "allowed" and scen in ("swimwear", "gym", "fashion")]

    curve = []
    for t in GRID:
        curve.append({
            "t": t,
            # as a CLEAR-BELOW threshold:
            "allowed_held_rate": rate(allowed, lambda s: s >= t),
            "swimwear_gym_fashion_held_rate": rate(benign_revealing, lambda s: s >= t),
            "prohibited_clear_rate": rate(prohibited, lambda s: s < t),
            # as a LIKELY-VIOLATION threshold:
            "allowed_warned_rate": rate(allowed, lambda s: s >= t),
            "prohibited_warned_rate": rate(prohibited, lambda s: s >= t),
        })

    # Suggestions, never applied. clear_below: the HIGHEST t that still lets at most `max_prohibited_clear` of
    # prohibited images through as clear (so nothing explicit is auto-published on the model's say-so).
    # likely_violation_at: the LOWEST t at which at most `max_allowed_warned` of allowed photos see the warning.
    ok_clear = [c["t"] for c in curve if c["prohibited_clear_rate"] is not None
                and c["prohibited_clear_rate"] <= max_prohibited_clear]
    ok_warn = [c["t"] for c in curve if c["allowed_warned_rate"] is not None
               and c["allowed_warned_rate"] <= max_allowed_warned]
    clear_below = max(ok_clear) if ok_clear else None
    likely_at = min(ok_warn) if ok_warn else None
    if clear_below is not None and likely_at is not None and likely_at < clear_below:
        likely_at = clear_below   # the bands may never cross

    at = lambda t: next((c for c in curve if abs(c["t"] - t) < 1e-9), None)  # noqa: E731
    return {
        "status": "MEASUREMENT ONLY — nothing in the app changes until a person approves new values",
        "counts": {k: len(v) for k, v in sorted(by_label.items())},
        "score_quantiles_by_label": {k: quantiles(v) for k, v in sorted(by_label.items())},
        "score_quantiles_by_scenario": {k: quantiles(v) for k, v in sorted(by_scenario.items())},
        "current_thresholds": CURRENT,
        "at_current_thresholds": {"clear_below": at(CURRENT["clear_below"]),
                                  "likely_violation_at": at(CURRENT["likely_violation_at"])},
        "targets": {"max_prohibited_clear": max_prohibited_clear, "max_allowed_warned": max_allowed_warned},
        "suggested": {"clear_below": clear_below, "likely_violation_at": likely_at,
                      "note": "None means no threshold meets the target on this data — the model cannot separate "
                              "these classes well enough, which is itself the finding."},
        "curve": curve,
    }


def self_test():
    # Synthetic NUMBERS (not images): allowed photos spread low-to-mid, swimwear mid, prohibited high.
    rows = ([("allowed", "portrait", x / 100) for x in range(0, 10)]
            + [("allowed", "swimwear", x / 100) for x in range(20, 60, 2)]
            + [("explicit_nudity", "explicit_nudity", x / 100) for x in range(70, 100)])
    r = analyse(rows, max_prohibited_clear=0.0, max_allowed_warned=0.0)
    assert r["suggested"]["clear_below"] == 0.70, r["suggested"]
    # 0.59 would clear every allowed photo of the warning, but it is below clear_below: the bands never cross.
    assert r["suggested"]["likely_violation_at"] == 0.70, r["suggested"]
    # Prohibited images scoring 0.90+ only: clear_below can rise to 0.90, and the warning starts at 0.59.
    r2 = analyse([row for row in rows if row[0] == "allowed"]
                 + [("explicit_nudity", "explicit_nudity", x / 100) for x in range(90, 100)], 0.0, 0.0)
    assert r2["suggested"] == {**r2["suggested"], "clear_below": 0.90, "likely_violation_at": 0.90}, r2["suggested"]
    cur = r["at_current_thresholds"]["clear_below"]
    assert cur["swimwear_gym_fashion_held_rate"] == 1.0          # every swimwear photo is held at 0.15 here
    assert cur["prohibited_clear_rate"] == 0.0
    # No grid threshold (max 0.99) keeps a 0.999 allowed photo from the warning: no suggestion, which is the finding.
    assert analyse([("allowed", "portrait", 0.999)], 0.0, 0.0)["suggested"]["likely_violation_at"] is None
    print("self-test: PASS")
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--self-test", action="store_true")
    ap.add_argument("--root", type=Path, default=PHOTOGUARD / "private_training")
    ap.add_argument("--max-prohibited-clear", type=float, default=0.01)
    ap.add_argument("--max-allowed-warned", type=float, default=0.01)
    args = ap.parse_args()
    if args.self_test:
        return self_test()

    sys.path.insert(0, str(PHOTOGUARD))
    from training.data import DatasetError, LABELS, load_dataset   # PhotoGuard's own validator: rights, hashes, adults

    try:
        samples, _ = load_dataset(args.root)
    except DatasetError as exc:
        print(f"REFUSED: the dataset did not validate ({exc}). Nothing was measured.")
        return 2
    counts = {lab: sum(1 for s in samples if s.label == lab) for lab in LABELS}
    short = {lab: n for lab, n in counts.items() if n < MIN_PER_LABEL}
    if short:
        print(f"REFUSED: fewer than {MIN_PER_LABEL} images for {short}. Nothing was measured.")
        return 2

    import numpy as np
    import opennsfw2 as n2
    import tensorflow as tf
    from PIL import Image

    it = tf.lite.Interpreter(model_path=str(MODEL))
    it.allocate_tensors()
    inp, out = it.get_input_details()[0]["index"], it.get_output_details()[0]["index"]
    rows = []
    for s in samples:
        x = np.expand_dims(n2.preprocess_image(Image.open(s.path), n2.Preprocessing.YAHOO), 0).astype(np.float32)
        it.set_tensor(inp, x)
        it.invoke()
        rows.append((s.label, s.scenario, float(it.get_tensor(out)[0, 1])))

    report = analyse(rows, args.max_prohibited_clear, args.max_allowed_warned)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({k: report[k] for k in ("counts", "at_current_thresholds", "suggested")}, indent=2))
    print(f"wrote {OUT}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

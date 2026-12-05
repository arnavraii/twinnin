"""fr_m11h_import.py — imports the product owner's FINAL fr-CA decision for the 109 M11-H strings (2026-11-26).

    python -I tests/l10n/fr_m11h_import.py <rows.json> [--apply]

<rows.json> is the `fr-CA review` sheet of Twinnin-frCA-M11H-FINAL-APPROVED-109.xlsx as a list of rows (header first):
surface, key_or_id, english, current_french, status, notes, reviewed_french, review_decision.

VALIDATES EVERYTHING BEFORE TOUCHING ANYTHING, and refuses on the first technical mismatch rather than guessing:
  * every key exists in its OWN resource — `app:` in app_en/app_fr.arb, `admin:` in admin/i18n.js (read through node,
    exactly as fr_review.py reads it); never matched by English;
  * the sheet's English is byte-identical to the shipped English;
  * the reviewed French keeps the English placeholders exactly (fr_review.placeholders);
  * an APPROVE row's reviewed French equals the current draft (an EDIT row is the owner's new text);
  * the intensity-level names stay English.
With --apply it writes the reviewed French into app_fr.arb and the fr block of admin/i18n.js, and records each of the
109 in l10n/fr-review/ledger.json as PRODUCT-OWNER EDITORIAL APPROVAL — never linguistic certification.
"""

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import fr_review as fr  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
LEDGER = ROOT / "l10n" / "fr-review" / "ledger.json"
LEVELS = {"comfortIcebreaker": "Icebreaker", "comfortRomantic": "Romantic", "comfortFlirty": "Flirty",
          "comfortChemistry": "Chemistry"}
NOTE = ("M11-H FINAL product-owner editorial decision, 2026-11-26 (Twinnin-frCA-M11H-FINAL-APPROVED-109.xlsx); "
        "editorial approval, not independent linguistic, legal or cultural certification")


def js_string(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    rows = json.load(open(sys.argv[1], encoding="utf-8"))
    apply = "--apply" in sys.argv
    header, body = rows[0], rows[1:]
    col = {h: i for i, h in enumerate(header)}
    for h in ("surface", "key_or_id", "english", "current_french", "reviewed_french", "review_decision"):
        assert h in col, "missing column " + h

    en = json.loads(fr.APP_EN.read_text(encoding="utf-8"))
    fr_arb = json.loads(fr.APP_FR.read_text(encoding="utf-8"))
    admin = {i["id"]: i for i in fr.admin_items()}

    problems, app_new, admin_new, decisions = [], {}, {}, {"APPROVE": 0, "EDIT": 0}
    seen = set()
    for r in body:
        surface, kid = r[col["surface"]], r[col["key_or_id"]]
        english, current = r[col["english"]], r[col["current_french"]]
        reviewed, decision = r[col["reviewed_french"]], r[col["review_decision"]]
        if kid in seen:
            problems.append("%s: duplicate row" % kid)
        seen.add(kid)
        if decision not in decisions:
            problems.append("%s: decision %r is neither APPROVE nor EDIT" % (kid, decision))
            continue
        decisions[decision] += 1
        if not reviewed or not reviewed.strip():
            problems.append("%s: empty reviewed_french" % kid)
            continue
        if surface == "app" and kid.startswith("app:"):
            k = kid[4:]
            if k not in en or k not in fr_arb:
                problems.append("%s: not a key in app_en/app_fr.arb" % kid)
                continue
            ship_en, ship_fr = en[k], fr_arb[k]
        elif surface == "admin" and kid.startswith("admin:"):
            if kid not in admin:
                problems.append("%s: not a key in admin/i18n.js" % kid)
                continue
            ship_en, ship_fr = admin[kid]["en"], admin[kid]["fr"]
        else:
            problems.append("%s: surface %r does not match its namespace" % (kid, surface))
            continue
        if english != ship_en:
            problems.append("%s: the sheet's English differs from the shipped English" % kid)
        if fr.placeholders(reviewed) != fr.placeholders(ship_en):
            problems.append("%s: placeholders %s != English %s" % (kid, sorted(fr.placeholders(reviewed)),
                                                                   sorted(fr.placeholders(ship_en))))
        if current != ship_fr:
            problems.append("%s: the sheet's current_french is not the shipped draft" % kid)
        if decision == "APPROVE" and reviewed != ship_fr:
            problems.append("%s: APPROVE but reviewed_french differs from the draft" % kid)
        if kid[4:] in LEVELS and reviewed != LEVELS[kid[4:]]:
            problems.append("%s: a level name must stay English" % kid)
        (app_new if surface == "app" else admin_new)[kid] = (ship_en, reviewed)

    counts = (len(body), len(app_new), len(admin_new), decisions["APPROVE"], decisions["EDIT"])
    print("rows %d · app %d · admin %d · APPROVE %d · EDIT %d" % counts)
    if problems:
        print("REFUSED — %d technical mismatch(es); nothing written:" % len(problems))
        for p in problems:
            print("  " + p)
        return 1
    if counts[:3] != (109, 94, 15):
        print("REFUSED — expected 109 rows (94 app + 15 admin)")
        return 1
    if not apply:
        print("validated — run with --apply to write")
        return 0

    # app_fr.arb (LF, as stored)
    for kid, (_, reviewed) in app_new.items():
        fr_arb[kid[4:]] = reviewed
    fr.APP_FR.write_bytes((json.dumps(fr_arb, ensure_ascii=False, indent=2) + "\n").encode("utf-8"))

    # admin/i18n.js — inside the fr block only, one exact `key: "<draft>"` occurrence each
    js = fr.ADMIN.read_text(encoding="utf-8")
    cut = js.index("  fr: {")
    head, frblock = js[:cut], js[cut:]
    for kid, (_, reviewed) in admin_new.items():
        k = kid[6:]
        old = "%s: %s" % (k, js_string(admin[kid]["fr"]))
        if frblock.count(old) != 1:
            print("REFUSED at write — %s occurs %d times in the fr block" % (kid, frblock.count(old)))
            return 1
        frblock = frblock.replace(old, "%s: %s" % (k, js_string(reviewed)))
    fr.ADMIN.write_bytes((head + frblock).encode("utf-8"))

    # ledger
    raw = LEDGER.read_bytes()
    led = json.loads(raw.decode("utf-8"))
    for kid, (ship_en, reviewed) in {**app_new, **admin_new}.items():
        led["entries"][kid] = {"reviewer": "product-owner-editorial", "reviewed_on": "2026-11-26",
                               "sha": fr.sha(ship_en, reviewed), "approval": "product_owner_editorial",
                               "note": NOTE}
    nl = b"\r\n" if b"\r\n" in raw else b"\n"
    out = json.dumps(led, ensure_ascii=False, indent=2).encode("utf-8")
    if nl == b"\r\n":
        out = out.replace(b"\n", b"\r\n")
    LEDGER.write_bytes(out + (nl if raw.endswith(nl) else b""))

    # read back: every one of the 109 must now be exactly the reviewed text, and reviewed in the ledger
    en2 = json.loads(fr.APP_FR.read_text(encoding="utf-8"))
    admin2 = {i["id"]: i for i in fr.admin_items()}
    bad = [k for k, (_, t) in app_new.items() if en2[k[4:]] != t]
    bad += [k for k, (_, t) in admin_new.items() if admin2[k]["fr"] != t]
    print("applied: app %d · admin %d · ledger entries %d · read-back mismatches %d"
          % (len(app_new), len(admin_new), len(app_new) + len(admin_new), len(bad)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())

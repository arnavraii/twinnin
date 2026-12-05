"""export_tflite.py — CR-068 (on-device PhotoGuard, product owner 2026-12-01).

Converts PhotoGuard's EXISTING moderation model (OpenNSFW2 = Yahoo open_nsfw, ResNet-50 1by2) to TensorFlow Lite for
the Flutter app. No new model is selected or trained: the weights are PhotoGuard's pinned
`model_artifacts/open_nsfw_weights.h5` (SHA-256 checked against PhotoGuard's own registry before use).

Run with PhotoGuard's virtual environment (it holds TensorFlow 2.19 and opennsfw2):

    D:\\Photoguard\\.venv\\Scripts\\python.exe tools\\photoguard\\export_tflite.py

Writes:
  * app/assets/models/photoguard_nsfw_f16.tflite     the shipped model (float16 weights, float32 compute)
  * tools/photoguard/out/                            the float32 and dynamic-range-int8 variants (comparison only)
  * app/integration_test/photoguard_fixtures.dart    benign fixture images + the Keras reference scores, so the
                                                     emulator run checks the Dart preprocessing + TFLite end to end
  * tools/photoguard/out/report.json                 sizes and parity (Keras vs each TFLite variant)

The fixtures are SAFE images only: deterministic synthetic patterns and NASA's public-domain astronaut portrait
(scikit-image `data.astronaut`). No explicit image is generated, stored or committed.
"""

import base64
import hashlib
import io
import json
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image

PHOTOGUARD = Path(r"D:\Photoguard")
HERE = Path(__file__).resolve().parent
APP = HERE.parent.parent / "app"
OUT = HERE / "out"


def weights_path() -> Path:
    registry = json.loads((PHOTOGUARD / "config" / "models.json").read_text(encoding="utf-8"))["opennsfw2"]
    path = PHOTOGUARD / "model_artifacts" / registry["filename"]
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    if digest != registry["sha256"]:
        sys.exit("weights do not match PhotoGuard's pinned SHA-256 — refusing to convert")
    return path


def fixtures() -> dict:
    """Benign JPEG fixtures (bytes), deterministic."""
    out = {}
    from skimage import data  # public-domain NASA portrait shipped with scikit-image

    astro = Image.fromarray(data.astronaut()).resize((320, 320), Image.BILINEAR)
    for name, img in {
        "astronaut": astro,
        "gradient": Image.fromarray(np.dstack([*np.meshgrid(np.arange(300) % 256, np.arange(300) % 256),
                                               np.full((300, 300), 90)]).astype(np.uint8)),
        "checker": Image.fromarray(((np.indices((240, 360)).sum(0) // 24 % 2) * 255).astype(np.uint8)).convert("RGB"),
        "landscape": Image.fromarray(np.dstack([np.linspace(40, 200, 400)[None, :].repeat(260, 0),
                                                np.linspace(120, 220, 260)[:, None].repeat(400, 1),
                                                np.full((260, 400), 160.0)]).astype(np.uint8)),
    }.items():
        buf = io.BytesIO()
        img.save(buf, format="JPEG", quality=90)
        out[name] = buf.getvalue()
    return out


def main() -> int:
    import opennsfw2 as n2
    import tensorflow as tf

    OUT.mkdir(parents=True, exist_ok=True)
    (APP / "assets" / "models").mkdir(parents=True, exist_ok=True)
    model = n2.make_open_nsfw_model(weights_path=str(weights_path()))

    variants = {}
    for name, opts in {
        "f32": [],
        "f16": [tf.lite.Optimize.DEFAULT, "f16"],
        "int8_dynamic": [tf.lite.Optimize.DEFAULT],
    }.items():
        conv = tf.lite.TFLiteConverter.from_keras_model(model)
        if opts:
            conv.optimizations = [opts[0]]
            if len(opts) > 1:
                conv.target_spec.supported_types = [tf.float16]
        blob = conv.convert()
        variants[name] = blob
        (OUT / f"photoguard_nsfw_{name}.tflite").write_bytes(blob)
    (APP / "assets" / "models" / "photoguard_nsfw_f16.tflite").write_bytes(variants["f16"])

    fx = fixtures()
    report = {"sizes_bytes": {k: len(v) for k, v in variants.items()},
              "h5_bytes": weights_path().stat().st_size, "fixtures": {}}
    for fname, jpeg in fx.items():
        x = np.expand_dims(n2.preprocess_image(Image.open(io.BytesIO(jpeg)), n2.Preprocessing.YAHOO), 0)
        t0 = time.perf_counter()
        keras = float(model.predict(x, verbose=0)[0, 1])
        row = {"keras": keras, "keras_ms_host": round((time.perf_counter() - t0) * 1000, 1)}
        for vname, blob in variants.items():
            it = tf.lite.Interpreter(model_content=blob)
            it.allocate_tensors()
            it.set_tensor(it.get_input_details()[0]["index"], x.astype(np.float32))
            it.invoke()
            row[vname] = float(it.get_tensor(it.get_output_details()[0]["index"])[0, 1])
        report["fixtures"][fname] = row
    io_details = tf.lite.Interpreter(model_content=variants["f16"])
    io_details.allocate_tensors()
    report["input"] = [list(map(int, d["shape"])) for d in io_details.get_input_details()]
    report["output"] = [list(map(int, d["shape"])) for d in io_details.get_output_details()]
    (OUT / "report.json").write_text(json.dumps(report, indent=2), encoding="utf-8")

    lines = [
        "// GENERATED by tools/photoguard/export_tflite.py — do not edit (CR-068).",
        "// Benign fixtures only (synthetic patterns; NASA's public-domain astronaut portrait) and the scores PhotoGuard's",
        "// Keras model gives them on the host. The emulator run compares the app's own preprocessing + TFLite to these.",
        "",
        "const photoguardFixtures = <String, ({String jpegBase64, double keras})>{",
    ]
    for fname, jpeg in fx.items():
        lines.append(f"  '{fname}': (jpegBase64: '{base64.b64encode(jpeg).decode()}', "
                     f"keras: {report['fixtures'][fname]['keras']!r}),")
    lines.append("};")
    (APP / "integration_test" / "photoguard_fixtures.dart").parent.mkdir(exist_ok=True)
    (APP / "integration_test" / "photoguard_fixtures.dart").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(json.dumps(report, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

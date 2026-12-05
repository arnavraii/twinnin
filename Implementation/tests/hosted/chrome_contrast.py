"""Measure the game chrome's contrast against whatever the renderer painted.

Rule 26 and M2 §1.7: text over media sits on a scrim, and the token pairings are
only guaranteed against the ground tokens. Once a renderer paints a world behind
the chrome, the contrast is whatever the art happens to give -- which is not a
guarantee, and for the back and safety controls it was measured at 1.49:1.

The background is sampled from strips IMMEDIATELY BESIDE each control, never
inside it, so no antialiased glyph pixel can be counted as the background and
flatter the result.

    python -I chrome_contrast.py <dir-of-pngs>
"""

import glob
import os
import sys

from PIL import Image

INK = (0xB3, 0xAC, 0xA4)  # Inks.mid, dark — the chrome glyph and title colour

# Device coordinates on a 1080x2400 screen, from the device's own semantics
# tree: back [53,105][179,231], safety [901,105][1028,231], title centred.
BESIDE = {
    "back": (185, 105, 265, 231),
    "title": (700, 105, 780, 231),
    "safety": (815, 105, 895, 231),
}

# WCAG 1.4.11 for the two glyphs as non-text UI components; 1.4.3 for the round
# title, which is TypeScale.caption and therefore small text.
FLOOR = {"back": 3.0, "title": 4.5, "safety": 3.0}
TARGET = 4.5  # held for all three, for margin


def _lum(c):
    def f(v):
        v /= 255.0
        return v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4

    return 0.2126 * f(c[0]) + 0.7152 * f(c[1]) + 0.0722 * f(c[2])


def _ratio(a, b):
    la, lb = _lum(a), _lum(b)
    hi, lo = max(la, lb), min(la, lb)
    return (hi + 0.05) / (lo + 0.05)


def main(directory):
    rows = []
    for path in sorted(glob.glob(os.path.join(directory, "*.png"))):
        im = Image.open(path).convert("RGB")
        w, h = im.size
        out = {}
        for name, (x0, y0, x1, y1) in BESIDE.items():
            crop = im.crop((int(w * x0 / 1080), int(h * y0 / 2400),
                            int(w * x1 / 1080), int(h * y1 / 2400)))
            brightest = max(crop.getdata(), key=_lum)
            out[name] = (brightest, _ratio(INK, brightest))
        rows.append((os.path.basename(path), out))

    width = max(len(r[0]) for r in rows) + 2
    print(f"{'capture':{width}s}" + "".join(f"{n:>12s}" for n in BESIDE))
    for name, out in rows:
        print(f"{name:{width}s}" + "".join(f"{out[n][1]:9.2f}:1" for n in BESIDE))

    print()
    failed = False
    for n in BESIDE:
        worst = min(rows, key=lambda r: r[1][n][1])
        ratio = worst[1][n][1]
        verdict = "PASS" if ratio >= TARGET else (
            "floor only" if ratio >= FLOOR[n] else "FAIL")
        failed |= ratio < FLOOR[n]
        print(f"min {n:7s} {ratio:5.2f}:1  bg={str(worst[1][n][0]):>18s}  "
              f"{worst[0]:34s} floor {FLOOR[n]} -> {verdict}")

    below = [(r[0], n, r[1][n][1]) for r in rows for n in BESIDE
             if r[1][n][1] < TARGET]
    print(f"\n{len(below)} of {len(rows) * 3} below the {TARGET}:1 target")
    for b in below:
        print(f"    {b[0]:34s} {b[1]:7s} {b[2]:.2f}:1")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1] if len(sys.argv) > 1
                          else "hosted-evidence/m7-wyr-final"))

#!/usr/bin/env python3
"""silhouette_pair.py — silhouette captures side by side, or nothing.

    python -I silhouette_pair.py <a.png> <b.png> [<c.png> ...] <out.png>

The four-axis test's first half (M2 §2.6) is a comparison: with text removed and
in monochrome, can each game be told from the others by composition alone? A
comparison is only worth filing if both halves really are silhouette captures,
so this REFUSES an input that carries colour — a frame from the standard build
placed beside a silhouette would look like a pass and prove nothing.

No pixel is altered: the two frames are scaled together and placed on one
canvas with a gap between them. Nothing is desaturated here.
"""

import sys

from PIL import Image, ImageChops


def monochrome(image: Image.Image) -> bool:
    r, g, b = image.convert("RGB").split()
    spread = max(
        ImageChops.difference(r, g).getextrema()[1],
        ImageChops.difference(g, b).getextrema()[1],
    )
    # A greyscale filter composited by the GPU can land a level or two apart.
    return spread <= 3


def main() -> int:
    *in_paths, out_path = sys.argv[1:]
    if len(in_paths) < 2:
        print("REFUSED: a comparison needs at least two captures", file=sys.stderr)
        return 1

    images = []
    for path in in_paths:
        image = Image.open(path)
        if not monochrome(image):
            print(f"REFUSED: {path} is not a monochrome capture", file=sys.stderr)
            return 1
        images.append(image)

    height = min(image.height for image in images)
    images = [
        image.resize((image.width * height // image.height, height))
        for image in images
    ]
    gap = 48
    width = sum(image.width for image in images) + gap * (len(images) - 1)
    canvas = Image.new("RGB", (width, height), (255, 255, 255))
    x = 0
    for image in images:
        canvas.paste(image.convert("RGB"), (x, 0))
        x += image.width + gap
    canvas.save(out_path)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

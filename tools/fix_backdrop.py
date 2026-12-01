#!/usr/bin/env python3
"""Fix a Gemini room picture where two rounds of edits did not (D248: no more
than two rounds, the rest is code). The same steps go over the lit and the
dark picture, so they stay pixel for pixel alike.

    python3 tools/fix_backdrop.py level_04 IN.jpg OUT.jpg

Coordinates are in cells of the picture before `rect` (30.22 x 17 cells over
the whole picture), measured by brightness columns on the lit picture.
"""
import random
import sys

from PIL import Image, ImageFilter


def cells(img: Image.Image) -> tuple:
    return img.width / 30.22, img.height / 17.0


def shift_down(img: Image.Image, x0: float, x1: float, y0: float, y1: float, by: float) -> None:
    """Moves the band [y0, y1] of columns [x0, x1] down by `by` cells."""
    cx, cy = cells(img)
    box = (round(x0 * cx), round(y0 * cy), round(x1 * cx), round(y1 * cy))
    band = img.crop(box)
    img.paste(band, (box[0], box[1] + round(by * cy)))


def haze_fill(img: Image.Image, edge: list, x1: float, y0: float, rim: float, seed: int) -> None:
    """Replaces everything right of a rough cut line, up to x `x1`, by the
    pit's plain haze: each row takes the mean colour of the picture just right
    of `x1` on that row, with a little grain, and fades into the picture over
    the last cell before `x1`. `edge`: [(y_from, x)] — the cut's x from that y
    down. A darker rim of `rim` cells left of the cut gives the cut face some
    depth."""
    cx, cy = cells(img)
    w, h = img.size
    rng = random.Random(seed)
    src = img.copy()
    fill = Image.new("RGB", (w, h))
    mask = Image.new("L", (w, h), 0)
    shade = Image.new("L", (w, h), 0)
    sx0, sx1 = round(x1 * cx), round((x1 + 4.0) * cx)
    fade = cx
    jag = 0.0
    for py in range(round(y0 * cy), h):
        y = py / cy
        cut = [x for (yy, x) in edge if y >= yy][-1]
        jag = max(-0.12, min(0.12, jag + rng.uniform(-0.02, 0.02)))
        px = round((cut + jag) * cx)
        row = [src.getpixel((qx, py)) for qx in range(sx0, sx1, 3)]
        mean = tuple(sum(c[i] for c in row) / len(row) for i in range(3))
        for qx in range(px, sx0):
            g = rng.uniform(-3, 3)
            fill.putpixel((qx, py), tuple(max(0, round(m + g)) for m in mean))
            mask.putpixel((qx, py), round(255 * min(1.0, (sx0 - qx) / fade)))
        for qx in range(max(0, px - round(rim * cx)), px):
            shade.putpixel((qx, py), round(150 * (qx - (px - rim * cx)) / (rim * cx)))
    fill = fill.filter(ImageFilter.GaussianBlur(14))
    mask = mask.filter(ImageFilter.GaussianBlur(1.5))
    shade = shade.filter(ImageFilter.GaussianBlur(2))
    img.paste(Image.new("RGB", (w, h), (8, 6, 5)), (0, 0), shade)
    img.paste(fill, (0, 0), mask)


def level_04(img: Image.Image) -> None:
    # The corridor's ceiling (soffit at 4.25) comes down to just above the
    # entrance doorway (4.85): the block's bricks move down, the gap above is
    # the same brick.
    shift_down(img, 0.0, 11.1, 0.0, 4.25, 0.6)
    # The station floor, the tunnel and the rubble under them end at x 7 (the
    # tunnel's mouth, column 7 is the pit); the rubble over the tunnel's mouth
    # ends at x 7.3 above the floor. Right of the cut: the pit's haze up to 12,
    # where the painted pit goes on.
    haze_fill(img, [(8.1, 7.3), (12.6, 7.0)], 12.0, 8.1, 0.18, 4)


FIXES = {"level_04": level_04}


def main() -> None:
    if len(sys.argv) != 4 or sys.argv[1] not in FIXES:
        sys.exit(__doc__)
    img = Image.open(sys.argv[2]).convert("RGB")
    FIXES[sys.argv[1]](img)
    img.save(sys.argv[3], quality=95)


if __name__ == "__main__":
    main()

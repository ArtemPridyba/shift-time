#!/usr/bin/env python3
"""Numbered layout schemes of the levels for the Gemini room prompts (D199).

The pattern is the scheme of level 01 (docs/art/level01_layout_clean.png,
prompt F-1 v2 in docs/art/gemini-kit.md): flat colour zones built from the
level's own data, so the picture Gemini paints over it lies on the collision.

    python3 tools/gemini_scheme.py level_03     # one level
    python3 tools/gemini_scheme.py all          # every level in ITEMS
    python3 tools/gemini_scheme.py level_03 --check docs/art/gemini/raw/g03_room_v1.jpg
    python3 tools/gemini_scheme.py level_09 --check raw/g09_room_v1.jpg
        -> build/backdrop/level_03_part1_check.jpg: the picture stretched over
           its rect with the lines and numbers of the scheme on top; a good
           picture has its floors on the cyan lines within half a cell

Writes into docs/art/gemini/:
    levelNN_scheme.png          the whole room with numbers (for people and the
                                prompt's list of numbers)
    levelNN_clean.png           one-screen level: the same without numbers
    levelNN_partK_scheme.png    a room wider than 16:9 is cut into screen-wide
    levelNN_partK_clean.png     parts with 2 cells of overlap; each part is one
                                Gemini picture
and prints the rect of every picture in cells, [x, y, w, h], the value for
`rect` of world.backdrop once the game lays the picture.

Colours: dark brown = the open hall, darker = the roof above `ceiling`,
grey = solid masonry, cyan lines = tops of floors (the walking surface),
green line = a flight or slope, magenta = an empty dark doorway, orange
outline = the game draws a moving thing here (paint only the back wall),
blue outline = water (the game draws it; paint a dry basin), yellow dot =
a lamp bulb (paint only its cone), white circle = a number of the prompt,
white outline = a still thing the picture paints (crates and the like).

Geometry comes from game/levels/<level>.tscn (tiles, Stairs*, Rails, Pipe)
and game/data/levels.json (ceiling, lamps). The numbered things are listed
in ITEMS below from the level cards (docs/levels/NN.md); after a level is
rebuilt, check them against its card and run the script again.
"""
import base64
import json
import math
import re
import struct
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs" / "art" / "gemini"
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
CELL = 64
OVERLAP = 2.0

HALL = (28, 22, 20)
ROOF = (40, 34, 32)
SOLID = (95, 90, 88)
CYAN = (0, 255, 255)
GREEN = (80, 255, 80)
MAGENTA = (255, 0, 220)
ORANGE = (255, 140, 0)
BLUE = (60, 140, 255)
LAMP = (255, 210, 120)

# Numbered things per level, in cells. Kinds:
#   open  [x, y, w, h]   an empty dark doorway
#   leave [x, y, w, h]   the game draws a moving or used thing here
#   water [x, y, w, h]   a water volume (the game draws the water)
#   solid [x, y, w, h]   solid made by a node, not by tiles (drawn grey)
#   note  [x, y]         only a number on the scheme
#   rails / pipe         a polyline of the scene's Rails or Pipe node
#   line  [[x, y], ...]  a polyline in cells (a path the game draws)
#   path  [[x, y], ...]  the same without a number (pipes the game draws)
#   box   [x, y, w, h]   like leave, without a number
#   paint [x, y, w, h]   a still thing the picture paints (white outline)
# A third element [x, y] in cells puts the number there instead.
ITEMS = {
    # Level 03 «Thread», card v4 (D236): the lift rope's cleat on the entrance
    # floor, one burner below, the detector with its switch on the mezzanine.
    "level_03": [
        ("open", [1, 11, 1, 2]),                 # 1 entrance
        ("leave", [3.7, 5.2, 1.6, 1.6]),         # 2 winch drum
        ("path", [[4.5, 6], [11.25, 2.6], [14.83, 13]]),   # its chain over the pulley to the ramp's end
        ("leave", [9, 12.65, 5.85, 0.35]),       # 3 the ramp lying as a bridge
        ("box", [8.8, 7.15, 0.4, 5.85]),         # the ramp standing up
        ("note", [11.5, 15.2]),                  # 4 the pit, open to the bottom
        ("leave", [7.7, 11.6, 0.6, 1.4]),        # 5 the lift rope's yellow cleat
        ("path", [[8, 11.8], [9, 12.95], [10.25, 13.77], [11.5, 14.05], [12.75, 13.77],
                  [14, 12.95], [15.25, 12.95]]),  # the lift rope sagging across the pit
        ("leave", [15, 2.4, 2, 10.6]),           # 6 the lift, its cables and counterweight
        ("leave", [19.0, 11.2, 1.0, 1.8]),       # 7 the gas burner with the torch
        ("solid", [17, 10, 8, 0.375]),           # 8 the steel mezzanine
        ("paint", [19.2, 8.95, 1.7, 1.05]),      # 9 crates on a pallet, the no-fire sign
        ("leave", [18.5, 4.0, 5.5, 0.9]),        # 10 fire detector and sprinkler pipe
        ("box", [23.7, 2, 0.35, 2.7]),           # the sprinkler riser into the roof
        ("leave", [21.25, 8.6, 0.5, 1.4]),       # 11 the cage rope's yellow cleat
        ("path", [[21.5, 9.9], [24.95, 9.9], [25.2, 10.15], [25.2, 12.9]]),  # the cage rope
        ("paint", [22.2, 8.95, 1.4, 1.05]),      # 12 crates on a pallet
        ("leave", [24.0, 9.0, 0.7, 1.0]),        # 13 the yellow switch of the detector
        ("leave", [25, 2.4, 2, 10.9]),           # 14 the cage, its cables and counterweight
        ("open", [27.1, 4.8, 1.75, 2.2], [27.98, 5.9]),  # 15 exit door on the gallery
    ],
    # level 04 «Plates», card D219 with the cart of D237/D240 (Boris, 30.11).
    # The rods from the plates to the switches are drawn by the code ("path").
    "level_04": [
        ("open", [1, 5, 1, 2]),                  # 1 entrance
        ("leave", [2.3, 5.05, 3.9, 1.0]),        # 2 the stencil the game writes on the wall
        ("leave", [7, 6.8, 3, 0.25]),            # 3 plate A
        ("leave", [11, 5, 0.5, 2]),              # 4 shutter A (goes up into the block)
        ("leave", [12.95, 3.15, 1.1, 1.1]),      # 5 the factory clock
        ("leave", [16, 6.8, 3, 0.25]),           # 6 plate 2 over switch 2
        ("leave", [20, 6.8, 3, 0.25]),           # 7 plate 1 over switch 1
        ("leave", [25.4, 4.5, 0.5, 2.5]),        # 8 the barrier at the end of the walkway
        ("leave", [26.45, 8.85, 1.5, 0.9], [26.0, 10.4]),  # 9 the minecart parked in the shaft
        ("box", [27.35, 8.1, 0.65, 0.2]),        # its folding step on the shaft wall
        ("leave", [7, 8.0, 20.2, 0.3], [9.0, 8.9]),  # 10 the hoist's beam under the walkway
        ("rails", None),                         # 11 rails on trestles, switches 1-3, stops
        ("leave", [8, 14.8, 3, 0.25]),           # 12 plate B at the end of dead end 3
        ("path", [[17.5, 7.05], [17.5, 13]]),    # rod plate 2 -> switch 2
        ("path", [[21.5, 7.05], [21.5, 13]]),    # rod plate 1 -> switch 1
        ("path", [[9.5, 14.8], [9.5, 13.1], [14, 12.7]]),  # rod plate B -> switch 3
        ("note", [4.5, 10.3]),                   # 13 the tunnel and the station
        ("open", [1.1, 11, 1.8, 2]),             # 14 exit
        ("note", [17, 16.2]),                    # 15 the pit, open to the bottom
    ],
    # Level 05 on one screen (Artem, PR #121, D215).
    # Level 02 «Dive», scene level_09 (D225, D229, D232; card docs/levels/02.md).
    # Pipes of the two pumps are drawn by the code (flow marks, arrows): "path"
    # lines are orange like "line" but get no number.
    "level_09": [
        ("open", [1, 6, 1, 2]),                  # 1 entrance
        ("water", [4, 8, 7, 3]),                 # 2 tank R
        ("leave", [5.0, 10.1, 1.0, 0.9]),        # 3 valve V1 on R's bottom
        ("note", [9.7, 9.4]),                    # 4 the steps inside R
        ("leave", [5.1, 12.5, 1.0, 1.0]),        # 5 pump P1 (to the drain or to M)
        ("leave", [11.1, 7.1, 0.8, 0.9]),        # 6 lever V2 on the walkway
        ("leave", [12.0, 13.25, 1.0, 1.0]),      # 7 pump P2 (M to T)
        ("water", [14, 8, 7, 3]),                # 8 tank M
        ("leave", [15.5, 10.6, 4, 0.4]),         # 9 float FM (the bridge)
        ("note", [22, 7.4]),                     # 10 the ledge
        ("water", [23, 8, 3, 7]),                # 11 tank T
        ("leave", [23, 14.6, 3, 0.4]),           # 12 float F (the lift)
        ("open", [27.1, 4.8, 1.8, 2.2]),         # 13 exit door on the tower
        ("path", [[4.625, 11], [4.625, 13], [13.75, 13], [13.75, 8.23], [14.375, 8.23]]),
        ("path", [[5.625, 13], [5.625, 17]]),
        ("path", [[14.6, 11], [14.6, 13.75], [12.5, 13.75], [12.5, 15.5],
                  [21.875, 15.5], [21.875, 10.1], [23.3, 10.1]]),
    ],
    # Level 05 «Partner», scene level_12 (D244; parts from tools/level_12_layout.json).
    "level_12": [
        ("water", [1.2, 5, 2.2, 4]),             # 1 tank C
        ("leave", [8.3, 11.6, 3.6, 2.3]),        # 2 the crane cab with levers T, H and plate D2
        ("leave", [4.5, 14.2, 1.8, 0.8]),        # 3 cart G at the dead end
        ("leave", [12, 14.6, 4, 0.8]),           # 4 cradle UP over the crane shaft
        ("leave", [25, 14, 0.6, 1]),             # 5 lever U
        ("leave", [25.5, 7.9, 6.5, 3.2]),        # 6 the board of the hall
        ("leave", [31, 13, 0.8, 2]),             # 7 barrier B
        ("leave", [36, 14.7, 1.8, 0.3]),         # 8 plate D3
        ("leave", [39, 14.6, 4, 0.8]),           # 9 pan P over its shaft
        ("leave", [43, 2, 2, 1]),                # 10 the pulley on the shaft wall
        ("open", [49.4, 12.6, 1.4, 2.4]),        # 11 exit door E
        ("line", [[14, 15], [41, 15.3]]),        # 12 the rails of the hall
        ("line", [[2.3, 9], [2.3, 10], [21.3, 10], [21.3, 30.5], [18, 30.5]], [22.2, 20]),  # 13 the water riser
        ("water", [1, 30.6, 6, 1.4]),            # 14 sump A
        ("leave", [6.4, 29.4, 1.6, 1.6]),        # 15 pump M
        ("leave", [8.4, 27.5, 3.2, 3.5]),        # 16 furnace F
        ("leave", [12, 30.2, 4, 1.2]),           # 17 station DOWN with cart W2
        ("leave", [16.2, 30.2, 2.6, 0.8]),       # 18 plate D1, stop U and the joint
        ("leave", [16.9, 17, 1.2, 7]),           # 19 rope R and stone K
        ("leave", [25.5, 23.2, 6.5, 3.2]),       # 20 the board of the boiler room
        ("line", [[38, 30.2], [19, 30.9], [14, 31]]),  # 21 the rails of the boiler room
        ("leave", [33.4, 29.4, 1.8, 0.8]),       # 22 cart V
        ("leave", [37.8, 28.6, 0.4, 1.4]),       # 23 the torch
        ("leave", [43.3, 29.6, 0.6, 1.4]),       # 24 switch S
        ("leave", [45, 28.2, 4, 2.8]),           # 25 cage L, the heroine starts in it
    ],
}

def vec_list(text: str) -> list:
    nums = [float(n) for n in re.findall(r"-?\d+(?:\.\d+)?", text)]
    return list(zip(nums[0::2], nums[1::2]))


def read_level(level: str) -> dict:
    text = (ROOT / "game" / "levels" / f"{level}.tscn").read_text(encoding="utf-8")
    raw = base64.b64decode(re.search(r'tile_map_data = PackedByteArray\("([^"]+)"\)', text).group(1))
    cells = {struct.unpack("<hh", raw[i:i + 4]) for i in range(2, len(raw) - 11, 12)}
    stairs, rails, pipe = [], [], []
    for block in re.split(r"\n(?=\[node )", text):
        name = re.match(r'\[node name="([^"]+)"', block)
        if not name:
            continue
        name = name.group(1)
        if name.startswith("Stairs"):
            rect = re.search(r"cells = Rect2i\((\d+), (\d+), (\d+), (\d+)\)", block)
            down_right = "descends_right = false" not in block
            if rect:
                stairs.append((tuple(int(n) for n in rect.groups()), down_right))
        if name == "Rails":
            for pts in re.findall(r"PackedVector2Array\(([^)]*)\)", block):
                rails.append(vec_list(pts))
        if name == "Pipe":
            pts = re.search(r"points = PackedVector2Array\(([^)]*)\)", block)
            if pts:
                pipe.append(vec_list(pts.group(1)))
    levels = json.loads((ROOT / "game" / "data" / "levels.json").read_text(encoding="utf-8"))
    entry = next(e for e in levels if isinstance(e, dict) and e.get("id") == level)
    cols = max(x for x, _ in cells) + 1
    rows = max(y for _, y in cells) + 1
    return {"cells": cells, "stairs": stairs, "rails": rails, "pipe": pipe,
            "world": entry.get("world", {}), "cols": cols, "rows": rows}


def draw_room(level: str, lv: dict, numbers: bool, base: Image.Image = None) -> Image.Image:
    """The scheme, or with `base` only its lines over that picture (the check)."""
    cols, rows, world = lv["cols"], lv["rows"], lv["world"]
    ceiling = int(world.get("ceiling", 0))
    over = base is not None
    im = base.copy() if over else Image.new("RGB", (cols * CELL, rows * CELL), HALL)
    d = ImageDraw.Draw(im, "RGBA")
    if not over:
        d.rectangle([0, 0, cols * CELL, ceiling * CELL], fill=ROOF)
    cells = lv["cells"]
    for (x, y) in cells:
        if y >= ceiling and not over:
            d.rectangle([x * CELL, y * CELL, x * CELL + CELL - 1, y * CELL + CELL - 1], fill=SOLID)
    items = ITEMS.get(level, [])
    items = [it[:2] for it in items]
    labels = {n: it[2] for n, it in enumerate(
        [it for it in ITEMS.get(level, []) if it[0] not in ("path", "box")], 1) if len(it) > 2}
    for kind, geo in items:
        if kind == "solid" and not over:
            x, y, w, h = geo
            d.rectangle([x * CELL, y * CELL, (x + w) * CELL, (y + h) * CELL], fill=SOLID)
    for (x, y) in cells:
        if y > ceiling and (x, y - 1) not in cells:
            d.line([(x * CELL, y * CELL), (x * CELL + CELL, y * CELL)], fill=CYAN, width=6)
    for kind, geo in items:
        if kind == "solid":
            x, y, w, _ = geo
            d.line([(x * CELL, y * CELL), ((x + w) * CELL, y * CELL)], fill=CYAN, width=6)
    for (sx, sy, sw, sh), down_right in lv["stairs"]:
        x0, x1 = sx * CELL, (sx + sw) * CELL
        top, bottom = sy * CELL, (sy + sh) * CELL
        a, b = ((x0, top), (x1, bottom)) if down_right else ((x0, bottom), (x1, top))
        foot = (x0, bottom) if down_right else (x1, bottom)
        if not over:
            d.polygon([a, b, foot], fill=SOLID)
        d.line([a, b], fill=GREEN, width=8)
    for kind, geo in items:
        if kind in ("open", "leave", "water", "box", "paint"):
            x, y, w, h = geo
            box = [x * CELL, y * CELL, (x + w) * CELL, (y + h) * CELL]
            if kind == "open":
                d.rectangle(box, fill=None if over else (8, 6, 6), outline=MAGENTA, width=6)
            elif kind in ("leave", "box"):
                d.rectangle(box, outline=ORANGE, width=5)
            elif kind == "paint":
                d.rectangle(box, outline=(255, 255, 255), width=4)
            else:
                d.rectangle(box, fill=None if over else (60, 140, 255, 40), outline=BLUE, width=5)
        if kind in ("rails", "pipe"):
            for line in lv[kind]:
                d.line(line, fill=ORANGE, width=8)
        if kind in ("line", "path"):
            d.line([(x * CELL, y * CELL) for x, y in geo], fill=ORANGE, width=8)
    for lamp in world.get("lamps", []):
        top = float(lamp.get("ceiling", ceiling))
        cx, cy = float(lamp["x"]) * CELL, (top + float(lamp["drop"])) * CELL
        d.line([(cx, top * CELL), (cx, cy)], fill=LAMP, width=2)
        d.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=LAMP)
    if numbers:
        font = ImageFont.truetype(FONT, 30)
        numbered = [it for it in items if it[0] not in ("path", "box")]
        for n, (kind, geo) in enumerate(numbered, 1):
            if kind in ("rails", "pipe"):
                line = lv[kind][0] if lv[kind] else [(0, 0)]
                px, py = line[len(line) // 2]
                px, py = px, py - 40
            elif kind == "line":
                (ax, ay), (bx, by) = geo[0], geo[-1]
                px, py = (ax + bx) / 2 * CELL, (ay + by) / 2 * CELL - 40
            elif kind == "note":
                px, py = geo[0] * CELL, geo[1] * CELL
            elif kind == "solid":
                x, y, w, h = geo
                px, py = (x + w / 2) * CELL, (y + h) * CELL + 34
            else:
                x, y, w, h = geo
                px, py = (x + w / 2) * CELL, y * CELL - 30
                if py < 30:
                    py = (y + h / 2) * CELL
            if n in labels:
                px, py = labels[n][0] * CELL, labels[n][1] * CELL
            r = 24
            d.ellipse([px - r, py - r, px + r, py + r], fill=(255, 255, 255), outline=(0, 0, 0), width=3)
            d.text((px, py), str(n), font=font, fill=(0, 0, 0), anchor="mm")
    return im


def parts_of(cols: int, rows: int) -> list:
    """Rects in cells of 16:9 pictures that cover the room."""
    width = rows * 16 / 9
    if cols <= width + 0.01:
        width = max(cols, width)
        return [(0.0, 0.0, width, width * 9 / 16)]
    count = math.ceil((cols - OVERLAP) / (width - OVERLAP))
    step = (cols - width) / (count - 1)
    return [(round(i * step, 2), 0.0, round(width, 2), float(rows)) for i in range(count)]


def crop(room: Image.Image, rect: tuple) -> Image.Image:
    x, y, w, h = rect
    canvas = Image.new("RGB", (round(w * CELL), round(h * CELL)), SOLID)
    canvas.paste(room, (-round(x * CELL), -round(y * CELL)))
    return canvas.resize((1920, 1080), Image.LANCZOS)


def build(level: str) -> None:
    lv = read_level(level)
    short = level.replace("_", "")
    numbered, clean = draw_room(level, lv, True), draw_room(level, lv, False)
    parts = parts_of(lv["cols"], lv["rows"])
    OUT.mkdir(parents=True, exist_ok=True)
    whole = numbered.resize((1920, round(1920 * numbered.height / numbered.width)), Image.LANCZOS)
    whole.save(OUT / f"{short}_scheme.png")
    print(f"{level}: {lv['cols']}x{lv['rows']} cells -> {short}_scheme.png")
    if len(parts) == 1:
        crop(clean, parts[0]).save(OUT / f"{short}_clean.png")
        print(f"  {short}_clean.png  rect {list(parts[0])}")
        return
    for k, rect in enumerate(parts, 1):
        crop(numbered, rect).save(OUT / f"{short}_part{k}_scheme.png")
        crop(clean, rect).save(OUT / f"{short}_part{k}_clean.png")
        print(f"  {short}_part{k}_scheme.png / _clean.png  rect {list(rect)}")


def check(level: str, picture: str, part: int) -> None:
    """Stretch a Gemini picture over its rect and draw the geometry on it."""
    lv = read_level(level)
    rect = parts_of(lv["cols"], lv["rows"])[part - 1]
    x, y, w, h = rect
    room = Image.new("RGB", (lv["cols"] * CELL, lv["rows"] * CELL), SOLID)
    pic = Image.open(picture).convert("RGB").resize((round(w * CELL), round(h * CELL)), Image.LANCZOS)
    room.paste(pic, (round(x * CELL), round(y * CELL)))
    lined = draw_room(level, lv, True, base=room)
    lined = lined.crop((round(x * CELL), round(y * CELL), round((x + w) * CELL), round((y + h) * CELL)))
    out = ROOT / "build" / "backdrop" / f"{level}_part{part}_check.jpg"
    out.parent.mkdir(parents=True, exist_ok=True)
    lined.resize((1920, round(1920 * lined.height / lined.width)), Image.LANCZOS).save(out, quality=85)
    print(out)


def main() -> None:
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    if len(sys.argv) >= 4 and sys.argv[2] == "--check":
        part = int(sys.argv[5]) if len(sys.argv) >= 6 and sys.argv[4] == "--part" else 1
        check(sys.argv[1], sys.argv[3], part)
        return
    for level in (ITEMS if sys.argv[1] == "all" else [sys.argv[1]]):
        build(level)


if __name__ == "__main__":
    main()

"""Draws the scheme of level 10 «Partner» v3 «Пуск» (D244) from tools/level_12_layout.json:
python3 tools/scheme_level_12.py docs/levels/05_new.png"""
import json
import os
import sys
from PIL import Image, ImageDraw, ImageFont

LAYOUT = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "level_12_layout.json")))
MAP = LAYOUT["map"]
PARTS = LAYOUT["parts"]
C = 22
OX, OY = 30, 40
W_MAP, H_MAP = len(MAP[0]), len(MAP)
PANEL = 520
img = Image.new("RGB", (OX + W_MAP * C + PANEL, OY + H_MAP * C + 24), (24, 26, 30))
d = ImageDraw.Draw(img)
F = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
f10, f12 = (ImageFont.truetype(F, s) for s in (10, 12))
fb11, fb14, fb18 = (ImageFont.truetype(FB, s) for s in (11, 14, 18))

BRICK, AIR, GRID = (112, 62, 48), (20, 21, 26), (32, 34, 42)
YELLOW, STONE, WATER, WOOD = (240, 192, 50), (150, 142, 130), (44, 90, 140), (150, 100, 55)
TEXT, DIM, PIPE, CABLE, RAIL, EXIT = (220, 220, 220), (150, 150, 150), (90, 140, 190), (230, 180, 40), (190, 175, 150), (90, 200, 120)

# What each letter is drawn as: worked by her (yellow), water, wood, stone, the rest grey.
KIND = {
    "T": YELLOW, "H": YELLOW, "U": YELLOW, "D1": YELLOW, "D2": YELLOW, "D3": YELLOW, "S": YELLOW, "torch": YELLOW,
    "C": WATER, "A": WATER, "joint": PIPE, "M": PIPE, "cab": DIM,
    "B": WOOD, "R": WOOD, "F": (200, 90, 50), "K": STONE,
    "V": RAIL, "W2": RAIL, "G": RAIL, "UP": RAIL, "DOWN": RAIL, "P": RAIL, "L": RAIL, "stop_U": YELLOW,
    "E": EXIT,
}


def p(x, y):
    return (OX + x * C, OY + y * C)


def poly(points, color, width=2):
    d.line([p(x, y) for x, y in points], fill=color, width=width)


for y, row in enumerate(MAP):
    for x, ch in enumerate(row):
        fill = BRICK if ch == "#" else (EXIT if ch == "E" else AIR)
        d.rectangle([*p(x, y), *p(x + 1, y + 1)], fill=fill, outline=GRID)
for key, color in (("standpipe", PIPE), ("pipe_to_c", PIPE), ("cable", CABLE), ("rod_u", DIM)):
    poly(PARTS[key], color, 3 if key == "standpipe" else 2)
for points in PARTS["rails"].values():
    poly(points, RAIL, 3)
poly(PARTS["rope_r"]["points"], WOOD, 3)
# The cab hangs from the roof on two rods (D277); the gauge on the riser and
# where it bursts when C is overfilled (D278).
cx, cy, cw, ch = PARTS["hall"]["cab"]["rect"]
for rx in (cx + 0.2, cx + cw - 0.2):
    d.line([p(rx, PARTS["cab"]["hangers_to"]), p(rx, cy)], fill=DIM, width=1)
d.line([p(cx, cy + ch), p(cx + cw, cy + ch)], fill=TEXT, width=3)
gx, gy = PARTS["pressure"]["gauge"]
d.ellipse([p(gx - 0.35, gy - 0.35), p(gx + 0.35, gy + 0.35)], outline=(220, 70, 60), width=2)
d.text((p(gx + 0.45, gy - 0.3)), "манометр", font=f10, fill=DIM)
bx, by = PARTS["pressure"]["burst"]
d.line([p(bx - 0.4, by - 0.4), p(bx + 0.4, by + 0.4)], fill=(220, 70, 60), width=3)
d.line([p(bx - 0.4, by + 0.4), p(bx + 0.4, by - 0.4)], fill=(220, 70, 60), width=3)
d.text((p(bx + 0.5, by - 0.3)), "прорыв", font=f10, fill=DIM)
fx, fy, fw, fh = PARTS["flood"]["rect"]
d.rectangle([*p(fx, fy), *p(fx + fw, fy + fh)], outline=WATER, width=1)
for floor in ("hall", "boiler"):
    for key, part in PARTS[floor].items():
        if key.startswith("_"):
            continue
        x, y, w, h = part["rect"]
        color = KIND.get(key, DIM)
        d.rectangle([*p(x, y), *p(x + w, y + h)], outline=color, width=2)
        d.text((p(x, y)[0] + 1, p(x, y)[1] - 13), key, font=fb11, fill=color)
sx, sy = next((x, y) for y, row in enumerate(MAP) for x, ch in enumerate(row) if ch == "S")
d.ellipse([p(sx + 0.15, sy + 0.1), p(sx + 0.85, sy + 0.9)], fill=YELLOW)

d.text((OX, 12), "10 Partner v3 «Пуск» (D244) — scene level_12, 52 × 34 клетки", font=fb18, fill=TEXT)
d.text((OX + 4, OY + 2 * C + 2), "ВЕРХ — крановый зал", font=fb14, fill=DIM)
d.text((OX + 4, OY + 17 * C + 2), "НИЗ — котельная", font=fb14, fill=DIM)

x0, y = OX + W_MAP * C + 24, OY
NOTES = [
    ("Части", fb14),
    ("жёлтое — то, что она трогает: рычаги T H U S, плиты D1 D2 D3, факел", f12),
    ("синее — вода: сборник A, насос M, стояк и стык, бак C (только в него)", f12),
    ("красное — манометр на стояке и место прорыва: C полон,", f12),
    ("   насос качает — через 10 с труба лопается, низ топит", f12),
    ("cab — кабина у UP: T, H, D2 (пол на клетку выше зала)", f12),
    ("коричневое — дерево: верёвка R, барьер B; K — камень; F — печь", f12),
    ("рельсы — вагонетки V, W2, G; станции UP/DOWN, чаша P, клеть L", f12),
    ("жёлтая линия — кабель тока, серая — тяга U", f12),
    ("", f12),
    ("Шахты в перекрытии", fb14),
    ("крана 12–15, чаши 39–42, клети 45–48; другого пути", f12),
    ("между этажами нет; площадка двери — только клетью", f12),
    ("", f12),
    ("Решение (порядок в истории)", fb14),
    ("1. факел у клети", f12),
    ("2. Shift в прологе, τ ≤ 3: тормоз V — K падает в V", f12),
    ("3. в пустой W2 на DOWN под Shift — наверх, сойти у UP", f12),
    ("4. в кабине: T, H в тупик + D2, T; сжечь B;", f12),
    ("   когда C полон — U (до прорыва 10 с);", f12),
    ("   в кабине: T (тяжёлая V наверх), H к чаше + D2", f12),
    ("5. встать на D3 — клеть уходит наверх пустой", f12),
    ("6. Shift до D3, шагнуть на V на чаше — вниз; S на дверь", f12),
    ("7. Shift до спуска чаши, войти в клеть L, отпустить —", f12),
    ("   напарница на D3 поднимает её к двери E", f12),
    ("", f12),
    ("Порядок: V → T,H,D2,T,B → U (C полон) → T → H,D2 → D3 → S", f12),
]
for text, font in NOTES:
    d.text((x0, y), text, font=font, fill=TEXT if font is not f12 else DIM)
    y += 20 if font is fb14 else 17

img.save(sys.argv[1])

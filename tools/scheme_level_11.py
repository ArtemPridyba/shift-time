"""Draws the scheme of level 11 «Wave» (draft, 29.11): python3 tools/scheme_level_11.py docs/levels/09_wave.png

Four frames of one 30x17 room (rows 2-16 shown): the effect at the entrance,
the future she records, the bridge in the past, the replay that carries the
water ahead of her.
"""
import sys
from PIL import Image, ImageDraw, ImageFont

C = 36
ROW0, ROW1 = 2, 17
HEAD = 44
PANEL_H = HEAD + (ROW1 - ROW0) * C
W = 30 * C
F = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
f12, f14 = ImageFont.truetype(F, 12), ImageFont.truetype(F, 14)
fb14, fb16, fb18 = ImageFont.truetype(FB, 14), ImageFont.truetype(FB, 16), ImageFont.truetype(FB, 18)

BG, HEADBG, GRID = (34, 32, 36), (36, 34, 38), (44, 42, 48)
WALL, WALL_EDGE, ROOF = (118, 60, 48), (150, 80, 60), (16, 15, 18)
WATER, FLOAT, YELLOW = (60, 120, 170), (224, 176, 44), (240, 192, 50)
PIPE, PUMP, TEXT, DIM = (140, 140, 140), (92, 92, 98), (235, 235, 235), (170, 170, 170)
HER, ARROW, EXIT, RED = (40, 175, 160), (40, 175, 160), (24, 64, 44), (220, 90, 70)

# Geometry in cells (row 8 is the brim).
START = (0, 6)        # floor columns [0, 6)
M = (6, 12, 11)       # tank columns [6, 12), floor on row 11
PIER = (12, 14)
N = (14, 20, 11)
LEDGE = (20, 22)
T = (22, 25, 15)
TOWER = (25, 30, 7)   # top on row 7
FLOAT_M = (7.5, 3.0)  # left, width
FLOAT_N = (15.5, 3.0)
FLOAT_T = (22.0, 3.0)
V2_X, V3_X = 3.5, 4.7
P2 = (13.0, 13.2)     # pump centres (x, y) in cells
P3 = (21.0, 13.6)


def frame(d, oy, title, m, n, t, her, notes, arrows=(), v2="сток", v3=False):
    def p(x, y):
        return (x * C, oy + HEAD + (y - ROW0) * C)

    def rect(x0, y0, x1, y1, fill, outline=None, width=1):
        d.rectangle([*p(x0, y0), *p(x1, y1)], fill=fill, outline=outline, width=width)

    def line(pts, fill=PIPE, width=5):
        d.line([p(*q) for q in pts], fill=fill, width=width, joint="curve")

    def arrow(a, b, fill=ARROW, width=4):
        d.line([p(*a), p(*b)], fill=fill, width=width)
        bx, by = p(*b)
        ax, ay = p(*a)
        import math
        ang = math.atan2(by - ay, bx - ax)
        for s in (2.6, -2.6):
            d.line([(bx, by), (bx + 14 * math.cos(ang + s), by + 14 * math.sin(ang + s))], fill=fill, width=width)

    d.rectangle([0, oy, W, oy + HEAD], fill=HEADBG)
    d.text((10, oy + 12), title, font=fb18, fill=TEXT)
    rect(0, ROW0, 30, ROW1, BG)
    for x in range(31):
        d.line([p(x, ROW0), p(x, ROW1)], fill=GRID)
    for y in range(ROW0, ROW1 + 1):
        d.line([p(0, y), p(30, y)], fill=GRID)
    rect(0, ROW0, 30, 2.6, ROOF)
    # Ground: floors and the walls under the tanks.
    for x0, x1, top in [(START[0], START[1], 8), (PIER[0], PIER[1], 8), (LEDGE[0], LEDGE[1], 8), (TOWER[0], TOWER[1], TOWER[2])]:
        rect(x0, top, x1, ROW1, WALL, WALL_EDGE)
    for x0, x1, floor in [M, N, T]:
        rect(x0, floor, x1, ROW1, WALL, WALL_EDGE)
    # Water and floats: level 0..1 of each tank.
    for (x0, x1, floor), level, (fl, fw), name in [(M, m, FLOAT_M, "M"), (N, n, FLOAT_N, "N"), (T, t, FLOAT_T, "T")]:
        top = floor - (floor - 8) * level
        if level > 0:
            rect(x0, top + 0.12, x1, floor, WATER)
        rect(fl, top - 0.38, fl + fw, top + 0.12, FLOAT)
        d.text(p((x0 + x1) / 2 - 0.2, 2.9), name, font=fb16, fill=TEXT)
    d.text(p(9.0 - 0.9, M[2] + 0.2), "мост FM", font=f12, fill=DIM)
    d.text(p(17.0 - 0.9, N[2] + 0.2), "мост FN", font=f12, fill=DIM)
    d.text(p(23.0 - 0.6, T[2] + 0.2), "лифт F", font=f12, fill=DIM)
    # Entrance door and exit.
    rect(1, 6, 2, 8, (70, 60, 52), (110, 96, 80))
    rect(27, 5, 29, 7, EXIT, (90, 200, 120), 2)
    d.text(p(26.6, 4.2), "ВЫХОД", font=fb14, fill=TEXT)
    # Pipes and pumps: P2 M -> N (or the drain), P3 N -> T.
    line([(11.6, 11), (11.6, P2[1]), P2])
    line([P2, (14.4, P2[1]), (14.4, 11)] if v2 == "N" else [P2, (P2[0], 16.8)], fill=PIPE)
    line([P2, (14.4, P2[1]), (14.4, 11)] if v2 != "N" else [P2, (P2[0], 16.8)], fill=(70, 70, 74), width=3)
    line([(19.6, 11), (19.6, P3[1]), P3, (22.4, P3[1]), (22.4, 15)], fill=PIPE if v3 else (70, 70, 74), width=5 if v3 else 3)
    for (cx, cy), label in [(P2, "насос"), (P3, "насос")]:
        rect(cx - 0.5, cy - 0.5, cx + 0.5, cy + 0.5, PUMP, (130, 130, 136))
    d.text(p(P2[0] - 0.1, 16.3), "сток", font=f12, fill=DIM)
    # Levers on the start floor.
    for x, label, on in [(V2_X, "V2", v2 == "N"), (V3_X, "V3", v3)]:
        d.line([p(x, 8), p(x + (0.35 if on else -0.35), 7.25)], fill=YELLOW, width=5)
        d.text(p(x - 0.35, 6.55), label, font=fb14, fill=YELLOW)
    d.text(p(2.2, 8.25), "V2: M → N / сток", font=f12, fill=TEXT)
    d.text(p(2.2, 8.75), "V3: N → T", font=f12, fill=TEXT)
    # The heroine.
    if her is not None:
        hx, hy = her
        rect(hx - 0.35, hy - 1.45, hx + 0.35, hy, HER)
    for a, b in arrows:
        arrow(a, b)
    for i, text in enumerate(notes):
        d.text((W - 520, oy + HEAD + 40 + i * 21), text, font=f14, fill=TEXT)


def main(out: str) -> None:
    frames = 4
    img = Image.new("RGB", (W, frames * (PANEL_H + 8)), (14, 13, 16))
    d = ImageDraw.Draw(img)
    y = 0
    frame(d, y, "1. Вход: M сливается в сток, мост FM тонет на глазах", 0.4, 0.0, 0.0, (2.9, 8),
          ["V2 стоит «в сток». N и T пусты.",
           "Оба рычага — здесь, у входа.",
           "Всё, что нужно дальше, — справа."],
          arrows=[((9.0, 10.2), (9.0, 11.6))])
    y += PANEL_H + 8
    frame(d, y, "2. Запись будущего: Shift до кадра 0, V2 «в N»; потом V3, когда N полон", 0.0, 0.0, 1.0, (3.0, 8),
          ["M → N: мост FM тонет, FN поднимается.",
           "V3: N → T: FN тонет, лифт F поднимается.",
           "Героиня всё ещё у входа: вода",
           "ушла вперёд без неё («Нырок», только",
           "теперь два рычага подряд)."],
          arrows=[((10.5, 9.4), (15.0, 9.4)), ((18.5, 9.4), (22.4, 9.4))], v2="N", v3=True)
    y += PANEL_H + 8
    frame(d, y, "3. Мост в прошлом: Shift до кадра 0 — M полон, мир стоит; перейти FM на причал", 1.0, 0.0, 0.0, (12.9, 8),
          ["Shift держать: на кадре 0 мир стоит,",
           "по FM можно идти спокойно.",
           "Причал между M и N — место, где",
           "можно стоять и думать.",
           "Отпустить Shift — на причале."],
          arrows=[((5.4, 7.2), (12.6, 7.2))], v2="N", v3=True)
    y += PANEL_H + 8
    frame(d, y, "4. Повтор: вода идёт впереди — FN рядом, перейти; V3 сам — лифт рядом; выход", 0.0, 0.55, 0.45, (21.0, 8),
          ["Повтор: M → N, FN поднимается у причала —",
           "перейти на уступ (FN наверху ≥ 3 с).",
           "Сразу V3 по записи: N → T, лифт F",
           "поднимается у уступа — встать, к выходу.",
           "M — в прошлом, N и лифт — в будущем."],
          arrows=[((13.6, 7.2), (20.4, 7.2)), ((21.6, 7.2), (23.4, 7.2)), ((23.6, 6.6), (27.0, 5.8))], v2="N", v3=True)
    img.save(out)
    print("wrote", out)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "docs/levels/09_wave.png")

"""Draws the scheme of level 10 «Partner» v2 (D233): python3 tools/scheme_level_10.py docs/levels/05_new_v2.png"""
import math
import sys
from PIL import Image, ImageDraw, ImageFont

C = 26
OX, OY = 34, 34
W_MAP, H_MAP = 30, 34
PANEL = 560
img = Image.new("RGB", (OX + W_MAP * C + PANEL, OY + H_MAP * C + 20), (24, 26, 30))
d = ImageDraw.Draw(img)
F = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
f10, f11, f12 = (ImageFont.truetype(F, s) for s in (10, 11, 12))
fb12, fb14, fb18 = (ImageFont.truetype(FB, s) for s in (12, 14, 18))

BRICK, CONCRETE, AIR, GRID = (112, 62, 48), (74, 78, 86), (20, 21, 26), (34, 36, 44)
YELLOW, RED, STONE, WATER = (240, 192, 50), (220, 80, 60), (150, 142, 130), (44, 90, 140)
CYAN, TEXT, DIM, PIPE = (127, 232, 255), (220, 220, 220), (150, 150, 150), (90, 140, 190)
GREEN, FLOAT = (90, 200, 120), (200, 140, 60)


def p(x, y):
    return (OX + x * C, OY + y * C)


def rect(x, y, w, h, fill=None, outline=None, width=1):
    d.rectangle([*p(x, y), *p(x + w, y + h)], fill=fill, outline=outline, width=width)


def dline(a, b, color, dash=7, width=1):
    (x0, y0), (x1, y1) = a, b
    n = max(int(math.hypot(x1 - x0, y1 - y0) // dash), 1)
    for i in range(0, n, 2):
        t0, t1 = i / n, min((i + 1) / n, 1)
        d.line([(x0 + (x1 - x0) * t0, y0 + (y1 - y0) * t0), (x0 + (x1 - x0) * t1, y0 + (y1 - y0) * t1)], fill=color, width=width)


def drect(x, y, w, h, color):
    a, b, c, e = p(x, y), p(x + w, y), p(x + w, y + h), p(x, y + h)
    for u, v in ((a, b), (b, c), (c, e), (e, a)):
        dline(u, v, color, 6)


def arrow(a, b, color, dashed=False):
    (dline(a, b, color, 7, 2) if dashed else d.line([a, b], fill=color, width=2))
    ang = math.atan2(b[1] - a[1], b[0] - a[0])
    for s in (0.52, -0.52):
        d.line([b, (b[0] - 9 * math.cos(ang + s), b[1] - 9 * math.sin(ang + s))], fill=color, width=2)


def badge(x, y, n):
    cx, cy = p(x, y)
    d.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=YELLOW)
    d.text((cx, cy), str(n), font=fb12, fill=(30, 30, 30), anchor="mm")


def label(x, y, s, font=f10, fill=TEXT, anchor="la"):
    d.text(p(x, y), s, font=font, fill=fill, anchor=anchor)


def grid(ax, ay, aw, ah):
    for gx in range(ax + 1, ax + aw):
        d.line([p(gx, ay), p(gx, ay + ah)], fill=GRID)
    for gy in range(ay + 1, ay + ah):
        d.line([p(ax, gy), p(ax + aw, gy)], fill=GRID)


# --- solid and air -----------------------------------------------------------
rect(0, 0, W_MAP, H_MAP, fill=BRICK)
rect(5, 2, 24, 13, fill=AIR)       # the crane hall (top screen)
rect(1, 17, 13, 12, fill=AIR)      # the pump room (bottom screen)
grid(5, 2, 24, 13)
grid(1, 17, 13, 12)
rect(5, 15, 25, 2, fill=CONCRETE)  # top floor = the pump room's ceiling
rect(5, 15, 4, 2, fill=AIR)        # the slot
rect(0, 29, 14, 5, fill=CONCRETE)  # pump room floor
rect(9, 11.5, 4, 3.5, fill=CONCRETE)  # gallery block
for i, (sx, sy) in enumerate(((13, 12.5), (14, 13.5), (15, 14.5))):
    rect(sx, sy, 1, 15 - sy, fill=CONCRETE)  # stairs down
rect(27, 9, 2, 0.4, fill=CONCRETE)  # landing by the exit door
d.line([p(0, 16.97), p(30, 16.97)], fill=(60, 60, 60))
for x in range(0, 31, 5):
    d.text((OX + x * C, OY - 16), str(x), font=f10, fill=DIM, anchor="ma")
for y in range(0, 34, 5):
    d.text((OX - 8, OY + y * C), str(y), font=f10, fill=DIM, anchor="rm")
label(15.5, 0.2, "ВЕРХНИЙ ЭКРАН — КРАН", fb12, TEXT, "ma")
label(7.5, 31.5, "НИЖНИЙ ЭКРАН — НАСОСНАЯ", fb12, TEXT, "ma")

# --- top: the crane hall -----------------------------------------------------
d.line([p(5, 2.25), p(27.5, 2.25)], fill=(200, 200, 200), width=3)      # rail
rect(6, 2.3, 2, 0.6, fill=(205, 205, 205))                                # trolley at start
rect(19, 2.0, 0.4, 1.1, fill=RED)
label(19.2, 3.3, "Z", fb14, RED, "ma")
rect(10.2, 3.6, 2.4, 3.0, fill=(30, 34, 44), outline=PIPE)                # crane's water tank
rect(10.3, 5.0, 2.2, 1.5, fill=WATER)
label(11.4, 3.0, "вода крана", f10, (140, 180, 220), "ma")
d.line([p(7, 2.9), p(7, 9)], fill=(190, 190, 190))
rect(5, 9, 4, 0.5, fill=YELLOW)                                           # beam up at start
label(5.1, 8.25, "балка вверху", f10, YELLOW)
drect(16, 9, 4, 0.5, YELLOW)
label(16.2, 9.75, "балка у Z", f10, YELLOW)
drect(22.5, 9, 4, 0.5, YELLOW)
label(22.7, 9.75, "у двери", f10, YELLOW)
arrow(p(9.2, 8.6), p(15.8, 8.6), YELLOW)
label(10.3, 7.85, "T: тележка — в Z", f10, YELLOW)
arrow(p(20.2, 10.8), p(22.3, 10.8), YELLOW, dashed=True)
# gallery, T lever
label(11.5, 11.1, "галерея", f10, TEXT, "ma")
d.line([p(11.3, 11.5), p(11.6, 10.6)], fill=YELLOW, width=3)
label(12.15, 10.45, "T", fb14, YELLOW, "ma")
label(14.9, 12.2, "лестница", f10, DIM)
# K on its console, fallen K, tie-rod, door
rect(20.25, 7.25, 3.0, 0.18, fill=(120, 120, 120))
rect(20.5, 6.0, 2.5, 1.25, fill=STONE)
label(21.75, 6.62, "K", fb18, (40, 40, 40), "mm")
drect(20.5, 13.75, 2.5, 1.25, STONE)
arrow(p(21.75, 7.6), p(21.75, 13.5), STONE, dashed=True)
label(23.3, 13.1, "K падает на пол;", f10, DIM)
label(23.3, 13.6, "под Shift — лифт", f10, DIM)
d.line([p(21.75, 6.0), p(21.75, 1.6), p(28.0, 1.6), p(28.0, 7.0)], fill=(230, 230, 180))
label(22.2, 0.95, "тяга: K упал — дверь открыта", f10, (230, 230, 180))
rect(27.1, 7.0, 1.8, 2.0, fill=(160, 215, 255), outline=(200, 160, 90), width=2)
cx, cy = p(28.0, 6.6)
d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=(255, 230, 150))
label(28.0, 5.6, "ВЫХОД", fb12, CYAN, "ma")
label(27.0, 9.6, "площадка", f10, DIM)
# plate P on the top floor
rect(17, 14.8, 2, 0.2, fill=YELLOW)
label(18, 14.0, "P", fb14, YELLOW, "ma")
dline(p(18, 14.8), p(18.6, 3.3), RED, 5)
label(17.6, 11.6, "P → Z", f10, RED)
label(6.0, 12.6, "прорезь:", f10, (230, 130, 120))
label(6.0, 13.1, "упасть —", f10, (230, 130, 120))
label(6.0, 13.6, "смерть", f10, (230, 130, 120))

# --- bottom: the pump room ---------------------------------------------------
d.line([p(7, 15), p(7, 23)], fill=(190, 190, 190))
rect(5, 23, 4, 0.5, fill=YELLOW)                                          # beam, hook down
label(5.0, 22.25, "балка внизу", f10, YELLOW)
label(1.3, 21.0, "(с пола не", f10, YELLOW)
label(1.3, 21.5, "достать)", f10, YELLOW)
arrow(p(4.6, 22.6), p(4.6, 18.2), YELLOW)
label(1.3, 18.3, "H: вверх", f10, YELLOW)
rect(9.6, 24.0, 0.3, 5.0, fill=(150, 150, 150))
rect(13.1, 24.0, 0.3, 5.0, fill=(150, 150, 150))
rect(9.9, 24.4, 3.2, 4.6, fill=WATER)
rect(10.1, 24.1, 2.8, 0.3, fill=FLOAT)
drect(10.1, 28.6, 2.8, 0.3, FLOAT)
label(11.5, 26.0, "бак", fb12, (190, 215, 240), "ma")
label(11.5, 26.6, "поплавок", f10, (230, 180, 110), "ma")
rect(9.6, 27.6, 0.3, 1.4, fill=GREEN)
label(6.2, 27.3, "люк", f10, GREEN)
d.line([p(13.4, 24.6), p(14.4, 24.6)], fill=PIPE, width=2)
dline(p(14.4, 24.6), p(14.4, 15.0), PIPE, 5, 2)
d.line([p(14.4, 15.0), p(14.4, 5.0), p(12.6, 5.0)], fill=PIPE, width=2)
label(9.8, 22.6, "труба: при H", f10, (140, 180, 220))
label(9.8, 23.1, "вода — в кран", f10, (140, 180, 220))
d.line([p(3.3, 29), p(3.6, 28.0)], fill=YELLOW, width=3)
label(3.65, 27.25, "H", fb14, YELLOW, "ma")
rect(1.0, 27.2, 0.6, 1.8, fill=CYAN)
label(1.1, 26.4, "вход", f10, TEXT)

for x, y, n in ((3.4, 25.5, 1), (8.3, 25.0, 2), (9.4, 10.4, 3), (12.0, 13.3, 4),
                (17.0, 13.0, 5), (24.0, 6.0, 6), (25.5, 8.2, 7)):
    badge(x, y, n)

# --- panel --------------------------------------------------------------------
X = OX + W_MAP * C + 22
y = OY - 8


def line(s, font=f12, fill=TEXT, dy=17):
    global y
    d.text((X, y), s, font=font, fill=fill)
    y += dy


line("10 Partner — схема v2 (D233)", fb14, TEXT, 22)
line("Клетка 64 px, 30×34: два экрана, время одно.", f11, DIM)
line("Внизу — насосная, наверху — кран: что внизу, действует внизу.", f11, DIM, 24)
line("Буквы", fb14, YELLOW, 21)
for s in (
    "H — рычаг «крюк» (внизу). Крюк на воде: H поднимает балку",
    "     в шахту, а вода из бака уходит по трубе в кран.",
    "Бак: полный — поплавок у балки, люк закрыт; пустой — люк",
    "     открыт, поплавок на дне.",
    "T — рычаг «тележка» (наверху, на галерее): балка едет вправо.",
    "Z — заслонка на рельсе, держит тележку. Удар о закрытую Z —",
    "     обвал: K скрипит 3 с и падает на пол, дверь открывается.",
    "P — плита на полу наверху, держит Z. Шаг под Shift: Z",
    "     откроется «потом», когда время пойдёт вперёд (урок 04).",
    "K — камень на консоли, держит дверь выхода через тягу.",
):
    line(s)
y += 6
line("Решение (7 шагов, 4 находки)", fb14, YELLOW, 21)
for s in (
    "1  H: балка уходит вверх, бак пустеет, люк открыт.",
    "2  Находка 1. Через люк на поплавок, Shift: вода вернулась,",
    "    поплавок у балки. Шаг на балку, отпустить: H щёлкает",
    "    сам, балка везёт её наверх (~1,7 с).",
    "3  Сойти на галерею (на 2,5 клетки ниже балки — назад не",
    "    запрыгнуть). T: пустая балка бьёт в Z, K падает, дверь",
    "    открывается. Балка застряла у Z, высоко.",
    "4  По лестнице вниз.",
    "5  Находка 2. K уже ниже балки — Shift, шаг на P,",
    "    отпустить: Z открыта, пустая балка уезжает к двери.",
    "6  Находки 3–4. На упавший K, Shift: балка вернулась к Z,",
    "    K везёт её к консоли. С K шаг на балку у Z, отпустить:",
    "    K падает без неё, P щёлкает сама, балка везёт к двери.",
    "7  На площадку — в дверь.",
):
    line(s)
y += 6
line("Почти-ошибки", fb14, YELLOW, 21)
for s in (
    "P до удара — обвала нет, дверь закрыта (урок 03).",
    "P, пока K выше балки — K ложится на балку.",
    "Сесть на K без шага на P — балка застрянет у Z.",
    "Снова T после шага на P — шаг на P стёрт.",
    "Удар, стоя на балке, сбрасывает её. Падение выше",
    "5 клеток (с балки, в прорезь) — смерть, комната заново.",
):
    line(s)
y += 6
line("Убрано: камень S, колодец, бассейн с нырком, «часы».", f12, DIM)

img.save(sys.argv[1])
print(img.size)

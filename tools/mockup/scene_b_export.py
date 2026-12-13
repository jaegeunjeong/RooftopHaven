"""Mood demo v2 art: the rooftop smaller in the middle with the city around it.
Writes layers for the Godot demo (demo/mood/art_b): street.png (far, below), neighbours.png
(lower roofs), roof.png (our roof + facade), emissive PNGs, survivors.png (hero + 3),
flame.png, props.png and scene.json. Layers are 688x408: the 640x360 screen plus a 24px
margin so the camera can drift for parallax.
Usage: python3 scene_b_export.py <out_dir> [--no-pl-props] [--wide]
--wide (2026-12-13, 960x540 demo): the same scene in the middle, with 160px more city on
each side and 90px above and below (layers 1008x588; scene.json "offset" = [160, 90]).
--no-pl-props leaves out the workbench, rain collector and campfire ring so the
PixelLab sprites (M1 comparison, art_c) can stand in their place."""
import math, random, sys, os, json
import numpy as np
from PIL import Image

OUT = sys.argv[1]
NO_PL = '--no-pl-props' in sys.argv
os.makedirs(OUT, exist_ok=True)
WIDE = '--wide' in sys.argv
M = 24
W, H = 640, 360
OX, OY = (160, 90) if WIDE else (0, 0)
MX, MY = M + OX, M + OY          # canvas pixel = scene coord + MX/MY
XL, YT, XR, YB = -MX, -MY, W + MX, H + MY   # scene-coord edges of the canvas
CW, CH = W + 2 * MX, H + 2 * MY
rng = random.Random(21)
OL = (20, 19, 22)


class Layer:
    def __init__(self, fill=None):
        self.rgb = np.zeros((CH, CW, 3), float)
        self.a = np.zeros((CH, CW), float)
        self.em = np.zeros((CH, CW, 3), float)
        self.em_a = np.zeros((CH, CW), float)
        if fill is not None:
            self.rgb[:] = fill
            self.a[:] = 1


L = None   # current layer


def C(c): return np.array(c, float)
def lighten(c, d): return tuple(int(max(0, min(255, v + d))) for v in c)


def _clip(x, y, w, h):
    x0, y0 = max(0, x + MX), max(0, y + MY)
    x1, y1 = min(CW, x + MX + w), min(CH, y + MY + h)
    return x0, y0, x1, y1


def rect(x, y, w, h, col, a=1.0):
    x0, y0, x1, y1 = _clip(x, y, w, h)
    if x1 > x0 and y1 > y0:
        L.rgb[y0:y1, x0:x1] = L.rgb[y0:y1, x0:x1] * (1 - a) + C(col) * a
        L.a[y0:y1, x0:x1] = np.maximum(L.a[y0:y1, x0:x1], 1.0)


def px(x, y, col, a=1.0):
    X, Y = x + MX, y + MY
    if 0 <= X < CW and 0 <= Y < CH:
        L.rgb[Y, X] = L.rgb[Y, X] * (1 - a) + C(col) * a
        L.a[Y, X] = 1.0


def glow(x, y, col, a=1.0):
    X, Y = x + MX, y + MY
    if 0 <= X < CW and 0 <= Y < CH:
        L.em[Y, X] = C(col)
        L.em_a[Y, X] = a


def ellipse(cx, cy, rx, ry, col, a=1.0):
    for yy in range(-ry, ry + 1):
        for xx in range(-rx, rx + 1):
            if (xx / max(rx, .5)) ** 2 + (yy / max(ry, .5)) ** 2 <= 1:
                px(cx + xx, cy + yy, col, a)


def shadow(x, y, w, h, a=0.42):
    x0, y0, x1, y1 = _clip(x, y, w, h)
    if x1 > x0 and y1 > y0:
        L.rgb[y0:y1, x0:x1] *= (1 - a)


def outline(x, y, w, h, col=OL):
    rect(x, y, w, 1, col); rect(x, y + h - 1, w, 1, col); rect(x, y, 1, h, col); rect(x + w - 1, y, 1, h, col)


def box(x, y, w, top_h, front_h, top, front, sh=True, tex=0.0):
    if sh:
        shadow(x + 4, y + 4, w, top_h + front_h, 0.4)
    rect(x, y, w, top_h, top)
    rect(x, y, w, 1, lighten(top, 24))
    rect(x, y + top_h, w, front_h, front)
    rect(x, y + top_h, w, 1, lighten(front, -18))
    if tex:
        for yy in range(y, y + top_h + front_h):
            for xx in range(x, x + w):
                if rng.random() < tex:
                    px(xx, yy, lighten(top if yy < y + top_h else front, rng.choice([-14, 12])))
    outline(x - 1, y - 1, w + 2, top_h + front_h + 2)


def noise_fill(x, y, w, h, base, var, speck=0.0, speck_col=None):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            v = rng.randint(-var, var)
            c = (base[0] + v, base[1] + v, base[2] + v)
            if speck and rng.random() < speck:
                c = speck_col
            px(xx, yy, c)


def windows(x, y, w, h, cols, rows, wc=(40, 46, 54), frame=None, lit=(), broken=0.25, boarded=0.1):
    """facade windows grid inside (x,y,w,h)"""
    cw, rh = w // cols, h // rows
    for r in range(rows):
        for c in range(cols):
            wx, wy = x + c * cw + 3, y + r * rh + 3
            ww, wh = cw - 6, rh - 6
            if ww < 3 or wh < 3:
                continue
            roll = rng.random()
            if roll < boarded:
                rect(wx, wy, ww, wh, (96, 70, 46))
                for k in range(0, wh, 3):
                    rect(wx, wy + k, ww, 1, (70, 50, 32))
            else:
                rect(wx, wy, ww, wh, wc)
                rect(wx, wy, ww, 1, lighten(wc, 26))
                if roll < boarded + broken:
                    for k in range(4):
                        px(wx + rng.randrange(ww), wy + rng.randrange(wh), (14, 14, 16))
            if (r, c) in lit:
                for yy in range(wy + 1, wy + wh):
                    for xx in range(wx, wx + ww):
                        glow(xx, yy, (255, 180, 90), 0.85)
            if frame:
                outline(wx - 1, wy - 1, ww + 2, wh + 2, frame)


# ============================================================== 1. street (far below)
street = Layer((30, 32, 34))
L = street
noise_fill(XL, YT, CW, CH, (34, 36, 38), 3, 0.03, (46, 48, 48))
# top street running east-west, lane markings
for x in range(XL, XR, 22):
    rect(x, 26, 12, 2, (120, 110, 64))
rect(XL, 6, CW, 3, (66, 66, 62)); rect(XL, 46, CW, 3, (66, 66, 62))   # kerbs
# alley left, side street right (north-south)
for y in range(60, YB, 22):
    rect(600, y, 2, 12, (120, 110, 64))
rect(586, 50, 3, YB - 50, (66, 66, 62))
# crosswalk
for k in range(6):
    rect(560 + k * 6, 10, 3, 34, (128, 128, 120))
# far side of the top street: facades of buildings across the road (seen from above)
far_cols = ([(-184, 160, (64, 62, 60))] if WIDE else []) + [(-24, 140, (70, 64, 60)), (116, 140, (60, 62, 66)), (256, 120, (74, 68, 58)), (376, 150, (62, 60, 64)),
            (526, 140, (66, 62, 58))] + ([(666, 160, (72, 66, 60))] if WIDE else [])
for i, (fx_, fw, col) in enumerate(far_cols):
    rect(fx_, YT, fw - 4, -YT + 4, col)
    rect(fx_, 2, fw - 4, 2, lighten(col, -20))
    windows(fx_ + 2, YT + 2, fw - 8, -YT + 2, max(2, fw // 18), max(1, -YT // 26), lit={(0, 2)} if i == 1 else ({(0, 4)} if i == 3 else set()))
# rubble, trash bags, puddles, weeds
for _ in range(90):
    x, y = rng.randrange(-M, W + M), rng.randrange(-M, H + M)
    px(x, y, rng.choice([(70, 66, 60), (56, 52, 48), (84, 76, 64), (44, 56, 40)]))
for _ in range(130 if WIDE else 0):   # the extra city round the edges
    x, y = rng.randrange(XL, XR), rng.randrange(YT, YB)
    px(x, y, rng.choice([(70, 66, 60), (56, 52, 48), (84, 76, 64), (44, 56, 40)]))
for (cx, cy, r) in [(200, 30, 10), (610, 150, 8), (96, 330, 7), (40, 30, 9)]:
    ellipse(cx, cy, r, max(2, r // 2), (40, 54, 66), 0.9)


def car(x, y, col, vertical=True, burnt=False):
    w, h = (14, 26) if vertical else (26, 14)
    shadow(x + 2, y + 2, w, h, 0.5)
    body = (36, 32, 30) if burnt else col
    rect(x, y, w, h, body)
    if vertical:
        rect(x + 2, y + 5, w - 4, 5, (28, 36, 44) if not burnt else (18, 16, 16))
        rect(x + 2, y + 16, w - 4, 4, (28, 36, 44) if not burnt else (18, 16, 16))
        rect(x + 2, y + 10, w - 4, 6, lighten(body, 14))
    else:
        rect(x + 5, y + 2, 5, h - 4, (28, 36, 44) if not burnt else (18, 16, 16))
        rect(x + 16, y + 2, 4, h - 4, (28, 36, 44) if not burnt else (18, 16, 16))
        rect(x + 10, y + 2, 6, h - 4, lighten(body, 14))
    outline(x - 1, y - 1, w + 2, h + 2)
    if burnt:
        for k in range(10):
            glow(x + rng.randrange(2, w - 2), y + rng.randrange(2, h - 2), rng.choice([(255, 120, 40), (255, 170, 70)]))


car(30, 14, (120, 40, 36), vertical=False)
car(300, 30, (70, 90, 110), vertical=False)
car(604, 250, (150, 140, 120))
car(568, 312, (90, 90, 90), burnt=True)
BURNING_CAR = (575, 325)
car(94, 330, (60, 80, 60))
# broken streetlight poles (long shadows)
for (x, y) in [(150, 44), (470, 44), (590, 200)]:
    rect(x, y - 2, 2, 2, (90, 92, 96)); rect(x + 2, y, 10, 1, (20, 20, 22))
# our tall building shades the street to its east and south-east (light from the top-left)
shadow(528, 52, 40, YB - 52, 0.45)
if WIDE:   # more of the street: a parking lot east, a wreck on the side street, cars far west
    for k in range(5):
        rect(690 + k * 24, 300, 1, 120, (90, 88, 80))
    car(696, 312, (110, 104, 92)); car(744, 318, (60, 70, 90)); car(768, 410, (120, 44, 40), burnt=True)
    car(594, 420, (88, 96, 88)); car(-150, 14, (96, 96, 100), vertical=False); car(-80, 30, (70, 60, 50), vertical=False, burnt=True)
st_img = street.rgb * np.array([0.52, 0.56, 0.64])   # darker and bluer: far below, in shade

# ============================================================== 2. neighbours (lower roofs)
nb = Layer()
L = nb
# left neighbour: roof x -24..80, y 96..292 ; facade below
noise_fill(XL, 96, 104 - XL, 196, (78, 74, 70), 4, 0.02, (60, 58, 54))
for x in range(XL, 80, 16):
    rect(x, 96, 1, 196, (66, 62, 58))
rect(XL, 90, 104 - XL, 6, (100, 96, 90)); rect(XL, 90, 104 - XL, 1, (124, 120, 112))
rect(76, 90, 6, 202, (92, 88, 82))
rect(XL, 292, 106 - XL, 6, (84, 80, 76))
outline(XL - 1, 89, 108 - XL, 210)
rect(XL, 298, 106 - XL, YB - 298, (64, 60, 58))   # facade
windows(XL, 300, 104 - XL, 60 + OY, 4 + OX // 26, 2 + OY // 30, wc=(36, 40, 46), lit={(1, 1)})
if WIDE:   # the far-left part of that roof: a stairwell hut and a ring of sandbags
    box(-150, 150, 44, 24, 14, (86, 82, 78), (66, 62, 58))
    for i in range(6):
        ellipse(-120 + i * 10, 250, 5, 3, (124, 112, 86)); ellipse(-122 + i * 10, 249, 2, 1, (150, 138, 108))
# water tank on stilts + AC units + tarp + junk
ellipse(20, 140, 14, 10, (110, 92, 70)); ellipse(20, 138, 12, 8, (132, 112, 86)); ellipse(18, 136, 4, 2, (150, 130, 100))
for (x, y) in [(8, 152), (30, 152)]:
    rect(x, y, 2, 8, (50, 46, 42))
box(-6, 200, 30, 12, 8, (120, 122, 124), (92, 94, 98))
rect(36, 236, 30, 20, (60, 92, 118)); rect(36, 236, 30, 1, (90, 122, 148)); outline(35, 235, 32, 22)
for _ in range(25):
    px(rng.randrange(-20, 74), rng.randrange(100, 288), rng.choice([(120, 110, 90), (90, 70, 50), (60, 60, 60)]))
# right neighbour: roof x 548..664, y 34..218 (lower, greenish concrete), facade 224..262
noise_fill(548, 34, 116 + M + OX, 184, (82, 88, 80), 4, 0.02, (66, 72, 64))
for x in range(548, XR, 16):
    rect(x, 34, 1, 184, (70, 76, 68))
rect(542, 28, 122 + M + OX, 6, (104, 108, 100)); rect(542, 28, 122 + M + OX, 1, (126, 130, 122))
rect(542, 28, 6, 196, (96, 100, 92))
rect(542, 218, 122 + M + OX, 6, (88, 92, 84))
outline(541, 27, 124 + M + OX, 198)
rect(542, 224, 122 + M + OX, 30, (66, 68, 64))
windows(542, 224, 122 + M + OX, 30, 5 + OX // 24, 1, wc=(34, 40, 46), lit={(0, 3)})
if WIDE:   # a water tank and laundry on the far end of the right roof
    ellipse(740, 120, 16, 11, (110, 92, 70)); ellipse(740, 118, 13, 8, (132, 112, 86))
    for x in range(700, 790):
        px(x, 70 + int(3 * math.sin((x - 700) / 90 * math.pi)), (40, 40, 40))
# broken solar panels, dish, a collapsed corner
for k in range(3):
    rect(566 + k * 22, 60, 18, 26, (40, 56, 84)); rect(566 + k * 22, 60, 18, 1, (80, 100, 130))
    for j in range(1, 4):
        rect(566 + k * 22, 60 + j * 6, 18, 1, (30, 40, 60))
    outline(565 + k * 22, 59, 20, 28)
px(590, 70, (140, 160, 190)); px(591, 71, (20, 20, 24)); px(592, 72, (20, 20, 24))
ellipse(630, 140, 8, 5, (150, 150, 146)); ellipse(630, 140, 5, 3, (110, 110, 106))
for _ in range(40):     # collapsed corner rubble
    ellipse(rng.randrange(612, 664), rng.randrange(170, 216), rng.randrange(1, 4), rng.randrange(1, 3),
            rng.choice([(96, 94, 88), (76, 74, 70), (110, 104, 96)]))
# a small fire on the right neighbour (someone else's camp, or burning)
NB_FIRE = (640, 196)
for k in range(8):
    glow(NB_FIRE[0] + rng.randrange(-3, 4), NB_FIRE[1] + rng.randrange(-3, 2), rng.choice([(255, 120, 40), (255, 190, 90)]))
L = nb
shadow(548, 34, 22, 190, 0.4)   # our building's shadow on the right neighbour
shadow(XL, 96, 80 - XL, 10, 0.25)
nb_img = nb.rgb * np.array([0.72, 0.75, 0.82])

# ============================================================== 3. our roof + facade
roof = Layer()
L = roof
RX0, RY0, RX1, RY1 = 120, 58, 520, 282
# facade (front wall, going down out of the screen)
FY = RY1 + 8
rect(RX0 - 8, FY, RX1 - RX0 + 16, YB - FY, (86, 80, 76))
for y in range(FY, YB):
    k = (y - FY) / (YB - FY)
    L.rgb[y + MY, RX0 - 8 + MX:RX1 + 8 + MX] *= (1 - 0.45 * k)
rect(RX0 - 8, FY, RX1 - RX0 + 16, 2, (60, 56, 52))
windows(RX0 - 4, FY + 6, RX1 - RX0 + 8, 30, 12, 1, wc=(32, 38, 44), frame=(60, 56, 54), broken=0.4, boarded=0.3)
windows(RX0 - 4, FY + 40, RX1 - RX0 + 8, 30, 12, 1, wc=(32, 38, 44), frame=(60, 56, 54), broken=0.4, boarded=0.3)
if WIDE:
    for row in range(1, 4):
        windows(RX0 - 4, FY + 40 + row * 34, RX1 - RX0 + 8, 30, 12, 1, wc=(32, 38, 44), frame=(60, 56, 54), broken=0.4, boarded=0.3)
rect(RX0 + 30, FY, 3, YB - FY, (70, 76, 80))          # drain pipe
for _ in range(60):                               # vines on the facade
    x = rng.randrange(RX0 + 200, RX0 + 260); y = rng.randrange(FY, YB)
    px(x, y, rng.choice([(56, 82, 50), (70, 100, 60), (44, 66, 40)]))
outline(RX0 - 9, FY - 1, RX1 - RX0 + 18, YB - FY + 2)
# roof tiles (16px)
for y in range(RY0, RY1):
    for x in range(RX0, RX1):
        v = 92 + rng.randint(-5, 5)
        px(x, y, (v, v + 1, v - 3))
for x in range(RX0, RX1, 16):
    rect(x, RY0, 1, RY1 - RY0, (74, 75, 71))
for y in range(RY0, RY1, 16):
    rect(RX0, y, RX1 - RX0, 1, (74, 75, 71))
for _ in range(26):
    cx, cy, r = rng.randrange(RX0, RX1), rng.randrange(RY0, RY1), rng.randrange(4, 10)
    ellipse(cx, cy, r, max(2, r // 2), (70, 72, 66), 0.28)
for _ in range(14):
    x, y = rng.randrange(RX0 + 8, RX1 - 8), rng.randrange(RY0 + 8, RY1 - 8)
    for k in range(rng.randrange(6, 12)):
        px(x, y, (60, 60, 58)); x += rng.choice([-1, 0, 1]); y += rng.choice([0, 1])
for (cx, cy, r) in [(380, 258, 14), (230, 236, 9)]:
    ellipse(cx, cy, r, r // 2, (52, 70, 86), 0.85)
    ellipse(cx - r // 3, cy - 1, r // 3, 1, (96, 120, 136), 0.8)
for _ in range(22):
    x, y = rng.randrange(RX0, RX1), rng.choice([RY0 + 2, RY1 - 3, rng.randrange(RY0, RY1)])
    ellipse(x, y, rng.randrange(1, 3), 1, (66, 92, 58), 0.7)
# parapet
rect(RX0 - 8, RY0 - 12, RX1 - RX0 + 16, 12, (112, 110, 104))
rect(RX0 - 8, RY0 - 12, RX1 - RX0 + 16, 2, (138, 136, 128))
rect(RX0 - 8, RY0 - 2, RX1 - RX0 + 16, 2, (70, 68, 66))
rect(RX0 - 8, RY0, 8, RY1 - RY0, (104, 102, 96)); rect(RX1, RY0, 8, RY1 - RY0, (96, 94, 90))
rect(RX0 - 8, RY1, RX1 - RX0 + 16, 8, (88, 86, 82))
shadow(RX0, RY0, RX1 - RX0, 6, 0.35); shadow(RX0, RY0, 5, RY1 - RY0, 0.3)
outline(RX0 - 9, RY0 - 13, RX1 - RX0 + 18, RY1 - RY0 + 22)
# cracks in the parapet
for (x, y) in [(200, 48), (444, 48), (514, 180)]:
    rect(x, y, 1, 5, (60, 58, 56))

# stairwell hut + barricade (door at 150..170, 104..112)
box(128, 62, 60, 30, 18, (84, 82, 80), (64, 62, 60), tex=0.08)
rect(148, 98, 20, 12, (36, 32, 30))
for i in range(3):
    rect(140 + i * 2, 112 + i * 3, 40, 3, (124, 86, 52)); rect(140 + i * 2, 112 + i * 3, 40, 1, (156, 112, 70))
    outline(139 + i * 2, 111 + i * 3, 42, 5)
# 창고 선반 shelf
box(126, 146, 18, 58, 6, (110, 78, 50), (84, 58, 38))
for i, y in enumerate(range(152, 200, 12)):
    rect(128, y, 14, 2, (70, 48, 30))
    for j in range(2):
        col = [(150, 110, 70), (120, 124, 120), (170, 60, 50), (90, 110, 70)][(i + j) % 4]
        rect(129 + j * 6, y - 5, 5, 5, col); rect(129 + j * 6, y - 5, 5, 1, lighten(col, 30))
# 작업대 workbench (hero works here, facing up at (234,110))
if not NO_PL:
    box(208, 74, 54, 18, 10, (136, 96, 60), (98, 66, 42), tex=0.05)
    rect(214, 78, 12, 3, (150, 154, 162)); rect(232, 80, 3, 8, (150, 154, 162)); rect(240, 77, 14, 6, (90, 92, 98))
    for x in (210, 258): rect(x, 102, 3, 5, (70, 48, 32))
rect(258, 66, 3, 12, (60, 60, 64)); glow(259, 65, (255, 220, 150))
# 화덕 stove
box(282, 76, 28, 16, 12, (128, 76, 60), (100, 56, 44))
for yy in range(92, 104, 4):
    for xx in range(282 + ((yy // 4) % 2) * 3, 310, 6):
        rect(xx, yy, 1, 3, (76, 40, 32))
ellipse(296, 82, 7, 4, (54, 56, 60)); ellipse(296, 81, 5, 2, (86, 90, 96))
for (dx, dy) in [(-3, 2), (0, 3), (3, 2), (-1, 4), (2, 4)]:
    glow(296 + dx, 96 + dy, (255, 120, 50))
# 침상 x2
for (bx, by, blanket) in [(416, 66, (88, 110, 80)), (416, 102, (120, 82, 74))]:
    box(bx, by, 48, 20, 6, (128, 92, 58), (96, 66, 40))
    rect(bx + 3, by + 2, 42, 16, (180, 172, 150)); rect(bx + 3, by + 2, 11, 16, (200, 194, 176))
    rect(bx + 16, by + 3, 28, 15, blanket); rect(bx + 16, by + 3, 28, 2, lighten(blanket, 26))
    for k in range(4):
        rect(bx + 20 + k * 6, by + 6, 1, 11, lighten(blanket, -22))
# 빗물 집수기
for i in (range(0) if NO_PL else range(12)):
    rect(478 + i, 64 + i // 2, 38 - 2 * i, 1, (64, 96, 124))
if not NO_PL:
    shadow(492, 78, 26, 36, 0.4)
    outline(477, 63, 40, 9)
    box(486, 74, 20, 10, 22, (58, 86, 116), (46, 70, 96))
    ellipse(496, 78, 7, 3, (36, 60, 82)); ellipse(494, 77, 3, 1, (110, 150, 176))
    rect(486, 90, 20, 2, (36, 52, 70)); rect(486, 98, 20, 2, (36, 52, 70))
# 모닥불 stone ring + logs (flame is animated in the engine)
fx, fy = 330, 204
if not NO_PL:
    shadow(fx - 14, fy - 4, 34, 18, 0.3)
for a in (range(0) if NO_PL else range(12)):
    ang = a / 12 * math.tau
    x, y = fx + int(13 * math.cos(ang)), fy + int(7 * math.sin(ang))
    ellipse(x, y, 3, 2, (104, 104, 100)); px(x - 1, y - 1, (140, 140, 134))
if not NO_PL:
    rect(fx - 9, fy - 1, 18, 3, (90, 58, 36)); rect(fx - 3, fy - 5, 3, 10, (78, 50, 32))
for (x, y) in [(296, 218), (346, 220)]:
    box(x, y, 22, 6, 6, (120, 84, 52), (92, 62, 38))
# 감시 초소 watch post (south-east corner)
box(452, 204, 50, 30, 12, (126, 90, 58), (94, 64, 40), tex=0.04)
for k in range(5):
    rect(452, 208 + k * 6, 50, 1, (98, 68, 42))
for x in (454, 496):
    rect(x, 246, 4, 14, (82, 56, 36))
rect(442, 222, 3, 36, (110, 78, 50)); rect(449, 222, 3, 36, (110, 78, 50))
for y in range(226, 258, 6):
    rect(442, y, 10, 2, (124, 88, 56))
rect(496, 194, 3, 12, (60, 60, 62)); rect(492, 190, 10, 6, (70, 70, 72))
glow(496, 192, (255, 214, 130)); glow(497, 192, (255, 236, 170))
# 쥐덫, AC unit, sandbags, clothesline
box(148, 252, 14, 6, 5, (116, 82, 50), (88, 60, 38)); rect(150, 254, 10, 1, (150, 154, 160))
box(184, 248, 30, 12, 10, (128, 130, 132), (98, 100, 104))
for i in range(4):
    rect(188 + i * 6, 252, 3, 6, (70, 72, 76))
for i in range(5):
    ellipse(338 + i * 11, 66, 6, 4, (130, 118, 90)); ellipse(336 + i * 11, 65, 3, 1, (156, 144, 112))
for x in range(356, 412):
    px(x, 150 + int(3 * math.sin((x - 356) / 56 * math.pi)), (40, 40, 40))
for (x, col) in [(366, (150, 60, 50)), (382, (90, 110, 140)), (398, (190, 180, 150))]:
    y = 151 + int(3 * math.sin((x - 356) / 56 * math.pi))
    rect(x, y, 8, 10, col); rect(x, y, 8, 1, lighten(col, 30)); outline(x - 1, y - 1, 10, 12)
bulbs = []
for x in range(196, 410, 18):
    y = 50 + int(3 * abs(math.sin((x - 196) / 54)))
    bulbs.append((x, y))
for x in range(196, 410):
    px(x, 50 + int(3 * abs(math.sin((x - 196) / 54))) - 1, (30, 30, 30))
for _ in range(36):
    x, y = rng.randrange(RX0 + 6, RX1 - 6), rng.randrange(RY0 + 6, RY1 - 6)
    px(x, y, rng.choice([(140, 140, 134), (112, 74, 52), (76, 78, 74), (160, 150, 120)]))


# ============================================================== save layers
def save_rgb(img_rgb, alpha, name, colors=96):
    rgb = np.clip(img_rgb, 0, 255).astype(np.uint8)
    q = Image.fromarray(rgb, 'RGB').quantize(colors=colors, method=Image.Quantize.MEDIANCUT,
                                             dither=Image.Dither.NONE).convert('RGB')
    out = np.dstack([np.array(q), (np.clip(alpha, 0, 1) * 255).astype(np.uint8)])
    Image.fromarray(out, 'RGBA').save(os.path.join(OUT, name))


def save_em(layer, name):
    out = np.dstack([np.clip(layer.em, 0, 255).astype(np.uint8), (layer.em_a * 255).astype(np.uint8)])
    Image.fromarray(out, 'RGBA').save(os.path.join(OUT, name))


save_rgb(st_img, np.ones((CH, CW)), 'street.png', 48)
save_rgb(nb_img, nb.a, 'neighbours.png', 64)
save_rgb(roof.rgb, roof.a, 'roof.png', 96)
save_em(street, 'street_emissive.png')
save_em(nb, 'neighbours_emissive.png')
save_em(roof, 'roof_emissive.png')


# ============================================================== survivors (hero + 3)
def survivor_rows(facing, frame=0):
    if facing == 'down':
        return ["................", ".....hhhhhh.....", "....hhhhhhhh....", "...hhHhhhhhhh...", "...hsssssssh....",
                "...sseSsSess....", "...sssssssss....", "....sssmsss.....", ".....SSSSS......", "...cccccccccc...",
                "..cccCcccccCcc..", "..ccCcccccccCc..", "..sccCcccccCcs..", "..sccCcccccCcs..", "...cCcccccccC...",
                "...bbbbbbbbbb...", "....pppppppp....", "....pppPPppp....", "....ppp..ppp....", "....ppp..ppp....",
                "....pPp..pPp....", "....kkk..kkk....", "...kkkk..kkkk...", "................"]
    if facing == 'up':
        rows = ["................", ".....hhhhhh.....", "....hhhhhhhh....", "...hhhHhhhhhh...", "...hhhhhhhhhh...",
                "...hhhhhhhhhh...", "...shhhhhhhhs...", "....hhhhhhhh....", ".....SSSSS......", "...cccccccccc...",
                "..cccCcccccCcc..", "..ccCcccccccCc..", "..sccCCCCCCCcs..", "..sccCcccccCcs..", "...cCcccccccC...",
                "...bbbbbbbbbb...", "....pppppppp....", "....pppppppp....", "....ppp..ppp....", "....ppp..ppp....",
                "....pPp..pPp....", "....kkk..kkk....", "...kkkk..kkkk...", "................"]
        if frame == 2:   # hammer raised: right arm up, hammer head above the shoulder
            rows = [list(r) for r in rows]
            for (x, y, ch) in [(13, 0, 'g'), (14, 0, 'g'), (13, 1, 'g'), (14, 1, 'g'), (13, 2, 'w'), (13, 3, 'w'),
                               (13, 4, 's'), (13, 5, 's'), (12, 6, 'c'), (13, 6, 'c'), (12, 7, 'c'), (13, 7, 'c')]:
                rows[y][x] = ch
            rows[12][13] = '.'; rows[13][13] = '.'
            return [''.join(r) for r in rows]
        if frame == 3:   # hammer down on the bench
            rows = [list(r) for r in rows]
            for (x, y, ch) in [(13, 8, 's'), (14, 8, 'w'), (15, 8, 'g'), (15, 9, 'g'), (14, 9, 'w')]:
                rows[y][x] = ch
            return [''.join(r) for r in rows]
        return rows
    rows = ["................", "......hhhhh.....", ".....hhhhhhh....", "....hhhhHhhhh...", "....hhhssssss...",
            "....hhssssess...", "....hhsssssss...", ".....hsssssm....", "......SSSS......", ".....ccccccc....",
            "....ccCccccc....", "....cCcccccc....", "....cCccccsss...", "....cCcccc......", "....cCcccccc....",
            "....bbbbbbbb....", ".....pppppp.....", ".....ppPppp.....", "....ppp.ppp.....", "...ppp...ppp....",
            "...pPp...pPp....", "...kkk...kkk....", "..kkkk...kkkk...", "................"]
    if frame == 1:
        rows[18:23] = [".....pppppp.....", ".....ppppp......", ".....pPpp.......", ".....kkkk.......", "....kkkkk......."]
    return rows


LOOKS = {
    # hero: dark hair, goggles (H = lens), brown leather apron over olive shirt
    'hero': dict(h=(44, 34, 28), H=(214, 170, 80), c=(124, 84, 52), C=(92, 60, 36), b=(56, 44, 34), p=(70, 74, 58), P=(52, 56, 42)),
    'runner': dict(h=(96, 60, 38), H=(130, 86, 56), c=(168, 72, 56), C=(124, 50, 40), b=(40, 40, 44), p=(70, 72, 76), P=(52, 54, 58)),
    'nurse': dict(h=(28, 24, 26), H=(54, 48, 50), c=(196, 200, 190), C=(150, 156, 148), b=(90, 140, 118), p=(82, 120, 110), P=(60, 92, 84)),
    'civilian': dict(h=(52, 46, 40), H=(76, 68, 58), c=(64, 92, 126), C=(46, 66, 92), b=(70, 52, 34), p=(54, 62, 80), P=(40, 46, 60)),
}
ORDER = ['hero', 'runner', 'nurse', 'civilian']
FRAMES = [('down', 0), ('up', 0), ('side', 0), ('side', 1), ('up', 2), ('up', 3)]
sheet = np.zeros((24 * len(ORDER), 16 * len(FRAMES), 4), np.uint8)
for r, who in enumerate(ORDER):
    P = dict(LOOKS[who]); P.update(s=(214, 162, 124), S=(176, 124, 92), e=(30, 24, 22), m=(150, 90, 76), k=(36, 32, 30),
                                   g=(150, 154, 162), w=(120, 84, 52))
    for c, (facing, frame) in enumerate(FRAMES):
        if who != 'hero' and frame >= 2:
            continue
        rows = survivor_rows(facing, frame)
        cell = np.zeros((24, 16, 4), np.uint8)
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch != '.':
                    cell[j, i, :3] = P[ch]; cell[j, i, 3] = 255
        filled = cell[..., 3] > 0
        for j in range(24):
            for i in range(16):
                if not filled[j, i]:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        ii, jj = i + dx, j + dy
                        if 0 <= jj < 24 and 0 <= ii < 16 and filled[jj, ii]:
                            cell[j, i] = (*OL, 255); break
        sheet[r * 24:(r + 1) * 24, c * 16:(c + 1) * 16] = cell
Image.fromarray(sheet, 'RGBA').save(os.path.join(OUT, 'survivors.png'))

# infected on the street: 2 frames, 8x10, dark and hunched
inf = np.zeros((10, 16, 4), np.uint8)
INF = [["..hh....", ".hssh...", "..hh....", ".cccc...", "ccccc...", "c.cc.c..", "..cc....", ".c..c...", ".c..c...", "k...k..."],
       ["..hh....", ".hssh...", "..hh....", ".cccc...", ".ccccc..", "c.cc..c.", "..cc....", "..cc....", ".c.c....", ".k..k..."]]
pal = dict(h=(70, 72, 66), s=(120, 128, 112), c=(40, 42, 40), k=(26, 26, 26))
for f, rows in enumerate(INF):
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch != '.':
                inf[j, f * 8 + i, :3] = pal[ch]; inf[j, f * 8 + i, 3] = 255
Image.fromarray(inf, 'RGBA').save(os.path.join(OUT, 'infected.png'))

# props: iron pipe icon (8x8) for the hand-over
pipe = np.zeros((8, 8, 4), np.uint8)
for k in range(7):
    pipe[6 - k, k + 1] = (170, 174, 182, 255)
    pipe[7 - k, k + 1] = (90, 92, 98, 255)
Image.fromarray(pipe, 'RGBA').save(os.path.join(OUT, 'pipe.png'))

# flame: 4 frames 11x14
fr = random.Random(9)
flames = np.zeros((14, 11 * 4, 4), np.uint8)
for f in range(4):
    for y in range(14):
        t = y / 13.0
        half = int(0.6 + 3.4 * math.sin(t * math.pi * 0.5) ** 1.4)
        sway = int(round(math.sin(f * 1.6 + y * 0.7) * (1 - t) * 1.6))
        for x in range(-half, half + 1):
            if (abs(x) == half and fr.random() < 0.45) or (y < 3 and fr.random() < 0.4):
                continue
            inner = abs(x) < half * 0.5 and t > 0.35
            col = (255, 222, 120) if inner else (255, 132, 48)
            if t < 0.2:
                col = (255, 96, 40)
            xx = 5 + x + sway
            if 0 <= xx < 11:
                flames[y, f * 11 + xx] = (*col, 255)
Image.fromarray(flames, 'RGBA').save(os.path.join(OUT, 'flame.png'))


def foot(x, y, w, h, strip=6):
    return [x, y + h - strip, w, strip]


data = {
    'margin': M, 'size': [W, H], 'offset': [OX, OY], 'roof': [RX0, RY0, RX1, RY1],
    'campfire': [fx, fy],
    'parallax': {'street': 0.55, 'neighbours': 0.8, 'roof': 1.0},
    'lights': [
        {'name': 'campfire', 'pos': [fx, fy - 4], 'radius': 110, 'color': [1.0, 0.58, 0.28], 'energy': 1.6, 'shadow': True, 'flicker': 0.22},
        {'name': 'stove', 'pos': [296, 98], 'radius': 40, 'color': [1.0, 0.45, 0.22], 'energy': 0.7, 'shadow': False, 'flicker': 0.3},
        {'name': 'work_lamp', 'pos': [259, 72], 'radius': 58, 'color': [1.0, 0.80, 0.52], 'energy': 1.1, 'shadow': False, 'flicker': 0.04},
        {'name': 'watch_lantern', 'pos': [496, 198], 'radius': 64, 'color': [1.0, 0.78, 0.45], 'energy': 1.1, 'shadow': False, 'flicker': 0.08},
    ],
    'street_lights': [
        {'name': 'burning_car', 'pos': list(BURNING_CAR), 'radius': 120, 'color': [1.0, 0.5, 0.22], 'energy': 2.2, 'flicker': 0.3},
    ],
    'neighbour_lights': [
        {'name': 'far_fire', 'pos': list(NB_FIRE), 'radius': 50, 'color': [1.0, 0.55, 0.25], 'energy': 1.0, 'flicker': 0.35},
    ],
    'bulbs': [[x, y + 3] for (x, y) in bulbs],
    'occluders': [foot(128, 62, 60, 48), foot(208, 74, 54, 28), foot(282, 76, 28, 28), foot(126, 146, 18, 64),
                  foot(416, 66, 48, 26), foot(416, 102, 48, 26), foot(486, 74, 20, 32), foot(452, 204, 50, 42, 10),
                  foot(296, 218, 22, 12, 5), foot(346, 220, 22, 12, 5), foot(184, 248, 30, 22), foot(148, 252, 14, 11, 4)],
    'infected_paths': [[[-20, 22], [660, 30]], [[620, 380], [596, 60]], [[548, 390], [612, 268]], [[100, 380], [96, 300]]],
    'door': [158, 112],
}
json.dump(data, open(os.path.join(OUT, 'scene.json'), 'w'), indent=1)
print('exported')

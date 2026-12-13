"""Mood demo v3 (2026-12-13): life moves indoors. Two 480x270 areas, shown 2x on a 960x540 screen:
- inside.png: the top floor of the building, where the crew lives and the hero crafts
  (stairs up to the roof, workbench wall, stove, shelf, table, beds, the front door)
- roof.png: the roof, only for what needs the sky: rain collector, comms tower, vegetable beds
Each has an _emissive.png (window light, embers, the tower's red lamp) and scene.json lists
lights, door, and the spots people stand at. PixelLab sprites (bench, collector, people) are
placed by the engine.
Usage: python3 scene_home_export.py <out_dir>"""
import math, random, sys, os, json
import numpy as np
from PIL import Image

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
W, H = 480, 270
rng = random.Random(13)
OL = (20, 19, 22)


class Layer:
    def __init__(self):
        self.rgb = np.zeros((H, W, 3), float)
        self.a = np.zeros((H, W), float)
        self.em = np.zeros((H, W, 3), float)
        self.em_a = np.zeros((H, W), float)


L = None


def C(c): return np.array(c, float)
def lighten(c, d): return tuple(int(max(0, min(255, v + d))) for v in c)


def rect(x, y, w, h, col, a=1.0):
    x0, y0, x1, y1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
    if x1 > x0 and y1 > y0:
        L.rgb[y0:y1, x0:x1] = L.rgb[y0:y1, x0:x1] * (1 - a) + C(col) * a
        L.a[y0:y1, x0:x1] = 1.0


def px(x, y, col, a=1.0):
    if 0 <= x < W and 0 <= y < H:
        L.rgb[y, x] = L.rgb[y, x] * (1 - a) + C(col) * a
        L.a[y, x] = 1.0


def glow(x, y, col, a=1.0):
    if 0 <= x < W and 0 <= y < H:
        L.em[y, x] = C(col)
        L.em_a[y, x] = a


def glow_rect(x, y, w, h, col, a=1.0):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            glow(xx, yy, col, a)


def ellipse(cx, cy, rx, ry, col, a=1.0):
    for yy in range(-ry, ry + 1):
        for xx in range(-rx, rx + 1):
            if (xx / max(rx, .5)) ** 2 + (yy / max(ry, .5)) ** 2 <= 1:
                px(cx + xx, cy + yy, col, a)


def shadow(x, y, w, h, a=0.4):
    x0, y0, x1, y1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
    if x1 > x0 and y1 > y0:
        L.rgb[y0:y1, x0:x1] *= (1 - a)


def outline(x, y, w, h, col=OL):
    rect(x, y, w, 1, col); rect(x, y + h - 1, w, 1, col); rect(x, y, 1, h, col); rect(x + w - 1, y, 1, h, col)


def box(x, y, w, top_h, front_h, top, front, sh=True, tex=0.0):
    if sh:
        shadow(x + 3, y + 3, w, top_h + front_h, 0.35)
    rect(x, y, w, top_h, top)
    rect(x, y, w, 1, lighten(top, 24))
    rect(x, y + top_h, w, front_h, front)
    rect(x, y + top_h, w, 1, lighten(front, -18))
    if tex:
        for yy in range(y, y + top_h + front_h):
            for xx in range(x, x + w):
                if rng.random() < tex:
                    px(xx, yy, lighten(top if yy < y + top_h else front, rng.choice([-12, 10])))
    outline(x - 1, y - 1, w + 2, top_h + front_h + 2)


def speckle(x, y, w, h, cols, n):
    for _ in range(n):
        px(rng.randrange(x, x + w), rng.randrange(y, y + h), rng.choice(cols))


def save(layer, name, colors=96):
    rgb = np.clip(layer.rgb, 0, 255).astype(np.uint8)
    q = Image.fromarray(rgb, 'RGB').quantize(colors=colors, method=Image.Quantize.MEDIANCUT,
                                             dither=Image.Dither.NONE).convert('RGB')
    Image.fromarray(np.dstack([np.array(q), (np.clip(layer.a, 0, 1) * 255).astype(np.uint8)]), 'RGBA').save(os.path.join(OUT, name + '.png'))
    em = np.dstack([np.clip(layer.em, 0, 255).astype(np.uint8), (layer.em_a * 255).astype(np.uint8)])
    Image.fromarray(em, 'RGBA').save(os.path.join(OUT, name + '_emissive.png'))


# ================================================================ inside (top floor)
inside = Layer()
L = inside
WALL_Y = 58          # floor starts here; the back wall's face is above it
# floor: worn planks, 8px rows, staggered joints
for y in range(WALL_Y, H, 8):
    shift = rng.randrange(0, 40)
    for x in range(-shift, W, 48):
        base = rng.choice([(112, 82, 58), (104, 76, 54), (118, 88, 62), (98, 72, 50)])
        rect(x, y, 48, 8, base)
        rect(x, y, 48, 1, lighten(base, 14))
        rect(x + 47, y, 1, 8, (70, 50, 36))
    rect(0, y + 7, W, 1, (74, 54, 38))
speckle(0, WALL_Y, W, H - WALL_Y, [(84, 62, 44), (128, 98, 70), (92, 70, 52)], 500)
for (cx, cy, r) in [(250, 230, 16), (90, 200, 10)]:          # water stains
    ellipse(cx, cy, r, r // 2, (86, 66, 50), 0.5)
# back wall face: stained plaster, skirting, top cap
rect(0, 0, W, WALL_Y, (150, 142, 128))
for y in range(8, WALL_Y):
    k = (y - 8) / (WALL_Y - 8)
    L.rgb[y, :] *= (0.88 + 0.12 * k)
speckle(0, 8, W, WALL_Y - 8, [(136, 128, 114), (160, 152, 138), (124, 116, 104)], 900)
for x0 in (70, 190, 440):                                   # damp streaks
    for k in range(rng.randrange(14, 30)):
        px(x0 + rng.randrange(-2, 3), 9 + k, (120, 112, 98))
rect(0, 0, W, 8, (60, 56, 52)); rect(0, 7, W, 1, (40, 38, 36))   # wall top (cut view)
rect(0, WALL_Y - 4, W, 4, (96, 74, 54)); rect(0, WALL_Y - 4, W, 1, (124, 98, 72))   # skirting
shadow(0, WALL_Y, W, 6, 0.3)
# side walls (cut tops)
for x in (0, W - 8):
    rect(x, 0, 8, H, (60, 56, 52)); rect(x + (7 if x == 0 else 0), 8, 1, H - 8, (40, 38, 36))
shadow(8, WALL_Y, 5, H - WALL_Y, 0.25); shadow(W - 13, WALL_Y, 5, H - WALL_Y, 0.2)
# stairs up to the roof (back-left): an opening with steps going up and away
rect(20, 10, 46, WALL_Y - 6, (40, 36, 34))
for i in range(7):
    y = WALL_Y - 6 - (i + 1) * 6
    c = lighten((92, 86, 80), -i * 7)
    rect(22, y, 42, 5, c); rect(22, y, 42, 1, lighten(c, 16))
outline(19, 9, 48, WALL_Y - 4)
rect(16, WALL_Y - 2, 54, 3, (84, 80, 74))
# window A and B: boarded, light leaks through the gaps (emissive)
WINDOWS = [(200, 16, 52, 30), (304, 16, 52, 30)]
for (x, y, w, h) in WINDOWS:
    rect(x - 3, y - 3, w + 6, h + 6, (96, 90, 82)); outline(x - 4, y - 4, w + 8, h + 8)
    rect(x, y, w, h, (176, 196, 208))
    glow_rect(x, y, w, h, (214, 226, 232), 0.9)
    for k, by in enumerate(range(y + 1, y + h - 2, 7)):
        tilt = (k % 2) * 2 - 1
        for xx in range(x - 4, x + w + 4):
            yy = by + int(tilt * (xx - x) / w * 2)
            rect(xx, yy, 1, 5, (118, 86, 58)); px(xx, yy, (146, 108, 74))
            for q in range(5):
                if 0 <= yy + q < H and 0 <= xx < W:
                    L.em_a[yy + q, xx] = 0
        rect(x + 4, by + 2, 1, 1, (60, 60, 64)); rect(x + w - 5, by + 2, 1, 1, (60, 60, 64))   # nails
# tool wall above the bench: pegboard with a saw, hammer, wrench, coil of wire
rect(112, 12, 66, 36, (124, 96, 66)); outline(111, 11, 68, 38)
for yy in range(15, 46, 4):
    for xx in range(115, 176, 4):
        px(xx, yy, (92, 70, 48))
rect(118, 18, 22, 6, (176, 180, 186)); rect(136, 18, 5, 6, (110, 78, 50))   # saw
rect(146, 16, 3, 16, (110, 78, 50)); rect(143, 16, 9, 4, (90, 92, 98))       # hammer
rect(158, 18, 3, 14, (150, 154, 160)); rect(156, 16, 7, 4, (150, 154, 160))   # wrench
ellipse(124, 38, 6, 5, (166, 120, 70)); ellipse(124, 38, 3, 2, (124, 96, 66))  # wire coil
rect(164, 36, 10, 8, (180, 60, 48)); outline(163, 35, 12, 10)                 # first-aid tin
# front door (back-right), shut; the engine swaps in an open door
DOOR = (402, 12, 34, WALL_Y - 10)
rect(DOOR[0] - 3, DOOR[1] - 3, DOOR[2] + 6, DOOR[3] + 3, (86, 80, 74)); outline(DOOR[0] - 4, DOOR[1] - 4, DOOR[2] + 8, DOOR[3] + 5)
rect(*DOOR, (98, 74, 54))
for k in range(4):
    rect(DOOR[0] + 2, DOOR[1] + 4 + k * 10, DOOR[2] - 4, 7, (110, 84, 60))
rect(DOOR[0] + DOOR[2] - 7, DOOR[1] + 22, 3, 3, (176, 168, 120))
rect(DOOR[0] - 2, DOOR[1] + 18, DOOR[2] + 4, 4, (80, 82, 88))                 # bar across
rect(380, 12, 14, 26, (170, 160, 130)); outline(379, 11, 16, 28)              # a calendar, days crossed
for k in range(8):
    rect(382 + (k % 3) * 4, 16 + (k // 3) * 6, 3, 1, (150, 50, 40))
# stove: an oil-drum stove, flue up the wall (left of the bench)
rect(80, 8, 4, 58, (64, 64, 68)); rect(80, 8, 1, 58, (90, 90, 96))
box(66, 62, 32, 14, 16, (70, 72, 76), (52, 54, 58))
ellipse(82, 68, 8, 4, (40, 40, 44)); ellipse(82, 68, 5, 2, (60, 58, 56))
for (dx, dy) in [(-6, 22), (-2, 24), (2, 23), (6, 22), (0, 26)]:
    glow(82 + dx, 62 + dy, (255, 130, 50))
rect(76, 80, 12, 4, (24, 20, 18))
STOVE = (82, 84)
# shelf along the left wall: cans, jars, bottles, scrap
box(12, 96, 22, 112, 6, (110, 80, 54), (84, 60, 40))
for i, y in enumerate(range(102, 204, 12)):
    rect(14, y, 18, 1, (78, 56, 36))
    for j in range(3):
        col = [(168, 168, 160), (176, 70, 54), (90, 120, 150), (150, 120, 70), (120, 150, 90)][(i + j) % 5]
        rect(15 + j * 6, y - 6, 4, 6, col); rect(15 + j * 6, y - 6, 4, 1, lighten(col, 30))
# crates and a sack of scrap by the bench
box(186, 70, 22, 10, 10, (136, 100, 62), (104, 74, 46))
rect(190, 74, 14, 1, (96, 70, 44))
ellipse(102, 112, 9, 6, (124, 116, 96)); ellipse(100, 110, 4, 2, (150, 142, 120))
for (x, y) in [(96, 106), (104, 112)]:
    rect(x, y, 4, 2, (150, 154, 160))
# rug, table, crates as stools, a candle (light)
rect(196, 140, 100, 62, (110, 58, 46)); outline(195, 139, 102, 64, (70, 36, 30))
for k in range(0, 100, 6):
    rect(196 + k, 143, 3, 56, (124, 70, 54))
rect(196, 140, 100, 3, (150, 120, 76)); rect(196, 199, 100, 3, (150, 120, 76))
box(222, 156, 48, 20, 8, (124, 92, 60), (96, 68, 44))
for (x, y) in [(208, 166), (276, 166)]:
    box(x, y, 12, 8, 6, (136, 100, 62), (104, 74, 46))
rect(230, 160, 8, 6, (190, 190, 180)); rect(244, 162, 10, 4, (150, 154, 160))   # plate, knife
rect(258, 158, 3, 6, (230, 220, 190)); glow(259, 157, (255, 210, 130)); glow(259, 156, (255, 236, 170))
CANDLE = (259, 156)
# beds: two mattresses with blankets (right side), and a lantern crate between them
for (bx, by, blanket) in [(392, 104, (88, 110, 80)), (392, 176, (120, 82, 74))]:
    shadow(bx + 3, by + 3, 66, 32, 0.3)
    rect(bx, by, 66, 32, (176, 168, 146)); outline(bx - 1, by - 1, 68, 34)
    rect(bx + 2, by + 2, 14, 28, (200, 194, 176))
    rect(bx + 20, by + 2, 44, 28, blanket); rect(bx + 20, by + 2, 44, 2, lighten(blanket, 26))
    for k in range(5):
        rect(bx + 24 + k * 8, by + 5, 1, 24, lighten(blanket, -20))
box(422, 146, 16, 10, 8, (136, 100, 62), (104, 74, 46))
rect(427, 141, 6, 6, (90, 92, 96)); glow(430, 143, (255, 214, 130)); glow(430, 144, (255, 230, 160))
LANTERN = (430, 143)
# bucket of rainwater, laundry line along the right
ellipse(352, 236, 9, 6, (80, 100, 120)); ellipse(352, 235, 7, 4, (60, 84, 110)); ellipse(350, 234, 3, 1, (130, 160, 180))
for x in range(330, 470):
    px(x, 74 + int(3 * math.sin((x - 330) / 140 * math.pi)), (50, 46, 42))
for (x, col) in [(344, (150, 60, 50)), (366, (90, 110, 140)), (440, (190, 180, 150))]:
    y = 75 + int(3 * math.sin((x - 330) / 140 * math.pi))
    rect(x, y, 10, 12, col); rect(x, y, 10, 1, lighten(col, 30)); outline(x - 1, y - 1, 12, 14)
save(inside, 'inside')

# open door: the same door swung in, dark stairwell behind
door_open = Layer()
L = door_open
rect(DOOR[0], DOOR[1], DOOR[2], DOOR[3], (26, 24, 24))
rect(DOOR[0], DOOR[1] + DOOR[3] - 6, DOOR[2], 6, (40, 38, 36))
rect(DOOR[0] + DOOR[2] - 4, DOOR[1], 8, DOOR[3] + 10, (98, 74, 54)); outline(DOOR[0] + DOOR[2] - 5, DOOR[1] - 1, 10, DOOR[3] + 12)
img = np.dstack([np.clip(L.rgb, 0, 255).astype(np.uint8), (L.a * 255).astype(np.uint8)])
x0, y0, x1, y1 = DOOR[0] - 2, DOOR[1] - 2, DOOR[0] + DOOR[2] + 6, DOOR[1] + DOOR[3] + 12
Image.fromarray(img[y0:y1, x0:x1], 'RGBA').save(os.path.join(OUT, 'door_open.png'))
DOOR_OPEN_AT = (x0, y0)

# ================================================================ roof
roof = Layer()
L = roof
PY = 18      # parapet depth at the top
# concrete tiles (16px)
for y in range(PY, H):
    for x in range(W):
        v = 96 + rng.randint(-5, 5)
        px(x, y, (v, v + 1, v - 3))
for x in range(0, W, 16):
    rect(x, PY, 1, H - PY, (78, 79, 75))
for y in range(PY, H, 16):
    rect(0, y, W, 1, (78, 79, 75))
for _ in range(20):
    cx, cy, r = rng.randrange(0, W), rng.randrange(PY, H), rng.randrange(4, 10)
    ellipse(cx, cy, r, max(2, r // 2), (72, 74, 68), 0.28)
for _ in range(10):
    x, y = rng.randrange(20, W - 20), rng.randrange(PY + 10, H - 10)
    for k in range(rng.randrange(6, 12)):
        px(x, y, (62, 62, 60)); x += rng.choice([-1, 0, 1]); y += rng.choice([0, 1])
for (cx, cy, r) in [(110, 236, 12), (300, 120, 8)]:
    ellipse(cx, cy, r, r // 2, (56, 72, 88), 0.85)
    ellipse(cx - r // 3, cy - 1, r // 3, 1, (100, 124, 140), 0.8)
# parapet: back wall face on top, low walls left/right/bottom (cut tops); beyond is just dark
rect(0, 0, W, PY, (120, 116, 108)); rect(0, 0, W, 4, (146, 142, 132)); rect(0, 4, W, 1, (96, 92, 86))
speckle(0, 5, W, PY - 5, [(108, 104, 98), (130, 126, 118)], 300)
shadow(0, PY, W, 6, 0.35)
for x in (0, W - 7):
    rect(x, 0, 7, H, (130, 126, 118)); rect(x + (6 if x == 0 else 0), 0, 1, H, (90, 86, 80))
rect(0, H - 6, W, 6, (130, 126, 118)); rect(0, H - 6, W, 1, (90, 86, 80))
shadow(7, PY, 4, H - PY, 0.25)
# stair hut (top-left): we came up through here
box(16, 4, 64, 30, 30, (96, 92, 88), (76, 72, 68), tex=0.06)
rect(36, 46, 22, 18, (30, 28, 26)); rect(36, 46, 22, 2, (56, 52, 48))
rect(52, 30, 6, 6, (80, 80, 84)); glow(55, 32, (255, 214, 130)); glow(55, 33, (255, 230, 160))
HUT_LAMP = (55, 32)
HUT_DOOR = (47, 70)
# rain collector spot (PixelLab sprite) + two blue drums and a hose
for (x, y) in [(150, 56), (170, 60)]:
    box(x, y, 16, 8, 14, (56, 92, 130), (44, 72, 104))
    ellipse(x + 8, y + 3, 5, 2, (40, 64, 92))
for x in range(126, 152):
    px(x, 74 + (x % 3 == 0), (40, 40, 44))
COLLECTOR = (124, 82)
# vegetable beds: four raised planters; lettuce, tomatoes, sprouts, potatoes
BEDS = [(150, 132), (232, 132), (150, 192), (232, 192)]
for i, (x, y) in enumerate(BEDS):
    box(x, y, 66, 30, 8, (110, 80, 54), (84, 60, 40))
    rect(x + 3, y + 3, 60, 24, (66, 48, 36))
    speckle(x + 3, y + 3, 60, 24, [(56, 40, 30), (80, 60, 44)], 120)
    for k in range(5):
        cx, cy = x + 9 + k * 12, y + 10 + (k % 2) * 8
        if i == 0:      # lettuce
            ellipse(cx, cy, 4, 3, (86, 140, 70)); ellipse(cx, cy - 1, 2, 1, (130, 186, 96))
        elif i == 1:    # tomatoes on canes
            rect(cx, cy - 10, 1, 14, (130, 100, 64))
            ellipse(cx, cy - 3, 4, 5, (60, 110, 56)); ellipse(cx - 1, cy - 5, 2, 2, (84, 140, 70))
            for (dx, dy) in [(-2, -1), (2, -4), (1, 1)]:
                px(cx + dx, cy + dy, (206, 60, 44)); px(cx + dx, cy + dy - 1, (240, 110, 80))
        elif i == 2:    # sprouts
            for dx in (-3, 0, 3):
                px(cx + dx, cy, (110, 170, 80)); px(cx + dx - 1, cy - 1, (140, 200, 100)); px(cx + dx + 1, cy - 1, (140, 200, 100))
        else:           # potato leaves
            ellipse(cx, cy, 3, 3, (70, 120, 60)); px(cx, cy - 2, (104, 160, 84))
    shadow(x + 66, y + 4, 3, 34, 0.25)
rect(224, 236, 8, 6, (90, 120, 100)); rect(222, 234, 4, 2, (90, 120, 100)); outline(223, 235, 10, 8)   # watering can
# comms tower (right): a lattice mast, guy wires, antennas, dish, solar panel and battery box
TX, TB, TT = 396, 168, 26      # mast x, base y, top y
for (ax, ay) in [(340, 120), (452, 118), (420, 234)]:
    for k in range(0, 101):
        x = round(TX + (ax - TX) * k / 100); y = round(TT + 30 + (ay - TT - 30) * k / 100)
        px(x, y, (40, 40, 42))
    rect(ax - 2, ay - 1, 5, 3, (70, 70, 74))
shadow(TX + 4, TB - 4, 40, 10, 0.35)
for y in range(TT, TB):
    half = 2 + int(5 * (y - TT) / (TB - TT))
    px(TX - half, y, (120, 122, 126)); px(TX + half, y, (100, 102, 106))
    if (y - TT) % 10 == 0:
        rect(TX - half, y, 2 * half + 1, 1, (110, 112, 116))
    elif (y - TT) % 10 < 9:
        k = ((y - TT) % 10) / 10
        px(round(TX - half + 2 * half * k), y, (90, 92, 96))
rect(TX - 9, TB - 2, 19, 4, (80, 80, 84)); outline(TX - 10, TB - 3, 21, 6)
ellipse(TX + 7, TT + 20, 6, 5, (176, 178, 180)); ellipse(TX + 7, TT + 20, 3, 2, (130, 132, 136))   # dish
rect(TX - 1, TT - 14, 2, 14, (140, 142, 146))                    # whip antenna
for k in range(3):
    rect(TX - 6, TT + 6 + k * 3, 12 - k * 4, 1, (150, 152, 156))  # yagi elements
rect(TX - 1, TT - 16, 3, 3, (120, 30, 26)); glow(TX, TT - 15, (255, 60, 40)); glow(TX + 1, TT - 15, (255, 90, 60))
TOWER_LAMP = (TX, TT - 15)
box(318, 150, 26, 14, 10, (70, 72, 76), (54, 56, 60))             # radio / battery box
rect(322, 153, 8, 4, (40, 46, 40)); glow(332, 155, (110, 255, 120)); glow(336, 155, (255, 180, 80))
RADIO_LED = (332, 155)
for x in range(344, TX - 9):
    px(x, 166, (36, 36, 38))
rect(420, 150, 22, 28, (40, 56, 84)); rect(420, 150, 22, 1, (90, 110, 140))   # solar panel
for j in range(1, 4):
    rect(420, 150 + j * 7, 22, 1, (30, 40, 60))
outline(419, 149, 24, 30)
for x in range(TX + 10, 420):
    px(x, 168, (36, 36, 38))
save(roof, 'roof')

data = {
    'size': [W, H], 'wall_y': WALL_Y,
    'inside': {
        'lights': [
            {'name': 'stove', 'pos': [STOVE[0], STOVE[1] - 4], 'radius': 70, 'color': [1.0, 0.5, 0.25], 'energy': 1.1, 'flicker': 0.25},
            {'name': 'candle', 'pos': [CANDLE[0], CANDLE[1] + 4], 'radius': 80, 'color': [1.0, 0.72, 0.4], 'energy': 1.2, 'flicker': 0.18},
            {'name': 'lantern', 'pos': [LANTERN[0], LANTERN[1] + 6], 'radius': 90, 'color': [1.0, 0.78, 0.48], 'energy': 1.1, 'flicker': 0.06},
        ],
        'windows': [[x + w // 2, y + h + 40] for (x, y, w, h) in WINDOWS],
        'door': [DOOR[0] + DOOR[2] // 2, WALL_Y + 4], 'door_open_at': list(DOOR_OPEN_AT),
        'bench_feet': [146, 92], 'hero_work': [146, 104], 'stairs': [43, WALL_Y + 6],
    },
    'roof': {
        'lights': [
            {'name': 'hut_lamp', 'pos': [HUT_LAMP[0], HUT_LAMP[1] + 30], 'radius': 70, 'color': [1.0, 0.78, 0.45], 'energy': 1.0, 'flicker': 0.05},
            {'name': 'tower_lamp', 'pos': list(TOWER_LAMP), 'radius': 40, 'color': [1.0, 0.25, 0.18], 'energy': 1.4, 'flicker': 0.0, 'blink': True},
            {'name': 'radio', 'pos': [RADIO_LED[0], RADIO_LED[1] + 6], 'radius': 34, 'color': [0.6, 1.0, 0.6], 'energy': 0.7, 'flicker': 0.1},
        ],
        'collector_feet': list(COLLECTOR), 'hut_door': list(HUT_DOOR), 'radio': [331, 176],
        'beds': [[x, y] for (x, y) in BEDS], 'tower_lamp': list(TOWER_LAMP),
    },
}
json.dump(data, open(os.path.join(OUT, 'scene.json'), 'w'), indent=1)
print('exported')

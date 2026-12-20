"""Mood demo v3 (2026-12-13, ruined 12/18): life moves indoors. Two 480x270 areas, shown 2x on a 960x540 screen:
- inside.png: the top floor of the building, where the crew lives and the hero crafts
  (stairs up to the roof, workbench wall, stove, shelf, table, beds, the front door)
- roof.png: the roof, only for what needs the sky: rain collector, comms tower, vegetable beds
12/18: far more wrecked ("too tidy"): sand blown in through broken windows, peeling plaster
over brick, a caved-in ceiling corner, broken planks; the roof ends at a broken parapet
with a sand-buried, ruined city seven floors below. Everything is graded toward dust.
Each has an _emissive.png (window light, embers, the tower's red lamp) and scene.json lists
lights, door, and the spots people stand at. PixelLab sprites (bench, collector, people) are
placed by the engine.
12/20 --big: the furniture sized to the 30px people (bench 72px wide, stove, table, crates),
for the 3x close-up demo; the engine then draws a code bench instead of the PixelLab one.
--game: like --big, without the stove, vegetable beds, comms tower, radio box and panel (built in the game).
Usage: python3 scene_home_export.py <out_dir> [--big | --game]"""
import math, random, sys, os, json
import numpy as np
from PIL import Image

OUT = sys.argv[1]
BIG = '--big' in sys.argv or '--game' in sys.argv
GAME = '--game' in sys.argv   # 12/20: the game's own rooms: buildable things left out, the game draws them where built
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


SAND = [(176, 150, 104), (164, 138, 94), (190, 166, 118), (152, 128, 88)]
DUST = np.array([150.0, 134.0, 104.0])


def grade(rgb, amount=0.38, tint=0.14):
    """Bleach and dust everything: pull saturation down, push toward sand grey."""
    grey = rgb.mean(axis=2, keepdims=True)
    out = rgb * (1 - amount) + grey * amount
    return out * (1 - tint) + DUST * tint


def sand_drift(cx, cy, rx, ry, a=1.0):
    """A low drift of sand with wind ripples."""
    for yy in range(-ry, ry + 1):
        for xx in range(-rx, rx + 1):
            d = (xx / max(rx, .5)) ** 2 + (yy / max(ry, .5)) ** 2
            if d <= 1 and rng.random() > d ** 3 * 0.9:
                c = SAND[0] if (xx + yy * 3 + 400) % 9 > 1 else SAND[1]
                if (cx + xx + 2 * (cy + yy)) % 11 == 0:
                    c = SAND[2]
                px(cx + xx, cy + yy, c, a * (1.0 if d < 0.6 else 0.7))


def rubble(cx, cy, n, spread, cols=((118, 114, 106), (96, 92, 86), (140, 134, 124), (84, 72, 62))):
    for _ in range(n):
        x = cx + int(rng.gauss(0, spread)); y = cy + int(rng.gauss(0, spread * 0.6))
        w = rng.randrange(2, 7); h = rng.randrange(2, 5); c = rng.choice(cols)
        rect(x, y, w, h, c); rect(x, y, w, 1, lighten(c, 18)); px(x + w, y + h, (40, 38, 36))


def crack(x, y, n, col=(70, 66, 60)):
    for _ in range(n):
        px(x, y, col)
        x += rng.choice([-1, 0, 1, 1]); y += rng.choice([1, 1, 0, -1])


def brick_patch(x, y, w, h):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            row = (yy - y) // 4
            if (yy - y) % 4 == 3 or (xx - x + (row % 2) * 4) % 8 == 7:
                c = (104, 92, 80)
            else:
                c = rng.choice([(146, 84, 62), (132, 76, 58), (156, 96, 70)])
            px(xx, yy, c)


def save(layer, name, colors=96):
    layer.rgb = grade(layer.rgb)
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
# floor: worn planks, 8px rows, staggered joints; some planks gone, concrete below
for y in range(WALL_Y, H, 8):
    shift = rng.randrange(0, 40)
    for x in range(-shift, W, 48):
        base = rng.choice([(104, 80, 60), (96, 74, 56), (110, 86, 64), (90, 70, 54)])
        rect(x, y, 48, 8, base)
        rect(x, y, 48, 1, lighten(base, 12))
        rect(x + 47, y, 1, 8, (64, 48, 38))
        if rng.random() < 0.035:     # a missing plank
            rect(x + 2, y + 1, 44, 6, (58, 56, 54)); speckle(x + 2, y + 1, 44, 6, [(70, 68, 64), (48, 46, 44)], 30)
            rect(x + 2, y + 1, 44, 1, (36, 34, 32))
        elif rng.random() < 0.08:    # a split plank
            for k in range(rng.randrange(10, 30)):
                px(x + 4 + k, y + 3 + (k // 7) % 2, (60, 46, 36))
    rect(0, y + 7, W, 1, (68, 52, 40))
speckle(0, WALL_Y, W, H - WALL_Y, [(84, 66, 50), (120, 96, 72), (92, 74, 58), (140, 124, 96)], 900)
for (cx, cy, r) in [(250, 232, 22), (96, 196, 14), (330, 120, 12)]:          # water stains
    ellipse(cx, cy, r, r // 2, (78, 62, 50), 0.5)
# back wall face: plaster falling off in sheets, bare brick under it
rect(0, 0, W, WALL_Y, (140, 132, 116))
for y in range(8, WALL_Y):
    k = (y - 8) / (WALL_Y - 8)
    L.rgb[y, :] *= (0.84 + 0.16 * k)
speckle(0, 8, W, WALL_Y - 8, [(124, 116, 102), (150, 142, 126), (112, 104, 92)], 1300)
for (bx, by, bw, bh) in [(92, 22, 18, 22), (178, 30, 20, 18), (270, 14, 26, 30), (366, 34, 16, 14), (452, 12, 16, 30)]:
    brick_patch(bx, by, bw, bh)
    outline(bx - 1, by - 1, bw + 2, bh + 2, (98, 90, 80))
for (x0, y0) in [(70, 9), (190, 9), (300, 12), (444, 9), (130, 40)]:   # cracks and damp streaks
    crack(x0, y0, rng.randrange(18, 40))
for x0 in (60, 240, 420):
    for k in range(rng.randrange(20, 40)):
        px(x0 + rng.randrange(-2, 3), 9 + k, (104, 96, 84))
rect(276, 10, 30, 16, (54, 50, 46), 0.35)                                  # scorch
for k in range(11):                                                       # tally marks: days survived
    rect(318 + k * 3 + (k // 5) * 3, 46, 1, 7, (52, 46, 42))
rect(0, 0, W, 8, (54, 50, 46)); rect(0, 7, W, 1, (36, 34, 32))           # wall top (cut view)
for x in range(0, W, 5):
    if rng.random() < 0.35:
        rect(x, 7 + rng.randrange(0, 3), rng.randrange(2, 5), 2, (54, 50, 46))  # broken edge
rect(0, WALL_Y - 4, W, 4, (88, 68, 52)); rect(0, WALL_Y - 4, W, 1, (110, 88, 66))   # skirting
shadow(0, WALL_Y, W, 6, 0.35)
for x in (0, W - 8):
    rect(x, 0, 8, H, (54, 50, 46)); rect(x + (7 if x == 0 else 0), 8, 1, H - 8, (36, 34, 32))
shadow(8, WALL_Y, 5, H - WALL_Y, 0.25); shadow(W - 13, WALL_Y, 5, H - WALL_Y, 0.2)
# stairs up to the roof (back-left): an opening, steps chipped, sand on the treads
rect(20, 10, 46, WALL_Y - 6, (36, 32, 30))
for i in range(7):
    y = WALL_Y - 6 - (i + 1) * 6
    c = lighten((88, 82, 76), -i * 7)
    rect(22, y, 42, 5, c); rect(22, y, 42, 1, lighten(c, 14))
    rect(22 + rng.randrange(0, 30), y, rng.randrange(4, 10), 2, SAND[1])
    if rng.random() < 0.5:
        rect(22 + rng.randrange(0, 36), y + 3, 4, 2, (30, 28, 26))
outline(19, 9, 48, WALL_Y - 4)
rect(16, WALL_Y - 2, 54, 3, (80, 76, 70))
# window A boarded; window B smashed: glass gone, a few boards hanging, sand pouring in
WINDOWS = [(200, 16, 52, 30), (304, 16, 52, 30)]
for wi, (x, y, w, h) in enumerate(WINDOWS):
    rect(x - 3, y - 3, w + 6, h + 6, (90, 84, 76)); outline(x - 4, y - 4, w + 8, h + 8)
    rect(x, y, w, h, (196, 184, 150))                                      # dusty sky
    glow_rect(x, y, w, h, (236, 222, 186), 0.9)
    boards = range(y + 1, y + h - 2, 7) if wi == 0 else [y + 3, y + 17]
    for k, by in enumerate(boards):
        tilt = (k % 2) * 2 - 1 if wi == 0 else (k + 1) * 3
        for xx in range(x - 4, x + (w + 4 if wi == 0 else w // 2)):
            yy = by + int(tilt * (xx - x) / w * 2)
            rect(xx, yy, 1, 5, (110, 82, 58)); px(xx, yy, (134, 102, 72))
            for q in range(5):
                if 0 <= yy + q < H and 0 <= xx < W:
                    L.em_a[yy + q, xx] = 0
    if wi == 1:
        for (gx, gy) in [(x + 2, y + h - 3), (x + w - 6, y + 2), (x + w - 3, y + h - 6)]:
            rect(gx, gy, 3, 2, (170, 190, 196))                            # glass teeth
        rect(x, y + h - 4, w, 4, SAND[0]); rect(x, y + h - 4, w, 1, SAND[2])
# sand blown in under the broken window, a drift across the floor
for k in range(10):
    sand_drift(330 - k * 3, 62 + k * 4, 34 - k, 5 + k // 3, 0.9)
sand_drift(300, 108, 40, 10, 0.8)
sand_drift(460, 250, 30, 14); sand_drift(30, 72, 18, 6)
# tool wall above the bench
rect(112, 12, 66, 36, (112, 88, 62)); outline(111, 11, 68, 38)
for yy in range(15, 46, 4):
    for xx in range(115, 176, 4):
        px(xx, yy, (84, 64, 46))
rect(118, 18, 22, 6, (160, 160, 158)); rect(136, 18, 5, 6, (100, 72, 48))   # saw
rect(146, 16, 3, 16, (100, 72, 48)); rect(143, 16, 9, 4, (84, 84, 88))      # hammer
rect(158, 18, 3, 14, (136, 136, 140)); rect(156, 16, 7, 4, (136, 136, 140))  # wrench
ellipse(124, 38, 6, 5, (150, 108, 68)); ellipse(124, 38, 3, 2, (112, 88, 62))  # wire coil
rect(164, 36, 10, 8, (150, 60, 48)); outline(163, 35, 12, 10)                # first-aid tin
# front door (back-right): barred, patched with a steel sheet
DOOR = (402, 12, 34, WALL_Y - 10)
rect(DOOR[0] - 3, DOOR[1] - 3, DOOR[2] + 6, DOOR[3] + 3, (80, 74, 68)); outline(DOOR[0] - 4, DOOR[1] - 4, DOOR[2] + 8, DOOR[3] + 5)
rect(*DOOR, (90, 68, 52))
for k in range(4):
    rect(DOOR[0] + 2, DOOR[1] + 4 + k * 10, DOOR[2] - 4, 7, (100, 76, 56))
rect(DOOR[0] + 4, DOOR[1] + 26, 18, 14, (110, 104, 96)); outline(DOOR[0] + 3, DOOR[1] + 25, 20, 16)
for (rx, ry) in [(DOOR[0] + 6, DOOR[1] + 28), (DOOR[0] + 19, DOOR[1] + 28), (DOOR[0] + 6, DOOR[1] + 37), (DOOR[0] + 19, DOOR[1] + 37)]:
    px(rx, ry, (60, 58, 56))
rect(DOOR[0] + DOOR[2] - 7, DOOR[1] + 22, 3, 3, (150, 140, 100))
rect(DOOR[0] - 2, DOOR[1] + 18, DOOR[2] + 4, 4, (74, 74, 78))                # bar across
rect(380, 12, 14, 26, (150, 140, 116)); outline(379, 11, 16, 28)             # calendar, days crossed
for k in range(8):
    rect(382 + (k % 3) * 4, 16 + (k // 3) * 6, 3, 1, (130, 50, 40))
# stove: an oil-drum stove, flue up the wall
if GAME:
    STOVE = (77, 90)   # built in the game
elif not BIG:
    rect(80, 8, 4, 58, (60, 58, 60)); rect(80, 8, 1, 58, (84, 82, 84))
    box(66, 62, 32, 14, 16, (66, 64, 64), (50, 48, 48))
    ellipse(82, 68, 8, 4, (38, 36, 36)); ellipse(82, 68, 5, 2, (56, 52, 50))
    for (dx, dy) in [(-6, 22), (-2, 24), (2, 23), (6, 22), (0, 26)]:
        glow(82 + dx, 62 + dy, (255, 130, 50))
    rect(76, 80, 12, 4, (24, 20, 18))
    rubble(70, 98, 6, 6, cols=((40, 38, 36), (60, 56, 52)))                     # ash and cinders
    STOVE = (82, 84)
else:   # a bigger drum stove with a kettle; the flue climbs the wall
    rect(74, 6, 6, 60, (60, 58, 60)); rect(74, 6, 2, 60, (84, 82, 84)); rect(70, 30, 14, 3, (70, 68, 68))
    box(56, 58, 42, 18, 22, (66, 64, 64), (50, 48, 48))
    ellipse(77, 66, 12, 6, (38, 36, 36)); ellipse(77, 66, 8, 3, (56, 52, 50))
    rect(62, 61, 8, 6, (110, 108, 104)); rect(63, 59, 5, 2, (130, 128, 124)); rect(70, 62, 3, 1, (110, 108, 104))   # kettle
    rect(68, 82, 18, 8, (24, 20, 18)); outline(67, 81, 20, 10, (40, 38, 36))
    for (dx, dy) in [(-6, 22), (-2, 24), (2, 23), (6, 22), (0, 26), (-4, 26), (4, 27)]:
        glow(77 + dx, 64 + dy, (255, 130, 50))
    rubble(64, 104, 8, 6, cols=((40, 38, 36), (60, 56, 52)))
    STOVE = (77, 90)
# shelf along the left wall: half empty now
box(12, 96, 22, 112, 6, (100, 74, 52), (78, 56, 40))
for i, y in enumerate(range(102, 204, 12)):
    rect(14, y, 18, 1, (72, 52, 36))
    for j in range(3):
        if rng.random() < 0.45:
            continue
        col = [(150, 150, 144), (150, 70, 54), (84, 108, 130), (136, 110, 70), (108, 130, 84)][(i + j) % 5]
        rect(15 + j * 6, y - 6, 4, 6, col); rect(15 + j * 6, y - 6, 4, 1, lighten(col, 26))
# crates and a sack of scrap by the bench
if not BIG:
    box(186, 70, 22, 10, 10, (124, 92, 60), (96, 70, 46))
    rect(190, 74, 14, 1, (88, 64, 42))
    ellipse(102, 112, 9, 6, (114, 106, 90)); ellipse(100, 110, 4, 2, (138, 130, 112))
    for (x, y) in [(96, 106), (104, 112)]:
        rect(x, y, 4, 2, (136, 136, 140))
else:   # the workbench itself (72px), crates stacked by it, a sack of scrap
    BX, BY = 110, 60
    shadow(BX + 4, BY + 4, 72, 36, 0.35)
    for x in (BX + 2, BX + 66):
        rect(x, BY + 26, 5, 12, (70, 50, 36))
    box(BX, BY, 72, 22, 12, (128, 96, 62), (98, 72, 48), sh=False, tex=0.05)
    for k in range(1, 4):
        rect(BX + k * 18, BY + 1, 1, 21, (110, 82, 54))
    rect(BX + 6, BY + 6, 18, 5, (150, 152, 156)); rect(BX + 6, BY + 6, 18, 1, (180, 182, 186))   # a steel plate
    rect(BX + 30, BY + 4, 4, 14, (100, 72, 48)); rect(BX + 27, BY + 3, 10, 4, (84, 84, 88))        # hammer
    rect(BX + 44, BY + 8, 20, 3, (140, 140, 144)); rect(BX + 44, BY + 12, 14, 3, (110, 112, 116))   # pipes
    rect(BX + 60, BY + 2, 9, 7, (70, 72, 76)); rect(BX + 61, BY + 3, 7, 2, (100, 102, 106))       # vice
    rect(BX + 8, BY + 24, 10, 6, (70, 54, 40)); rect(BX + 40, BY + 24, 16, 6, (70, 54, 40))       # drawers
    rect(BX + 12, BY + 26, 2, 1, (150, 140, 100)); rect(BX + 47, BY + 26, 2, 1, (150, 140, 100))
    box(190, 64, 30, 14, 14, (124, 92, 60), (96, 70, 46)); rect(194, 70, 22, 1, (88, 64, 42))
    box(194, 52, 22, 10, 10, (132, 100, 66), (100, 74, 48)); rect(197, 56, 16, 1, (88, 64, 42))
    ellipse(98, 116, 12, 8, (114, 106, 90)); ellipse(96, 113, 6, 3, (138, 130, 112))
    for (x, y) in [(90, 110), (100, 118), (104, 112)]:
        rect(x, y, 5, 2, (136, 136, 140))
# caved-in corner (bottom-left): the ceiling came down; a light shaft through the hole
RUBBLE = (70, 236)
ellipse(70, 240, 54, 26, (100, 96, 90))
rubble(70, 238, 120, 22)
for (x0, y0, x1, y1) in [(40, 226, 66, 214), (88, 230, 112, 222), (60, 250, 80, 240)]:      # rebar
    for k in range(25):
        px(x0 + (x1 - x0) * k // 24, y0 + (y1 - y0) * k // 24, (110, 70, 50))
rect(40, 212, 40, 8, (124, 118, 108)); rect(40, 212, 40, 1, (146, 140, 128)); outline(39, 211, 42, 10)  # a slab
sand_drift(70, 262, 50, 8)
for yy in range(210, 266):
    for xx in range(46, 100):
        d = abs((xx - 72) - (yy - 238) * 0.4)
        if d < 18:
            glow(xx, yy, (230, 214, 176), 0.22 * (1 - d / 18))
SHAFT = (72, 238)
# rug (torn, filthy), table, crates as stools, a candle (light)
rect(196, 140, 100, 62, (92, 56, 46)); outline(195, 139, 102, 64, (60, 36, 30))
for k in range(0, 100, 6):
    rect(196 + k, 143, 3, 56, (104, 66, 52))
rect(196, 140, 100, 3, (126, 104, 72)); rect(196, 199, 100, 3, (126, 104, 72))
for (x, y, w, h) in [(270, 180, 26, 22), (196, 186, 18, 16)]:      # torn away, planks show
    rect(x, y, w, h, (98, 76, 58)); rect(x, y, w, 1, (60, 46, 38))
sand_drift(240, 196, 26, 5, 0.7)
if not BIG:
    box(222, 156, 48, 20, 8, (112, 84, 58), (88, 64, 44))
    rect(222, 156, 10, 4, (90, 70, 50))                                # a chipped corner
    box(208, 166, 12, 8, 6, (124, 92, 60), (96, 70, 46))
    rect(276, 170, 14, 6, (96, 70, 46)); rect(278, 168, 10, 2, (124, 92, 60)); outline(275, 167, 16, 10)   # crate on its side
    rect(230, 160, 8, 6, (170, 168, 158)); rect(244, 162, 10, 4, (136, 136, 140))   # plate, knife
    rect(258, 158, 3, 6, (220, 210, 180)); glow(259, 157, (255, 210, 130)); glow(259, 156, (255, 236, 170))
    CANDLE = (259, 156)
else:   # a proper table and stools for people this size
    box(212, 148, 68, 28, 12, (112, 84, 58), (88, 64, 44))
    rect(212, 148, 12, 5, (90, 70, 50))
    for (x, y) in [(196, 160), (284, 158)]:
        box(x, y, 14, 10, 8, (124, 92, 60), (96, 70, 46))
    rect(226, 154, 12, 8, (170, 168, 158)); rect(228, 156, 8, 4, (140, 120, 90))   # plate of beans
    rect(244, 158, 14, 3, (136, 136, 140)); rect(262, 154, 6, 8, (150, 150, 144))  # knife, can
    rect(256, 150, 4, 9, (220, 210, 180)); glow(257, 149, (255, 210, 130)); glow(258, 149, (255, 210, 130)); glow(257, 148, (255, 236, 170))
    CANDLE = (257, 148)
# beds: two stained mattresses on the floor, one ripped, and a lantern crate between them
for bi, (bx, by, blanket) in enumerate([(392, 104, (84, 98, 76)), (392, 176, (110, 80, 70))]):
    shadow(bx + 3, by + 3, 66, 32, 0.3)
    rect(bx, by, 66, 32, (150, 140, 118)); outline(bx - 1, by - 1, 68, 34)
    ellipse(bx + 40, by + 20, 12, 7, (126, 110, 84), 0.7)
    rect(bx + 2, by + 2, 14, 28, (168, 160, 140))
    rect(bx + 20, by + 2, 44, 28, blanket); rect(bx + 20, by + 2, 44, 2, lighten(blanket, 22))
    for k in range(5):
        rect(bx + 24 + k * 8, by + 5, 1, 24, lighten(blanket, -20))
    if bi == 1:
        rect(bx + 6, by + 22, 12, 6, (196, 190, 170)); speckle(bx + 6, by + 22, 12, 6, [(220, 214, 196)], 10)   # stuffing
box(422, 146, 16, 10, 8, (124, 92, 60), (96, 70, 46))
rect(427, 141, 6, 6, (84, 84, 88)); glow(430, 143, (255, 214, 130)); glow(430, 144, (255, 230, 160))
LANTERN = (430, 143)
# bucket of rainwater, laundry line, junk everywhere
ellipse(352, 236, 9, 6, (74, 90, 104)); ellipse(352, 235, 7, 4, (58, 76, 96)); ellipse(350, 234, 3, 1, (118, 140, 150))
for x in range(330, 470):
    px(x, 74 + int(3 * math.sin((x - 330) / 140 * math.pi)), (46, 42, 38))
for (x, col) in [(344, (130, 60, 50)), (366, (84, 100, 120)), (440, (164, 156, 132))]:
    y = 75 + int(3 * math.sin((x - 330) / 140 * math.pi))
    rect(x, y, 10, 12, col); rect(x, y, 10, 1, lighten(col, 24)); outline(x - 1, y - 1, 12, 14)
for _ in range(28):                                                # paper, cans, glass, plaster chunks
    x, y = rng.randrange(40, 470), rng.randrange(WALL_Y + 6, H - 6)
    kind = rng.random()
    if kind < 0.35:
        rect(x, y, 4, 3, (170, 164, 146)); px(x + 3, y, (140, 134, 118))
    elif kind < 0.6:
        rect(x, y, 3, 2, (128, 120, 108)); px(x, y, (150, 144, 132))
    elif kind < 0.8:
        px(x, y, (190, 206, 210)); px(x + 1, y + 1, (150, 170, 176))
    else:
        rect(x, y, 3, 3, (110, 104, 98)); px(x + 1, y, (150, 60, 40))
save(inside, 'inside')

# open door: the same door swung in, dark stairwell behind
door_open = Layer()
L = door_open
rect(DOOR[0], DOOR[1], DOOR[2], DOOR[3], (24, 22, 22))
rect(DOOR[0], DOOR[1] + DOOR[3] - 6, DOOR[2], 6, (38, 36, 34))
rect(DOOR[0], DOOR[1] + DOOR[3] - 3, DOOR[2], 3, SAND[1])
rect(DOOR[0] + DOOR[2] - 4, DOOR[1], 8, DOOR[3] + 10, (90, 68, 52)); outline(DOOR[0] + DOOR[2] - 5, DOOR[1] - 1, 10, DOOR[3] + 12)
L.rgb = grade(L.rgb)
img = np.dstack([np.clip(L.rgb, 0, 255).astype(np.uint8), (L.a * 255).astype(np.uint8)])
x0, y0, x1, y1 = DOOR[0] - 2, DOOR[1] - 2, DOOR[0] + DOOR[2] + 6, DOOR[1] + DOOR[3] + 12
Image.fromarray(img[y0:y1, x0:x1], 'RGBA').save(os.path.join(OUT, 'door_open.png'))
DOOR_OPEN_AT = (x0, y0)

# ================================================================ roof
roof = Layer()
L = roof
RX, RY = 352, 206          # the roof ends here (right and bottom); below it the city, 7 floors down
PY = 18
# --- the city far below first (it fills the whole canvas; the roof is drawn over it)
for y in range(H):
    for x in range(W):
        v = rng.randint(-6, 6)
        px(x, y, (128 + v, 112 + v, 82 + v))                        # sand-covered street
for _ in range(60):                                                 # dunes with wind ripples
    sand_drift(rng.randrange(340, W), rng.randrange(0, H), rng.randrange(10, 30), rng.randrange(3, 8), 0.8)
for _ in range(30):
    sand_drift(rng.randrange(0, W), rng.randrange(196, H), rng.randrange(10, 30), rng.randrange(3, 7), 0.8)
for y in range(0, H, 3):                                            # faded road paint, half buried
    if (y // 3) % 3 == 0:
        rect(410, y, 2, 2, (170, 160, 120), 0.6)
# a collapsed neighbour (right): roof slab cracked open, rooms showing, rubble spilling out
box(436, 10, 44, 120, 10, (98, 92, 86), (72, 68, 64))
rect(444, 30, 26, 40, (34, 30, 28)); rubble(456, 50, 30, 8)
for (x0, y0) in [(440, 20), (460, 80), (450, 110)]:
    crack(x0, y0, 30, (56, 52, 48))
rubble(430, 150, 60, 14)
for (x0, y0, x1, y1) in [(436, 130, 420, 148), (448, 132, 452, 156)]:
    for k in range(20):
        px(x0 + (x1 - x0) * k // 19, y0 + (y1 - y0) * k // 19, (110, 70, 50))
# a gutted building (bottom): no roof, broken floor slabs, a burnt-out room
box(150, 222, 150, 60, 8, (90, 84, 78), (66, 62, 58))
rect(160, 230, 60, 30, (30, 28, 28)); rect(230, 232, 60, 26, (44, 40, 38))
rubble(200, 246, 50, 18)
rect(160, 230, 60, 30, (20, 18, 18), 0.4)
for x in range(150, 300, 30):
    rect(x, 222, 4, 40, (106, 100, 92))                             # bare columns
# wrecks: cars half under sand, a bus on its side, a fallen pole, a dead tree
def wreck(x, y, w, h, col, buried=0.4):
    shadow(x + 2, y + 2, w, h, 0.4)
    rect(x, y, w, h, col); rect(x, y, w, 1, lighten(col, 20)); outline(x - 1, y - 1, w + 2, h + 2, (40, 34, 30))
    rect(x + 3, y + 2, w - 6, h // 3, (40, 42, 44))                 # glassless window
    speckle(x, y, w, h, [(110, 70, 46), (90, 56, 40)], w * h // 6)   # rust
    sand_drift(x + w // 2, y + h, int(w * 0.6), int(h * buried) + 2)
wreck(372, 40, 14, 24, (92, 104, 110)); wreck(392, 96, 14, 24, (120, 60, 48)); wreck(368, 160, 24, 14, (110, 104, 92))
wreck(386, 214, 60, 18, (150, 120, 60), 0.5)                       # the bus
rect(392, 218, 48, 4, (40, 40, 42))
wreck(20, 236, 24, 13, (80, 86, 92)); wreck(320, 248, 14, 20, (100, 90, 80))
for k in range(56):                                                 # fallen power pole and its wire
    px(360 + k, 186 - k // 3, (70, 56, 44)); px(360 + k, 187 - k // 3, (56, 44, 36))
for x in range(340, 480, 2):
    px(x, 190 + int(4 * math.sin(x / 9)), (40, 38, 36))
for (dx, dy) in [(0, 0), (-3, -2), (3, -3), (-5, -5), (5, -6), (-1, -7), (2, -9)]:   # dead tree
    px(462 + dx, 246 + dy, (66, 52, 40))
rect(461, 238, 2, 12, (66, 52, 40))
# lower roofs of the blocks around: closer to us than the street, so drawn lighter
def low_roof(x, y, w, h, top, broken=True):
    shadow(x + 6, y + 6, w, h, 0.45)
    rect(x, y, w, h, top); rect(x, y, w, 2, lighten(top, 16)); outline(x - 1, y - 1, w + 2, h + 2, (44, 40, 36))
    speckle(x, y, w, h, [lighten(top, -12), lighten(top, 10)], w * h // 8)
    if broken:
        hx, hy = x + rng.randrange(4, max(5, w - 24)), y + rng.randrange(4, max(5, h - 16))
        rect(hx, hy, 20, 12, (26, 24, 22)); rubble(hx + 10, hy + 8, 12, 5)
        crack(hx - 6, hy - 4, 20, (60, 56, 50))
    sand_drift(x + w // 3, y + h // 2, w // 4, h // 6, 0.9)
low_roof(404, 232, 76, 40, (106, 100, 92))
ellipse(452, 246, 9, 6, (96, 72, 56)); rect(444, 254, 16, 4, (70, 58, 50))          # fallen water tank
low_roof(-4, 228, 120, 44, (98, 94, 88))
for x in range(40, 104, 9):
    rect(x, 234, 6, 4, (60, 70, 84)); outline(x - 1, 233, 8, 6, (40, 40, 44))         # dead solar panels
# depth: the street is seven floors down, so darker and hazier than the roof
L.rgb *= 0.62
L.rgb = L.rgb * 0.8 + np.array([150.0, 136.0, 108.0]) * 0.2 * 0.62
# --- the roof itself
for y in range(0, RY):
    for x in range(0, RX):
        v = 92 + rng.randint(-5, 5)
        px(x, y, (v, v - 1, v - 6))
for x in range(0, RX, 16):
    rect(x, PY, 1, RY - PY, (76, 74, 68))
for y in range(PY, RY, 16):
    rect(0, y, RX, 1, (76, 74, 68))
for _ in range(16):
    crack(rng.randrange(10, RX - 10), rng.randrange(PY + 6, RY - 10), rng.randrange(10, 26), (60, 58, 54))
for (cx, cy) in [(60, 150), (210, 60), (330, 40)]:                 # tar patches
    ellipse(cx, cy, 10, 5, (52, 50, 48), 0.8)
for (cx, cy, rx, ry) in [(12, 120, 14, 40), (340, 180, 22, 14), (180, 196, 50, 6), (300, 26, 30, 6), (90, 30, 20, 6)]:
    sand_drift(cx, cy, rx, ry)                                       # sand piled in corners and along walls
for _ in range(30):
    sand_drift(rng.randrange(0, RX), rng.randrange(PY, RY), rng.randrange(3, 8), rng.randrange(1, 3), 0.7)
rubble(330, 120, 14, 6); rubble(40, 186, 10, 6)
# parapet: back wall on top; broken low walls right and bottom, with gaps
rect(0, 0, W, PY, (114, 110, 102)); rect(0, 0, W, 4, (138, 134, 124)); rect(0, 4, W, 1, (90, 86, 80))
speckle(0, 5, W, PY - 5, [(100, 96, 90), (124, 120, 112)], 300)
rect(RX, 0, W - RX, PY, (0, 0, 0), 0.0)
L.a[0:PY, RX:W] = 1
shadow(0, PY, RX, 6, 0.35)
rect(0, 0, 7, RY, (124, 120, 112)); rect(6, 0, 1, RY, (88, 84, 78))
shadow(7, PY, 4, RY - PY, 0.25)
for (y0, y1) in [(0, 70), (96, 150), (170, RY + 6)]:              # right parapet, two gaps
    rect(RX, y0, 7, y1 - y0, (124, 120, 112)); rect(RX, y0, 1, y1 - y0, (88, 84, 78))
    rubble(RX + 4, y1 + 3, 5, 3)
for (x0, x1) in [(0, 110), (140, 260), (284, RX + 7)]:             # bottom parapet, two gaps
    rect(x0, RY, x1 - x0, 7, (124, 120, 112)); rect(x0, RY, x1 - x0, 1, (88, 84, 78))
shadow(RX + 7, 0, 5, RY + 7, 0.5); shadow(0, RY + 7, RX + 12, 5, 0.5)   # the drop
# the roof's own top edge beyond RX (the parapet wall continues over the neighbour's gap)
rect(RX, 0, W - RX, 4, (0, 0, 0), 0.0)
# stair hut (top-left): we came up through here
box(16, 4, 64, 30, 30, (90, 86, 80), (72, 68, 64), tex=0.08)
rect(36, 46, 22, 18, (28, 26, 24)); rect(36, 46, 22, 2, (52, 48, 44))
rect(36, 62, 22, 2, SAND[1])
rect(52, 30, 6, 6, (76, 76, 80)); glow(55, 32, (255, 214, 130)); glow(55, 33, (255, 230, 160))
HUT_LAMP = (55, 32)
HUT_DOOR = (47, 70)
# rain collector spot (PixelLab sprite) + two rusty drums and a hose
for (x, y) in [(132, 50), (152, 54)]:
    box(x, y, 16, 8, 14, (64, 84, 100), (50, 66, 80))
    ellipse(x + 8, y + 3, 5, 2, (44, 58, 72))
    speckle(x, y, 16, 22, [(110, 72, 48), (96, 62, 44)], 14)
for x in range(118, 134):
    px(x, 70 + (x % 3 == 0), (40, 40, 44))
COLLECTOR = (110, 82)
# vegetable beds: four planters patched together from crates; sand at their feet
BEDS = [(112, 116), (176, 116), (112, 160), (176, 160)]
BW, BH = 56, 26
TX, TB, TT = 300, 150, 84
TOWER_LAMP = (TX, TT - 11)
RADIO_LED = (264, 155)
if not GAME:   # vegetable beds, tower, radio box and panel are built in the game
    for i, (x, y) in enumerate(BEDS):
        box(x, y, BW, BH - 4, 8, (104, 78, 54), (80, 58, 40))
        rect(x + 3, y + 3, BW - 6, BH - 10, (62, 46, 36))
        speckle(x + 3, y + 3, BW - 6, BH - 10, [(52, 38, 30), (76, 58, 44)], 90)
        for k in range(4):
            cx, cy = x + 9 + k * 12, y + 8 + (k % 2) * 5
            if i == 0:      # lettuce
                ellipse(cx, cy, 4, 3, (80, 126, 66)); ellipse(cx, cy - 1, 2, 1, (120, 168, 90))
            elif i == 1:    # tomatoes on canes
                rect(cx, cy - 10, 1, 13, (120, 94, 62))
                ellipse(cx, cy - 3, 4, 5, (58, 102, 54)); ellipse(cx - 1, cy - 5, 2, 2, (78, 128, 66))
                for (dx, dy) in [(-2, -1), (2, -4)]:
                    px(cx + dx, cy + dy, (196, 60, 44)); px(cx + dx, cy + dy - 1, (226, 104, 76))
            elif i == 2:    # sprouts, a couple dead
                for dx in (-3, 0, 3):
                    c = (104, 160, 76) if (k + dx) % 4 else (120, 104, 70)
                    px(cx + dx, cy, c); px(cx + dx - 1, cy - 1, c); px(cx + dx + 1, cy - 1, c)
            else:           # potato leaves
                ellipse(cx, cy, 3, 3, (66, 112, 58)); px(cx, cy - 2, (96, 150, 78))
        sand_drift(x + BW // 2, y + BH + 6, BW // 2, 3, 0.8)
    rect(170, 200, 8, 6, (84, 110, 92)); rect(168, 198, 4, 2, (84, 110, 92)); outline(169, 199, 10, 8)   # watering can
    # comms tower: a lattice mast built from scrap, guy wires, antennas, a dish
    TX, TB, TT = 300, 150, 84          # 12/20: a smaller mast (about 2 people tall)
    for (ax, ay) in [(272, 124), (330, 122), (318, 178)]:
        for k in range(0, 101):
            x = round(TX + (ax - TX) * k / 100); y = round(TT + 16 + (ay - TT - 16) * k / 100)
            px(x, y, (40, 40, 42))
        rect(ax - 2, ay - 1, 5, 3, (66, 66, 70))
    shadow(TX + 4, TB - 4, 40, 10, 0.35)
    for y in range(TT, TB):
        half = 2 + int(4 * (y - TT) / (TB - TT))
        px(TX - half, y, (116, 106, 96)); px(TX + half, y, (96, 86, 78))
        if (y - TT) % 10 == 0:
            rect(TX - half, y, 2 * half + 1, 1, (104, 96, 88))
        elif (y - TT) % 10 < 9:
            k = ((y - TT) % 10) / 10
            px(round(TX - half + 2 * half * k), y, (86, 80, 74))
        if rng.random() < 0.15:
            px(TX - half, y, (120, 70, 46))                              # rust
    rect(TX - 9, TB - 2, 19, 4, (76, 74, 76)); outline(TX - 10, TB - 3, 21, 6)
    ellipse(TX + 6, TT + 14, 5, 4, (156, 154, 148)); ellipse(TX + 6, TT + 14, 2, 2, (116, 114, 110))   # dish
    rect(TX - 1, TT - 10, 2, 10, (130, 130, 132))
    for k in range(3):
        rect(TX - 5, TT + 4 + k * 3, 10 - k * 3, 1, (140, 140, 142))
    rect(TX - 1, TT - 12, 3, 3, (120, 30, 26)); glow(TX, TT - 11, (255, 60, 40)); glow(TX + 1, TT - 11, (255, 90, 60))
    for (fx, fy, col) in [(TX + 5, TT + 24, (150, 60, 50)), (TX - 7, TT + 40, (90, 100, 120))]:   # rag flags
        rect(fx, fy, 6, 3, col); px(fx + 6, fy + 1, col)
    TOWER_LAMP = (TX, TT - 11)
    box(250, 150, 26, 14, 10, (66, 66, 70), (50, 50, 54))             # radio / battery box
    rect(254, 153, 8, 4, (38, 44, 38)); glow(264, 155, (110, 255, 120)); glow(268, 155, (255, 180, 80))
    RADIO_LED = (264, 155)
    for x in range(276, TX - 9):
        px(x, 166, (36, 36, 38))
    rect(312, 160, 22, 26, (40, 52, 74)); rect(312, 160, 22, 1, (84, 100, 124))   # solar panel, one cell cracked
    for j in range(1, 4):
        rect(312, 160 + j * 7, 22, 1, (30, 38, 56))
    crack(318, 170, 8, (150, 160, 170))
    outline(311, 159, 24, 28)
save(roof, 'roof')

data = {
    'size': [W, H], 'wall_y': WALL_Y,
    'inside': {
        'lights': [
            {'name': 'stove', 'pos': [STOVE[0], STOVE[1] - 4], 'radius': 70, 'color': [1.0, 0.5, 0.25], 'energy': 1.1, 'flicker': 0.25},
            {'name': 'candle', 'pos': [CANDLE[0], CANDLE[1] + 4], 'radius': 80, 'color': [1.0, 0.72, 0.4], 'energy': 1.2, 'flicker': 0.18},
            {'name': 'lantern', 'pos': [LANTERN[0], LANTERN[1] + 6], 'radius': 90, 'color': [1.0, 0.78, 0.48], 'energy': 1.1, 'flicker': 0.06},
            {'name': 'shaft', 'pos': list(SHAFT), 'radius': 70, 'color': [1.0, 0.92, 0.74], 'energy': 0.9, 'flicker': 0.0},
        ],
        'windows': [[x + w // 2, y + h + 40] for (x, y, w, h) in WINDOWS],
        'door': [DOOR[0] + DOOR[2] // 2, WALL_Y + 4], 'door_open_at': list(DOOR_OPEN_AT),
        'bench_feet': [146, 92], 'hero_work': [146, 106] if BIG else [146, 104], 'code_bench': BIG, 'stairs': [43, WALL_Y + 6],
        'sand_window': [330, 50],
    },
    'roof': {
        'lights': [
            {'name': 'hut_lamp', 'pos': [HUT_LAMP[0], HUT_LAMP[1] + 30], 'radius': 70, 'color': [1.0, 0.78, 0.45], 'energy': 1.0, 'flicker': 0.05},
            {'name': 'tower_lamp', 'pos': list(TOWER_LAMP), 'radius': 40, 'color': [1.0, 0.25, 0.18], 'energy': 1.4, 'flicker': 0.0, 'blink': True},
            {'name': 'radio', 'pos': [RADIO_LED[0], RADIO_LED[1] + 6], 'radius': 34, 'color': [0.6, 1.0, 0.6], 'energy': 0.7, 'flicker': 0.1},
        ],
        'collector_feet': list(COLLECTOR), 'hut_door': list(HUT_DOOR), 'radio': [263, 176],
        'beds': [[x, y] for (x, y) in BEDS], 'tower_lamp': list(TOWER_LAMP),
        'roof_edge': [RX, RY],
        'seoyeon_route': [[140, 150], [204, 150], [240, 150], [204, 194], [140, 194], [100, 170]],
        'minjun_route': [[150, 98], [176, 98], [176, 108], [124, 108]],
    },
}
json.dump(data, open(os.path.join(OUT, 'scene.json'), 'w'), indent=1)
print('exported')

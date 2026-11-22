"""Option A mockup art exported as materials for the Godot mood demo (demo/mood).
Draws the rooftop at 640x360 with 16px tiles, then writes roof_albedo.png (unlit),
roof_emissive.png, survivors.png (16x24 sheet), flame.png and scene.json (lights, occluders).
Usage: python3 scene_a_export.py <out_dir>"""
import math, random, sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = sys.argv[1]
W, H = 640, 360
rng = random.Random(21)
base = np.zeros((H, W, 3), float)
emis = np.zeros((H, W, 3), float)
emis_mask = np.zeros((H, W), bool)
FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'font/package/dist/Galmuri7.ttf')
FONT9 = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'font/package/dist/Galmuri9.ttf')

OL = (20, 19, 22)
def C(c): return np.array(c, float)
def lighten(c, d): return tuple(int(max(0, min(255, v + d))) for v in c)
def rect(x, y, w, h, col, a=1.0):
    x0, y0, x1, y1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
    if x1 > x0 and y1 > y0:
        base[y0:y1, x0:x1] = base[y0:y1, x0:x1] * (1 - a) + C(col) * a
def px(x, y, col, a=1.0):
    if 0 <= x < W and 0 <= y < H:
        base[y, x] = base[y, x] * (1 - a) + C(col) * a
def glow(x, y, col):
    if 0 <= x < W and 0 <= y < H:
        emis[y, x] = C(col); emis_mask[y, x] = True
def ellipse(cx, cy, rx, ry, col, a=1.0):
    for yy in range(-ry, ry + 1):
        for xx in range(-rx, rx + 1):
            if (xx / max(rx, .5)) ** 2 + (yy / max(ry, .5)) ** 2 <= 1:
                px(cx + xx, cy + yy, col, a)
def shadow(x, y, w, h, a=0.42):
    x0, y0, x1, y1 = max(0, x), max(0, y), min(W, x + w), min(H, y + h)
    if x1 > x0 and y1 > y0:
        base[y0:y1, x0:x1] *= (1 - a)
def outline(x, y, w, h, col=OL):
    rect(x, y, w, 1, col); rect(x, y + h - 1, w, 1, col); rect(x, y, 1, h, col); rect(x + w - 1, y, 1, h, col)
def box(x, y, w, top_h, front_h, top, front, sh=True, tex=0.0):
    """3/4 view box: top face then front face, outlined, with drop shadow"""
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
def sprite(x, y, rows, pal, flip=False):
    for j, row in enumerate(rows):
        r = row[::-1] if flip else row
        for i, ch in enumerate(r):
            if ch in '. ':
                continue
            if ch == '*':
                glow(x + i, y + j, pal[ch])
            else:
                px(x + i, y + j, pal[ch])

# ------------------------------------------------------------------ void + street far below
for y in range(H):
    for x in range(W):
        base[y, x] = C((16, 18, 21)) if rng.random() > 0.05 else C((28, 31, 33))
for (x, y) in [(8, 90), (12, 250), (630, 70), (626, 300), (300, 354), (120, 356), (520, 355)]:
    glow(x, y, (196, 156, 96))

RX0, RY0, RX1, RY1 = 24, 40, 616, 344
# ------------------------------------------------------------------ roof tiles (16px)
for y in range(RY0, RY1):
    for x in range(RX0, RX1):
        v = 92 + rng.randint(-5, 5)
        base[y, x] = C((v, v + 1, v - 3))
for x in range(RX0, RX1, 16):
    rect(x, RY0, 1, RY1 - RY0, (74, 75, 71))
for y in range(RY0, RY1, 16):
    rect(RX0, y, RX1 - RX0, 1, (74, 75, 71))
# stains, cracks, puddles, moss
for _ in range(40):
    cx, cy, r = rng.randrange(RX0, RX1), rng.randrange(RY0, RY1), rng.randrange(4, 12)
    ellipse(cx, cy, r, max(2, r // 2), (70, 72, 66), 0.28)
for _ in range(22):
    x, y = rng.randrange(RX0 + 8, RX1 - 8), rng.randrange(RY0 + 8, RY1 - 8)
    for k in range(rng.randrange(6, 14)):
        px(x, y, (60, 60, 58)); x += rng.choice([-1, 0, 1]); y += rng.choice([0, 1])
for (cx, cy, r) in [(380, 300, 18), (150, 250, 12), (540, 210, 10)]:
    ellipse(cx, cy, r, r // 2, (52, 70, 86), 0.85)
    ellipse(cx - r // 3, cy - 1, r // 3, 1, (96, 120, 136), 0.8)
for _ in range(30):
    x, y = rng.randrange(RX0, RX1), rng.choice([RY0 + 2, RY1 - 3, rng.randrange(RY0, RY1)])
    ellipse(x, y, rng.randrange(1, 4), 1, (66, 92, 58), 0.7)
# parapet wall
rect(RX0 - 8, RY0 - 12, RX1 - RX0 + 16, 12, (112, 110, 104))
rect(RX0 - 8, RY0 - 12, RX1 - RX0 + 16, 2, (138, 136, 128))
rect(RX0 - 8, RY0 - 2, RX1 - RX0 + 16, 2, (70, 68, 66))
rect(RX0 - 8, RY0, 8, RY1 - RY0, (104, 102, 96)); rect(RX1, RY0, 8, RY1 - RY0, (96, 94, 90))
rect(RX0 - 8, RY1, RX1 - RX0 + 16, 8, (88, 86, 82))
shadow(RX0, RY0, RX1 - RX0, 6, 0.35); shadow(RX0, RY0, 5, RY1 - RY0, 0.3)
outline(RX0 - 9, RY0 - 13, RX1 - RX0 + 18, RY1 - RY0 + 22)

# ------------------------------------------------------------------ stairwell hut + barricade
box(40, 46, 72, 40, 22, (84, 82, 80), (64, 62, 60), tex=0.08)
rect(66, 98, 22, 10, (36, 32, 30))           # door
for i in range(4):                            # barricade planks
    rect(54 + i * 2, 106 + i * 3, 48, 4, (124, 86, 52)); rect(54 + i * 2, 106 + i * 3, 48, 1, (156, 112, 70))
    outline(53 + i * 2, 105 + i * 3, 50, 6)
for (x, y) in [(60, 116), (94, 118)]:
    rect(x, y, 6, 4, (110, 112, 116)); outline(x - 1, y - 1, 8, 6)
# AC unit / vents for flavour
box(140, 300, 34, 14, 10, (128, 130, 132), (98, 100, 104))
for i in range(5):
    rect(144 + i * 6, 304, 3, 6, (70, 72, 76))
box(590, 312, 16, 10, 8, (110, 112, 114), (84, 86, 90))

# ------------------------------------------------------------------ facilities (game names in comments)
# 작업대 workbench
box(188, 66, 56, 18, 10, (136, 96, 60), (98, 66, 42), tex=0.05)
rect(194, 70, 12, 3, (150, 154, 162)); rect(212, 72, 3, 8, (150, 154, 162)); rect(222, 69, 14, 6, (90, 92, 98))
rect(238, 64, 3, 12, (60, 60, 64)); glow(239, 63, (255, 220, 150))           # little work lamp
for x in (190, 240): rect(x, 94, 3, 6, (70, 48, 32))
# 화덕 stove (bricks + pot)
box(270, 70, 30, 18, 12, (128, 76, 60), (100, 56, 44))
for yy in range(88, 100, 4):
    for xx in range(270 + ((yy // 4) % 2) * 3, 300, 6):
        rect(xx, yy, 1, 3, (76, 40, 32))
ellipse(285, 76, 8, 5, (54, 56, 60)); ellipse(285, 75, 6, 3, (86, 90, 96))
for (dx, dy) in [(-3, 2), (0, 3), (3, 2), (-1, 4), (2, 4)]:
    glow(285 + dx, 92 + dy, (255, 120, 50))
# 창고 선반 storage shelf
box(36, 140, 22, 70, 6, (110, 78, 50), (84, 58, 38))
for i, y in enumerate(range(146, 206, 14)):
    rect(38, y, 18, 2, (70, 48, 30))
    for j in range(3):
        col = [(150, 110, 70), (120, 124, 120), (170, 60, 50), (90, 110, 70)][(i + j) % 4]
        rect(39 + j * 6, y - 6, 5, 6, col); rect(39 + j * 6, y - 6, 5, 1, lighten(col, 30))
# 침상 x2 (pallet + mattress + blanket)
for (bx, by, blanket) in [(452, 62, (88, 110, 80)), (452, 104, (120, 82, 74))]:
    box(bx, by, 52, 22, 6, (128, 92, 58), (96, 66, 40))
    rect(bx + 3, by + 2, 46, 18, (180, 172, 150)); rect(bx + 3, by + 2, 12, 18, (200, 194, 176))
    rect(bx + 18, by + 3, 30, 17, blanket); rect(bx + 18, by + 3, 30, 2, lighten(blanket, 26))
    for k in range(4):
        rect(bx + 22 + k * 7, by + 6, 1, 13, lighten(blanket, -22))
# 빗물 집수기 rain collector (barrel + tarp funnel)
shadow(560, 58, 30, 40, 0.4)
for i in range(14):
    rect(548 + i, 50 + i // 2, 44 - 2 * i, 1, (64, 96, 124))
outline(547, 49, 46, 10)
box(558, 60, 22, 10, 24, (58, 86, 116), (46, 70, 96))
ellipse(569, 64, 8, 3, (36, 60, 82)); ellipse(567, 63, 3, 1, (110, 150, 176))
rect(558, 76, 22, 2, (36, 52, 70)); rect(558, 86, 22, 2, (36, 52, 70))
# 모닥불 campfire (stone ring + logs + flames)
fx, fy = 330, 208
shadow(fx - 14, fy - 4, 34, 18, 0.3)
for a in range(12):
    ang = a / 12 * math.tau
    x, y = fx + int(13 * math.cos(ang)), fy + int(7 * math.sin(ang))
    ellipse(x, y, 3, 2, (104, 104, 100)); px(x - 1, y - 1, (140, 140, 134))
rect(fx - 9, fy - 1, 18, 3, (90, 58, 36)); rect(fx - 3, fy - 5, 3, 10, (78, 50, 32))
# log seats
for (x, y) in [(298, 222), (350, 224)]:
    box(x, y, 22, 6, 6, (120, 84, 52), (92, 62, 38))
# 감시 초소 watch post (raised platform, ladder, lantern)
box(540, 250, 56, 34, 14, (126, 90, 58), (94, 64, 40), tex=0.04)
for k in range(5):
    rect(540, 254 + k * 6, 56, 1, (98, 68, 42))
for x in (542, 590):
    rect(x, 298, 4, 18, (82, 56, 36))
rect(530, 270, 3, 40, (110, 78, 50)); rect(537, 270, 3, 40, (110, 78, 50))
for y in range(274, 310, 6):
    rect(530, y, 10, 2, (124, 88, 56))
rect(590, 240, 3, 12, (60, 60, 62)); rect(586, 236, 10, 6, (70, 70, 72))
glow(590, 238, (255, 214, 130)); glow(591, 238, (255, 236, 170))
# 쥐덫 rat trap
box(110, 270, 14, 6, 5, (116, 82, 50), (88, 60, 38))
rect(112, 272, 10, 1, (150, 154, 160))
# 바리케이드 extra by the north edge + sandbags
for i in range(6):
    ellipse(400 + i * 11, 52, 6, 4, (130, 118, 90)); ellipse(398 + i * 11, 51, 3, 1, (156, 144, 112))
# clothesline + string lights
for x in range(380, 452):
    px(x, 150 + int(3 * math.sin((x - 380) / 72 * math.pi)), (40, 40, 40))
for (x, col) in [(392, (150, 60, 50)), (408, (90, 110, 140)), (426, (190, 180, 150))]:
    y = 151 + int(3 * math.sin((x - 380) / 72 * math.pi))
    rect(x, y, 9, 11, col); rect(x, y, 9, 1, lighten(col, 30)); outline(x - 1, y - 1, 11, 13)
bulbs = []
for x in range(120, 440, 18):
    y = 36 + int(4 * abs(math.sin((x - 120) / 54)))
    bulbs.append((x, y))
for x in range(120, 440):
    px(x, 36 + int(4 * abs(math.sin((x - 120) / 54))) - 1, (30, 30, 30))
# trash
for _ in range(50):
    x, y = rng.randrange(RX0 + 6, RX1 - 6), rng.randrange(RY0 + 6, RY1 - 6)
    px(x, y, rng.choice([(140, 140, 134), (112, 74, 52), (76, 78, 74), (160, 150, 120)]))

# ------------------------------------------------------------------ survivors 16x24 (3/4 top-down)
def survivor_rows(facing, frame=0):
    if facing == 'down':
        rows = [
            "................",
            ".....hhhhhh.....",
            "....hhhhhhhh....",
            "...hhHhhhhhhh...",
            "...hsssssssh....",
            "...sseSsSess....",
            "...sssssssss....",
            "....sssmsss.....",
            ".....SSSSS......",
            "...cccccccccc...",
            "..cccCcccccCcc..",
            "..ccCcccccccCc..",
            "..sccCcccccCcs..",
            "..sccCcccccCcs..",
            "...cCcccccccC...",
            "...bbbbbbbbbb...",
            "....pppppppp....",
            "....pppPPppp....",
            "....ppp..ppp....",
            "....ppp..ppp....",
            "....pPp..pPp....",
            "....kkk..kkk....",
            "...kkkk..kkkk...",
            "................",
        ]
    elif facing == 'up':
        rows = [
            "................",
            ".....hhhhhh.....",
            "....hhhhhhhh....",
            "...hhhHhhhhhh...",
            "...hhhhhhhhhh...",
            "...hhhhhhhhhh...",
            "...shhhhhhhhs...",
            "....hhhhhhhh....",
            ".....SSSSS......",
            "...cccccccccc...",
            "..cccCcccccCcc..",
            "..ccCcccccccCc..",
            "..sccCCCCCCCcs..",
            "..sccCcccccCcs..",
            "...cCcccccccC...",
            "...bbbbbbbbbb...",
            "....pppppppp....",
            "....pppppppp....",
            "....ppp..ppp....",
            "....ppp..ppp....",
            "....pPp..pPp....",
            "....kkk..kkk....",
            "...kkkk..kkkk...",
            "................",
        ]
    else:  # side (facing right)
        rows = [
            "................",
            "......hhhhh.....",
            ".....hhhhhhh....",
            "....hhhhHhhhh...",
            "....hhhssssss...",
            "....hhssssess...",
            "....hhsssssss...",
            ".....hsssssm....",
            "......SSSS......",
            ".....ccccccc....",
            "....ccCccccc....",
            "....cCcccccc....",
            "....cCccccsss...",
            "....cCcccc......",
            "....cCcccccc....",
            "....bbbbbbbb....",
            ".....pppppp.....",
            ".....ppPppp.....",
            "....ppp.ppp.....",
            "...ppp...ppp....",
            "...pPp...pPp....",
            "...kkk...kkk....",
            "..kkkk...kkkk...",
            "................",
        ]
        if frame == 1:
            rows[18:23] = [".....pppppp.....", ".....ppppp......", ".....pPpp.......", ".....kkkk.......", "....kkkkk......."]
    return rows

LOOKS = {
    'mechanic': dict(h=(52, 46, 40), H=(76, 68, 58), c=(64, 92, 126), C=(46, 66, 92), b=(70, 52, 34), p=(54, 62, 80), P=(40, 46, 60)),
    'runner': dict(h=(96, 60, 38), H=(130, 86, 56), c=(168, 72, 56), C=(124, 50, 40), b=(40, 40, 44), p=(70, 72, 76), P=(52, 54, 58)),
    'nurse': dict(h=(28, 24, 26), H=(54, 48, 50), c=(196, 200, 190), C=(150, 156, 148), b=(90, 140, 118), p=(82, 120, 110), P=(60, 92, 84)),
}
def survivor(x, y, who, facing='down', frame=0, flip=False):
    L = dict(LOOKS[who]); L.update(s=(214, 162, 124), S=(176, 124, 92), e=(30, 24, 22), m=(150, 90, 76), k=(36, 32, 30))
    ellipse(x + 8, y + 22, 7, 2, (0, 0, 0), 0.45)
    sprite(x, y, survivor_rows(facing, frame), L, flip)
    # dark outline around the sprite silhouette
    rows = survivor_rows(facing, frame)
    if flip:
        rows = [r[::-1] for r in rows]
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch != '.':
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    ii, jj = i + dx, j + dy
                    if not (0 <= jj < len(rows) and 0 <= ii < len(rows[0])) or rows[jj][ii] == '.':
                        px(x + ii, y + jj, OL)
    sprite(x, y, rows if not flip else rows, L)


# ================================================================== export for the Godot mood demo
import json
os.makedirs(OUT, exist_ok=True)
alb = Image.fromarray(np.clip(base, 0, 255).astype(np.uint8), 'RGB')
alb = alb.quantize(colors=96, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert('RGB')
alb.save(os.path.join(OUT, 'roof_albedo.png'))
em = np.zeros((H, W, 4), np.uint8)
em[..., :3] = np.clip(emis, 0, 255).astype(np.uint8)
em[..., 3] = emis_mask * 255
Image.fromarray(em, 'RGBA').save(os.path.join(OUT, 'roof_emissive.png'))

# survivors: rows = looks, cols = down, up, side0, side1 (16x24, transparent, outlined)
looks = ['mechanic', 'runner', 'nurse']
sheet = np.zeros((24 * 3, 16 * 4, 4), np.uint8)
for r, who in enumerate(looks):
    L = dict(LOOKS[who]); L.update(s=(214, 162, 124), S=(176, 124, 92), e=(30, 24, 22), m=(150, 90, 76), k=(36, 32, 30))
    for c, (facing, frame) in enumerate((('down', 0), ('up', 0), ('side', 0), ('side', 1))):
        rows = survivor_rows(facing, frame)
        cell = np.zeros((24, 16, 4), np.uint8)
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch != '.':
                    cell[j, i, :3] = L[ch]; cell[j, i, 3] = 255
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

# flame: 4 frames 11x14, emissive colours
fr = random.Random(9)
flames = np.zeros((14, 11 * 4, 4), np.uint8)
for f in range(4):
    for y in range(14):
        t = y / 13.0                      # 0 top .. 1 bottom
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

def foot(x, y, w, h, strip=6):  # occluder = bottom strip of a box footprint
    return [x, y + h - strip, w, strip]
data = {
    'size': [W, H], 'roof': [RX0, RY0, RX1, RY1],
    'campfire': [fx, fy],
    'lights': [
        {'name': 'campfire', 'pos': [fx, fy - 4], 'radius': 120, 'color': [1.0, 0.58, 0.28], 'energy': 1.6, 'shadow': True, 'flicker': 0.22},
        {'name': 'stove', 'pos': [285, 94], 'radius': 44, 'color': [1.0, 0.45, 0.22], 'energy': 0.7, 'shadow': False, 'flicker': 0.3},
        {'name': 'work_lamp', 'pos': [239, 70], 'radius': 56, 'color': [1.0, 0.80, 0.52], 'energy': 1.0, 'shadow': False, 'flicker': 0.04},
        {'name': 'watch_lantern', 'pos': [590, 244], 'radius': 70, 'color': [1.0, 0.78, 0.45], 'energy': 1.1, 'shadow': False, 'flicker': 0.08},
    ],
    'bulbs': [[x, y + 3] for (x, y) in bulbs],
    'occluders': [foot(40, 46, 72, 62), foot(188, 66, 56, 28), foot(270, 70, 30, 30), foot(36, 140, 22, 76),
                  foot(452, 62, 52, 28), foot(452, 104, 52, 28), foot(558, 60, 22, 34), foot(540, 250, 56, 48, 10),
                  foot(298, 222, 22, 12, 5), foot(350, 224, 22, 12, 5), foot(140, 300, 34, 24), foot(110, 270, 14, 11, 4)],
}
json.dump(data, open(os.path.join(OUT, 'scene.json'), 'w'), indent=1)
print('exported')

"""Workbench screen mock-up, animated (2026-12-20, 04-18 크래프팅 재미).
Leather and rope go onto the blueprint, the hero's hand brings the hammer down three times,
the bag appears; then, days later, the bag goes from +5 to +6 with special materials.
Everything is drawn here at 480x270 and saved 2x; ffmpeg makes the video.
Usage: python3 craft_screen_demo.py <font.ttf> <out_dir>"""
import sys, os, math, random
from PIL import Image, ImageDraw, ImageFont

FONT, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)
W, H, FPS = 480, 270, 30
F = ImageFont.truetype(FONT, 8)
FB = ImageFont.truetype(FONT, 16)
rng = random.Random(4)

# ------------------------------------------------------------------ static background
bg = Image.new('RGB', (W, H), (40, 36, 32))
d = ImageDraw.Draw(bg)


def rect(dr, x, y, w, h, c): dr.rectangle([x, y, x + w - 1, y + h - 1], fill=c)
def outl(dr, x, y, w, h, c=(22, 20, 20)): dr.rectangle([x, y, x + w - 1, y + h - 1], outline=c)
def txt(dr, x, y, s, c=(230, 214, 170), f=F): dr.text((x, y), s, font=f, fill=c)
def lighten(c, k): return tuple(max(0, min(255, v + k)) for v in c)


rect(d, 0, 0, W, 46, (112, 104, 92))
for _ in range(500):
    bg.putpixel((rng.randrange(W), rng.randrange(46)), (98, 90, 80))
rect(d, 150, 4, 180, 38, (112, 88, 62)); outl(d, 149, 3, 182, 40)
for y in range(7, 40, 4):
    for x in range(153, 328, 4):
        bg.putpixel((x, y), (84, 64, 46))
rect(d, 160, 10, 30, 8, (160, 160, 158)); rect(d, 186, 10, 6, 8, (100, 72, 48))
rect(d, 204, 8, 4, 24, (70, 60, 50)); outl(d, 199, 6, 14, 28, (70, 60, 50))   # hammer's empty spot (it is in hand)
rect(d, 224, 10, 4, 22, (136, 136, 140)); rect(d, 221, 8, 10, 5, (136, 136, 140))
rect(d, 244, 10, 18, 14, (150, 60, 48)); outl(d, 243, 9, 20, 16)
d.ellipse([276, 12, 296, 32], outline=(150, 108, 68), width=3)
rect(d, 306, 10, 6, 26, (84, 84, 88)); rect(d, 304, 8, 10, 4, (120, 120, 124))
rect(d, 0, 46, W, H - 46, (122, 92, 62))
for y in range(46, H, 14):
    sh = rng.randrange(0, 60)
    for x in range(-sh, W, 120):
        c = rng.choice([(122, 92, 62), (114, 86, 58), (128, 98, 66), (108, 82, 56)])
        rect(d, x, y, 120, 14, c); rect(d, x, y, 120, 1, (140, 110, 76)); rect(d, x + 119, y, 1, 14, (80, 60, 40))
    rect(d, 0, y + 13, W, 1, (84, 62, 42))
for _ in range(900):
    bg.putpixel((rng.randrange(W), rng.randrange(48, H)), rng.choice([(100, 76, 52), (138, 108, 74), (150, 134, 100)]))
for _ in range(14):
    x, y = rng.randrange(W), rng.randrange(50, H)
    for k in range(rng.randrange(8, 20)):
        if 0 <= x + k < W:
            bg.putpixel((x + k, y + k // 6), (92, 70, 48))
for y in range(230, H):
    for x in range(0, max(0, 90 - (y - 230) * 2)):
        if rng.random() > 0.3:
            bg.putpixel((x, y), rng.choice([(176, 150, 104), (164, 138, 94), (190, 166, 118)]))
rect(d, 0, 46, W, 4, (96, 72, 50))
PILES = {'천': ((150, 140, 118), 4, 66), '가죽': ((120, 78, 50), 1, 92), '방수포': ((84, 100, 120), 2, 118),
         '끈': ((160, 130, 84), 3, 144), '고철': ((110, 108, 104), 6, 170), '목재': ((130, 96, 64), 5, 196)}
txt(d, 10, 54, '재료', (250, 224, 150))
BX, BY, BW, BH = 120, 58, 200, 150
rect(d, BX + 3, BY + 3, BW, BH, (70, 52, 36)); rect(d, BX, BY, BW, BH, (196, 186, 156)); outl(d, BX - 1, BY - 1, BW + 2, BH + 2, (90, 80, 64))
for _ in range(300):
    bg.putpixel((BX + rng.randrange(BW), BY + rng.randrange(BH)), rng.choice([(180, 168, 138), (206, 196, 168)]))
for y in range(BY + 8, BY + BH - 6, 10):
    d.line([(BX + 6, y), (BX + BW - 6, y)], fill=(176, 168, 144))
RX, RY, RW, RH = 334, 58, 138, 170
SLOT1, SLOT2 = (BX + 30, BY + 66), (BX + 124, BY + 66)
CENTER = (BX + 100, BY + 80)


def piece(dr, x, y, c, label=None, w=32, h=16):
    rect(dr, x, y, w, h, c); rect(dr, x, y, w, 2, lighten(c, 30)); outl(dr, x - 1, y - 1, w + 2, h + 2)
    if label:
        txt(dr, x + 4, y + 4, label, (240, 230, 200))


def pile(dr, name, left):
    c, n, y = PILES[name]
    rect(dr, 10, y, 30, 20, c); rect(dr, 10, y, 30, 2, lighten(c, 30)); outl(dr, 9, y - 1, 32, 22)
    for k in range(4):
        rect(dr, 13 + k * 7, y + 6, 3, 10, lighten(c, -18))
    txt(dr, 44, y + 2, name); txt(dr, 44, y + 11, '×%d' % left, (200, 190, 160))


def bag(dr, cx, cy, glow=0):
    # a leather bag seen from the front, 40x34
    x, y = cx - 20, cy - 14
    dr.arc([x + 10, y - 12, x + 30, y + 8], 180, 360, fill=(84, 54, 34), width=3)
    rect(dr, x, y, 40, 30, (120, 78, 50)); rect(dr, x, y, 40, 3, (150, 102, 66)); outl(dr, x - 1, y - 1, 42, 32)
    rect(dr, x + 4, y + 6, 32, 10, (104, 66, 42)); outl(dr, x + 3, y + 5, 34, 12, (70, 46, 30))
    rect(dr, x + 18, y + 12, 4, 6, (176, 168, 120))
    for k in range(0, 40, 4):
        dr.point((x + k + 1, y + 27), fill=(170, 140, 90))
    if glow:
        for k in range(4):
            a = glow * 0.25 * (1 + math.sin(k * 1.7))
            dr.point((x - 3 + k * 15, y - 4 + (k % 2) * 36), fill=(255, 236, 160))


# ------------------------------------------------------------------ hand and hammer
def hammer_pose(t):
    """t: 0 raised .. 1 struck. Returns fist and head centre."""
    fr, fs = (300, 140), (CENTER[0] + 40, CENTER[1] + 40)
    hr, hs = (262, 60), (CENTER[0] - 2, CENTER[1] + 6)
    lerp = lambda a, b: (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
    return lerp(fr, fs), lerp(hr, hs)


def draw_arm(dr, fist, head):
    fx, fy = fist
    ex, ey = fx + 120, fy + 130                                               # elbow, off the table edge
    dr.line([(ex, ey), (fx + 4, fy + 4)], fill=(60, 58, 44), width=34)         # sleeve outline
    dr.line([(ex, ey), (fx + 4, fy + 4)], fill=(88, 86, 66), width=28)
    dr.line([(ex - 6, ey + 4), (fx, fy + 10)], fill=(104, 102, 80), width=8)   # light on the sleeve
    dr.line([(fx + 14, fy + 14), (fx + 30, fy + 30)], fill=(176, 132, 96), width=18)   # bare wrist
    dr.line([(fx + 28, fy + 28), (fx + 36, fy + 36)], fill=(64, 62, 48), width=30)     # rolled cuff
    hx, hy = head
    dr.line([(fx, fy), (hx, hy)], fill=(70, 50, 34), width=7)                   # handle
    dr.line([(fx, fy), (hx, hy)], fill=(120, 86, 56), width=5)
    dx, dy = hx - fx, hy - fy
    n = math.hypot(dx, dy) or 1
    ux, uy = dx / n, dy / n
    px_, py_ = -uy, ux
    pts = [(hx + px_ * 14 + ux * 6, hy + py_ * 14 + uy * 6), (hx - px_ * 11 + ux * 6, hy - py_ * 11 + uy * 6),
           (hx - px_ * 11 - ux * 7, hy - py_ * 11 - uy * 7), (hx + px_ * 14 - ux * 7, hy + py_ * 14 - uy * 7)]
    dr.polygon(pts, fill=(78, 80, 86), outline=(30, 30, 34))
    dr.line([pts[0], pts[3]], fill=(140, 142, 148))
    dr.ellipse([fx - 13, fy - 11, fx + 13, fy + 11], fill=(190, 146, 108), outline=(60, 40, 30))   # fist
    for k in range(3):
        dr.line([(fx - 8 + k * 6, fy - 6), (fx - 8 + k * 6, fy + 2)], fill=(150, 108, 78))     # knuckles


# ------------------------------------------------------------------ particles
parts = []


def burst(x, y, kind, n):
    for _ in range(n):
        if kind == 'spark':
            parts.append([x, y, rng.uniform(-3, 3), rng.uniform(-4.5, -1.5), rng.randint(6, 12), rng.choice([(255, 220, 120), (255, 170, 60), (255, 250, 200)]), 1])
        else:
            parts.append([x, y, rng.uniform(-1.5, 1.5), rng.uniform(-1.6, -0.3), rng.randint(10, 18), rng.choice([(176, 150, 104), (150, 134, 104)]), 2])


def step_parts(dr):
    for p in parts:
        p[0] += p[2]; p[1] += p[3]; p[3] += 0.35 if p[6] == 1 else 0.06; p[4] -= 1
        s = p[6]
        x, y = int(p[0]), int(p[1])
        dr.rectangle([x, y, x + s - 1, y + s - 1], fill=p[5])
    parts[:] = [p for p in parts if p[4] > 0]


# ------------------------------------------------------------------ card
def card(dr, state, k=0.0):
    rect(dr, RX, RY, RW, RH, (28, 28, 32)); outl(dr, RX, RY, RW, RH, (140, 110, 60))
    y = RY + 6
    if state == 'empty':
        txt(dr, RX + 6, y, '설계도: 가방', (255, 226, 150))
        txt(dr, RX + 6, y + 18, '몸통 칸과 끈 칸에', (200, 190, 170)); txt(dr, RX + 6, y + 30, '재료를 올려라', (200, 190, 170))
        txt(dr, RX + 6, y + 52, '몸통: 천 / 가죽 / 방수포', (150, 146, 136)); txt(dr, RX + 6, y + 64, '끈: 끈 / 가죽 끈', (150, 146, 136))
        return
    if state in ('leather', 'ready', 'pressed', 'making'):
        txt(dr, RX + 6, y, '가죽 가방', (255, 226, 150))
        rows = [('튼튼함', '내구도 30'), ('무거움', '이동 -5%'), ('칸', '+6'), None, ('품질', '보통'), ('좋음 확률', '35% (숙련 2)')]
        yy = y + 16
        for r in rows:
            if r:
                txt(dr, RX + 6, yy, r[0], (200, 190, 170)); txt(dr, RX + 70, yy, r[1], (235, 225, 200))
            yy += 12
        txt(dr, RX + 6, yy + 2, '천이면: 가벼움 · 내구도 15', (150, 146, 136)); yy += 12
        txt(dr, RX + 6, yy + 2, '방수포면: 비에 안 젖음', (150, 146, 136)); yy += 18
        ok = state != 'leather'
        col = (122, 84, 44) if ok else (60, 56, 52)
        if state == 'pressed':
            col = (170, 120, 60)
        if state == 'making':
            rect(dr, RX + 6, yy, RW - 12, 18, (60, 46, 30)); rect(dr, RX + 6, yy, max(1, int((RW - 12) * k)), 18, (150, 104, 52))
            outl(dr, RX + 6, yy, RW - 12, 18, (230, 190, 120)); txt(dr, RX + 30, yy + 5, '만드는 중…', (255, 240, 210))
        else:
            rect(dr, RX + 6, yy, RW - 12, 18, col); outl(dr, RX + 6, yy, RW - 12, 18, (230, 190, 120) if ok else (90, 86, 80))
            txt(dr, RX + 20, yy + 5, '만들기 · 2시간 15분' if ok else '끈 칸이 비었다', (255, 240, 210) if ok else (150, 146, 136))
        return
    if state == 'done':
        txt(dr, RX + 6, y, '완성!', (255, 236, 150))
        txt(dr, RX + 6, y + 16, '가죽 가방', (255, 226, 150)); txt(dr, RX + 70, y + 16, '좋음', (140, 220, 140))
        txt(dr, RX + 6, y + 30, '내구도 39 (×1.3)', (220, 210, 190)); txt(dr, RX + 6, y + 42, '칸 +6 · 이동 -5%', (220, 210, 190))
        txt(dr, RX + 6, y + 60, '가죽 숙련 2 → 경험 +1', (170, 166, 150)); txt(dr, RX + 6, y + 72, '상인 값 9 × 1.3 = 12', (170, 166, 150))
        return
    if state in ('enh', 'enh_ready', 'enh_try', 'enh_wait', 'enh_ok'):
        txt(dr, RX + 6, y, '강화  가죽 가방 +5', (255, 226, 150))
        txt(dr, RX + 6, y + 16, '+5 → +6', (235, 225, 200))
        txt(dr, RX + 6, y + 30, '성공 54%', (140, 220, 140)); txt(dr, RX + 64, y + 30, '(숙련 2 +4%)', (150, 146, 136))
        txt(dr, RX + 6, y + 42, '실패: 그대로 70%', (200, 190, 170)); txt(dr, RX + 6, y + 54, '      한 단계 아래 20%', (200, 190, 170))
        txt(dr, RX + 6, y + 66, '      부서짐 10%', (230, 110, 90))
        txt(dr, RX + 6, y + 84, '재료: 질긴 섬유 1', (200, 190, 170)); txt(dr, RX + 6, y + 96, '      정밀 부품 1', (200, 190, 170))
        yy = y + 116
        if state == 'enh_ok':
            txt(dr, RX + 6, yy, '성공! 가죽 가방 +6', (255, 236, 150)); txt(dr, RX + 6, yy + 12, '칸 +7 · 내구도 +8%', (220, 210, 190))
            return
        ok = state != 'enh'
        rect(dr, RX + 6, yy, RW - 12, 18, (122, 84, 44) if ok else (60, 56, 52)); outl(dr, RX + 6, yy, RW - 12, 18, (230, 190, 120))
        txt(dr, RX + 26, yy + 5, '내려찍기 · 30분' if state != 'enh_wait' else '…', (255, 240, 210))


# ------------------------------------------------------------------ timeline
frames = []


def ease(x): return x * x * (3 - 2 * x)


def strike_t(local):
    """one strike lasts 0.8 s: raise 0.45, down 0.12, rest 0.23. returns pose t (0 raised .. 1 struck)"""
    if local < 0.45:
        return 0.15 * (1 - ease(local / 0.45))
    if local < 0.57:
        return (local - 0.45) / 0.12
    return 1.0 - 0.25 * ease(min(1.0, (local - 0.57) / 0.23))


T = 14.0
shake_left = 0
flash = 0
struck = set()
for f in range(int(T * FPS)):
    t = f / FPS
    im = bg.copy(); dr = ImageDraw.Draw(im)
    leather_left, rope_left = 1, 3
    in1 = in2 = False
    if t >= 1.5: in1 = True; leather_left = 0
    if t >= 2.4: in2 = True; rope_left = 2
    for name in PILES:
        left = {'가죽': leather_left, '끈': rope_left}.get(name, PILES[name][1])
        pile(dr, name, left)
    enh = t >= 8.0
    # blueprint contents
    if not enh:
        txt(dr, BX + 8, BY + 6, '설계도: 가방', (60, 50, 40))
        if t < 5.4:
            dr.rectangle([BX + 60, BY + 40, BX + 140, BY + 110], outline=(80, 90, 120))
            dr.arc([BX + 80, BY + 16, BX + 120, BY + 56], 180, 360, fill=(80, 90, 120))
            for (sx, sy), lab, filled, c in [(SLOT1, '몸통 칸', in1, (120, 78, 50)), (SLOT2, '끈 칸', in2, (160, 130, 84))]:
                rect(dr, sx, sy, 44, 28, (170, 160, 134)); outl(dr, sx, sy, 44, 28, (110, 96, 70)); txt(dr, sx + 2, sy - 10, lab, (60, 50, 40))
                if filled:
                    piece(dr, sx + 6, sy + 6, c, '가죽' if lab == '몸통 칸' else '끈')
        else:
            bag(dr, CENTER[0], CENTER[1] + 6, glow=1 if t < 7.2 else 0)
            txt(dr, CENTER[0] - 30, CENTER[1] + 32, '가죽 가방 · 좋음', (60, 50, 40))
    else:
        txt(dr, BX + 8, BY + 6, '강화', (60, 50, 40))
        bag(dr, CENTER[0], CENTER[1] + 6, glow=2 if t >= 12.1 else 0)
        txt(dr, CENTER[0] - 22, CENTER[1] + 32, '+6' if t >= 12.1 else '+5', (120, 60, 30) if t >= 12.1 else (60, 50, 40), FB if t >= 12.1 else F)
        for i, (lab, c, at) in enumerate([('섬유', (170, 160, 120), 8.9), ('부품', (120, 124, 130), 9.4)]):
            sx, sy = BX + 20 + i * 140, BY + 118
            rect(dr, sx, sy, 40, 22, (170, 160, 134)); outl(dr, sx, sy, 40, 22, (110, 96, 70))
            if t >= at and t < 11.0:
                piece(dr, sx + 4, sy + 3, c, lab, w=32, h=16)
    # card state
    if t < 1.5: card(dr, 'empty')
    elif t < 2.4: card(dr, 'leather')
    elif t < 2.7: card(dr, 'ready')
    elif t < 2.95: card(dr, 'pressed')
    elif t < 5.4: card(dr, 'making', (t - 2.95) / 2.45)
    elif t < 7.4: card(dr, 'done')
    elif t < 8.0: card(dr, 'done')
    elif t < 9.4: card(dr, 'enh')
    elif t < 10.0: card(dr, 'enh_ready')
    elif t < 11.4: card(dr, 'enh_try')
    elif t < 12.1: card(dr, 'enh_wait')
    else: card(dr, 'enh_ok')
    # drags (a pointing cursor carrying the piece)
    def drag(t0, t1, frm, to, c, lab):
        if t0 <= t < t1:
            k = ease((t - t0) / (t1 - t0))
            x = frm[0] + (to[0] - frm[0]) * k; y = frm[1] + (to[1] - frm[1]) * k - math.sin(k * math.pi) * 14
            piece(dr, int(x), int(y), c, lab)
            dr.polygon([(x + 26, y + 10), (x + 26, y + 22), (x + 29, y + 19), (x + 32, y + 24), (x + 34, y + 23), (x + 31, y + 18), (x + 35, y + 18)], fill=(250, 250, 240), outline=(20, 20, 20))
    drag(0.6, 1.5, (12, 94), (SLOT1[0] + 6, SLOT1[1] + 6), (120, 78, 50), '가죽')
    drag(1.6, 2.4, (12, 146), (SLOT2[0] + 6, SLOT2[1] + 6), (160, 130, 84), '끈')
    drag(8.4, 8.9, (12, 66), (BX + 24, BY + 121), (170, 160, 120), '섬유')
    drag(8.95, 9.4, (12, 170), (BX + 164, BY + 121), (120, 124, 130), '부품')
    # hammer: three strikes while making, two on the enhancement
    hammer_t = None
    for (t0, n) in [(2.95, 3), (10.0, 2)]:
        if t0 <= t < t0 + 0.8 * n:
            local = (t - t0) % 0.8
            idx = int((t - t0) / 0.8)
            hammer_t = strike_t(local)
            if local >= 0.57 and (t0, idx) not in struck:
                struck.add((t0, idx))
                burst(CENTER[0], CENTER[1] + 8, 'spark', 14); burst(CENTER[0], CENTER[1] + 10, 'dust', 8)
                shake_left = 4
                if t0 == 2.95 and idx == n - 1:
                    flash = 6
        elif t0 + 0.8 * n <= t < t0 + 0.8 * n + 0.4:
            hammer_t = max(0.0, 0.75 - (t - t0 - 0.8 * n) * 2)
    if 12.1 <= t < 12.2 and ('ok',) not in struck:
        struck.add(('ok',)); burst(CENTER[0], CENTER[1], 'spark', 40); flash = 5
    step_parts(dr)
    if hammer_t is not None:
        fist, head = hammer_pose(hammer_t)
        draw_arm(dr, fist, head)
    rect(dr, 0, H - 20, W, 20, (22, 20, 20))
    if t < 8.0:
        txt(dr, 8, H - 15, '설계도에 재료를 올리고 망치로 내려찍는다', (220, 200, 150))
    else:
        txt(dr, 8, H - 15, '며칠 뒤 · 원정에서 가져온 특수 재료로 강화 (+6부터 부서질 수 있다)', (220, 200, 150))
    if 7.4 <= t < 8.0:   # fade to the "days later" cut
        a = (t - 7.4) / 0.6
        im = Image.blend(im, Image.new('RGB', (W, H), (0, 0, 0)), min(1.0, a))
    if 8.0 <= t < 8.4:
        im = Image.blend(im, Image.new('RGB', (W, H), (0, 0, 0)), 1 - (t - 8.0) / 0.4)
    if flash > 0:
        im = Image.blend(im, Image.new('RGB', (W, H), (255, 244, 210)), flash / 14); flash -= 1
    if shake_left > 0:
        dx, dy = rng.choice([-2, 2]), rng.choice([-1, 1])
        sh = Image.new('RGB', (W, H), (20, 18, 16)); sh.paste(im, (dx, dy)); im = sh; shake_left -= 1
    im.resize((W * 2, H * 2), Image.NEAREST).save(os.path.join(OUT, 'f%04d.png' % f))
print('frames', int(T * FPS))

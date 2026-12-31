"""Padded workwear worn by people (12/31): repaints the upper garment of every sheet as a quilted
brown jacket with steel shoulder plates, keeping the shading. Same cells, same names, in <who>/padded/.
Usage: python3 tools/mockup/padded.py <art/characters dir>"""
import colorsys, json, os, sys
import numpy as np
from PIL import Image

LINE = (20, 19, 22)
CLOTH = [(52, 35, 30), (86, 57, 42), (122, 83, 55), (160, 113, 72), (196, 148, 96)]
STEEL = [(58, 58, 62), (92, 93, 94), (128, 128, 124), (166, 162, 150), (200, 194, 176)]
PEOPLE = ['hero', 'seoyeon', 'harin', 'minjun', 'taeo']
STANDING = ('idle', 'walk', 'run', 'swing', 'thrust', 'shoot', 'throw', 'hurt', 'hammer', 'fix', 'work', 'car')


def hsv(a):
    r, g, b = [a[..., i].astype(float) / 255 for i in range(3)]
    v = np.maximum(np.maximum(r, g), b); d = v - np.minimum(np.minimum(r, g), b)
    s = np.where(v > 0, d / np.maximum(v, 1e-6), 0)
    h = np.zeros_like(v); m = d > 0
    h = np.where(m & (v == r), ((g - b) / np.maximum(d, 1e-6)) % 6, h)
    h = np.where(m & (v == g) & (v != r), (b - r) / np.maximum(d, 1e-6) + 2, h)
    h = np.where(m & (v == b) & (v != r) & (v != g), (r - g) / np.maximum(d, 1e-6) + 4, h)
    return h * 60, s, v


def garment(who, a):
    h, s, v = hsv(a); on = a[..., 3] > 0
    if who == 'hero':
        m = (h > 55) & (h < 150) & (s > .10) & (v > .2)
        m |= (h > 4) & (h < 18) & (s > .72) & (v > .62)              # the arm band
    elif who == 'seoyeon':
        m = (h > 110) & (h < 215) & (s > .07) & (v > .16) & (np.arange(96)[:, None] < 72)
    elif who == 'harin':
        m = (h > 24) & (h < 56) & (s > .56) & (v > .26)
    elif who == 'minjun':
        m = ((h > 325) | (h < 8)) & (s > .28) & (v > .2) | (h > 26) & (h < 50) & (s > .2) & (s < .52) & (v > .28) & (v < .72)
    else:
        m = (h > 54) & (h < 110) & (s > .2) & (v > .16)
    return m & on


def tidy(m, on):
    """Drop specks; take in single pixels surrounded by the garment."""
    p = np.pad(m, 1).astype(int); n = sum(np.roll(np.roll(p, y, 0), x, 1) for y in (-1, 0, 1) for x in (-1, 0, 1))[1:-1, 1:-1] - m
    return (m & (n >= 2)) | (on & (n >= 7))


def ramp(cols, t):
    return np.array(cols, np.uint8)[np.clip((t * len(cols)).astype(int), 0, len(cols) - 1)]


def cell(who, name, a, hand):
    on = a[..., 3] > 0; line = on & (a[..., :3].max(-1) < 40)
    m = tidy(garment(who, a), on & ~line)
    if who == 'seoyeon' and not name.startswith(STANDING): m = tidy(m, on & ~line)
    stand = name.startswith(STANDING)
    if who == 'minjun' and stand: m[62:] = False
    if m.sum() < 20: return a
    out = a.copy(); lum = a[..., :3].astype(float) @ [.3, .59, .11]
    lo, hi = np.percentile(lum[m], [4, 97]); t = np.clip((lum - lo) / max(hi - lo, 1), 0, .999)
    ys, xs = np.where(m)
    if stand:
        rows = [y for y in range(96) if m[y].sum() >= 8]; top = rows[0] if rows else ys.min()
        yy = np.arange(96)[:, None] - top
        seam = (yy % 5 == 4) & (yy > 3)
    else:
        xx = np.arange(96)[None, :] - xs.min(); seam = np.broadcast_to(xx % 5 == 4, (96, 96)); yy = np.full((96, 1), 99)
    c = ramp(CLOTH, np.clip(t * .8 + .16, 0, .999)); d = ramp(CLOTH, np.clip(t * .8 - .10, 0, .999))
    c = np.where(np.broadcast_to(seam, m.shape)[..., None], d, c)
    out[..., :3][m] = c[m]
    if stand:                                                        # plates on the shoulders
        plate = np.zeros_like(m)
        side = name.endswith('right')
        for y in range(top, min(top + 9, 96)):
            r = np.where(on[y])[0]
            if side:
                g = np.where(m[y])[0]
                if len(g): mid = g.mean(); plate[y] = np.abs(np.arange(96) - mid) < (4.5 if y - top < 7 else 3)
            else:
                k = 9 if y - top < 7 else 7
                plate[y, r[0]:r[0] + k] = True; plate[y, r[-1] - k + 1:r[-1] + 1] = True
        plate &= m
        edge = plate & ~np.roll(plate, -1, 0) & m
        out[..., :3][plate] = ramp(STEEL, np.clip(t * .75 + .2, 0, .999))[plate]
        out[..., :3][edge] = STEEL[0]
    return out


if __name__ == '__main__':
    root = sys.argv[1]
    for who in PEOPLE:
        os.makedirs(f'{root}/{who}/padded', exist_ok=True)
        for f in sorted(os.listdir(f'{root}/{who}')):
            if not f.endswith('.png') or f.startswith('hero_') or f.startswith('sparks'): continue
            a = np.array(Image.open(f'{root}/{who}/{f}').convert('RGBA')); o = a.copy()
            for i in range(a.shape[1] // 96): o[:, i*96:i*96+96] = cell(who, f[:-4], a[:, i*96:i*96+96], None)
            Image.fromarray(o).save(f'{root}/{who}/padded/{f}', optimize=True)

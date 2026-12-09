"""M1 comparison (2026-12-13): tidy the PixelLab trial sprites for the mood demo.
- hero: walking GIFs (south/east/north, 8 frames, 44x44) + idle rotations (32x32) ->
  one sheet of 44x44 cells, feet on y=37, x centred on 22. Rows: walk south, walk north,
  walk east; row 3 = idle south, idle north, idle east, work0, work1 (idle north with
  the upper body dropped 1px for the hammer swing).
- the baked grey drop shadow (82,83,89) under the feet is removed; the demo draws its own.
- with --palette, colours are pulled to the nearest colour of the scene's roof art so the
  sprite sits in the same palette (blended 60/40 to keep the sprite's own shading).
Usage: python3 pixellab_prep.py <trial_dir> <out_dir> <scene_roof_png> [--palette]"""
import sys, os, glob, zipfile, io
import numpy as np
from PIL import Image, ImageSequence

SRC, OUT, ROOF = sys.argv[1], sys.argv[2], sys.argv[3]
PAL = '--palette' in sys.argv
os.makedirs(OUT, exist_ok=True)
SHADOW = (82, 83, 89)
CELL, FOOT, MIDX = 44, 37, 22


def from_zip(zname, inner_suffix):
    with zipfile.ZipFile(os.path.join(SRC, zname)) as z:
        for n in z.namelist():
            if n.endswith(inner_suffix):
                return Image.open(io.BytesIO(z.read(n))).convert('RGBA')
    raise SystemExit('missing %s in %s' % (inner_suffix, zname))


def no_shadow(im):
    a = np.array(im)
    ys = np.where(a[..., 3] > 0)[0]
    if len(ys) == 0:
        return im
    bottom = ys.max()
    m = (a[..., 0] == SHADOW[0]) & (a[..., 1] == SHADOW[1]) & (a[..., 2] == SHADOW[2])
    m[: bottom - 6] = False
    a[m, 3] = 0
    return Image.fromarray(a)


scene = np.array(Image.open(ROOF).convert('RGB')).reshape(-1, 3)
pal = np.unique(scene, axis=0).astype(float)


def palettize(im):
    if not PAL:
        return im
    a = np.array(im).astype(float)
    rgb = a[..., :3].reshape(-1, 3)
    d = ((rgb[:, None, :] - pal[None, :, :]) ** 2).sum(-1)
    near = pal[d.argmin(1)]
    out = (rgb * 0.4 + near * 0.6).round()
    a[..., :3] = out.reshape(a.shape[0], a.shape[1], 3)
    return Image.fromarray(a.astype(np.uint8))


def place(im, ref_box):
    """Paste into a 44x44 cell so ref_box's bottom sits on FOOT and its centre on MIDX."""
    cell = Image.new('RGBA', (CELL, CELL))
    x0, y0, x1, y1 = ref_box
    cell.alpha_composite(im, (MIDX - (x0 + x1) // 2, FOOT - y1))
    return cell


sheet = Image.new('RGBA', (CELL * 8, CELL * 4))
for row, d in enumerate(['south', 'north', 'east']):
    frames = [no_shadow(f.convert('RGBA').copy()) for f in ImageSequence.Iterator(Image.open(os.path.join(SRC, 'Idle_v3_walking_%s.gif' % d)))]
    ref = frames[0].getbbox()
    for i, f in enumerate(frames[:8]):
        sheet.alpha_composite(place(palettize(f), ref), (i * CELL, row * CELL))
idle_zip = [os.path.basename(p) for p in glob.glob(os.path.join(SRC, '*.zip')) if 'Idle-spritesheet' not in p and 'craftsman' in p][0]
for i, d in enumerate(['south', 'north', 'east']):
    im = no_shadow(from_zip(idle_zip, 'rotations/%s.png' % d))
    sheet.alpha_composite(place(palettize(im), im.getbbox()), (i * CELL, 3 * CELL))
north = no_shadow(from_zip(idle_zip, 'rotations/north.png'))
nb = north.getbbox()
sheet.alpha_composite(place(palettize(north), nb), (3 * CELL, 3 * CELL))
swing = Image.new('RGBA', north.size)
waist = nb[1] + (nb[3] - nb[1]) * 11 // 20
swing.alpha_composite(north.crop((0, waist, north.width, north.height)), (0, waist))
swing.alpha_composite(north.crop((0, 0, north.width, waist)), (0, 1))
sheet.alpha_composite(place(palettize(swing), nb), (4 * CELL, 3 * CELL))
sheet.save(os.path.join(OUT, 'hero.png'))

for name, key in [('workbench', 'workbench'), ('rain_collector', 'rainwater'), ('campfire', 'campfire')]:
    z = [os.path.basename(p) for p in glob.glob(os.path.join(SRC, '*%s*.zip' % key))][0]
    im = from_zip(z, '.png')
    im = palettize(im.crop(im.getbbox()))
    im.save(os.path.join(OUT, name + '.png'))
print('prepared', 'with palette' if PAL else 'raw')

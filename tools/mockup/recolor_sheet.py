"""Companion looks from the PixelLab hero sheet (12/13 home demo): same body, other clothes
and hair. Repaints by colour band so the shading stays:
- clothes (olive/khaki: hue 38-75, low saturation) -> 'coat' hue/saturation
- vest and straps (brown: hue 18-31, saturation > 0.45, value < 0.56) -> 'vest'
- hair (very dark brown) -> 'hair' value multiplier and tint
Usage: python3 recolor_sheet.py <hero.png> <out_dir>"""
import sys, os, colorsys
import numpy as np
from PIL import Image

SRC, OUT = sys.argv[1], sys.argv[2]
os.makedirs(OUT, exist_ok=True)

LOOKS = {
    # name: coat (hue deg, sat mult, val mult), vest (hue, sat, val) or None, hair (r, g, b) mult
    'harin':    dict(coat=(4, 2.6, 1.15), vest=(220, 0.25, 0.8), hair=(1.9, 1.3, 1.0)),
    'seoyeon':  dict(coat=(170, 1.6, 1.55), vest=(0, 0.0, 1.6), hair=(0.8, 0.8, 0.9)),
    'minjun':   dict(coat=(215, 2.4, 1.1), vest=(30, 0.5, 0.9), hair=(1.0, 1.0, 1.0)),
    'visitor1': dict(coat=(48, 3.2, 1.6), vest=(48, 0.4, 0.6), hair=(1.5, 1.4, 1.3)),
    'visitor2': dict(coat=(0, 0.0, 1.05), vest=(270, 0.25, 0.7), hair=(0.6, 0.6, 0.7)),
}

im = np.array(Image.open(SRC).convert('RGBA')).astype(float) / 255.0
rgb = im[..., :3]
hsv = np.zeros_like(rgb)
flat = rgb.reshape(-1, 3)
hsv_flat = np.array([colorsys.rgb_to_hsv(*p) for p in flat]).reshape(rgb.shape)
H, S, V = hsv_flat[..., 0] * 360, hsv_flat[..., 1], hsv_flat[..., 2]
alpha = im[..., 3] > 0
coat = alpha & (H >= 38) & (H <= 75) & (S >= 0.08) & (S <= 0.55) & (V > 0.12)
vest = alpha & (H >= 18) & (H <= 31) & (S > 0.45) & (V < 0.56)
hair = alpha & ((H <= 20) | (H >= 340)) & (V < 0.2) & (S > 0.25) & (S < 0.45)


def paint(mask, hue, smul, vmul, out):
    hh = np.full(mask.sum(), hue / 360.0)
    ss = np.clip(S[mask] * smul, 0, 1)
    vv = np.clip(V[mask] * vmul, 0, 1)
    out[mask] = np.array([colorsys.hsv_to_rgb(a, b, c) for a, b, c in zip(hh, ss, vv)])


for name, look in LOOKS.items():
    out = rgb.copy()
    paint(coat, *look['coat'], out)
    if look['vest']:
        paint(vest, *look['vest'], out)
    out[hair] = np.clip(rgb[hair] * np.array(look['hair']), 0, 1)
    img = np.dstack([out, im[..., 3]])
    Image.fromarray((img * 255).round().astype(np.uint8), 'RGBA').save(os.path.join(OUT, name + '.png'))
print('looks:', ', '.join(LOOKS))

"""A stand-in for the fourth companion until his own art is drawn: Minjun with other clothes and grey hair.
Usage: python3 stand_in.py <art folder>"""
import colorsys, glob, os, shutil, sys
import numpy as np
from PIL import Image

src, dst = (os.path.join(sys.argv[1], 'characters', n) for n in ('minjun', 'taeo'))
os.makedirs(dst, exist_ok=True)
for f in sorted(glob.glob(src + '/*.png')):
    a = np.array(Image.open(f).convert('RGBA'))
    for c in np.unique(a.reshape(-1, 4), axis=0):
        if c[3] == 0:
            continue
        h, s, v = colorsys.rgb_to_hsv(*(c[:3] / 255.0))
        if (h > 0.90 or h < 0.02) and s > 0.35:              # wine-red sleeves -> slate blue
            h, s = 0.58, s * 0.62
        elif 0.02 <= h < 0.12 and v < 0.36 and s > 0.2:       # dark brown hair, beard, seams -> grey
            s, v = s * 0.25, min(1.0, v * 1.55)
        else:
            continue
        rgb = [round(x * 255) for x in colorsys.hsv_to_rgb(h, s, v)]
        a[(a == c).all(-1)] = rgb + [int(c[3])]
    Image.fromarray(a).save(os.path.join(dst, os.path.basename(f)))
shutil.copyfile(src + '/hands.json', dst + '/hands.json')
print(len(glob.glob(dst + '/*.png')), 'pictures')

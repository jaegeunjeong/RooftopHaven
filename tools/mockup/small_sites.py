"""The five buildings on the city map at three quarters of the painted size (01/01): 96x72 -> 72x54.
Usage: python3 tools/mockup/small_sites.py <ai_raw/place_astra2> <art/places>"""
import sys
import numpy as np
from PIL import Image

W, H = 72, 54
for n in ('store', 'hardware', 'mall', 'gas', 'junkyard'):
    a = np.array(Image.open(f'{sys.argv[1]}/site_{n}.png').convert('RGBA')).astype(float)
    a[..., :3] *= a[..., 3:] / 255
    b = np.stack([np.array(Image.fromarray(a[..., c].astype('f4')).resize((W, H), Image.BOX)) for c in range(4)], -1)
    al = b[..., 3:]
    rgb = np.where(al > 0, b[..., :3] / np.maximum(al, 1) * 255, 0)
    rgb = (rgb - 128) * 1.12 + 126                       # averaging greys it a little: give some back
    Image.fromarray(np.concatenate([rgb.clip(0, 255), np.where(al > 120, 255, 0)], -1).astype('u1')).save(f'{sys.argv[2]}/site_{n}.png', optimize=True)

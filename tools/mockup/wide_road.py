"""Widens the road at the bottom of the yard map (01/01): 100 px -> 260 px, three lanes, out of the
road that is already painted. Usage: python3 tools/mockup/wide_road.py <yard_base.png, 960x700> <out.png>"""
import sys
import numpy as np
from PIL import Image

a = np.array(Image.open(sys.argv[1]).convert('RGBA'))
assert a.shape[:2] == (700, 960), 'already widened?'
road = a[610:690]                                          # asphalt and lane marks, no edges
inner = road[:, 4:956]
def lane(shift, flip):
    b = np.roll(inner, shift, 1)
    return np.concatenate([road[:, :4], b[:, ::-1] if flip else b, road[:, 956:]], 1)
out = np.zeros((860, 960, 4), np.uint8)
out[:690] = a[:690]
out[690:770] = lane(430, True)
out[770:850] = lane(190, False)
out[850:] = a[690:]
rng = np.random.default_rng(7)                             # seams: the two sides mixed pixel by pixel
def mix(y, above, below, n=10):                            # rows y-n..y+n
    for k in range(-n, n):
        pick = rng.random(960) < (k + n + .5) / (2 * n)
        out[y + k] = np.where(pick[:, None], below(k), above(k))
B, C = lane(430, True), lane(190, False)
mix(690, lambda k: a[680 + k] if k >= 0 else a[690 + k], lambda k: B[k] if k >= 0 else B[-k])
mix(770, lambda k: B[70 + k] if k >= 0 else B[80 + k], lambda k: C[k] if k >= 0 else C[-k])
Image.fromarray(out).save(sys.argv[2], optimize=True)

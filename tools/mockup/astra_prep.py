"""Tidy the Astra originals (assets/ai_raw, not in git) into art/ (12/27).
People: 96px cells, 80 tall, feet on y=87; the shirt green and trouser blue are pulled toward
the dusty palette. Workbench: 160x112, 144 wide, floor line y=107; copied as is.
Usage: python3 tools/mockup/astra_prep.py <ai_raw dir> <art dir>"""
import colorsys, os, sys
import numpy as np
from PIL import Image

def tone(a):
    """Every opaque colour once: olive and denim get greyer and darker, the rest stays."""
    for c in {tuple(int(v) for v in p) for p in a[a[..., 3] > 0][:, :3]}:
        h, s, v = colorsys.rgb_to_hsv(*[x / 255 for x in c])
        if 0.16 < h < 0.42 and s > 0.15:
            n = (h * 0.75 + 0.0325, s * 0.72, v * 0.88)
        elif 0.5 < h < 0.68 and s > 0.15:
            n = (h, s * 0.55, v * 0.85)
        else:
            continue
        a[(a[..., :3] == c).all(-1) & (a[..., 3] > 0), :3] = [round(x * 255) for x in colorsys.hsv_to_rgb(*n)]
    return a


def put(src, dst, toned):
    a = np.array(Image.open(os.path.join(RAW, src)).convert('RGBA'))
    assert set(np.unique(a[..., 3])) <= {0, 255}, src + ': half-transparent pixels'
    os.makedirs(os.path.dirname(os.path.join(ART, dst)), exist_ok=True)
    Image.fromarray(tone(a) if toned else a).save(os.path.join(ART, dst))


if __name__ == '__main__':
    RAW, ART = sys.argv[1], sys.argv[2]
    for n in ['walk_front', 'walk_back', 'walk_right', 'idle_front', 'idle_back', 'idle_right']:
        put(f'hero_astra_v2/{n}.png', f'characters/hero/hero_{n}.png', True)
    put('hero_astra_v2/hammer_right.png', 'characters/hero/hero_hammer_right.png', True)
    put('workbench_astra/smooth/hammer_back.png', 'characters/hero/hero_hammer_back.png', True)
    put('workbench_astra/smooth/sparks_back.png', 'characters/hero/hero_hammer_back_sparks.png', False)
    for n in ['workbench', 'workbench_building', 'workbench_broken', 'workbench_emissive']:
        put(f'workbench_astra/{n}.png', f'facilities/workbench/{n}.png', False)
    print('done')

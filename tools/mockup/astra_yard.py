"""Copy the Astra pictures for the garage yard (12/27) from assets/ai_raw (not in git) into art/.
They came in exactly the asked sizes, so nothing is redrawn; the maker's previews stay behind.
Only the hero (v4, and the fighting moves of v5) gets the shirt and trousers pulled toward the dusty palette, as v2 did.
Usage: python3 tools/mockup/astra_yard.py <ai_raw dir> <art dir>"""
import glob, json, os, shutil, sys
import numpy as np
from PIL import Image
from astra_prep import tone

RAW, ART = sys.argv[1], sys.argv[2]
FOLDERS = {
    'yard_astra': 'yard/map', 'fence_astra': 'yard/fence', 'gate_astra': 'yard/fence', 'fx_astra': 'yard/fx',
    'car_astra': 'yard/car', 'defense_astra': 'yard/defense', 'inside_astra': 'yard/facility',
    'yard_facility_astra': 'yard/facility', 'weapon_astra': 'yard/weapon', 'icons_astra': 'items',
    'place_astra': 'places', 'seoyeon_astra': 'characters/seoyeon', 'harin_astra': 'characters/harin',
    'hero_astra_v4': 'characters/hero', 'hero_astra_v5': 'characters/hero', 'broken_astra': 'yard/facility', 'minjun_astra': 'characters/minjun', 'infected_astra': 'characters/infected', 'infected_astra2': 'characters/infected', 'car_astra2': 'yard/car', 'place_astra2': 'places', 'taeo_astra': 'characters/taeo', 'trader_astra': 'characters/trader',
}
n = 0
for src, dst in FOLDERS.items():
    os.makedirs(os.path.join(ART, dst), exist_ok=True)
    for f in sorted(glob.glob(os.path.join(RAW, src, '*'))):
        name = os.path.basename(f)
        if name in ('icons_preview.png', 'bed.png', 'atlas.json') or not name.endswith(('.png', '.json')):
            continue
        if name.startswith('weapon_'):
            dst = 'yard/weapon'
        elif name == 'blueprint.png':
            dst = 'items'
        elif name == 'tower_broken.png':
            dst = 'yard/defense'
        else:
            dst = FOLDERS[src]
        if src == 'hero_astra_v5' and name == 'hands.json':      # v5 only knows its own moves: add them to v4's
            both = json.load(open(os.path.join(RAW, 'hero_astra_v4', name)))
            both.update(json.load(open(f)))
            json.dump(both, open(os.path.join(ART, dst, name), 'w'))
        elif src.startswith('hero_astra') and name.endswith('.png') and not name.startswith(('sparks', 'weapon')):
            Image.fromarray(tone(np.array(Image.open(f).convert('RGBA')))).save(os.path.join(ART, dst, name))
        else:
            shutil.copyfile(f, os.path.join(ART, dst, name))
        n += 1
print(n, 'files')

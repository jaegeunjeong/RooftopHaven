"""Copy the Astra pictures for the garage yard (12/27) from assets/ai_raw (not in git) into art/.
They came in exactly the asked sizes, so nothing is redrawn; the maker's previews stay behind.
Usage: python3 tools/mockup/astra_yard.py <ai_raw dir> <art dir>"""
import glob, os, shutil, sys

RAW, ART = sys.argv[1], sys.argv[2]
FOLDERS = {
    'yard_astra': 'yard/map', 'fence_astra': 'yard/fence', 'gate_astra': 'yard/fence', 'fx_astra': 'yard/fx',
    'car_astra': 'yard/car', 'defense_astra': 'yard/defense', 'inside_astra': 'yard/facility',
    'yard_facility_astra': 'yard/facility', 'weapon_astra': 'yard/weapon', 'icons_astra': 'items',
    'place_astra': 'places', 'seoyeon_astra': 'characters/seoyeon', 'harin_astra': 'characters/harin',
    'minjun_astra': 'characters/minjun', 'infected_astra': 'characters/infected',
}
n = 0
for src, dst in FOLDERS.items():
    os.makedirs(os.path.join(ART, dst), exist_ok=True)
    for f in sorted(glob.glob(os.path.join(RAW, src, '*'))):
        name = os.path.basename(f)
        if name in ('icons_preview.png', 'bed.png') or not name.endswith(('.png', '.json')):
            continue
        shutil.copyfile(f, os.path.join(ART, dst, name))
        n += 1
print(n, 'files')

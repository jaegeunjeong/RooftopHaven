"""The two one-day marks on the city map: a distress call and a full crate. Usage: python3 map_marks.py <art folder>"""
import os, sys
from PIL import Image, ImageDraw

OUT = os.path.join(sys.argv[1], 'places')
INK = (28, 22, 20, 255)

# a red speech bubble that calls SOS
m = Image.new('RGBA', (32, 32), (0, 0, 0, 0)); d = ImageDraw.Draw(m)
d.rounded_rectangle((1, 2, 30, 20), 4, fill=(176, 44, 32, 255), outline=INK)
d.line((4, 3, 27, 3), fill=(226, 92, 68, 255)); d.line((3, 19, 28, 19), fill=(122, 26, 22, 255))
d.polygon([(12, 20), (20, 20), (16, 28)], fill=(176, 44, 32, 255)); d.line((11, 21, 16, 29), fill=INK); d.line((21, 21, 16, 29), fill=INK)
S = ['###', '#..', '###', '..#', '###']; O = ['###', '#.#', '#.#', '#.#', '###']
for k, g in enumerate((S, O, S)):
    for y, row in enumerate(g):
        for x, c in enumerate(row):
            if c == '#':
                px, py = 5 + k * 8 + x * 2, 6 + y * 2
                d.rectangle((px, py, px + 1, py + 1), fill=(255, 240, 214, 255))
m.save(os.path.join(OUT, 'mark_help.png'))

# a crate too full to close
m = Image.new('RGBA', (32, 32), (0, 0, 0, 0)); d = ImageDraw.Draw(m)
for x, c, h in ((7, (196, 74, 48), 8), (12, (214, 176, 92), 6), (17, (84, 132, 150), 9), (22, (150, 160, 92), 7)):
    d.rectangle((x, 15 - h, x + 4, 15), fill=c + (255,), outline=INK); d.line((x + 1, 16 - h, x + 1, 14), fill=tuple(min(255, v + 40) for v in c) + (255,))
d.rectangle((3, 14, 28, 29), fill=(134, 92, 52, 255), outline=INK)
for y in (18, 23):
    d.line((4, y, 27, y), fill=(84, 54, 32, 255)); d.line((4, y + 1, 27, y + 1), fill=(168, 120, 72, 255))
for x in (4, 25):
    d.rectangle((x, 15, x + 2, 28), fill=(108, 72, 42, 255)); d.point((x + 1, 16), fill=(220, 210, 190, 255)); d.point((x + 1, 27), fill=(220, 210, 190, 255))
for x, y in ((29, 6), (3, 5)):                       # two glints
    d.line((x - 2, y, x + 2, y), fill=(255, 226, 120, 255)); d.line((x, y - 2, x, y + 2), fill=(255, 226, 120, 255)); d.point((x, y), fill=(255, 255, 230, 255))
m.save(os.path.join(OUT, 'mark_goods.png'))

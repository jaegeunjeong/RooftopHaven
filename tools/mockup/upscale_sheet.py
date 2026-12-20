"""TEMPORARY (2026-12-20): people about 42 tall for the demo until the 48px PixelLab
sprites exist. Blows the 44px-cell sheets up 1.5x (nearest) into 66px cells. The pixels come
out uneven (some 1, some 2 wide), so this is only for judging size, never for the game.
Usage: python3 upscale_sheet.py <sheet.png>... (writes <name>_x15.png beside each)"""
import sys, os
from PIL import Image
for p in sys.argv[1:]:
    im = Image.open(p).convert('RGBA')
    out = im.resize((round(im.width * 1.5), round(im.height * 1.5)), Image.NEAREST)
    base, ext = os.path.splitext(p)
    out.save(base + '_x15' + ext)
    print(os.path.basename(base) + '_x15', out.size)

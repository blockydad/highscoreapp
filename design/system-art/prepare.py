"""Prepares a system's photo and logo for the carousel cards.

  python3 -I design/system-art/prepare.py KEY PHOTO.png LOGO.png

Writes assets/system_images/KEY.png (trimmed, at most 900px) and
assets/system_logos/KEY.png (trimmed). Cards are black, so a dark logo
(its visible pixels average under 25% on their brightest channel, so
saturated colors like Atari red are kept) is recolored white,
keeping its shape and transparency.
"""
import sys
from PIL import Image

key, photo, logo = sys.argv[1:4]

ph = Image.open(photo).convert('RGBA')
ph = ph.crop(ph.getbbox())
ph.thumbnail((900, 900), Image.LANCZOS)
ph.save(f'assets/system_images/{key}.png', optimize=True)

lg = Image.open(logo).convert('RGBA')
lg = lg.crop(lg.getbbox())
px = [(r, g, b) for r, g, b, a in lg.get_flattened_data() if a > 128]
lum = sum(max(p) for p in px) / len(px) / 255
if lum < 0.25:
    alpha = lg.getchannel('A')
    lg = Image.new('RGBA', lg.size, (255, 255, 255, 0))
    lg.putalpha(alpha)
    print(f'{key}: logo brightness {lum:.2f}, recolored white')
else:
    print(f'{key}: logo brightness {lum:.2f}, kept as is')
lg.save(f'assets/system_logos/{key}.png', optimize=True)

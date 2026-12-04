"""Prepares a system's photo and logo for the carousel cards.

  python3 -I design/system-art/prepare.py KEY PHOTO.png LOGO.png

Writes assets/system_images/KEY.png (trimmed, at most 900px) and
assets/system_logos/KEY.png (trimmed). Cards are black, so a dark logo
(its visible pixels average under 25% on their brightest channel, so
saturated colors like Atari red are kept) is recolored white,
keeping its shape and transparency. A logo with no transparency on a white
background has the white turned into transparency ("color to alpha"), which
keeps soft edges and gradients intact.
"""
import sys
from PIL import Image

key, photo, logo = sys.argv[1:4]

ph = Image.open(photo).convert('RGBA')
ph = ph.crop(ph.getbbox())
ph.thumbnail((900, 900), Image.LANCZOS)
ph.save(f'assets/system_images/{key}.png', optimize=True)

lg = Image.open(logo).convert('RGBA')


def white_to_alpha(im):
    out = []
    for r, g, b, a in im.get_flattened_data():
        # Alpha is how far the pixel is from white; un-blend the color.
        al = max(255 - r, 255 - g, 255 - b) / 255
        if al <= 0.02:
            out.append((0, 0, 0, 0))
            continue
        un = [round(min(255, max(0, (c - 255 * (1 - al)) / al))) for c in (r, g, b)]
        out.append((*un, round(al * a)))
    res = Image.new('RGBA', im.size)
    res.putdata(out)
    return res


corners = [lg.getpixel(p) for p in [(0, 0), (lg.width - 1, 0),
                                    (0, lg.height - 1), (lg.width - 1, lg.height - 1)]]
opaque = lg.getchannel('A').getextrema()[0] == 255
if opaque and all(min(c[:3]) >= 245 for c in corners):
    lg = white_to_alpha(lg)
    print(f'{key}: white background removed')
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

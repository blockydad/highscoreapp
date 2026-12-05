"""Prepares a system's photo and logo for the carousel cards.

  python3 -I design/system-art/prepare.py KEY PHOTO.png LOGO.png [--glow]

Writes assets/system_images/KEY.png (trimmed, at most 900px) and
assets/system_logos/KEY.png (trimmed, at most 800px). Cards are black, so a dark logo
(its visible pixels average under 25% on their brightest channel, so
saturated colors like Atari red are kept) is recolored white,
keeping its shape and transparency. A logo with no transparency on a white
background has the white turned into transparency ("color to alpha"), which
keeps soft edges and gradients intact. Art on a solid black background (as
AI image tools produce for glowing neon art) has the black turned into
transparency the same way, so glows fade out smoothly over the black cards.

--glow adds a soft cream rim light behind the photo, for consoles that are
mostly black and would otherwise vanish into the black card.
"""
import sys
from PIL import Image, ImageFilter

key, photo, logo = sys.argv[1:4]
glow = '--glow' in sys.argv[4:]


def add_glow(im):
    """Puts a soft cream halo, shaped like the photo, behind it."""
    pad = max(im.size) // 20
    canvas = Image.new('RGBA', (im.width + 2 * pad, im.height + 2 * pad))
    canvas.paste(im, (pad, pad))
    alpha = canvas.getchannel('A').point(lambda a: 255 if a > 40 else 0)
    alpha = alpha.filter(ImageFilter.MaxFilter(5))
    alpha = alpha.filter(ImageFilter.GaussianBlur(pad / 2.5))
    alpha = alpha.point(lambda a: round(a * 0.55))
    halo = Image.new('RGBA', canvas.size, (245, 240, 220, 0))
    halo.putalpha(alpha)
    return Image.alpha_composite(halo, canvas)

def black_to_alpha(im):
    out = []
    for r, g, b, a in im.get_flattened_data():
        al = max(r, g, b) / 255
        if al <= 0.03:  # JPEG noise in the black
            out.append((0, 0, 0, 0))
            continue
        out.append((round(r / al), round(g / al), round(b / al), round(al * a)))
    res = Image.new('RGBA', im.size)
    res.putdata(out)
    return res


def on_black(im):
    corners = [im.getpixel(p) for p in [(2, 2), (im.width - 3, 2),
                                        (2, im.height - 3), (im.width - 3, im.height - 3)]]
    opaque = im.getchannel('A').getextrema()[0] == 255
    return opaque and all(max(c[:3]) <= 10 for c in corners)


ph = Image.open(photo).convert('RGBA')
if on_black(ph):
    ph = black_to_alpha(ph)
    print(f'{key}: photo black background removed')
ph = ph.crop(ph.getbbox())
if glow:
    ph = add_glow(ph)
    print(f'{key}: rim glow added')
ph.thumbnail((900, 900), Image.LANCZOS)
ph.save(f'assets/system_images/{key}.png', optimize=True)

lg = Image.open(logo).convert('RGBA')
if on_black(lg):
    lg = black_to_alpha(lg)
    print(f'{key}: logo black background removed')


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
lg.thumbnail((800, 800), Image.LANCZOS)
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

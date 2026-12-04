"""Cuts a console photo off a plain light background and upscales small photos.

  python3 -I design/system-art/photo_cutout.py PHOTO.png OUT.png PREVIEW.png

Flood-fills the background from the corners (so light parts of the console,
like a beige case, stay solid), also clears near-white patches, and scales
photos under 700px up with a light sharpen. Add a glow afterwards with
prepare.py --glow if the console is dark.
"""
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
im=Image.open(sys.argv[1]).convert('RGB')
w,h=im.size
m=im.copy()
for p in [(0,0),(w-1,0),(0,h-1),(w-1,h-1)]:
    ImageDraw.floodfill(m,p,(255,0,255),thresh=40)
arr=np.asarray(im).astype(int)
bgm=np.all(np.asarray(m)==[255,0,255],axis=2)|((arr.min(2)>215)&((arr.max(2)-arr.min(2))<15))
alpha=Image.fromarray(((~bgm)*255).astype('uint8')).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.7))
im.putalpha(alpha)
im=im.crop(im.getbbox())
if max(im.size)<700:
    k=700/max(im.size)
    im=im.resize((round(im.width*k),round(im.height*k)),Image.LANCZOS).filter(ImageFilter.UnsharpMask(2,60,2))
im.save(sys.argv[2])
bk=Image.new('RGBA',im.size,(0,0,0,255)); bk.alpha_composite(im); bk.save(sys.argv[3])

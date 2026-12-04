"""Pulls a colorful logo off a busy banner background (used for Atari 8-bit).

  python3 -I design/system-art/logo_from_banner.py BANNER.jpg OUT.png PREVIEW.png

Keeps saturated pixels as they are, drops the gray background, and turns
dark text that sits on a light area into white so it shows on black cards.
Then run the result through prepare.py as the logo.
"""
import sys
import numpy as np
from PIL import Image, ImageFilter
src=sys.argv[1]
im=Image.open(src).convert('RGB')
a=np.asarray(im).astype(float)
s=a.max(2)-a.min(2)
def f(arr,*flt):
    m=Image.fromarray(np.clip(arr,0,255).astype('uint8'))
    for x in flt: m=m.filter(x)
    return np.asarray(m).astype(float)
col=(s>35)*255.0
col=f(col,ImageFilter.MedianFilter(3),ImageFilter.MaxFilter(3),ImageFilter.MinFilter(3),ImageFilter.GaussianBlur(0.8))/255
near=f(col*255,ImageFilter.MaxFilter(15))/255
gray=a.mean(2)
bg=f(gray,ImageFilter.MaxFilter(15),ImageFilter.GaussianBlur(6))
d=bg-gray
aink=np.clip((d-70)/60,0,1)*np.clip((bg-140)/30,0,1)*(1-near)
al=np.clip(col+aink,0,1)
rgb=a*col[...,None]+255*aink[...,None]
rgb=np.where(al[...,None]>0, rgb/np.maximum(al,1e-3)[...,None],0)
out=Image.fromarray(np.dstack([np.clip(rgb,0,255),al*255]).astype('uint8'),'RGBA')
out=out.crop(out.getbbox())
out.save(sys.argv[2])
bk=Image.new('RGBA',out.size,(26,26,26,255)); bk.alpha_composite(out); bk.save(sys.argv[3])

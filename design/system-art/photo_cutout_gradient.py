"""Cuts a photo off a white background whose soft floor shadow fades into the
object: grows the background inward through smooth, light steps only.

  python3 -I design/system-art/photo_cutout_gradient.py PHOTO OUT.png STEP MIN_LUMA

TRS-80 CoCo 1 used STEP=4, MIN_LUMA=150.
"""
import sys
from collections import deque
import numpy as np
from PIL import Image, ImageFilter
src,dst,step,minl=sys.argv[1],sys.argv[2],float(sys.argv[3]),float(sys.argv[4])
im=Image.open(src).convert('RGB')
L=np.asarray(im.convert('L').filter(ImageFilter.GaussianBlur(1))).astype(float)
H,W=L.shape; bg=np.zeros((H,W),bool); q=deque()
for y in range(H):
    for x in (0,W-1): bg[y,x]=1; q.append((y,x))
for x in range(W):
    for y in (0,H-1): bg[y,x]=1; q.append((y,x))
while q:
    y,x=q.popleft(); v=L[y,x]
    for dy,dx in ((1,0),(-1,0),(0,1),(0,-1)):
        ny,nx=y+dy,x+dx
        if 0<=ny<H and 0<=nx<W and not bg[ny,nx]:
            u=L[ny,nx]
            if u>=minl and abs(u-v)<=step:
                bg[ny,nx]=1; q.append((ny,nx))
a=Image.fromarray(((~bg)*255).astype('uint8')).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
im.putalpha(a); im=im.crop(im.getbbox()); im.save(dst)
bk=Image.new('RGBA',im.size,(0,0,0,255)); bk.alpha_composite(im); bk.thumbnail((700,700)); bk.save(dst.replace('.png','_prev.png'))
print(im.size)

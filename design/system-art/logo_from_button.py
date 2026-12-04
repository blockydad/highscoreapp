"""Lifts the lettering out of a glossy button-style logo (used for Bally Astrocade).

  python3 -I design/system-art/logo_from_button.py BUTTON.png OUT.png

Keeps the bright text inside the button, and drops the button body, its rim
and thin shine lines (blobs thinner than 3px). Writes logo_dark.png as a preview.
"""
import sys
from collections import deque
from PIL import Image, ImageFilter
import numpy as np
src,dst=sys.argv[1],sys.argv[2]
im=Image.open(src).convert('RGBA')
pill=im.getchannel('A').point(lambda v:255 if v>128 else 0).filter(ImageFilter.MinFilter(9))
a=np.asarray(im).astype(float)
inner=np.asarray(pill)>0
mx=a[...,:3].max(2)
al=np.clip((mx-60)/60,0,1)*inner
# Keep only letter-shaped blobs: drop thin rim highlights and specks.
on=al>0.3
H,W=on.shape; seen=np.zeros_like(on); keep=np.zeros_like(on)
for y in range(H):
    for x in range(W):
        if on[y,x] and not seen[y,x]:
            q=deque([(y,x)]); seen[y,x]=1; px=[]
            while q:
                cy,cx=q.popleft(); px.append((cy,cx))
                for dy in (-1,0,1):
                    for dx in (-1,0,1):
                        ny,nx=cy+dy,cx+dx
                        if 0<=ny<H and 0<=nx<W and on[ny,nx] and not seen[ny,nx]:
                            seen[ny,nx]=1; q.append((ny,nx))
            ys=[p[0] for p in px]; xs=[p[1] for p in px]
            h=max(ys)-min(ys)+1; w=max(xs)-min(xs)+1
            if len(px)>=30 and len(px)/max(w,h)>=3:
                for p in px: keep[p]=1
keep=np.asarray(Image.fromarray((keep*255).astype('uint8')).filter(ImageFilter.MaxFilter(3)))>0
al=al*keep
out=Image.fromarray(np.dstack([a[...,:3]*(al[...,None]>0),al*255]).astype('uint8'),'RGBA')
out=out.crop(out.getbbox())
out=out.resize((out.width*3,out.height*3),Image.LANCZOS)
out.save(dst)
bk=Image.new('RGBA',out.size,(26,26,26,255)); bk.alpha_composite(out); bk.save('logo_dark.png')
print(out.size)

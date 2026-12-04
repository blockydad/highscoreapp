"""Cuts a photo off white, also clearing white pockets enclosed by cables and
dropping stray fragments (keeps the largest piece). Used for IBM PC.

  python3 -I design/system-art/photo_cutout_pockets.py PHOTO OUT.png PREVIEW.png
"""
import sys
from collections import deque
from PIL import Image, ImageFilter
import numpy as np
im=Image.open(sys.argv[1]).convert('RGB')
a=np.asarray(im).astype(int); h,w=a.shape[:2]
def components(mask):
    lab=np.zeros(mask.shape,np.int32); n=0; sizes=[0]
    for y0 in range(h):
        row=mask[y0]
        for x0 in np.nonzero(row & (lab[y0]==0))[0]:
            if lab[y0,x0]: continue
            n+=1; q=deque([(y0,x0)]); lab[y0,x0]=n; s=0
            while q:
                y,x=q.popleft(); s+=1
                for ny,nx in ((y+1,x),(y-1,x),(y,x+1),(y,x-1)):
                    if 0<=ny<h and 0<=nx<w and mask[ny,nx] and not lab[ny,nx]:
                        lab[ny,nx]=n; q.append((ny,nx))
            sizes.append(s)
    return lab,np.array(sizes)
white=a.min(2)>238
lab,sizes=components(white)
edge=set(np.unique(np.concatenate([lab[0],lab[-1],lab[:,0],lab[:,-1]])))-{0}
bg=np.isin(lab,list(edge))|np.isin(lab,np.nonzero(sizes>800)[0][1:] if len(sizes)>1 else [])
fg=np.asarray(Image.fromarray(((~bg)*255).astype('uint8')).filter(ImageFilter.MedianFilter(5)))>128
lab2,s2=components(fg)
keep=lab2==(np.argmax(s2[1:])+1)
alpha=Image.fromarray((keep*255).astype('uint8')).filter(ImageFilter.GaussianBlur(0.7))
c=im.convert('RGBA'); c.putalpha(alpha); c=c.crop(alpha.getbbox()); c.thumbnail((900,900),Image.LANCZOS); c.save(sys.argv[2]); print(c.size)
bk=Image.new('RGBA',c.size,(90,60,30,255)); bk.alpha_composite(c); bk.save(sys.argv[3])

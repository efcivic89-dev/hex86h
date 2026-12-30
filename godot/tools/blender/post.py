import json,glob,os
from PIL import Image
import numpy as np
d='/tmp/claude-0/s/692041324091/scratchpad/bl/out/'; g='/home/claude/hex86h/godot/assets/hq/'
m=json.load(open(g+'hq.json')) if os.path.exists(g+'hq.json') else {}
for f in glob.glob(d+'*.json'):
    n=os.path.basename(f)[:-5]
    if not os.path.exists(d+n+'.png'): continue
    if os.path.getmtime(d+n+'.png') < os.path.getmtime(d+n+'.json')-5: continue
    m[n]=json.load(open(f))
    im=np.array(Image.open(d+n+'.png').convert('RGBA')).astype(float)
    a=np.clip((im[...,3]/255-0.10)/0.90,0,1)
    h,w=a.shape; F=70
    ys=np.minimum(np.arange(h),h-1-np.arange(h))/F; xs=np.minimum(np.arange(w),w-1-np.arange(w))/F
    k=np.clip(np.minimum(ys[:,None],xs[None,:]),0,1); k=k*k*(3-2*k)
    im[...,3]=a*k*255
    Image.fromarray(im.astype('uint8')).save(g+n+'.png')
json.dump(m,open(g+'hq.json','w'))
print(sorted(m))

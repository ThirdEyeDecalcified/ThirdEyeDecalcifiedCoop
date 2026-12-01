import glob, os, sys
import numpy as np
from PIL import Image
def lum(a): return a @ np.array([0.299, 0.587, 0.114])
def ramp(l, stops):
    xs=[p for p,_ in stops]; o=np.zeros(l.shape+(3,))
    for c in range(3): o[...,c]=np.interp(l,xs,[col[c] for _,col in stops])
    return o
def make(S):
    y,x=np.mgrid[0.1275:0.1355:S*1j,-0.7475:-0.7395:S*1j]
    c=x+1j*y; z=np.zeros_like(c); it=np.zeros(c.shape); inside=np.ones(c.shape,bool)
    for k in range(220):
        m=inside; z[m]=z[m]**2+c[m]; esc=m&(np.abs(z)>2)
        it[esc]=k+1-np.log2(np.log(np.abs(z[esc])+1e-9)+1e-9); inside&=~esc
    v=(np.sqrt(np.clip(it,0,None))/4)%1.0
    pat=ramp(v,[(0,(15,0,45)),(0.25,(120,0,180)),(0.5,(0,170,255)),(0.75,(100,255,170)),(1,(255,235,110))])
    pat[inside]=(10,0,30)
    return Image.fromarray(pat.astype(np.uint8))
pimg=make(int(sys.argv[1]))
if sys.argv[2]=='preview': pimg.resize((400,400)).save('/tmp/fr.jpg'); sys.exit()
for f in glob.glob('all/**/*_c.png', recursive=True):
    a=np.asarray(Image.open(f).convert('RGB')).astype(np.float32); h,w=a.shape[:2]
    p=np.asarray(pimg.resize((w,h),Image.BICUBIC),dtype=np.float32)
    l=lum(a)[...,None]/255; sh=np.clip(0.35+0.65*l/(l.mean()+1e-3)*0.6,0,1.6)
    Image.fromarray(np.clip(p*(0.2+0.8*sh),0,255).astype(np.uint8)).save('out4/Fractal/'+os.path.splitext(os.path.basename(f))[0]+'.jpg',quality=84)

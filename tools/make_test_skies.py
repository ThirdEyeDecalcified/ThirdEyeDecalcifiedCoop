import numpy as np
from PIL import Image, ImageFilter
W,H=4096,2048
rng=np.random.default_rng(7)
def lowres_noise(seed, s):
    r=np.random.default_rng(seed)
    a=r.random((H//s, W//s)).astype(np.float32)
    im=Image.fromarray((a*255).astype(np.uint8)).resize((W,H), Image.BICUBIC).filter(ImageFilter.GaussianBlur(s/3))
    return np.asarray(im).astype(np.float32)/255
def stars(img, n, seed):
    r=np.random.default_rng(seed)
    ys=(r.random(n)**0.7*H*0.62).astype(int); xs=r.integers(0,W,n)
    b=r.random(n)**3
    for y,x,v in zip(ys,xs,b):
        c=200+55*v
        img[y,x]=np.maximum(img[y,x],[c,c,c*1.0])
        if v>0.6:
            for dy,dx in ((0,1),(1,0),(0,-1),(-1,0)):
                yy,xx=y+dy,(x+dx)%W
                if 0<=yy<H: img[yy,xx]=np.maximum(img[yy,xx],[c*0.5]*3)
    return img
v=np.linspace(0,1,H,dtype=np.float32)[:,None]
# 1: Furon nebula
top=np.array([4,2,18],np.float32); hor=np.array([60,25,90],np.float32); gnd=np.array([10,6,14],np.float32)
t=np.clip(v/0.5,0,1)
sky=top*(1-t[...,None])+hor*t[...,None]
sky=np.where((v>0.5)[...,None], gnd+(hor-gnd)*np.exp(-(v-0.5)*25)[...,None], sky)
sky=np.broadcast_to(sky,(H,W,3)).copy()
n1=lowres_noise(1,64); n2=lowres_noise(2,16)
neb=np.clip((n1*0.75+n2*0.35-0.55)*3,0,1)*(v<0.5)
sky+=neb[...,None]*np.array([90,30,140],np.float32)+ (neb**2)[...,None]*np.array([40,120,140],np.float32)
sky=stars(sky,9000,3)
# ringed planet
cx,cy,R=int(W*0.3),int(H*0.28),230
yy,xx=np.mgrid[0:H,0:W]
d=np.sqrt((xx-cx)**2+(yy-cy)**2)
pl=d<R
shade=np.clip(1-((xx-cx+R*0.4)**2+(yy-cy+R*0.4)**2)**0.5/(R*1.9),0.05,1)
band=0.5+0.5*np.sin((yy-cy)/R*9+lowres_noise(4,32)*4)
col=np.stack([90+80*band,140+60*band,120+40*band],-1)*shade[...,None]
sky[pl]=col[pl]
ex=(xx-cx)/ (R*2.3); ey=(yy-cy)/(R*0.5)
rr=np.sqrt(ex**2+ey**2)
ring=(rr>0.75)&(rr<1.0)&~(pl&(yy<cy))
sky[ring]=sky[ring]*0.3+np.array([170,200,180])*0.7
Image.fromarray(np.clip(sky,0,255).astype(np.uint8)).save('./Furon_Nebula.png')
# 2: Red dusk
top=np.array([30,10,40],np.float32); hor=np.array([255,110,50],np.float32); gnd=np.array([40,15,10],np.float32)
t=np.clip(v/0.5,0,1)**1.8
sky=top*(1-t[...,None])+hor*t[...,None]
sky=np.where((v>0.5)[...,None], gnd+(hor-gnd)*np.exp(-(v-0.5)*18)[...,None], sky)
sky=np.broadcast_to(sky,(H,W,3)).copy()
cl=np.clip((lowres_noise(5,48)*0.8+lowres_noise(6,12)*0.3-0.6)*2.5,0,1)*((v>0.25)&(v<0.5))
sky=sky*(1-cl[...,None]*0.6)+cl[...,None]*np.array([255,160,120])*0.5
sky=stars(sky,3000,8)*1.0
cx,cy,R=int(W*0.62),int(H*0.43),90
d=np.sqrt((xx-cx)**2+(yy-cy)**2)
glow=np.exp(-d/220)[...,None]*np.array([255,200,120])
sky=sky+glow; sky[d<R]=[255,240,200]
Image.fromarray(np.clip(sky,0,255).astype(np.uint8)).save('./Red_Dusk.png')

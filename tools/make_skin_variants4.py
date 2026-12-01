import sys, os, glob, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
src, out = sys.argv[1], sys.argv[2]
only = sys.argv[3].split(",") if len(sys.argv) > 3 else None
rng0 = np.random.default_rng
def lum(a): return a @ np.array([0.299, 0.587, 0.114])
def ramp(l, stops):
    xs=[p for p,_ in stops]; o=np.zeros(l.shape+(3,))
    for c in range(3): o[...,c]=np.interp(l,xs,[col[c] for _,col in stops])
    return o
def noise(h, w, seed, octaves=5, base=4):
    r=rng0(seed); tot=np.zeros((h,w)); amp=1; s=0
    for o in range(octaves):
        n=base*2**o; g=r.random((n+1,n+1))
        tot+=np.asarray(Image.fromarray((g*255).astype(np.uint8)).resize((w,h),Image.BICUBIC),dtype=np.float32)/255*amp; s+=amp; amp*=0.5
    return tot/s
def part(name):
    l=name.lower()
    if 'jet' in l or 'pack' in l: return 'jetpack'
    if 'head' in l or 'hair' in l or 'eye' in l: return 'head'
    return 'body'
def shade(a, pat, k=0.8):
    l=lum(a)[...,None]/255; sh=np.clip(0.35+0.65*l/(l.mean()+1e-3)*0.6,0,1.6)
    return pat*(1-k+k*sh)
# ---- patterns (h, w) -> rgb float
def wood(h,w,seed=1):
    y,x=np.mgrid[0:h,0:w]/max(h,w)
    n=noise(h,w,seed,5,3)
    rings=np.sin((x*14+n*6)*math.pi*2)*0.5+0.5
    streak=noise(h,w,seed+5,4,2)
    v=np.clip(rings*0.6+streak*0.4,0,1)
    return ramp(v,[(0,(55,30,12)),(0.45,(110,66,30)),(0.8,(160,105,55)),(1,(200,150,90))])
def bark(h,w,seed=2):
    n=noise(h,w,seed,6,6)
    ridge=np.abs(np.sin(np.mgrid[0:h,0:w][1]/w*60+n*12))
    v=np.clip(ridge*0.7+n*0.5,0,1)
    return ramp(v,[(0,(30,20,12)),(0.4,(70,50,32)),(0.75,(110,85,60)),(1,(150,125,95))])
def leaves(h,w,seed=3):
    r=rng0(seed); img=Image.new('RGB',(w,h),(80,45,20)); d=ImageDraw.Draw(img)
    cols=[(200,40,20),(230,90,20),(240,160,30),(180,30,40),(150,70,20),(250,200,60)]
    for _ in range(int(w*h/1400)):
        cx,cy=r.random()*w,r.random()*h; s=r.uniform(14,38)*w/1024; a0=r.random()*math.tau
        pts=[]
        for k in range(10):
            ang=a0+k*math.tau/10; rr=s*(1.0 if k%2==0 else 0.45)
            pts.append((cx+math.cos(ang)*rr, cy+math.sin(ang)*rr))
        c=cols[r.integers(len(cols))]; d.polygon(pts, fill=c)
        d.line([(cx,cy),(cx+math.cos(a0)*s*1.3, cy+math.sin(a0)*s*1.3)], fill=(90,40,10), width=max(1,int(s/10)))
    return np.asarray(img,dtype=np.float32)
def grass(h,w,seed=4):
    r=rng0(seed); img=Image.new('RGB',(w,h),(40,70,20)); d=ImageDraw.Draw(img)
    for _ in range(int(w*h/180)):
        x,y=r.random()*w,r.random()*h; L=r.uniform(18,46)*h/1024; lean=r.uniform(-0.4,0.4)
        g=int(r.uniform(110,200)); d.line([(x,y),(x+lean*L,y-L)], fill=(int(g*0.45),g,int(g*0.25)), width=max(1,int(2*w/1024)))
    return np.asarray(img,dtype=np.float32)
def waves(h,w,seed=5):
    y,x=np.mgrid[0:h,0:w]/max(h,w); n=noise(h,w,seed,4,3)
    v=np.sin((y*22+np.sin(x*9+n*4)*0.8+n*2)*math.pi*2)*0.5+0.5
    base=ramp(v,[(0,(5,40,90)),(0.6,(20,110,170)),(0.88,(80,190,220)),(1,(240,250,255))])
    return base
def sand(h,w,seed=6):
    n=noise(h,w,seed,6,8); spk=rng0(seed).random((h,w))
    v=np.clip(n*0.8+spk*0.25,0,1)
    return ramp(v,[(0,(170,135,80)),(0.5,(215,185,130)),(1,(245,225,180))])
def beach(h,w,seed=7):
    y=np.mgrid[0:h,0:w][0]/h; n=noise(h,w,seed,4,3)
    m=np.clip((y+ (n-0.5)*0.25 -0.55)*8,0,1)[...,None]   # waves on top, sand below, with foam edge
    foam=np.exp(-((y+(n-0.5)*0.25-0.55)*20)**2)[...,None]
    return waves(h,w,seed)*(1-m)+sand(h,w,seed)*m+foam*np.array([255,255,255])*0.6
def octopus(h,w,seed=8):
    n=noise(h,w,seed,5,5)
    base=ramp(n,[(0,(90,10,40)),(0.5,(170,40,70)),(1,(230,110,120))])
    img=Image.fromarray(np.clip(base,0,255).astype(np.uint8)); d=ImageDraw.Draw(img); r=rng0(seed)
    for _ in range(int(w*h/9000)):
        cx,cy=r.random()*w,r.random()*h; s=r.uniform(8,26)*w/1024
        d.ellipse([cx-s,cy-s,cx+s,cy+s], fill=(240,170,170), outline=(120,20,50), width=max(1,int(s/4)))
        d.ellipse([cx-s*0.45,cy-s*0.45,cx+s*0.45,cy+s*0.45], fill=(150,30,60))
    return np.asarray(img,dtype=np.float32)
def arctic(h,w,seed=9):
    r=rng0(seed); pts=r.random((60,2))*[w,h]
    yy,xx=np.mgrid[0:h:2,0:w:2]
    d1=np.full(yy.shape,1e9); d2=np.full(yy.shape,1e9)
    for px,py in pts:
        d=np.hypot(xx-px,yy-py); m=d<d1; d2=np.where(m,d1,np.minimum(d2,d)); d1=np.where(m,d,d1)
    edge=np.clip(1-(d2-d1)/(6*w/1024),0,1)
    edge=np.asarray(Image.fromarray((edge*255).astype(np.uint8)).resize((w,h),Image.BILINEAR),dtype=np.float32)/255
    n=noise(h,w,seed,5,4)
    base=ramp(n,[(0,(140,190,220)),(0.6,(200,230,245)),(1,(245,252,255))])
    spark=(rng0(seed+1).random((h,w))>0.998)[...,None]*255
    return np.clip(base*(1-edge[...,None]*0.5)+edge[...,None]*np.array([255,255,255])*0.4+spark,0,255)
def opart(h,w,seed=10):
    y,x=np.mgrid[0:h,0:w]/max(h,w)
    cx,cy=0.5,0.5; r=np.hypot(x-cx,y-cy)
    bulge=1/(1+3*np.exp(-(r/0.25)**2))
    u=(x-cx)*bulge*24; v=(y-cy)*bulge*24
    chk=((np.floor(u)+np.floor(v))%2)
    return np.repeat(chk[...,None],3,2)*230+12
def anatomy(h,w,seed=11):
    y,x=np.mgrid[0:h,0:w]/max(h,w); n=noise(h,w,seed,5,4)
    fib=np.sin((x*90+n*10)*math.pi)*0.5+0.5
    muscle=ramp(np.clip(fib*0.6+n*0.5,0,1),[(0,(70,5,10)),(0.5,(150,25,30)),(0.85,(210,70,70)),(1,(240,150,140))])
    vn=noise(h,w,seed+3,6,3)
    vein=np.clip(1-np.abs(vn-0.5)/0.018,0,1)[...,None]
    vn2=noise(h,w,seed+7,6,5); vein2=np.clip(1-np.abs(vn2-0.5)/0.012,0,1)[...,None]
    return muscle*(1-vein*0.8)*(1-vein2*0.6)+vein*np.array([60,40,140])*0.8+vein2*np.array([90,30,120])*0.6
STYLES = {
 "Nature":  {"head": leaves, "body": lambda h,w: bark(h,w)*0.55+wood(h,w)*0.45, "jetpack": grass},
 "Beach":   {"head": waves, "body": beach, "jetpack": sand},
 "Octopus": {"head": octopus, "body": octopus, "jetpack": octopus},
 "Arctic":  {"head": arctic, "body": arctic, "jetpack": arctic},
 "OpArt":   {"head": opart, "body": opart, "jetpack": opart},
 "Anatomy": {"head": anatomy, "body": anatomy, "jetpack": anatomy},
}
files = glob.glob(os.path.join(src,'**','*_c.png'), recursive=True)
cache={}
for f in files:
    im=Image.open(f).convert('RGB')
    if im.width>1024: im=im.resize((im.width//2,im.height//2),Image.LANCZOS)
    a=np.asarray(im).astype(np.float32); h,w=a.shape[:2]
    name=os.path.splitext(os.path.basename(f))[0]; pt=part(name)
    for sname, parts in STYLES.items():
        if only and sname not in only: continue
        key=(sname,pt,h,w)
        if key not in cache: cache[key]=parts[pt](h,w)
        pat=cache[key]
        k=0.55 if sname=="OpArt" else 0.8
        os.makedirs(os.path.join(out,sname),exist_ok=True)
        Image.fromarray(np.clip(shade(a,pat,k),0,255).astype(np.uint8)).save(os.path.join(out,sname,name+'.jpg'),quality=86)
print(len(files),"x",len(STYLES) if not only else len(only))

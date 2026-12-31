# What the cow saucer and the mech bull are made of. Used by fit.py: python3 fit.py moothership mechabull
import numpy as np,sys
if "fit" not in sys.modules and hasattr(sys.modules["__main__"],"fbm"):sys.modules["fit"]=sys.modules["__main__"]
from fit import mix,sm,fbm,noise
from load import load
Z=[0,0,0]
add=lambda *a:list(np.sum(a,0))
def sky(x,k=.36):n=x.N[:,2]+(x.mid-.5)*.25;return .62+k*sm(.05,.95,n)+.16*k*sm(-.1,-.7,n)
def spots(p,k,o):   # the same sum as spots() in cow.cjs
    X,Y,Zz=p[:,0]*k+o,p[:,1]*k+o*1.7,p[:,2]*k-o
    return np.sin(1.05*X+1.3*np.sin(.9*Y+.4))+np.sin(1.15*Y+1.2*np.sin(.8*X+Zz+1.7))+.6*np.sin(1.7*Zz+.9*X-.6*Y)-.62
def pattern(x,rules,m,below,above):
    for part,(k,o,shift) in rules.items():
        q=m&x.on(part)
        if not q.any():continue
        f=spots(x.P[q]+np.array(shift),k,o)+(fbm(x.P[q],np.array([1.,1,1])*k*4,3,400)-.5)*.55+(noise(x.P[q],k*30,403)-.5)*.10
        t=sm(-.035,.035,f)[:,None];x.C[q]=np.array(below)*(1-t)+np.array(above)*t;x.R[q]=.36
def metal(x):
    b=x.bare;x.C[b]=(np.array([.74,.75,.76])*(sky(x)*(.90+.16*fbm(x.Q,(40,40,40),3,410)))[:,None])[b];x.Me[b]=.6;x.R[b]=(.2+.18*x.mid)[b]
def pinks(x):
    p=x.is_('pink');C=x.C;v=fbm(x.Q,(2.2,2.2,2.2),4,420);C[p]=mix(C[p],np.array([.62,.27,.30]),(sm(.48,.75,v)*.55)[p]);C[p]=mix(C[p],np.array([.90,.62,.60]),(sm(.55,.75,fbm(x.Q,7,3,424))*.35)[p]);x.R[p]=.48;x.nochip[p]=.75
def glow(x):   # hot white-pink in the middle, deep pink at the edge
    g=x.is_('glow_pink')
    if g.any():t=np.clip((x.C[g][:,1]-.42)/.45,0,1)[:,None];x.C[g]=np.array([.95,.10,.42])*(1-t)+np.array([1.,.74,.86])*t
# ------------------------------------------------ the saucer
RIM=(('rim_front',-60,60),('rim_right',60,180),('rim_left',180,300))
def ship_lines(ln,ring):
    for n,a0,a1 in RIM:
        ring(n,3.75,a0,a1,1,.09);ring(n,5.0,a0,a1,1);ring(n,6.35,a0,a1,1,.10);ring(n,4.3,a0,a1,-1,.12);ring(n,6.2,a0,a1,-1,.12)
        for d in range(a0+10,a1,20):
            c,s=np.cos(np.radians(d)),np.sin(np.radians(d));c2,s2=np.cos(np.radians(d+10)),np.sin(np.radians(d+10));ln(n,(3.3*c,3.3*s,5),(5.0*c,5.0*s,5),rivets=.12);ln(n,(5.0*c2,5.0*s2,5),(7.2*c2,7.2*s2,5));ln(n,(3.1*c,3.1*s,-5),(6.9*c,6.9*s,-5),(0,0,1),rivets=.13)
def ship_look(x):
    rules={n:(.8,0,Z) for n,_,_ in RIM};rules.update(head=(.95,2.2,Z),jaw=(.95,2.2,[1.1,0,-.75]),leg=(1.1,5,Z),cow_1=(3.4,2.3,Z),cow_2=(3.4,4.6,Z),cow_3=(3.4,6.9,Z))
    pattern(x,rules,x.is_('hide','patch'),[.80,.775,.70],[.050,.043,.045]);metal(x);pinks(x);C=x.C
    cows=x.on('cow_1','cow_2','cow_3');h=cows&x.is_('hide','patch');x.R[h]=.8;C[h]*=(.82+.36*fbm(x.P,(60,60,25),3,430))[h][:,None]
    b=x.is_('brain');w=abs(fbm(x.P,(9,9,9),3,440)-.5);C[b]=mix(C[b],np.array([.52,.13,.20]),(1-sm(0,.028,w))[b]*.75);x.H[b]-=(1-sm(0,.05,w))[b]*.4;x.R[b]=.28
    m=x.is_('milk')&cows;f=fbm(x.P,(9,9,2.5),4,450);x.H[m]+=((f-.5)*1.6)[m];C[m]*=(.80+.36*f)[m][:,None];x.R[m]=.9
    g=x.is_('grass');f=fbm(x.P,(26,26,3),4,460);C[g]=mix(np.array([.12,.25,.055]),np.array([.40,.56,.17]),sm(.3,.7,f)[g]);x.H[g]+=((f-.5)*2)[g];x.R[g]=.95
    l=x.is_('lock');C[l]=np.array([.055,.047,.048])*(.6+.9*fbm(x.P,(3,30,30),3,470))[l][:,None];x.R[l]=.5
    o=x.is_('horn');t=fbm(x.P,(3,3,14),4,480);C[o]=mix(np.array([.70,.60,.42]),np.array([.38,.27,.16]),sm(.45,.75,t)[o]*.7);x.R[o]=.35
    q=x.is_('brass');C[q]=(np.array([.72,.50,.19])*sky(x,.42)[:,None])[q]
def ship_marks(x):
    for a in(.62,-.62,2.3,-2.3):
        c,s=np.cos(a),np.sin(a);x.stencil('DO NOT TIP','rim_front' if abs(a)<1 else 'rim_right' if a>0 else 'rim_left',(5.68*c,5.68*s,1.19),(s,-c,0),(-c,-s,.338),.36)
    for s in(1,-1):x.stencil('WHOLE MILK','rim_right' if s>0 else 'rim_left',(-4.65,s*3.45,1.86),(s,0,0),(0,0,1),.24)
    x.stencil('A1','head',(.45,2.33,.13),(0,-1,0),(0,0,1),.5)
    x.stencil('MOO','bell',(.50,0,-.95),(0,-1,0),(-.28,0,1),.3)
def ship_late(x):
    ch=x.on('rim_left','rim_right')&(x.Q[:,2]>.9)&x.bare;x.C=mix(x.C,np.array([.45,.33,.17]),ch*sm(-6.2,-6.9,x.Q[:,0])*.6);x.C=mix(x.C,np.array([.06,.045,.05]),ch*sm(-6.95,-7.25,x.Q[:,0])*.7)
    # milk that has run down under the bulbs and round the nozzles
    n=x.on('udder')&x.is_('pink','chrome');d=sm(.52,.60,fbm(x.P,(9,9,1.2),3,490))*n;x.C=mix(x.C,np.array([.86,.84,.78]),d*sm(-.9,-1.9,x.P[:,2])*.75)
def end(x):glow(x)
base={'hide':(.80,.775,.70),'patch':(.05,.043,.045),'lock':(.055,.047,.048),'pink':(.80,.42,.44),'brain':(.80,.42,.46),'iron':(.062,.064,.070),'horn':(.70,.60,.42),'milk':(.83,.82,.77),'hoof':(.13,.105,.095),'grass':(.25,.42,.12),'blanket':(.44,.045,.045),'yellow':(.72,.50,.10),'red':(.52,.05,.05),'dark':(.13,.125,.125)}
S=load('out/moothership-data.js')['spots'];B=load('out/mechabull-data.js')['spots']
# ------------------------------------------------ the bull
def bull_lines(ln,ring):
    for s in(1,-1):
        d=(0,-s,0)
        for q in(1.2,2.9):ln('chest',(q,s*5,2.6),(q,s*5,6.6),d,rivets=.13)
        for q in(-1.6,-2.7):ln('rump',(q,s*5,3.0),(q,s*5,5.1),d,rivets=.13)
        ln('chest',(.2,s*5,5.7),(3.6,s*5,5.7),d,rivets=.13);ln('rump',(-4.0,s*5,3.75),(-.5,s*5,3.75),d,rivets=.13);ln('chest',(.2,s*5,3.5),(3.4,s*5,3.5),d,rivets=.13)
    ln('chest',(.2,0,9),(3.4,0,9),rivets=.13)
def bull_look(x):
    pattern(x,dict(chest=(.62,7.4,Z),rump=(.62,7.4,Z),head=(.8,4.6,Z),jaw=(.8,4.6,[1.1,0,-.75]),thigh_front=(.9,3.1,[6,0,0]),thigh_back=(.9,3.1,[6.18,0,0]),shin=(.9,3.1,[2,1,0])),x.is_('hide','iron'),[.066,.066,.072],[.76,.735,.66]);metal(x);pinks(x);C=x.C
    t=x.on('tail')&x.is_('hide');C[t]*=(.6+.7*fbm(x.P,(26,26,3),3,500))[t][:,None]
    o=x.is_('horn');t=fbm(x.P,(3,3,14),4,480);C[o]=mix(np.array([.68,.58,.41]),np.array([.33,.23,.14]),sm(.42,.72,t)[o]*.8);x.R[o]=.35
    b=x.is_('blanket');w=np.sin(x.P[:,0]*150)*np.sin(x.P[:,1]*150+x.P[:,2]*150);x.H[b]+=(w*.05+(fbm(x.P,8,3,510)-.5))[b];x.R[b]=.95;z=(x.P[:,0]+.2*abs(((x.P[:,2]*3)%1)-.5))%.62;C[b&(z<.09)]=[.70,.52,.16]
    m=x.is_('milk');x.R[m]=.22;x.nochip[m]=1
def bull_marks(x):
    for s in(1,-1):x.stencil('BEEF','rump',(-1.75,s*2.08,4.4),(s,0,0),(0,0,1),.46)
def bull_late(x):
    k=x.on('chest')&x.bare&(x.Q[:,2]>6.9);x.C=mix(x.C,np.array([.42,.29,.15]),k*sm(7.0,7.8,x.Q[:,2])*.6);x.C=mix(x.C,np.array([.05,.04,.045]),x.on('chest')*sm(7.7,8.3,x.Q[:,2])*.8)
    j=x.on('rump')&(x.Q[:,0]<-4.7);x.C=mix(x.C,np.array([.05,.04,.045]),j*sm(-5.0,-5.8,x.Q[:,0])*.7)
    st=sm(.50,.70,fbm(x.Q,(1.1,5,5),4,520));x.C=mix(x.C,np.array([.05,.04,.04]),x.on('rump')*sm(-3.8,-4.8,x.Q[:,0])*st*.5);x.oil=np.maximum(x.oil,x.is_('yellow','dark')*x.on('thigh_front','thigh_back')*sm(.55,.66,x.mid)*.8)
hip=B['hips'];hs=[add(hip[i],B['knees'][0 if i<2 else 1]) for i in range(4)]
PA=('hide','patch','lock','pink','yellow','red','dark','iron','blanket')
CARS={
 'moothership':dict(src='out/moothership-data.js',parts=dict(rim_front=Z,rim_left=Z,rim_right=Z,body=Z,head=S['head'],jaw=add(S['head'],S['jaw']),bell=add(S['head'],S['bell']),udder=S['udder'],leg=S['legs'][0],tail=S['tail'],pod=S['pod'],**{f'cow_{i+1}':add(S['pod'],c) for i,c in enumerate(S['cows'])}),again=dict(leg=S['legs']),keep=['glass'],marks=[],painted=PA,bare=('chrome',),lines=ship_lines,scheme=ship_look,stencils=ship_marks,late=ship_late,end=end,base=base,mark=[.55,.045,.06],gloss=.4,fade=.45,chip=.36,rust=.2,dust=.45,oil=.15,dents=.45,primer=[.42,.40,.37],fine=('cow_1','cow_2','cow_3','head'),ground=-6.2),
 'mechabull':dict(src='out/mechabull-data.js',parts=dict(chest=Z,rump=Z,head=B['head'],jaw=add(B['head'],B['jaw']),thigh_front=hip[0],thigh_back=hip[2],shin=hs[0],tail=B['tail'],crate=B['crates'][0],bottle=add(B['crates'][0],B['bottles'][1])),again=dict(thigh_front=hip[:2],thigh_back=hip[2:],shin=hs,crate=B['crates']),marks=[],painted=PA,bare=('chrome',),lines=bull_lines,scheme=bull_look,stencils=bull_marks,late=bull_late,end=end,base=base,mark=[.80,.60,.16],gloss=.42,fade=.5,chip=.95,rust=.7,dust=.6,oil=.6,mud=.7,dents=.8,primer=[.36,.17,.09],high=('chest','rump','head','jaw','tail','crate'),fine=('head',),ground=0),
}

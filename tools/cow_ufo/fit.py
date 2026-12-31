# Fitted paint for any model: python3 fit.py <car> ... Each car is described in cars.py. Pictures: <car>_color/_normal/_shine. All made from maths, no photos.
import sys,time,json,numpy as np,xatlas
from PIL import Image,ImageDraw,ImageFont
from scipy.ndimage import map_coordinates,distance_transform_edt,gaussian_filter
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from embreex import rtcore_scene as rs
from embreex.mesh_construction import TriangleMesh
from load import load,H as HOME
sm=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def mix(a,b,t):return a+(b-a)*np.clip(t,0,1)[:,None]
G=np.random.default_rng(4).random((64,64,64)).astype(np.float32)
def noise(p,f,o=0):
    q=p*np.asarray(f,np.float32)+np.float32(o*7.31+11.7);i=np.floor(q);r=q-i;r=r*r*(3-2*r);return map_coordinates(G,(i+r).T%64,order=1,mode='grid-wrap')
def fbm(p,f,n=4,o=0):
    s=0;a=.5
    for j in range(n):s=s+a*noise(p,np.asarray(f)*2**j,o+j);a*=.5
    return s/(1-.5**n)
def scene(t):s=rs.EmbreeScene();TriangleMesh(s,np.ascontiguousarray(t,np.float32));return s
def shade(P,N,rays,far,seed,sc):
    r=np.random.default_rng(seed);out=np.zeros(len(P),np.float32);P=P.astype(np.float32);N=N.astype(np.float32);t=np.where((np.abs(N[:,2])>.9)[:,None],[1,0,0],[0,0,1]);u=np.cross(N,t);u/=np.linalg.norm(u,axis=1,keepdims=True)+1e-9;v=np.cross(N,u)
    for i in range(rays):
        e=(i+r.random(len(P)))/rays;ph=(i*.618034+r.random(len(P))*.15)%1*2*np.pi;s=np.sqrt(e);d=(u*(s*np.cos(ph))[:,None]+v*(s*np.sin(ph))[:,None]+N*np.sqrt(1-e)[:,None]).astype(np.float32);out+=np.clip(sc.run(P+N*.004,d,query='DISTANCE',dists=np.full(len(P),far,np.float32))/far,0,1)**.6
    return out/rays
nrm=lambda a:a/np.maximum(1e-9,np.linalg.norm(a,axis=-1,keepdims=True))
class X:pass
LINKS=4
def corners(D,part,k,links=None):
    q=D['parts'][part][k];P=np.array(q['pos'],float).reshape(-1,3)/100;N=np.array(q['nor'],float).reshape(-1,3);T=np.array(q['tri'],int).reshape(-1,3)
    if links:T=T[:12*links]
    return P[T],nrm(N[T])
def run(name,cfg):
    t0=time.time();say=lambda *a:print(f'{name} {time.time()-t0:4.0f}s',*a,flush=True)
    x=X();x.cfg=cfg;D=load(cfg['src']);at={n:np.array(o,float) for n,o in cfg['parts'].items()};SIZE=cfg.get('size',2048);keep=cfg.get('keep',[]);marks=cfg.get('marks',['white']);paints=sorted({k for n in at for k in D['parts']['track1' if n=='link' else n]});K={k:i for i,k in enumerate(paints)}
    # ---- corner lists; flat marks lying on a surface are lifted off and painted instead
    soup={};mk3={}
    for n in at:
        src='track1' if n=='link' else n;PP,NN,KK=[],[],[]
        for k in D['parts'][src]:
            if k in keep:continue
            p,m=corners(D,src,k,LINKS if n=='link' else None);PP.append(p);NN.append(m);KK+=[K[k]]*len(p)
        PP,NN,KK=np.concatenate(PP),np.concatenate(NN),np.array(KK);cand=np.isin(KK,[K[k] for k in marks if k in K]);solid=~cand
        if cand.any() and solid.any():
            c=PP[cand].mean(1);m=nrm(NN[cand].mean(1));fn=nrm(np.cross(PP[solid][:,1]-PP[solid][:,0],PP[solid][:,2]-PP[solid][:,0]));sc=scene(PP[solid]);d=sc.run((c+m*.004).astype(np.float32),(-m).astype(np.float32),query='DISTANCE',dists=np.full(len(c),1,np.float32));i=sc.run((c+m*.004).astype(np.float32),(-m).astype(np.float32),query='INTERSECT');lies=(d<cfg.get('slab',.034))&(i>=0)&(np.abs((fn[i]*m).sum(1))>.7)
            if cfg.get("tell"):print(n,"marks",len(c),"lifted off",int(lies.sum()),"gap",np.percentile(d[i>=0],[0,50,90]).round(3),"no hit",int((i<0).sum()))
            w=np.where(cand)[0][lies];mk3[n]=[(paints[q],PP[w][KK[w]==q]) for q in np.unique(KK[w])];go=~cand if 'slab' in cfg else np.ones(len(PP),bool);go[w]=False;PP,NN,KK=PP[go],NN[go],KK[go]
        soup[n]=(PP,NN,KK)
    x.K=K;rot=np.array([-1,-1,1]);W=[]
    for n,o in at.items():
        if n not in('link',) and n not in cfg.get('again',{}):W.append(soup[n][0]+o)
    for n,L in cfg.get('again',{}).items():
        for o in L:W.append(soup[n][0]*(rot if len(o)>3 else 1)+np.array(o[:3]))
    for o in cfg.get('tracks',[]):
        for k in D['parts']['track1']:W.append(corners(D,'track1',k)[0]+np.array(o))
    lo=min(w[:,:,2].min() for w in W);gz=cfg.get('ground',lo);g=30.;W.append(np.array([[[-g,-g,gz],[g,-g,gz],[g,g,gz]],[[-g,-g,gz],[g,g,gz],[-g,g,gz]]]));sc=scene(np.concatenate(W))
    # ---- unwrap
    A=xatlas.Atlas();tv={}
    for n,(p,m,k) in soup.items():
        c=p.mean(1);tv[n]=np.max([shade((p[:,i]*.7+c*.3)+at[n],m[:,i],24,3.,i,sc) for i in range(3)]+[shade(c+at[n],nrm(m.mean(1)),24,3.,9,sc)],0);P=p.reshape(-1,3);key=np.round(np.c_[P*1e4,m.reshape(-1,3)*100]).astype(np.int64);_,i,inv=np.unique(key,axis=0,return_index=True,return_inverse=True);A.add_mesh(P[i].astype(np.float32),inv.reshape(-1,3).astype(np.uint32),m.reshape(-1,3)[i].astype(np.float32))
    co=xatlas.ChartOptions();co.max_iterations=4;co.max_cost=3.;co.normal_seam_weight=6.;po=xatlas.PackOptions();po.resolution=SIZE;A.generate(co,po);kp=[]
    for i,n in enumerate(soup):
        vm,idx,uv=A[i];p=soup[n][0];q=uv[idx].astype(float);a2=np.abs((q[:,1,0]-q[:,0,0])*(q[:,2,1]-q[:,0,1])-(q[:,1,1]-q[:,0,1])*(q[:,2,0]-q[:,0,0]));a3=np.linalg.norm(np.cross(p[:,1]-p[:,0],p[:,2]-p[:,0]),axis=1);e=np.r_[idx[:,[0,1]],idx[:,[1,2]]];nc,lab=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(len(uv),len(uv))),False);fl=lab[idx[:,0]];uv=uv.astype(float).copy()
        for c in range(nc):
            f=fl==c
            if not f.any():continue
            vis=(tv[n][f]*a3[f]).sum()/max(1e-12,a3[f].sum());s=.22 if vis<.05 else .5 if vis<.16 else 1.
            if n in cfg.get('fine',()):s=max(s,.6)*1.2
            if soup[n][1][f].mean((0,1))[2]<-.7:s*=cfg.get('under',.55)
            if 'flag' in K and (soup[n][2][f]==K['flag']).any():s=2.6
            uv[lab==c]*=np.sqrt(a3[f].sum()/max(1e-12,a2[f].sum()))*s*100
        kp.append((idx,uv))
    lo_,hi=.3,6.;best=None
    for _ in range(10):
        t=(lo_+hi)/2;B=xatlas.Atlas()
        for idx,uv in kp:B.add_uv_mesh(uv.astype(np.float32),idx.astype(np.uint32))
        po=xatlas.PackOptions();po.resolution=SIZE;po.texels_per_unit=t;po.padding=4;po.bilinear=True;po.rotate_charts=True;B.generate(xatlas.ChartOptions(),po)
        if B.atlas_count==1 and max(B.width,B.height)<=SIZE:lo_=t;best=(B,t)
        else:hi=t
    B,t=best;parts=list(soup);UV={}
    for i,n in enumerate(parts):vm,idx,uv=B[i];assert len(idx)==len(soup[n][0]);UV[n]=(uv*[B.width,B.height]/SIZE)[idx]
    say(f'unwrapped: {t:.2f} pixels a cm, {B.utilization:.2f} used')
    export(name,cfg,D,soup,UV,paints,keep)
    # ---- which triangle each pixel shows
    U=np.concatenate([UV[n] for n in parts]);P3=np.concatenate([soup[n][0] for n in parts]);N3=np.concatenate([soup[n][1] for n in parts]);KT=np.concatenate([soup[n][2] for n in parts]);PT=np.concatenate([np.full(len(soup[n][2]),i) for i,n in enumerate(parts)]);tid=np.full((SIZE,SIZE),-1,np.int32);bc=np.zeros((SIZE,SIZE,2),np.float32)
    for i,q in enumerate(U*SIZE):
        a,b,c=q;x0,y0=np.maximum(0,np.floor(q.min(0)-1)).astype(int);x1,y1=np.minimum(SIZE-1,np.ceil(q.max(0)+1)).astype(int);d=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        if abs(d)<1e-9:continue
        XX,YY=np.meshgrid(np.arange(x0,x1+1)+.5,np.arange(y0,y1+1)+.5);v=((XX-a[0])*(c[1]-a[1])-(YY-a[1])*(c[0]-a[0]))/d;w=((b[0]-a[0])*(YY-a[1])-(b[1]-a[1])*(XX-a[0]))/d;m=(v>=-1e-4)&(w>=-1e-4)&(v+w<=1.0001);s=(slice(y0,y1+1),slice(x0,x1+1));tid[s][m]=i;bc[s][m]=np.stack([v,w],-1)[m]
    ok=tid>=0;T=tid[ok];b=bc[ok];w=np.stack([1-b.sum(1),b[:,0],b[:,1]],1)[:,:,None];P=(P3[T]*w).sum(1).astype(np.float32);N=nrm((N3[T]*w).sum(1)).astype(np.float32);k=KT[T];pt=PT[T];Q=(P+np.array([at[n] for n in parts])[pt]).astype(np.float32)
    is_=lambda *n:np.isin(k,[K[q] for q in n if q in K]);on=lambda *n:np.isin(pt,[parts.index(q) for q in n if q in parts])
    e1,e2=P3[:,1]-P3[:,0],P3[:,2]-P3[:,0];u1,u2=(U[:,1]-U[:,0])*SIZE,(U[:,2]-U[:,0])*SIZE;det=u1[:,0]*u2[:,1]-u1[:,1]*u2[:,0];det=np.where(abs(det)<1e-12,1e-12,det);TU=(e1*u2[:,1:2]-e2*u1[:,1:2])/det[:,None];TV=(e2*u1[:,0:1]-e1*u2[:,0:1])/det[:,None];px=(np.linalg.norm(TU,axis=1)*100)[T];TU,TV=nrm(TU),nrm(TV)
    # ---- hard edges, rivets along them, panel lines
    dE=np.full(len(T),9.,np.float32);nE=np.zeros((len(T),3),np.float32);dC=dE.copy();riv=[[] for _ in parts];rp=[K[q] for q in cfg.get('rivet',()) if q in K]
    for pi,n in enumerate(parts):
        p,nn,kk=soup[n];_,inv=np.unique(np.round(p.reshape(-1,3)*500).astype(int),axis=0,return_inverse=True);v=inv.reshape(-1,3);E={}
        for i in range(len(v)):
            for a,b in((0,1),(1,2),(2,0)):
                l=v[i,a]<v[i,b];E.setdefault((min(v[i,a],v[i,b]),max(v[i,a],v[i,b])),[]).append((i,a if l else b,b if l else a))
        R=[]
        for l in E.values():
            if len(l)!=2:continue
            (i,a,b),(j,c,d)=l;na,nb=nn[i,a],nn[j,c]
            if na@nb>.86 or np.linalg.norm(p[i,a]-p[i,b])<1e-4:continue
            R.append((p[i,a],p[i,b],na,nb,1 if (p[j].mean(0)-p[i].mean(0))@na<0 else -1,p[i].mean(0),p[j].mean(0),kk[i]))
        sel=np.where(pt==pi)[0]
        for sg in(1,-1):
            r=[q for q in R if q[4]==sg]
            if not r:continue
            A_=np.array([q[0] for q in r]);B_=np.array([q[1] for q in r]);L=np.linalg.norm(B_-A_,axis=1);c=np.maximum(2,(L/.008).astype(int)+1);ids=np.repeat(np.arange(len(r)),c);tt=np.concatenate([np.linspace(0,1,q) for q in c]);d,i=cKDTree(A_[ids]+(B_-A_)[ids]*tt[:,None]).query(P[sel],workers=2,distance_upper_bound=.3);g=np.isfinite(d);e=ids[i[g]];y=P[sel[g]]-A_[e];h=np.clip((y*(B_-A_)[e]).sum(1)/L[e]**2,0,1);dd=np.linalg.norm(y-(B_-A_)[e]*h[:,None],axis=1)
            if sg>0:dE[sel[g]]=dd;nE[sel[g]]=np.array([q[2]+q[3] for q in r])[e]
            else:dC[sel[g]]=dd
        pts=[]
        for a,b,na,nb,sg,ca,cb,q in R:
            L=np.linalg.norm(b-a)
            if sg<0 or L<cfg.get('rivet_min',.36) or q not in rp:continue
            ax=(b-a)/L
            for m,ce in((na,ca),(nb,cb)):
                if m[2]<-.6:continue
                i=np.cross(m,ax);i*=np.sign(i@(ce-a))or 1
                for s in np.linspace(.06,L-.06,max(2,int(L/.15))):pts.append(a+ax*s+i*.055)
        if pts:pts=np.array(pts);q=np.concatenate([np.array([r[0]+(r[1]-r[0])*s for r in R]) for s in np.linspace(0,1,120)]);d,_=cKDTree(q).query(pts);riv[pi]=pts[d>.045]
    surf={}
    def drop(n,o,d):
        if n not in surf:surf[n]=scene(soup[n][0])
        o=np.asarray(o,np.float32);d=np.broadcast_to(np.asarray(d,np.float32),o.shape).copy();h=surf[n].run(o,d,query='DISTANCE');g=h<12;return o[g]+d[g]*h[g,None]
    lines={n:[] for n in parts};L3=np.linspace
    def ln(n,a,b,d=(0,0,-1),rivets=0):  # a straight panel line dropped on to a part; rivets: spacing, both sides
        a,b=np.array(a,float),np.array(b,float);l=np.linalg.norm(b-a);lines[n].append(drop(n,a+(b-a)*L3(0,1,int(l/.004)+2)[:,None],d))
        if rivets:
            i=nrm(np.cross(b-a,d));q=a+(b-a)*L3(.02,.98,max(2,int(l/rivets)))[:,None];r=np.concatenate([drop(n,q+i*s*.05,d) for s in(1,-1)]);j=parts.index(n);riv[j]=np.concatenate([riv[j],r]) if len(riv[j]) else r
    def ring(n,r,a0,a1,up=1,rivets=0,z=6.):   # round the middle, from above (up=1) or below (-1); angles in degrees
        f=lambda q,rr:np.stack([rr*np.cos(np.radians(q)),rr*np.sin(np.radians(q)),np.full(len(q),z*up)],1);c=np.radians(abs(a1-a0))*r;lines[n].append(drop(n,f(L3(a0,a1,int(c/.004)+2),r),(0,0,-up)))
        if rivets:
            q=np.concatenate([drop(n,f(L3(a0,a1,int(c/rivets)+1),r+s*.05),(0,0,-up)) for s in(1,-1)]);j=parts.index(n);riv[j]=np.concatenate([riv[j],q]) if len(riv[j]) else q
    if 'lines' in cfg:cfg['lines'](ln,ring)
    def near(sets,r):
        d=np.full(len(T),9.,np.float32)
        for i,n in enumerate(parts):
            s=sets[i] if isinstance(sets,list) else (np.concatenate(sets[n]) if sets[n] else [])
            if len(s):m=np.where(pt==i)[0];d[m]=np.minimum(9,cKDTree(s).query(P[m],workers=2,distance_upper_bound=r)[0])
        return d
    pa=is_(*cfg.get('painted',('olive','deep','yellow','red','navy','body')));bare_=is_(*cfg.get('bare',()));steel=is_('metal','chrome','silver')&~bare_;dk=is_('dark');pa|=dk&~on(*cfg.get('steel_dark',('barrel','link')));steel|=dk&~pa;pl=pa|bare_
    dL=np.where(pl,near(lines,.06),9);dR=np.where(pl,near(riv,.05),9);say('rivets',sum(map(len,riv)))
    # ---- shade, half size
    yy,xx=np.nonzero(ok);h=(yy%2==0)&(xx%2==0);ao=np.full((SIZE//2,SIZE//2),np.nan,np.float32);ao[yy[h]//2,xx[h]//2]=shade(Q[h],N[h],44,cfg.get('far',1.3),2,sc);g=~np.isnan(ao);ao=np.nan_to_num(ao)[tuple(distance_transform_edt(~g,return_distances=False,return_indices=True))];ao=np.asarray(Image.fromarray(gaussian_filter(ao,.8)).resize((SIZE,SIZE),Image.BILINEAR))[ok]
    mask={}
    for n,L in mk3.items():
        m=np.where(pt==parts.index(n))[0]
        for q,t3 in L:d=scene(t3).run((P[m]-N[m]*.006).astype(np.float32),N[m],query='DISTANCE',dists=np.full(len(m),1,np.float32));w=mask.setdefault(q,np.zeros(len(T),np.float32));w[m]=np.maximum(w[m],d<cfg.get('slab',.034)+.011)
    white=mask.get('white',np.zeros(len(T),np.float32));F=ImageFont.truetype('/usr/share/fonts/truetype/liberation/LiberationMono-Bold.ttf',120)
    def stencil(txt,n,c,u,v,hh,to=None):
        to=white if to is None else to;bb=F.getbbox(txt);im=Image.new('L',(bb[2]+20,170));ImageDraw.Draw(im).text((10,10),txt,255,font=F);a=np.asarray(im)/255.;m=np.where(pt==parts.index(n))[0];q=P[m]-np.array(c);u,v=nrm(np.array(u,float)),nrm(np.array(v,float));nn=np.cross(v,u);s=hh/88;Xx=(q@u)/s+a.shape[1]/2;Y=-(q@v)/s+a.shape[0]/2-10;g=(abs(q@nn)<.06)&(N[m]@nn>.6)&(Xx>0)&(Y>0)&(Xx<a.shape[1]-1)&(Y<a.shape[0]-1);to[m[g]]=np.maximum(to[m[g]],map_coordinates(a,[Y[g],Xx[g]],order=1)*.9)
    x.stencil=stencil
    okb=np.maximum(gaussian_filter(ok.astype(np.float32),.75),1e-3)
    def soft(m):o=np.zeros((SIZE,SIZE),np.float32);o[ok]=m;return (gaussian_filter(o,.75)/okb)[ok]
    if 'stencils' in cfg:cfg['stencils'](x)
    white=soft(white);mask={q:soft(m) for q,m in mask.items()}
    # =========================== the paint job
    z=Q[:,2]-gz;up=np.clip(N[:,2],0,1);side=1-abs(N[:,2]);C=np.zeros((len(T),3),np.float32);R=np.full(len(T),.7,np.float32);Me=np.zeros(len(T),np.float32);H=np.zeros(len(T),np.float32)
    big,mid,fine,grit,run_=fbm(Q,1.1,4),fbm(Q,5,4,3),fbm(Q,26,3,5),noise(Q,190,9),fbm(Q,cfg.get('streak',(13,13,.9)),4,6);cav=1-sm(.25,.62,ao)
    base={'olive':(.292,.310,.232),'deep':(.250,.266,.200),'body':(.292,.310,.232),'dark':(.17,.172,.158),'yellow':(.53,.42,.17),'red':(.43,.105,.075),'metal':(.33,.325,.31),'chrome':(.47,.465,.45),'silver':(.5,.5,.49),'black':(.055,.052,.05),'brass':(.60,.45,.22),'rubber':(.118,.108,.10),'canvas':(.43,.375,.26),'leather':(.27,.165,.095),'pane':(.10,.135,.135),'glass':(.12,.17,.18),'white':(.70,.69,.63),'line':(.10,.10,.095),'navy':(.055,.085,.15),'pale':(.62,.63,.62),**cfg.get('base',{})}
    for n,c in base.items():
        if n in K:C[k==K[n]]=c
    R[pa]=cfg.get('gloss',.62);R[steel]=.42;Me[steel]=.85;R[bare_]=.30;Me[bare_]=.9
    x.__dict__.update(P=P,Q=Q,N=N,C=C,R=R,Me=Me,H=H,ao=ao,z=z,up=up,side=side,big=big,mid=mid,fine=fine,run=run_,is_=is_,on=on,pa=pa,bare=bare_,steel=steel,dE=dE,dC=dC,dL=dL,dR=dR,mask=mask,white=white,rust=np.zeros(len(T),np.float32),nochip=np.zeros(len(T),np.float32))
    if 'scheme' in cfg:cfg['scheme'](x)
    C,R,Me,H=x.C,x.R,x.Me,x.H;f=pa;fd=cfg.get('fade',1.)
    C[f]=mix(C[f],C[f]*[.80,.83,.80],sm(.42,.68,big[f])*.75*fd);C[f]=mix(C[f],C[f]*[1.24,1.20,1.17],(sm(.45,.75,mid[f])*.45+up[f]*.32)*(.6+.8*(1-big[f]))*fd);C[f]*=(1+(fine[f]-.5)*.16+(run_[f]-.5)*.34*side[f]*fd)[:,None];R[f]+=(mid[f]-.5)*.22+up[f]*.05
    H-=np.where(f|bare_,sm(.60,.80,fbm(Q,2.7,2,12))*.5*cfg.get('dents',1.),0)+np.where(f,(grit-.5)*.012,0)
    for q,m in mask.items():
        if q=='white':continue
        m=m*np.where(f|bare_,1,0)
        if q=='line':g=m;H-=g*.35;C*=(1-.6*g)[:,None]
        else:C=mix(C,np.array(base[q])*(.85+.3*mid)[:,None],m*np.maximum(cfg.get('crisp',.35),sm(.30,.42,fbm(Q,17,4,25))));R=np.where(m>.5,.6,R);Me*=1-m*.9
    q=white*np.where(f|bare_,1,0);chalk=sm(.30,.46,fbm(Q,17,4,21))*sm(.18,.34,fbm(Q,(60,60,9),3,23));C=mix(C,np.array(cfg.get('mark',[.74,.735,.68]))*(.86+.22*mid)[:,None],q*(.22+.72*chalk));R=np.where(q>.5,.72,R);Me*=1-q*.9
    g=np.exp(-(dL/.0052)**2);H-=g*.42;C*=(1-.62*g-.16*np.exp(-(dL/.02)**2))[:,None];rr_=cfg.get('rivet_size',.0125);rv=np.clip(1-(dR/rr_)**2,0,1)**.5;H+=rv*.42;C*=(1-.38*np.exp(-((dR-rr_*1.32)/(rr_*.36))**2))[:,None];C=mix(C,C*1.28,(rv>.75)*.6)
    wd=np.exp(-((dC-.006)/.007)**2)*pl;H+=wd*(.22+.2*noise(Q,95,31));C*=(1-.30*np.exp(-dC/.022)*pl)[:,None]
    # worn edges and chips
    ch=cfg.get('chip',1.);expo=np.clip(.35+ao*.9,0,1.1);wn=fbm(Q,21,4,41);wide=(.006+.050*ch*np.clip(wn-.36,0,1)*(.6+1.3*fbm(Q,2.6,2,44)))*expo;edge=1-sm(.75,1.05,dE/wide);pf=fbm(Q,9,5,47)+up*.02+.09*np.exp(-dE/.07)+.05*(rv>.3)+(ch-1)*.05;patch=sm(.75,.78,pf);sel=np.where(f,1,0)*(1-x.nochip);chip=np.clip(edge*sm(.38,.44,wn)+patch*.95,0,1)*sel*min(1,ch*2);scuff=(1-sm(.5,1.6,dE/(wide+.012)))*sel*.8;C=mix(C,C*1.30+.025,scuff*.6);halo_=sm(.715,.75,pf)*sel*min(1,ch*2)
    C=mix(C,np.array(cfg.get('primer',[.30,.19,.125]))*(.7+.6*fine)[:,None],np.maximum(halo_*.65,chip*.9));br=chip*sm(.45,.58,fbm(Q,33,3,51));C=mix(C,np.array([.36,.35,.335])*(.75+.5*fine)[:,None],br*.92);Me=np.maximum(Me,br*.8);R=np.where(chip>.4,.48+.3*fine,R);H-=chip*.06
    for fx,o,w_ in(((5,70,70),61,.012),((60,8,60),63,.010),((38,52,7),65,.010)):v=noise(Q,fx,o);s=np.exp(-((v-.5)/w_)**2)*sm(.55,.68,fbm(Q,3.1,2,o+1));C=mix(C,C*1.45+.03,s*f*.6);C=mix(C,C*.82,s*bare_*.5);R-=s*f*.08
    ru_=cfg.get('rust',1.);rn=fbm(Q,14,4,71);drip=sm(.56,.74,fbm(Q,(19,19,1.3),4,73))*side*sm(.42,.62,fbm(Q,1.9,2,75));ru=np.clip(sm(.55,.72,rn)*(halo_*.9+np.exp(-dC/.03)*.45*f+np.exp(-dL/.012)*.4*f)+drip*.42*f+np.exp(-dR/.02)*sm(.5,.65,rn)*.6*f,0,1);ru=np.maximum(ru,np.where(steel&~on(*cfg.get('clean',())),sm(.36,.66,rn)*.6,0));ru=np.maximum(ru,np.where(dk&on('link'),sm(.45,.7,rn)*.5,0))*min(ru_,1);ru=np.clip(np.maximum(ru,x.rust),0,1)
    C=mix(C,np.array([.36,.175,.075])*(.55+.9*fine)[:,None],ru*.8);R=R+(.88-R)*ru;Me*=1-ru*.9;H+=ru*(grit-.5)*.08
    s=steel;C[s]*=(.72+.56*fbm(Q,(8,55,55),3,81)[s])[:,None];R[s]+=(mid[s]-.5)*.35
    oa=cfg.get('oil',1.);sp=np.clip(sm(.71,.74,fbm(Q,11,3,93))*(up*pl)*.7*oa,0,1);x.oil=sp;x.C,x.R,x.Me,x.H,x.rn=C,R,Me,H,rn
    if 'late' in cfg:cfg['late'](x)
    C,R,Me,H=x.C,x.R,x.Me,x.H;sp=np.clip(x.oil,0,1);C=mix(C,np.array([.045,.038,.030]),sp*.78);R=R+(.24-R)*sp*.85
    # rubber, wheels, tracks
    r=is_('rubber');C[r]=mix(C[r],np.array([.215,.185,.150]),(sm(.35,.7,mid)*.55+.12)[r]);R[r]=.9;lk=on('link');cl=r&lk;H+=np.where(cl,np.exp(-((abs(P[:,1])-.24)/.015)**2)*.5-np.exp(-(P[:,1]/.012)**2)*.5+(fine-.5)*.25,0)
    if 'wheel' in cfg:
        w0=cfg['wheel'];rad=np.hypot(P[:,0],P[:,2])*.4/w0;an=np.arctan2(P[:,2],P[:,0]);H-=(r&on('wheel')&(rad>.385)&(abs((an*14/np.pi)%1-.5)<.09))*.5;q=r&on('wheel')&(rad<.385)&(rad>.30);H-=q*np.exp(-((rad-.365)/.004)**2)*.3;H+=q*np.exp(-((rad-.335)/.005)**2)*.2
    c=is_('canvas');wv=np.sin(P[:,2]*900)*np.sin((P[:,0]+P[:,1])*900);fo=fbm(Q,(9,9,3.2),4,101);H+=np.where(c,wv*.025+(fo-.5)*2.6,0);C[c]*=(.55+.9*fo[c])[:,None];C[c]=mix(C[c],np.array([.20,.165,.11]),sm(.55,.72,fbm(Q,4,4,103))[c]*.6);R[c]=.95
    c=is_('leather');H+=np.where(c,(fine-.5)*.15,0);C[c]*=(.6+.8*mid[c])[:,None];C[c]=mix(C[c],C[c]*1.7,(1-sm(0,.012,dE))[c]);R[c]=.6;c=is_('brass');C[c]*=(.6+.8*mid[c])[:,None];Me[c]=.85;R[c]=.38;c=is_('pane','glass');C[c]=mix(C[c],np.array([.30,.27,.20]),(1-sm(0,.045,dE)+sm(.5,.7,mid)*.5)[c]*.6);R[c]=np.where(dE[c]<.03,.7,.1);c=is_('black');R[c]=.8
    # shade, dust, mud
    C*=(.40+.60*sm(.05,.80,ao))[:,None];dirt=np.array(cfg.get('dirt',[.50,.405,.285]));du=np.clip(cav*.55*(up*.9+.25)+up*sm(.45,.7,fbm(Q,2.2,4,111))*.34+.05,0,1)*(1-sp*.8)*cfg.get('dust',1.);C=mix(C,dirt*(.72+.45*fine)[:,None]*(.6+.4*sm(.05,.6,ao))[:,None],du*np.where(r,.55,.8));R=R+(.92-R)*du*.8;Me*=1-du*.7
    mu=cfg.get('mud',0.)
    if mu:
        top=(.62+.55*fbm(Q,(2.6,2.6,.5),4,121)+.25*(fbm(Q,15,3,123)-.5))*mu;low=np.where(lk,.30+.55*sm(.4,.62,mid),np.where(on('wheel'),sm(.40,.60,fbm(P,7,4,125))*.75+.14,sm(.22,-.12,z-top)*sm(.30,.52,fbm(Q,9,4,127)+.2*sm(1.1,.5,z))*np.where(on(*cfg.get('high',())),0,1)));spl=sm(.735,.755,fbm(Q,16,3,129)+.05*sm(1.35,.9,z))*sm(1.7,1.2,z)*.8;mud=np.clip(np.maximum(low*.86,spl),0,1);wet=sm(.5,.7,fbm(Q,3,3,131));C=mix(C,mix(np.array([[.375,.285,.19]]),np.array([.235,.165,.105]),wet)*(.62+.72*fine)[:,None]*(.55+.45*sm(.05,.6,ao))[:,None],mud*.9);R=R+(.93-.25*wet-R)*mud;Me*=1-mud;H+=mud*(.16+.45*(fine-.45))
    else:mud=0
    C=mix(C,C*1.22+.012,np.exp(-dE/.010)*np.where(f|steel|bare_,.55,.15)*(1-mud))
    # what shines: brighter in the middle of each lamp
    c=is_('glow_amber','glow_orange','glow_white','glow_pink')
    if c.any():
        gl=np.isin(KT,[K[q] for q in('glow_amber','glow_orange','glow_white','glow_pink') if q in K]);ii=np.where(gl)[0];_,inv=np.unique(np.c_[np.repeat(PT[ii],3),np.round(P3[ii].reshape(-1,3)*300)].astype(int),axis=0,return_inverse=True);v=inv.reshape(-1,3);e=np.r_[v[:,[0,1]],v[:,[1,2]]];nc,lab=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(v.max()+1,)*2),False);cm=np.zeros((len(KT),4))
        for q in range(nc):
            j=ii[lab[v[:,0]]==q]
            if len(j):y=P3[j].reshape(-1,3);m=(y.min(0)+y.max(0))/2;cm[j]=[*m,np.linalg.norm(y-m,axis=1).max()]
        y=cm[T[c]];rr=np.linalg.norm(P[c]-y[:,:3],axis=1)/np.maximum(1e-3,y[:,3]);rib=abs(np.sin(Q[c][:,1]*120))**.5;hot=is_('glow_orange')[c][:,None];gi=np.where(hot,np.array([1.,.62,.28]),np.array([1.,.95,.80]));ge=np.where(hot,np.array([.86,.22,.05]),np.array([.80,.60,.32]));t=sm(.05,.8,rr)[:,None];C[c]=(gi*(1-t)+ge*t)*(.86+.14*rib)[:,None]*(1-.45*sm(.75,1.,rr)*(1-hot[:,0]))[:,None]*(.86+.2*mid[c])[:,None]
    if 'flag' in cfg and 'flag' in K:
        c=is_('flag');a,b=map(np.array,cfg['flag']);hv=(a-b)*1.45;d=nrm(np.array([-1,.14 if b[1]>0 else -.14,0]));B2=np.stack([hv,d*.68],1);st=np.linalg.lstsq(B2,(P[c]-b).T,rcond=None)[0];tt,ss=np.clip(st[0],0,.9999),np.clip(st[1],0,.9999);stripe=(tt*13).astype(int);col=np.where((stripe%2==0)[:,None],[.60,.075,.095],[.83,.80,.73]);can=(ss<.40)&(stripe<7);col=np.where(can[:,None],[.055,.085,.22],col)
        cu,cv=ss/.40*7.6-.3,tt*13/7*7.6-.3;j=np.floor(cv);cu2=cu-(j%2)*.5+.25;q=np.hypot((cu2%1-.5),(cv%1-.5));star=can&(q<.36)&(cu2>0)&(cu2<7)&(j>=0)&(j<7);col=np.where(star[:,None],[.86,.84,.78],col);C[c]=col*(.80+.35*fbm(P,(9,9,2),3,140)[c])[:,None];C[c]=mix(C[c],np.array([.42,.34,.25]),(sm(.8,1.,ss)*.35+sm(.55,.75,mid[c])*.25));R[c]=.95;H[c]=0;Me[c]=0;nE[c]=0
    if 'end' in cfg:x.C,x.R,x.Me,x.H=C,R,Me,H;cfg['end'](x);C,R,Me,H=x.C,x.R,x.Me,x.H
    # =========================== pictures
    gap=tuple(distance_transform_edt(~ok,return_distances=False,return_indices=True))
    def img(a):o=np.zeros((SIZE,SIZE)+a.shape[1:],np.float32);o[ok]=a;return o[gap]
    Hi=img(H);pxi=img(px);dx=(np.roll(Hi,-1,1)-np.roll(Hi,1,1))/2/pxi;dy=(np.roll(Hi,-1,0)-np.roll(Hi,1,0))/2/pxi;dx,dy=np.clip(dx[ok],-1.2,1.2),np.clip(dy[ok],-1.2,1.2);bv=nrm(nE);w=np.clip(1-dE/.013,0,1)*.8*np.where(np.linalg.norm(nE,axis=1)>.1,1,0);n2=nrm(N+(bv-N)*w[:,None]);tu=nrm(TU[T]-N*(TU[T]*N).sum(1,keepdims=True));tv_=nrm(TV[T]-N*(TV[T]*N).sum(1,keepdims=True));nz=np.maximum(.2,(n2*N).sum(1));nt=nrm(np.stack([(n2*tu).sum(1)/nz-dx,(n2*tv_).sum(1)/nz-dy,np.ones(len(T))],1))
    lift=-(dx*(tu[:,2]+.4*tu[:,0])+dy*(tv_[:,2]+.4*tv_[:,0]));glow=is_('glow_amber','glow_orange','glow_white','glow_pink','flag');C=C*np.where(glow,1,np.clip(1+lift*.55,.6,1.5))[:,None]   # bumps painted into the colour too, in case the bump picture can't be used
    sv=lambda q,a,ql:(Image.fromarray((np.clip(a,0,1)*255+.5).astype(np.uint8)).save(f'{name}_{q}.png'),Image.open(f'{name}_{q}.png').save(f'{name}_{q}.jpg',quality=ql));sv('color',img(C),90);sv('normal',img((nt*.5+.5).astype(np.float32)),85);sv('shine',img(np.stack([ao,np.clip(R,.08,1),np.clip(Me,0,1)],1)),80);say('done')
def export(name,cfg,D,soup,UV,paints,keep):
    import os
    gi=[i for i,k in enumerate(paints) if k.startswith('glow')];out={}
    def pack(p,n,uv):
        d1,d2=p[:,1]-p[:,0],p[:,2]-p[:,0];u1,u2=uv[:,1]-uv[:,0],uv[:,2]-uv[:,0];det=u1[:,0]*u2[:,1]-u1[:,1]*u2[:,0];det=np.where(abs(det)<1e-14,1e-14,det);tu=(d1*u2[:,1:]-d2*u1[:,1:])/det[:,None];tv=(d2*u1[:,:1]-d1*u2[:,:1])/det[:,None];tu=np.repeat(tu[:,None],3,1);tu=nrm(tu-n*(tu*n).sum(2,keepdims=True));hd=np.repeat(np.sign((np.cross(n.mean(1),tu[:,0])*tv).sum(1))[:,None],3,1)
        a=np.c_[np.round(p.reshape(-1,3)*100,1),np.round(n.reshape(-1,3),2),np.round(uv.reshape(-1,2),5),np.round(tu.reshape(-1,3),2),hd.reshape(-1)]+0.;_,i,inv=np.unique(np.round(a[:,[0,1,2,3,4,5,6,7,11]]*1e5).astype(np.int64),axis=0,return_index=True,return_inverse=True);o=np.sort(i);m=np.empty(len(i),int);m[np.argsort(i)]=np.arange(len(i));c=lambda b:[int(v) if v==int(v) else float(v) for v in b.ravel().tolist()];a=a[o];return dict(pos=c(a[:,:3]),nor=c(a[:,3:6]),uv=c(a[:,6:8]),tan=c(a[:,8:]),tri=m[inv.reshape(-1)].tolist())
    for n,(p,m,k) in soup.items():
        if n=='link':continue
        g=np.isin(k,gi);out[n]={}
        if (~g).any():out[n]['surface']=pack(p[~g],m[~g],UV[n][~g])
        if g.any():out[n]['glow_glass']=pack(p[g],m[g],UV[n][g])
        for q in keep:
            if q in D['parts'][n]:out[n][q]=D['parts'][n][q]
    if 'link' in soup:
        ks=[q for q in D['parts']['track1']]
        for f in(1,2,3):
            A=[[],[],[]]
            for j,q in enumerate(ks):p,m=corners(D,f'track{f}',q);t=np.arange(len(p));A[0].append(p);A[1].append(m);A[2].append(UV['link'][j*12*LINKS+(t//12%LINKS)*12+t%12])
            out[f'track{f}']={'surface':pack(*map(np.concatenate,A))}
    for n in D['parts']:
        if n not in out:out[n]=D['parts'][n]
    S=D.get('spots') or {q:D[q] for q in cfg.get('spots',())};tr=sum(len(q['tri'])//3 for n in cfg.get('count',[n for n in soup if n!='link']) for q in out[n].values());print(name,'triangles in the pieces',tr)
    js={n:{k:{a:b for a,b in q.items() if a!='tan'} for k,q in v.items()} for n,v in out.items()};open(os.path.join(HOME,f'{name}-fit.js'),'w').write(f'(window.FIT??={{}}).{name}='+json.dumps({'parts':js,'spots':S,'colours':D['colours'],'skin':name},separators=(',',':'))+';\n')
    fm=lambda a:','.join(str(v) for v in a);lua=lambda v:'{ '+', '.join(f'{k} = {lua(q)}' for k,q in v.items())+' }' if isinstance(v,dict) else ('{ X = %g, Y = %g, Z = %g }'%tuple(round(q*100,1) for q in v) if isinstance(v,list) and len(v)==3 and all(isinstance(q,(int,float)) for q in v) else '{ '+', '.join(map(lua,v))+' }' if isinstance(v,list) else repr(v*100 if isinstance(v,float) else v) if not isinstance(v,str) else json.dumps(v))
    body=''.join(n+' = {\n'+''.join(f"{k} = {{ "+',\n'.join(f'{a} = {{{fm(q[a])}}}' for a in('pos','nor','uv','tan','tri') if a in q)+' },\n' for k,q in v.items())+'},\n' for n,v in out.items() if n not in('crew','rider','pilot','crew_left','crew_right'))
    if D.get('spots'):open(os.path.join(HOME,f'model_{name}_tex.lua'),'w').write(f'-- {name} with fitted paint. Same pieces, origins and spots as the plain model. surface wears {name}_color / _normal / _shine; glow_glass wears {name}_color and shines.\n-- uv: two numbers a point, 0,0 is the picture\'s top left. tan: X,Y,Z, and 1 or -1 for which way round the picture lies.\nreturn {{\nspots = {lua(S)},\ncolours = {{ '+', '.join(f'{k} = {{{fm(v)}}}' for k,v in D['colours'].items())+' },\nparts = {\n'+body+'},\n}\n')
    elif cfg['src'].endswith('.lua'):   # a finished model with its own notes: keep every line but the parts
        L=open(os.path.join(HOME,cfg['src'])).read().split('\n');a=L.index('parts = {');b=next(i for i in range(a+1,len(L)) if L[i]=='},' and not L[i+1].endswith('= {'))
        open(os.path.join(HOME,f'model_{name}_tex.lua'),'w').write('\n'.join([f'-- With fitted paint: surface wears {name}_color / _normal / _shine; glow_glass (if any) wears {name}_color and shines.','-- uv: 0,0 is the picture\'s top left. tan: X,Y,Z, and 1 or -1 for which way round the picture lies.']+L[:a+1])+'\n'+body+'\n'.join(L[b+1:]))
if __name__=='__main__':
    from cow_cars import CARS
    for n in sys.argv[1:]:run(n,CARS[n])

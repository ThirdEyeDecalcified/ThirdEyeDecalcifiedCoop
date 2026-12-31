// Shared shape tools for the 1950s army vehicles. Metres in the game's axes: X forward, Y right, Z up. Writes centimetres.
const fs=require('fs');const HELI=process.argv[2],OUT=process.argv[3]||'.';
const add=(a,b,k=1)=>[a[0]+b[0]*k,a[1]+b[1]*k,a[2]+b[2]*k],sub=(a,b)=>add(a,b,-1),mul=(a,k)=>a.map(v=>v*k),dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]],len=a=>Math.hypot(...a),unit=a=>{const l=len(a)||1;return a.map(v=>v/l)};
const lerp=(a,b,t)=>a+(b-a)*t,PI=Math.PI,RAD=PI/180,range=(a,b,n)=>Array.from({length:n+1},(_,i)=>lerp(a,b,i/n));
// which way round the helicopter (which draws right in the game) winds its triangles
let WIND;{const s=fs.readFileSync(HELI,'utf8'),g=k=>s.match(new RegExp('\\b'+k+' = \\{([^}]*)\\}'))[1].split(',').filter(Boolean).map(Number),p=g('pos'),n=g('nor'),t=g('tri');let c=0;
 for(let i=0;i<t.length;i+=3){const v=j=>p.slice(3*t[i+j],3*t[i+j]+3);c+=dot(cross(sub(v(1),v(0)),sub(v(2),v(0))),n.slice(3*t[i],3*t[i]+3))>0?1:-1}WIND=c>0}
class Part{constructor(o={}){this.s={};this.o=o}
 put(p){const o=this.o;if(o.head&&p[2]>1.74)p=[-.15+(p[0]+.15)*o.head,p[1]*o.head,1.74+(p[2]-1.74)*o.head];const k=o.k||1,f=o.floor||[0,0];return[p[0]*k,p[1]*k,(p[2]-f[0])*k+f[1]]}
 add(paint,P,N,I){const o=this.s[paint]??={k:new Map(),pos:[],nor:[],tri:[]};
  const id=i=>{const p=this.put(P[i]).map(v=>+(v*100).toFixed(1)),n=N[i].map(v=>+v.toFixed(2)),k=p+'|'+n;if(!o.k.has(k)){o.k.set(k,o.pos.length/3);o.pos.push(...p);o.nor.push(...n)}return o.k.get(k)};
  for(let t=0;t<I.length;t+=3){let [a,b,c]=[I[t],I[t+1],I[t+2]];const f=cross(sub(P[b],P[a]),sub(P[c],P[a]));if(len(f)<1e-7)continue;
   if((dot(f,add(add(N[a],N[b]),N[c]))>0)!==WIND)[b,c]=[c,b];const q=[id(a),id(b),id(c)];if(new Set(q).size===3)o.tri.push(...q)}}
 flat(paint,tris){for(const [a,b,c,n] of tris)this.add(paint,[a,b,c],[n,n,n],[0,1,2])}
 quad(paint,q,n){this.add(paint,q,[n,n,n,n],[0,1,2,0,2,3])}}
const quad=(a,b,c,d)=>[[a,b,c],[a,c,d]];
// ---- shapes
// turned round Z; profile [r,z] listed so the outside is on its left; soft joins under 28 degrees
const turned=(part,pick,prof,S,o={})=>{const a0=o.a0??0,a1=o.a1??2*PI,c=o.c||[0,0,0],seg=prof.slice(1).map((p,i)=>unit([-(p[1]-prof[i][1]),p[0]-prof[i][0],0]));
 const nr=(i,e)=>{const j=i+(e?1:-1);const s=seg[i],t=seg[j];return t&&dot(s,t)>.88?unit(add(s,t)):s};
 for(let i=0;i<seg.length;i++)for(let s=0;s<S;s++){const A=[lerp(a0,a1,s/S),lerp(a0,a1,(s+1)/S)],P=[],N=[];for(const e of [0,1])for(const a of A){const [r,z]=prof[i+e],n=nr(i,e);P.push([c[0]+r*Math.cos(a),c[1]+r*Math.sin(a),c[2]+z]);N.push([n[0]*Math.cos(a),n[0]*Math.sin(a),n[1]])}
  part.add(typeof pick==='string'?pick:pick(i,(A[0]+A[1])/2),P,N,[0,1,2,1,3,2])}};
// a tube along a path, radius fixed or per point
const tube=(part,paint,path,r,S=6,o={})=>{const n=path.length,R=i=>Array.isArray(r)?r[i]:r;const rings=[];let u=null;for(let i=0;i<n;i++){const d=unit(o.closed?sub(path[(i+1)%n],path[(i+n-1)%n]):sub(path[Math.min(n-1,i+1)],path[Math.max(0,i-1)]));
  u=u?unit(sub(u,mul(d,dot(u,d)))):unit(cross(d,Math.abs(d[2])>.9?[1,0,0]:[0,0,1]));const v=cross(d,u);rings.push({d,q:[...Array(S)].map((_,s)=>{const a=s/S*2*PI,m=add(mul(u,Math.cos(a)),v,Math.sin(a));return[add(path[i],m,R(i)),m]})})}
 const pk=i=>typeof paint==='string'?paint:paint(i);
 for(let i=0;i<(o.closed?n:n-1);i++)for(let s=0;s<S;s++){const A=rings[i].q,B=rings[(i+1)%n].q,q=[A[s],A[(s+1)%S],B[s],B[(s+1)%S]];part.add(pk(i),q.map(x=>x[0]),q.map(x=>x[1]),[0,1,2,1,3,2])}
 if(!o.closed&&!o.open)for(const [i,k] of [[0,-1],[n-1,1]])for(let s=1;s<S-1;s++)part.flat(pk(Math.min(i,n-2)),[[rings[i].q[0][0],rings[i].q[s][0],rings[i].q[s+1][0],mul(rings[i].d,k)]])};
const circle=(c,r,n,u=[1,0,0],v=[0,1,0])=>range(0,2*PI,n).slice(0,-1).map(a=>add(add(c,u,r*Math.cos(a)),v,r*Math.sin(a)));
const ball=(part,paint,c,r,n=10,m=6,o={})=>{const k=o.k||[1,1,1],P=[],N=[],I=[],e0=o.half?0:-PI/2;for(let i=0;i<=m;i++)for(let s=0;s<=n;s++){const e=lerp(e0,PI/2,i/m),a=s/n*2*PI;let q=[Math.cos(e)*Math.cos(a),Math.cos(e)*Math.sin(a),Math.sin(e)*(o.down?-1:1)];P.push(add(c,q.map((v,j)=>v*r*k[j])));N.push(unit(q.map((v,j)=>v/k[j])))}
 for(let i=0;i<m;i++)for(let s=0;s<n;s++){const a=i*(n+1)+s;I.push(a,a+1,a+n+1,a+1,a+n+2,a+n+1)}part.add(paint,P,N,I)};
// a box: middle, half sizes, and its own axes
const box=(part,paint,c,h,ax=[[1,0,0],[0,1,0],[0,0,1]])=>{for(let i=0;i<3;i++)for(const s of [-1,1]){const u=mul(ax[(i+1)%3],h[(i+1)%3]),v=mul(ax[(i+2)%3],h[(i+2)%3]),n=mul(ax[i],s),m=add(c,n,h[i]);part.quad(paint,[add(add(m,u),v),add(sub(m,u),v),sub(sub(m,u),v),sub(add(m,u),v)],n)}};
const tilt=d=>[[Math.cos(d),0,-Math.sin(d)],[0,1,0],[Math.sin(d),0,Math.cos(d)]];
const roll=d=>[[1,0,0],[0,Math.cos(d),Math.sin(d)],[0,-Math.sin(d),Math.cos(d)]];
// a flat outline given thickness: outline points, thickness direction n
const plate=(part,paint,pts,n,t)=>{const m=mul(pts.reduce((s,p)=>add(s,p),[0,0,0]),1/pts.length);for(const k of [-1,1])part.flat(paint,pts.map((p,i)=>[add(m,n,k*t),add(p,n,k*t),add(pts[(i+1)%pts.length],n,k*t),mul(n,k)]));
 pts.forEach((p,i)=>{const q=pts[(i+1)%pts.length];let e=unit(cross(sub(q,p),n));if(dot(e,sub(p,m))<0)e=mul(e,-1);part.quad(paint,[add(p,n,t),add(q,n,t),add(q,n,-t),add(p,n,-t)],e)})};

const lay=(part,paint,tris,map,off,edge)=>{const go=(a,b,c,k)=>{const L=[[a,b,c],[b,c,a],[c,a,b]].map(q=>[Math.hypot(q[0][0]-q[1][0],q[0][1]-q[1][1]),q]).sort((p,q)=>q[0]-p[0])[0];if(L[0]>edge&&k<8){const [p,q,r]=L[1],m=[(p[0]+q[0])/2,(p[1]+q[1])/2];go(p,m,r,k+1);go(m,q,r,k+1)}else{const v=[a,b,c].map(q=>map(q[0],q[1]));part.add(paint,v.map(q=>add(q.p,q.n,off)),v.map(q=>q.n),[0,1,2])}};for(const t of tris)go(...t,0)};
const stroke=(pts,w)=>pts.slice(1).flatMap((b,i)=>{const a=pts[i],l=Math.hypot(b[0]-a[0],b[1]-a[1]),x=(b[1]-a[1])/l*w/2,y=-(b[0]-a[0])/l*w/2;return quad([a[0]+x,a[1]+y],[b[0]+x,b[1]+y],[b[0]-x,b[1]-y],[a[0]-x,a[1]-y])});
// stencil letters: strokes in a box 1 high; gaps where a stencil would have bridges
const F={A:[[[.05,0],[.3,.94]],[[.3,.94],[.55,0]],[[.16,.3],[.44,.3]]],B:[[[.08,0],[.08,1]],[[.08,.92],[.44,.92]],[[.44,.94],[.44,.52]],[[.08,.5],[.5,.5]],[[.5,.52],[.5,.04]],[[.08,.08],[.5,.08]]],E:[[[.08,0],[.08,1]],[[.08,.92],[.5,.92]],[[.08,.5],[.44,.5]],[[.08,.08],[.5,.08]]],I:[[[.14,0],[.14,1]]],
 M:[[[.08,0],[.08,1]],[[.08,.95],[.36,.3]],[[.36,.3],[.64,.95]],[[.64,0],[.64,1]]],N:[[[.08,0],[.08,1]],[[.08,.95],[.5,.05]],[[.5,0],[.5,1]]],R:[[[.08,0],[.08,1]],[[.08,.92],[.45,.92]],[[.47,1],[.47,.45]],[[.08,.5],[.45,.5]],[[.26,.46],[.52,0]]],S:[[[.52,.92],[.08,.92]],[[.08,.96],[.08,.46]],[[.08,.5],[.5,.5]],[[.5,.54],[.5,.04]],[[.52,.08],[.06,.08]]],U:[[[.08,1],[.08,.04]],[[.06,.08],[.52,.08]],[[.5,.04],[.5,1]]],V:[[[.05,1],[.3,.04]],[[.3,.04],[.55,1]]],Y:[[[.05,1],[.3,.5]],[[.55,1],[.3,.5]],[[.3,.54],[.3,0]]],
 0:[[[.08,0],[.08,1]],[[.5,0],[.5,1]],[[.1,.92],[.48,.92]],[[.1,.08],[.48,.08]]],1:[[[.14,0],[.14,1]]],2:[[[.06,.92],[.5,.92]],[[.5,.94],[.5,.5]],[[.52,.5],[.08,.5]],[[.08,.5],[.08,.06]],[[.06,.08],[.54,.08]]],3:[[[.06,.92],[.5,.92]],[[.5,1],[.5,0]],[[.14,.5],[.5,.5]],[[.06,.08],[.5,.08]]],4:[[[.08,1],[.08,.44]],[[.06,.46],[.54,.46]],[[.46,1],[.46,0]]],5:[[[.52,.92],[.08,.92]],[[.08,.96],[.08,.46]],[[.08,.5],[.5,.5]],[[.5,.54],[.5,.04]],[[.52,.08],[.06,.08]]],7:[[[.05,.92],[.54,.92]],[[.5,.94],[.22,0]]],
 9:[[[.5,0],[.5,1]],[[.52,.92],[.08,.92]],[[.08,.96],[.08,.46]],[[.08,.5],[.5,.5]]],'.':[[[.08,0],[.08,.16]]],X:[[[.05,0],[.55,1]],[[.05,1],[.55,0]]],'-':[[[.05,.5],[.38,.5]]]};
const W={M:.82,1:.36,I:.36,' ':.4,'.':.26,'-':.5};
const text=(s,h,w=.18)=>{let x=0;const T=[];for(const c of s){for(const k of F[c]||[])T.push(...stroke(k.map(p=>[(p[0]+x)*h,p[1]*h]),w*h));x+=W[c]||.7}const m=x*h/2;return T.map(t=>t.map(p=>[p[0]-m,p[1]-h/2]))};
const star=(r,q=.4)=>{const p=k=>{const a=PI/2+k*PI/5,d=k%2?r*q:r;return[d*Math.cos(a),d*Math.sin(a)]};return[...Array(10)].map((_,k)=>[[0,0],p(k),p(k+1)])};
const hoop=(r0,r1,n=28,a0=0,a1=2*PI)=>[...Array(n)].flatMap((_,i)=>{const a=lerp(a0,a1,i/n),b=lerp(a0,a1,(i+1)/n),p=(r,t)=>[r*Math.cos(t),r*Math.sin(t)];return quad(p(r0,a),p(r1,a),p(r1,b),p(r0,b))});
const rect=(u0,v0,u1,v1)=>quad([u0,v0],[u1,v0],[u1,v1],[u0,v1]);
// a flat face to lay marks on: middle, reader's right, reader's up
// marks wrapped round a tube lying along X: middle x and angle, radius by x
const round=(x0,a0,R,s=1,dir=1)=>(u,v)=>{const x=x0+u*dir,r=typeof R==='number'?R:R(x),a=a0+s*v/r,e=.05,k=typeof R==='number'?0:(R(x+e)-R(x-e))/(2*e),n=unit([-k,Math.cos(a),Math.sin(a)]);return{p:[x,r*Math.cos(a),r*Math.sin(a)],n}};
const face=(c,u,v)=>{const n=unit(cross(v,u));return(a,b)=>({p:add(add(c,u,a),v,b),n})};
const mark=(part,c,u,v,r)=>{lay(part,'white',star(r*.78),face(c,u,v),.008,9);lay(part,'white',hoop(r*.88,r,26),face(c,u,v),.008,9)};
// an outline in X,Z pushed out sideways to +-w with rounded edges of size b
const slab=(part,pick,pts,w,b=0,y=0)=>{const n=pts.length,area=pts.reduce((s,p,i)=>{const q=pts[(i+1)%n];return s+p[0]*q[1]-q[0]*p[1]},0),sg=area>0?1:-1;const nor=pts.map((p,i)=>{const q=pts[(i+1)%n],d=unit([q[0]-p[0],q[1]-p[1],0]);return[d[1]*sg,-d[0]*sg]});
 const ins=pts.map((p,i)=>{const a=nor[(i+n-1)%n],c=nor[i],k=1+a[0]*c[0]+a[1]*c[1];return[p[0]-(a[0]+c[0])*b/k,p[1]-(a[1]+c[1])*b/k]});const P=typeof pick==='string'?()=>pick:pick;
 for(let i=0;i<n;i++){const j=(i+1)%n,N=[nor[i][0],0,nor[i][1]],A=pts[i],B=pts[j],k=P(i);part.quad(k,[[A[0],y-w+b,A[1]],[B[0],y-w+b,B[1]],[B[0],y+w-b,B[1]],[A[0],y+w-b,A[1]]],N);
  if(b)for(const s of [-1,1]){const M=unit([N[0],s,N[2]]);part.add(k,[[A[0],y+s*(w-b),A[1]],[B[0],y+s*(w-b),B[1]],[ins[j][0],y+s*w,ins[j][1]],[ins[i][0],y+s*w,ins[i][1]]],[N,N,[0,s,0],[0,s,0]].map((v,q)=>unit(add(v,M,.6))),[0,1,2,0,2,3])}}
 // sides: cut into triangles by clipping ears
 let id=[...Array(n).keys()];const C=(a,b2,c)=>((b2[0]-a[0])*(c[1]-a[1])-(b2[1]-a[1])*(c[0]-a[0]))*sg;const T=[];let guard=0;while(id.length>3&&guard++<500){let cut=false;for(let i=0;i<id.length;i++){const a=id[(i+id.length-1)%id.length],m=id[i],c=id[(i+1)%id.length];if(C(ins[a],ins[m],ins[c])<=1e-9)continue;if(id.some(q=>q!==a&&q!==m&&q!==c&&C(ins[a],ins[m],ins[q])>=0&&C(ins[m],ins[c],ins[q])>=0&&C(ins[c],ins[a],ins[q])>=0))continue;T.push([a,m,c]);id.splice(i,1);cut=true;break}if(!cut)break}T.push(id.slice(0,3));
 for(const s of [-1,1])part.flat(P(-1),T.map(t=>[...t.map(q=>[ins[q][0],y+s*w,ins[q][1]]),[0,s,0]]))};
// the stand-in soldier (page only): feet at `at`, facing +X, 1.8 m, hands where asked
const soldier=(part,at=[0,0,0],o={})=>{const g=q=>add(at,q),hands=o.hands||[[.42,-.3,1.02],[.42,.3,1.02]],lean=o.lean||0,hip=o.sit?.55:.92,up=o.sit?-.37:0,h=(x,y,z)=>g([x+lean*(z-.9),y,z+up]);
 for(const s of [-1,1]){const j=s*.12;if(o.sit){tube(part,'khaki',[g([0,j,hip]),g([.42,j*1.3,hip+.06]),g([.5,j*1.4,.2])],[.12,.105,.085],7);ball(part,'boot',g([.56,j*1.4,.08]),1,8,6,{k:[.19,.095,.09]})}
  else{tube(part,'khaki',[g([0,j,.95]),g([.05,s*.17,.55]),g([0,s*.19,.2])],[.13,.11,.09],7);tube(part,'boot',[g([0,s*.19,.32]),g([0,s*.19,.06])],[.105,.11],7);ball(part,'boot',g([.08,s*.19,.07]),1,8,6,{k:[.2,.1,.085]})}
  const hd=add(hands[s<0?0:1],[0,0,0]),sh=h(0,s*.25,1.42),H=g(hd),el=add(mul(add(sh,H),.5),[-.05,s*.12,-.12]);tube(part,'khaki',[sh,el,H],[.105,.09,.07],7);ball(part,'skin',H,.095,8,6)}
 tube(part,'khaki',[h(0,0,.88),h(0,0,1.05),h(.02,0,1.3),h(0,0,1.48),h(0,0,1.55)],[.19,.2,.26,.2,.09],10);tube(part,'web',[h(0,0,.98),h(0,0,1.06)],[.215,.22],10);for(const s of [-1,1])box(part,'web',h(.19,s*.1,1.02),[.05,.06,.07]);box(part,'web',h(-.26,0,1.28),[.1,.17,.2]);
 tube(part,'skin',[h(0,0,1.5),h(.01,0,1.62)],.085,7);ball(part,'skin',h(.03,0,1.7),1,12,9,{k:[.15,.14,.17]});ball(part,'skin',h(.13,0,1.6),1,8,6,{k:[.075,.09,.06]});ball(part,'skin',h(.18,0,1.69),.04,6,5);
 ball(part,'helmet',h(.015,0,1.725),1,14,7,{half:1,k:[.215,.195,.235]});tube(part,'helmet',circle(h(.025,0,1.73),.2,14),.024,5,{closed:1});};
// a track of N links round some wheels [x,z,r] (convex, so the top run is straight); phase 0..1 of one link
const track=(part,wheels,w,N,phase,t=.045,y=0)=>{let P=[];for(const [x,z,r] of wheels)for(let k=0;k<40;k++){const a=k/40*2*PI;P.push([x+(r+t)*Math.cos(a),z+(r+t)*Math.sin(a)])}P.sort((a,b)=>a[0]-b[0]||a[1]-b[1]);
 const half=Q=>{const H=[];for(const p of Q){while(H.length>1){const a=H[H.length-2],b=H[H.length-1];if((b[0]-a[0])*(p[1]-a[1])-(b[1]-a[1])*(p[0]-a[0])<=1e-9)H.pop();else break}H.push(p)}H.pop();return H};const H=[...half(P),...half([...P].reverse())],L=[0];H.forEach((p,i)=>{const q=H[(i+1)%H.length];L.push(L[i]+Math.hypot(q[0]-p[0],q[1]-p[1]))});const all=L[H.length],at=d=>{d=((d%all)+all)%all;let i=0;while(L[i+1]<d)i++;const p=H[i],q=H[(i+1)%H.length],k=(d-L[i])/(L[i+1]-L[i]);return[lerp(p[0],q[0],k),lerp(p[1],q[1],k)]};
 for(let k=0;k<N;k++){const a=at((k+phase)*all/N),b=at((k+phase+.86)*all/N),m=[(a[0]+b[0])/2,y,(a[1]+b[1])/2],d=unit([b[0]-a[0],0,b[1]-a[1]]),n=[d[2],0,-d[0]],l=Math.hypot(b[0]-a[0],b[1]-a[1])/2;box(part,'rubber',m,[l,w,t],[d,[0,1,0],n]);box(part,'dark',add(m,n,t+.012),[l*.42,w*.92,.022],[d,[0,1,0],n])}return all/N};
// a road wheel, standing in X,Z round its own middle; hub and bolts on its +Y side, so turn it half round for the left
const wheel=(part,r,w,o={})=>{const X=[0,1,0],hub=o.hub||'olive';const T=(x,p,q,S=18)=>{for(const s of [-1,1])for(let k=0;k<S;k++){const A=[k/S*2*PI,(k+1)/S*2*PI];const pr=(i,a)=>[p[i][0]*Math.cos(a),s*p[i][1],p[i][0]*Math.sin(a)];for(let i=0;i<(s>0?p.length-1:4);i++){const Q=[pr(i,A[0]),pr(i,A[1]),pr(i+1,A[1]),pr(i+1,A[0])];const f=(a)=>{const N=[(p[i][1]-p[i+1][1]),(p[i+1][0]-p[i][0])];const l=Math.hypot(...N)||1;let nr=N[0]/l,ny=N[1]/l;if(ny<0||(Math.abs(ny)<1e-6&&nr<0)){nr=-nr;ny=-ny}return[nr*Math.cos(a),s*ny,nr*Math.sin(a)]};part.add(q[i],Q,[f(A[0]),f(A[1]),f(A[1]),f(A[0])],[0,1,2,0,2,3])}}};
 T(0,[[r,0],[r,w*.8],[r*.94,w],[r*.74,w],[r*.7,w*.7],[r*.34,w*.55],[r*.3,w*1.05],[r*.16,w*1.15],[0,w*1.15]],['rubber','rubber','rubber',hub,hub,hub,hub,o.cap||'yellow'],o.S||14);for(let k=0;k<(o.bolts??5);k++){const a=k/(o.bolts??5)*2*PI;for(const s of [1])ball(part,'metal',[r*.52*Math.cos(a),s*w*.64,r*.52*Math.sin(a)],r*.065,5,3)}};
const lamp=(part,c,r=.2)=>{const P=(x,q)=>[c[0]+x,c[1],c[2]];tube(part,i=>i<2?'olive':'chrome',[P(-.3),P(-.24),P(-.06),P(.02),P(.05)],[r*.3,r*.75,r,r*1.08,r*.94],20,{open:1});tube(part,'glow_amber',[P(.03),P(.1),P(.12)],[r*.9,r*.5,.01],20)};
// a fan turning about Z: blades [r0,r1], width, tip colour
const fan=(part,r0,r1,n,w,d=1,o={})=>{for(let k=0;k<n;k++){const a=k/n*2*PI,u=[Math.cos(a),Math.sin(a),0],t=[-u[1],u[0],0],p=(r,c,s)=>add(add(mul(u,r),t,s*c),[0,0,1],s*d*c*.5),L=[[r0,w*.6],[lerp(r0,r1,.4),w],[lerp(r0,r1,.82),w],[r1,w*.75]],m=unit([-t[0]*d*.5,-t[1]*d*.5,1]);for(let i=0;i<3;i++){const q=[p(...L[i],-1),p(...L[i+1],-1),p(...L[i+1],1),p(...L[i],1)];for(const s of [-1,1])part.quad(i===2?'yellow':o.paint||'black',q.map(v=>add(v,m,s*.014)),mul(m,s))}}};
// an American flag on a whip aerial: a, b = lower and upper spot on the aerial. 8 waves of cloth, both sides; the 49 stars and the stripes are in the picture
const flag=(part,a,b,w=.68)=>{const hv=mul(sub(a,b),1.45),d=unit([-1,b[1]>0?.14:-.14,0]),n=unit(cross(hv,d)),at=(s,t)=>add(add(add(b,hv,t),d,w*s),n,.045*Math.sin(s*8)*Math.min(1,s*2.5)),nr=s=>unit(add(n,d,-.045*8*Math.cos(s*8)*Math.min(1,s*2.5)/w));for(const k of [-1,1])for(let i=0;i<8;i++){const [s,u]=[i/8,(i+1)/8],o=(p,q)=>add(p,mul(nr(q),k*.004));part.add('flag',[o(at(s,0),s),o(at(u,0),u),o(at(u,1),u),o(at(s,1),s)],[s,u,u,s].map(q=>mul(nr(q),k)),[0,1,2,0,2,3])}};
const colours={copper:[.36,.60,.51],bronze:[.27,.19,.13],gold:[.78,.60,.24],granite:[.55,.53,.50],waffle:[.80,.56,.27],hide:[.93,.90,.81],patch:[.07,.06,.065],lock:[.07,.06,.065],pink:[.90,.50,.52],brain:[.93,.56,.60],iron:[.15,.155,.17],horn:[.86,.79,.62],glow_pink:[1,.22,.55],milk:[.97,.96,.91],hoof:[.17,.135,.12],grass:[.30,.50,.16],glass:[.62,.80,.84],blanket:[.62,.07,.06],flag:[.70,.10,.12],olive:[.30,.35,.21],deep:[.20,.245,.15],metal:[.40,.42,.42],dark:[.15,.15,.15],black:[.055,.055,.06],chrome:[.80,.82,.83],yellow:[.95,.72,.08],white:[.92,.92,.86],line:[.17,.20,.12],leather:[.42,.23,.12],canvas:[.50,.43,.27],brass:[.80,.58,.20],red:[.74,.06,.05],silver:[.66,.68,.69],rubber:[.10,.10,.105],
 glow_amber:[1,.62,.12],cloud:[.66,.53,.46],smoke:[.36,.27,.29],navy:[.10,.16,.30],glow_red:[1,.10,.03],khaki:[.52,.47,.29],boot:[.24,.13,.07],web:[.38,.36,.22],skin:[.80,.58,.44],helmet:[.24,.29,.17],pane:[.36,.50,.55]};
const pt=v=>`{ X = ${(v[0]*100).toFixed(0)}, Y = ${(v[1]*100).toFixed(0)}, Z = ${(v[2]*100).toFixed(0)} }`,fmt=a=>a.map(v=>v===0?0:v).join(',');
const lua=v=>typeof v==='number'?+(v*100).toFixed(1):v.length&&typeof v[0]==='number'?pt(v):Array.isArray(v)?`{ ${v.map(lua).join(', ')} }`:`{ ${Object.entries(v).map(([k,x])=>`${k} = ${lua(x)}`).join(', ')} }`;
// file, title lines, parts (page-only names in skip), where the hung parts sit, spots
const write=(id,note,parts,spots,o={})=>{const used=new Set(),js={},tot={};let body='',lo=[1e9,1e9,1e9],hi=lo.map(v=>-v),n0=0;const skip=o.page||[],loose=o.loose||[];
 for(const n in parts){js[n]={};tot[n]=0;let b=`${n} = {\n`;for(const k in parts[n].s){const q=parts[n].s[k];if(!q.tri.length)continue;if(!colours[k])throw Error('no colour '+k);tot[n]+=q.tri.length/3;js[n][k]={pos:q.pos,nor:q.nor,tri:q.tri};if(skip.includes(n))continue;used.add(k);b+=`${k} = { pos = {${fmt(q.pos)}},\nnor = {${fmt(q.nor)}},\ntri = {${q.tri}} },\n`;
   if(!loose.includes(n)){const h=(o.hung||{})[n]||[0,0,0];for(let i=0;i<q.pos.length;i++){const v=q.pos[i]+h[i%3]*100;lo[i%3]=Math.min(lo[i%3],v);hi[i%3]=Math.max(hi[i%3],v)}}}
  if(!skip.includes(n)){body+=b+'},\n';if(!loose.includes(n))n0+=tot[n]*((o.times||{})[n]||1)}}
 const out=`${note.map(l=>'-- '+l).join('\n')}\nreturn {\nsize = ${pt(sub(hi,lo).map(v=>v/100))},\nlow = ${pt(lo.map(v=>v/100))},\nspots = ${lua(spots)},\ncolours = { ${[...used].map(k=>`${k} = {${colours[k]}}`).join(', ')} },\nparts = {\n${body}},\n}\n`;
 fs.writeFileSync(`${OUT}/model_${id}.lua`,out);fs.writeFileSync(`${OUT}/${id}-data.js`,`(window.ARMY??={}).${id}=`+JSON.stringify({parts:js,spots,colours})+';\n');
 console.log(id,tot,'| on screen',n0,'triangles, KB',out.length>>10,'low',lo,'high',hi,'most paints',Math.max(...Object.entries(js).filter(e=>!skip.includes(e[0])).map(e=>Object.keys(e[1]).length)))};
module.exports={add,sub,mul,dot,cross,len,unit,lerp,PI,RAD,range,Part,quad,turned,tube,circle,ball,box,tilt,roll,plate,lay,stroke,text,star,hoop,rect,face,mark,slab,soldier,write,track,wheel,lamp,round,fan,flag};

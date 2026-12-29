// Light, in-game jet and bomber with no landing gear. node make.cjs <helicopter model for the winding> <outdir>
// Works in metres in the game's own axes: X forward, Y right, Z up. Writes centimetres.
const fs=require('fs');const [,,HELI,OUT]=process.argv;
const add=(a,b,k=1)=>[a[0]+b[0]*k,a[1]+b[1]*k,a[2]+b[2]*k],sub=(a,b)=>add(a,b,-1),dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]],len=a=>Math.hypot(...a),unit=a=>{const l=len(a)||1;return a.map(v=>v/l)};
const lerp=(a,b,t)=>a+(b-a)*t,PI=Math.PI,clamp=(v,a,b)=>Math.max(a,Math.min(b,v));
// which way round the helicopter that already draws right winds its triangles
let WIND;{const s=fs.readFileSync(HELI,'utf8'),g=k=>s.match(new RegExp('\\b'+k+' = \\{([^}]*)\\}'))[1].split(',').filter(Boolean).map(Number),p=g('pos'),n=g('nor'),t=g('tri');let c=0;
 for(let i=0;i<t.length;i+=3){const v=j=>p.slice(3*t[i+j],3*t[i+j]+3);c+=dot(cross(sub(v(1),v(0)),sub(v(2),v(0))),n.slice(3*t[i],3*t[i]+3))>0?1:-1}WIND=c>0;console.log('winding outward by raw cross product:',WIND,c)}
class Part{constructor(){this.s={}}
 add(paint,P,N,I){const o=this.s[paint]??={k:new Map(),pos:[],nor:[],tri:[]};
  const id=i=>{const p=P[i].map(v=>+(v*100).toFixed(1)),n=N[i].map(v=>+v.toFixed(2)),k=p+'|'+n;if(!o.k.has(k)){o.k.set(k,o.pos.length/3);o.pos.push(...p);o.nor.push(...n)}return o.k.get(k)};
  for(let t=0;t<I.length;t+=3){let [a,b,c]=[I[t],I[t+1],I[t+2]];const f=cross(sub(P[b],P[a]),sub(P[c],P[a]));if(len(f)<1e-7)continue;
   if((dot(f,add(add(N[a],N[b]),N[c]))>0)!==WIND)[b,c]=[c,b];const q=[id(a),id(b),id(c)];if(new Set(q).size===3)o.tri.push(...q)}}
 flat(paint,tris){for(const [a,b,c,n] of tris){this.add(paint,[a,b,c],[n,n,n],[0,1,2])}}}
// ---- a round body: stations {d back from the nose, zc, ry, rt, rb}; angle 0 = top, + = right side
const spline=(st,d)=>{let i=0;while(i<st.length-2&&d>st[i+1][0])i++;const a=st[Math.max(0,i-1)],b=st[i],c=st[i+1],e=st[Math.min(st.length-1,i+2)],h=c[0]-b[0],t=clamp((d-b[0])/h,0,1);
 return b.map((_,k)=>{const s0=(b[k]-a[k])/((b[0]-a[0])||1),s=(c[k]-b[k])/h,s1=(e[k]-c[k])/((e[0]-c[0])||1);let m0=i===0?s:s0*s<=0?0:2*s0*s/(s0+s),m1=i===st.length-2?s:s*s1<=0?0:2*s*s1/(s+s1);
  const t2=t*t,t3=t2*t;return (2*t3-3*t2+1)*b[k]+(t3-2*t2+t)*h*m0+(-2*t3+3*t2)*c[k]+(t3-t2)*h*m1})};
const round=(x0,st,y0=0,z0=0)=>{const pt=(d,a)=>{const [,zc,ry,rt,rb]=spline(st,d),c=Math.cos(a);return[x0-d,y0+ry*Math.sin(a),z0+zc+(c>0?rt:rb)*c]};
 const nor=(d,a)=>{const e=.004,lo=Math.max(st[0][0],d-e),hi=Math.min(st.at(-1)[0],d+e);const u=sub(pt(hi,a),pt(lo,a)),v=sub(pt((lo+hi)/2,a+.01),pt((lo+hi)/2,a-.01));let n=cross(u,v);if(len(n)<1e-9)return[d-st[0][0]<.01?1:-1,0,0];n=unit(n);
  const c=[pt(d,a)[0],y0,z0+spline(st,d)[1]];if(dot(n,sub(pt(d,a),c))<0)n=n.map(v=>-v);return n};return{pt,nor,st}};
const skin=(part,B,ds,S,pick,o={})=>{const off=o.a0||0;for(let i=0;i<ds.length-1;i++)for(let s=0;s<S;s++){const a=off+s/S*2*PI,b=off+(s+1)/S*2*PI,q=[[ds[i],a],[ds[i],b],[ds[i+1],a],[ds[i+1],b]];let N=q.map(v=>B.nor(...v));
  if(o.inside)N=N.map(n=>n.map(v=>-v));part.add(pick((ds[i]+ds[i+1])/2,(a+b)/2),q.map(v=>B.pt(...v)),N,[0,1,2,1,3,2])}};
const cap=(part,paint,B,d,S,dir)=>{const c=spline(B.st,d),P=[],m=B.pt(d,0),k=B.pt(d,PI),mid=[m[0],m[1],(m[2]+k[2])/2];for(let s=0;s<S;s++)P.push(B.pt(d,s/S*2*PI));part.flat(paint,P.map((p,i)=>[mid,p,P[(i+1)%S],[dir,0,0]]))};
const range=(a,b,n)=>Array.from({length:n+1},(_,i)=>lerp(a,b,i/n));
const cuts=(list,extra)=>[...new Set([...list,...extra])].sort((a,b)=>a-b).filter((v,i,l)=>!i||v-l[i-1]>1e-4);
// ---- wings: stations {o:[x of leading edge,y,z], c chord, t thickness share}; n = the thickness direction
const PROF=[[1,.0],[.86,.022],[.7,.044],[.5,.062],[.3,.066],[.15,.055],[.05,.034],[.012,.017],[0,0]];
const foil=(part,st,n,pick,o={})=>{const loop=[...PROF.map(p=>[p[0],p[1]]),...PROF.slice(0,-1).reverse().map(p=>[p[0],-p[1]*(o.under??.75)])];
 const P=st.map(s=>loop.map(([x,y])=>add([s.o[0]-x*s.c,s.o[1],s.o[2]],n,y*s.t/.132*s.c)));const m=loop.length,L=PROF.length-1;
 const nn=P.map(r=>r.map(()=>[0,0,0]));for(let i=0;i<st.length-1;i++)for(let j=0;j<m-1;j++){let f=cross(sub(P[i][j+1],P[i][j]),sub(P[i+1][j],P[i][j]));const up=j<L?1:-1;if(dot(f,n)*up<0)f=f.map(v=>-v);for(const [a,b] of [[i,j],[i,j+1],[i+1,j],[i+1,j+1]])nn[a][b]=add(nn[a][b],f)}
 for(let i=0;i<st.length-1;i++)for(let j=0;j<m-1;j++){const q=[[i,j],[i,j+1],[i+1,j],[i+1,j+1]];part.add(pick(i,(loop[j][0]+loop[j+1][0])/2,j<L),q.map(([a,b])=>P[a][b]),q.map(([a,b])=>unit(nn[a][b])),[0,1,2,1,3,2])}
 for(const e of [0,st.length-1]){const r=P[e],d=unit(sub(st[e].o,st[e?e-1:1].o)),D=[0,d[1],d[2]];for(let j=0;j<L;j++)part.flat(e?pick(st.length-2,.5,true):'dark',[[r[j],r[j+1],r[m-1-j],unit(D)],[r[j+1],r[m-2-j],r[m-1-j],unit(D)]])}};
// a spot on a wing: s along the span (station units), x share of chord
const foilAt=(st,n,key,under=.75)=>{const S=v=>{let i=0;while(i<st.length-2&&v>st[i+1].o[key])i++;const a=st[i],b=st[i+1],t=(v-a.o[key])/(b.o[key]-a.o[key]);return{o:a.o.map((q,k)=>lerp(q,b.o[k],t)),c:lerp(a.c,b.c,t),t:lerp(a.t,b.t,t)}};
 const h=x=>{x=clamp(x,0,1);for(let i=0;i<PROF.length-1;i++)if(x<=PROF[i][0]&&x>=PROF[i+1][0])return lerp(PROF[i+1][1],PROF[i][1],(x-PROF[i+1][0])/(PROF[i][0]-PROF[i+1][0]));return 0};
 return(X,v,top)=>{const s=S(v),y=h((s.o[0]-X)/s.c)*s.t/.132*s.c*(top?1:-under),p=add([X,s.o[1],s.o[2]],n,y);return{p,n:n.map(q=>top?q:-q)}}};
// ---- decals: flat 2D triangles cut small and laid on a surface
const lay=(part,paint,tris,map,off,edge,w=[1,1])=>{const go=(a,b,c,k)=>{const L=[[a,b,c],[b,c,a],[c,a,b]].map(q=>[Math.hypot((q[0][0]-q[1][0])*w[0],(q[0][1]-q[1][1])*w[1]),q]).sort((p,q)=>q[0]-p[0])[0];if(L[0]>edge&&k<9){const [p,q,r]=L[1],m=[(p[0]+q[0])/2,(p[1]+q[1])/2];go(p,m,r,k+1);go(m,q,r,k+1)}else{const v=[a,b,c].map(q=>map(q[0],q[1]));part.add(paint,v.map(q=>add(q.p,q.n,off)),v.map(q=>q.n),[0,1,2])}};for(const t of tris)go(...t,0)};
const quad=(a,b,c,d)=>[[a,b,c],[a,c,d]],rect=(x0,y0,x1,y1)=>quad([x0,y0],[x1,y0],[x1,y1],[x0,y1]),poly=p=>p.slice(1,-1).map((_,i)=>[p[0],p[i+1],p[i+2]]);
const stroke=(pts,w)=>pts.slice(1).flatMap((b,i)=>{const a=pts[i],l=Math.hypot(b[0]-a[0],b[1]-a[1]),x=(b[1]-a[1])/l*w/2,y=-(b[0]-a[0])/l*w/2,e=[(b[0]-a[0])/l*w*.0,(b[1]-a[1])/l*w*.0];return quad([a[0]+x-e[0],a[1]+y-e[1]],[b[0]+x+e[0],b[1]+y+e[1]],[b[0]-x+e[0],b[1]-y+e[1]],[a[0]-x-e[0],a[1]-y-e[1]])});
// our own blocky lettering, 1 high; each stroke separate, like a stencil
const F={A:[[[.05,0],[.3,.94]],[[.3,.94],[.55,0]],[[.16,.3],[.44,.3]]],V:[[[.05,1],[.3,.06]],[[.3,.06],[.55,1]]],I:[[[.1,0],[.1,1]]],R:[[[.08,0],[.08,1]],[[.08,.92],[.45,.92]],[[.47,1],[.47,.45]],[[.08,.5],[.45,.5]],[[.26,.46],[.52,0]]],
 M:[[[.08,0],[.08,1]],[[.08,.95],[.36,.3]],[[.36,.3],[.64,.95]],[[.64,0],[.64,1]]],Y:[[[.04,1],[.3,.5]],[[.56,1],[.3,.5]],[[.3,.5],[.3,0]]],4:[[[.45,0],[.45,1]],[[.4,.95],[.06,.36]],[[.02,.33],[.62,.33]]],9:[[[.08,.42],[.08,.94]],[[.08,.92],[.5,.92]],[[.5,1],[.5,0]],[[.08,.5],[.5,.5]],[[.06,.08],[.5,.08]]],
 5:[[[.08,.92],[.54,.92]],[[.08,1],[.08,.48]],[[.08,.56],[.5,.56]],[[.5,.6],[.5,.04]],[[.04,.08],[.5,.08]]],1:[[[.14,0],[.14,1]]],0:[[[.08,0],[.08,1]],[[.5,0],[.5,1]],[[.1,.92],[.48,.92]],[[.1,.08],[.48,.08]]],'-':[[[.05,.5],[.35,.5]]]};
const W={A:.68,V:.68,I:.3,R:.66,M:.82,Y:.68,4:.72,9:.7,5:.7,1:.36,0:.7,'-':.48,' ':.4};
const text=(s,h,w=.17)=>{let x=0;const T=[];for(const c of s){for(const k of F[c]||[])T.push(...stroke(k.map(p=>[(p[0]+x)*h,p[1]*h]),w*h));x+=W[c]}const m=x*h/2;return T.map(t=>t.map(p=>[p[0]-m,p[1]-h/2]))};
const disc=(r,n=18)=>poly(range(0,2*PI,n).slice(0,-1).map(a=>[Math.sin(a)*r,Math.cos(a)*r]));
const star=r=>{const p=i=>{const a=i*PI/5,q=i%2?r*.382:r;return[Math.sin(a)*q,Math.cos(a)*q]};return[...Array(10)].map((_,i)=>[[0,0],p(i),p((i+1)%10)])};
const roundel=(part,r,map,edge,o1=.012,g=.01)=>{const bar=(k,y0,y1)=>[-1,1].flatMap(s=>rect(s*r*(.9),r*y0,s*r*(1.95-k),r*y1));
 lay(part,'navy',[...disc(r),...bar(-.08,-.36,.36)],map,o1,edge);lay(part,'white',[...bar(.02,-.26,.26).map(t=>t.map(p=>[Math.sign(p[0])*Math.max(Math.abs(p[0]),r*1.02),p[1]]))],map,o1+g,edge);lay(part,'red',[-1,1].flatMap(s=>rect(s*r*1.02,-r*.09,s*r*1.93,r*.09)),map,o1+2*g,edge);lay(part,'white',star(r*.97),map,o1+g,edge)};
const line=(part,pts,w,map,off,edge,paint='line',k)=>lay(part,paint,stroke(pts,w),map,off,edge,k); // k: how much each direction bends
const hoop=(part,B,d,w,S,off,paint='line')=>{for(let s=0;s<S;s++){const q=[[d-w/2,s],[d-w/2,s+1],[d+w/2,s],[d+w/2,s+1]].map(([x,i])=>[x,i/S*2*PI]);const N=q.map(v=>B.nor(...v));part.add(paint,q.map((v,i)=>add(B.pt(...v),N[i],off)),N,[0,1,2,1,3,2])}};
const dome=(part,paint,c,rx,ry,rz,n=14,m=4,down)=>{const P=[],N=[],I=[];for(let i=0;i<=m;i++)for(let s=0;s<=n;s++){const e=i/m*PI/2,a=s/n*2*PI,u=[Math.cos(e)*Math.cos(a),Math.cos(e)*Math.sin(a),Math.sin(e)*(down?-1:1)];P.push([c[0]+u[0]*rx,c[1]+u[1]*ry,c[2]+u[2]*rz]);N.push(unit([u[0]/rx,u[1]/ry,u[2]/rz]))}
 for(let i=0;i<m;i++)for(let s=0;s<n;s++){const a=i*(n+1)+s;I.push(a,a+1,a+n+1,a+1,a+n+2,a+n+1)}part.add(paint,P,N,I)};
const rod=(part,paint,a,b,r,S=6)=>{const d=unit(sub(b,a)),u=unit(cross(d,Math.abs(d[2])>.9?[1,0,0]:[0,0,1])),v=cross(d,u);const ring=(c,s)=>{const q=s/S*2*PI,n=add(u.map(x=>x*Math.cos(q)),v,Math.sin(q));return[add(c,n,r),n]};for(let s=0;s<S;s++){const q=[ring(a,s),ring(a,s+1),ring(b,s),ring(b,s+1)];part.add(paint,q.map(x=>x[0]),q.map(x=>x[1]),[0,1,2,1,3,2]);part.flat(paint,[[b,q[2][0],q[3][0],d],[a,q[0][0],q[1][0],d.map(x=>-x)]])}};
// text and marks on a round body: u along the letters, v up; side +1 right, -1 left
const onBody=(B,x0,d0,a0,side)=>{const r=spline(B.st,d0)[2];return(u,v)=>{const d=d0-side*u,a=side*(a0-v/r);return{p:B.pt(d,a),n:B.nor(d,a)}}};
const mirrorY=st=>st.map(s=>({...s,o:[s.o[0],-s.o[1],s.o[2]]}));

// =================================================================== bomber, 30 m long, 43 m across
const bomber=()=>{const parts={body:new Part(),wing_left:new Part(),wing_right:new Part(),tail:new Part(),propeller:new Part()},X=10.6; // nose at X, origin on the wing
 const R=1.46,st=[[0,-.18,.02,.02,.02],[.12,-.17,.42,.42,.42],[.4,-.15,.74,.74,.74],[.9,-.1,1.05,1.03,1.05],[1.6,-.05,1.29,1.27,1.3],[2.5,0,1.42,1.42,1.42],[3.4,0,R,R,R],[16.5,0,R,R,R],[19.5,.1,1.33,1.34,1.33],[22.5,.25,1.08,1.12,1.08],[25.5,.4,.8,.88,.8],[28,.5,.58,.68,.6],[29.7,.52,.46,.52,.46],[30.1,.52,.4,.44,.4]];
 const B=round(X,st),b=parts.body,t=parts.tail,CUT=20.6;
 const ds=cuts([0,.12,.4,.9,1.6,2.5,3.4,6.9,7.06,16.5,18,19.5,CUT],[12]);
 const pick=d=>d>6.9&&d<7.06?'red':'metal';
 skin(b,B,ds,24,pick);cap(b,'dark',B,CUT,24,-1);skin(t,B,[CUT,22.5,24,25.5,28,29.7,30.1],20,()=>'metal');cap(t,'dark',B,CUT,20,1);cap(t,'glass',B,30.1,20,-1);
 // panel joins
 for(const d of [2.5,4.6,9.2,11.6,14,16.5])hoop(b,B,d,.035,24,.008);
 for(const d of [23.2,26])hoop(t,B,d,.03,20,.008);
 // greenhouse nose: panes laid on, the metal between them is the frame
 const pane=(p,d0,d1,a0,a1,paint='glass')=>lay(p,paint,rect(d0,a0,d1,a1),(d,a)=>({p:B.pt(d,a),n:B.nor(d,a)}),.014,.24);
 lay(b,'glass',disc(.33,12),(u,v)=>{const r=Math.max(.021,Math.hypot(u,v)),a=Math.atan2(u,v);let lo=0,hi=.4;for(let i=0;i<20;i++){const m=(lo+hi)/2;spline(B.st,m)[2]<r?lo=m:hi=m}return{p:B.pt(lo,a),n:B.nor(lo+.001,a)}},.02,.2);
 for(let i=0;i<6;i++){const a=i*PI/3;pane(b,.16,.98,a+.07,a+PI/3-.07)}
 for(const s of [-1,1]){const row=(d0,d1,a0,a1)=>pane(b,d0,d1,s>0?a0:-a1,s>0?a1:-a0);
  row(1.1,1.62,.05,.36);row(1.1,1.62,.42,.74);row(1.1,1.7,.8,1.12);
  row(1.72,2.3,.05,.36);row(1.72,2.3,.42,.74);row(1.8,2.4,.8,1.12);row(2.42,3,.42,.74);row(2.52,3.1,.8,1.12);
  row(4.3,4.85,.95,1.28);
  // nose lettering
  const m=onBody(B,X,3.05,1.62,s);if(s<0)lay(b,'black',text('49',1.02),onBody(B,X,2.35,1.72,-1),.014,.3);else lay(b,'black',text('AIR ARMY',.52),onBody(B,X,4.1,1.66,1),.014,.3);
  if(s<0){lay(b,'black',text('AIR ARMY',.6),onBody(B,X,9.2,1.1,-1),.014,.3);lay(b,'black',[...Array(13)].flatMap((_,i)=>rect(i%10*.12+(i%10>4?.12:0),i<10?0:-.36,i%10*.12+.05+(i%10>4?.12:0),i<10?.28:-.08)),onBody(B,X,5.2,1.52,-1),.014,.3)}
  roundel(b,.62,onBody(B,X,18.6,1.42,s),.3);
  // side blister
  {const q=B.pt(17,s*1.35);const P=new Part();dome(b,'glass',[q[0],q[1]-s*.12,q[2]],.42,.45,.42,12,3);dome(b,'glass',[q[0],q[1]-s*.12,q[2]],.42,.45,.42,12,3,true)}}
 // turrets: big silver dome and a dark sighting dome in front, the same behind, two under the belly
 const turret=(p,d,up,big)=>{const q=B.pt(d,up?0:PI),z=q[2]-(up?.1:-.1);dome(p,big?'metal':'dark',[q[0],0,z],big?.74:.5,big?.74:.5,big?.5:.4,14,4,!up);if(big)for(const y of [-.17,.17])rod(p,'dark',[q[0]+(up?.4:-.4),y,z+(up?.28:-.28)],[q[0]+(up?1.35:-1.35),y,z+(up?.33:-.33)],.045,5)};
 turret(b,5.5,1,1);turret(b,7.6,1,0);turret(b,15.2,1,1);turret(b,16.9,1,0);turret(b,6,0,1);turret(b,18.6,0,1);
 // closed bomb bays and closed wheel doors, drawn as joins only
 const under=(d,a)=>({p:B.pt(d,PI+a),n:B.nor(d,PI+a)});for(const [d0,d1,w] of [[8,10.6,.55],[12.6,15,.55],[2.7,4.7,.3]])line(b,[[d0,-w],[d1,-w],[d1,w],[d0,w],[d0,-w]],.04,under,.012,.35,'line',[.12,1]),line(b,[[d0,0],[d1,0]],.03,under,.012,.4,'line',[.12,1]);
 // wings
 const half=21.5,dih=Math.tan(4.5*PI/180),LE=y=>X-8.75-y*Math.tan(6.6*PI/180),chord=y=>lerp(5.3,2.3,y/half),wz=y=>-.12+y*dih,ys=[1,3.2,6,8.4,11,14,17.2,19.8];
 const right=[...ys.map(y=>({o:[LE(y),y,wz(y)],c:chord(y),t:lerp(.17,.11,y/half)})),{o:[LE(20.9)-.12,20.9,wz(20.9)],c:chord(20.9)-.3,t:.1},{o:[LE(21.35)-.42,21.35,wz(21.35)],c:chord(21.35)-1,t:.08},{o:[LE(21.55)-.85,21.55,wz(21.55)],c:.7,t:.05}];
 for(const s of [-1,1]){const p=parts[s>0?'wing_right':'wing_left'],w=s>0?right:mirrorY(right),n=unit([0,-s*dih,1]);foil(p,w,n,()=>'metal');
  const up=foilAt(right,[0,-dih,1].map(v=>v/Math.hypot(1,dih)),'y'.length,.75),A=(top)=>(x,y)=>{const q=up(x,Math.abs(y),top);return{p:[q.p[0],s*q.p[1],q.p[2]],n:[q.n[0],s*q.n[1],q.n[2]]}};
  const TE=(y,f)=>LE(y)-chord(y)*f;
  for(const top of [true,false]){const m=A(top),e=1.6;for(const [a,z,f] of [[1.6,12.6,.78],[12.9,20.4,.74]]){line(p,[[TE(a,f),s*a],[TE(z,f),s*z]],.05,m,.012,e,'line',[1,.2]);for(const y of [a,z])line(p,[[TE(y,f),s*y],[TE(y,.985),s*y]],.05,m,.012,e,'line',[1,.2])}
   for(const y of [6.3,12.7,17])line(p,[[TE(y,.03),s*y],[TE(y,.72),s*y]],.03,m,.012,1,'line',[1,.2]);
   const cy=15.6,cx=TE(cy,.38);roundel(p,.8,(u,v)=>m(cx+v,s*cy+(top?u:-u)),.55,.018,.012)}
  // engines: inner with a red band, outer with a blue one
  for(const [k,y] of [[0,4.7],[1,10.1]]){const x0=k?X-6.35:X-5.55,z0=wz(y)-.18,tail=k?5.7:7.4;
   const N=round(x0,[[0,0,.8,.8,.8],[.12,0,.92,.92,.92],[.5,0,.99,.99,1],[1.35,0,1.02,1.02,1.12],[2.4,-.02,.98,.94,1.22],[3.4,-.05,.86,.74,1.12],[4.6,-.05,.62,.5,.86],[tail-.7,0,.26,.24,.34],[tail,.05,.03,.03,.03]],s*y,z0);
   skin(p,N,cuts([0,.12,.5,.62,.82,1.35,1.42,2.4,3.4,4.6,tail-.7,tail],[]),18,d=>d>.62&&d<.82?(k?'blue':'red'):d>1.35&&d<1.42?'line':'metal');
   const I=round(x0,[[0,0,.8,.8,.8],[.5,0,.72,.72,.72]],s*y,z0);skin(p,I,[0,.5],18,()=>'dark',{inside:1});cap(p,'dark',I,.5,18,1);
   for(let i=0;i<9;i++){const a=i/9*2*PI;rod(p,'line',[x0-.4,s*y+Math.sin(a)*.38,z0+Math.cos(a)*.38],[x0-.4,s*y+Math.sin(a)*.7,z0+Math.cos(a)*.7],.075,5)}
   dome(p,'line',[x0-.45,s*y,z0],.0,.0,.0,3,1);rod(p,'line',[x0-.5,s*y,z0],[x0+.12,s*y,z0],.3,10);
   // chin intake
   const C=round(x0-.75,[[0,0,.66,.36,.34],[.1,0,.74,.44,.42],[.9,.04,.77,.48,.45],[2.2,.16,.62,.42,.4],[3.6,.4,.3,.3,.3]],s*y,z0-1.02);skin(p,C,[0,.1,.9,2.2,3.6],16,()=>'metal');
   const D=round(x0-.75,[[0,0,.66,.36,.34],[.35,0,.58,.3,.28]],s*y,z0-1.02);skin(p,D,[0,.35],16,()=>'dark',{inside:1});cap(p,'dark',D,.35,16,1);
   // closed wheel doors under the inner engines
   if(!k){const m=(d,a)=>({p:N.pt(d,PI+a),n:N.nor(d,PI+a)});line(p,[[3.75,-.6],[5.6,-.6],[5.6,.6],[3.75,.6],[3.75,-.6]],.04,m,.012,.4,'line',[.4,1]);line(p,[[3.75,0],[5.6,0]],.04,m,.012,.4,'line',[.4,1])}
   hubs.push([x0+.36,s*y,z0])}}
 // tail: fin with a long fillet, tailplane, gunner's window
 const f=[{o:[X-19.2,0,1.0],c:9.6,t:.045},{o:[X-21.6,0,1.45],c:7.2,t:.055},{o:[X-23.3,0,2.0],c:5.55,t:.07},{o:[X-24.4,0,2.8],c:4.5,t:.085},{o:[X-25.1,0,4.0],c:3.8,t:.085},{o:[X-25.65,0,5.2],c:3.1,t:.08},{o:[X-26.05,0,5.8],c:2.45,t:.075},{o:[X-26.6,0,6.15],c:1.5,t:.06},{o:[X-27.1,0,6.25],c:.5,t:.04}];
 f[0].o[0]=X-20.7;f[0].c=8.1;foil(t,f,[0,1,0],()=>'metal',{under:1});const fm=foilAt(f,[0,1,0],2,1);
 for(const s of [-1,1]){const m=(x,z)=>fm(x,z,s>0);line(t,[[X-28,1.9],[X-27.9,5.6]],.05,m,.012,1);lay(t,'black',text('0-1959',.42),(u,v)=>m(X-26.5+s*u,3.9+v),.014,.3);
  const h=[[.3,3.35,0],[2.5,2.95,.32],[4.8,2.35,.68],[6,1.85,.9],[6.45,1.2,1.2],[6.6,.5,1.6]].map(([y,c,k])=>({o:[X-24.9-k,s*y,.62],c,t:.1}));foil(t,h,[0,0,1],()=>'metal',{under:1});
  const hm=foilAt(h.map(q=>({...q,o:[q.o[0],Math.abs(q.o[1]),q.o[2]]})),[0,0,1],1,1);for(const top of [true,false])line(t,[[X-27.1,.75*1],[X-26.95,5.9]],.05,(x,y)=>{const q=hm(x,y,top);return{p:[q.p[0],s*q.p[1],q.p[2]],n:q.n}},.012,1)}
 for(const y of [-.12,.12])rod(t,'dark',[X-30,y,.42],[X-31,y,.42],.05,5);
 {const m=(d,a)=>({p:B.pt(d,a),n:B.nor(d,a)});for(const s of [-1,1])lay(t,'glass',rect(29.1,s>0?.6:-1.5,29.95,s>0?1.5:-.6),m,.014,.25)}
 // propeller: turns about X, its own middle at the origin; clockwise seen from behind (Roll going up)
 const p=parts.propeller,H=round(.42,[[0,0,.02,.02,.02],[.05,0,.13,.13,.13],[.2,0,.22,.22,.22],[.4,0,.27,.27,.27],[.72,0,.27,.27,.27]]);skin(p,H,[0,.05,.2,.4,.72],12,()=>'metal');
 for(let k=0;k<4;k++){const a=k*PI/2,rad=[0,Math.sin(a),Math.cos(a)],tan=[0,Math.cos(a),-Math.sin(a)];const L=[[.18,.1,.09,1.2],[.5,.13,.07,1.0],[1.0,.2,.045,.8],[1.6,.23,.03,.62],[2.12,.21,.022,.5],[2.36,.17,.018,.46],[2.5,.07,.01,.44]];
  const ring=([r,c,h,tw])=>{const e=add([Math.sin(tw),0,0],tan,Math.cos(tw)),g=add([Math.cos(tw),0,0],tan,-Math.sin(tw)),o=rad.map(v=>v*r);return[[c,0],[c*.3,h],[-c,0],[c*.3,-h]].map(([u,v])=>({p:add(add(o,e,u),g,v)}))};
  const Rg=L.map(ring);for(let i=0;i<L.length-1;i++)for(let j=0;j<4;j++){const q=[Rg[i][j],Rg[i][(j+1)%4],Rg[i+1][j],Rg[i+1][(j+1)%4]].map(v=>v.p);let n=unit(cross(sub(q[1],q[0]),sub(q[2],q[0])));const mid=q.reduce((s,v)=>add(s,v,.25),[0,0,0]),c=rad.map(v=>v*dot(mid,rad));if(dot(n,sub(mid,c))<0)n=n.map(v=>-v);p.add(L[i][0]>=2.12?'yellow':'dark',q,[n,n,n,n],[0,1,2,1,3,2])}
  const e=Rg.at(-1).map(v=>v.p);p.flat('yellow',[[e[0],e[1],e[2],rad],[e[0],e[2],e[3],rad]])}
 return parts};
let hubs=[];

// =================================================================== jet, 11.6 m long, 12 m across its tip tanks
const jet=()=>{const parts={body:new Part(),wing_left:new Part(),wing_right:new Part(),tail:new Part()},X=6.0,CUT=8.6;
 const st=[[0,0,.47,.47,.47],[.1,0,.54,.54,.54],[.6,0,.62,.62,.63],[1.6,0,.72,.73,.74],[3,0,.79,.82,.8],[4.6,0,.82,.86,.8],[6.4,.02,.78,.82,.76],[8.6,.08,.64,.67,.64],[10.2,.12,.5,.52,.5],[11.1,.13,.42,.43,.42]];
 const B=round(X,st),b=parts.body,t=parts.tail,at=(d,a)=>({p:B.pt(d,a),n:B.nor(d,a)});
 const angle=a=>Math.abs(Math.atan2(Math.sin(a),Math.cos(a)));
 const pick=(d,a)=>d<.34?'red':d>5.0&&d<5.2?'red':angle(a)<.55?(d<5.2?'olive':'olive'):'metal';
 skin(b,B,cuts([0,.1,.34,.6,1.1,1.6,2.3,3,3.8,4.6,5,5.2,5.8,6.4,7.4,CUT],[]),24,pick);cap(b,'dark',B,CUT,24,-1);
 skin(t,B,[CUT,9.4,10.2,10.75,11.1],20,(d,a)=>d>10.75?'dark':angle(a)<.55&&d<9.4?'olive':'red');cap(t,'dark',B,CUT,20,1);
 // open nose with its splitter, and the exhaust
 const I=round(X,[[0,0,.47,.47,.47],[1.1,0,.4,.4,.4]]);skin(b,I,[0,.4,1.1],24,d=>d<.4?'line':'black',{inside:1});cap(b,'black',I,1.1,24,1);for(const s of [-1,1])b.flat('line',[[[X-.12,s*.02,.45],[X-.12,s*.02,-.45],[X-1.1,s*.02,.4],[0,s,0]],[[X-.12,s*.02,-.45],[X-1.1,s*.02,-.4],[X-1.1,s*.02,.4],[0,s,0]]]);b.flat('metal',[[[X-.12,.02,.45],[X-.12,.02,-.45],[X-.12,-.02,.45],[1,0,0]],[[X-.12,.02,-.45],[X-.12,-.02,-.45],[X-.12,-.02,.45],[1,0,0]]]);
 const E=round(X,[[10.5,.13,.34,.35,.34],[11.1,.13,.42,.43,.42]]);skin(t,E,[10.5,11.1],20,()=>'black',{inside:1});cap(t,'black',E,10.5,20,-1);
 // canopy: glass bubble with metal hoops, on a short fairing
 const C=round(X,[[2.35,.62,.03,.02,.3],[2.6,.62,.2,.22,.3],[3.05,.62,.37,.5,.3],[3.6,.62,.42,.66,.3],[4.3,.62,.42,.69,.3],[5.0,.62,.35,.52,.3],[5.5,.62,.25,.34,.3],[6.2,.62,.08,.2,.3]]);
 for(let i=0,D=[2.35,2.6,3.05,3.6,4.3,5,5.5,6.2];i<D.length-1;i++)for(let s=0;s<14;s++){const a=lerp(-1.9,1.9,s/14),e=lerp(-1.9,1.9,(s+1)/14),q=[[D[i],a],[D[i],e],[D[i+1],a],[D[i+1],e]];b.add(D[i]>=5?'olive':'glass',q.map(v=>C.pt(...v)),q.map(v=>C.nor(...v)),[0,1,2,1,3,2])}
 const cm=(d,a)=>({p:C.pt(d,a),n:C.nor(d,a)});for(const d of [2.98,3.55,4.1,4.6,5.0])line(b,[[d,-1.75],[d,1.75]],d===2.98||d===5?.1:.055,cm,.014,.3,'metal',[.3,1]);for(const a of [-1.62,-.45,.45,1.62])line(b,[[2.5,a],[5,a]],.07,cm,.014,.3,'metal');
 dome(b,'dark',[X-3.95,0,.8],.2,.17,.4,8,3);b.flat('dark',[]);
 // lettering, joins, closed doors, air brake, six gun ports
 for(const s of [-1,1]){lay(b,'black',text('AVA',.52),onBody(B,X,2.35,1.12,s),.012,.18);for(let i=0;i<2;i++)lay(b,'black',disc(.045,8),onBody(B,X,.75+i*.0,.62+i*.28,s),.012,.1);
  lay(b,'line',[...stroke([[-.2,-.13],[.2,-.13],[.2,.13],[-.2,.13],[-.2,-.13]],.025)],onBody(B,X,4.0,1.7,s),.01,.2);lay(b,'black',rect(-.3,-.05,.3,.05),onBody(B,X,6.6,1.15,s),.01,.2)}
 for(const d of [1.6,3.9,7.2])hoop(b,B,d,.022,24,.007);
 const un=(d,a)=>at(d,PI+a);line(b,[[1,-.35],[2.5,-.35],[2.5,.35],[1,.35],[1,-.35]],.028,un,.01,.3,'line',[.3,1]);line(b,[[1,0],[2.5,0]],.022,un,.01,.3,'line',[.3,1]);line(b,[[2.8,-.5],[4.3,-.5],[4.3,.5],[2.8,.5],[2.8,-.5]],.028,un,.01,.3,'line',[.3,1]);
 // wings, tip tanks, bombs
 const dih=Math.tan(5*PI/180),wz=y=>-.2+y*dih,LE=y=>X-4.35-y*.09,ch=y=>lerp(2.75,1.6,y/5.4),right=[.5,1.6,3,4.4,5.4].map(y=>({o:[LE(y),y,wz(y)],c:ch(y),t:.12}));
 for(const s of [-1,1]){const p=parts[s>0?'wing_right':'wing_left'],w=s>0?right:mirrorY(right);foil(p,w,unit([0,-s*dih,1]),()=>'metal');const up=foilAt(right,unit([0,-dih,1]),1),A=top=>(x,y)=>{const q=up(x,Math.abs(y),top);return{p:[q.p[0],s*q.p[1],q.p[2]],n:[q.n[0],s*q.n[1],q.n[2]]}},TE=(y,f)=>LE(y)-ch(y)*f;
  for(const top of [true,false]){const m=A(top);for(const [a,z] of [[.95,2.75],[2.85,5]]){line(p,[[TE(a,.76),s*a],[TE(z,.76),s*z]],.03,m,.008,.5,'line',[1,.2]);for(const y of [a,z])line(p,[[TE(y,.76),s*y],[TE(y,.98),s*y]],.03,m,.008,.5,'line',[1,.2])}
   const cy=3.35,cx=TE(cy,.4);roundel(p,.44,(u,v)=>m(cx+v,s*cy+(top?u:-u)),.36,.012,.008);
   // closed main wheel door
   if(!top)line(p,[[TE(1.05,.3),s*1.05],[TE(2.3,.3),s*2.3],[TE(2.3,.68),s*2.3],[TE(1.05,.68),s*1.05],[TE(1.05,.3),s*1.05]],.028,m,.009,.3)}
  const K=round(X-3.7,[[0,0,.01,.01,.01],[.08,0,.12,.12,.12],[.35,0,.25,.25,.25],[.8,0,.36,.36,.36],[1.5,0,.42,.42,.42],[2.3,0,.42,.42,.42],[3.2,0,.31,.31,.31],[3.9,0,.13,.13,.13],[4.2,0,.01,.01,.01]],s*5.62,wz(5.62));
  skin(p,K,[0,.08,.35,.8,1.5,2.3,3.2,3.9,4.2],16,(d,a)=>d<.8||d>3.2?'red':Math.abs(Math.cos(a))<.3?'red':'metal',{a0:PI/16});
  foil(p,[[.12,.95,0],[.5,.6,.22],[.62,.3,.4]].map(([y,c,k])=>({o:[X-6.9-k,s*(5.62+y),wz(5.62)],c,t:.08})),[0,0,1],()=>'red',{under:1});
  const by=1.75,bz=wz(by)-.62,G=round(X-4.75,[[0,0,.01,.01,.01],[.15,0,.13,.13,.13],[.5,0,.21,.21,.21],[1.2,0,.21,.21,.21],[1.8,0,.09,.09,.09],[1.9,0,.05,.05,.05]],s*by,bz);skin(p,G,[0,.15,.5,.56,.64,1.2,1.8,1.9],12,d=>d>.56&&d<.64?'yellow':'olive');cap(p,'dark',G,1.9,12,-1);
  for(const a of [PI/4,3*PI/4,5*PI/4,7*PI/4]){const u=[0,Math.sin(a),Math.cos(a)],n=[0,u[2],-u[1]],c=[X-6.2,s*by,bz],q=[c,add(c,[-.45,0,0]),add(add(c,[-.45,0,0]),u,.26),add(add(c,[-.18,0,0]),u,.26)];for(const k of [1,-1])p.flat('olive',[[...[q[0],q[1],q[2]].map(v=>add(v,n,k*.008)),n.map(v=>v*k)],[...[q[0],q[2],q[3]].map(v=>add(v,n,k*.008)),n.map(v=>v*k)]])}
  foil(p,[{o:[X-5.1,s*by,bz+.1],c:.8,t:.1},{o:[X-5.0,s*by,wz(by)],c:1,t:.1}],[0,1,0],()=>'line',{under:1})}
 // tail
 const f=[[.4,8.35,2.75,.07],[.75,8.75,2.3,.09],[1.4,9.25,1.72,.09],[2.05,9.72,1.2,.085],[2.35,10.02,.8,.075],[2.5,10.35,.3,.05]].map(([z,d,c,k])=>({o:[X-d,0,z],c,t:k}));foil(t,f,[0,1,0],()=>'red',{under:1});const fm=foilAt(f,[0,1,0],2,1);
 for(const s of [-1,1]){lay(t,'black',text('AVA',.36),(u,v)=>fm(X-10.0+s*u,1.42+v,s>0),.012,.2);line(t,[[X-10.55,.8],[X-10.55,2.2]],.03,(x,z)=>fm(x,z,s>0),.01,.3);
  foil(t,[[.05,1.35,0],[1.2,1.05,.2],[2,.82,.34],[2.22,.45,.55]].map(([y,c,k])=>({o:[X-9.55-k,s*y,.78],c,t:.09})),[0,0,1],()=>'red',{under:1})}
 return parts};

// =================================================================== write
const colours={metal:[.63,.64,.65],line:[.36,.37,.39],dark:[.13,.12,.13],black:[.05,.05,.06],glass:[.17,.24,.34],red:[.50,.09,.09],navy:[.08,.10,.22],white:[.93,.93,.9],blue:[.10,.13,.42],yellow:[.95,.74,.08],olive:[.27,.32,.2]};
const B=bomber(),J=jet(),out={};const fmt=a=>a.map(v=>v===0?0:v).join(',');
const write=(name,parts,head,meta)=>{let s=head,tot={};const used=new Set();s+=`return {\n${meta}\n`;let body='';const js={};let lo=[1e9,1e9,1e9],hi=[-1e9,-1e9,-1e9];
 for(const n in parts){body+=`${n} = {\n`;js[n]={};tot[n]=0;for(const k in parts[n].s){const o=parts[n].s[k];if(!o.tri.length)continue;used.add(k);tot[n]+=o.tri.length/3;js[n][k]={pos:o.pos,nor:o.nor,tri:o.tri};body+=`${k} = { pos = {${fmt(o.pos)}},\nnor = {${fmt(o.nor)}},\ntri = {${o.tri}} },\n`;if(n!=='propeller')for(let i=0;i<o.pos.length;i++){lo[i%3]=Math.min(lo[i%3],o.pos[i]);hi[i%3]=Math.max(hi[i%3],o.pos[i])}}body+='},\n'}
 s+=`size = { X = ${(hi[0]-lo[0]).toFixed(0)}, Y = ${(hi[1]-lo[1]).toFixed(0)}, Z = ${(hi[2]-lo[2]).toFixed(0)} }, -- without the propellers\nlow = { X = ${lo[0].toFixed(0)}, Y = ${lo[1].toFixed(0)}, Z = ${lo[2].toFixed(0)} },\ncolours = { ${[...used].map(k=>`${k} = {${colours[k]}}`).join(', ')} },\nparts = {\n${body}},\n}\n`;
 fs.writeFileSync(`${OUT}/model_${name}.lua`,s);out[name]=js;const all=[...Object.entries(tot)].reduce((q,[k,v])=>q+v*(k==='propeller'?4:1),0);console.log(name,tot,'on screen',all,'KB',s.length>>10,'box',lo,hi)};
const common=`-- Centimetres, game axes: X to the nose, Y right, Z up. Origin in the fuselage's middle, over the wing.
-- parts[name][paint] = { pos, nor, tri }, the same lists as model_dragon.lua (state.modelParts draws them).
-- body, wing_left, wing_right and tail share one origin: put all four at the plane's spot with its turn.
-- Each is closed at its cut, so they can fly apart when the plane is shot down.
-- "colours" are the paint, 0..1 sRGB.
`;
write('bomber',B,`-- Our own four-engined bomber with no landing gear (light version). Not from either game.\n${common}-- propeller: one part, drawn four times. Its middle is the origin and it turns about X (Roll going up);\n-- put one at each spot in "hubs".\n`,`hubs = { ${hubs.map(h=>`{ X = ${(h[0]*100).toFixed(1)}, Y = ${(h[1]*100).toFixed(1)}, Z = ${(h[2]*100).toFixed(1)} }`).join(', ')} },`);
write('jet',J,`-- Our own jet fighter with no landing gear (light version). Not from either game.\n${common}`,'');
fs.writeFileSync(`${OUT}/planes-data.js`,'window.PLANES='+JSON.stringify({models:out,hubs:hubs.map(h=>h.map(v=>+(v*100).toFixed(1))),colours})+';\n');

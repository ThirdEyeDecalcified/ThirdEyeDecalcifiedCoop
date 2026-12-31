// The cows' own saucer and its mech bull. node cow.cjs <model_helicopter.lua> <outdir>. Metres here, X forward, Y right, Z up.
const {add,sub,mul,lerp,unit,cross,dot,len,PI,RAD,range,Part,turned,tube,circle,ball,box,tilt,plate,write}=require('./shapes.cjs');
const make=l=>Object.fromEntries(l.map(n=>[n,new Part()]));
const HEAD=['parts[name][paint] = { pos, nor, tri }, the same lists as model_jet.lua (state.modelParts draws them).'];
// the cow pattern: above zero is black. cow_cars.py holds the same sum, so the painted picture and the plain model agree
const spots=(p,k=1,o=0)=>{const x=p[0]*k+o,y=p[1]*k+o*1.7,z=p[2]*k-o;return Math.sin(1.05*x+1.3*Math.sin(.9*y+.4))+Math.sin(1.15*y+1.2*Math.sin(.8*x+z+1.7))+.6*Math.sin(1.7*z+.9*x-.6*y)-.62};
const cowhide=(k,o,a='hide',b='patch')=>c=>spots(c,k,o)>0?b:a;
// a smooth skin over a grid of points; P[i][j], j runs round. mid(i) is the inside, to know which way is out
const skin=(part,pick,P,o={})=>{const m=P.length-1,n=P[0].length,C=P.map(r=>mul(r.reduce((a,b)=>add(a,b),[0,0,0]),1/n)),J=j=>(j+n)%n;
 const N=P.map((r,i)=>r.map((p,j)=>{const a=sub(r[J(j+1)],r[J(j-1)]),b=sub(P[Math.min(m,i+1)][j],P[Math.max(0,i-1)][j]);let q=cross(a,b);q=len(q)<1e-9?sub(P[i][j],C[i]):q;q=unit(q);return dot(q,sub(p,C[i]))<0&&len(sub(p,C[i]))>1e-4?mul(q,-1):q}));
 for(let i=0;i<m;i++)for(let j=0;j<n;j++){const q=[P[i][j],P[i][J(j+1)],P[i+1][J(j+1)],P[i+1][j]],c=mul(q.reduce((a,b)=>add(a,b)),.25);part.add(typeof pick==='string'?pick:pick(c,i,j),q,[N[i][j],N[i][J(j+1)],N[i+1][J(j+1)],N[i+1][j]],[0,1,2,0,2,3])}
 if(!o.open)for(const [i,k] of [[0,1],[m,m-1]]){const d=unit(sub(C[i],C[k]));for(let j=0;j<n;j++)part.flat(o.cap||(typeof pick==='string'?pick:pick(C[i],i,j)),[[C[i],P[i][j],P[i][J(j+1)],d]])}};
// a body along X: rows [x, half width, half height, z, y=0, squareness 2..4]
const body=(part,pick,rows,S=20,o={})=>{const fine=[];const at=(k,t)=>{const a=rows[Math.max(0,k-1)],b=rows[k],c=rows[k+1],d=rows[Math.min(rows.length-1,k+2)];return [0,1,2,3,4,5].map(i=>{const v=r=>r[i]??(i===5?2:0);const [p,q,r,s]=[a,b,c,d].map(v);return .5*(2*q+(r-p)*t+(2*p-5*q+4*r-s)*t*t+(3*q-p-3*r+s)*t*t*t)})},m=o.m||2;
 for(let k=0;k<rows.length-1;k++)for(let i=0;i<m;i++)fine.push(at(k,i/m));fine.push([0,1,2,3,4,5].map(i=>rows[rows.length-1][i]??(i===5?2:0)));
 skin(part,pick,fine.map(([x,w,h,z,y,e])=>[...Array(S)].map((_,s)=>{const a=s/S*2*PI,c=Math.cos(a),q=Math.sin(a),f=v=>Math.sign(v)*Math.abs(v)**(2/e);return[x,y+Math.max(.01,w)*f(c),z+Math.max(.01,h)*f(q)]})),o)};
// a tube whose cross-section is flattened: path, radii [across, along `flat`]
const leaf=(part,pick,path,W,T,up,S=10)=>skin(part,pick,path.map((p,i)=>{const d=unit(sub(path[Math.min(path.length-1,i+1)],path[Math.max(0,i-1)])),n=unit(sub(up,mul(d,dot(up,d)))),v=cross(d,n);return[...Array(S)].map((_,s)=>{const a=s/S*2*PI;return add(add(p,v,W[i]*Math.cos(a)),n,T[i]*Math.sin(a))})}));
const curve=(pts,n)=>range(0,pts.length-1.0001,n).map(u=>{const k=Math.floor(u),t=u-k,g=i=>pts[Math.max(0,Math.min(pts.length-1,i))],[a,b,c,d]=[g(k-1),g(k),g(k+1),g(k+2)];return[0,1,2].map(i=>.5*(2*b[i]+(c[i]-a[i])*t+(2*a[i]-5*b[i]+4*c[i]-d[i])*t*t+(3*b[i]-a[i]-3*c[i]+d[i])*t*t*t))});
const ring=(p,pick,prof,S,a0,a1)=>{const mk=(i,a)=>{const r=(prof[i][0]+prof[i+1][0])/2,z=(prof[i][1]+prof[i+1][1])/2;return pick(i,[r*Math.cos(a),r*Math.sin(a),z])};turned(p,mk,prof,S,{a0,a1});for(const [a,k] of [[a0,-1],[a1,1]]){const t=[-Math.sin(a)*k,Math.cos(a)*k,0],P=prof.slice(0,-1).map(([r,z])=>[r*Math.cos(a),r*Math.sin(a),z]),m=mul(P.reduce((q,v)=>add(q,v),[0,0,0]),1/P.length);p.flat('dark',P.map((q,i)=>[m,q,P[(i+1)%P.length],t]))}};
// ---------------------------------------------------------------- a big cow head: origin at the neck, looking along +X
const head=(p,jaw,o)=>{const H=o.hide,B=o.bull;
 body(p,H,[[-.9,1.15,1.1,.0],[-.2,1.4,1.35,.2],[.6,1.5,1.45,.38,0,2.3],[1.4,1.32,1.25,.25,0,2.4],[2.2,1.0,.92,.02,0,2.3],[2.9,.95,.72,-.1]],22);
 // the muzzle, swollen like a cushion, open below for the jaw
 body(p,B?'iron':'pink',[[2.75,.80,.62,-.08],[3.0,1.12,.80,-.1,0,2.3],[3.5,1.24,.84,-.12,0,2.4],[4.0,1.08,.70,-.12,0,2.3],[4.25,.6,.38,-.12]],22);
 for(const s of [-1,1]){
  ball(p,'black',[4.1,s*.52,.1],1,12,8,{k:[.2,.25,.19]});tube(p,B?'chrome':'pink',circle([4.17,s*.52,.12],.26,14,[-.25,.97,0],[-.3,0,.95]),.075,6,{closed:1});
  // eyes: big and glowing, a cow's flat pupil, a heavy lid
  const e=[1.72,s*1.03,.86],d=unit([.72,s*.66,.12]),u=unit(cross([0,0,1],d)),v=cross(d,u);ball(p,'glow_pink',e,.5,16,12);
  leaf(p,'black',[-.27,-.16,0,.16,.27].map(k=>add(add(e,d,.475-k*k*.5),u,k)),[.02,.10,.12,.10,.02],[.03,.05,.05,.05,.03],d,8);
  const lid=(paint,lift,down)=>{const P=[];for(let i=0;i<=5;i++){const a=lerp(down,2.0,i/5);P.push([...Array(9)].map((_,j)=>{const b=lerp(-1.5,1.5,j/8);return add(add(add(e,d,.56*Math.cos(a)*Math.cos(b)),u,.56*Math.sin(b)*(1-.0*a)),v,.56*Math.sin(a)*Math.cos(b)*s*0+.0)}))}};
  // brow: a slab over the eye, level and clever on the cow, slanting and cross on the bull
  leaf(p,B?'iron':c=>H(c),curve([[1.0,s*1.5,1.18+(B?.3:.12)],[1.75,s*1.42,1.34+(B?.12:.0)],[2.3,s*.95,1.18-(B?.22:.0)],[2.45,s*.45,1.0-(B?.22:.0)]],7),[.16,.27,.31,.32,.3,.25,.19,.1],[.1,.17,.2,.2,.19,.17,.13,.07],[.2,s*.2,1],9);
  // ears, with the pink inside
  const E=curve([[.35,s*1.25,.85],[.2,s*1.95,.98],[.1,s*2.7,.78],[.15,s*3.15,.4]],8),wd=[.22,.36,.48,.54,.52,.45,.34,.2,.05];leaf(p,H,E,wd,wd.map(v=>.12),[1,0,.25],10);leaf(p,B?'dark':'pink',E.slice(1,8).map(q=>add(q,[.10,0,-.02])),wd.slice(1,8).map(v=>v*.68),wd.slice(1,8).map(()=>.06),[1,0,.25],8);
  // horns
  const L=o.path?o.path.map(v=>[v[0],s*v[1],v[2]]):B?[[.3,s*1.05,1.35],[.25,s*1.95,1.65],[.7,s*2.75,1.75],[1.7,s*3.05,2.0],[2.65,s*2.75,2.6]]:[[.25,s*.72,1.45],[.15,s*1.35,1.85],[.2,s*1.85,2.5],[.35,s*1.75,3.2]],n=B?14:10,h=curve(L,n);
  tube(p,B?'horn':'horn',h,h.map((_,i)=>lerp(B?.42:.33,B?.06:.13,(i/n)**1.15)),12);tube(p,'chrome',[h[0],h[1],h[2]].map((q,i)=>q),[B?.5:.41,B?.5:.41,B?.44:.36],12);
  if(o.path);else if(!B){for(const i of [4,6,8]){const t=unit(sub(h[i+1],h[i-1])),a=unit(cross(t,[1,0,0])),b=cross(t,a);tube(p,'chrome',circle(h[i],lerp(.36,.22,(i-4)/4),14,a,b),.055,6,{closed:1})}ball(p,'glow_pink',add(h[n],[0,0,.14]),.25,12,8)}
  else for(const i of [5,7])tube(p,'dark',[lerp3(h[i],h[i+1],0),lerp3(h[i],h[i+1],.45)],lerp(.37,.3,(i-5)/2),12)}
 // forelock in thick carved locks
 if(!o.path)for(const [y,l,k] of [[-.34,.8,.9],[.34,.85,.9],[0,1.25,1.1],[-.62,.45,.7],[.62,.5,.7]])leaf(p,B?'dark':'lock',curve([[.15,y*.5,1.62],[.75,y*.8,2.0-.1*Math.abs(y)],[1.25+l*.2,y,1.72],[1.45+l*.55,y*1.15,1.28]],6),[.16,.24,.29,.29,.24,.16,.03].map(v=>v*k),[.12,.18,.2,.19,.16,.1,.02].map(v=>v*k),[.4,0,1],8);
 if(B){tube(p,'chrome',circle([4.3,0,-.5],.52,22,[.35,0,-.94],[0,1,0]),.095,8,{closed:1});
  // a white blaze and a riveted seam down the nose
  leaf(p,'chrome',curve([[1.75,0,1.47],[2.35,0,1.0],[2.9,0,.67]],6),[.05,.24,.3,.3,.26,.2,.08],[.02,.05,.06,.06,.06,.05,.02],[.5,0,1],8);for(const s of [-1,1])for(const q of [[2.15,.98,-.15],[2.2,.95,.25],[1.2,1.36,-.35],[.7,1.5,-.1]])ball(p,'chrome',[q[0],s*q[1],q[2]],.09,7,5)}
 // dark throat behind the jaw
 // jaw: origin at its hinge
 body(jaw,(c,i)=>B?'iron':c[0]>1.55?'pink':H(add(c,[1.1,0,-.75])),[[-.35,.7,.3,.0],[.3,.9,.38,-.02],[1.1,.84,.34,-.02],[1.9,.92,.33,.05,0,2.4],[2.45,.78,.28,.1],[2.7,.35,.14,.12]],18);
 body(jaw,'dark',[[.5,.6,.1,.3],[1.3,.62,.1,.32],[2.2,.6,.09,.36]],12);
 leaf(jaw,'pink',[[.9,0,.42],[1.5,0,.46],[2.05,0,.47],[2.3,0,.45]],[.3,.38,.36,.1],[.05,.08,.08,.03],[0,0,1],10);
 for(let k=-3;k<=3;k++)box(jaw,B?'chrome':'milk',[2.42-Math.abs(k)**2*.035,k*.175,.42],[.05,.075,.13])};
const lerp3=(a,b,t)=>add(mul(a,1-t),b,t);
// ---------------------------------------------------------------- a cow scientist, standing: feet at the origin, about 2.3 m to the top of the brain
const genius=(p,o)=>{const H=cowhide(3.4,o.n*2.3);
 for(const s of [-1,1]){tube(p,'hide',[[0,s*.17,.5],[0,s*.18,.12]],[.12,.1],8);tube(p,'hoof',[[.02,s*.18,.14],[.03,s*.18,0]],[.115,.14],8);
  // sleeves, hooves on the desk
  tube(p,'milk',[[.0,s*.34,1.16],[.16,s*.5,.94],[.42,s*.36,.93]],[.13,.13,.125],8);tube(p,'hide',[[.42,s*.36,.93],[.52,s*.34,.93]],.09,8);tube(p,'hoof',[[.52,s*.34,.93],[.64,s*.33,.92]],[.1,.115],8)}
 // the coat, open at the front over a pink belly
 skin(p,(c,i,j)=>'milk',[[.30,.40,.38],[.34,.40,.55],[.36,.42,.8],[.31,.38,1.05],[.2,.28,1.27],[.12,.16,1.36]].map(([a,b,z])=>[...Array(16)].map((_,s)=>{const t=s/16*2*PI;return[a*Math.cos(t),b*Math.sin(t),z]})));
 leaf(p,'pink',[[.30,0,.42],[.345,0,.62],[.365,0,.82],[.31,0,1.02],[.22,0,1.2]],[.05,.12,.14,.1,.04],[.03,.04,.04,.04,.03],[1,0,0],8);for(const z of [.5,.68])ball(p,'dark',[.36,.17,z],.028,6,4);
 // head
 body(p,H,[[-.22,.12,.15,1.52],[-.05,.25,.27,1.56],[.14,.25,.26,1.55],[.32,.18,.19,1.47],[.42,.16,.15,1.44]],14);body(p,'pink',[[.38,.14,.12,1.43],[.46,.22,.16,1.42],[.58,.21,.145,1.41],[.65,.1,.07,1.41]],14);
 for(const s of [-1,1]){ball(p,'black',[.645,s*.085,1.45],.035,6,4);leaf(p,H,[[.0,s*.2,1.62],[-.03,s*.38,1.62],[-.04,s*.52,1.53],[-.04,s*.58,1.47]],[.06,.1,.09,.02],[.03,.04,.03,.01],[1,0,.2],8);
  ball(p,'milk',[.235,s*.13,1.63],.088,10,7);ball(p,'black',[.305,s*.155,1.63],.04,7,5);
  // the brain: two swollen halves with folds
  const R=(a,e)=>{const f=1+.075*Math.sin(a*5+3*Math.sin(e*3.1+s))*Math.cos(e)**.5+.05*Math.sin(e*9+2*Math.cos(a*2));return add([-.07,s*.17,1.93],[.42*f*Math.cos(e)*Math.cos(a),.30*f*Math.cos(e)*Math.sin(a),.34*f*Math.sin(e)])};skin(p,'brain',range(-1.35,1.5,12).map(e=>range(0,2*PI,20).slice(0,-1).map(a=>R(a,e))));
  tube(p,'horn',[[-.03,s*.27,1.70],[-.03,s*.45,1.74],[.0,s*.53,1.87]],[.055,.045,.01],7)}
 if(o.specs){for(const s of [-1,1])tube(p,'chrome',circle([.335,s*.16,1.63],.125,16,[0,1,0],[-.15,0,1]),.018,5,{closed:1});tube(p,'chrome',[[.35,-.05,1.65],[.35,.05,1.65]],.016,5)}
 if(o.board){box(p,'black',[-.08,0,2.33],[.33,.33,.02]);tube(p,'black',[[-.08,0,2.2],[-.08,0,2.32]],.22,12);tube(p,'yellow',[[-.08,0,2.36],[.24,.22,2.37],[.27,.24,2.12]],.014,5);tube(p,'yellow',[[.27,.24,2.13],[.27,.24,2.0]],[.02,.04],6);tube(p,'brass',circle([.335,.16,1.63],.125,16,[0,1,0],[-.15,0,1]),.02,5,{closed:1})}
 if(o.radio){tube(p,'dark',range(-1.5,1.5,12).map(a=>[-.05,.52*Math.sin(a),1.88+.43*Math.cos(a)]),.035,6);for(const s of [-1,1])tube(p,'red',[[-.05,s*.45,1.88],[-.05,s*.56,1.88]],.12,12);tube(p,'chrome',[[-.05,.53,1.95],[-.05,.6,2.45]],.012,5);ball(p,'glow_pink',[-.05,.6,2.48],.05,8,6)}
 if(o.tie){for(const s of [-1,1])plate(p,'red',[[.24,0,1.27],[.23,s*.15,1.35],[.23,s*.15,1.19]],[1,0,0],.025)}else plate(p,'red',[[.29,-.05,1.29],[.29,.05,1.29],[.45,.075,.92],[.46,0,.82],[.45,-.075,.92]],[1,0,.5],.018)};
// ================================================================ THE SAUCER: origin in its middle, at rim height
{const p=make(['rim_front','rim_left','rim_right','body','head','jaw','bell','udder','leg','tail','pod','dome','cow_1','cow_2','cow_3','beam','puddle']);const H=cowhide(.8,0);
 const PR=[[2.95,-.9],[2.95,1.5],[3.15,1.72],[3.7,1.7],[5.0,1.42],[6.3,.98],[7.3,.5],[7.75,.22],[7.98,.16],[8.06,-.08],[7.98,-.32],[7.7,-.38],[7.0,-.72],[5.6,-1.15],[4.2,-1.4],[2.95,-1.45],[2.95,-.9]];
 for(const [n,d] of [['rim_front',-60],['rim_right',60],['rim_left',180]]){const q=p[n];ring(q,(i,c)=>i===0||i>14?'dark':i===7||i===8||i===9||i===10?'chrome':i>11?'pink':H(c),PR,18,d*RAD,(d+120)*RAD);
  // bulbs round the rim
  for(let a=d+7.5;a<d+120;a+=15){const c=[8.05*Math.cos(a*RAD),8.05*Math.sin(a*RAD),-.08];ball(q,'glow_pink',c,.17,10,7)}}
 // two milk churns for jets, lying on the back of the rim
 for(const s of [-1,1]){const q=p[s>0?'rim_right':'rim_left'],y=s*2.55,z=1.72,C=[[-3.4,.05],[-3.42,.7],[-3.6,.92],[-5.6,.92],[-6.1,.84],[-6.5,.55],[-6.95,.52],[-7.05,.74],[-7.25,.76],[-7.27,.62]];tube(q,'chrome',C.map(c=>[c[0],y,z]),C.map(c=>c[1]),22,{open:1});ball(q,'glow_pink',[-7.1,y,z],1,18,8,{k:[.2,.62,.62]});
  for(const x of [-3.95,-5.35])tube(q,'dark',circle([x,y,z],.935,22,[0,1,0],[0,0,1]),.055,6,{closed:1});for(const u of [-1,1])tube(q,'chrome',[[-6.0,y+u*.82,z],[-6.35,y+u*1.12,z],[-6.85,y+u*1.0,z],[-7.1,y+u*.72,z]],.06,6);
  box(q,'dark',[-4.65,y,.98],[1.0,.3,.3])}
 {const b=p.body;turned(b,i=>i===0?'dark':i<3?'chrome':i<5?'pink':'pink',[[0,1.3],[2.85,1.3],[2.88,1.28],[2.88,-1.35],[2.5,-1.75],[1.6,-1.9],[0,-1.92]],32)}
 head(p.head,p.jaw,{hide:cowhide(.95,2.2)});
 {const h=p.head; // collar
  tube(h,'red',circle([-.35,0,.12],1.36,28,[0,1,0],[.12,0,1]),.17,8,{closed:1});for(let k=0;k<14;k++){const a=k/14*2*PI;ball(h,'brass',[-.35+.12*1.42*Math.sin(a),1.5*Math.cos(a),.12+1.5*Math.sin(a)],.09,7,5)}
  // the ear tag
  plate(h,'yellow',[[.42,2.05,.62],[.42,2.7,.52],[.42,2.62,-.18],[.42,1.97,-.08]],[1,0,0],.03);ball(h,'dark',[.45,2.38,.45],.06,7,5)}
 {const b=p.bell,sq=(z,w,d,o=0)=>[...Array(16)].map((_,s)=>{const a=(s+.5)/16*2*PI,f=v=>Math.sign(v)*Math.abs(v)**.6;return[d*f(Math.cos(a)),w*f(Math.sin(a)),z]});
  skin(b,'brass',[sq(-.12,.3,.2),sq(-.2,.42,.3),sq(-.8,.6,.46),sq(-1.35,.76,.6),sq(-1.42,.82,.66),sq(-1.5,.82,.66)]);tube(b,'dark',circle([0,0,0],.17,12,[0,1,0],[0,0,1]),.055,6,{closed:1});ball(b,'black',[0,0,-1.52],1,14,6,{k:[.58,.74,.02]});tube(b,'chrome',[[0,0,-1.3],[0,0,-1.68]],.06,6);ball(b,'chrome',[0,0,-1.75],.2,10,8)}
 {const u=p.udder;turned(u,i=>i<2?'chrome':'dark',[[0,.12],[2.5,.12],[2.55,-.12],[2.2,-.14]],28);ball(u,'pink',[0,0,-.1],1,26,9,{half:1,down:1,k:[2.2,2.2,1.35]});
  for(const a of [45,135,225,315]){const c=[1.18*Math.cos(a*RAD),1.18*Math.sin(a*RAD)];turned(u,i=>i<3?'pink':i<6?'chrome':'dark',[[.05,-2.62],[.0,-2.6]].slice(2).concat([[.66,-.9],[.42,-1.32],[.34,-1.6],[.33,-1.98],[.4,-2.0],[.4,-2.2],[.27,-2.3],[.2,-2.3],[.17,-2.1]]),16,{c:[...c,0]})}}
 {const l=p.leg;skin(l,(c)=>cowhide(1.1,5)(c),[[.62,.62,.3],[.72,.66,-.1],[.62,.56,-.65],[.45,.42,-1.15],[.4,.38,-1.5]].map(([a,b,z])=>[...Array(16)].map((_,s)=>[a*Math.cos(s/16*2*PI),b*Math.sin(s/16*2*PI),z])));tube(l,'chrome',[[0,0,-1.42],[0,0,-1.6]],.5,16);for(const s of [-1,1])skin(l,'hoof',[[.4,.2,-1.58],[.5,.24,-1.8],[.58,.27,-2.1]].map(([a,b,z])=>[...Array(12)].map((_,k)=>[.06+a*Math.cos(k/12*2*PI),s*.27+b*Math.sin(k/12*2*PI),z])));ball(l,'glow_pink',[.05,0,-2.1],1,12,4,{k:[.34,.3,.07]})}
 {const t=p.tail,c=curve([[.4,0,-.1],[-.5,0,.25],[-1.3,0,1.2],[-1.35,.1,2.3],[-2.0,.2,3.0]],14);tube(t,'hide',c,c.map((_,i)=>lerp(.34,.15,i/14)),10);const e=c[14];for(let k=0;k<6;k++){const a=k/6*2*PI,d=[0,Math.cos(a)*.42,Math.sin(a)*.42];leaf(t,'lock',[add(e,[.1,0,-.05]),add(e,add([-.4,.05,.3],d)),add(e,add([-1.0,.1,.55],mul(d,1.15))),add(e,[-1.75,.16,.62])],[.14,.33,.3,.03],[.12,.24,.22,.03],add(d,[.01,.02,.03]),8)}}
 // ---- the pod: its own floor, desk, jets and dome, so it can leave the saucer and sit on the bull. Origin under its floor
 {const q=p.pod;turned(q,i=>i<1?'grass':i===1||i===2?'chrome':i===3?'red':i<6?'chrome':'dark',[[0,.36],[2.5,.36],[2.56,.62],[2.82,.6],[2.92,.38],[2.86,.12],[2.6,.02],[0,.0]],36);for(let k=0;k<18;k++){const a=k/18*2*PI;ball(q,'dark',[2.9*Math.cos(a),2.9*Math.sin(a),.4],.075,6,4)}
  // the desk
  for(let k=-4;k<4;k++){const a=[k*.21,(k+1)*.21],R=[[1.42,.36],[1.42,1.2],[1.5,1.24],[2.0,1.42],[2.1,1.38],[2.1,.36]];for(let i=0;i<5;i++){const P=a.map(x=>[R[i],R[i+1]].map(([r,z])=>[r*Math.cos(x),r*Math.sin(x),z])),n=unit([-(R[i+1][1]-R[i][1]),R[i+1][0]-R[i][0]]),N=x=>[n[0]*Math.cos(x),n[0]*Math.sin(x),n[1]];q.add(i===2?'dark':'metal',[P[0][0],P[1][0],P[1][1],P[0][1]],[N(a[0]),N(a[1]),N(a[1]),N(a[0])],[0,1,2,0,2,3])}}
  for(const s of [-1,1])q.flat('metal',[[1.42,.36],[1.42,1.2],[2.0,1.42],[2.1,1.38],[2.1,.36]].map((v,i,A)=>{const g=v=>[v[0]*Math.cos(.84),s*v[0]*Math.sin(.84),v[1]],w=A[(i+1)%5];return[g([1.75,.8]),g(v),g(w),[-Math.sin(.84),s*Math.cos(.84),0]]}));
  for(let k=-6;k<=6;k++){const a=k*.12;for(const r of [1.6,1.84])if((k+(r>1.7))%2)ball(q,'glow_pink',[r*Math.cos(a),r*Math.sin(a),1.24+(r-1.5)*.36],.05,7,4);else if(r<1.7){const c=[r*Math.cos(a),r*Math.sin(a),1.26];tube(q,'chrome',[c,add(c,[-.05,0,.24])],.018,5);ball(q,'red',add(c,[-.05,0,.26]),.05,7,5)}}
  // daisies in the grass
  for(const [x,y] of [[-1.9,.5],[-1.5,-1.2],[-.6,2.1],[.9,1.9],[-.9,-2.0],[1.0,-1.8],[-2.1,-.4]]){tube(q,'grass',[[x,y,.34],[x+.03,y,.56]],.015,4);ball(q,'yellow',[x+.03,y,.6],.045,6,4);for(let k=0;k<5;k++){const a=k/5*2*PI;ball(q,'milk',[x+.03+.075*Math.cos(a),y+.075*Math.sin(a),.585],1,6,4,{k:[.05,.05,.02]})}}
  for(const a of [30,90,150,210,270,330])tube(q,'glow_pink',[[1.9*Math.cos(a*RAD),1.9*Math.sin(a*RAD),.05],[1.9*Math.cos(a*RAD),1.9*Math.sin(a*RAD),-.03]],.28,12);
  // the aerial on top rides on a chrome cap over the glass
  turned(q,'chrome',[[0,3.72],[.2,3.7],[.42,3.58],[.4,3.52]],16);tube(q,'chrome',[[0,0,3.65],[0,0,4.6]],[.06,.03],8);tube(q,'chrome',circle([0,0,4.25],.42,22,[1,0,0],[0,1,0]),.035,6,{closed:1});tube(q,'chrome',[[-.42,0,4.25],[.42,0,4.25]],.025,5);tube(q,'chrome',[[0,-.42,4.25],[0,.42,4.25]],.025,5);ball(q,'glow_pink',[0,0,4.68],.15,10,8)}
 turned(p.dome,'glass',range(0,1.42,11).map(a=>[2.62*Math.cos(a),.5+3.12*Math.sin(a)]).reverse(),32);
 genius(p.cow_1,{n:1,specs:1});genius(p.cow_2,{n:2,board:1,tie:1});genius(p.cow_3,{n:3,radio:1});
 // the beam: a cone 1 m tall and 1 m wide at its foot; and a splash of milk 1 m round
 tube(p.beam,'glow_pink',[[0,0,0],[0,0,-1]],[.32,1],24,{open:1});
 {const R=a=>.72+.16*Math.sin(a*5)+.12*Math.sin(a*3+1);const P=[0,.6,.9,1].map((k,i)=>range(0,2*PI,28).slice(0,-1).map(a=>[k*R(a)*Math.cos(a)+(i?0:.001*Math.cos(a)),k*R(a)*Math.sin(a)+(i?0:.001*Math.sin(a)),[.05,.05,.035,0][i]]));skin(p.puddle,'milk',P,{open:1})}
 const S={head:[7.0,0,.85],jaw:[1.1,0,-.78],bell:[.05,0,-1.36],udder:[0,0,-1.9],nozzles:[45,135,225,315].map(a=>[1.18*Math.cos(a*RAD),1.18*Math.sin(a*RAD),-2.35]),legs:[38,142,218,322].map(a=>[5.3*Math.cos(a*RAD),5.3*Math.sin(a*RAD),-1.0]),tail:[-7.7,0,.2],pod:[0,0,1.3],cows:[[.72,0,.36],[-.12,1.35,.36],[-.12,-1.35,.36]],horns:[[.35,1.75,3.34],[.35,-1.75,3.34]],jets:[[-7.2,2.55,1.72],[-7.2,-2.55,1.72]],eyes:[[2.1,1.38,.9],[2.1,-1.38,.9]]};
 const cw=(i)=>add(S.pod,S.cows[i]);
 write('moothership',['The cows\' own saucer, the final boss (first half of the fight). Not from either game.','Centimetres, X forward, Y right, Z up. Origin in the middle, at rim height; the teats reach about 4.2 m below it.',...HEAD,'rim_front, rim_left, rim_right, body: no offset. head at spots.head; jaw at spots.jaw and bell at spots.bell, both counted from the head. udder at spots.udder, turns about Z; spots.nozzles are counted from it.','leg at the four spots.legs. tail at spots.tail. pod at spots.pod; dome shares the pod\'s offset; cow_1..3 at spots.cows, counted from the pod (feet, facing +X): leave them out if the game\'s own cows are used.','beam: 1 m tall and pointing down, stretch it. puddle: spilled milk about 1 m round. spots.horns and eyes count from the head.'],p,S,{loose:['beam','puddle'],times:{leg:4},hung:{head:S.head,jaw:add(S.head,S.jaw),bell:add(S.head,S.bell),udder:S.udder,leg:S.legs[0],tail:S.tail,pod:S.pod,dome:S.pod,cow_1:cw(0),cow_2:cw(1),cow_3:cw(2)}})}
// ================================================================ THE BULL: origin on the ground, under its middle
{const p=make(['chest','rump','head','jaw','thigh_front','thigh_back','shin','tail','crate','bottle','cap']);const H=cowhide(.62,7.4,'iron','hide'),L=cowhide(.9,3.1,'iron','hide');
 body(p.chest,c=>H(c),[[-.05,2.15,1.75,4.5,0,2.5],[.9,2.35,2.0,4.6,0,2.5],[1.9,2.5,2.3,4.85,0,2.4],[2.8,2.3,2.2,4.85,0,2.3],[3.6,1.75,1.7,4.65],[4.1,1.35,1.35,4.55]],28,{cap:'dark'});
 body(p.rump,c=>H(c),[[-4.9,.7,.8,4.75],[-4.6,1.4,1.35,4.65],[-3.8,2.0,1.75,4.5,0,2.3],[-2.6,2.1,1.72,4.45,0,2.5],[-1.4,2.05,1.68,4.45,0,2.5],[-.25,2.1,1.7,4.48,0,2.5]],28,{cap:'dark'});
 const hoop=(q,x,w,h,z,r,pt='chrome',e=2.5)=>tube(q,pt,[...Array(30)].map((_,s)=>{const a=s/30*2*PI,f=v=>Math.sign(v)*Math.abs(v)**(2/e);return[x,w*f(Math.cos(a)),z+h*f(Math.sin(a))]}),r,6,{closed:1});
 for(const [x,w,h] of [[-.2,2.02,1.62],[-.08,2.02,1.62]])hoop(p.rump,x,w,h,4.48,.12,'dark');hoop(p.rump,-.42,2.14,1.74,4.48,.09);hoop(p.chest,.12,2.2,1.8,4.5,.09);hoop(p.chest,3.72,1.7,1.66,4.62,.13,'chrome',2.1);hoop(p.rump,-3.55,2.1,1.82,4.47,.08);
 // the saddle: a red blanket and a cradle for the pod
 {const r=p.rump,P=[];for(let i=0;i<=6;i++){const x=lerp(-3.4,-.45,i/6);P.push(range(-1.25,1.25,14).map(a=>[x,2.18*Math.sign(Math.sin(a))*Math.abs(Math.sin(a))**.8,4.47+1.82*Math.abs(Math.cos(a))**.8]))}
  for(const k of [0,1])for(let i=0;i<6;i++)for(let j=0;j<14;j++){const q=[P[i][j],P[i][j+1],P[i+1][j+1],P[i+1][j]],n=unit(cross(sub(q[1],q[0]),sub(q[3],q[0]))),m=dot(n,[0,q[0][1],q[0][2]-4.4])<0?mul(n,-1):n;const edge=j===0||j===13||i===0||i===5;if(k===0)r.add(edge?'yellow':'blanket',q.map(v=>add(v,m,.05)),[m,m,m,m],[0,1,2,0,2,3])}
  turned(r,i=>i===1?'dark':'chrome',[[1.6,6.05],[2.05,6.3],[2.35,6.62],[2.6,6.62],[2.45,6.2],[1.9,5.85]].slice().reverse().map(v=>v),30,{c:[-1.9,0,0]});for(const a of [20,90,160,200,270,340]){const c=[-1.9+2.35*Math.cos(a*RAD),2.35*Math.sin(a*RAD)];tube(r,'chrome',[[c[0],c[1],6.45],[lerp(c[0],-1.9,.12),c[1]*.8,5.1]],.13,8)}}
 // rivets in rows
 for(const [q,x,w,h,z] of [[p.chest,.5,2.29,1.94,4.55],[p.rump,-.85,2.12,1.75,4.46],[p.rump,-3.95,1.98,1.76,4.52],[p.chest,3.3,2.03,1.98,4.75]])for(let k=0;k<18;k++){const a=k/18*2*PI,f=v=>Math.sign(v)*Math.abs(v)**.8;ball(q,'chrome',[x,w*f(Math.cos(a)),z+h*f(Math.sin(a))],.085,6,4)}
 // shoulder and hip caps, exhaust stacks, the methane pipe
 for(const s of [-1,1]){for(const [q,c] of [[p.chest,[2.1,s*2.42,4.35]],[p.rump,[-3.5,s*2.0,4.3]]]){tube(q,i=>i===1?'yellow':'dark',[add(c,[0,-s*.35,0]),add(c,[0,s*.1,0]),add(c,[0,s*.22,0]),add(c,[0,s*.3,0])],[.95,.95,.72,.3],20)}
  const e=[[3.0,s*1.15,6.4],[2.75,s*1.35,7.5],[2.35,s*1.5,8.2]];tube(p.chest,'chrome',curve(e,6),.2,12);tube(p.chest,'dark',[[2.42,s*1.48,8.1],[2.22,s*1.55,8.42]],[.26,.3],12);}
 tube(p.rump,i=>i===2?'dark':'chrome',[[-4.4,0,4.1],[-5.0,0,4.05],[-5.45,0,4.1],[-5.75,0,4.12]],[.55,.5,.5,.72],18,{open:1});ball(p.rump,'glow_pink',[-5.62,0,4.12],1,16,8,{k:[.18,.68,.68]});
 head(p.head,p.jaw,{bull:1,hide:cowhide(.8,4.6,'iron','hide')});
 // legs: thighs hang from the hips, the shin (with its hoof) from the knee
 const thigh=(q,k,len,lean)=>{const o=5+k;skin(q,c=>L(add(c,[o,0,0])),[[.92*k,.62,.55],[1.0*k,.7,.1],[.86*k,.62,-.6],[.62,.5,-1.25],[.5,.44,-len+.1]].map(([a,b,z])=>[...Array(18)].map((_,s)=>[a*Math.cos(s/18*2*PI)+lean*(z<0?z/-len:0),b*Math.sin(s/18*2*PI),z])));tube(q,'yellow',[[lean,-.5,-len],[lean,.5,-len]],.42,16);for(const s of [-1,1]){tube(q,'dark',[[lean,s*.5,-len],[lean,s*.6,-len]],[.3,.22],12)}tube(q,'chrome',[[lean*.3-.55,0,-.7],[lean-.46,0,-len+.2]],.12,8)};
 thigh(p.thigh_front,1,1.9,.12);thigh(p.thigh_back,1.18,1.85,-.35);
 {const q=p.shin;skin(q,c=>L(add(c,[2,1,0])),[[.4,.38,-.1],[.44,.42,-.45],[.36,.35,-1.0],[.38,.37,-1.35]].map(([a,b,z])=>[...Array(16)].map((_,s)=>[a*Math.cos(s/16*2*PI),b*Math.sin(s/16*2*PI),z])));for(const s of [-1,1])tube(q,'chrome',[[-.42,s*.2,-.2],[-.42,s*.2,-1.3]],.075,7);tube(q,'chrome',[[0,0,-1.3],[0,0,-1.52]],.52,18);for(const s of [-1,1])skin(q,'hoof',[[.5,.25,-1.5],[.62,.3,-1.8],[.76,.35,-2.3]].map(([a,b,z])=>[...Array(14)].map((_,k)=>[.12+a*Math.cos(k/14*2*PI)*(Math.cos(k/14*2*PI)<0?.8:1),s*.33+b*Math.sin(k/14*2*PI),z])))}
 {const t=p.tail,c=curve([[.3,0,0],[-.45,0,.3],[-1.05,.1,-.3],[-1.2,.25,-1.4],[-1.5,.4,-2.2]],14);for(let i=0;i<14;i++)tube(t,i%2?'dark':'iron',[c[i],c[i+1]],lerp(.26,.12,i/14)*(i%2?.72:1),10);const e=c[14];for(let k=0;k<6;k++){const a=k/6*2*PI,d=[Math.cos(a)*.34,Math.sin(a)*.34,0];leaf(t,'hide',[add(e,[0,0,.1]),add(e,add([-.1,.05,-.45],d)),add(e,add([-.15,.05,-.95],d)),add(e,[-.3,.1,-1.6])],[.12,.27,.24,.03],[.1,.2,.18,.03],add(d,[.01,.02,.03]),8)}}
 // the milk crate, six bottles, all pointing along +X. Origin at its back, middle
 {const q=p.crate,x0=-.1,x1=.85,w=.92,h=.6;for(const z of [-h,h])for(const y of [-w,w])box(q,'red',[(x0+x1)/2,y,z],[(x1-x0)/2,.06,.06]);for(const x of [x0,.38,x1]){for(const z of [-h,h])box(q,'red',[x,0,z],[.07,w+.06,.05]);for(const y of [-w,w])box(q,'red',[x,y,0],[.07,.05,h+.05])}box(q,'dark',[x0-.03,0,0],[.05,w,h]);box(q,'red',[.38,0,0],[.05,w,.035]);for(const y of [-.31,.31])box(q,'red',[.38,y,0],[.05,.035,h]);tube(q,'chrome',[[.2,0,-h],[.0,0,-h-.75]],.17,10)}
 {const q=p.bottle,P=[[0,.0],[0,.24],[.08,.285],[.85,.285],[1.08,.21],[1.24,.13],[1.4,.13],[1.44,.16],[1.49,.16]];tube(q,'milk',P.map(v=>[v[0],0,0]),P.map(v=>v[1]),14,{open:1});tube(q,'red',[[1.42,0,0],[1.52,0,0],[1.56,0,0]],[.165,.165,.1],14)}
 delete p.cap;
 const S={head:[4.15,0,4.75],jaw:[1.1,0,-.78],hips:[[2.1,2.05,4.2],[2.1,-2.05,4.2],[-3.5,1.7,4.15],[-3.5,-1.7,4.15]],knees:[[.12,0,-1.9],[-.35,0,-1.85]],tail:[-4.8,0,5.2],pod:[-1.9,0,6.55],crates:[[1.35,2.55,7.15],[1.35,-2.55,7.15]],bottles:[[0,-.61,.3],[0,0,.3],[0,.61,.3],[0,-.61,-.3],[0,0,-.3],[0,.61,-.3]],nostrils:[[4.25,.56,.12],[4.25,-.56,.12]],jet:[-5.8,0,4.12],stacks:[[2.2,1.55,8.45],[2.2,-1.55,8.45]],horns:[[2.65,2.75,2.6],[2.65,-2.75,2.6]]};
 write('mechabull',['The cows\' mech bull, the final boss (second half of the fight). Not from either game.','Centimetres, X forward, Y right, Z up. Origin on the ground, under its middle.',...HEAD,'chest, rump: no offset. head at spots.head, jaw at spots.jaw counted from the head. thigh_front at the first two spots.hips, thigh_back at the last two; shin at spots.knees counted from its thigh (first = front, second = back). tail at spots.tail.','crate at spots.crates, tipped nose up 35 degrees; bottle at the six spots.bottles counted from the crate. The pod, dome and cows come from model_moothership.lua and stand at spots.pod.','nostrils and horns count from the head.'],p,S,{loose:['bottle'],times:{shin:4,thigh_front:2,thigh_back:2,crate:2,bottle:12},hung:{head:S.head,jaw:add(S.head,S.jaw),thigh_front:S.hips[0],thigh_back:S.hips[2],shin:add(S.hips[0],S.knees[0]),tail:S.tail,crate:S.crates[0]}})}

// ================================================================ LADY LIBERMOO: origin on the ground, between her hooves. About as tall as Robo-Prez (9.6 m by the mod's own number)
{const p=make(['torso','skirt','leg','head','jaw','crown','dome','arm','fore_right','fore_left','torch','flame','tablet','pedestal']);
 const hue=(k,o)=>c=>spots(c,k,o)>0?'bronze':'copper',C=hue(1.1,.7),CL=hue(1.4,16.9),CH=hue(1.2,12.3);
 // copy a finished piece at another scale, with other paints; the cow spots are worked out again at the new size
 const scaled=(dst,src,s,paint,off=[0,0,0])=>{for(const k in src.s){const q=src.s[k],n=paint[k]||k,T=q.tri;for(let i=0;i<T.length;i+=3){const v=[0,1,2].map(j=>T[i+j]),P=v.map(j=>[0,1,2].map(a=>q.pos[3*j+a]/100*s[a]+off[a])),N=v.map(j=>unit([0,1,2].map(a=>q.nor[3*j+a]/s[a]))),m=mul(P.reduce((a,b)=>add(a,b)),1/3);dst.add(n==='copper'?CH(m):n,P,N,[0,1,2])}}};
 // ---- gown: torso and pleated skirt
 const TR=[[4.0,1.2,1.36],[4.5,1.1,1.28],[5.0,1.02,1.2],[5.5,1.14,1.42],[5.95,1.08,1.56],[6.25,.82,1.4],[6.5,.6,.85],[6.72,.5,.55]];
 const at=(z,a,g=0)=>{let i=0;while(i<TR.length-2&&z>TR[i+1][0])i++;const t=(z-TR[i][0])/(TR[i+1][0]-TR[i][0]),x=lerp(TR[i][1],TR[i+1][1],t)+g,y=lerp(TR[i][2],TR[i+1][2],t)+g;return[x*Math.cos(a),y*Math.sin(a),z]};
 skin(p.torso,C,range(4.0,6.72,14).map(z=>range(0,2*PI,32).slice(0,-1).map(a=>at(z,a))),{cap:'dark'});
 // the cloth: folds from her left shoulder across to the right hip, front and back
 for(let k=0;k<7;k++)for(const s of [1,-1]){const f=range(0,1,12).map(t=>{const z=lerp(6.42-k*.09,4.25+k*.17-(k>4?.0:0),t),y=lerp(-1.15+k*.10,1.15-k*.02,t),a=Math.asin(Math.max(-.97,Math.min(.97,y/at(z,PI/2)[1])));return at(z,s>0?a:PI-a,.02+.05*Math.sin(t*PI))});tube(p.torso,C,f,f.map((_,i)=>.045+.085*Math.sin((i/12)*PI*.86+.25)),7)}
 tube(p.torso,'gold',range(0,2*PI,32).slice(0,-1).map(a=>at(4.72,a,.03)),.085,7,{closed:1});
 // iron neck and shoulder joints, light in the seams, a little bell
 tube(p.torso,'iron',[[0,0,6.6],[.02,0,6.95]],.5,18);for(const z of [6.74,6.84])tube(p.torso,'dark',circle([0,0,z],.51,20),.05,6,{closed:1});for(const s of [-1,1]){tube(p.torso,'iron',[[0,s*1.25,5.95],[0,s*1.62,5.95]],.5,18);tube(p.torso,'glow_pink',[[0,s*1.60,5.95],[0,s*1.66,5.95]],.46,18)}
 {const b=[1.08,0,6.02];tube(p.torso,'gold',range(-1.25,1.25,14).map(a=>at(6.12+.38*Math.sin(Math.abs(a))**2,a,.09)),.06,6);turned(p.torso,'brass',[[.05,.2],[.14,.17],[.2,.0],[.3,-.24],[.32,-.3],[0,-.3]],14,{c:[1.2,0,5.86]});ball(p.torso,'dark',[1.2,0,5.52],.075,8,6)}
 const pleat=(t,a)=>{const n=16,f=(.02+.13*t)*(Math.abs(Math.sin(a*n/2+.5*Math.sin(t*3+a)))**.8*2-1);return[lerp(1.18,1.78,t**.8)+f,lerp(1.34,2.02,t**.8)+f]};
 skin(p.skirt,C,range(0,1,9).map(t=>range(0,2*PI,96).slice(0,-1).map(a=>{const [x,y]=pleat(t,a);return[x*Math.cos(a),y*Math.sin(a),lerp(4.32,1.0+.07*Math.sin(a*8),t)]})),{open:1});turned(p.skirt,'dark',[[1.6,1.12],[0,1.3]],24,{});tube(p.skirt,'dark',range(0,2*PI,96).slice(0,-1).map(a=>{const [x,y]=pleat(1,a);return[x*Math.cos(a)*.985,y*Math.sin(a)*.985,1.0+.07*Math.sin(a*8)]}),.035,4,{closed:1});
 // ---- a leg: iron under the gown, a copper hoof in a sandal, a broken chain. Origin at the hip
 {const q=p.leg;tube(q,'iron',[[0,0,.1],[0,0,-1.5],[0,0,-2.55]],[.42,.38,.34],14);tube(q,'chrome',[[-.3,0,-1.2],[-.3,0,-2.6]],.09,8);tube(q,'gold',[[0,0,-2.5],[0,0,-2.72]],.44,16);for(const s of [-1,1])skin(q,CL,[[.46,.25,-2.68],[.62,.31,-3.0],[.8,.37,-3.42]].map(([a,b,z])=>[...Array(14)].map((_,k)=>{const c=Math.cos(k/14*2*PI);return[.16+a*c*(c<0?.75:1),s*.34+b*Math.sin(k/14*2*PI),z]})));
  box(q,'gold',[.18,0,-3.51],[.86,.76,.09]);for(const x of [-.1,.45])tube(q,'gold',range(-1.35,1.35,8).map(a=>[x+.1*Math.cos(a),.70*Math.sin(a),-3.42+.62*Math.cos(a)]),.06,6);
  for(let i=0;i<5;i++){const c=[-.42-i*.24,.1*(i%2),-2.6-i*.17-(i>2?.12*(i-2):0)],f=i%2;tube(q,'iron',[...Array(10)].map((_,k)=>{const a=k/10*2*PI;return[c[0]+.17*Math.cos(a),c[1]+(f?.10*Math.sin(a):.02),c[2]+(f?.02:.10*Math.sin(a))]}),.042,5,{closed:1})}}
 // ---- head: the saucer's cow face in copper, shorter, without the horns' coils
 {const h=new Part(),j=new Part();head(h,j,{hide:()=>'copper',path:[[-.35,1.15,1.05],[-.55,1.95,1.25],[-.5,2.6,1.75],[-.2,2.75,2.45]]});const s=[.56,.74,.74],m={copper:'copper',pink:'copper',horn:'gold',chrome:'gold',milk:'gold'};scaled(p.head,h,s,m);scaled(p.jaw,j,s,m);
  // hair in carved waves behind the crown
  for(const y of [-1,1])for(let k=0;k<4;k++){const c=curve([[.55-k*.34,y*.55,1.12],[.3-k*.36,y*1.1,.85],[-.15-k*.24,y*1.16,.25],[-.62-k*.05,y*(.85-k*.16),-.35-k*.08]],8);tube(p.head,CH,c,c.map((_,i)=>.08+.13*Math.sin((i+1)/10*PI)),8)}}
 // ---- crown: a band with seven rays, grass inside, the glass over it
 {const q=p.crown;turned(q,i=>i<1?'grass':i<4?'gold':i<6?'copper':'gold',[[0,.2],[1.34,.2],[1.34,.52],[1.42,.58],[1.55,.55],[1.56,.42],[1.46,-.1],[1.52,-.2],[1.4,-.3],[1.0,-.34]],36);
  for(let k=-3;k<=3;k++){const a=k*.52,d=[Math.cos(a)*.88,Math.sin(a)*.88,.47],b=[1.5*Math.cos(a),1.5*Math.sin(a),.3],T=[-Math.sin(a),Math.cos(a),0],L=1.75-.10*Math.abs(k);leaf(q,'copper',range(0,1,4).map(t=>add(b,d,L*t)),[.24,.21,.16,.1,.02],[.12,.11,.09,.06,.02],T.map((v,i)=>cross(T,d)[i]),6);ball(q,'glow_pink',add(b,d,L+.02),.12,8,6)}
  for(let k=0;k<13;k++){const a=(k-6)*.26;box(q,'glow_pink',[1.505*Math.cos(a),1.505*Math.sin(a),.16],[.03,.10,.11],[[Math.cos(a),Math.sin(a),0],[-Math.sin(a),Math.cos(a),0],[0,0,1]])}
  for(const [x,y] of [[1.15,.3],[-.9,.6],[-.95,-.5],[1.1,-.45],[-.2,1.2]]){ball(q,'yellow',[x,y,.27],.05,6,4);for(let k=0;k<5;k++){const a=k/5*2*PI;ball(q,'milk',[x+.08*Math.cos(a),y+.08*Math.sin(a),.255],1,6,4,{k:[.055,.055,.02]})}}
  turned(p.dome,'glass',range(0,1,12).map(t=>{const a=t*PI/2*.985;return[1.42*Math.cos(a)**.6,.5+1.72*Math.sin(a)**.8]}).reverse(),32)}
 // ---- arms, hanging straight down from the shoulder (arm) and the elbow (fore_)
 {const q=p.arm;skin(q,CL,[[.3,.3,.42],[.52,.5,.25],[.56,.54,-.1],[.5,.48,-.6],[.42,.4,-1.0],[.46,.44,-1.12]].map(([a,b,z])=>[...Array(18)].map((_,s)=>{const f=1+.05*Math.sin(s/18*2*PI*6)*(z<0?1:0);return[a*f*Math.cos(s/18*2*PI),b*f*Math.sin(s/18*2*PI),z]})));tube(q,'iron',[[0,-.36,-1.4],[0,.36,-1.4]],.3,16);tube(q,'gold',[[0,-.42,-1.4],[0,.42,-1.4]],.15,12);tube(q,'iron',[[0,0,-1.05],[0,0,-1.4]],.24,12)}
 for(const n of ['fore_right','fore_left']){const q=p[n];tube(q,'iron',[[0,0,.0],[0,0,-.3]],.24,12);skin(q,CL,[[.3,.3,-.2],[.38,.36,-.4],[.33,.31,-.8],[.27,.26,-1.12]].map(([a,b,z])=>[...Array(16)].map((_,s)=>[a*Math.cos(s/16*2*PI),b*Math.sin(s/16*2*PI),z])));tube(q,'gold',[[0,0,-1.06],[0,0,-1.18]],.32,16);
  // a cloven hand, closed round what it holds
  for(const s of [-1,1])skin(q,CL,[[.24,.13,-1.15],[.3,.17,-1.35],[.34,.18,-1.6],[.26,.13,-1.78]].map(([a,b,z])=>[...Array(12)].map((_,k)=>[a*Math.cos(k/12*2*PI),s*.2+b*Math.sin(k/12*2*PI),z])))}
 // ---- the torch is an ice cream cone. Origin in the hand, pointing down (-Z) like the arm
 {const q=p.torch,f=p.flame;turned(q,i=>i<3?'waffle':i<7?'gold':'dark',[[.0,.55],[.12,.4],[.3,-.35],[.5,-1.05],[.72,-1.05],[.8,-1.12],[.8,-1.3],[.66,-1.36],[.6,-1.2],[0,-1.2]].map(v=>v),24);for(let k=0;k<8;k++){const a=k/8*2*PI;tube(q,'gold',[[.42*Math.cos(a),.42*Math.sin(a),-.82],[.7*Math.cos(a),.7*Math.sin(a),-1.08]],.045,5)}
  // the flame: a soft-serve twist
  const N=60,path=range(0,1,N).map(t=>{const a=t*2*PI*3.6,r=.46*(1-t)**.8;return[r*Math.cos(a),r*Math.sin(a),-1.3-1.5*t]});tube(f,'glow_pink',path,path.map((_,i)=>lerp(.33,.03,(i/N)**1.1)),10);turned(f,'glow_pink',[[.0,-2.5],[.35,-1.75],[.5,-1.2],[0,-1.2]].reverse(),14)}
 // ---- the tablet: face +X, up +Z, origin in its middle
 {const q=p.tablet;box(q,'copper',[0,0,0],[.15,.86,1.2]);for(const s of [-1,1]){box(q,'gold',[.06,s*.82,0],[.15,.07,1.23]);box(q,'gold',[.06,0,s*1.18],[.15,.87,.07])}box(q,'iron',[-.2,0,0],[.07,.5,.09]);for(const s of [-1,1])for(const u of [-1,1])ball(q,'chrome',[.2,s*.82,u*1.18],.06,7,5)}
 // ---- the pedestal she waits on: top at 1.7 m, not part of her
 {const q=p.pedestal;box(q,'granite',[0,0,.2],[2.75,2.75,.2]);box(q,'granite',[0,0,.52],[2.45,2.45,.14]);box(q,'granite',[0,0,1.02],[2.1,2.1,.4]);box(q,'granite',[0,0,1.56],[2.35,2.35,.14]);box(q,'gold',[2.12,0,1.02],[.05,1.55,.3])}
 const S={hips:[[0,.72,3.6],[0,-.72,3.6]],head:[.05,0,6.75],jaw:[.62,0,-.58],crown:[-.2,0,1.12],cows:[[.62,0,-.62],[-.32,.72,-.62],[-.32,-.72,-.62]],shoulders:[[0,1.98,5.95],[0,-1.98,5.95]],elbow:[0,0,-1.4],hand:[0,0,-1.5],flame:[0,0,-2.0],tablet:[.25,0,.75],rays:range(-3,3,6).map(k=>{const a=k*.52,L=1.77-.10*Math.abs(k);return[(1.5+.88*L)*Math.cos(a),(1.5+.88*L)*Math.sin(a),.3+.47*L]}),pedestal_top:[0,0,1.7]};
 write('libermoo',['Lady Libermoo, the third and last of the cows\' machines: a statue that was never a statue. Not from either game.','Centimetres, X forward, Y right, Z up. Origin on the ground between her hooves.',...HEAD,'torso, skirt: no offset. leg at the two spots.hips (right, left). head at spots.head; jaw and crown counted from the head; dome shares the crown\'s offset; the three cows of model_moothership.lua at spots.cows, counted from the crown, sunk to the waist.','arm at the two spots.shoulders (right, left), hanging straight down; fore_right / fore_left at spots.elbow counted from the arm. torch and flame at spots.hand counted from fore_right. tablet: face +X; keep it upright beside fore_left\'s hand.','Statue pose, pitch about Y: right arm straight up, left forearm level, tablet upright. pedestal: on the ground; she stands 170 higher while she is on it. spots.rays count from the crown.'],p,S,{loose:['flame','pedestal'],times:{leg:2,arm:2},hung:{leg:S.hips[0],head:S.head,jaw:add(S.head,S.jaw),crown:add(S.head,S.crown),dome:add(S.head,S.crown),arm:S.shoulders[0],fore_right:add(S.shoulders[0],S.elbow),fore_left:add(S.shoulders[1],S.elbow),torch:add(add(S.shoulders[0],S.elbow),S.hand),tablet:[1.7,-2,5.2]}})}

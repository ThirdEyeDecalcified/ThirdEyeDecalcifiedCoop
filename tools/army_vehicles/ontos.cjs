// M50 Ontos (tiny tank with six recoilless guns, 1955), light in-game model. node ontos.cjs <model_helicopter.lua> <outdir>
const {add,mul,lerp,unit,PI,RAD,range,Part,turned,tube,circle,ball,box,tilt,plate,lay,text,star,hoop,face,mark,slab,soldier,write,track,wheel,lamp}=require('./shapes.cjs');
const parts={};for(const n of ['hull_front','hull_back','track1','track2','track3','wheel','turret','guns_left','guns_right','crew_left','crew_right','shell','shock'])parts[n]=new Part();
let LINK;const Y=1.0,WH=[...[-1.05,-.35,.35,1.05].map(x=>[x,.38,.34]),[1.62,.66,.27],[-1.62,.66,.27]];for(let k=0;k<3;k++)LINK=track(parts['track'+(k+1)],WH,.27,30,k/3);wheel(parts.wheel,.36,.21);
{const f=parts.hull_front,b=parts.hull_back;
 slab(f,'olive',[[0,.36],[1.5,.36],[2.02,.72],[1.05,1.42],[0,1.5]],.72,.07);slab(b,'olive',[[-1.95,.5],[-2.0,1.35],[-1.7,1.5],[0,1.5],[0,.36],[-1.6,.36]],.72,.07);
 for(const s of [-1,1]){const y=s*1.02;slab(f,'olive',[[2.08,.86],[1.9,1.08],[.95,1.2],[0,1.2],[0,1.08],[1.0,1.08],[1.86,.9],[2.0,.8]],.33,.025,y);slab(b,'olive',[[0,1.08],[0,1.2],[-1.95,1.2],[-2.12,1.08],[-2.1,.92],[-2.02,.92],[-1.92,1.08]],.33,.025,y);
  // bug eyes on the nose
  tube(f,'olive',[[1.45,s*.5,1.1],[1.55,s*.5,1.34]],.06,6);lamp(f,[1.62,s*.5,1.42],.25);tube(f,'metal',[[1.86,s*.4,.62],[2.08,s*.4,.6],[2.1,s*.4,.46],[1.9,s*.4,.46]],.05,6);
  box(b,'deep',[-.85,y,1.34],[.55,.25,.14]);lay(b,'white',text('ARMY',.2,.2),face([-.85,s*1.27,1.34],[s,0,0],[0,0,1]),.01,9);}
 const d=unit([1.05-2.02,0,1.42-.72]);mark(f,[1.62,0,1.009],[0,-1,0],d,.3);
 // two fat back doors, open-able looking, with a step and rolled canvas over them
 for(const s of [-1,1]){box(b,'deep',[-2.0,s*.34,.98],[.05,.3,.32]);tube(b,'metal',[[-2.06,s*.1,.9],[-2.1,s*.1,1.0],[-2.06,s*.1,1.1]],.022,5)}tube(b,'canvas',[[-1.86,-.62,1.6],[-1.86,-.58,1.6],[-1.86,.58,1.6],[-1.86,.62,1.6]],[.08,.14,.14,.08],9);for(const y of [-.32,.32])tube(b,'leather',[[-1.86,y-.03,1.6],[-1.86,y+.03,1.6]],.152,9);
 tube(b,i=>i<2?'metal':'dark',[[-.3,1.02,1.3],[-.1,1.02,1.32],[-.1,1.02,1.5],[-.3,1.02,1.62]],[.1,.1,.09,.08],7)}
// ---- turret: a small cast dome with a crossbar through it; turns about Z on its own origin
{const t=parts.turret;turned(t,i=>i===3?'yellow':'olive',[[0,.78],[.2,.76],[.42,.64],[.56,.42],[.6,.34],[.64,.1],[.6,0],[.52,-.06]],20);turned(t,'deep',[[0,.92],[.2,.92],[.27,.86],[.28,.72]],14,{c:[-.12,0,0]});
 tube(t,'metal',[[0,-1.62,.42],[0,-1.58,.42],[0,1.58,.42],[0,1.62,.42]],[.06,.12,.12,.06],10);box(t,'pane',[.5,0,.5],[.08,.13,.05]);
 tube(t,'black',[[-.4,.3,.6],[-.44,.34,1.5],[-.62,.4,2.3]],[.026,.018,.01],5);plate(t,'yellow',[[-.56,.38,2.05],[-.62,.4,2.28],[-1.04,.48,2.14]],[.2,.98,0],.008)}
// ---- the guns: three fat tubes a side, tipping on the crossbar at their own origin
const TUBES=[[-.02,.66,.3],[-.02,1.2,.3],[-.02,.93,-.26]];
for(const [n,s] of [['guns_right',1],['guns_left',-1]]){const g=parts[n];for(const [,y0,z] of TUBES){const y=y0*s,q=(x,r)=>[[x,y,z],r],T=(L,p,S=12)=>tube(g,p,L.map(v=>[v[0],y,z]),L.map(v=>v[1]),S,{open:1});
  T([[-.62,.12],[-.55,.2],[.35,.2],[.5,.145],[2.5,.135]],i=>i<3?'olive':'deep');T([[2.44,.135],[2.48,.185],[2.62,.185],[2.62,.13]],'yellow');tube(g,'black',[[2.4,y,z],[2.6,y,z]],.134,10);
  for(let k=0;k<3;k++)T([[-.36+k*.26,.2],[-.35+k*.26,.225],[-.29+k*.26,.225],[-.28+k*.26,.2]],'metal',10);T([[-1.05,.235],[-.62,.1]].map(v=>v),'dark');tube(g,'black',[[-.98,y,z],[-1.04,y,z]],.222,12);
  if(z>0)tube(g,'metal',[[.0,y,z+.27],[1.5,y,z+.27]],.035,6),box(g,'metal',[.1,y,z+.21],[.05,.03,.06])}
 box(g,'deep',[.05,s*.93,.08],[.16,.5,.2]);box(g,'deep',[1.5,s*.93,.12],[.05,.3,.08]);lay(g,'white',star(.13),face([.05,s*1.432,.08],[s,0,0],[0,0,1]),.01,9)}
const S={turret:[-.1,0,1.5],guns:[0,0,.42],tubes:[1,-1].flatMap(s=>TUBES.map(([,y,z])=>[2.62,s*y,z])),blast:[1,-1].flatMap(s=>TUBES.map(([,y,z])=>[-1.05,s*y,z])),spotter:[1.5,.66,.57],link:LINK,wheels:[],tracks:[[0,-Y,0],[0,Y,0]],stand:[[-2.75,-.7,0],[-2.75,.7,0]],smoke:[[-.32,1.02,1.65]]};
for(const s of [-1,1])for(const [x,z] of WH)S.wheels.push([x,s*Y,z]);
for(const [n,s] of [['crew_left',-1],['crew_right',1]]){soldier(parts[n],[0,0,0],{hands:[[.42,-.12,1.35],[.46,.12,1.35]]});tube(parts[n],i=>i<2?'brass':'olive',[[.05,0,1.42],[.1,0,1.42],[.6,0,1.42],[.62,0,1.42],[.8,0,1.42],[.98,0,1.42]],[.08,.12,.12,.12,.1,.01],9)}
// ---- one shell, and the shock ring that rolls out along the ground (1 m round, 0.4 high)
tube(parts.shell,i=>i===4?'glow_amber':i===2?'yellow':'olive',[[-.42,0,0],[-.36,0,0],[.12,0,0],[.2,0,0],[.3,0,0],[.55,0,0]],[.05,.13,.14,.14,.12,.01],10);for(let k=0;k<4;k++){const a=k*PI/2,n=[0,Math.cos(a),Math.sin(a)];plate(parts.shell,'deep',[add([-.2,0,0],n,.1),add([-.42,0,0],n,.1),add([-.52,0,0],n,.3),add([-.4,0,0],n,.3)],[0,-n[2],n[1]],.012)}
{const p=parts.shock,N=30;const pr=[[1.0,0],[1.02,.22],[.93,.4],[.84,.26],[.8,0]].reverse();for(let k=0;k<N;k++){const a=k/N*2*PI,b=(k+1)/N*2*PI,h=q=>.75+.35*Math.abs(Math.sin(q*7.5));for(let i=0;i<pr.length-1;i++){const P=[],Nn=[];for(const j of [i,i+1])for(const q of [a,b]){const [r,z]=pr[j];P.push([r*Math.cos(q),r*Math.sin(q),z*h(q)]);const o=r-.91;Nn.push(unit([o*Math.cos(q)*4,o*Math.sin(q)*4,z+.05]))}p.add(i===1||i===2?'glow_amber':'canvas',P,Nn,[0,1,2,1,3,2])}}}
write('ontos',['Our own M50 Ontos, a tiny tank with six big recoilless guns (light version). Not from either game.','Centimetres, game axes: X forward, Y right, Z up. Origin on the ground in the middle.','parts[name][paint] = { pos, nor, tri }, the same lists as model_jet.lua (state.modelParts draws them).','hull_front, hull_back: at the tank\'s own spot. track1..3 at both spots.tracks: show one at a time, 1-2-3, to make it run.','wheel at every spots.wheels, hub outwards (half a turn on the left). turret at spots.turret (turns about Z); guns_left and guns_right both at spots.guns in the turret (tip up).'],parts,S,{page:['crew_left','crew_right'],loose:['shell','shock','wheel','guns_left','guns_right','track2','track3'],hung:{turret:S.turret,track1:[0,Y,0]}});

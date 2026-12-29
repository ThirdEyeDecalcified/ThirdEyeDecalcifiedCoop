// Flying platform (after the 1955-56 Hiller), light in-game model. node platform.cjs <model_helicopter.lua> <outdir>
const {add,mul,lerp,PI,RAD,range,Part,turned,tube,circle,ball,box,tilt,plate,lay,text,star,hoop,soldier,write}=require('./shapes.cjs');
const parts={};for(const n of ['duct_left','duct_right','frame','prop_top','prop_low','gun','rider','arc1','arc2'])parts[n]=new Part();
// ---- the fat duct ring, two halves closed at their cuts; origin in the ring's middle
const DUCT=[[1.0,.0],[1.0,.2],[1.04,.36],[1.13,.47],[1.25,.5],[1.36,.44],[1.42,.3],[1.44,.1],[1.41,-.14],[1.32,-.38],[1.24,-.48],[1.15,-.5],[1.06,-.44],[1.02,-.3],[1.0,0]];
for(const [n,a0,a1] of [['duct_right',0,PI],['duct_left',PI,2*PI]]){const p=parts[n],s=n==='duct_right'?1:-1;
 turned(p,i=>i>=2&&i<=4?'yellow':i<2||i>12?'dark':i>=9&&i<=11?'deep':'olive',DUCT,20,{a0,a1});
 for(const [a,k] of [[a0,-1],[a1,1]]){const t=[-Math.sin(a)*k,Math.cos(a)*k,0],P=DUCT.slice(0,-1).map(([r,z])=>[r*Math.cos(a),r*Math.sin(a),z]),m=mul(P.reduce((q,v)=>add(q,v),[0,0,0]),1/P.length);p.flat('dark',P.map((q,i)=>[m,q,P[(i+1)%P.length],t]))}
 // marks on the outside wall, read from outside
 const wall=a0=>(u,v)=>{const a=a0-u/1.44,z=v+.0,r=z>.1?lerp(1.44,1.42,(z-.1)/.2):lerp(1.44,1.41,(.1-z)/.24);return{p:[r*Math.cos(a),r*Math.sin(a),z],n:[Math.cos(a),Math.sin(a),0]}};
 lay(p,'white',star(.25),wall(s*PI/2),.014,.3);lay(p,'white',hoop(.285,.325,22),wall(s*PI/2),.014,.3);
 lay(p,'white',text('ARMY',.24,.2),wall(s*PI/2+.62),.014,.2);lay(p,'white',text('47',.3,.2),wall(s*PI/2-.55),.014,.2);
 // seams and fat rubber feet
 for(const d of [35,145]){const a=s*d*RAD,q=[1.2*Math.cos(a),1.2*Math.sin(a)];tube(p,'metal',[[q[0],q[1],-.42],[q[0]*1.12,q[1]*1.12,-.72]],.055,7);ball(p,'rubber',[q[0]*1.14,q[1]*1.14,-.8],1,10,7,{k:[.17,.17,.12]})}}
// ---- the middle: hub, guard like a desk fan's, footplate, engines, rail
{const f=parts.frame;
 turned(f,'deep',[[0,.4],[.2,.4],[.24,.3],[.24,-.34],[.16,-.46],[0,-.5]],14);
 for(let k=0;k<8;k++){const a=(k+.5)/8*2*PI,c=Math.cos(a),s=Math.sin(a);tube(f,'metal',[[.2*c,.2*s,.36],[.8*c,.8*s,.5],[1.16*c,1.16*s,.5]],[.045,.032,.032],5)}
 for(const r of [.72,.94])tube(f,'metal',circle([0,0,.5],r,28),.02,4,{closed:1});
 for(let k=0;k<4;k++){const a=k*PI/2,c=Math.cos(a),s=Math.sin(a);tube(f,'metal',[[.2*c,.2*s,-.3],[1.04*c,1.04*s,-.34]],.04,5);} 
 // steering vanes under the fans
 for(const y of [-.42,.42])plate(f,'yellow',[[-.42,y,-.36],[.42,y,-.36],[.34,y,-.62],[-.34,y,-.62]],[0,1,0],.018);
 // footplate
 turned(f,i=>i===0?'dark':i<3?'yellow':'deep',[[0,.64],[.47,.64],[.53,.64],[.55,.58],[.46,.5],[0,.46]],22);for(const y of [-.2,0,.2])box(f,'metal',[0,y,.645],[.3,.018,.012]);
 // two chunky air-cooled engines beside the rider's boots, with chrome pipes out over the back
 for(const s of [-1,1]){const y=s*.76;tube(f,'dark',[[-.3,y,.72],[-.22,y,.72],[.26,y,.72],[.32,y,.72]],[.1,.16,.16,.08],9);for(const x of [-.14,.02,.18])tube(f,'metal',[[x-.035,y,.72],[x-.03,y,.72],[x+.03,y,.72],[x+.035,y,.72]],[.17,.225,.225,.17],10);
  tube(f,'chrome',[[.2,s*.92,.72],[-.2,s*1.0,.74],[-.8,s*.86,.72],[-1.18,s*.6,.7],[-1.5,s*.52,.8]],[.05,.055,.06,.065,.08],7,{open:1});tube(f,'black',[[-1.49,s*.52,.797],[-1.5,s*.52,.8]],[.075,.01],7)}
 // the waist rail: padded, with four bent posts; the headlamp and ammunition box ride on it
 for(const a of [45,135,225,315]){const c=Math.cos(a*RAD),s=Math.sin(a*RAD);tube(f,'olive',[[1.0*c,1.0*s,.5],[.86*c,.86*s,.95],[.62*c,.62*s,1.58]],.042,7)}
 tube(f,'olive',circle([0,0,1.6],.62,26),.05,6,{closed:1});tube(f,'leather',range(110*RAD,250*RAD,10).map(a=>[.6*Math.cos(a),.6*Math.sin(a),1.6]),.1,8);
 for(const s of [-1,1])tube(f,'black',range(s*28*RAD,s*62*RAD,4).map(a=>[.62*Math.cos(a),.62*Math.sin(a),1.6]),.066,7);
 tube(f,'olive',[[.6,0,1.6],[.82,0,1.66]],[.06,.05],7);box(f,'deep',[.56,.5,1.36],[.2,.13,.17]);tube(f,'black',[[.6,.5,1.5],[.62,.42,1.86],[.5,.2,1.98],[.56,.04,1.9]],.03,5);for(const s of [-1,1])tube(f,'brass',[[.56+s*.1,.5,1.5],[.56+s*.1,.5,1.6]],.04,6);
 // one big headlamp on the front lip
 tube(f,'olive',[[1.08,0,.5],[1.18,0,.78]],.05,6);tube(f,i=>i<2?'olive':'chrome',[[.98,0,.8],[1.04,0,.8],[1.2,0,.8],[1.28,0,.8],[1.31,0,.8]],[.06,.17,.24,.25,.22],14,{open:1});tube(f,'glow_amber',[[1.29,0,.8],[1.36,0,.8],[1.38,0,.8]],[.215,.12,.01],12);
 // whip aerial with a small flag
 tube(f,'black',[[-.95,-.62,.5],[-.98,-.64,1.4],[-1.14,-.7,2.5]],[.028,.018,.01],5);plate(f,'yellow',[[-1.09,-.68,2.2],[-1.14,-.7,2.48],[-1.62,-.8,2.3]],[.2,-.98,0],.008)}
// ---- two propellers turning against each other
for(const [n,d] of [['prop_top',1],['prop_low',-1]]){const p=parts[n];turned(p,'metal',[[0,.07],[.28,.07],[.28,-.07],[0,-.07]],14);for(let k=0;k<3;k++){const a=k/3*2*PI,o=[Math.cos(a),Math.sin(a),0],t=[-o[1],o[0],0],w=(r,c,s)=>add(add(mul(o,r),t,s*c),[0,0,1],s*d*c*.45);
 const seg=[[.24,.08],[.45,.15],[.8,.15],[.96,.11]];for(let i=0;i<3;i++){const q=[w(...seg[i],-1),w(...seg[i+1],-1),w(...seg[i+1],1),w(...seg[i],1)],m=[-t[0]*d*.41,-t[1]*d*.41,.91],c=i===2?'yellow':'black';p.quad(c,q.map(v=>add(v,m,.015)),m);p.quad(c,q.map(v=>add(v,m,-.015)),mul(m,-1))}}}
// ---- the spark gun: turns on its own origin, points along +X
{const g=parts.gun;tube(g,i=>i===1?'yellow':'olive',[[-.34,0,.04],[-.28,0,.04],[-.1,0,.04],[-.04,0,.04],[.2,0,.04],[.27,0,.04]],[.07,.13,.14,.14,.14,.09],10);
 for(const [x,r] of [[.34,.17],[.45,.145],[.56,.12],[.67,.095]])tube(g,'brass',[[x-.032,0,.04],[x-.02,0,.04],[x+.02,0,.04],[x+.032,0,.04]],[r*.7,r,r,r*.7],10);tube(g,'dark',[[.25,0,.04],[.84,0,.04]],.055,7);ball(g,'glow_amber',[.93,0,.04],.13,10,7);
 for(const s of [-1,1]){tube(g,'metal',[[-.3,0,.03],[-.38,s*.13,.02]],.022,5);tube(g,'leather',[[-.38,s*.13,-.07],[-.38,s*.13,.12]],.035,6)}tube(g,'metal',[[0,0,-.16],[0,0,-.06]],.05,7)}
// ---- one metre of spark along +X, two shapes to flick between; stretch X to the length wanted
{let seed=11;const rnd=()=>(seed=(seed*16807)%2147483647)/2147483647-.5;for(const n of ['arc1','arc2'])tube(parts[n],'glow_amber',range(0,1,12).map((x,i)=>[x,i%12?rnd()*.5:0,i%12?rnd()*.5:0]),.035,4)}
const S={gun:[.86,0,1.83],muzzle:[.93,0,.04],prop_top:[0,0,.16],prop_low:[0,0,-.12],stand:[-.06,0,.65],lamp:[1.36,0,.8],smoke:[[-1.52,.52,.81],[-1.52,-.52,.81]]};
soldier(parts.rider,S.stand,{hands:[[.54,-.13,1.2],[.54,.13,1.2]],lean:.1});
write('platform',['Our own 1950s one-man flying platform (light version). Not from either game.','Centimetres, game axes: X forward, Y right, Z up. Origin in the middle of the duct ring; the feet reach 92 below it.','parts[name][paint] = { pos, nor, tri }, the same lists as model_jet.lua (state.modelParts draws them).','duct_left, duct_right, frame: at the platform\'s own spot, no offset. gun, prop_top, prop_low: at their spots.','The props turn about Z, against each other. The spark gun aims along its own +X. arc1, arc2: a metre of spark along +X. spots.stand: the soldier\'s feet, facing +X.'],parts,S,{page:['rider'],loose:['arc1','arc2'],hung:{gun:S.gun,prop_top:S.prop_top,prop_low:S.prop_low}});

// Atomic Annie (the 280 mm atomic cannon and its two tractors, 1953), light in-game model. node annie.cjs <model_helicopter.lua> <outdir>
const {add,mul,lerp,unit,PI,RAD,range,Part,turned,tube,circle,ball,box,tilt,plate,lay,text,star,hoop,rect,face,mark,slab,soldier,write,wheel,lamp,round}=require('./shapes.cjs');
const parts={};for(const n of ['tractor','wheel','bed_front','bed_back','mount','gun','barrel','siren','crew_gunner','crew_loader','shell','cloud_cap','cloud_stem','shock'])parts[n]=new Part();
wheel(parts.wheel,.66,.3,{S:16,bolts:6});
const trefoil=(part,f,r)=>{lay(part,'yellow',hoop(0,r,24),f,.012,9);lay(part,'black',hoop(0,r*.2,10),f,.02,9);for(let k=0;k<3;k++)lay(part,'black',hoop(r*.32,r*.88,6,(90+k*120-30)*RAD,(90+k*120+30)*RAD),f,.02,9);lay(part,'black',hoop(r,r*1.1,24),f,.012,9)};
// ---- one tractor, facing +X, on the ground in its own middle. Draw it twice: the back one faces backwards
{const t=parts.tractor;slab(t,'deep',[[1.9,.55],[1.9,1.0],[-2.2,1.0],[-2.2,.55]],.5,.04);
 slab(t,i=>i===3?'pane':'olive',[[.35,1.0],[2.02,1.0],[2.12,1.25],[2.02,1.86],[1.72,2.5],[1.5,2.62],[.45,2.62],[.35,2.5]],.98,.12);
 // grille like a mouth, bumper, lamps for eyes
 box(t,'dark',[2.09,0,1.38],[.03,.44,.24]);for(let k=-3;k<=3;k++)box(t,'olive',[2.12,k*.125,1.38],[.025,.028,.25]);tube(t,'metal',[[2.28,-1.08,.82],[2.34,-.9,.82],[2.34,.9,.82],[2.28,1.08,.82]],.14,8);for(const s of [-1,1]){lamp(t,[2.24,s*.74,1.4],.24);
  for(const x of [1.2,-1.35])slab(t,'olive',range(0,PI,8).map(a=>[x+Math.cos(a)*.86,.74+Math.sin(a)*.84]).concat(range(PI,0,8).map(a=>[x+Math.cos(a)*.76,.74+Math.sin(a)*.74])),.22,.02,s*.98);
  box(t,'pane',[.95,s*.975,2.12],[.34,.012,.24]);box(t,'metal',[.62,s*1.0,1.62],[.09,.02,.025]);tube(t,i=>i===1?'metal':'dark',[[.2,s*.72,1.2],[.2,s*.72,1.3],[.2,s*.72,2.1],[.2,s*.72,2.2],[.1,s*.72,2.75]],[.06,.12,.12,.06,.07],8);
 }
 for(const y of [-.42,.42])box(t,'pane',[1.885,y,2.19],[.012,.34,.24],tilt(-.44));
 slab(t,'olive',[[.1,1.0],[.1,1.62],[-.9,1.62],[-1.05,1.5],[-1.05,1.0]],.6,.06);for(let k=0;k<5;k++)for(const s of [-1,1])box(t,'dark',[-.15-k*.16,s*.6,1.32],[.045,.02,.18]);
 turned(t,'metal',[[0,1.24],[.42,1.24],[.5,1.16],[.5,1.0]],16,{c:[-1.55,0,0]});}
// ---- the bed slung between them: front and back halves, closed at the cut
for(const [n,s] of [['bed_front',1],['bed_back',-1]]){const b=parts[n],P=[[0,.62],[2.55,.62],[2.95,1.35],[3.95,1.35],[3.95,1.7],[2.7,1.7],[2.2,1.12],[0,1.12]].map(p=>[p[0]*s,p[1]]);slab(b,'olive',s>0?P:P.reverse(),.72,.06);turned(b,'metal',[[0,-.08],[.26,-.08],[.26,.0],[.0,.0]].reverse(),12,{c:[s*3.7,0,1.36]});
 for(const y of [-1,1]){tube(b,'yellow',[[s*.3,y*1.02,1.95],[s*2.1,y*1.02,1.95]],.035,6);for(const x of [.3,1.2,2.1])tube(b,'yellow',[[s*x,y*1.02,1.1],[s*x,y*1.02,1.95]],.03,5);box(b,'deep',[s*1.2,y*.9,1.08],[1.05,.2,.035]);
  lay(b,'white',text(s>0?'ARMY':'53',.26,.2),face([s*1.25,y*.72,.82],[y,0,0],[0,0,1]),.012,9)}}
// ---- the mount: a round table and two cheeks, turning about Z on its own origin
{const m=parts.mount;turned(m,i=>i===1?'yellow':'deep',[[0,.2],[.98,.2],[1.05,.14],[1.05,0]],26);for(const s of [-1,1]){slab(m,'olive',[[-1.0,.16],[.75,.16],[.35,1.75],[.1,1.98],[-.25,1.98],[-.45,1.75]],.09,.03,s*.62);trefoil(m,face([-.08,s*.71,.95],[s,0,0],[0,0,1]),.33)}
 box(m,'dark',[-1.1,.86,.75],[.3,.2,.35]);tube(m,'metal',[[-1.1,.86,1.1],[-1.1,.86,2.15]],.045,6)}
// ---- the gun's cradle, and the barrel that slides back in it. Both point along +X
{const g=parts.gun;tube(g,'metal',[[-.1,-.76,0],[-.1,.76,0]],.17,12);tube(g,'olive',[[-1.35,0,0],[-1.3,0,0],[1.5,0,0],[1.58,0,0]],[.44,.54,.54,.44],16);for(const x of [-1.1,-.4,.75,1.35])tube(g,'deep',[[x-.05,0,0],[x+.05,0,0]],.585,16);
 for(const z of [-1,1])for(const y of [-.24,.24]){tube(g,'metal',[[-1.0,y,z*.66],[-.95,y,z*.66],[2.3,y,z*.66],[2.35,y,z*.66]],[.08,.13,.13,.08],8);tube(g,'chrome',[[2.3,y,z*.66],[3.0,y,z*.62]],.06,6)}tube(g,'deep',[[2.9,0,0],[3.1,0,0]],.74,8)}
{const b=parts.barrel,R=x=>x<1.6?.42:lerp(.42,.3,Math.min(1,(x-1.6)/4.6));tube(b,i=>i===1?'yellow':'dark',[[-2.1,0,0],[-2.04,0,0],[-1.7,0,0],[-1.6,0,0]],[.4,.52,.52,.44],14);box(b,'metal',[-2.1,0,0],[.06,.34,.14]);
 tube(b,'olive',[-1.65,1.6,2.8,4.4,6.2].map(x=>[x,0,0]),[.42,.42,.39,.35,.3],16);for(const x of [3.4,4.7])tube(b,'deep',[[x-.09,0,0],[x-.06,0,0],[x+.06,0,0],[x+.09,0,0]],[R(x),R(x)+.06,R(x)+.06,R(x)],14);
 tube(b,i=>i===2?'yellow':'dark',[[6.0,0,0],[6.1,0,0],[6.55,0,0],[6.8,0,0],[6.86,0,0]],[.3,.42,.46,.46,.4],16);tube(b,'black',[[6.7,0,0],[6.875,0,0]],.36,14);
 for(const s of [-1,1]){lay(b,'white',text('ANNIE',.36,.18),round(4.03,s>0?0:PI,R,s,s),.012,.16);
  const H=range(0,2*PI,16).map(a=>[.013*16*Math.sin(a)**3,.013*(13*Math.cos(a)-5*Math.cos(2*a)-2*Math.cos(3*a)-Math.cos(4*a))]);lay(b,'red',H.slice(0,-1).map((p,i)=>[[0,0],p,H[i+1]]),round(5.35,s>0?0:PI,R,s,s),.013,.12)}}
// ---- the siren on its post: a red horned drum that spins
{const p=parts.siren;turned(p,'red',[[0,.36],[.1,.36],[.24,.26],[.24,-.1],[.1,-.18],[0,-.18]],14);for(const a of [0,PI/2,PI,3*PI/2]){const c=Math.cos(a),s=Math.sin(a);tube(p,'red',[[.14*c,.14*s,.08],[.32*c,.32*s,.08],[.56*c,.56*s,.08]],[.08,.12,.24],10,{open:1});tube(p,'glow_amber',[[.4*c,.4*s,.08],[.53*c,.53*s,.08]],.215,10)}}
const S={tractors:[[5.35,0,0],[-5.35,0,0]],wheels:[],wheel_side:.98,mount:[-.6,0,1.1],gun:[-.1,0,1.72],muzzle:[6.9,0,0],siren:[-1.7,.86,3.4],stand:[[-2.4,-.42,1.12],[-3.0,.35,1.12]],breech:[-2.2,0,0]};for(const x of [1.2,-1.35])for(const y of [.98,-.98])S.wheels.push([x,y,.68,.66]);
soldier(parts.crew_gunner,[0,0,0],{hands:[[.5,-.2,1.3],[.52,.2,1.3]]});soldier(parts.crew_loader,[0,0,0],{hands:[[.3,-.36,1.75],[.2,.4,.95]]});
// ---- the shell: a fat finned bomb, nose along +X, 1.5 m long
{const p=parts.shell;tube(p,i=>i===3?'yellow':i===5?'glow_amber':'olive',[[-.62,0,0],[-.5,0,0],[-.2,0,0],[.12,0,0],[.26,0,0],[.5,0,0],[.74,0,0]],[.1,.2,.33,.34,.32,.2,.01],14);tube(p,'yellow',circle([-.76,0,0],.32,16,[0,1,0],[0,0,1]),.035,5,{closed:1});for(let k=0;k<4;k++){const a=k*PI/2+PI/4,n=[0,Math.cos(a),Math.sin(a)];plate(p,'yellow',[add([-.36,0,0],n,.2),add([-.62,0,0],n,.08),add([-.88,0,0],n,.32),add([-.68,0,0],n,.33)],[0,-n[2],n[1]],.015)}}
// ---- the mushroom cloud, carved like a toy: cap round its own middle (2.6 m across), stem standing on its own foot (2 m tall)
{const c=parts.cloud_cap;for(let k=0;k<9;k++){const a=k/9*2*PI;ball(c,'cloud',[.82*Math.cos(a),.82*Math.sin(a),k%2*.06],.47,10,7);}for(let k=0;k<5;k++){const a=(k+.5)/5*2*PI;ball(c,'cloud',[.42*Math.cos(a),.42*Math.sin(a),.42],.45,10,6)}ball(c,'cloud',[0,0,.62],.46,10,6);turned(c,'glow_amber',[[0,-.42],[.35,-.4],[.75,-.34],[.95,-.2]].reverse(),20);tube(c,'smoke',circle([0,0,-.3],.62,20),.17,7,{closed:1})}
{const c=parts.cloud_stem;turned(c,i=>i%3===1?'glow_amber':'cloud',[[.36,2.0],[.27,1.7],[.24,1.45],[.27,1.2],[.25,.95],[.28,.75],[.34,.5],[.5,.2],[.8,0]],16);for(let k=0;k<10;k++){const a=k/10*2*PI;ball(c,k%3?'cloud':'smoke',[.85*Math.cos(a),.85*Math.sin(a),.12],.3,8,5)}tube(c,'smoke',circle([0,0,1.1],.42,18),.1,6,{closed:1})}
Object.assign(parts,{shock:parts.shock});{const p=parts.shock;tube(p,'glow_amber',circle([0,0,.16],.9,34).map((q,i)=>[q[0],q[1],q[2]+(i%2)*.05]),.09,6,{closed:1});tube(p,'cloud',circle([0,0,.1],1.0,34).map((q,i)=>[q[0]*(1+(i%2)*.05),q[1]*(1+(i%2)*.05),q[2]+(i%2)*.06]),.13,6,{closed:1})}
write('annie',['Our own Atomic Annie, a 1953 atomic cannon slung between two tractors (light version). Not from either game.','Centimetres, game axes: X forward, Y right, Z up. Origin on the ground in the middle.','parts[name][paint] = { pos, nor, tri }, the same lists as model_jet.lua (state.modelParts draws them).','bed_front, bed_back: at its own spot. tractor at both spots.tractors, the second turned half round. wheel at spots.wheels in each tractor (hub outwards).','mount at spots.mount (turns about Z); gun at spots.gun in the mount (tips up); barrel in the gun, no offset, slides back along X when it fires. siren at spots.siren (spins about Z).','shell, cloud_cap, cloud_stem, shock: the shot and its blast, each round its own origin.'],parts,S,{page:['crew_gunner','crew_loader'],loose:['shell','cloud_cap','cloud_stem','shock','wheel','gun','barrel'],hung:{tractor:S.tractors[0],mount:S.mount,siren:S.siren}});

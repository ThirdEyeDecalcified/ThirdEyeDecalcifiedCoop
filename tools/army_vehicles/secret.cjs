// The test craft the military "was not working on": Avrocar (1959), rocket belt, flying jeep (1958). node secret.cjs <model_helicopter.lua> <outdir>
const {add,mul,lerp,unit,PI,RAD,range,Part,turned,tube,circle,ball,box,tilt,plate,lay,text,star,hoop,rect,face,mark,slab,soldier,write,wheel,lamp,fan}=require('./shapes.cjs');
const make=l=>Object.fromEntries(l.map(n=>[n,new Part()]));
const HEAD=['parts[name][paint] = { pos, nor, tri }, the same lists as model_jet.lua (state.modelParts draws them).'];
// a ring with a closed outline [r,z], from a0 to a1, capped at its cuts
const ring=(p,pick,prof,S,a0,a1)=>{turned(p,pick,prof,S,{a0,a1});if(a1-a0<6.2)for(const [a,k] of [[a0,-1],[a1,1]]){const t=[-Math.sin(a)*k,Math.cos(a)*k,0],P=prof.slice(0,-1).map(([r,z])=>[r*Math.cos(a),r*Math.sin(a),z]),m=mul(P.reduce((q,v)=>add(q,v),[0,0,0]),1/P.length);p.flat('dark',P.map((q,i)=>[m,q,P[(i+1)%P.length],t]))}};
// =================================================== AVROCAR: origin in its middle, at rim height
{const p=make(['rim_front','rim_left','rim_right','frame','fan','crew']);
 const PR=[[.98,-.36],[.98,.56],[1.02,.72],[1.13,.78],[1.25,.72],[1.9,.56],[2.45,.32],[2.72,.08],[2.76,-.04],[2.7,-.16],[2.35,-.32],[1.3,-.46],[.98,-.36]];
 const top=(r,a)=>{let i=3;while(i<7&&r>PR[i+1][0])i++;const [q,s]=[PR[i],PR[i+1]],t=(r-q[0])/(s[0]-q[0]),d=unit([q[1]-s[1],s[0]-q[0],0]);return{p:[r*Math.cos(a),r*Math.sin(a),lerp(q[1],s[1],t)],n:[d[0]*Math.cos(a),d[0]*Math.sin(a),d[1]]}};
 for(const [n,d] of [['rim_front',-60],['rim_right',60],['rim_left',180]]){const q=p[n];ring(q,i=>i===2||i===3||i===1?'yellow':i===0?'dark':i>=7&&i<=8?'dark':i>8?'deep':'olive',PR,16,d*RAD,(d+120)*RAD);
  for(let a=d+30;a<d+120;a+=60)lay(q,'line',rect(1.32,-.02,2.4,.02),(r,v)=>top(r,a*RAD+v/r),.008,.4)}
 for(const s of [-1,1]){const n=s>0?'rim_right':'rim_left',q=p[n],c=[.0,s*1.86,0];
  // open cockpit: a padded tub with a little curved windscreen
  turned(q,i=>i<2?'dark':i<4?'leather':'olive',[[0,.62],[.4,.62],[.42,.8],[.47,.85],[.53,.8],[.62,.4]],16,{c});
  tube(q,'chrome',range(-62*RAD,62*RAD,6).map(a=>[c[0]+.5*Math.cos(a),c[1]+.5*Math.sin(a),1.14]),.022,5);for(const a of [-62,0,62])tube(q,'chrome',[[c[0]+.53*Math.cos(a*RAD),c[1]+.53*Math.sin(a*RAD),.8],[c[0]+.5*Math.cos(a*RAD),c[1]+.5*Math.sin(a*RAD),1.14]],.02,5);
  // star behind the cockpit; the name in front of it painted out
  const on=(r0,a0)=>(u,v)=>top(r0-v,a0-u/r0);lay(q,'white',star(.25),on(1.85,s*128*RAD),.012,.3);lay(q,'white',hoop(.285,.33,22),on(1.85,s*128*RAD),.012,.3);
  lay(q,'white',text('X-9',.36,.2),on(1.85,s*158*RAD+(s<0?0:0)),.012,.2)}
 {const q=p.rim_front,on=(r0,a0)=>(u,v)=>top(r0-v,a0-u/r0);lay(q,'black',rect(-.62,-.17,.62,.17),on(1.95,0),.014,.25);
  for(const s of [-1,1]){const a=s*24*RAD,c=[2.36*Math.cos(a),2.36*Math.sin(a)];tube(q,'olive',[[c[0]-.1,c[1],.25],[c[0]-.06,c[1],.62]],.07,6);lamp(q,[c[0]+.02,c[1],.68],.24)}
  // a slot like a mouth on the rim, with teeth of metal vanes
  for(let k=-6;k<=6;k++){const a=k*3.4*RAD;box(q,'metal',[2.755*Math.cos(a),2.755*Math.sin(a),-.04],[.035,.022,.1],[[Math.cos(a),Math.sin(a),0],[-Math.sin(a),Math.cos(a),0],[0,0,1]])}}
 {const f=p.frame;turned(f,'deep',[[0,.52],[.24,.5],[.3,.4],[.3,-.3],[0,-.36]],14);for(let k=0;k<3;k++){const a=(k*120+30)*RAD;tube(f,'metal',[[.2*Math.cos(a),.2*Math.sin(a),-.24],[1.02*Math.cos(a),1.02*Math.sin(a),-.3]],.07,6)}
  // three stubby legs on little wheels
  for(const a of [0,130,230].map(x=>x*RAD)){const q=[1.55*Math.cos(a),1.55*Math.sin(a)];tube(f,'chrome',[[...q,-.4],[...q,-.78]],.06,7);for(const s of [-1,1])tube(f,'rubber',[[q[0],q[1]+s*.05,-.86],[q[0],q[1]+s*.15,-.86]],.16,12)}
  tube(f,'metal',[[1.02,0,-.3],[1.55,0,-.36]],.05,6)}
 {const f=p.fan;turned(f,'chrome',[[0,.2],[.14,.17],[.26,.06],[.3,-.06]],14);fan(f,.26,.94,14,.13,1,{paint:'metal'})}
 const S={fan:[0,0,.46],seats:[[-.02,1.86,.37],[-.02,-1.86,.37]],floors:[[.5,1.86,-.18],[.5,-1.86,-.18]],hands:[.38,.16,.74],stand:[[-.02,1.86,-.18],[-.02,-1.86,-.18]],smoke:[[-2.8,.5,-.05],[-2.8,-.5,-.05]]};for(const s of S.stand)soldier(p.crew,s,{sit:1,hands:[[.4,-.16,.92],[.4,.16,.92]]});
 write('avrocar',['Our own Avrocar, the Army\'s test saucer of 1959 (light version). Not from either game.','Centimetres, X forward, Y right, Z up. Origin in the middle, at rim height; wheels reach 102 below it.',...HEAD,'rim_front, rim_left, rim_right, frame: no offset. fan at spots.fan, turns about Z. spots.seats: hips of the two on board (facing +X), spots.floors: under their feet, spots.hands: the right hand, Y counted from each seat (left: the other way).'],p,S,{page:['crew'],hung:{fan:S.fan}})}
// =================================================== ROCKET BELT: origin between the wearer's shoulder blades (1.30 m up, 0.24 behind the middle of a 1.8 m soldier)
{const p=make(['pack','flame','rider']),k=p.pack;
 for(const s of [-1,1]){turned(k,i=>i<3?'yellow':i===5?'yellow':i>7?'dark':'olive',[[0,.42],[.09,.4],[.145,.33],[.16,.25],[.16,.1],[.172,.1],[.172,.02],[.16,.02],[.16,-.3],[.1,-.38],[0,-.4]],14,{c:[-.2,s*.185,0]});
  // pipes up over the shoulders and out to the nozzles
  tube(k,'chrome',[[-.16,s*.06,.4],[-.1,s*.2,.5],[-.06,s*.42,.46],[-.05,s*.58,.28],[-.05,s*.6,.02]],[.05,.055,.055,.055,.06],8);tube(k,i=>i===1?'yellow':'dark',[[-.05,s*.6,.06],[-.05,s*.6,-.04],[-.05,s*.6,-.12],[-.05,s*.61,-.3]],[.075,.11,.09,.17],12,{open:1});tube(k,'glow_amber',[[-.05,s*.609,-.24],[-.05,s*.61,-.285]],.145,10);
  // arm rests and grips
  tube(k,'metal',[[-.1,s*.3,-.24],[.1,s*.36,-.26],[.46,s*.34,-.22]],.032,6);tube(k,'leather',[[.46,s*.34,-.24],[.46,s*.34,-.06]],.04,6);
  tube(k,'leather',[[-.04,s*.15,.26],[.2,s*.17,.26],[.42,s*.15,.04],[.38,s*.12,-.22],[.06,s*.2,-.3]],.035,5)}
 turned(k,i=>i<2?'red':'chrome',[[0,.52],[.05,.5],[.09,.42],[.1,.3],[.1,-.2],[.05,-.28],[0,-.28]],12,{c:[-.32,0,0]});tube(k,'red',circle([-.32,0,.56],.09,12),.022,5,{closed:1});box(k,'deep',[-.08,0,0],[.05,.24,.32]);box(k,'white',[-.365,0,-.02],[.075,.075,.1]);
 {const f=p.flame;tube(f,'glow_amber',[[0,0,0],[0,0,-.2],[0,0,-.55],[0,0,-1]],[.12,.17,.11,.004],8);for(let j=0;j<4;j++){const a=j*PI/2+.4;tube(f,'glow_amber',[[.1*Math.cos(a),.1*Math.sin(a),-.1],[.22*Math.cos(a),.22*Math.sin(a),-.38],[.2*Math.cos(a),.2*Math.sin(a),-.62]],[.07,.055,.003],5)}}
 soldier(p.rider,[.24,0,-1.3],{hands:[[.22,-.35,1.14],[.22,.35,1.14]]});for(const s of [-1,1])tube(p.rider,'chrome',[[.41,s*.065,.415],[.45,s*.065,.415]],.058,10);tube(p.rider,'leather',circle([.27,0,.42],.165,16),.022,5,{closed:1});
 const S={hands:[.46,.34,-.15],back:[0,0,0],nozzles:[[-.05,.6,-.3],[-.05,-.6,-.3]],stand:[.24,0,-1.3]};
 write('rocketbelt',['Our own rocket belt, worn by a soldier (light version). Not from either game.','Centimetres, X forward, Y right, Z up. Origin between the wearer\'s shoulder blades; the wearer\'s feet are at spots.stand, the right hand at spots.hands (left: Y the other way).',...HEAD,'pack: the whole belt. flame: one jet, pointing down, 1 m long; draw at both spots.nozzles and stretch Z.'],p,S,{page:['rider'],loose:['flame']})}
// =================================================== FLYING JEEP: origin in its middle; a fan in a ring at each end, two seats between
{const p=make(['duct_front','duct_back','middle','fan','crew','wind']),X=2.12,D=[[1.0,-.3],[1.0,.2],[1.04,.36],[1.13,.45],[1.25,.47],[1.36,.41],[1.42,.28],[1.43,.0],[1.38,-.26],[1.27,-.4],[1.14,-.42],[1.03,-.38],[1.0,-.3]];
 for(const [n,s] of [['duct_front',1],['duct_back',-1]]){const q=p[n];turned(q,i=>i>=2&&i<=4?'yellow':i<2||i>10?'dark':i>=8?'deep':'olive',D,32);
  turned(q,'deep',[[0,.3],[.16,.28],[.2,.18],[.2,-.22],[0,-.26]],12);for(let k=0;k<4;k++){const a=(k*90+45)*RAD;tube(q,'metal',[[.18*Math.cos(a),.18*Math.sin(a),-.2],[1.03*Math.cos(a),1.03*Math.sin(a),-.26]],.05,6)}
  for(const y of [-.45,.45])plate(q,'yellow',[[-.5,y,-.3],[.5,y,-.3],[.42,y,-.56],[-.42,y,-.56]],[0,1,0],.02);
  const wall=a0=>(u,v)=>{const a=a0-u/1.43;return{p:[1.425*Math.cos(a),1.425*Math.sin(a),v],n:[Math.cos(a),Math.sin(a),0]}};
  for(const y of [-1,1]){lay(q,'white',star(.2),wall(y*(s>0?75:112)*RAD),.02,.25);lay(q,'white',hoop(.23,.265,20),wall(y*(s>0?75:112)*RAD),.02,.25);const c=[.35*s,y*1.32];tube(q,'chrome',[[...c,-.36],[...c,-.68]],.05,6);tube(q,'rubber',[[c[0],c[1]-.08,-.78],[c[0],c[1]+.08,-.78]],.2,12)}
  if(s>0){ // the jeep's face on the front ring
   for(let k=-3;k<=3;k++){const a=k*6.2*RAD,t=[-Math.sin(a),Math.cos(a),0],o=[Math.cos(a),Math.sin(a),0];box(q,'black',add(mul(o,1.415),[0,0,.02]),[.03,.05,.23],[o,t,[0,0,1]])}
   for(const y of [-1,1]){const a=y*36*RAD,c=[1.4*Math.cos(a),1.4*Math.sin(a)];tube(q,'olive',[[c[0]-.1,c[1],.2],[c[0]+.0,c[1],.44]],.07,6);lamp(q,[c[0]+.12,c[1],.52],.23)}
   tube(q,'metal',range(-44*RAD,44*RAD,8).map(a=>[1.56*Math.cos(a),1.56*Math.sin(a),-.3]),.075,7)}
  else{lay(q,'white',text('X-4',.34,.2),wall(PI),.02,.2);tube(q,'black',[[-.95,.95,.4],[-1.0,1.0,1.4],[-1.2,1.1,2.3]],[.028,.018,.01],5);plate(q,'yellow',[[-1.13,1.06,2.0],[-1.2,1.1,2.26],[-1.66,1.18,2.1]],[.2,.98,0],.008)}}
 {const m=p.middle;slab(m,'olive',[[1.02,-.3],[1.02,.28],[.72,.42],[-.72,.42],[-1.02,.28],[-1.02,-.3],[-.6,-.42],[.6,-.42]],.98,.09);
  box(m,'dark',[-.05,0,.425],[.52,.82,.02]);for(const s of [-1,1]){box(m,'leather',[-.12,s*.42,.5],[.25,.27,.08]);box(m,'leather',[-.42,s*.42,.8],[.07,.27,.3],tilt(-.16));box(m,'black',[-.02,s*.985,.02],[.52,.012,.13]);tube(m,'dark',[[-.72,s*.72,.4],[-.78,s*.78,.66],[-1.0,s*.8,.86]],[.07,.075,.09],7)}
  // folding windscreen, wheel, dash
  const f=[[.62,-.86,.42],[.5,-.86,1.12],[.5,.86,1.12],[.62,.86,.42]];tube(m,'olive',f,.04,6);tube(m,'olive',[[.62,0,.42],[.5,0,1.12]],.03,5);box(m,'deep',[.52,0,.56],[.09,.8,.12],tilt(-.2));tube(m,'black',circle([.3,-.42,.84],.18,14,[.5,0,.87],[0,1,0]),.026,5,{closed:1});tube(m,'black',[[.3,-.42,.84],[.48,-.42,.6]],.025,5);for(const y of [.2,.42])ball(m,'glow_amber',[.42,y,.62],.05,7,4);box(m,'red',[-.74,.0,.58],[.09,.17,.17])}
 fan(p.fan,.14,.95,4,.17);turned(p.fan,'yellow',[[0,.16],[.12,.13],[.18,.02],[.18,-.05]],12);
 for(let k=0;k<4;k++)tube(p.wind,'white',range(0,1,16).map(t=>{const a=k*PI/2+t*5.2,r=.32+t*.68;return[t,r*Math.cos(a),r*Math.sin(a)]}),range(0,1,16).map(t=>.004+.03*Math.sin(t*PI)),4);
 const S={ducts:[[X,0,.1],[-X,0,.1]],duct_tilt:8,fan:[0,0,.12],seats:[[-.14,-.42,.6],[-.14,.42,.6]],floors:[[.4,-.42,.44],[.4,.42,.44]],hands:[.28,.16,.88],stand:[[-.14,-.42,-.02],[-.14,.42,-.02]],smoke:[[-1.02,.8,.88],[-1.02,-.8,.88]]};for(const s of S.stand)soldier(p.crew,s,{sit:1,hands:s[1]<0?[[.42,-.15,.9],[.42,.15,.9]]:[[.45,-.2,.72],[.45,.2,.72]]});
 // duct_tilt is degrees, not centimetres: written apart
 delete S.duct_tilt;write('airjeep',['Our own flying jeep, after the Army\'s test craft of 1958 (light version). Not from either game.','Centimetres, X forward, Y right, Z up. Origin in the middle.',...HEAD,'middle: no offset. duct_front, duct_back at spots.ducts, each tipped 8 degrees so its outer end is higher. fan at spots.fan in each duct (turns about Z).','wind: a swirl 1 m long along +X, 1 m round at its far end; stretch it to the gap and roll it about X. spots.seats: hips of the two on board (facing +X), floors: under their feet, hands: the driver\'s right hand, Y counted from the seat.'],p,S,{page:['crew'],loose:['fan','wind'],hung:{duct_front:S.ducts[0],duct_back:S.ducts[1]}})}
// =================================================== PROJECT 1794: origin in its middle, at rim height
{const p=make(['rim_front','rim_left','rim_right','middle','canopy','glass','fan','crew','boom']);const CUT=2.3;
 const PR=[[CUT,-.86],[CUT,1.02],[2.9,.86],[3.8,.56],[4.6,.27],[5.2,.06],[5.3,0],[5.2,-.06],[4.5,-.3],[3.5,-.6],[CUT,-.86]];
 const top=(r,a)=>{let i=1;while(i<5&&r>PR[i+1][0])i++;const [q,s]=[PR[i],PR[i+1]],t=(r-q[0])/(s[0]-q[0]),d=unit([q[1]-s[1],s[0]-q[0],0]);return{p:[r*Math.cos(a),r*Math.sin(a),lerp(q[1],s[1],t)],n:[d[0]*Math.cos(a),d[0]*Math.sin(a),d[1]]}};
 const on=(r0,a0)=>(u,v)=>top(r0-v,a0-u/r0);
 for(const [n,d] of [['rim_front',-60],['rim_right',60],['rim_left',180]]){const q=p[n];ring(q,i=>i===0?'dark':i===4||i===5||i===6?'yellow':i>6?'deep':'navy',PR,18,d*RAD,(d+120)*RAD);
  for(let a=d+20;a<d+120;a+=40)lay(q,'line',rect(2.4,-.03,4.5,.03),(r,v)=>top(r,a*RAD+v/r),.01,.5)}
 // three swept fins at the back, jets between them
 for(const s of [-1,1]){const q=p[s>0?'rim_right':'rim_left'],a=s*142*RAD,o=[Math.cos(a),Math.sin(a),0],P=(r,z)=>[r*o[0],r*o[1],z],n=[-o[1],o[0],0];plate(q,'navy',[P(2.9,.7),P(4.7,.15),P(6.0,1.9),P(5.2,2.0)],n,.1);plate(q,'yellow',[P(5.62,1.62),P(5.82,1.62),P(6.04,1.93),P(5.18,2.04),P(5.0,1.74)],n,.115);
  lay(q,'white',star(.62),on(3.6,s*92*RAD),.02,.4);lay(q,'white',hoop(.72,.82,26),on(3.6,s*92*RAD),.02,.4);for(const k of [-1,1])lay(q,'white',rect(k<0?-1.55:.88,-.2,k<0?-.88:1.55,.2),on(3.6,s*92*RAD),.02,.35);
  for(const w of [159,172]){const b=s*w*RAD,e=[Math.cos(b),Math.sin(b),0],c=[4.75*e[0],4.75*e[1],.06];tube(q,i=>i===3?'yellow':'metal',[-.9,-.5,.1,.5,.62].map(x=>add(c,[-1,0,0],x)),[.1,.36,.42,.4,.36],14);tube(q,'glow_amber',[add(c,[-.5,0,0]),add(c,[-.645,0,0])],.33,12)}
 }
 for(const s of [-1,1]){const q=p.rim_front,b=s*36*RAD,c=[3.05*Math.cos(b),3.05*Math.sin(b),.84];tube(q,i=>i===3?'yellow':'navy',[[-.75,-.1],[-.3,0],[.3,0],[.62,0],[.72,0]].map(([x,z])=>add(c,[x,0,z])),[.12,.44,.48,.46,.4],16);tube(q,'black',[add(c,[.6,0,0]),add(c,[.735,0,0])],.38,14);tube(q,'metal',[add(c,[.7,0,0]),add(c,[1.02,0,0])],[.2,.01],10)}
 {const q=p.rim_front;lay(q,'black',rect(-1.0,-.95,1.0,.95).map(t=>t),on(3.75,0),.012,.5);for(const s of [-1,1])lamp(q,[4.75,s*.85,.36],.26);tube(q,i=>i%2?'yellow':'black',[5.2,5.8,6.4,7.0,7.6].map(x=>[x,0,0]),[.13,.11,.085,.06,.02],8)}
 // the middle: seat well, spine, belly turbine
 {const m=p.middle;turned(m,i=>i<2?'dark':'navy',[[0,.55],[.72,.55],[.82,1.18],[1.4,1.18],[CUT,1.02]],30);turned(m,i=>i<3?'deep':'black',[[CUT,-.86],[2.0,-.94],[1.86,-.96],[1.8,-.6],[0,-.6]],30);
  // headrest, stick, panel, seat
  box(m,'leather',[-.3,0,.74],[.27,.27,.09]);box(m,'leather',[-.58,0,1.12],[.08,.27,.38],tilt(-.2));box(m,'red',[-.68,0,1.56],[.07,.17,.12],tilt(-.2));tube(m,'metal',[[.22,0,.56],[.2,0,.96]],.03,6);ball(m,'red',[.2,0,1.0],.06,7,5);box(m,'deep',[.62,0,1.06],[.1,.46,.2],tilt(-.35));for(const y of [-.28,0,.28])ball(m,'glow_amber',[.51,y,1.13],.06,7,4);
  slab(m,'navy',[[-.75,1.1],[-.85,1.75],[-1.15,1.86],[-2.25,1.1],[-2.25,1.0],[-.8,1.0]],.34,.1);turned(m,'chrome',[[.9,1.16],[.88,1.24],[.8,1.26],[.78,1.16]],28)}
 // the canopy: a fighter's teardrop, frame and glass apart so the glass can be left out
 {const c=p.canopy,E=(e,a)=>[Math.cos(e)*Math.cos(a)*.86,Math.cos(e)*Math.sin(a)*.8,1.2+Math.sin(e)*.98];tube(c,'metal',range(0,PI,12).map(e=>{const q=E(e,PI/2);return[q[0]+.22,q[1]*.96,q[2]]}),.04,5);tube(c,'metal',range(0,PI,14).map(e=>E(e,0)),.035,5);tube(c,'yellow',circle([0,0,1.21],.88,28).map(q=>[q[0],q[1]*.95,q[2]]),.05,5,{closed:1});ball(p.glass,'pane',[0,0,1.2],1,22,8,{half:1,k:[.85,.79,.97]})}
 {const f=p.fan;turned(f,'chrome',[[.34,.06],[.3,-.08],[.16,-.2],[0,-.24]],14);fan(f,.3,1.78,10,.24,-1,{paint:'metal'});tube(f,'glow_amber',circle([0,0,.1],1.1,30),.07,5,{closed:1})}
 for(const q of [0,1])tube(p.boom,q?'glow_amber':'white',circle([-q*.1,0,0],1-q*.12,34,[0,1,0],[0,0,1]),q?.03:.05,5,{closed:1});
 const S={fan:[0,0,-.76],seat:[-.28,0,.86],floor:[.3,0,.56],hands:[.3,.16,1.04],stand:[-.28,0,.3],jets:[[-5.1,1.7,.06],[-5.1,-1.7,.06],[-5.35,.66,.06],[-5.35,-.66,.06]],smoke:[[-5.4,1.2,.06],[-5.4,-1.2,.06]]};soldier(p.crew,S.stand,{sit:1,hands:[[.46,-.05,.72],[.5,.2,.72]]});
 write('p1794',['Our own supersonic saucer, after the Air Force\'s secret Project 1794 of 1956 (light version). Not from either game.','Centimetres, X forward, Y right, Z up. Origin in the middle, at rim height.',...HEAD,'rim_front, rim_left, rim_right, middle, canopy, glass: no offset. Leave glass out, or give it a see-through material: solid paint hides the pilot. fan at spots.fan (turns about Z).','boom: one shock ring, 1 m radius, facing +X. seat = hips, floor = under the feet, hands = right hand (left: Y the other way).'],p,S,{page:['crew'],loose:['boom'],hung:{fan:S.fan}})}

// M42 Duster (twin anti-aircraft tank, 1952), light in-game model. node duster.cjs <model_helicopter.lua> <outdir>
const {add,mul,lerp,unit,PI,RAD,range,Part,turned,tube,circle,ball,box,tilt,roll,plate,lay,text,star,hoop,rect,face,mark,slab,soldier,write,track,wheel,lamp}=require('./shapes.cjs');
const parts={};for(const n of ['hull_front','hull_back','fender_left','fender_right','track1','track2','track3','wheel','turret','guns','barrel','crew','shell','flak'])parts[n]=new Part();
let LINK;const Y=1.28,ROAD=[-1.72,-.86,0,.86,1.72].map(x=>[x,.42,.38]),ENDS=[[2.42,.72,.34],[-2.45,.74,.36]],WH=[...ROAD,...ENDS];
for(let k=0;k<3;k++)LINK=track(parts['track'+(k+1)],WH,.31,38,k/3);
wheel(parts.wheel,.4,.24);
// ---- hull, front and back, closed at the cut (x=0); origin on the ground in the middle
{const f=parts.hull_front,b=parts.hull_back;
 slab(f,i=>i===4?'dark':'olive',[[0,.42],[2.3,.42],[2.92,.84],[1.7,1.66],[0,1.72]],.95,.08);slab(b,i=>i===4||i===5?'dark':'olive',[[0,.42],[0,1.72],[-1.5,1.62],[-2.75,1.5],[-2.86,.8],[-2.3,.42]].reverse(),.95,.08);
 // glacis marks and driver's hatches
 const d=unit([1.7-2.92,0,1.66-.84]),c=[2.4,0,1.19];mark(f,c,[0,-1,0],d,.42);for(const s of [-1,1]){turned(f,'deep',[[0,.1],[.24,.1],[.3,.04],[.3,-.06]],14,{c:[1.42,s*.5,1.69]});box(f,'pane',[1.72,s*.5,1.74],[.03,.13,.05])}
 for(const s of [-1,1])tube(f,'metal',[[2.72,s*.62,.82],[2.98,s*.62,.8],[3.0,s*.62,.66],[2.8,s*.62,.64]],.055,6);
 // engine deck, grilles, two fat mufflers, tow bits
 for(let k=0;k<6;k++)box(b,'dark',[-1.35-k*.2,0,1.645-k*.018],[.055,.62,.03]);for(const s of [-1,1]){tube(b,i=>i===1?'metal':'dark',[[-1.5,s*1.2,1.5],[-1.6,s*1.2,1.5],[-2.6,s*1.2,1.5],[-2.7,s*1.2,1.5]],[.1,.2,.2,.1],10);tube(b,'metal',[[-2.68,s*1.2,1.5],[-2.95,s*1.2,1.56],[-3.05,s*1.2,1.74]],[.07,.075,.09],7);tube(b,'metal',[[-2.8,s*.55,.8],[-3.0,s*.55,.78],[-3.0,s*.55,.62],[-2.8,s*.55,.6]],.055,6)}
 box(b,'canvas',[-2.9,0,1.18],[.13,.6,.2]);for(const y of [-.34,.34])box(b,'leather',[-2.92,y,1.18],[.135,.04,.21]);}
// ---- fenders: fat, rounded, with the lamps on their noses like eyes, and boxes along them
for(const [n,s] of [['fender_right',1],['fender_left',-1]]){const p=parts[n],y=s*1.3;slab(p,'olive',[[2.95,1.02],[2.86,1.22],[2.6,1.32],[-2.7,1.3],[-2.95,1.18],[-2.98,.98],[-2.9,.98],[-2.62,1.18],[2.5,1.2],[2.82,1.02]],.4,.03,y);
 tube(p,'olive',[[2.62,y,1.3],[2.6,y,1.5]],.05,6);lamp(p,[2.66,y,1.62],.27);tube(p,'metal',[[2.62,y-.33,1.3],[2.64,y-.33,1.8],[2.64,y-.16,1.97],[2.64,y+.16,1.97],[2.64,y+.33,1.8],[2.62,y+.33,1.3]],.026,5);
 box(p,'deep',[.75,y,1.46],[.7,.3,.17]);box(p,'deep',[-.62,y,1.44],[.52,.3,.14]);for(const x of [.4,1.1,-.62])box(p,'metal',[x,y+s*.31,1.5],[.04,.015,.05]);
 lay(p,'white',text('ARMY',.24,.2),face([.75,y+s*.3,1.46],[s,0,0],[0,0,1]),.01,9);lay(p,'white',text('42',.22,.2),face([-.62,y+s*.3,1.44],[s,0,0],[0,0,1]),.01,9);
 if(s>0){box(p,'red',[1.72,y,1.45],[.09,.17,.15]);tube(p,'metal',[[1.62,y,1.62],[1.72,y,1.66],[1.82,y,1.62]],.02,4)}}
// ---- turret: a fat open tub, turning about Z on its own origin (the ring's middle)
{const t=parts.turret,W=[[1.08,.0],[1.16,.06],[1.42,.42],[1.44,.78],[1.4,.98],[1.32,1.04],[1.24,1.0],[1.24,.12],[0,.1]],a0=24*RAD,a1=(360-24)*RAD;turned(t,'deep',[[1.0,.06],[1.04,-.02],[1.0,-.1]],24);
 turned(t,i=>i===0?'deep':i<3?'yellow':'olive',W.slice(0,8).reverse(),26,{a0,a1});turned(t,'dark',[[0,.1],[1.24,.1]],22);turned(t,'olive',[[1.16,.06],[1.08,.0]],6,{a0:-a0,a1:a0});
 for(const [a,k] of [[a0,-1],[a1,1]]){const n=[-Math.sin(a)*k,Math.cos(a)*k,0],P=W.slice(0,8).map(([r,z])=>[r*Math.cos(a),r*Math.sin(a),z]);const m=[1.33*Math.cos(a),1.33*Math.sin(a),.5];t.flat('olive',P.map((q,i)=>[m,q,P[(i+1)%8],n]))}
 // low front sill, trunnion cheeks
 for(const s of [-1,1]){plate(t,'deep',[[.7,s*.42,.1],[1.24,s*.42,.1],[1.2,s*.42,.62],[.95,s*.42,.92],[.75,s*.42,.9]],[0,1,0],.05)}
 const wall=a0=>(u,v)=>{const a=a0-u/1.44,r=lerp(1.42,1.44,(v+.18)/.36);return{p:[r*Math.cos(a),r*Math.sin(a),v+.6],n:[Math.cos(a),Math.sin(a),0]}};for(const s of [-1,1]){lay(t,'white',star(.22),wall(s*PI/2),.014,.3);lay(t,'white',hoop(.25,.285,22),wall(s*PI/2),.014,.3)}
 // bedrolls and a jerrycan hung on the back, whip aerial
 for(const [a,l] of [[200,.5],[160,.5]]){const c=Math.cos(a*RAD),s=Math.sin(a*RAD),o=[-s,c,0],m=[1.6*c,1.6*s,.62];tube(t,'canvas',[add(m,o,-.34),add(m,o,-.3),add(m,o,.3),add(m,o,.34)],[.1,.17,.17,.1],9);for(const k of [-.18,.18])tube(t,'leather',[add(m,o,k-.03),add(m,o,k+.03)],.182,9)}
 tube(t,'black',[[-.95,1.05,.9],[-1.0,1.1,2.0],[-1.2,1.2,3.0]],[.03,.02,.01],5);plate(t,'yellow',[[-1.14,1.17,2.7],[-1.2,1.2,2.98],[-1.72,1.3,2.8]],[.2,.98,0],.008)}
// ---- guns: cradle, breeches and clips; tips up and down on its own origin. The two barrels slide back when they fire
{const g=parts.guns;tube(g,'metal',[[0,-.42,0],[0,.42,0]],.1,10);box(g,'olive',[.1,0,-.02],[.34,.36,.13]);box(g,'olive',[.36,0,.16],[.05,.4,.34],tilt(-.12));for(const y of [-.25,.25]){box(g,'dark',[-.34,y,.02],[.34,.11,.13]);for(let k=0;k<4;k++)tube(g,i=>i<2?'brass':'dark',[[-.42+k*.0,y,.24+k*.105],[-.4,y,.24+k*.105],[-.1,y,.24+k*.105],[.1,y,.24+k*.105]],[.03,.047,.047,.008],6);for(const s of [-.09,.09])box(g,'metal',[-.36,y+s,.36],[.03,.012,.24])}
 for(const s of [-1,1])tube(g,'chrome',circle([-.55,s*.4,-.02],.12,12,[1,0,0],[0,0,1]),.02,4,{closed:1})}
{const b=parts.barrel;tube(b,'metal',[[0,0,0],[.05,0,0],[.75,0,0],[.8,0,0]],[.09,.14,.14,.09],10);for(let k=0;k<5;k++)tube(b,'chrome',circle([.13+k*.13,0,0],.15,10,[0,1,0],[0,0,1]),.03,4,{closed:1});tube(b,'dark',[[.78,0,0],[2.2,0,0]],[.095,.08],8,{open:1});tube(b,i=>i===2?'yellow':'dark',[[2.1,0,0],[2.18,0,0],[2.6,0,0],[2.72,0,0]],[.08,.11,.27,.285],12,{open:1});tube(b,'black',[[2.6,0,0],[2.69,0,0]],.262,12)}
const S={turret:[-.15,0,1.74],guns:[.86,0,.78],barrels:[[.4,-.25,.02],[.4,.25,.02]],muzzle:[2.7,0,0],link:LINK,wheels:[],tracks:[[0,-Y,0],[0,Y,0]],stand:[[-.35,-.78,.1],[-.45,.72,.1]],smoke:[[-3.05,1.2,1.8],[-3.05,-1.2,1.8]]};
for(const s of [-1,1])for(const [x,z] of WH)S.wheels.push([x,s*Y,z]);
soldier(parts.crew,S.stand[0],{hands:[[.6,.12,.75],[.6,.36,.75]]});soldier(parts.crew,S.stand[1],{hands:[[.4,-.42,1.2],[.5,-.2,1.25]],lean:.12});
// ---- the flak: one shell, and the burst that hangs in the air (a spiky cage you can see through)
tube(parts.shell,i=>i<2?'brass':'glow_amber',[[-.3,0,0],[-.26,0,0],[.1,0,0],[.2,0,0],[.42,0,0]],[.06,.11,.11,.1,.01],9);
{const G=(1+Math.sqrt(5))/2,V=[[-1,G,0],[1,G,0],[-1,-G,0],[1,-G,0],[0,-1,G],[0,1,G],[0,-1,-G],[0,1,-G],[G,0,-1],[G,0,1],[-G,0,-1],[-G,0,1]].map(unit);const f=parts.flak;ball(f,'glow_amber',[0,0,0],.3,8,6);V.forEach((v,i)=>{const L=i%3?1:.72;tube(f,'glow_amber',[mul(v,.2),mul(v,.5*L),mul(v,L)],[.13,.075,.004],5,{open:1})});for(let i=0;i<20;i++){const a=i*2.399,z=1-(i+.5)/10,r=Math.sqrt(1-z*z);ball(f,'dark',mul([r*Math.cos(a),r*Math.sin(a),z],.62+(i%3)*.16),.075+(i%2)*.04,5,3)}}
write('duster',['Our own M42 Duster, a tank with twin anti-aircraft guns (light version). Not from either game.','Centimetres, game axes: X forward, Y right, Z up. Origin on the ground in the middle.','parts[name][paint] = { pos, nor, tri }, the same lists as model_jet.lua (state.modelParts draws them).','hull_front, hull_back, fender_left, fender_right: at the tank\'s own spot. track1..3 at both spots.tracks: show one at a time, 1-2-3, to make it run.','wheel at every spots.wheels, hub outwards (half a turn on the left). turret at spots.turret (turns about Z); guns at spots.guns in the turret (tip up); barrel at both spots.barrels in the guns.'],parts,S,{page:['crew'],loose:['shell','flak','wheel','barrel','guns','track2','track3'],hung:{turret:S.turret,track1:[0,Y,0]}});

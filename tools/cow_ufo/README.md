# The Moothership and the mech bull: notes for the mod
Look and move them: https://claude.ai/artifact/HBh3ECDHyGC8eaVBDEzE2N (it draws these exact models). NOTHING here has been tried in the game. Keaton has not given a verdict on the look yet: don't build it in before that.
One boss, two halves: the saucer first, then its pod lifts out and lands on the bull. The two halves are Claude's reading of Keaton's "perhaps a mech cow / bull of sorts".

| | file | triangles on screen | size (design, not measured against the game) | origin |
|---|---|---|---|---|
| Saucer | model_moothership(_tex).lua | about 34,700 | disc 16 m, 22.8 m nose to tail | middle, rim height; teats reach 4.2 m below |
| Bull | model_mechabull(_tex).lua | about 19,000, plus the pod's 14,600 | 15.7 m long, about 11.4 m to the aerial | on the ground, under its middle |

Same lists as the other vehicles: centimetres, X forward, Y right, Z up. The _tex files carry uv and tan and wear Textures/<name>_color, _normal, _shine.png (2048, in project files cow_ufo/game/pictures, not in the repo). The plain files work without pictures.
The dome is the paint "glass". If see-through glass doesn't work, leave "dome" out: the crew reads well without it.

## Hanging the pieces (spots are in the files)
- Saucer: rims and body no offset. head at spots.head; jaw and bell counted from the head. udder at spots.udder (turns about Z); nozzles counted from it. leg at the four spots.legs. tail at spots.tail.
- Pod: pod and dome at spots.pod; cow_1..3 at spots.cows, counted from the pod (feet, facing +X). Leave the three out if the game's own cows can stand there. On the bull the same pieces stand at the bull's own spots.pod.
- Bull: chest and rump no offset. head, then jaw from it. thigh_front at hips 1-2, thigh_back at hips 3-4, shin at spots.knees counted from its thigh (1 = front, 2 = back). crate at spots.crates tipped nose up 35 degrees, bottle at the six spots.bottles counted from the crate.
- Cheapest first version: don't turn legs, tail, jaw or cows; only the udder, bell and bull's legs matter.

## The saucer's attacks (hovers with its origin about 6 m up)
- MILK GUNS: udder turns for 1.2 s, then hoses for 5 s in a spreading circle ahead. "puddle" (about 1 m round) stays where it lands, up to about 45. Slippery if a player's grip can be changed safely; if not, a small hurt. Fallback: distance to a puddle.
- BELL: swings, three clangs 1.4 s apart. Each sends a ring along the ground to about 23 m over 2.1 s; it hurts only someone on the ground. The Ontos ring ("shock") can be reused.
- ABDUCTION: hangs over the player for 1 s, "beam" (1 m, stretch it), lifts one player for up to 3.6 s. Shooting either glowing horn tip (spots.horns) breaks it. Always let go by itself, so nobody is stuck. Co-op: the others free the one who is held. If moving a player isn't safe, lift cars and people instead.
- Boss shots: "aoe" for the clang, "alienrifle" for the milk, if wanted.
- Player in the saucer: milk is aimed level at it, the clang is a ring in the air at its height, no abduction.

## Half way
Rims, head, udder, tail and legs fly off (rims are closed at the cuts). The pod climbs to about 14 m. The bull rises out of the smoke over 2 s, the pod lands on its back, it bellows, health bar refills.

## The bull's attacks
- CHARGE: paws for 1.4 s with a line on the ground 6 m wide. Fix the line when it shows. Then about 33 m in 1.6 s. If it meets something solid it is stuck for 3.6 s: that is the time to hit the pod. With nothing solid, stop it at the line's end and let it be dizzy as long.
- BOTTLE ROCKETS: twelve, one every 0.16 s, 1.7 s of flight, landing round the player within about 8 m, each leaving a puddle. Boss shot "rpmissile" or "aoe"; fallback our bottle on a timed arc.
- Player in the saucer: only the bottles, and it rears. It can't be lifted with the saucer's beam.
- Weak spot: the pod. The hide takes much less.

## The end
Knees fold 2.2 s, it blows up (ordinary vehicle explosion, not the green cow one), pieces fly. The pod drops beside it, the glass pops off, and the three cows are unhurt and start on the grass.

## Make them again
In a folder with tools/ and out/ beside each other: `cd tools; node cow.cjs <model_helicopter.lua> ../out`, then from any folder `python3 tools/fit.py moothership mechabull` (numpy, scipy, xatlas, embreex, pillow). Cowhide: spots() in cow.cjs and cow_cars.py must stay the same sum.
Checked: all four Lua files load, indices are valid, every piece was drawn in a browser.

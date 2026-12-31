# The Moothership, the mech bull and Lady Libermoo: notes for the mod
Look and move them: https://claude.ai/artifact/HBh3ECDHyGC8eaVBDEzE2N (it draws these exact models). NOTHING here has been tried in the game. Keaton, 2026-12-31: "Love both" for the saucer and the bull, so those two are approved as designed. Lady Libermoo is the third mech Keaton then asked for (Robo-Prez's size, a standing cow, "surprise me"); no verdict on her look yet.
One boss, three acts: saucer, then its pod lands on the bull, then the statue wakes up. Each can also be spawned alone. Suggested order to build: bull, saucer, lady.

| | file | triangles on screen | size (design, not measured against the game) | origin |
|---|---|---|---|---|
| Saucer | model_moothership(_tex).lua | about 34,700 | disc 16 m, 22.8 m nose to tail | middle, rim height; teats reach 4.2 m below |
| Bull | model_mechabull(_tex).lua | about 19,000, plus the pod's 14,600 | 15.7 m long, about 11.4 m to the aerial | on the ground, under its middle |

| Lady Libermoo | model_libermoo(_tex).lua | about 21,500, plus the three cows' 9,300 | 10 m to the top of the glass, about 11.6 m to the flame (Robo-Prez is about 9.6 m: PUPPET_BOSS_HALF 480 in overkill_puppet.lua) | on the ground, between her hooves |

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

# Lady Libermoo: a statue that was never a statue
## Hanging the pieces
- torso, skirt: no offset. leg at the two spots.hips. head at spots.head; jaw and crown counted from the head; dome has the crown's offset; cow_1..3 (from model_moothership_tex.lua) at spots.cows counted from the crown: they stand waist-deep in it.
- arm at both spots.shoulders, hanging straight down; fore_right and fore_left at spots.elbow counted from their arm; torch and flame at spots.hand counted from fore_right. tablet: spots.tablet counted from fore_left's hand, but keep it upright and facing forward whatever the arm does.
- Poses (degrees the limb swings forward from hanging; then outwards). Statue: right arm 171, 11 out, forearm 6 more; left arm 7 back, 6 out, forearm 86 forward. Walking: right arm 143, 17 out, forearm 20; left arm 6, 9 out, forearm 77. Fling: right arm goes from 200 to 77 in about 0.2 s.
- The cheapest version keeps the statue pose for everything but the throw. Legs swing about 17 degrees and lift 0.25 m under the gown; the gown only rocks.
## Before the fight
- She stands on "pedestal" (top at spots.pedestal_top, 1.7 m) from the start, with flame, glow_glass, dome and cows left out. Needs a flat, open spot of about 6 by 6 m; if there is none near the fight, let her drop out of the sky on the pedestal instead.
- Waking: the pod without its glass flies over, the three cows drop into the crown, lights on, flakes of copper, one step down (thud ring to about 9 m), a bellow. About 10 s.
## Attacks (walks slowly, stops to attack)
- FLAMING SOFT SERVE: 1.1 s of the torch going back, then six scoops in a fan about 80 degrees wide, 13 to 24 m out, 1.05 s of flight. Twice, the second fan between the gaps of the first. Each burns 3 s, about 1.5 m round. Boss shot "firebomb", else a distance check and any fire effect.
- TABLET: held up it stops shots from the front for about 2.2 s. Then thrown flat, out about 24 m and back in 2.8 s, up to 7 m to each side, 1.5 m off the ground: jump it. While it is away she takes full damage in the chest; otherwise about half from the front. Our own piece on a timed path; distance check.
- LIGHTHOUSE CROWN: 1.2 s of the crown lighting up, then seven beams 51 degrees apart, from the crown down to the ground 27 m out, turning 35 degrees a second for 6.5 s. At 15 m a player must run about 9 m a second to keep pace: slow the turn if that is too fast for running. Use "beam" from model_moothership.lua, stretched and thin, or Robo-Prez's own beam. Close to her feet the beams pass overhead: that is meant to be the clever answer.
- Player in the saucer: scoops aimed at its height, the tablet thrown at it, beams tipped level.
## The end
She goes back to the statue pose, lights out, cracks for 1.4 s, then falls to pieces (ordinary explosion, small). The legs stay standing. The crown lands, the cows climb out and graze. The bull's ending with the grazing cows stays: that is when the pod comes back for them.

## Make them again
In a folder with tools/ and out/ beside each other: `cd tools; node cow.cjs <model_helicopter.lua> ../out`, then from any folder `python3 tools/fit.py moothership mechabull libermoo` (numpy, scipy, xatlas, embreex, pillow). Cowhide: spots() in cow.cjs and cow_cars.py must stay the same sum.
Checked: all six Lua files load, indices are valid, every piece was drawn in a browser.

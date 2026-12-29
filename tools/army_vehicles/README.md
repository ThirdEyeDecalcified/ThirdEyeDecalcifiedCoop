# 1950s Army vehicles: notes for the mod
Look and move each one here: https://claude.ai/artifact/56wGYm7xAz18VbHYJkSdvz (it draws these exact models). NOTHING here has been tried in the game.
**Keaton's verdict (2026-12-29): flying platform, Duster and Ontos go in, and all four secret test craft (below). Atomic Annie and the Navy blimp are parked.**
Same lists as model_jet.lua: parts[name][paint] = { pos, nor, tri }, drawn with state.modelParts, painted from "colours". Centimetres, X forward, Y right, Z up. Spots are in the model files; each file's header says what hangs on what.

| | file | triangles | pieces | longest side | origin |
|---|---|---|---|---|---|
| Flying platform | model_platform.lua | 5,800 (squad of 4: 23,000) | 6 | 3.6 m with gun and pipes, ring 2.9 m | middle of the ring; feet 0.92 m below |
| M42 Duster | model_duster.lua | 12,300 | 24 | 6.2 m | on the ground |
| M50 Ontos | model_ontos.lua | 11,100 | 19 | 4.3 m | on the ground |
| Atomic Annie | model_annie.lua | 10,600 | 16 | about 15.4 m | on the ground |
| Navy blimp | model_blimp.lua | 6,400 (each mine with chute 1,600) | 7 | 36.5 m | middle of the bag; lowest point about 10 m below |

Sizes are design sizes, not measured against the game's.

## All of them
- glow_ paints are meant to shine (one glow colour: amber). Solid paint gives flat colour only.
- Closed at the cuts: duct halves, tank hull halves, Annie's bed halves, the blimp's three bag pieces. The rest comes off whole.
- Soldiers are NOT in the model files. Seat the game's own at spots.stand (feet, facing +X), the way build 344 seats the Majestic agent. In the Duster stand is in the turret's axes, in the blimp in the car's (face outwards: Yaw +90 right, -90 left).
- Death: an ordinary vehicle explosion, NOT the green cow explosion (Keaton, 2026-12-29).
- Keaton also wants modded vehicles to know when a player is in the saucer. Suggestions are under each one.
- Boss shots below are the kinds in overkill_bossshots.lua. They are guesses from the names until Keaton has run "Boss shots, one of each". The plain fallback needs no projectile.

## Flying platform (a squad of 3 or 4)
- prop_top and prop_low turn about Z against each other, fast. Tilt the whole platform the way it is going, up to about 25 degrees: that is how you read it.
- Signature: ELECTRIC FENCE. Two platforms about 10 m apart aim their guns at each other; after 1.6 s the arc links and they sweep it over the player for about 4 s. arc1/arc2 are 1 m of spark along +X: stretch X to the gap, swap them about 16 times a second with a random roll.
- Boss shot: "tesla" fired from one gun to the other every 0.3 s. Fallback: our arc plus a distance check from the player to the line between the two spots.muzzle.
- Rider knocked off: the platform spins up and away for about 3 s, then crashes. If it hits another platform, both go.
- Player in the saucer: spread to 25 to 30 m apart at the saucer's height and close the fence on it.

## M42 Duster
- turret turns about Z, guns tip (nose up to about 60 degrees), barrel at both spots.barrels: each slides back 0.4 m when it fires, in turn.
- Tracks: put track1, 2 and 3 at both spots.tracks and show one at a time; step on every spots.link / 3 (about 11 cm) of travel. Wheels: 14, radius 40 cm. If that many moving pieces costs too much, leave the wheels still and only step the tracks.
- Signature: FLAK CURTAIN. Ten shells, one every 0.22 s, 0.85 s flight, bursting in a wall about 12 m wide round the player's height. Each burst (part "flak", draw at 1.5 times size) hangs 2.6 s and hurts within about 1.5 m. The ground is safe.
- Boss shot: "exploder" for the bursts, else "atomizer". Fallback: our "shell" and "flak" parts with a distance check.
- Player in the saucer: same wall, wider, at the saucer's height and led ahead of it. It should be the saucer's worst ground enemy.

## M50 Ontos
- turret turns only about 40 degrees each way, guns_left and guns_right tip on spots.guns. Tracks and 12 wheels (36 cm) as the Duster.
- Signature: SIX-GUN SLAM. One tracer from spots.spotter marks the player's spot (1.5 s of warning), then all six fire together, the tank hops back about 1 m, and the shells land round the mark. "shock" is a ring 1 m round: grow it to 11 m over 1.5 s, twice, 0.35 s apart. It hurts only someone low to the ground.
- spots.tubes and spots.blast (guns' axes) are the six fronts and backs. The back blast should hurt behind it, to about 5 m.
- Then it is EMPTY for about 4 s: two soldiers stand at spots.stand behind it. If both are killed or taken, it can't reload.
- Boss shot: six "rpmissile", else six "aoe". Fallback: our "shell" part on a timed path.
- Player in the saucer: tip up and fire the six as a spread instead of at one spot. No ring.

## Atomic Annie (mission boss or test spawn)
- tractor at both spots.tractors, the second turned half round. wheel at the four spots.wheels in each tractor. mount turns, gun tips (8 degrees at rest, about 50 to fire), barrel slides back 1.5 m and returns over 2 s, siren spins.
- Signature: ATOMIC SHELL. Siren and a countdown from 5 with a ring on the ground at the landing spot, then 2 s of flight. Use a longer count in the real thing, 10 s or more.
- Blast: cloud_stem and cloud_cap grow over about 3 s, the cap rising to about 13 m; "shock" twice, out to about 23 m.
- Boss shot: "navy", else "aoe". Fallback: our "shell" on a timed arc.
- Stopped before zero: the barrel drops, smokes 1.7 s, and the blast happens at Annie instead.
- Player in the saucer: burst the shell in the air at the saucer's height instead of on the ground.

## Navy blimp
- props turn about X. light aims along +X and should follow the player: when it holds them for about 1.5 s the mines start.
- Signature: PARACHUTE MINES. Six, from spots.mines in turn, one every 0.4 s, falling 1.35 m a second once the chute opens (0.45 s). Mine and chute share an origin, so a mine can lose its chute. They go off close to a player or on the ground. Being able to catch one with PK and throw it back is the point of them.
- Boss shot: "airmines", else plain bombs. Fallback: our "mine" with a distance check.
- Popped: the bag flies wild loops for 6 s, shrinking to 40 percent; the car drops at 3.6 s and blows up; then swap the bag for "skin", which flutters to the ground. Simple version: car drops, bag tips and sinks, skin.
- Player in the saucer: drop the mines level with it, without chutes opening for the first few metres, or let it ram the saucer slowly.

# Secret test craft (picked by Keaton 2026-12-29: all four)
Same page, tabs #avrocar #rocketbelt #airjeep #p1794. Same format and rules as above. Not tried in the game; sizes are design sizes.

| | file | triangles drawn | longest side | origin |
|---|---|---|---|---|
| Rocket belt | model_rocketbelt.lua | 1,660 a man (pack 1,332 + two flames) | 1.6 m wide | between the shoulder blades |
| Flying jeep | model_airjeep.lua | 3,790 (+1,060 while the wind shows) | 7.5 m | middle; wheels 0.88 m below |
| Avrocar | model_avrocar.lua | 3,410 | 5.5 m | middle, rim height; wheels 1.02 m below |
| Project 1794 (boss) | model_p1794.lua | 5,890 (+680 a shock ring) | 10.6 m disc, 13 m with the nose probe | middle, rim height; belly 1.0 m below |

Suggested order, cheapest and least risky first: rocket belt, Avrocar, flying jeep, Project 1794.

## Real people inside (Keaton's goal)
- The model files hold NO people. seats/seat = hips, floors/floor = under the feet, hands = right hand (Y counted from the seat; left hand: Y the other way). All face +X.
- If there is no sitting pose, stand the soldier in it as build 348 does with the Majestic agent; the body hides the legs. Feet at spots.stand for the Avrocar and flying jeep; for Project 1794 at X -28, Z 0, or the head touches the canopy. This is worked out from the measurements for a 1.8 m soldier, not seen.
- When the craft dies, let the soldier go: fall, ragdoll or fight on foot.
- Project 1794: leave "glass" out unless a see-through material works. The canopy frame reads well without it.

## Rocket belt (three men)
- Hang "pack" on a real soldier's upper back so that spots.stand falls at his feet (24 cm in front, 130 below). Best on the spine bone if parts can follow a bone; otherwise follow the soldier's position and facing.
- "flame" is a 1 m jet pointing down, at both spots.nozzles: stretch Z between about 0.75 and 1.15 times at random, twice as long when he shoots up.
- Signature: HOT LANDING, one man at a time, 1.5 s apart. Ring on the ground at the player's spot; up and out of sight in 0.9 s, unseen 0.85 s, down in 0.45 s. So 2.2 s of warning. Landing hurts inside 1.5 m; that ground then burns 3.2 s.
- Boss shot: "firebomb" at the landing spot, else "aoe". Fallback: distance check and any fire effect the mod already has.
- After three landings the tanks are empty: he drops to the ground and is an ordinary soldier.
- Tank hit: he spirals up for 2.5 s and bursts. Taking him with PK should work as on any soldier; drop the pack.
- Player in the saucer: no landings. They hover at its height, 15 to 20 m off and spread out, and use their own guns.

## Avrocar
- fan turns about Z at spots.fan. Always wobbling: about 5 degrees each way, twice as much when dizzy. Hovers with its origin about 1.35 m up.
- Signature: SKIPPING STONE. 1.7 s of revving and spinning, then three hops, 0.95 s each, 5.5 m long and 3 m high, towards where the player stood. Each landing sends out a dust ring to about 7 m (use "shock" from model_ontos.lua); it only hurts someone on the ground. Aim again before each hop, not during it.
- Then it is dizzy for 2.5 s: the time to hit it.
- Boss shot: none needed. "aoe" could do the rings.
- Beaten by flipping: PK or a blast from below turns it over in 1.1 s; it spins on its back for 3.6 s, then explodes. If PK can't turn it, flip it when its health runs out.
- Pieces: rim_front, rim_left, rim_right, frame, fan. The rim pieces are closed at the cuts.
- Player in the saucer: it can't climb, so it keeps under the saucer where it is hard to hit, and the two soldiers shoot up. It should flee rather than hop.

## Flying jeep
- duct_front and duct_back at spots.ducts, Pitch +8 and -8 (outer ends higher). "fan" at spots.fan in each duct, turning opposite ways; it hangs on the duct, so it tips with it.
- Signature: WIND TRAP. Tips nose down to 75 degrees over 0.9 s, pulls the player in from 1.3 to 4.2 s, swings its belly round by 5.0 s and blows them away until 6.8 s.
- Pull: about 3 to 4 m a second, within 18 m and in front of it. The push throws the player about 15 m. Never pull for longer than 3 s, and let a jump or the jetpack break it, so nobody feels stuck.
- "wind" is a swirl 1 m long along +X: one from each duct, stretch X to the gap, roll it about X.
- Boss shot: none. Fallback if moving a player is not safe: leave out the pull and only do the push.
- Co-op: pull only the player it is aiming at, through that player's own pawn.
- Beaten by jamming: any thrown object that touches a duct stops that fan; it spins down for 2.7 s and explodes. Pieces: both ducts, middle.
- Player in the saucer: push only. It gets above or beside the saucer and shoves it off its aim.

## Project 1794 (boss)
- fan turns about Z at spots.fan. Hovers about 6 m up between attacks. Glow at spots.jets, brighter when fast.
- Signature: SONIC BOOM. Climbs away for 1.7 s; from 1.8 to 4.4 s a line 7 m wide lies on the ground through the player; it crosses in 0.7 s at 6 m up; then ten shock rings roll down the line, one every 0.16 s. The page starts them 0.7 s after it appears. Fix the line when it shows, don't let it follow. It hurts on the line only.
- "boom" is one shock ring 1 m round, facing +X: leave one behind every 9 m and grow it from 2 to 9 m over 1.1 s.
- The page's crossing is about 200 m in 0.7 s. If that is too fast for the game, hide the craft, move it, and show it only for the crossing.
- Then it brakes and turns for 3.2 s, belly glowing: take extra damage then, little or none during the pass.
- Boss shot: "aoe" down the line, else "airforce". Fallback: distance from the player to the line.
- Shot down: smokes 1.6 s, drops, ploughs a 19 m furrow, breaks up. Pieces: three rims (closed at the cuts), middle, canopy, fan.
- Player in the saucer: the line goes through the air at the saucer's height; the boom shoves it about and hurts.

## Regenerate
node platform.cjs|duster.cjs|ontos.cjs|annie.cjs|blimp.cjs|secret.cjs <model_helicopter.lua> <outdir> (shapes.cjs beside them).
Checked: every file loads in Lua, indices valid, every piece drawn in a browser.

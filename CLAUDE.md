# Third Eye Decalcified Co-op — working notes for Claude

Split-screen co-op (2-4 players) mod for Destroy All Humans! (2020), UE4SS 3.0.1 Lua, plus a
controller-routing / player-context DLL. Read this before changing anything.

## The one rule: parity with Player 1
Players 2-4 must feel exactly like Player 1's vanilla game. Prefer making the GAME'S OWN systems
work for other players (player context in the DLL, the game's own widgets, the game's own PK)
over mod-made imitations. No duct tape: if something must differ from Player 1's systems it must
be indistinguishable to a player. Never "fix" one player by changing how another already works.

### How Player 2's PK reached parity (do not undo, copy it for 3/4)
- The DLL's player context makes P2's objects answer "who is the player?" with P2's controller,
  so the game's own PK targets for P2 with P2's camera.
- The yellow arcs follow the game's own PK target only (`P2_ARCS_FOLLOW_GAME`), so arcs appear
  only on things PK can grab right now, near the crosshair, not only dead centre.
- `p2PKWiden`: the game's PK auto-target area (`m_fMaxRangeAutoTargetPercent2D`) is a share of the
  view, so it is widened for smaller split screens (P3/P4 included since build 301).
- The aim is NEVER moved for PK (`P2_PK_AIM_ASSIST = false`, camera assist off). The user hated it.
- Mod-made arc picks for P3/P4 were tried in 297-300 and were wrong (arcs on un-grabbable things).

### Players 3/4 run Player 2's parts
`state.slotBlocks` (lock-on marker, PK reach, zap chain/bracket) and `state.forP34(name, every, fn)`
run Player 2 jobs for P3/P4 through `state.withSlot`, which swaps every `state.p2*` value per
player. Keep per-player state in `state.p2*` fields (not closure locals) so it stays per player.
When adding anything for Player 2, add it for 3/4 the same way.

### The living crowd around every player (padrouter/crowd.inl)
The game gives real bodies to only the 20 people, 20 cars and 20 animals nearest to ONE player.
The DLL makes that same code work per player (12 replaced calls, all or none; one player = untouched).
`overkill_crowdall.lua` has the switch and sets `state.crowdDll` once the DLL answers, which rests the
older workarounds ("everyone real", waking sleepers, crowdfill). The console settings
`bfg.Crowd.LightWeightActors*` do nothing: no code in the released game reads them.

## Things that crashed or broke before (don't repeat)
- Build 293-295: calling engine functions as `pcall(namedFn, obj)` instead of
  `pcall(function() return obj:Fn() end)`, a metatable on `state`, and reusing one key table for
  `IsInputKeyDown` caused errors escaping pcall and the crashes fixed in 303. Keep the closure form.
- Never compare UE4SS userdata with `==`/`~=`; compare `keyOf(x)` (address).
- Keeping the game's "primary player" on P1 crashed before (test switch on the Test run page).
- `K2_GetComponentsByClass` is empty right after spawning; parts appear a moment later.
- `FindAllOf` scans every object: never per frame; cache lists for seconds.

## Layout
- Scripts: `mod/ue4ss/Mods/OverkillCoop/Scripts/` (main.lua loads overkill_*.lua; coop.lua is the core).
- `padrouter/proxy.cpp`: the xinput1_3.dll proxy (pads 2-4, aim points per player view, player context).
  Built by GitHub Actions on push (`.github/workflows/build-proxy.yml`) to the `builds` branch;
  deploy `xinput1_3.dll` from there to `...\DH\Binaries\Win64\`.
- Tools: `tools/check_lua_blocks.py`, `tools/check_lua_locals.py`, `tools/bump_build.sh`,
  `tools/make_word_pictures.py`, `tools/make_glyph_pictures.py`.

## Every change
1. Edit; for coop.lua and wheel.lua stay at <= 200 main-body locals (add `state.*` fields, IIFEs
   `;(function() ... end)()`, or code inside functions — never new main-body locals).
2. `texluac -p <file>`, `python3 tools/check_lua_blocks.py <file>` (empty = pass), `check_lua_locals.py`.
   On the user's Windows PC there is no texluac and Python is `python`: use
   `python tools/check_lua_syntax.py <file>` (Lua 5.4 compile check via `pip install --user lupa`; empty = pass).
3. `sh tools/bump_build.sh`; deploy to `K:\SteamLibrary\steamapps\common\Destroy All Humans!\DH\Binaries\Win64\ue4ss\Mods\OverkillCoop\`.
4. Commit as "Third Eye Decalcified Co-op" <thirdeye-coop@users.noreply.github.com>, push.
5. Add a row to the change review sheet (build, title, plain description, user verdict column).

## Test data
- Logs: `...\Win64\overkill_coop_log.txt` (+ _prev..._prev5), `overkill_pk_log.txt`,
  `DAHPadRouter_XINPUT1_3.log`. Guide button (or bug key) writes a numbered snapshot.
  Each minute the log lists job costs (ms per second) - use it before optimizing.
- Screenshots: `C:\Users\keato\AppData\Local\DH\Saved\Screenshots\WindowsNoEditor\`.
- Crashes: `C:\Users\keato\AppData\Local\DH\Saved\Crashes\<dir>\CrashContext.runtime-xml`.

## Security / content
- Never put tokens anywhere (the GitHub token lives only as the repo secret UE4SS_GIT_TOKEN).
- The repo is code and tools only: no game-derived textures, skies, glyph/word pictures, music,
  or third-party fonts (e.g. Godzilla.ttf) — those go to the user's PC only.

## Working with the user
- Get test data (log, snapshots, screenshots) before fixing; point out issues seen in screenshots.
- Explain deferrals. Ideas are welcome, but talk before adding anything big; one big feature per build.
- Don't remove NPCs from lists automatically. Be careful removing features that used to work.
- Pushing is fine for changes already being discussed.

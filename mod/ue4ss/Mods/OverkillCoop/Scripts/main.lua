--[[
    Third Eye Decalcified Co-op (Destroy All Humans! 2020)
    Two-player split screen, a PK overhaul and an in-game trainer for Destroy All Humans! (2020).
    Created by Keaton and Claude.

    This file only loads the parts of the mod:
      overkill_coop.lua      split screen, Player 2, HUD, trainer
      overkill_trainerkm.lua the trainer's keyboard and mouse controls (search, clicks)
      overkill_pk.lua        PK overhaul (settings in overkill_pk_settings.lua)
      overkill_padlink.lua   tells the controller DLL (xinput1_3/1_4/9_1_0.dll) about the game
      overkill_tidy.lua      each trainer row's plan (keep, move, still testing...) shown after its name
      overkill_enemies.lua   the mod's own enemies: their pause (trainer open, people frozen) and sounds
      overkill_extras.lua    extra trainer options
      overkill_map.lua       the aerial map with pins (Trainer > World)
      overkill_fun.lua       update 3 trainer options (Combat & Powers, Fun, World, Players)
      overkill_wheel.lua     the mind & weapons wheel (hold LB), the power panel and the mind powers
      overkill_powers2.lua   extra touches for the mind powers, the Abducto-Beam, saucer EMP and gravity drive
      overkill_look2.lua     film looks and sky pictures (skies folder)
      overkill_score.lua     the co-op scoreboard
      overkill_radar.lua     each player's own radar in split screen
      overkill_jukebox.lua   the radio stations in the trainer (game music or the mod's songs)
      overkill_party.lua     Players 3 and 4 (groundwork)
      overkill_freecam.lua   free camera for filming (Ctrl+Shift+F12)
      overkill_vehicle.lua   vehicle pilot and traffic off the rules (Trainer > Fun, tests)
      overkill_devcheats.lua the game's own developer cheats (Trainer > Dev cheats, untested)
      overkill_model.lua     test: a 3D model of our own (Trainer > Test run, off, may crash)
      overkill_crowdlog.lua  logging only: is the crowd measured from Player 1 alone? ("crowd:" lines)
      overkill_crowdall.lua  the game's own crowd around every player (done in the pad DLL, crowd.inl)
      overkill_crowdfill.lua test: a real crowd for players the crowd skips (Trainer > Test run, off)
      overkill_vibration.lua each controller only shakes for what happens near its own player
      overkill_lessons.lua   tests from Reprobed: AI blackboard, memory clean-up when frozen, stall log
      overkill_footfix.lua   Crypto's own moves and their prompts back after the saucer
      overkill_dragon.lua    test: the seven-headed dragon, its flood and falling stars (Trainer > Test run, off)
]]

local failed = {}
local function load(name)
    local ok, err = pcall(require, name)
    if not ok then
        print(string.format("[OverkillCoop] couldn't load %s: %s\n", name, tostring(err)))
        failed[#failed + 1] = { name = name, err = tostring(err) }
        -- also into the mod's own log (the error used to show up only in UE4SS.log)
        pcall(function() OverkillCoop.log("LOAD FAILED: %s: %s", name, tostring(err)) end)
    end
end

-- The split-screen part filters its own hotkeys; give the other parts the normal key binding back.
local realBind = RegisterKeyBind
load("overkill_coop")
RegisterKeyBind = realBind
load("overkill_trainerkm") -- the trainer's keyboard and mouse controls
load("overkill_pk")
load("overkill_padlink")
load("overkill_tidy")
load("overkill_enemies")
load("overkill_extras")
load("overkill_fun")
load("overkill_map")
load("overkill_wheel")
load("overkill_powers2")
load("overkill_look2")
load("overkill_score")
load("overkill_radar")
load("overkill_jukebox")
load("overkill_party")
load("overkill_freecam")
load("overkill_puppet")
load("overkill_vehicle")
load("overkill_testplan")
load("overkill_devcheats")
load("overkill_model")
load("overkill_crowdlog")
load("overkill_crowdfill")
load("overkill_crowdall")
load("overkill_vibration")
load("overkill_lessons")
load("overkill_footfix")
load("overkill_dragon")
load("overkill_planes")   -- our own jet and bomber, no wheels (build 336)
load("overkill_water")    -- water level mode (build 340)
load("overkill_drivein")  -- the drive-in film by day (build 341)
load("overkill_bossshots") -- boss projectiles for our enemies (build 343)
load("overkill_majestic") -- the Majestic saucer (build 342)
load("overkill_enemybars") -- the modded enemies' health bar (build 352)
load("overkill_platform") -- round 5: flying platform squad (build 355)
load("overkill_duster") -- round 5: M42 Duster (build 356)
load("overkill_ontos") -- round 5: M50 Ontos (build 357)
load("overkill_mothman") -- round 5: Mothman, perch and swoop (build 358)
load("overkill_seats") -- build 363: riders held on their seats
load("overkill_walls") -- build 363: vehicles stop at buildings
load("overkill_pkvehicles") -- build 366: PK lifts and throws our vehicles
load("overkill_matprobe") -- build 364: vehicle paint test (Test page)
load("overkill_rocketbelt") -- round 6: rocket belt soldiers (build 359)
load("overkill_avrocar") -- round 6: Avrocar (build 360)
load("overkill_airjeep") -- round 6: flying jeep (build 361)
load("overkill_p1794") -- round 6: Project 1794 boss (build 362)
load("overkill_icesurf") -- Cryokinesis + L3: ride a path of ice (build 353)
load("overkill_transmog") -- Transmogrify turns our vehicles into ammo (build 353)
load("overkill_wheelorder") -- the power wheel in groups, simplest first (build 353)

-- A part that didn't load is said on screen (red, 12 s) once the game is up, so it can't go unseen
if #failed > 0 and OverkillCoop and OverkillCoop.addTickJob then
    local names = {}
    for _, f in ipairs(failed) do names[#names + 1] = f.name end
    local said = false
    OverkillCoop.addTickJob("loadFailedNotice", 2.0, function()
        if said then return end
        local st = OverkillCoop.state
        if not (st and st.toast) then return end
        local ok = pcall(st.toast, "Third Eye: these parts didn't load: " .. table.concat(names, ", ") .. " (see overkill_coop_log.txt)", 12, { R = 1, G = 0.25, B = 0.2, A = 1 })
        if ok then said = true end
    end)
end

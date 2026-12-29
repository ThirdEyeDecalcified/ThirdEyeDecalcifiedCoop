--[[
    Third Eye Decalcified Co-op - the game's own developer cheats (Trainer > Dev cheats)
    The game ships a cheat object (BFGCheatManager) with about 60 functions; the mod only used
    AddDNA. This page offers the ones that are safe to try. UNTESTED: none has been tried in the
    released game yet, so any of them may do nothing.

    Nothing here runs by itself: a cheat is called only when its row is picked and applied.
    Every call is written to the log ("Dev cheat: ...").

    Left out on purpose:
      - UnlockAll / UnlockAllWeapons / UnlockAlAbilities / LockAll / LockAll*, LockUnlock*:
        they can change the save for good.
      - SetPrePurchaseDLCUnlocked, SetFuronigamiUnlocked: paid content.
      - GenerateCrashDump, KillPlayer, SetGameIni, SetCurrentLanguage, ToggleMenu, ShowGameMenu:
        crash or change settings outside the game session.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local PAGE = 17

-- Player 1's controller's own cheat object, only if it really is the game's (UE4SS can put the
-- engine's plain cheat manager in the usual CheatManager slot, which has none of these)
local function cheatManager()
    local pc = OK.player1Controller()
    if not valid(pc) then return nil, "no Player 1 controller" end
    local cm = OK.subObj(pc, "m_pCheatManager")
    if not cm then
        pcall(function() local c = pc:GetCheatManager(); if valid(c) then cm = c end end)
    end
    if not cm then return nil, "the controller has no cheat object" end
    local cls = "?"
    pcall(function() cls = cm:GetClass():GetFName():ToString() end)
    if not tostring(cls):find("BFGCheatManager", 1, true) then return nil, "the cheat object is " .. tostring(cls) .. ", not the game's" end
    return cm
end

local function call(name, ...)
    local args = { ... }
    local cm, why = cheatManager()
    if not cm then log("Dev cheat: %s not called: %s", name, why) return false end
    local ok, err = pcall(function() cm[name](cm, table.unpack(args)) end)
    log("Dev cheat: %s(%s): %s", name, table.concat((function() local t = {} for _, a in ipairs(args) do t[#t + 1] = tostring(a) end return t end)(), ", "),
        ok and "called" or ("failed: " .. tostring(err)))
    return ok
end

state.trainerExtras = state.trainerExtras or {}
local function add(e) e.page = PAGE; state.trainerExtras[#state.trainerExtras + 1] = e end

-- Toggles: the game's functions flip a switch and don't say which way it now is, so the row
-- shows what was picked here. Map changes may reset the game's switch, so the rows go back to
-- Off then too (pick On again).
local toggled = {}
OK.onWorldChange(function() toggled = {} end)
local TOGGLES = {
    { "ToggleImmortality", "Immortality (health never runs out)" },
    { "ToggleInvulnerability", "Invulnerability (no damage at all)" },
    { "ToggleInvisibility", "Invisibility (enemies don't see you)" },
    { "ToggleInfiniteAmmo", "Infinite ammo" },
    { "ToggleInfiniteCharge", "Infinite charge (guns never need recharging)" },
    { "ToggleInfiniteConcentration", "Infinite concentration (mind powers)" },
    { "ToggleFreezeWorld", "Freeze the world" },
    { "ToggleSaucer", "Saucer: in / out" },
    { "ToggleHUD", "Game HUD on / off" },
    { "ToggleCrossHairHUDHidden", "Crosshair hidden" },
    { "ToggleInformativeHUDHidden", "Information HUD hidden" },
    { "ToggleWorldHelpersHUDHidden", "World helper markers hidden" },
    -- (build 353: FlyMode removed - Keaton: "dev fly mode did not really do anything"; the
    -- game's own cheat is empty in the released game)
}
for _, t in ipairs(TOGGLES) do
    local fn, label = t[1], t[2]
    add({ key = "dev_" .. fn, label = "UNTESTED  " .. label .. "  [" .. fn .. "]", options = { "Off", "On" },
        get = function() return toggled[fn] and "On" or "Off" end,
        set = function(v)
            local want = v == "On"
            if want == (toggled[fn] == true) then return end
            if call(fn) then toggled[fn] = want or nil end
        end })
end

-- Actions: pick one and apply to call it once; the row then goes back to "(pick)"
local ACTIONS = {
    { "CallUFO", "Call the saucer" },
    { "RespawnPlayer", "Respawn Player 1" },
    { "SpawnCow", "Spawn a cow" },
    { "SpawnCivilian", "Spawn a civilian" },
    { "SpawnEnemyCop", "Spawn an enemy: cop" },
    { "SpawnEnemyFarmer", "Spawn an enemy: farmer" },
    { "SpawnEnemySoldier", "Spawn an enemy: soldier" },
    { "SpawnEnemyMajestic", "Spawn an enemy: Majestic agent" },
    { "SpawnEnemyPowersuit", "Spawn an enemy: power suit" },
    { "SpawnQuantumDeconstructor", "Spawn the Quantum Deconstructor" },
    { "SpawnDisintegratorAmmo", "Spawn Disintegrator Ray ammo" },
    { "SpawnIonDetonatorAmmo", "Spawn Ion Detonator ammo" },
    { "SpawnSonicBoomAmmo", "Spawn Sonic Boom ammo" },
    { "NukeEnemies", "Destroy every enemy" },
    { "DisableMusic", "Music off" },
    { "ToggleSubtitles", "Subtitles on / off" },
}
local actionOpts = { "(pick a cheat)" }
local actionOf = {}
for _, a in ipairs(ACTIONS) do
    local text = a[2] .. "  [" .. a[1] .. "]"
    actionOpts[#actionOpts + 1] = text
    actionOf[text] = a[1]
end
add({ key = "dev_action", label = "UNTESTED  Run a developer cheat once", options = actionOpts,
    get = function() return actionOpts[1] end,
    set = function(v) local fn = actionOf[v]; if fn then call(fn) end end })

add({ key = "dev_nukerange", label = "UNTESTED  Destroy enemies near Player 1  [NukeEnemiesInRange]",
    options = { "(pick a range)", "10 m", "25 m", "50 m", "100 m" },
    get = function() return "(pick a range)" end,
    set = function(v) local m = tonumber((v:match("^(%d+) m"))); if m then call("NukeEnemiesInRange", m * 100.0) end end })

log("Dev cheats: page loaded (%d toggles, %d one-off cheats; nothing runs until picked)", #TOGGLES, #ACTIONS + 1)

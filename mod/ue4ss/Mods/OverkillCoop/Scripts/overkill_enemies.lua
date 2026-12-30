--[[
    Third Eye Decalcified Co-op - the mod's own enemies, shared (build 327)

    THE PAUSE: the planes, bombers, helicopter and dragon the mod adds kept flying and shooting
    while the trainer was open, and while the game's people were frozen with bullet time. They
    now go by an enemy clock of their own (state.enemyNow) that stops while the trainer is
    open or bullet time is on "Frozen (filming)", and runs slow with bullet time's slower
    settings. Their sounds pause with them.

    THEIR SOUNDS: state.enemySound plays one of the game's own sounds at a spot, fading with
    distance (the game's vehicle fall-off); state.enemyLoop keeps a sound riding on an enemy,
    paused with the pause and gone with the enemy.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local E = { t = 0, last = nil, loops = {} }

-- (bullet time's speed: set by the bullet time row, 1 when it's off)
state.aiTimeScale = state.aiTimeScale or 1
-- (build 337: THE CLEAN-UP WHEN PLAYERS DIE. Three crashes in a row came on death: a soldier's
-- shot landing after the reload (04:05), then the helicopter's threat check (04:40) and another
-- at 04:38, both just as Keaton died with the gunship, jets and armed soldiers about. Our
-- enemies held on to a player who was being taken away. Now when every player is dead:
-- everything the mod sent (helicopter, jets, bombers, dragon, the trainer's spawned people) is
-- taken away, shots waiting to land are dropped, and the enemies stand still until the map
-- reloads or someone is up again. That also clears "our spawned enemies stayed after game over")
local D = { hold = nil, cleanups = {} }
function state.onPlayersDown(name, fn) D.cleanups[#D.cleanups + 1] = { name, fn } end
function state.deathHold() return D.hold ~= nil end
local function cleanUp(why)
    local done = {}
    state.worldGen = (state.worldGen or 0) + 1      -- (delayed hits made for this life are dropped)
    for _, c in ipairs(D.cleanups) do
        local ok, err = pcall(c[2])
        done[#done + 1] = c[1] .. (ok and "" or (" (failed: " .. tostring(err) .. ")"))
    end
    if state.despawnSpawned then local ok = pcall(state.despawnSpawned); done[#done + 1] = "spawned people" .. (ok and "" or " (failed)") end
    log("Clean-up (%s): %s", why, table.concat(done, ", "))
end
-- (build 363: the Spawn page's "Remove everything spawned for testing" - the same clean-up as
-- when every player is down, plus the dragon's row put back to Off so it doesn't come back)
function state.clearSpawned()
    if state.trainerSetRow then pcall(state.trainerSetRow, "x_dragon", "Off") end
    OK.runGame("clearSpawned", function() cleanUp("Spawn page: remove everything spawned") end)
    return true
end
OK.addTickJob("deathWatch", 0.1, function()
    if CFG.DEATH_CLEANUP == false or not state.inLiveMap then return end
    local pcs = state.allPCs and state.allPCs() or {}
    local any, dead = false, 0
    for _, pc in ipairs(pcs) do
        local p = valid(pc) and OK.getPawn(pc) or nil
        if valid(p) then
            any = true
            if state.deadChar and state.deadChar(p) then dead = dead + 1 end
        end
    end
    if D.hold then
        -- (up again: someone's alive, a little while after)
        if any and dead == 0 and os.clock() - D.hold > 3 then D.hold = nil; log("Clean-up: players up again, enemies back on") end
        return
    end
    if any and dead > 0 and dead >= #pcs then
        D.hold = os.clock()
        cleanUp("every player is down")
    end
end)
OK.onWorldChange(function() if D.hold then D.hold = nil end end)
-- (build 369: Project 1794 kept flying and attacking with the game paused - the pause menu
-- wasn't counted. Asked of the game five times a second)
local gp = { at = -1, on = false }
function state.gamePaused()
    local c = os.clock()
    if c - gp.at > 0.2 then
        gp.at = c
        local on = false
        pcall(function() on = OK.getStatics():IsGamePaused(OK.getWorld()) == true end)
        gp.on = on
    end
    return gp.on
end
function state.enemyPaused()
    if D.hold then return true end
    if CFG.ENEMY_PAUSE_WITH_GAME ~= false and state.gamePaused() then return true end
    if state.trainerOpen and CFG.ENEMY_PAUSE_IN_TRAINER ~= false then return true end
    return (state.aiTimeScale or 1) <= 0
end
-- the enemy clock: seconds that pass only while they aren't paused (called every frame by
-- each enemy's own job; a long gap - a load, a hitch - counts as at most a quarter second)
function state.enemyNow()
    local c = os.clock()
    if E.last then
        local d = c - E.last
        if d > 0 then
            d = math.min(d, 0.25)
            if not state.enemyPaused() then E.t = E.t + d * math.max(0, math.min(1, state.aiTimeScale or 1)) end
        end
    end
    E.last = c
    return E.t
end

local ATT = "/Game/Audio/Attenuation/SAttenuation_Vehicle.SAttenuation_Vehicle"
local function asset(p)
    local a = StaticFindObject(p)
    if not valid(a) then pcall(function() LoadAsset(p) end); a = StaticFindObject(p) end
    return valid(a) and a or nil
end
local said = {}
local function once(k, fmt, ...) if not said[k] then said[k] = true; log(fmt, ...) end end
-- one sound at a spot (path to the game's sound), fading with distance
function state.enemySound(path, at, vol, pitch)
    local s = asset(path)
    if not s then once("miss" .. path, "Enemy sound missing: %s", path); return nil end
    local gs = OK.getStatics()
    local att = asset(ATT)
    local ok, c = pcall(function() return gs:SpawnSoundAtLocation(OK.getWorld(), s, at, { Pitch = 0, Yaw = 0, Roll = 0 }, vol or 1, pitch or 1, 0, att, nil, true) end)
    if ok and valid(c) then return c end
    pcall(function() gs:PlaySoundAtLocation(OK.getWorld(), s, at, { Pitch = 0, Yaw = 0, Roll = 0 }, vol or 1, pitch or 1, 0, att, nil, nil) end)
    return nil
end
-- a sound riding on an enemy (its actor), kept going and paused with the pause
function state.enemyLoop(path, actor, vol, pitch)
    local s = asset(path)
    if not (s and valid(actor)) then once("loopmiss" .. path, "Enemy sound missing: %s", path); return nil end
    local c = nil
    pcall(function()
        c = OK.getStatics():SpawnSoundAttached(s, actor:K2_GetRootComponent(), FName("None"), { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, 0, false, vol or 1, pitch or 1, 0, asset(ATT), nil, false)
    end)
    if valid(c) then E.loops[#E.loops + 1] = { c = c, a = actor, vol = vol or 1 }; state.engineRev(c) end
    return valid(c) and c or nil
end
-- (build 349, Keaton: "engines still can't be heard, only guns". The car-engine cue the
-- helicopter and saucer use sits at idle with no engine speed given to it, and the jets' wave
-- is a one-shot that ends after a few seconds. The engine-speed values a car's engine reads are
-- set high, and a loop that has stopped is started again)
state.ENGINE_PARAMS = { "RPM", "Rpm", "rpm", "EngineRPM", "Speed", "speed", "Throttle", "Load", "Velocity" }
function state.engineRev(c, k)
    if not valid(c) then return end
    for _, n in ipairs(state.ENGINE_PARAMS) do pcall(function() c:SetFloatParameter(FName(n), (k or 1) * (n:lower():find("rpm") and 6000 or 1)) end) end
end
function state.keepPlaying(c)
    if not valid(c) then return end
    local on = true
    pcall(function() on = c:IsPlaying() end)
    if not on then pcall(function() c:Play(0) end); state.engineRev(c) end
end
-- (loops: paused while the enemies are, gone with their enemy)
OK.addTickJob("enemyLoops", 0.1, function()
    if #E.loops == 0 then return end
    local p = state.enemyPaused()
    for i = #E.loops, 1, -1 do
        local l = E.loops[i]
        if not (valid(l.c) and valid(l.a)) then
            if valid(l.c) then pcall(function() l.c:Stop() end) end
            table.remove(E.loops, i)
        elseif p ~= l.paused then
            l.paused = p
            local ok = pcall(function() l.c:SetPaused(p) end)
            if not ok then pcall(function() l.c:SetVolumeMultiplier(p and 0 or l.vol) end) end
        elseif not p then
            state.keepPlaying(l.c)
            -- (build 338: louder close by, so you know it's there - Keaton: "they need to be
            -- louder when close". Up to 1 + CFG.ENEMY_NEAR_BOOST (3x) inside CFG.ENEMY_NEAR (60 m))
            local near = 0
            pcall(function()
                local L = l.a:K2_GetActorLocation()
                for _, pc in ipairs(state.allPCs and state.allPCs() or {}) do
                    local pw = OK.getPawn(pc)
                    if valid(pw) then
                        local P = pw:K2_GetActorLocation()
                        local d = math.sqrt((L.X - P.X) ^ 2 + (L.Y - P.Y) ^ 2 + (L.Z - P.Z) ^ 2)
                        near = math.max(near, 1 - d / (CFG.ENEMY_NEAR or 6000))
                    end
                end
            end)
            local v = l.vol * (1 + (CFG.ENEMY_NEAR_BOOST or 2) * math.max(0, near))
            if math.abs(v - (l.now or l.vol)) > 0.05 then l.now = v; pcall(function() l.c:SetVolumeMultiplier(v) end) end
        end
    end
end)
OK.onWorldChange(function() E.loops = {} end)

-- (build 329: the look at the planes' models - their paint slots, sections and whether
-- their shape could be read - crashed the game at the main menu, twice, 17 s in. It is
-- gone; the wheels question is answered another way)

-- (build 334) a big blast: the game's military truck explosion, scaled up, with its sound -
-- for the bombers (they gave no explosion when shot down) and anything else big
local BIGBOOM = "/Game/VFX/PFX/Destructions/Vehicle/PFX_explosion_military_truck_01.PFX_explosion_military_truck_01"
function state.bigBoom(at, scale)
    if not at then return end
    local tpl = StaticFindObject(BIGBOOM)
    if not OK.valid(tpl) then pcall(function() LoadAsset(BIGBOOM) end); tpl = StaticFindObject(BIGBOOM) end
    if OK.valid(tpl) and state.playFx then pcall(state.playFx, tpl, at, scale or 2) end
    if state.enemySound then pcall(state.enemySound, "/Game/Audio/Cues/Weapon/NPC/s_weap_explosion_cue.s_weap_explosion_cue", at, 1.0, 0.6) end
end

-- (build 338) the game's own cyan missile warning - its on-screen ring and the off-screen arrow -
-- on a homing missile our enemies fire: the missile carries both markers (HighlightableOnScreen,
-- HighlightableOffScreen); they're switched on and signed in with the game's marker manager.
-- Keaton: "it is missing the cyan missile warning from the base game on hud when they are
-- coming from out of sight". CFG.ENEMY_MISSILE_WARNING = false leaves them off.
function state.missileWarn(pr)
    if CFG.ENEMY_MISSILE_WARNING == false or not valid(pr) then return end
    local got = {}
    for _, n in ipairs({ "HighlightableOffScreen", "HighlightableOnScreen" }) do
        local okE = pcall(function()
            local h = pr[n]
            if not valid(h) then error("none") end
            h:SetEnabled(true)
            h:RegisterAtManager()
        end)
        got[#got + 1] = n:gsub("Highlightable", "") .. (okE and " on" or " no")
    end
    once("missileWarn", "Enemy missile: the game's warning %s", table.concat(got, ", "))
    E.warned = E.warned or {}
    E.warned[#E.warned + 1] = { pr = pr, t0 = os.clock() }
end
-- (build 349, Keaton: "jet missiles get confused and sometimes the hud element stays". The
-- game keeps its spent projectiles hidden to use again, so a marker turned on by us stayed on
-- a hidden missile; and a homing missile that missed circled its target for ever. Each warned
-- missile is watched: hidden or gone, its markers go off; after CFG.ENEMY_MISSILE_LIFE (7 s)
-- it bursts where it is)
local function warnOff(pr)
    for _, n in ipairs({ "HighlightableOffScreen", "HighlightableOnScreen" }) do
        pcall(function()
            local h = pr[n]
            if valid(h) then
                h:SetEnabled(false)
                pcall(function() h:UnregisterFromManager() end)
                pcall(function() h:UnregisterAtManager() end)
            end
        end)
    end
end
OK.addTickJob("enemyMissiles", 0.2, function()
    if not (E.warned and #E.warned > 0) then return end
    local now = os.clock()
    local keep = {}
    for _, w in ipairs(E.warned) do
        local pr = w.pr
        local gone = not valid(pr)
        local hid = false
        if not gone then pcall(function() hid = pr.bHidden == true end) end
        if gone then
        elseif hid then warnOff(pr)
        elseif now - w.t0 > (CFG.ENEMY_MISSILE_LIFE or 7) then
            warnOff(pr)
            local at = nil
            pcall(function() at = pr:K2_GetActorLocation() end)
            if at and state.bigBoom then pcall(state.bigBoom, at, 0.6) end
            pcall(function() pr:SetActorHiddenInGame(true) end)
            pcall(function() pr:SetActorEnableCollision(false) end)
            pcall(function() pr:K2_DestroyActor() end)
        else keep[#keep + 1] = w end
    end
    E.warned = keep
end)
OK.onWorldChange(function() E.warned = {} end)

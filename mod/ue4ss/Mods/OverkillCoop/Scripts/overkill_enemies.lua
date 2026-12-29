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
function state.enemyPaused()
    if D.hold then return true end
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
    if valid(c) then E.loops[#E.loops + 1] = { c = c, a = actor, vol = vol or 1 } end
    return valid(c) and c or nil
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

--[[
  ROCKET BELT SOLDIERS (build 359, round 6) - sent from the Spawn page's modded enemies

  Three of the game's own soldiers, each wearing our own 1950s rocket belt (model_rocketbelt.lua,
  from the army vehicles design thread: "secret test craft"). They fight on foot with their own
  guns and AI; the belt rides on each man's back, its two flames lit while he flies.

  HOT LANDING (their signature), one man at a time, 1.5 s apart: a ring on the ground at a
  player's spot, the man shoots up out of sight (0.9 s), is gone for 0.85 s, then drops onto the
  ring (0.45 s) - 2.2 s of warning. The landing hurts within 1.5 m and that ground burns 3.2 s.
  After three landings his tanks are empty: the belt comes off and he's an ordinary soldier.
  Shoot the tanks (a shot that ends on his back) and he spirals up 2.5 s and bursts. Taking him
  with Puppet or PK drops the belt.
  A player in the saucer: no landings - they rise to its height, 15-20 m off and spread out,
  and use their own guns.
  Gone when every player is down, with the map, or when another squad is sent.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function rlog(fmt, ...) log("Rocket belts: " .. fmt, ...) end
local function clk() return state.enemyNow and state.enemyNow() or os.clock() end

local M = nil
local function plainModel()
    if M then return M end
    local ok, m = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_rocketbelt.lua")
    if ok and type(m) == "table" and m.parts then M = m else rlog("the model couldn't be read (%s)", tostring(m)) end
    return M
end
-- (build 387: the design's fitted picture over the whole model, as the Duster's - overkill_matprobe.lua)
local function model()
    local m = plainModel()
    return (m and state.fittedModel and state.fittedModel("rocketbelt", m)) or m
end
local MEN = { "BP_Character_Enemy_Soldier_Base", "BP_Character_Enemy_Soldier_Sergeant" }
local RING = "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtract_ripple_chargeUp.PFX_BrainExtract_ripple_chargeUp"
local BOOM = "/Game/VFX/PFX/Destructions/Vehicle/PFX_Grenade_Explosion.PFX_Grenade_Explosion"
local FIRE = "/Game/VFX/PFX/Destructions/Vehicle/PFX_afterburn_car_01.PFX_afterburn_car_01"
local ROAR = "/Game/Audio/Cues/Vehicle/s_vehicle_basic_cue.s_vehicle_basic_cue"
if state.bankAdd then for _, p in ipairs({ RING, BOOM, FIRE, ROAR }) do pcall(state.bankAdd, p) end end

local R = nil   -- { men = { man... }, mats, todo }

local function players()
    local out = {}
    for _, pc in ipairs(state.allPCs and state.allPCs() or {}) do
        local p = valid(pc) and OK.getPawn(pc) or nil
        local ok, l = pcall(function() return p:K2_GetActorLocation() end)
        if valid(p) and ok and l and not (state.deadChar and state.deadChar(p)) then out[#out + 1] = { pc = pc, pawn = p, l = l } end
    end
    return out
end
local function groundUnder(x, y, z)
    local gz = nil
    pcall(function()
        local hit = {}
        local ks = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        local ok = ks:LineTraceSingleForObjects(OK.getWorld(), { X = x, Y = y, Z = z }, { X = x, Y = y, Z = z - 50000 }, { 0 }, false, {}, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        local hp = ok and (hit.ImpactPoint or hit.Location)
        if hp and type(hp.Z) == "number" then gz = hp.Z end
    end)
    return gz
end
local function release(a) (state.modelRelease or function(x) if valid(x) then pcall(function() x:K2_DestroyActor() end) end end)(a) end
local function locOf(a) local ok, l = pcall(function() return a:K2_GetActorLocation() end); return (ok and l and type(l.X) == "number") and { X = l.X, Y = l.Y, Z = l.Z } or nil end
local function fx(path, at, s) if state.playFx then local ok, c = pcall(state.playFx, path, at, s); return ok and c or nil end end
local function dead(a) return not valid(a) or (state.deadChar and state.deadChar(a)) end

-- the belt off his back (empty, taken, or he's gone)
local function beltOff(m, why)
    if m.off then return end
    m.off = true
    for _, a in ipairs({ m.pack, m.fl1, m.fl2 }) do release(a) end
    m.pack, m.fl1, m.fl2 = nil, nil, nil
    if valid(m.a) and not dead(m.a) then
        pcall(function() m.a.m_bCanBeTargetedByMentalAbilities = true end)
        pcall(function() m.a:SetActorHiddenInGame(false) end)
        pcall(function() m.a.CharacterMovement:SetMovementMode(3, 0) end)
    end
    m.hop = nil
    rlog("man %d: belt off (%s)", m.k, why)
end
local function clear(why)
    if not R then return end
    for _, m in ipairs(R.men) do
        beltOff(m, "taken away")
        if valid(m.a) and not dead(m.a) then pcall(function() m.a:K2_DestroyActor() end) end
    end
    for _, a in ipairs(R.extra or {}) do release(a) end
    if state.shotWatch then state.shotWatch.rocketbelts = nil end
    rlog("taken away (%s)", why)
    R = nil
end
OK.onWorldChange(function() R = nil; if state.shotWatch then state.shotWatch.rocketbelts = nil end end)
if state.onPlayersDown then state.onPlayersDown("rocket belts", function() if R then clear("every player is down") end end) end

local function draw(name)
    local surf = R.M.parts[name]
    if not surf then return nil end
    local list = {}
    for paint, d in pairs(surf) do list[#list + 1] = { paint, d, R.mats[paint] } end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local ok, a, why = pcall(state.modelParts, list, "rocket belt " .. name, false)
    if not ok then why = a; a = nil end
    if not valid(a) then rlog("%s couldn't be drawn (%s)", name, tostring(why)); return nil end
    return a
end
-- the belt on his back: the model's feet spot at his feet
local function wear(m)
    if not valid(m.a) then return end
    local pack = draw("pack")
    if not pack then return end
    local hh = 92
    pcall(function() hh = m.a.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
    local st = (R.M.spots and R.M.spots.stand) or { X = 24, Y = 0, Z = -130 }
    -- (build 368: not attached to him any more - the game's PK took the game down grabbing a man
    -- with our (partly hidden) belt parts attached; it follows him every frame instead)
    m.packRel = { X = -st.X, Y = -st.Y, Z = -hh - st.Z }
    m.pack = pack
    -- (and while the belt's on, PK and the other mind powers can't take him - CFG.ROCKETBELT_PK = true lets them)
    if CFG.ROCKETBELT_PK ~= true then pcall(function() m.a.m_bCanBeTargetedByMentalAbilities = false end) end
    for k, nz in ipairs((R.M.spots and R.M.spots.nozzles) or {}) do
        local f = draw("flame")
        if f then
            pcall(function() f:K2_AttachToActor(pack, FName("None"), 0, 0, 0, false) end)
            pcall(function() f:K2_SetActorRelativeLocation(nz, false, {}, true) end)
            pcall(function() f:SetActorHiddenInGame(true) end)
            m["fl" .. k] = f
        end
    end
    rlog("man %d: belt on", m.k)
end
local function flames(m, on, long)
    for _, f in ipairs({ m.fl1, m.fl2 }) do
        if valid(f) then pcall(function()
            f:SetActorHiddenInGame(not on)
            if on then f:SetActorScale3D({ X = 1, Y = 1, Z = (0.75 + math.random() * 0.4) * (long and 2 or 1) }) end
        end) end
    end
end

function state.spawnRocketBelts()
    if not state.modelParts or not state.spawnNpcAtQueued then return false end
    local m0 = model()
    if not m0 then return false end
    local ps = players()
    if #ps == 0 then return false end
    OK.runGame("rocketBeltsMake", function()
        if R then clear("another squad was sent") end
        local p = ps[1]
        local yaw = 0
        pcall(function() yaw = p.pawn:K2_GetActorRotation().Yaw end)
        R = { M = m0, men = {}, mats = {}, extra = {}, born = clk(), nextHop = clk() + (CFG.ROCKETBELT_FIRST or 6), turn = 0 }
        for name, c in pairs(m0.colours or {}) do
            local mid = state.paintMat and state.paintMat(c, name:find("^glow_") and 1 or nil)
            if mid then R.mats[name] = mid end
        end
        if m0.fitted and state.fittedMats then state.fittedMats(m0.fitted, R.mats) end
        local mine = R
        local n = CFG.ROCKETBELT_MEN or 3
        for k = 1, n do
            local a = math.rad(yaw) + (k - (n + 1) / 2) * 0.4
            local at = { X = p.l.X + math.cos(a) * 3000, Y = p.l.Y + math.sin(a) * 3000, Z = p.l.Z + 200 }
            local g = groundUnder(at.X, at.Y, at.Z + 3000)
            if g then at.Z = g + 100 end
            local function got(actor)
                if not valid(actor) then return false end
                if R ~= mine then pcall(function() actor:K2_DestroyActor() end) return true end
                local man = { k = k, a = actor, fuel = CFG.ROCKETBELT_LANDINGS or 3 }
                R.men[#R.men + 1] = man
                OK.later(0.2, "rocketBeltWear", function() if R == mine then pcall(wear, man) end end, true)
                return true
            end
            state.spawnNpcAtQueued(MEN[1], at, yaw + 180, function(actor) if not got(actor) then state.spawnNpcAtQueued(MEN[2], at, yaw + 180, got) end end)
        end
        rlog("three men coming, 30 m ahead of P1")
        state.shotWatch = state.shotWatch or {}
        -- a shot that ends on a man's back hits his tanks
        state.shotWatch.rocketbelts = function(e, powerOf)
            if not (R and e.mine and e.at) then return end
            for _, m in ipairs(R.men) do
                if not m.off and not m.spiral and valid(m.pack) then
                    local l = locOf(m.pack)
                    if l and (e.at.X - l.X) ^ 2 + (e.at.Y - l.Y) ^ 2 + (e.at.Z - l.Z) ^ 2 < (CFG.ROCKETBELT_TANK_HIT or 70) ^ 2 then
                        m.spiral = clk()
                        m.spiralFrom = locOf(m.a)
                        pcall(function() m.a.CharacterMovement:SetMovementMode(5, 0) end)
                        rlog("man %d: tanks hit - spiralling up", m.k)
                    end
                end
            end
        end
    end)
    return true
end

-- the belt follows his back every frame
OK.addTickJob("rocketBeltPacks", 0.0, function()
    if not R then return end
    for _, m in ipairs(R.men) do
        if m.pack and m.packRel and valid(m.pack) and valid(m.a) then
            pcall(function()
                local l, r = m.a:K2_GetActorLocation(), m.a:K2_GetActorRotation()
                local y = math.rad(r.Yaw)
                local c, sn = math.cos(y), math.sin(y)
                local o = m.packRel
                m.pack:K2_SetActorLocationAndRotation({ X = l.X + o.X * c - o.Y * sn, Y = l.Y + o.X * sn + o.Y * c, Z = l.Z + o.Z }, { Pitch = 0, Yaw = r.Yaw, Roll = 0 }, false, {}, true)
            end)
        end
    end
end)
OK.addTickJob("rocketBelts", 0.03, function()
    if not R then return end
    local now = clk()
    local ps = players()
    local paused = state.enemyPaused and state.enemyPaused()
    local alive = 0
    for _, m in ipairs(R.men) do
        if valid(m.a) and not dead(m.a) then alive = alive + 1 end
        -- gone, dead, or taken (Puppet or PK): the belt comes off
        if not m.off then
            if dead(m.a) then beltOff(m, "he's down")
            else
                local taken = false
                for i, p in ipairs(ps) do
                    local okH, h = pcall(state.pkHeldOf or function() return nil end, p.pawn)
                    if okH and valid(h) and OK.keyOf(h) == OK.keyOf(m.a) then taken = true end
                    if OK.keyOf(p.pawn) == OK.keyOf(m.a) then taken = true end
                end
                if taken then beltOff(m, "taken") end
            end
        end
        if m.spiral and not m.off and not paused then
            local t = now - m.spiral
            local c = m.spiralFrom or locOf(m.a)
            if c then
                local p = { X = c.X + math.cos(t * 7) * 250 * t, Y = c.Y + math.sin(t * 7) * 250 * t, Z = c.Z + t * 700 }
                pcall(function() m.a:K2_SetActorLocationAndRotation(p, { Pitch = 0, Yaw = math.deg(t * 7), Roll = 30 }, false, {}, true) end)
                flames(m, true, true)
            end
            if t >= 2.5 then
                local at = locOf(m.a)
                if at then fx(BOOM, at, 1.2); if state.bigBoom then pcall(state.bigBoom, at, 0.8) end end
                beltOff(m, "burst")
                if valid(m.a) and state.gameDamage then pcall(state.gameDamage, m.a, 100000.0, nil) end
            end
        elseif m.hop and not m.off and not paused then
            -- up (0.9 s), unseen (0.85 s), down (0.45 s)
            local h = m.hop
            local t = now - h.t0
            if t < 0.9 then
                local f = t / 0.9
                pcall(function() m.a:K2_SetActorLocation({ X = h.from.X, Y = h.from.Y, Z = h.from.Z + f * f * 3500 }, false, {}, true) end)
                flames(m, true, true)
            elseif t < 1.75 then
                if not h.hidden then h.hidden = true; pcall(function() m.a:SetActorHiddenInGame(true) end); flames(m, false) end
            elseif t < 2.2 then
                if h.hidden then h.hidden = false; pcall(function() m.a:SetActorHiddenInGame(false) end) end
                local f = (t - 1.75) / 0.45
                pcall(function() m.a:K2_SetActorLocation({ X = h.mark.X, Y = h.mark.Y, Z = h.mark.Z + 92 + (1 - f) * 3000 }, false, {}, true) end)
                flames(m, true, false)
            else
                -- landed
                pcall(function() m.a:K2_SetActorLocation({ X = h.mark.X, Y = h.mark.Y, Z = h.mark.Z + 92 }, false, {}, true) end)
                pcall(function() m.a.CharacterMovement:SetMovementMode(1, 0) end)
                flames(m, false)
                fx(BOOM, h.mark, 0.6)
                if state.wreckAt then pcall(state.wreckAt, h.mark, 60, false, "a rocket belt landing") end
                fx("/Game/VFX/PFX/Destructions/Buildings/Phase_3/PFX_smokeWave_circle_01_small_chickenCoop.PFX_smokeWave_circle_01_small_chickenCoop", h.mark, 1.0)
                local fire = fx(FIRE, h.mark, 1.0)
                -- (build 373: the boss's firebomb off by default - on top of the blast it made each landing near-deadly)
                if state.bossShot and CFG.ROCKETBELT_FIREBOMB == true then pcall(state.bossShot, "firebomb", { X = h.mark.X, Y = h.mark.Y, Z = h.mark.Z + 300 }, h.mark, 3000, { ignore = m.a }) end
                R.burns = R.burns or {}
                R.burns[#R.burns + 1] = { at = h.mark, untilT = now + 3.2, fx = fire }
                for _, p in ipairs(ps) do
                    if (p.l.X - h.mark.X) ^ 2 + (p.l.Y - h.mark.Y) ^ 2 < 150 * 150 and math.abs(p.l.Z - h.mark.Z) < 250 and state.gameDamage then
                        pcall(state.gameDamage, p.pawn, CFG.ROCKETBELT_LAND_DAMAGE or 8, nil)
                    end
                end
                m.hop = nil
                m.fuel = m.fuel - 1
                rlog("man %d: hot landing (%d left)", m.k, m.fuel)
                if m.fuel <= 0 then beltOff(m, "tanks empty") end
            end
        elseif not m.off and valid(m.a) and not paused then
            -- the flames off while he walks; against a saucer he hovers up at it
            local tgt = nil
            for _, p in ipairs(ps) do if (OK.nameOf(p.pawn) or ""):find("UFO", 1, true) then tgt = p end end
            if tgt then
                local l = locOf(m.a)
                if l then
                    local a = (m.k / 3) * 2 * math.pi + now * 0.2
                    local want = { X = tgt.l.X + math.cos(a) * 1700, Y = tgt.l.Y + math.sin(a) * 1700, Z = tgt.l.Z }
                    local k = math.min(1, 0.03 * 1.5)
                    pcall(function() m.a.CharacterMovement:SetMovementMode(5, 0) end)
                    pcall(function() m.a:K2_SetActorLocation({ X = l.X + (want.X - l.X) * k, Y = l.Y + (want.Y - l.Y) * k, Z = l.Z + (want.Z - l.Z) * k }, false, {}, true) end)
                    pcall(function() m.a:SetCurrentTarget(tgt.pawn) end)
                    flames(m, true, false)
                    m.hovering = true
                end
            elseif m.hovering then
                m.hovering = nil
                pcall(function() m.a.CharacterMovement:SetMovementMode(3, 0) end)
                flames(m, false)
            end
        end
    end
    -- the burning ground
    for i = #(R.burns or {}), 1, -1 do
        local b = R.burns[i]
        if now > b.untilT then
            if b.fx then pcall(function() b.fx:DeactivateSystem() end) end
            table.remove(R.burns, i)
        elseif now >= (b.hurtAt or 0) then
            b.hurtAt = now + 0.25
            for _, p in ipairs(ps) do
                if (p.l.X - b.at.X) ^ 2 + (p.l.Y - b.at.Y) ^ 2 < 180 * 180 and math.abs(p.l.Z - b.at.Z) < 200 and state.gameDamage then pcall(state.gameDamage, p.pawn, CFG.ROCKETBELT_BURN or 1, nil) end
            end
        end
    end
    -- the next hot landing: one man at a time, 1.5 s apart (not at a saucer)
    if not paused and now >= R.nextHop and #ps > 0 then
        local vsUFO = false
        for _, p in ipairs(ps) do if (OK.nameOf(p.pawn) or ""):find("UFO", 1, true) then vsUFO = true end end
        local ready = {}
        for _, m in ipairs(R.men) do if not m.off and not m.hop and not m.spiral and valid(m.pack) and not dead(m.a) then ready[#ready + 1] = m end end
        if not vsUFO and #ready > 0 then
            R.turn = R.turn % #ready + 1
            local m = ready[R.turn]
            R.pTurn = ((R.pTurn or 0) % #ps) + 1
            local tgt = ps[R.pTurn]
            local gz = groundUnder(tgt.l.X, tgt.l.Y, tgt.l.Z + 200) or (tgt.l.Z - 90)
            local from = locOf(m.a)
            if from then
                m.hop = { t0 = now, from = from, mark = { X = tgt.l.X, Y = tgt.l.Y, Z = gz } }
                pcall(function() m.a.CharacterMovement:SetMovementMode(5, 0) end)
                fx(RING, m.hop.mark, 1.6)
                if state.enemySound then pcall(state.enemySound, ROAR, from, 1.0, 1.8) end
                rlog("man %d: up - landing on a player in 2.2 s", m.k)
            end
            R.nextHop = now + (CFG.ROCKETBELT_GAP or 1.5) + ((R.turn == #ready) and (CFG.ROCKETBELT_PAUSE or 6) or 0)
        else
            R.nextHop = now + 1
        end
    end
    if #R.men > 0 and alive == 0 and now - R.born > 5 then clear("all three down") end
end)

state.ourEnemies = state.ourEnemies or {}
state.ourEnemies.rocketbelts = function()
    if not R then return nil end
    local out = {}
    for _, m in ipairs(R.men) do
        if not m.off and valid(m.a) and not dead(m.a) then
            local l = locOf(m.a)
            local f = OK.healthRatio and OK.healthRatio(m.a)
            if l and type(f) == "number" then out[#out + 1] = { n = "Rocket belt soldier", f = f, l = l } end
        end
    end
    return out
end
rlog("ready")

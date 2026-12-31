--[[
  PROJECT 1794 (build 362, round 6, a boss) - sent from the Spawn page's modded enemies

  Our own supersonic saucer after the Air Force's secret Project 1794 of 1956 (model_p1794.lua,
  secret test craft design). One of the game's own soldiers stands in its cockpit as the pilot.
  Between attacks it hovers about 6 m up, circling its target.

  SONIC BOOM (its signature): it climbs away for 1.7 s; from 1.8 s a line 7 m wide shows on the
  ground through the player (fixed where it showed - it doesn't follow); at 4.4 s it crosses the
  line at 6 m up in 0.7 s; then ten shock rings roll down the line, one every 0.16 s, each growing
  from 2 to 9 m. Only the line hurts: step off it.
  Then it brakes and turns for 3.2 s, its belly glowing: hits count double then, and only a
  quarter during the pass.
  A player in the saucer: the line goes through the air at the saucer's height, and the booms
  shove the saucer about as well as hurting it.
  Shot down: it smokes 1.6 s, drops, ploughs a 19 m furrow and breaks up; the pilot is thrown out.
  Gone when every player is down, with the map, or when another is sent.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function plog(fmt, ...) log("Project 1794: " .. fmt, ...) end
local function clk() return state.enemyNow and state.enemyNow() or os.clock() end

local M = nil
local function plainModel()
    if M then return M end
    local ok, m = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_p1794.lua")
    if ok and type(m) == "table" and m.parts then M = m else plog("the model couldn't be read (%s)", tostring(m)) end
    return M
end
-- (build 387: the design's fitted picture over the whole model, as the Duster's - overkill_matprobe.lua)
local function model()
    local m = plainModel()
    return (m and state.fittedModel and state.fittedModel("p1794", m)) or m
end
local PARTS = { "middle", "rim_front", "rim_left", "rim_right", "canopy", "fan" }
local PILOT = { "BP_Character_Enemy_Soldier_Sergeant", "BP_Character_Enemy_Soldier_Base" }
local SND = {
    hum = "/Game/Audio/Cues/Vehicle/s_vehicle_basic_cue.s_vehicle_basic_cue",
    hit = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_damage_hull_cue.s_vehicle_tank_damage_hull_cue",
    die = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_destroy_cue.s_vehicle_tank_destroy_cue",
}
local MARK = "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtract_ripple_chargeUp.PFX_BrainExtract_ripple_chargeUp"
local SMOKE = "/Game/VFX/PFX/Destructions/Vehicle/PFX_afterburn_car_01.PFX_afterburn_car_01"
if state.bankAdd then pcall(state.bankAdd, MARK); pcall(state.bankAdd, SMOKE); for _, p in pairs(SND) do pcall(state.bankAdd, p) end end
local function snd(key, at, vol, pitch) if state.enemySound then pcall(state.enemySound, SND[key], at, vol, pitch) end end
local function fx(path, at, s) if state.playFx then local ok, c = pcall(state.playFx, path, at, s); return ok and c or nil end end

-- (build 393, Keaton: "1794 teleport power effect could use some love". Where it vanishes and
-- where it comes back: the jetpack's big shock wave with a swirl closing (out) or opening (in);
-- a vapour streak behind it through the pass. CFG.P1794_WARP_FX = false: as before)
local WARP_WAVE = "/Game/VFX/PFX/Gameplay/Jetpack/PFX_Dash_ShockWave_LVL2.PFX_Dash_ShockWave_LVL2"
local WARP_OUT = "/Game/VFX/PFX/Gameplay/MentalAbilities/Holobob/PFX_HolobobSwirl_end.PFX_HolobobSwirl_end"
local WARP_IN = "/Game/VFX/PFX/Gameplay/MentalAbilities/Holobob/PFX_HolobobSwirl_start.PFX_HolobobSwirl_start"
local STREAK = "/Game/VFX/PFX/Gameplay/Dash/PFX_Armquist_Charge_windTrail.PFX_Armquist_Charge_windTrail"
if state.bankAdd then for _, p in ipairs({ WARP_WAVE, WARP_OUT, WARP_IN, STREAK }) do pcall(state.bankAdd, p) end end
local function warp(at, inward)
    if CFG.P1794_WARP_FX == false or not at then return end
    fx(WARP_WAVE, at, CFG.P1794_WARP_SCALE or 1.6)
    local c = fx(inward and WARP_IN or WARP_OUT, at, 2.5)
    if c then OK.later(1.2, "p1794Warp" .. (inward and "In" or "Out"), function() if valid(c) then pcall(function() c:Deactivate() end) end end, true) end
    snd("hit", at, 0.9, inward and 1.6 or 0.6)
end

local P = nil
local HOVER = 600

local function players()
    local out = {}
    for _, pc in ipairs(state.allPCs and state.allPCs() or {}) do
        local p = valid(pc) and OK.getPawn(pc) or nil
        local ok, l = pcall(function() return p:K2_GetActorLocation() end)
        if valid(p) and ok and l and not (state.deadChar and state.deadChar(p)) then out[#out + 1] = { pc = pc, pawn = p, l = l } end
    end
    return out
end
local function groundUnder(x, y, z, ign)
    local gz = nil
    pcall(function()
        local hit = {}
        local ks = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        local ok = ks:LineTraceSingleForObjects(OK.getWorld(), { X = x, Y = y, Z = z }, { X = x, Y = y, Z = z - 50000 }, { 0 }, false, ign or {}, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        local hp = ok and (hit.ImpactPoint or hit.Location)
        if hp and type(hp.Z) == "number" then gz = hp.Z end
    end)
    return gz
end
local function release(a) (state.modelRelease or function(x) if valid(x) then pcall(function() x:K2_DestroyActor() end) end end)(a) end

local function clear(why)
    if not P then return end
    for _, a in ipairs(P.parts) do release(a) end
    if valid(P.pilot) and not P.pilotOut then pcall(function() P.pilot:K2_DestroyActor() end) end
    if state.shotWatch then state.shotWatch.p1794 = nil end
    plog("taken away (%s)", why)
    P = nil
end
OK.onWorldChange(function() P = nil; if state.shotWatch then state.shotWatch.p1794 = nil end end)
if state.onPlayersDown then state.onPlayersDown("Project 1794", function() if P then clear("every player is down") end end) end

local function onIt(l, pad)
    pad = pad or 0
    local dx, dy, dz = l.X - P.at.X, l.Y - P.at.Y, l.Z - P.at.Z
    return dx * dx + dy * dy < (560 + pad) ^ 2 and dz > -110 - pad and dz < 220 + pad
end
local function pilotOut()
    local a = P.pilot
    if not valid(a) or P.pilotOut then return end
    P.pilotOut = true
    if state.seatFree then state.seatFree(a, false) end
    pcall(function()
        local m = a.Mesh
        m:SetCollisionProfileName(FName("Ragdoll"))
        m:SetCollisionEnabled(3)
        m:SetAllBodiesSimulatePhysics(true)
        m:AddImpulse({ X = (math.random() - 0.5) * 800, Y = (math.random() - 0.5) * 800, Z = 1200 }, FName("None"), true)
    end)
end
local function damage(dmg, what, at)
    if not P or P.down or P.hp <= 0 then return end
    local now = clk()
    local mult = 1
    if P.brakeUntil and now < P.brakeUntil then mult = 2
    elseif P.boom and P.boom.phase == "pass" then mult = 0.25 end
    dmg = dmg * mult
    P.hp = P.hp - dmg
    P.hits = P.hits + 1
    if P.hits <= 8 or P.hp <= 0 then plog("hit by %s (-%.1f, %.0f of %.0f left)", tostring(what), dmg, math.max(0, P.hp), P.hpMax) end
    if os.clock() >= (P.hitSndAt or 0) then P.hitSndAt = os.clock() + 0.3; snd("hit", at, 0.9, 0.9) end
    if P.hp <= 0 then
        P.down = { at = now, phase = "smoke" }
        P.boom = nil
        P.smokeAt = 0
        plog("shot down")
    end
end

local function draw(name, hidden)
    local surf = P.M.parts[name]
    if not surf then return nil end
    local list = {}
    for paint, d in pairs(surf) do list[#list + 1] = { paint, d, P.mats[paint] } end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local ok, a, why = pcall(state.modelParts, list, "p1794 " .. name, false)
    if not ok then why = a; a = nil end
    if not valid(a) then plog("part %s couldn't be drawn (%s)", name, tostring(why)); return nil end
    P.parts[#P.parts + 1] = a
    if hidden then pcall(function() a:SetActorHiddenInGame(true) end) end
    return a
end
local function steps()
    local S = P.M.spots or {}
    local out = {}
    for _, name in ipairs(PARTS) do
        out[#out + 1] = function()
            local a = draw(name)
            if not a then if name == "middle" then clear("no middle") end return end
            if name == "middle" then
                P.root = a
                pcall(function() a:K2_SetActorLocationAndRotation(P.at, { Pitch = 0, Yaw = P.yaw, Roll = 0 }, false, {}, true) end)
                if state.enemyLoop then state.enemyLoop(SND.hum, a, CFG.P1794_HUM_VOLUME or 0.9, 0.8) end
                return
            end
            local rel = (name == "fan") and (S.fan or { X = 0, Y = 0, Z = -76 }) or { X = 0, Y = 0, Z = 0 }
            pcall(function() a:K2_AttachToComponent(P.root:K2_GetRootComponent(), FName("None"), 0, 0, 0, false) end)
            pcall(function() a:K2_GetRootComponent():K2_SetRelativeLocationAndRotation(rel, { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true) end)
            if name == "fan" then P.fan = a end
        end
    end
    for k = 1, 10 do out[#out + 1] = function() local a = draw("boom", true); if a then P.rings[#P.rings + 1] = { a = a } end end end
    out[#out + 1] = function()
        if not (state.spawnNpcAtQueued and valid(P.root)) then return end
        local mine = P
        local at = { X = P.at.X, Y = P.at.Y, Z = P.at.Z + 300 }
        local function seat(a)
            if not valid(a) then return false end
            if P ~= mine or P.down or not valid(P.root) then pcall(function() a:K2_DestroyActor() end) return true end
            -- (build 363: held in the cockpit every frame, not attached - see overkill_seats.lua)
            if not (state.seatHold and state.seatHold(a, P.root, (P.M.spots and P.M.spots.stand) or { X = -28, Y = 0, Z = 30 }, 0, "Project 1794 pilot")) then pcall(function() a:K2_DestroyActor() end) return true end
            P.pilot = a
            plog("pilot %s in the cockpit", OK.shortName(a) or "?")
            return true
        end
        state.spawnNpcAtQueued(PILOT[1], at, P.yaw, function(a) if not seat(a) then state.spawnNpcAtQueued(PILOT[2], at, P.yaw, seat) end end)
    end
    return out
end

function state.spawnP1794()
    if not state.modelParts then return false end
    local m = model()
    if not m then return false end
    local ps = players()
    if #ps == 0 then return false end
    OK.runGame("p1794Make", function()
        if P then clear("another was sent") end
        local p = ps[1]
        local yaw = 0
        pcall(function() if valid(p.pawn) then yaw = p.pawn:K2_GetActorRotation().Yaw end end)
        local y = math.rad(yaw)
        local at = { X = p.l.X + math.cos(y) * 6000, Y = p.l.Y + math.sin(y) * 6000, Z = p.l.Z + 2000 }
        P = { M = m, at = at, yaw = yaw + 180, parts = {}, rings = {}, mats = {}, hp = CFG.P1794_HP or 600, hits = 0,
              tgt = p, born = clk(), fanYaw = 0, ang = y + math.pi, boomAt = clk() + (CFG.P1794_FIRST or 10) }
        P.hpMax = P.hp
        for name, c in pairs(m.colours or {}) do
            local mid = state.paintMat and state.paintMat(c, name:find("^glow_") and 1 or nil)
            if mid then P.mats[name] = mid end
        end
        if m.fitted and state.fittedMats then state.fittedMats(m.fitted, P.mats) end
        P.todo = steps()
        plog("coming in, 60 m ahead of P1 (%d steps to draw)", #P.todo)
        state.shotWatch = state.shotWatch or {}
        state.shotWatch.p1794 = function(e, powerOf)
            if not (P and P.root and not P.down and e.mine and e.at) then return end
            if onIt(e.at) then damage((powerOf and powerOf(e.n) or 1) * (CFG.P1794_DAMAGE or 1.0), e.n, e.at) end
        end
    end)
    return true
end

OK.addTickJob("p1794Draw", 0.15, function()
    if not (P and P.todo and #P.todo > 0) then return end
    local f = table.remove(P.todo, 1)
    local ok, err = pcall(f)
    if not ok then plog("drawing stopped: %s", tostring(err)) end
    if P and #P.todo == 0 then plog("all drawn (%d parts)", #P.parts) end
end)

local function setAt(at, rot)
    P.at = at
    pcall(function() if valid(P.root) then P.root:K2_SetActorLocationAndRotation(at, rot or { Pitch = 0, Yaw = P.yaw, Roll = 0 }, false, {}, true) end end)
end

OK.addTickJob("p1794Fly", 0.02, function()
    if not (P and valid(P.root)) then return end
    local now = clk()
    local dt = math.min(0.05, now - (P.last or now))
    P.last = now
    if dt <= 0 then return end
    P.fanYaw = (P.fanYaw + 900 * dt) % 360
    if valid(P.fan) then pcall(function() P.fan:K2_GetRootComponent():K2_SetRelativeLocationAndRotation((P.M.spots or {}).fan or { X = 0, Y = 0, Z = -76 }, { Pitch = 0, Yaw = P.fanYaw, Roll = 0 }, false, {}, true) end) end
    local ps = players()
    -- the rings rolling down the line
    for _, r in ipairs(P.rings) do
        if r.t0 and now >= r.t0 then
            local f = (now - r.t0) / 1.1
            if f > 1 then r.t0 = nil; pcall(function() if valid(r.a) then r.a:SetActorHiddenInGame(true) end end)
            else
                local R = 200 + f * 700
                pcall(function()
                    r.a:K2_SetActorLocationAndRotation(r.at, { Pitch = 0, Yaw = r.yaw, Roll = 0 }, false, {}, true)
                    r.a:SetActorScale3D({ X = 1, Y = R / 100, Z = R / 100 })
                    -- (build 376: the drawn ring hidden - the game's sonic boom burst shows each one;
                    -- CFG.SOLID_RINGS = true: drawn as before)
                    r.a:SetActorHiddenInGame(CFG.SOLID_RINGS ~= true)
                end)
                if not r.hurt then
                    r.hurt = true
                    for _, p in ipairs(ps) do
                        local ux, uy = math.cos(math.rad(r.yaw)), math.sin(math.rad(r.yaw))
                        local dx, dy = p.l.X - r.at.X, p.l.Y - r.at.Y
                        local along, side = dx * ux + dy * uy, -dx * uy + dy * ux
                        local inAir = r.air and math.abs(p.l.Z - r.at.Z) < 600 or (not r.air and p.l.Z - r.at.Z < 700)
                        if math.abs(side) < 350 and math.abs(along) < 500 and inAir then
                            if state.gameDamage then pcall(state.gameDamage, p.pawn, CFG.P1794_BOOM_DAMAGE or 12, nil) end
                            if r.air then pcall(function() if valid(p.pawn) then p.pawn:LaunchCharacter({ X = -uy * side * 2, Y = ux * side * 2, Z = 400 }, true, true) end end) end
                        end
                    end
                end
            end
        end
    end
    if P.pk and not P.down then   -- (held or thrown with PK: no attack, seen again if it was going round)
        P.boom = nil
        pcall(function() P.root:SetActorHiddenInGame(false) end)
        return
    end
    if P.down then
        local d = P.down
        local t = now - d.at
        if d.phase ~= "wreck" and now >= (P.smokeAt or 0) then P.smokeAt = now + 0.3; fx(SMOKE, P.at, 1.0) end
        if d.phase == "smoke" then
            setAt({ X = P.at.X, Y = P.at.Y, Z = P.at.Z - 100 * dt }, { Pitch = 0, Yaw = P.yaw, Roll = math.sin(now * 6) * 6 })
            if t > 1.6 then d.phase = "drop"; d.vz = 0; pilotOut() end
        elseif d.phase == "drop" then
            d.vz = d.vz - 980 * dt
            local gz = groundUnder(P.at.X, P.at.Y, P.at.Z + 300, P.parts) or (P.at.Z - 1000)
            local z = P.at.Z + d.vz * dt
            local y = math.rad(P.yaw)
            local nx, ny = P.at.X + math.cos(y) * 1500 * dt, P.at.Y + math.sin(y) * 1500 * dt
            if z <= gz + 100 then d.phase = "plough"; d.t1 = now; d.from = { X = nx, Y = ny, Z = gz + 100 }; if state.bigBoom then pcall(state.bigBoom, d.from, 1.2) end end
            setAt({ X = nx, Y = ny, Z = math.max(z, gz + 100) }, { Pitch = -15, Yaw = P.yaw, Roll = 10 })
        elseif d.phase == "plough" then
            local f = math.min(1, (now - d.t1) / 1.5)
            local y = math.rad(P.yaw)
            local s = 1900 * (1 - (1 - f) * (1 - f))
            setAt({ X = d.from.X + math.cos(y) * s, Y = d.from.Y + math.sin(y) * s, Z = d.from.Z }, { Pitch = -6, Yaw = P.yaw, Roll = 8 })
            if now >= (d.dustAt or 0) then d.dustAt = now + 0.15; fx("/Game/VFX/PFX/Destructions/Vehicle/PFX_Grenade_Explosion.PFX_Grenade_Explosion", P.at, 0.5) end
            if f >= 1 then
                d.phase = "wreck"
                d.t2 = now
                snd("die", P.at, 1.0, 0.8)
                if state.bigBoom then pcall(state.bigBoom, P.at, 2.2) end
                -- breaks up: the rims thrown apart
                for _, a in ipairs(P.parts) do
                    pcall(function() a:K2_DetachFromActor(1, 1, 1) end)
                end
                local blk = state.wreckBlock and state.wreckBlock({ X = P.at.X, Y = P.at.Y, Z = P.at.Z - 100 }, P.yaw, 1000, 1000, 250)
                if blk then P.parts[#P.parts + 1] = blk end
                plog("crashed and broke up")
            end
        elseif t > 30 then clear("wreck gone") end
        return
    end
    if state.enemyPaused and state.enemyPaused() then return end
    if #ps == 0 then return end
    if now >= (P.pickAt or 0) and not P.boom then
        P.pickAt = now + 6
        local best, bd = nil, nil
        for _, p in ipairs(ps) do
            local dd = (p.l.X - P.at.X) ^ 2 + (p.l.Y - P.at.Y) ^ 2
            if not bd or dd < bd then best, bd = p, dd end
        end
        if best then P.tgt = best end
    end
    local T = nil
    pcall(function() if valid(P.tgt.pawn) then T = P.tgt.pawn:K2_GetActorLocation() end end)
    if not T then return end
    local vsUFO = (OK.nameOf(P.tgt.pawn) or ""):find("UFO", 1, true) ~= nil
    local B = P.boom
    if B then
        local t = now - B.t0
        if t < 1.7 then
            -- climbing away
            B.phase = "climb"
            local y = math.rad(B.awayYaw)
            setAt({ X = P.at.X + math.cos(y) * 2500 * dt, Y = P.at.Y + math.sin(y) * 2500 * dt, Z = P.at.Z + 900 * dt }, { Pitch = 15, Yaw = B.awayYaw, Roll = 0 })
        elseif t < 4.4 then
            B.phase = "line"
            if not B.line then
                -- the line, fixed now: through him, across the way it was going
                local ly = B.awayYaw + 90 + (math.random() - 0.5) * 60
                local u = { X = math.cos(math.rad(ly)), Y = math.sin(math.rad(ly)) }
                local gz = vsUFO and T.Z or (groundUnder(T.X, T.Y, T.Z + 200, P.parts) or (T.Z - 90))
                B.line = { c = { X = T.X, Y = T.Y, Z = gz }, u = u, yaw = ly, air = vsUFO }
                for k = -3, 3 do fx(MARK, { X = T.X + u.X * k * 900, Y = T.Y + u.Y * k * 900, Z = gz + 10 }, 2.2) end
                plog("sonic boom line shown%s", vsUFO and " (in the air, at a saucer)" or "")
                -- hidden while it goes round to the start of the line
                pcall(warp, { X = P.at.X, Y = P.at.Y, Z = P.at.Z }, false)
                pcall(function() P.root:SetActorHiddenInGame(true) end)
            end
            if t > 3.6 and not B.refreshed then
                B.refreshed = true
                for k = -3, 3 do fx(MARK, { X = B.line.c.X + B.line.u.X * k * 900, Y = B.line.c.Y + B.line.u.Y * k * 900, Z = B.line.c.Z + 10 }, 2.2) end
            end
        elseif t < 5.1 then
            -- the crossing: 200 m in 0.7 s at 6 m up, a ring left every 9 m
            B.phase = "pass"
            local L = B.line
            local f = (t - 4.4) / 0.7
            local s = (f - 0.5) * 20000
            local at = { X = L.c.X + L.u.X * s, Y = L.c.Y + L.u.Y * s, Z = L.c.Z + (L.air and 0 or HOVER) }
            if not B.warpedIn then
                B.warpedIn = true
                pcall(warp, at, true)
                if CFG.P1794_WARP_FX ~= false and state.playFx and valid(P.root) then
                    local okS, c = pcall(state.playFx, STREAK, nil, 3.0, P.root:K2_GetRootComponent())
                    if okS and c then local cc = c; OK.later(1.2, "p1794Streak", function() if valid(cc) then pcall(function() cc:Deactivate() end) end end, true) end
                end
            end
            pcall(function() P.root:SetActorHiddenInGame(false) end)
            setAt(at, { Pitch = 0, Yaw = L.yaw, Roll = 0 })
            P.yaw = L.yaw
            -- rings near the player's part of the line: ten, 9 m apart, round the middle
            if not B.ringsSet and f >= 0.5 then
                B.ringsSet = true
                for k = 1, 10 do
                    local r = P.rings[k]
                    if r then
                        local s2 = (k - 5.5) * 900
                        r.at = { X = L.c.X + L.u.X * s2, Y = L.c.Y + L.u.Y * s2, Z = L.c.Z + (L.air and 0 or 300) }
                        r.yaw = L.yaw
                        r.air = L.air
                        r.t0 = now + 0.7 + (k - 1) * 0.16
                        r.hurt = false
                        -- (build 363: the game's own sonic boom burst on each ring as it goes)
                        local at2, t2 = r.at, r.t0
                        if not r.air and state.wreckAt then OK.later(math.max(0, t2 - now), "p1794Wreck" .. k, function() pcall(state.wreckAt, at2, 150, false, "Project 1794's sonic boom") end, true) end
                        OK.later(math.max(0, t2 - now), "p1794BoomFx", function() fx("/Game/VFX/PFX/Gameplay/Weapons/PFX_SonicBoom_impact_base.PFX_SonicBoom_impact_base", at2, 2.0) end, true)
                    end
                end
                snd("die", at, 1.0, 1.8)
            end
        elseif t < 8.3 then
            -- braking and turning, belly glowing: hits count double
            B.phase = "brake"
            P.brakeUntil = B.t0 + 8.3
            local f = (t - 5.1) / 3.2
            local y = math.rad(P.yaw)
            local sp = 4000 * (1 - f)
            P.yaw = P.yaw + 120 * dt
            local gz = groundUnder(P.at.X, P.at.Y, P.at.Z + 500, P.parts) or (P.at.Z - HOVER)
            setAt({ X = P.at.X + math.cos(y) * sp * dt, Y = P.at.Y + math.sin(y) * sp * dt, Z = P.at.Z + ((gz + HOVER) - P.at.Z) * math.min(1, dt * 2) }, { Pitch = -20, Yaw = P.yaw, Roll = 0 })
        else
            P.boom = nil
            P.boomAt = now + (CFG.P1794_BOOM_EVERY or 10)
            P.ang = math.atan(P.at.Y - T.Y, P.at.X - T.X)
        end
        return
    end
    -- circling him, about 6 m over the ground (at a saucer's height against one)
    P.ang = P.ang + dt * 0.25
    local R = CFG.P1794_RANGE or 2500
    local want = { X = T.X + math.cos(P.ang) * R, Y = T.Y + math.sin(P.ang) * R }
    if not P.gz or now >= (P.gzAt or 0) then P.gzAt = now + 0.15; P.gz = groundUnder(P.at.X, P.at.Y, P.at.Z + 3000, P.parts) end
    local wz = (P.gz or (T.Z - 90)) + HOVER
    if vsUFO then wz = math.max(wz, T.Z) end
    local mx, my, mz = want.X - P.at.X, want.Y - P.at.Y, wz - P.at.Z
    local md = math.sqrt(mx * mx + my * my + mz * mz)
    local top = (CFG.P1794_SPEED or 1800) * dt
    local k = md > top and top / md or 1
    local face = math.deg(math.atan(T.Y - P.at.Y, T.X - P.at.X))
    if state.wallXY and k > 0 then
        local wx, wy, blocked = state.wallXY("Project 1794", P.at, P.at.X + mx * k, P.at.Y + my * k, 650, P.parts, 0)
        if blocked then mx, my, mz = (wx - P.at.X) / k, (wy - P.at.Y) / k, math.max(mz, 900 * dt / k) end
    end
    P.yaw = P.yaw + math.max(-80 * dt, math.min(80 * dt, ((face - P.yaw + 540) % 360) - 180))
    setAt({ X = P.at.X + mx * k, Y = P.at.Y + my * k, Z = P.at.Z + mz * k + math.sin(now * 1.5) * 10 * dt }, { Pitch = 0, Yaw = P.yaw, Roll = math.sin(now) * 4 })
    if valid(P.pilot) and now >= (P.aimAt or 0) then P.aimAt = now + 1; pcall(function() P.pilot:SetCurrentTarget(P.tgt.pawn) end) end
    if #P.todo == 0 and now >= P.boomAt and now - P.born > 6 then
        P.boom = { t0 = now, awayYaw = math.deg(math.atan(P.at.Y - T.Y, P.at.X - T.X)) }
        plog("sonic boom: climbing away")
    end
end)

OK.addTickJob("p1794Threats", 0.1, function()
    if not (P and P.root and not P.down) or (state.enemyPaused and state.enemyPaused()) then return end
    for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
        local okL, l = pcall(function() return v:K2_GetActorLocation() end)
        if okL and l and onIt(l, 200) and os.clock() >= (P.carAt or 0) then
            local sp = 0
            pcall(function() local u = v:GetVelocity(); sp = math.sqrt(u.X * u.X + u.Y * u.Y + u.Z * u.Z) end)
            if sp > (CFG.HELI_CAR_SPEED or 700) then P.carAt = os.clock() + 1; damage(CFG.P1794_CAR_DAMAGE or 150, "a thrown car", l) end
        end
    end
    for _, p in ipairs(players()) do
        local okH, h = pcall(state.pkHeldOf or function() return nil end, p.pawn)
        if okH and valid(h) and os.clock() >= (P.pkAt or 0) then
            local okL, l = pcall(function() return h:K2_GetActorLocation() end)
            if okL and l and onIt(l, 150) then P.pkAt = os.clock() + 0.5; damage(25, "PK", l) end
        end
    end
end)

state.ourEnemies = state.ourEnemies or {}
state.ourEnemies.p1794 = function()
    if not (P and P.hp and P.hp > 0 and P.at and not P.down) then return nil end
    return { { n = "Project 1794", f = P.hp / P.hpMax, l = P.at, x = P } }
end
plog("ready")
-- (build 366: PK lifts and throws it - overkill_pkvehicles.lua)
state.pkReg = state.pkReg or {}
state.pkReg.p1794 = function()
    if not (P and valid(P.root) and not P.down and #P.todo == 0) then return nil end
    return { { key = "p1794", name = "Project 1794", r = 600, root = P.root, flag = P, ign = P.parts, heavy = CFG.PK_HEAVY_P1794 or 0.7,   -- (build 373: the boss - heavy, but it lifts)
        get = function() return P and P.at end,
        set = function(p) if P then P.at = { X = p.X, Y = p.Y, Z = p.Z }; P.boom = nil end end,
        hurt = function(d, w, at) damage(d, w, at) end,
        hpMax = function() return P.hpMax end } }
end

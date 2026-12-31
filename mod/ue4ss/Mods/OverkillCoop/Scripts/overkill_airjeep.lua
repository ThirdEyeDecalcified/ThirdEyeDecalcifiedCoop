--[[
  FLYING JEEP (build 361, round 6) - sent from the Spawn page's modded enemies

  Our own flying jeep after the Army's 1958 test craft (model_airjeep.lua, secret test craft
  design): two ducted fans, front and back, and two of the game's own soldiers standing in it with
  their own guns. It hovers 2.5 m up and keeps 12-18 m from its target.

  WIND TRAP (its signature): it tips its nose down to 75 degrees over 0.9 s and, from 1.3 s, PULLS
  the player it's aiming at towards it (3.5 m/s, within 18 m, in front of it) for at most 3 s -
  only that player, through their own body. A jump or the jetpack breaks the pull. By 5.0 s it has
  swung its belly round and BLOWS them away (about 15 m) until 6.8 s. CFG.AIRJEEP_PULL = false: the
  push only.
  JAMMED: anything thrown (a car, anything held with PK) that touches a duct stops that fan: it
  spins down for 2.7 s and the jeep blows up. Shots wear it down too.
  A player in the saucer: push only - it gets beside the saucer and shoves it off its aim.
  Gone when every player is down, with the map, or when another is sent.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function jlog(fmt, ...) log("Flying jeep: " .. fmt, ...) end
local function clk() return state.enemyNow and state.enemyNow() or os.clock() end

local M = nil
local function plainModel()
    if M then return M end
    local ok, m = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_airjeep.lua")
    if ok and type(m) == "table" and m.parts then M = m else jlog("the model couldn't be read (%s)", tostring(m)) end
    return M
end
-- (build 387: the design's fitted picture over the whole model, as the Duster's - overkill_matprobe.lua)
local function model()
    local m = plainModel()
    return (m and state.fittedModel and state.fittedModel("airjeep", m)) or m
end
local CREW = { "BP_Character_Enemy_Soldier_Base", "BP_Character_Enemy_Soldier_Sergeant" }
local SND = {
    hum = "/Game/Audio/Cues/Vehicle/s_vehicle_basic_cue.s_vehicle_basic_cue",
    hit = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_damage_hull_cue.s_vehicle_tank_damage_hull_cue",
    die = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_destroy_cue.s_vehicle_tank_destroy_cue",
}
if state.bankAdd then for _, p in pairs(SND) do pcall(state.bankAdd, p) end end
local function snd(key, at, vol, pitch) if state.enemySound then pcall(state.enemySound, SND[key], at, vol, pitch) end end

local J = nil
local HOVER = 250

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
    if not J then return end
    for _, a in ipairs(J.parts) do release(a) end
    for _, c in ipairs(J.crew) do if valid(c.a) and not c.off then pcall(function() c.a:K2_DestroyActor() end) end end
    if state.shotWatch then state.shotWatch.airjeep = nil end
    jlog("taken away (%s)", why)
    J = nil
end
OK.onWorldChange(function() J = nil; if state.shotWatch then state.shotWatch.airjeep = nil end end)
if state.onPlayersDown then state.onPlayersDown("flying jeep", function() if J then clear("every player is down") end end) end

local function toWorld(sp)
    local y = math.rad(J.yaw)
    return { X = J.at.X + math.cos(y) * sp.X - math.sin(y) * sp.Y, Y = J.at.Y + math.sin(y) * sp.X + math.cos(y) * sp.Y, Z = J.at.Z + sp.Z }
end
local function onIt(l, pad)
    pad = pad or 0
    local y = math.rad(J.yaw)
    local dx, dy = l.X - J.at.X, l.Y - J.at.Y
    local fx, sy = math.cos(y) * dx + math.sin(y) * dy, -math.sin(y) * dx + math.cos(y) * dy
    return math.abs(fx) < 380 + pad and math.abs(sy) < 150 + pad and math.abs(l.Z - J.at.Z) < 170 + pad
end
local function boom(why)
    if J.dead then return end
    J.dead = clk()
    J.trap = nil
    for _, c in ipairs(J.crew) do
        if valid(c.a) and not c.off then
            c.off = true
            if state.seatFree then state.seatFree(c.a, true) end
        end
    end
    snd("die", J.at, 1.0, 1.0)
    if state.bigBoom then pcall(state.bigBoom, J.at, 1.6) end
    for _, w in ipairs(J.winds) do if valid(w) then pcall(function() w:SetActorHiddenInGame(true) end) end end
    jlog("blew up (%s)", why)
end
local function damage(dmg, what, at)
    if not J or J.dead or J.hp <= 0 then return end
    J.hp = J.hp - dmg
    J.hits = J.hits + 1
    if J.hits <= 8 or J.hp <= 0 then jlog("hit by %s (-%.1f, %.0f of %.0f left)", tostring(what), dmg, math.max(0, J.hp), J.hpMax) end
    if os.clock() >= (J.hitSndAt or 0) then J.hitSndAt = os.clock() + 0.3; snd("hit", at, 0.9, 1.2) end
    if J.hp <= 0 then boom("shot down") end
end

local function draw(name)
    local surf = J.M.parts[name]
    if not surf then return nil end
    local list = {}
    for paint, d in pairs(surf) do list[#list + 1] = { paint, d, J.mats[paint] } end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local ok, a, why = pcall(state.modelParts, list, "flying jeep " .. name, false)
    if not ok then why = a; a = nil end
    if not valid(a) then jlog("part %s couldn't be drawn (%s)", name, tostring(why)); return nil end
    J.parts[#J.parts + 1] = a
    return a
end
local function hang(a, parent, rel, rot)
    if not (valid(a) and valid(parent)) then return end
    pcall(function() a:K2_AttachToComponent(parent:K2_GetRootComponent(), FName("None"), 0, 0, 0, false) end)
    pcall(function() a:K2_GetRootComponent():K2_SetRelativeLocationAndRotation(rel or { X = 0, Y = 0, Z = 0 }, rot or { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true) end)
end

local function steps()
    local S = J.M.spots or {}
    local out = {}
    out[#out + 1] = function()
        J.root = draw("middle")
        if not J.root then clear("no middle") return end
        pcall(function() J.root:K2_SetActorLocationAndRotation(J.at, { Pitch = 0, Yaw = J.yaw, Roll = 0 }, false, {}, true) end)
        if state.enemyLoop then state.enemyLoop(SND.hum, J.root, CFG.AIRJEEP_HUM_VOLUME or 0.8, 1.7) end
    end
    for k, name in ipairs({ "duct_front", "duct_back" }) do
        out[#out + 1] = function()
            local sp = (S.ducts or {})[k] or { X = 0, Y = 0, Z = 0 }
            local d = draw(name)
            hang(d, J.root, sp, { Pitch = k == 1 and 8 or -8, Yaw = 0, Roll = 0 })
            J.ducts[k] = { a = d, rel = sp }
        end
        out[#out + 1] = function()
            local f = draw("fan")
            if J.ducts[k] then hang(f, J.ducts[k].a, S.fan or { X = 0, Y = 0, Z = 12 }) end
            J.fans[k] = { a = f, yaw = 0, rate = k == 1 and 1500 or -1500 }
        end
        out[#out + 1] = function()
            local w = draw("wind")
            if w then pcall(function() w:SetActorHiddenInGame(true) end); J.winds[k] = w end
        end
    end
    for k, sp in ipairs(S.stand or {}) do
        out[#out + 1] = function()
            if not (state.spawnNpcAtQueued and valid(J.root)) then return end
            local mine = J
            local at = { X = J.at.X, Y = J.at.Y, Z = J.at.Z + 300 }
            local function seat(a)
                if not valid(a) then return false end
                if J ~= mine or J.dead or not valid(J.root) then pcall(function() a:K2_DestroyActor() end) return true end
                -- (build 363: held on his seat every frame, not attached - see overkill_seats.lua)
                if not (state.seatHold and state.seatHold(a, J.root, sp, 0, "Flying jeep crew " .. k)) then pcall(function() a:K2_DestroyActor() end) return true end
                J.crew[#J.crew + 1] = { a = a }
                jlog("crew %d: %s on board", k, OK.shortName(a) or "?")
                if k == 1 and CFG.AIRJEEP_DRIVER ~= false then pcall(state.airjeepDriver, a, mine) end
                return true
            end
            state.spawnNpcAtQueued(CREW[1], at, J.yaw, function(a) if not seat(a) then state.spawnNpcAtQueued(CREW[2], at, J.yaw, seat) end end)
        end
    end
    return out
end

function state.spawnAirJeep()
    if not state.modelParts then return false end
    local m = model()
    if not m then return false end
    local ps = players()
    if #ps == 0 then return false end
    OK.runGame("airjeepMake", function()
        if J then clear("another was sent") end
        local p = ps[1]
        local yaw = 0
        pcall(function() yaw = p.pawn:K2_GetActorRotation().Yaw end)
        local y = math.rad(yaw)
        local at = { X = p.l.X + math.cos(y) * 3000, Y = p.l.Y + math.sin(y) * 3000, Z = p.l.Z }
        local gz = groundUnder(at.X, at.Y, at.Z + 3000)
        at.Z = (gz or (p.l.Z - 90)) + HOVER
        J = { M = m, at = at, yaw = yaw + 180, parts = {}, crew = {}, ducts = {}, fans = {}, winds = {}, mats = {}, hp = CFG.AIRJEEP_HP or 180, hits = 0,
              tgt = p, born = clk(), pitch = 0, trapAt = clk() + (CFG.AIRJEEP_FIRST or 8) }
        J.hpMax = J.hp
        for name, c in pairs(m.colours or {}) do
            local mid = state.paintMat and state.paintMat(c, name:find("^glow_") and 1 or nil)
            if mid then J.mats[name] = mid end
        end
        if m.fitted and state.fittedMats then state.fittedMats(m.fitted, J.mats) end
        J.todo = steps()
        jlog("coming in, 30 m ahead of P1 (%d steps to draw)", #J.todo)
        state.shotWatch = state.shotWatch or {}
        state.shotWatch.airjeep = function(e, powerOf)
            if not (J and J.root and not J.dead and e.mine and e.at) then return end
            if onIt(e.at) then damage((powerOf and powerOf(e.n) or 1) * (CFG.AIRJEEP_DAMAGE or 1.0), e.n, e.at) end
        end
    end)
    return true
end

OK.addTickJob("airjeepDraw", 0.15, function()
    if not (J and J.todo and #J.todo > 0) then return end
    local f = table.remove(J.todo, 1)
    local ok, err = pcall(f)
    if not ok then jlog("drawing stopped: %s", tostring(err)) end
    if J and #J.todo == 0 then jlog("all drawn (%d parts)", #J.parts) end
end)

-- the wind from a duct to him: stretched to the gap, rolled about its length
local function windTo(k, to, now)
    local w = J.winds[k]
    local d = J.ducts[k]
    if not (valid(w) and d) then return end
    local from = toWorld(d.rel)
    local dx, dy, dz = to.X - from.X, to.Y - from.Y, to.Z - from.Z
    local L = math.max(100, math.sqrt(dx * dx + dy * dy + dz * dz))
    pcall(function()
        w:K2_SetActorLocationAndRotation(from, { Pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy))), Yaw = math.deg(math.atan(dy, dx)), Roll = (now * 400) % 360 }, false, {}, true)
        w:SetActorScale3D({ X = L / 100, Y = 1, Z = 1 })
        w:SetActorHiddenInGame(CFG.SOLID_WIND ~= true)
    end)
    -- (build 376: the drawn wind looked like solid white bands, so the game's wind trail took
    -- over - but a trail made standing still shows nothing: Keaton saw "no effects when using
    -- sucking powers on crypto". Build 390: smoke puffs running from him up to each duct, a
    -- drain ripple on him and a dust ring at his feet when it starts. CFG.SOLID_WIND = true: bands)
    J.windFx = J.windFx or {}
    if CFG.SOLID_WIND ~= true and state.playFx and now >= (J.windFx[k] or 0) then
        J.windFx[k] = now + (CFG.AIRJEEP_PUFF_EVERY or 0.12)
        local f = (now * 1.4 + k * 0.5) % 1   -- (marching from him toward the duct)
        local p = { X = to.X - dx * f, Y = to.Y - dy * f, Z = to.Z - dz * f }
        local ok, c = pcall(state.playFx, "/Game/VFX/PFX/Gameplay/Misc/PFX_Probe_Smoke_01.PFX_Probe_Smoke_01", p, CFG.AIRJEEP_PUFF_SCALE or 1.6)
        if ok and c then OK.later(0.6, "jeepWind" .. k .. "_" .. math.floor(now * 20), function() if valid(c) then pcall(function() c:Deactivate() end) end end, true) end
        if k == 1 and now >= (J.drainFx or 0) then
            J.drainFx = now + 0.8
            local okR, r = pcall(state.playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/UFO_Drain/PFX_UFODRAIN_ripple_TargetDrain.PFX_UFODRAIN_ripple_TargetDrain", to, 1.2)
            if okR and r then OK.later(0.75, "jeepDrain" .. math.floor(now * 10), function() if valid(r) then pcall(function() r:Deactivate() end) end end, true) end
            if not J.dustSaid or now - J.dustSaid > 3 then
                J.dustSaid = now
                pcall(state.playFx, "/Game/VFX/PFX/Destructions/Buildings/Phase_3/PFX_smokeWave_circle_01_small_chickenCoop.PFX_smokeWave_circle_01_small_chickenCoop", { X = to.X, Y = to.Y, Z = to.Z - 80 }, 0.5)
            end
        end
    end
end
-- (build 390, Keaton: "someone needs to be driving it". Crew 1 sits at the wheel in the game's
-- car-driver pose (made for the soldiers' skeleton), his hips put on the seat once the pose has
-- taken; if the pose isn't loaded he stands at the wheel as before. CFG.AIRJEEP_DRIVER = false: off)
local DRIVE = "/Game/Animation/Characters/_human_animations/male/drive/M_car_driver_drive.M_car_driver_drive"
if state.bankAdd then pcall(state.bankAdd, DRIVE) end
function state.airjeepDriver(a, mine)
    local anim = StaticFindObject(DRIVE)
    if not valid(anim) then pcall(function() LoadAsset(DRIVE) end); anim = StaticFindObject(DRIVE) end
    if not valid(anim) then jlog("driver: the driving pose isn't loaded - he stands at the wheel"); return end
    local fits = false
    pcall(function() fits = OK.keyOf(a.Mesh.SkeletalMesh.Skeleton) == OK.keyOf(anim.Skeleton) end)
    if not fits and CFG.AIRJEEP_ANY_POSE ~= true then jlog("driver: the pose is for another skeleton - he stands at the wheel"); return end
    pcall(function() a.Mesh.VisibilityBasedAnimTickOption = 0 end)
    if not pcall(function() a.Mesh:PlayAnimation(anim, true) end) then jlog("driver: the pose wouldn't play"); return end
    local seats = (J.M.spots and J.M.spots.seats) or {}
    local sp = seats[1] or { X = -14, Y = -42, Z = 60 }
    -- (first at the seat with his feet on it; 0.6 s on, moved so his hips are on it)
    if state.seatHold then state.seatHold(a, J.root, { X = sp.X, Y = sp.Y, Z = sp.Z - 45 }, 0, "Flying jeep driver") end
    OK.later(0.6, "jeepDriverFit", function()
        if J ~= mine or not valid(a) or not valid(J.root) or J.dead then return end
        local hip, at = nil, nil
        pcall(function() at = a:K2_GetActorLocation() end)
        for _, b in ipairs({ "pelvis", "Pelvis", "hips", "Hips" }) do
            local ok, l = pcall(function() return a.Mesh:GetSocketLocation(FName(b)) end)
            if ok and l and type(l.X) == "number" and (l.X ~= 0 or l.Y ~= 0 or l.Z ~= 0) then hip = l break end
        end
        if not (hip and at) then jlog("driver: at the wheel (no hip bone to fit)"); return end
        local hh = 92
        pcall(function() hh = a.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
        local down = hip.Z - at.Z   -- (hips above the actor's middle)
        state.seatHold(a, J.root, { X = sp.X, Y = sp.Y, Z = sp.Z - hh - down + (CFG.AIRJEEP_SEAT_UP or 0) }, 0, "Flying jeep driver")
        jlog("driver: at the wheel, sitting (hips %.0f cm off his middle)", down)
    end, true)
end
local function windsOff() for _, w in pairs(J.winds) do if valid(w) then pcall(function() w:SetActorHiddenInGame(true) end) end end end

OK.addTickJob("airjeepFly", 0.02, function()
    if not (J and valid(J.root)) then return end
    local now = clk()
    local dt = math.min(0.05, now - (J.last or now))
    J.last = now
    if dt <= 0 then return end
    -- the fans (a jammed one spins down)
    for k, f in pairs(J.fans) do
        local rate = f.rate
        if J.jam and J.jam.k == k then rate = rate * math.max(0, 1 - (now - J.jam.t) / 2.7) end
        f.yaw = (f.yaw + rate * dt) % 360
        if valid(f.a) then pcall(function() f.a:K2_GetRootComponent():K2_SetRelativeLocationAndRotation((J.M.spots or {}).fan or { X = 0, Y = 0, Z = 12 }, { Pitch = 0, Yaw = f.yaw, Roll = 0 }, false, {}, true) end) end
    end
    if J.jam and not J.dead and now - J.jam.t >= 2.7 then boom("a fan jammed") end
    if J.pk and not J.dead then J.trap = nil; windsOff(); return end   -- (held or thrown with PK)
    -- (build 373, Keaton: some "should stop moving when the soldiers inside die". An open
    -- vehicle with nobody left aboard settles to the ground and sits there - still PK-able, still
    -- something to shoot. CFG.EMPTY_VEHICLES_STOP = false: it carries on as before)
    if not J.empty and not J.dead and CFG.EMPTY_VEHICLES_STOP ~= false and #J.todo == 0 and #J.crew > 0 then
        local left = 0
        for _, c in ipairs(J.crew) do if valid(c.a) and not c.off and not (state.deadChar and state.deadChar(c.a)) then left = left + 1 end end
        if left == 0 then J.empty = true; J.trap = nil; windsOff(); log("Flying jeep: nobody left aboard - it settles and stops") end
    end
    if J.empty and not J.dead then
        if not J.gz or now >= (J.gzAt or 0) then J.gzAt = now + 0.2; J.gz = groundUnder(J.at.X, J.at.Y, J.at.Z + 600, J.parts) end
        local gz = J.gz or (J.at.Z - 100)
        J.at = { X = J.at.X, Y = J.at.Y, Z = J.at.Z + ((gz + 40) - J.at.Z) * math.min(1, dt * 2) }
        pcall(function() J.root:K2_SetActorLocationAndRotation(J.at, { Pitch = 0, Yaw = J.yaw, Roll = 0 }, false, {}, true) end)
        return
    end
    if J.dead then
        local t = now - J.dead
        if not J.landed then
            J.vz = (J.vz or 0) - 980 * dt
            local gz = J.gz or (J.at.Z - HOVER)
            J.at.Z = math.max(gz + 60, J.at.Z + J.vz * dt)
            if J.at.Z <= gz + 61 then
                J.landed = true
                local blk = state.wreckBlock and state.wreckBlock({ X = J.at.X, Y = J.at.Y, Z = gz }, J.yaw, 750, 290, 150)
                if blk then J.parts[#J.parts + 1] = blk; J.block = blk end
            end
            pcall(function() J.root:K2_SetActorLocationAndRotation(J.at, { Pitch = 10, Yaw = J.yaw, Roll = 20 }, false, {}, true) end)
        end
        if t > (CFG.AIRJEEP_WRECK_SECONDS or 15) then clear("wreck gone") end
        return
    end
    if state.enemyPaused and state.enemyPaused() then return end
    local ps = players()
    if #ps == 0 then return end
    if now >= (J.pickAt or 0) and not J.trap then
        J.pickAt = now + 6
        local best, bd = nil, nil
        for _, p in ipairs(ps) do
            local dd = (p.l.X - J.at.X) ^ 2 + (p.l.Y - J.at.Y) ^ 2
            if not bd or dd < bd then best, bd = p, dd end
        end
        if best then J.tgt = best end
    end
    local T = nil
    pcall(function() if valid(J.tgt.pawn) then T = J.tgt.pawn:K2_GetActorLocation() end end)
    if not T then return end
    local vsUFO = (OK.nameOf(J.tgt.pawn) or ""):find("UFO", 1, true) ~= nil
    local dx, dy = T.X - J.at.X, T.Y - J.at.Y
    local d = math.max(1, math.sqrt(dx * dx + dy * dy))
    local face = math.deg(math.atan(dy, dx))
    local wantPitch, wantYaw = 0, face
    local want = nil
    local Tr = J.trap
    if Tr then
        local t = now - Tr.t0
        -- nose down to 75 over 0.9 s; belly swung round by 5.0 s; level again after 6.8 s
        if t < 4.2 then wantPitch = -75 * math.min(1, t / 0.9)
        elseif t < 5.0 then wantPitch = -75 + 150 * (t - 4.2) / 0.8
        elseif t < 6.8 then wantPitch = 75
        else wantPitch = 0 end
        -- the pull: from 1.3 s, at most 3 s, until he breaks it
        local pullOn = not vsUFO and CFG.AIRJEEP_PULL ~= false and t >= 1.3 and t < math.min(4.2, 1.3 + 3) and not Tr.broken
        if pullOn then
            local V = { X = 0, Y = 0, Z = 0 }
            pcall(function() if valid(J.tgt.pawn) then V = J.tgt.pawn:GetVelocity() end end)
            local inFront = (math.cos(math.rad(J.yaw)) * dx + math.sin(math.rad(J.yaw)) * dy) / d > 0.5
            if V.Z > 250 or d > (CFG.AIRJEEP_PULL_REACH or 1800) or not inFront then
                Tr.broken = true
                jlog("pull broken (%s)", V.Z > 250 and "a jump" or "out of reach")
            elseif now >= (Tr.pullAt or 0) then
                Tr.pullAt = now + 0.1
                local sp = CFG.AIRJEEP_PULL_SPEED or 350
                pcall(function() if valid(J.tgt.pawn) then J.tgt.pawn:LaunchCharacter({ X = -dx / d * sp, Y = -dy / d * sp, Z = 0 }, true, false) end end)
                if not Tr.saidPull then Tr.saidPull = true; jlog("pulling a player in") end
            end
            windTo(1, T, now); windTo(2, T, now)
        elseif t >= 5.0 and t < 6.8 then
            if not Tr.pushed then
                Tr.pushed = true
                local sp = CFG.AIRJEEP_PUSH or 1500
                pcall(function() if valid(J.tgt.pawn) then J.tgt.pawn:LaunchCharacter({ X = dx / d * sp, Y = dy / d * sp, Z = 600 }, true, true) end end)
                jlog("blows a player away")
            end
            windTo(1, T, now); windTo(2, T, now)
        else windsOff() end
        if t >= 7.4 then J.trap = nil; J.trapAt = now + (CFG.AIRJEEP_TRAP_EVERY or 9); windsOff() end
        want = { X = J.at.X, Y = J.at.Y }
    else
        -- 12-18 m from him (beside a saucer, at its height)
        local R = vsUFO and 1200 or (CFG.AIRJEEP_RANGE or 1500)
        want = { X = T.X - dx / d * R, Y = T.Y - dy / d * R }
        if now >= J.trapAt and #J.todo == 0 and d < (CFG.AIRJEEP_PULL_REACH or 1800) - 100 then
            J.trap = { t0 = now }
            jlog("wind trap%s", vsUFO and " (push only, at a saucer)" or "")
        end
    end
    local mx, my = want.X - J.at.X, want.Y - J.at.Y
    local md = math.sqrt(mx * mx + my * my)
    local sp = (CFG.AIRJEEP_SPEED or 900) * dt
    local nx, ny = J.at.X, J.at.Y
    if md > sp then nx, ny = J.at.X + mx / md * sp, J.at.Y + my / md * sp else nx, ny = want.X, want.Y end
    if state.wallXY then nx, ny = state.wallXY("flying jeep", J.at, nx, ny, 400, J.parts, 0) end
    if not J.gz or now >= (J.gzAt or 0) then J.gzAt = now + 0.1; J.gz = groundUnder(nx, ny, J.at.Z + 800, J.parts) end
    local hz = (J.gz or (J.at.Z - HOVER)) + HOVER
    if vsUFO then hz = math.max(hz, T.Z) end
    J.at = { X = nx, Y = ny, Z = J.at.Z + (hz - J.at.Z) * math.min(1, dt * 3) + math.sin(now * 2) * 8 * dt }
    local dyaw = ((wantYaw - J.yaw + 540) % 360) - 180
    J.yaw = J.yaw + math.max(-70 * dt, math.min(70 * dt, dyaw))
    J.pitch = J.pitch + (wantPitch - J.pitch) * math.min(1, dt * 5)
    pcall(function() J.root:K2_SetActorLocationAndRotation(J.at, { Pitch = J.pitch, Yaw = J.yaw, Roll = 0 }, false, {}, true) end)
    for _, c in ipairs(J.crew) do
        if valid(c.a) and not c.off and now >= (c.aimAt or 0) then c.aimAt = now + 1; pcall(function() c.a:SetCurrentTarget(J.tgt.pawn) end) end
    end
end)

-- a thrown car or anything held with PK: on a duct it jams that fan; on the middle it hurts
OK.addTickJob("airjeepThreats", 0.1, function()
    if not (J and J.root and not J.dead) or (state.enemyPaused and state.enemyPaused()) then return end
    local things = {}
    for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
        local sp = 0
        pcall(function() local u = v:GetVelocity(); sp = math.sqrt(u.X * u.X + u.Y * u.Y + u.Z * u.Z) end)
        if sp > 400 then things[#things + 1] = v end
    end
    for _, p in ipairs(players()) do
        local okH, h = pcall(state.pkHeldOf or function() return nil end, p.pawn)
        if okH and valid(h) then things[#things + 1] = h end
    end
    for _, v in ipairs(things) do
        local okL, l = pcall(function() return v:K2_GetActorLocation() end)
        if okL and l then
            for k, dct in ipairs(J.ducts) do
                local w = toWorld(dct.rel)
                if not J.jam and (l.X - w.X) ^ 2 + (l.Y - w.Y) ^ 2 + (l.Z - w.Z) ^ 2 < (CFG.AIRJEEP_JAM_REACH or 220) ^ 2 then
                    J.jam = { k = k, t = clk() }
                    J.trap = nil
                    windsOff()
                    jlog("%s fan jammed", k == 1 and "front" or "back")
                end
            end
            if onIt(l, 100) and os.clock() >= (J.hitAt or 0) then J.hitAt = os.clock() + 1; damage(60, "something thrown", l) end
        end
    end
end)

state.ourEnemies = state.ourEnemies or {}
state.ourEnemies.airjeep = function()
    if not (J and J.hp and J.hp > 0 and J.at and not J.dead) then return nil end
    return { { n = "Flying jeep", f = J.hp / J.hpMax, l = J.at, x = J } }
end
jlog("ready")
-- (build 366: PK lifts and throws it - overkill_pkvehicles.lua)
state.pkReg = state.pkReg or {}
state.pkReg.airjeep = function()
    if J and valid(J.root) and J.dead and J.landed and #J.todo == 0 and state.pkWreck then
    -- (build 384: its wreck can be lifted too)
    return { state.pkWreck and state.pkWreck({ key = "airjeep", name = "flying jeep", r = 400, root = J.root, flag = J, ign = J.parts, heavy = CFG.PK_HEAVY_AIRJEEP or 0.15,
        extra = { J.block }, onLand = function() if J and J.dead then J.dead = clk() end end,
        get = function() return J and J.at end, set = function(p) if J then J.at = { X = p.X, Y = p.Y, Z = p.Z } end end }) or nil }
    end
    if not (J and valid(J.root) and not J.dead and #J.todo == 0) then return nil end
    return { { key = "airjeep", name = "flying jeep", r = 400, root = J.root, flag = J, ign = J.parts, heavy = CFG.PK_HEAVY_AIRJEEP or 0.15,
        get = function() return J and J.at end,
        set = function(p) if J then J.at = { X = p.X, Y = p.Y, Z = p.Z }; J.trap = nil end end,
        hurt = function(d, w, at) damage(d, w, at) end,
        hpMax = function() return J.hpMax end } }
end

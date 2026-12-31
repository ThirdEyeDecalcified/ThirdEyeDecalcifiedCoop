--[[
  M50 ONTOS (build 357, round 5) - sent from the Spawn page's modded enemies

  Our own tiny 1950s tank with six big recoilless guns (model_ontos.lua, from the army vehicles
  design thread). It drives to 25-40 m from its target; its turret turns only 40 degrees each
  way, so it turns its whole hull to aim.

  SIX-GUN SLAM (its signature): a tracer from the spotting gun marks the target's spot - 1.5 s
  of warning - then all six fire together, the tank hops back a metre, and the shells land round
  the mark. Two shock rings roll out from it to 11 m, 0.35 s apart; they only hurt someone on
  the ground (a jump or the jetpack clears them). The back blast hurts anyone behind it, to 5 m.
  Then it is EMPTY for 4 s while its two loaders - the game's own soldiers, standing behind
  it - reload. Kill or take both and it can never fire again.
  A player in the saucer: the guns tip up and the six go up as a spread at it, no rings.
  Shot down (shots, a thrown car, PK): an ordinary vehicle blast, a solid wreck.
  Gone when every player is down, with the map, or when another is sent.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function olog(fmt, ...) log("Ontos: " .. fmt, ...) end
local function clk() return state.enemyNow and state.enemyNow() or os.clock() end

local M = nil
local function plainModel()
    if M then return M end
    local ok, m = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_ontos.lua")
    if ok and type(m) == "table" and m.parts then M = m else olog("the model couldn't be read (%s)", tostring(m)) end
    return M
end
-- (build 387: the design's fitted picture over the whole model, as the Duster's - overkill_matprobe.lua)
local function model()
    local m = plainModel()
    return (m and state.fittedModel and state.fittedModel("ontos", m)) or m
end
local CREW = { "BP_Character_Enemy_Soldier_Base", "BP_Character_Enemy_Soldier_Sergeant" }
local TRACER = "/Game/Blueprints/Projectiles/BP_ProjectileBullet_ArmquistMachineGun.BP_ProjectileBullet_ArmquistMachineGun_C"
local SND = {
    engine = "/Game/Audio/Cues/Vehicle/s_vehicle_basic_cue.s_vehicle_basic_cue",
    hit = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_damage_hull_cue.s_vehicle_tank_damage_hull_cue",
    die = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_destroy_cue.s_vehicle_tank_destroy_cue",
    tracer = "/Game/Audio/Cues/Weapon/NPC/s_weap_armquist_machinegun_shoot_cue.s_weap_armquist_machinegun_shoot_cue",
}
local BOOM_FX = "/Game/VFX/PFX/Destructions/Vehicle/PFX_Grenade_Explosion.PFX_Grenade_Explosion"
if state.bankAdd then pcall(state.bankAdd, TRACER); pcall(state.bankAdd, BOOM_FX); for _, p in pairs(SND) do pcall(state.bankAdd, p) end end
local function snd(key, at, vol, pitch) if state.enemySound then pcall(state.enemySound, SND[key], at, vol, pitch) end end

local O = nil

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
local function cls(p) local c = StaticFindObject(p); if not valid(c) and state.loadClass then c = state.loadClass(p) end; return valid(c) and c or nil end
local function hurt(pawn, n) if state.gameDamage then pcall(state.gameDamage, pawn, n, nil) end end

local function clear(why)
    if not O then return end
    for _, a in ipairs(O.parts) do release(a) end
    for _, c in ipairs(O.crew) do if valid(c.a) and not (state.deadChar and state.deadChar(c.a)) and not O.down then pcall(function() c.a:K2_DestroyActor() end) end end
    if state.shotWatch then state.shotWatch.ontos = nil end
    olog("taken away (%s)", why)
    O = nil
end
OK.onWorldChange(function() O = nil; if state.shotWatch then state.shotWatch.ontos = nil end end)
if state.onPlayersDown then state.onPlayersDown("Ontos", function() if O then clear("every player is down") end end) end

local function onIt(l, c, pad)
    pad = pad or 0
    local y = math.rad(O.yaw)
    local dx, dy = l.X - c.X, l.Y - c.Y
    local fx, sy = math.cos(y) * dx + math.sin(y) * dy, -math.sin(y) * dx + math.cos(y) * dy
    return math.abs(fx) < 220 + pad and math.abs(sy) < 165 + pad and l.Z > c.Z - 30 - pad and l.Z < c.Z + 300 + pad
end
local function damage(dmg, what, at)
    if not O or O.down or O.hp <= 0 then return end
    O.hp = O.hp - dmg
    O.hits = O.hits + 1
    if O.hits <= 8 or O.hp <= 0 then olog("hit by %s (-%.1f, %.0f of %.0f left)", tostring(what), dmg, math.max(0, O.hp), O.hpMax) end
    if os.clock() >= (O.hitSndAt or 0) then O.hitSndAt = os.clock() + 0.3; snd("hit", at, 0.9, 1.1) end
    if O.hp <= 0 then
        O.down = clk()
        local c = O.at
        snd("die", c, 1.0, 1.0)
        if state.bigBoom then pcall(state.bigBoom, { X = c.X, Y = c.Y, Z = c.Z + 120 }, 1.8) end
        local blk = state.wreckBlock and state.wreckBlock(c, O.yaw, 430, 330, 220)
        if blk then O.parts[#O.parts + 1] = blk; O.block = blk end
        for _, s in ipairs(O.shells) do if valid(s.a) then pcall(function() s.a:SetActorHiddenInGame(true) end) end end
        for _, s in ipairs(O.rings) do if valid(s.a) then pcall(function() s.a:SetActorHiddenInGame(true) end) end end
        olog("destroyed")
    end
end

local function draw(name, hidden)
    local surf = O.M.parts[name]
    if not surf then return nil end
    local list = {}
    for paint, d in pairs(surf) do list[#list + 1] = { paint, d, O.mats[paint] } end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local ok, a, why = pcall(state.modelParts, list, "ontos " .. name, false)
    if not ok then why = a; a = nil end
    if not valid(a) then olog("part %s couldn't be drawn (%s)", name, tostring(why)); return nil end
    O.parts[#O.parts + 1] = a
    if hidden then pcall(function() a:SetActorHiddenInGame(true) end) end
    return a
end
local function hang(a, parent, rel, rot)
    if not (valid(a) and valid(parent)) then return end
    pcall(function() a:K2_AttachToComponent(parent:K2_GetRootComponent(), FName("None"), 0, 0, 0, false) end)
    pcall(function() a:K2_GetRootComponent():K2_SetRelativeLocationAndRotation(rel or { X = 0, Y = 0, Z = 0 }, rot or { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true) end)
end
-- a spot behind it, in the world
local function hullWorld(sp)
    local y = math.rad(O.yaw)
    return { X = O.at.X + math.cos(y) * sp.X - math.sin(y) * sp.Y, Y = O.at.Y + math.sin(y) * sp.X + math.cos(y) * sp.Y, Z = O.at.Z + sp.Z }
end
-- a spot in the guns' axes, in the world
local function gunWorld(rel)
    local S = O.M.spots or {}
    local t, g = S.turret or { X = -10, Y = 0, Z = 150 }, S.guns or { X = 0, Y = 0, Z = 42 }
    local gp = math.rad(O.gunPitch)
    local rx, rz = rel.X * math.cos(gp) - rel.Z * math.sin(gp), rel.X * math.sin(gp) + rel.Z * math.cos(gp)
    local base = hullWorld(t)
    local ty = math.rad(O.yaw + O.turretYaw)
    local lx, ly, lz = g.X + rx, g.Y + rel.Y, g.Z + rz
    return { X = base.X + math.cos(ty) * lx - math.sin(ty) * ly, Y = base.Y + math.sin(ty) * lx + math.cos(ty) * ly, Z = base.Z + lz }
end

local function steps()
    local S = O.M.spots or {}
    local out = {}
    out[#out + 1] = function()
        O.root = draw("hull_front")
        if not O.root then clear("no hull") return end
        pcall(function() O.root:K2_SetActorLocationAndRotation(O.at, { Pitch = 0, Yaw = O.yaw, Roll = 0 }, false, {}, true) end)
        if state.enemyLoop then state.enemyLoop(SND.engine, O.root, CFG.ONTOS_ENGINE_VOLUME or 0.8, 1.2) end
    end
    out[#out + 1] = function() hang(draw("hull_back"), O.root) end
    for k = 1, 3 do
        for side, sp in ipairs(S.tracks or {}) do
            out[#out + 1] = function()
                local a = draw("track" .. k, k ~= 1)
                hang(a, O.root, sp)
                O.tracks[k] = O.tracks[k] or {}
                O.tracks[k][side] = a
            end
        end
    end
    if CFG.ONTOS_WHEELS ~= false then
        for _, sp in ipairs(S.wheels or {}) do out[#out + 1] = function() hang(draw("wheel"), O.root, sp, { Pitch = 0, Yaw = sp.Y < 0 and 180 or 0, Roll = 0 }) end end
    end
    out[#out + 1] = function() O.turret = draw("turret"); hang(O.turret, O.root, S.turret) end
    out[#out + 1] = function() O.gunsL = draw("guns_left"); hang(O.gunsL, O.turret, S.guns) end
    out[#out + 1] = function() O.gunsR = draw("guns_right"); hang(O.gunsR, O.turret, S.guns) end
    for k = 1, 6 do out[#out + 1] = function() local a = draw("shell", true); if a then O.shells[#O.shells + 1] = { a = a } end end end
    for k = 1, 2 do out[#out + 1] = function() local a = draw("shock", true); if a then O.rings[#O.rings + 1] = { a = a } end end end
    -- the two loaders, on foot behind it
    for k, sp in ipairs(S.stand or {}) do
        out[#out + 1] = function()
            if not state.spawnNpcAtQueued then return end
            local at = hullWorld({ X = sp.X, Y = sp.Y, Z = sp.Z + 100 })
            local mine = O
            local function got(a)
                if not valid(a) then return false end
                if O ~= mine or O.down then pcall(function() a:K2_DestroyActor() end) return true end
                O.crew[#O.crew + 1] = { a = a }
                olog("loader %d: %s behind it", k, OK.shortName(a) or "?")
                return true
            end
            state.spawnNpcAtQueued(CREW[1], at, O.yaw, function(a) if not got(a) then state.spawnNpcAtQueued(CREW[2], at, O.yaw, got) end end)
        end
    end
    return out
end

function state.spawnOntos()
    if not state.modelParts then return false end
    local m = model()
    if not m then return false end
    local ps = players()
    if #ps == 0 then return false end
    OK.runGame("ontosMake", function()
        if O then clear("another was sent") end
        local p = ps[1]
        local yaw = 0
        pcall(function() yaw = p.pawn:K2_GetActorRotation().Yaw end)
        local y = math.rad(yaw)
        local at = { X = p.l.X + math.cos(y) * 5000, Y = p.l.Y + math.sin(y) * 5000, Z = p.l.Z }
        -- (build 373: open ground level with the player, never a roof)
        local spot = state.groundSpot and state.groundSpot(p.l, at.X == p.l.X and 0 or math.sqrt((at.X - p.l.X) ^ 2 + (at.Y - p.l.Y) ^ 2), yaw, 350)
        if spot then at = spot; yaw = math.deg(math.atan(at.Y - p.l.Y, at.X - p.l.X)) else
            local gz = groundUnder(at.X, at.Y, at.Z + 3000)
            if gz then at.Z = gz end
        end
        O = { M = m, at = at, yaw = yaw + 180, parts = {}, tracks = {}, shells = {}, rings = {}, crew = {}, flying = {},
              hp = CFG.ONTOS_HP or 300, hits = 0, tgt = p, born = clk(), mats = {}, turretYaw = 0, gunPitch = 0, travel = 0, loaded = true }
        O.hpMax = O.hp
        for name, c in pairs(m.colours or {}) do
            local mid = state.paintMat and state.paintMat(c, name:find("^glow_") and 1 or nil)
            if mid then O.mats[name] = mid end
        end
        if m.fitted and state.fittedMats then state.fittedMats(m.fitted, O.mats) end
        O.todo = steps()
        olog("coming in, 50 m ahead of P1 (%d steps to draw)", #O.todo)
        state.shotWatch = state.shotWatch or {}
        state.shotWatch.ontos = function(e, powerOf)
            if not (O and O.root and not O.down and e.mine and e.at) then return end
            if onIt(e.at, O.at) then damage((powerOf and powerOf(e.n) or 1) * (CFG.ONTOS_DAMAGE or 1.0), e.n, e.at) end
        end
    end)
    return true
end

OK.addTickJob("ontosDraw", 0.15, function()
    if not (O and O.todo and #O.todo > 0) then return end
    local f = table.remove(O.todo, 1)
    local ok, err = pcall(f)
    if not ok then olog("drawing stopped: %s", tostring(err)) end
    if O and #O.todo == 0 then olog("all drawn (%d parts)", #O.parts) end
end)

local function crewLeft()
    local n = 0
    for _, c in ipairs(O.crew) do if valid(c.a) and not (state.deadChar and state.deadChar(c.a)) then n = n + 1 end end
    return n
end

local function fireSix(now, T, vsUFO)
    O.hop = now
    local S = O.M.spots or {}
    for k, tube in ipairs(S.tubes or {}) do
        local from = gunWorld(tube)
        local to
        if vsUFO then
            local a = k / 6 * 2 * math.pi
            to = { X = T.X + math.cos(a) * 500, Y = T.Y + math.sin(a) * 500, Z = T.Z + (math.random() - 0.5) * 300 }
        else
            local a, r = math.random() * 2 * math.pi, math.random() * 250
            to = { X = O.mark.X + math.cos(a) * r, Y = O.mark.Y + math.sin(a) * r, Z = O.mark.Z }
        end
        local s = O.shells[k]
        O.flying[#O.flying + 1] = { s = s, from = from, to = to, t0 = now, dur = vsUFO and 0.7 or 0.55, air = vsUFO }
    end
    if state.bigBoom then pcall(state.bigBoom, gunWorld({ X = -105, Y = 0, Z = 0 }), 0.5) end
    -- the back blast: anyone behind it, to 5 m
    local back = hullWorld({ X = -330, Y = 0, Z = 100 })
    for _, p in ipairs(players()) do
        if (p.l.X - back.X) ^ 2 + (p.l.Y - back.Y) ^ 2 < 500 * 500 and math.abs(p.l.Z - back.Z) < 300 then hurt(p.pawn, CFG.ONTOS_BACKBLAST or 15) end
    end
    olog("six-gun slam%s", vsUFO and " (up at a saucer)" or "")
end

OK.addTickJob("ontosDrive", 0.02, function()
    if not (O and valid(O.root)) then return end
    local now = clk()
    local dt = math.min(0.05, now - (O.last or now))
    O.last = now
    if dt <= 0 then return end
    if O.down then
        if now - O.down > (CFG.ONTOS_WRECK_SECONDS or 20) then clear("wreck gone") end
        return
    end
    if O.pk then O.speed = 0; return end   -- (held or thrown with PK)
    if state.enemyPaused and state.enemyPaused() then return end
    if now >= (O.pickAt or 0) then
        O.pickAt = now + 6
        local best, bd = nil, nil
        for _, p in ipairs(players()) do
            local dd = (p.l.X - O.at.X) ^ 2 + (p.l.Y - O.at.Y) ^ 2
            if not bd or dd < bd then best, bd = p, dd end
        end
        if best then O.tgt = best end
    end
    local T = nil
    pcall(function() if valid(O.tgt.pawn) then T = O.tgt.pawn:K2_GetActorLocation() end end)
    if not T then return end
    local vsUFO = (OK.nameOf(O.tgt.pawn) or ""):find("UFO", 1, true) ~= nil
    local dx, dy = T.X - O.at.X, T.Y - O.at.Y
    local d = math.sqrt(dx * dx + dy * dy)
    -- drive (held still while aiming and firing)
    local want = 0
    if not O.aiming then
        if d > (CFG.ONTOS_FAR or 4000) then want = 1 elseif d < (CFG.ONTOS_NEAR or 2500) then want = -0.6 end
    end
    local face = math.deg(math.atan(dy, dx))
    local turn = ((face - O.yaw + 540) % 360) - 180
    O.yaw = O.yaw + math.max(-45 * dt, math.min(45 * dt, turn))
    O.speed = (O.speed or 0) + ((want * (CFG.ONTOS_SPEED or 750)) - (O.speed or 0)) * math.min(1, dt * 1.5)
    local yr = math.rad(O.yaw)
    local hopBack = 0
    if O.hop and now - O.hop < 0.3 then hopBack = -100 / 0.3 end
    local mv = O.speed + hopBack
    local nx, ny = O.at.X + math.cos(yr) * mv * dt, O.at.Y + math.sin(yr) * mv * dt
    if state.wallXY then nx, ny = state.wallXY("Ontos", O.at, nx, ny, 250, O.parts, 100) end
    if not O.gz or now >= (O.gzAt or 0) then O.gzAt = now + 0.1; O.gz = groundUnder(nx, ny, O.at.Z + 500, O.parts) end
    local nz = O.gz or O.at.Z
    if math.abs(nz - O.at.Z) > 300 then nx, ny, nz = O.at.X, O.at.Y, O.at.Z; O.speed = 0 end
    local lift = (O.hop and now - O.hop < 0.3) and math.sin((now - O.hop) / 0.3 * math.pi) * 40 or 0
    O.at = { X = nx, Y = ny, Z = O.at.Z + (nz - O.at.Z) * math.min(1, dt * 8) }
    pcall(function() O.root:K2_SetActorLocationAndRotation({ X = O.at.X, Y = O.at.Y, Z = O.at.Z + lift }, { Pitch = lift * 0.15, Yaw = O.yaw, Roll = 0 }, false, {}, true) end)
    O.travel = O.travel + math.abs(mv) * dt
    local link = ((O.M.spots and O.M.spots.link) or 28.9) / 3
    local k = math.floor(O.travel / link) % 3 + 1
    if k ~= O.trackK then
        for j = 1, 3 do for _, a in pairs(O.tracks[j] or {}) do if valid(a) then pcall(function() a:SetActorHiddenInGame(j ~= k) end) end end end
        O.trackK = k
    end
    -- turret (40 degrees each way) and guns
    local tw = ((face - O.yaw - O.turretYaw + 540) % 360) - 180
    O.turretYaw = math.max(-40, math.min(40, O.turretYaw + math.max(-50 * dt, math.min(50 * dt, tw))))
    local pw = math.max(-5, math.min(vsUFO and 60 or 20, math.deg(math.atan(T.Z - (O.at.Z + 200), math.max(1, d)))))
    O.gunPitch = O.gunPitch + math.max(-30 * dt, math.min(30 * dt, pw - O.gunPitch))
    if valid(O.turret) then pcall(function() O.turret:K2_GetRootComponent():K2_SetRelativeLocationAndRotation((O.M.spots or {}).turret or { X = -10, Y = 0, Z = 150 }, { Pitch = 0, Yaw = O.turretYaw, Roll = 0 }, false, {}, true) end) end
    for _, g in ipairs({ O.gunsL, O.gunsR }) do
        if valid(g) then pcall(function() g:K2_GetRootComponent():K2_SetRelativeLocationAndRotation((O.M.spots or {}).guns or { X = 0, Y = 0, Z = 42 }, { Pitch = O.gunPitch, Yaw = 0, Roll = 0 }, false, {}, true) end) end
    end
    for _, c in ipairs(O.crew) do
        if valid(c.a) and now >= (c.aimAt or 0) then c.aimAt = now + 1; pcall(function() c.a:SetCurrentTarget(O.tgt.pawn) end) end
    end
    if #O.todo > 0 or now - O.born < 6 then return end
    -- reloading: 4 s, only with a loader left
    if not O.loaded and O.reloadAt and now >= O.reloadAt then
        if crewLeft() > 0 then O.loaded = true; olog("reloaded") else O.reloadAt = nil; if not O.saidEmpty then O.saidEmpty = true; olog("no loaders left: it can't reload") end end
    end
    local aimed = math.abs(tw) < 6 and math.abs(O.turretYaw + 0) <= 40
    if O.loaded and not O.aiming and aimed and d < (CFG.ONTOS_RANGE or 7000) and now >= (O.slamAt or 0) then
        -- the spotter's tracer marks his spot
        O.aiming = now
        O.mark = { X = T.X, Y = T.Y, Z = groundUnder(T.X, T.Y, T.Z + 200, O.parts) or (T.Z - 90) }
        local from = gunWorld((O.M.spots and O.M.spots.spotter) or { X = 150, Y = 66, Z = 57 })
        local g = cls(TRACER)
        if g and state.fireProjectile then
            local okF, pr = pcall(state.fireProjectile, g, from, { X = O.mark.X, Y = O.mark.Y, Z = O.mark.Z + 20 }, nil, 20000, 0, { ignore = O.root })
            if okF and pr then pcall(function() pr:K2_GetRootComponent():IgnoreActorWhenMoving(O.root, true) end) end
        end
        if state.playFx then pcall(state.playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtract_ripple_chargeUp.PFX_BrainExtract_ripple_chargeUp", O.mark, 1.6) end
        snd("tracer", from, 1.0, 0.6)
        olog("spotter tracer on the target's spot")
    end
    if O.aiming and now - O.aiming >= 1.5 then
        O.aiming = nil
        O.loaded = false
        O.reloadAt = now + (CFG.ONTOS_RELOAD or 4)
        O.slamAt = now + (CFG.ONTOS_SLAM_EVERY or 8)
        fireSix(now, T, vsUFO)
    end
end)

-- shells in flight, then the shock rings
OK.addTickJob("ontosShells", 0.03, function()
    if not O or O.down then return end
    local now = clk()
    local keep = {}
    local landed = nil
    for _, f in ipairs(O.flying) do
        local t = (now - f.t0) / f.dur
        if t >= 1 then
            if f.s and valid(f.s.a) then pcall(function() f.s.a:SetActorHiddenInGame(true) end) end
            if state.playFx then pcall(state.playFx, BOOM_FX, f.to, 0.9) end
            if state.wreckAt then pcall(state.wreckAt, f.to, 80, false, "the Ontos's shell") end
            for _, p in ipairs(players()) do
                local r = f.air and 450 or 250
                if (p.l.X - f.to.X) ^ 2 + (p.l.Y - f.to.Y) ^ 2 + (p.l.Z - f.to.Z) ^ 2 < r * r then hurt(p.pawn, CFG.ONTOS_SHELL_DAMAGE or 12) end
            end
            if not f.air then landed = true end
        else
            local p = { X = f.from.X + (f.to.X - f.from.X) * t, Y = f.from.Y + (f.to.Y - f.from.Y) * t, Z = f.from.Z + (f.to.Z - f.from.Z) * t + math.sin(t * math.pi) * 150 }
            local yaw = math.deg(math.atan(f.to.Y - f.from.Y, f.to.X - f.from.X))
            if f.s and valid(f.s.a) then pcall(function() f.s.a:K2_SetActorLocationAndRotation(p, { Pitch = 0, Yaw = yaw, Roll = 0 }, false, {}, true); f.s.a:SetActorHiddenInGame(false) end) end
            keep[#keep + 1] = f
        end
    end
    O.flying = keep
    if landed and #keep == 0 and O.mark then
        O.ringT = { now, now + 0.35 }
        -- (build 363: the game's own ground smoke wave rolls out with the rings)
        -- (build 376: the farmhouse-sized smoke wave filled the screen when it landed by the player:
        -- the small one, and the game's own shock wave in place of the drawn yellow rings)
        if state.playFx then pcall(state.playFx, "/Game/VFX/PFX/Destructions/Buildings/Phase_3/PFX_smokeWave_circle_01_small_chickenCoop.PFX_smokeWave_circle_01_small_chickenCoop", O.mark, CFG.ONTOS_DUST_SCALE or 0.8) end
        if state.playFx and CFG.SOLID_RINGS ~= true then pcall(state.playFx, "/Game/VFX/PFX/Gameplay/Jetpack/PFX_Dash_ShockWave_LVL2.PFX_Dash_ShockWave_LVL2", { X = O.mark.X, Y = O.mark.Y, Z = O.mark.Z + 20 }, 1.6) end
        if state.wreckAt then pcall(state.wreckAt, O.mark, 120, false, "the Ontos's landing") end
        snd("die", O.mark, 0.7, 1.4)
    end
    -- the rings: 1 m to 11 m over 1.5 s; hurt someone on the ground as the edge passes
    if O.ringT then
        local any = false
        for k, t0 in ipairs(O.ringT) do
            local f = (now - t0) / 1.5
            local ring = O.rings[k]
            if f >= 0 and f <= 1 then
                any = true
                local R = 100 + f * 1000
                if ring and valid(ring.a) then pcall(function()
                    ring.a:K2_SetActorLocationAndRotation({ X = O.mark.X, Y = O.mark.Y, Z = O.mark.Z + 20 }, { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true)
                    ring.a:SetActorScale3D({ X = R / 100, Y = R / 100, Z = 1 })
                    ring.a:SetActorHiddenInGame(CFG.SOLID_RINGS ~= true)
                end) end
                for _, p in ipairs(players()) do
                    local dd = math.sqrt((p.l.X - O.mark.X) ^ 2 + (p.l.Y - O.mark.Y) ^ 2)
                    local low = (p.l.Z - O.mark.Z) < (CFG.ONTOS_RING_LOW or 170)
                    local key = k .. tostring(p.pawn)
                    O.ringHit = O.ringHit or {}
                    if low and math.abs(dd - R) < 120 and not O.ringHit[key] then O.ringHit[key] = true; hurt(p.pawn, CFG.ONTOS_RING_DAMAGE or 10) end
                end
            elseif ring and valid(ring.a) and f > 1 then pcall(function() ring.a:SetActorHiddenInGame(true) end) end
        end
        if not any and now > O.ringT[2] + 1.5 then O.ringT = nil; O.ringHit = nil end
    end
end)

OK.addTickJob("ontosThreats", 0.1, function()
    if not (O and O.root and not O.down) or (state.enemyPaused and state.enemyPaused()) then return end
    for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
        local okL, l = pcall(function() return v:K2_GetActorLocation() end)
        if okL and l and onIt(l, O.at, 200) then
            local sp = 0
            pcall(function() local u = v:GetVelocity(); sp = math.sqrt(u.X * u.X + u.Y * u.Y + u.Z * u.Z) end)
            if sp > (CFG.HELI_CAR_SPEED or 700) and os.clock() >= (O.carAt or 0) then O.carAt = os.clock() + 1; damage(CFG.ONTOS_CAR_DAMAGE or O.hpMax * 0.4, "a thrown car", l) end
        end
    end
    for _, p in ipairs(players()) do
        local okH, h = pcall(state.pkHeldOf or function() return nil end, p.pawn)
        if okH and valid(h) and os.clock() >= (O.pkAt or 0) then
            local okL, l = pcall(function() return h:K2_GetActorLocation() end)
            if okL and l and onIt(l, O.at, 150) then O.pkAt = os.clock() + 0.5; damage(25, "PK", l) end
        end
    end
end)

state.ourEnemies = state.ourEnemies or {}
state.ourEnemies.ontos = function()
    if not (O and O.hp and O.hp > 0 and O.at and not O.down) then return nil end
    return { { n = "M50 Ontos", f = O.hp / O.hpMax, l = O.at, x = O } }
end
olog("ready")
-- (build 366: PK lifts and throws it - overkill_pkvehicles.lua)
state.pkReg = state.pkReg or {}
state.pkReg.ontos = function()
    if O and valid(O.root) and O.down and #O.todo == 0 and state.pkWreck then
    -- (build 384: its wreck can be lifted too)
    return { state.pkWreck and state.pkWreck({ key = "ontos", name = "M50 Ontos", r = 260, root = O.root, flag = O, ign = O.parts, heavy = CFG.PK_HEAVY_ONTOS or 0.5,
        extra = { O.block }, onLand = function() if O and O.down then O.down = clk() end end,
        get = function() return O and O.at end, set = function(p) if O then O.at = { X = p.X, Y = p.Y, Z = p.Z } end end }) or nil }
    end
    if not (O and valid(O.root) and not O.down and #O.todo == 0) then return nil end
    return { { key = "ontos", name = "M50 Ontos", r = 260, root = O.root, flag = O, ign = O.parts, heavy = CFG.PK_HEAVY_ONTOS or 0.5,   -- (build 367: a tank, slower to lift and thrown shorter)
        get = function() return O and O.at end,
        set = function(p) if O then O.at = { X = p.X, Y = p.Y, Z = p.Z }; O.speed = 0 end end,
        hurt = function(d, w, at) damage(d, w, at) end,
        hpMax = function() return O.hpMax end } }
end

--[[
  M42 DUSTER (build 356, round 5) - sent from the Spawn page's modded enemies

  Our own 1950s twin-gun anti-aircraft tank (model_duster.lua, from the army vehicles design
  thread). Two of the game's own soldiers stand in its open turret with their own guns. It
  drives over the ground to 20-35 m from its target and keeps facing it; the turret turns and
  the guns tip up to aim, and the tracks run as it moves.

  FLAK CURTAIN (its signature): ten shells, one every 0.22 s, that burst in a wall about 12 m
  wide at the target's height. Each burst hangs 2.6 s and hurts within 1.5 m. The ground is
  safe: the wall is never lower than 3 m over the ground, so it's for anyone flying - the
  jetpack, and above all the saucer: against a saucer the wall is wider, at its height and led
  ahead of it. Against someone on foot it fires short bursts from its twin guns instead.
  Shot down (shots, a thrown car, PK): an ordinary vehicle blast (no cow burst), a solid wreck,
  the soldiers thrown out. Gone when every player is down, with the map, or when another is sent.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function dlog(fmt, ...) log("Duster: " .. fmt, ...) end
local function clk() return state.enemyNow and state.enemyNow() or os.clock() end

local M, MT = nil, nil
local function model()
    -- (build 365: the Test page's fitted picture - the design's textured Duster, one picture
    -- laid over the whole model)
    if state.dusterFitted and state.dusterFitted ~= "Off" then
        if not MT then
            local ok, m = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_duster_tex.lua")
            if ok and type(m) == "table" and m.parts then MT = m else dlog("the textured model couldn't be read (%s)", tostring(m)) end
        end
        if MT then return MT end
    end
    if M then return M end
    local ok, m = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_duster.lua")
    if ok and type(m) == "table" and m.parts then M = m else dlog("the model couldn't be read (%s)", tostring(m)) end
    return M
end
local CREW = { "BP_Character_Enemy_Soldier_Base", "BP_Character_Enemy_Soldier_Sergeant" }
local GUN = "/Game/Blueprints/Projectiles/BP_ProjectileBullet_ArmquistMachineGun.BP_ProjectileBullet_ArmquistMachineGun_C"
local SND = {
    engine = "/Game/Audio/Cues/Vehicle/s_vehicle_basic_cue.s_vehicle_basic_cue",
    hit = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_damage_hull_cue.s_vehicle_tank_damage_hull_cue",
    die = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_destroy_cue.s_vehicle_tank_destroy_cue",
    gun = "/Game/Audio/Cues/Weapon/NPC/s_weap_armquist_machinegun_shoot_cue.s_weap_armquist_machinegun_shoot_cue",
    flak = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_damage_hull_cue.s_vehicle_tank_damage_hull_cue",
}
if state.bankAdd then pcall(state.bankAdd, GUN); for _, p in pairs(SND) do pcall(state.bankAdd, p) end end
local function snd(key, at, vol, pitch) if state.enemySound then pcall(state.enemySound, SND[key], at, vol, pitch) end end

local D = nil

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

local function clear(why)
    if not D then return end
    for _, a in ipairs(D.parts) do release(a) end
    for _, c in ipairs(D.crew) do if valid(c.a) and not D.down then pcall(function() c.a:K2_DestroyActor() end) end end
    if valid(D.engine) then pcall(function() D.engine:Stop() end) end
    if state.shotWatch then state.shotWatch.duster = nil end
    dlog("taken away (%s)", why)
    D = nil
end
OK.onWorldChange(function() D = nil; if state.shotWatch then state.shotWatch.duster = nil end end)
if state.onPlayersDown then state.onPlayersDown("Duster", function() if D then clear("every player is down") end end) end

local function onIt(l, c, pad)
    pad = pad or 0
    local y = math.rad(D.yaw)
    local dx, dy = l.X - c.X, l.Y - c.Y
    local fx, sy = math.cos(y) * dx + math.sin(y) * dy, -math.sin(y) * dx + math.cos(y) * dy
    return math.abs(fx) < 320 + pad and math.abs(sy) < 175 + pad and l.Z > c.Z - 30 - pad and l.Z < c.Z + 330 + pad
end

local function throwCrew()
    for _, c in ipairs(D.crew) do
        local a = c.a
        if valid(a) then
            if state.seatFree then state.seatFree(a, false) end
            pcall(function()
                local m = a.Mesh
                m:SetCollisionProfileName(FName("Ragdoll"))
                m:SetCollisionEnabled(3)
                m:SetAllBodiesSimulatePhysics(true)
                m:AddImpulse({ X = (math.random() - 0.5) * 1200, Y = (math.random() - 0.5) * 1200, Z = 1100 }, FName("None"), true)
            end)
            if state.gameDamage then pcall(state.gameDamage, a, 100000.0, nil) end
        end
    end
end
local function damage(dmg, what, at)
    if not D or D.down or D.hp <= 0 then return end
    D.hp = D.hp - dmg
    D.hits = D.hits + 1
    if D.hits <= 8 or D.hp <= 0 then dlog("hit by %s (-%.1f, %.0f of %.0f left)", tostring(what), dmg, math.max(0, D.hp), D.hpMax) end
    if os.clock() >= (D.hitSndAt or 0) then D.hitSndAt = os.clock() + 0.3; snd("hit", at, 0.9, 1.0) end
    if D.hp <= 0 then
        D.down = clk()
        pcall(throwCrew)
        local c = D.at
        snd("die", c, 1.0, 1.0)
        if state.bigBoom then pcall(state.bigBoom, { X = c.X, Y = c.Y, Z = c.Z + 150 }, 2.0) end
        local blk = state.wreckBlock and state.wreckBlock(c, D.yaw, 620, 340, 260)
        if blk then D.parts[#D.parts + 1] = blk; D.block = blk end
        for _, f in ipairs(D.flak) do pcall(function() if valid(f.a) then f.a:SetActorHiddenInGame(true) end end) end
        dlog("destroyed")
    end
end

-- drawing
local function draw(name, hidden)
    local surf = D.M.parts[name]
    if not surf then return nil end
    local list = {}
    for paint, d in pairs(surf) do list[#list + 1] = { paint, d, D.mats[paint] } end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local ok, a, why = pcall(state.modelParts, list, "duster " .. name, false)
    if not ok then why = a; a = nil end
    if not valid(a) then dlog("part %s couldn't be drawn (%s)", name, tostring(why)); return nil end
    D.parts[#D.parts + 1] = a
    if hidden then pcall(function() a:SetActorHiddenInGame(true) end) end
    return a
end
local function hang(a, parent, rel, rot)
    if not (valid(a) and valid(parent)) then return end
    pcall(function() a:K2_AttachToComponent(parent:K2_GetRootComponent(), FName("None"), 0, 0, 0, false) end)
    pcall(function() a:K2_GetRootComponent():K2_SetRelativeLocationAndRotation(rel or { X = 0, Y = 0, Z = 0 }, rot or { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true) end)
end
local function steps()
    local S = D.M.spots or {}
    local out = {}
    out[#out + 1] = function()
        D.root = draw("hull_front")
        if not D.root then clear("no hull") return end
        pcall(function() D.root:K2_SetActorLocationAndRotation(D.at, { Pitch = 0, Yaw = D.yaw, Roll = 0 }, false, {}, true) end)
        if state.enemyLoop then D.engine = state.enemyLoop(SND.engine, D.root, CFG.DUSTER_ENGINE_VOLUME or 0.9, 1.0) end
    end
    for _, n in ipairs({ "hull_back", "fender_left", "fender_right" }) do out[#out + 1] = function() hang(draw(n), D.root) end end
    for k = 1, 3 do
        for side, sp in ipairs(S.tracks or {}) do
            out[#out + 1] = function()
                local a = draw("track" .. k, k ~= 1)
                hang(a, D.root, sp)
                D.tracks[k] = D.tracks[k] or {}
                D.tracks[k][side] = a
            end
        end
    end
    if CFG.DUSTER_WHEELS ~= false then
        for _, sp in ipairs(S.wheels or {}) do
            out[#out + 1] = function() hang(draw("wheel"), D.root, sp, { Pitch = 0, Yaw = sp.Y < 0 and 180 or 0, Roll = 0 }) end
        end
    end
    out[#out + 1] = function() D.turret = draw("turret"); hang(D.turret, D.root, S.turret) end
    out[#out + 1] = function() D.guns = draw("guns"); hang(D.guns, D.turret, S.guns) end
    for k, sp in ipairs(S.barrels or {}) do
        out[#out + 1] = function() local a = draw("barrel"); hang(a, D.guns, sp); D.barrels[k] = { a = a, rel = sp } end
    end
    -- the flak bursts and one shell, drawn once and used again
    for k = 1, (CFG.DUSTER_FLAK_POOL or 10) do
        out[#out + 1] = function()
            local a = draw("flak", true)
            if a then pcall(function() a:SetActorScale3D({ X = 1.5, Y = 1.5, Z = 1.5 }) end); D.flak[#D.flak + 1] = { a = a } end
        end
    end
    -- the crew, standing in the turret
    for k, sp in ipairs(S.stand or {}) do
        out[#out + 1] = function()
            if not (state.spawnNpcAtQueued and valid(D.turret)) then return end
            local mine = D
            local at = { X = D.at.X, Y = D.at.Y, Z = D.at.Z + 400 }
            local function seat(a)
                if not valid(a) then return false end
                if D ~= mine or D.down or not valid(D.turret) then pcall(function() a:K2_DestroyActor() end) return true end
                -- (build 363: held on his seat every frame, not attached - see overkill_seats.lua)
                -- (build 387, Keaton: "driver of tank clipped through stuff": a little lower in the
                -- hatch, CFG.DUSTER_CREW_DOWN cm, so less of him stands out of the turret)
                if not (state.seatHold and state.seatHold(a, D.turret, { X = sp.X, Y = sp.Y, Z = (sp.Z or 0) - (CFG.DUSTER_CREW_DOWN or 25) }, 0, "Duster crew " .. k)) then pcall(function() a:K2_DestroyActor() end) return true end
                D.crew[#D.crew + 1] = { a = a }
                dlog("crew %d: %s in the turret", k, OK.shortName(a) or "?")
                return true
            end
            state.spawnNpcAtQueued(CREW[1], at, D.yaw, function(a) if not seat(a) then state.spawnNpcAtQueued(CREW[2], at, D.yaw, seat) end end)
        end
    end
    return out
end

function state.spawnDuster()
    if not state.modelParts then return false end
    local m = model()
    if not m then return false end
    local ps = players()
    if #ps == 0 then return false end
    OK.runGame("dusterMake", function()
        if D then clear("another was sent") end
        local p = ps[1]
        local yaw = 0
        pcall(function() yaw = p.pawn:K2_GetActorRotation().Yaw end)
        local y = math.rad(yaw)
        local at = { X = p.l.X + math.cos(y) * 4500, Y = p.l.Y + math.sin(y) * 4500, Z = p.l.Z }
        -- (build 373: open ground level with the player, never a roof)
        local spot = state.groundSpot and state.groundSpot(p.l, at.X == p.l.X and 0 or math.sqrt((at.X - p.l.X) ^ 2 + (at.Y - p.l.Y) ^ 2), yaw, 400)
        if spot then at = spot; yaw = math.deg(math.atan(at.Y - p.l.Y, at.X - p.l.X)) else
            local gz = groundUnder(at.X, at.Y, at.Z + 3000)
            if gz then at.Z = gz end
        end
        D = { M = m, at = at, yaw = yaw + 180, parts = {}, tracks = {}, barrels = {}, flak = {}, crew = {}, shells = {},
              hp = CFG.DUSTER_HP or 400, hits = 0, tgt = p, born = clk(), mats = {}, turretYaw = 0, gunPitch = 8, travel = 0 }
        D.hpMax = D.hp
        for name, c in pairs(m.colours or {}) do
            local mid = state.paintMat and state.paintMat(c, name:find("^glow_") and 1 or nil)
            if mid then D.mats[name] = mid end
        end
        if m == MT then
            local pic = state.pictureMat and state.pictureMat("duster", state.dusterFitted)
            if pic then
                D.mats.surface, D.mats.glow_glass = pic, pic
                dlog("fitted picture on")
            else
                D.mats.surface = state.paintMat and state.paintMat({ 0.3, 0.35, 0.21 }) or nil
                dlog("fitted picture: no material to show it on, plain olive instead")
            end
        end
        D.todo = steps()
        dlog("coming in, 45 m ahead of P1 (%d steps to draw)", #D.todo)
        state.shotWatch = state.shotWatch or {}
        state.shotWatch.duster = function(e, powerOf)
            if not (D and D.root and not D.down and e.mine and e.at) then return end
            if onIt(e.at, D.at) then damage((powerOf and powerOf(e.n) or 1) * (CFG.DUSTER_DAMAGE or 1.0), e.n, e.at) end
        end
    end)
    return true
end

OK.addTickJob("dusterDraw", 0.15, function()
    if not (D and D.todo and #D.todo > 0) then return end
    local f = table.remove(D.todo, 1)
    local ok, err = pcall(f)
    if not ok then dlog("drawing stopped: %s", tostring(err)) end
    if D and #D.todo == 0 then dlog("all drawn (%d parts)", #D.parts) end
end)

-- the world spot of something in the guns' axes
local function gunWorld(rel)
    local S = D.M.spots or {}
    local t, g = S.turret or { X = -15, Y = 0, Z = 174 }, S.guns or { X = 86, Y = 0, Z = 78 }
    local ty = math.rad(D.yaw + D.turretYaw)
    local gp = math.rad(D.gunPitch)
    -- in the guns: pitched up
    local rx, rz = rel.X * math.cos(gp) - rel.Z * math.sin(gp), rel.X * math.sin(gp) + rel.Z * math.cos(gp)
    local lx, ly, lz = g.X + rx, g.Y + rel.Y, g.Z + rz
    local hy = math.rad(D.yaw)
    local tx, tyy = D.at.X + math.cos(hy) * t.X - math.sin(hy) * t.Y, D.at.Y + math.sin(hy) * t.X + math.cos(hy) * t.Y
    return { X = tx + math.cos(ty) * lx - math.sin(ty) * ly, Y = tyy + math.sin(ty) * lx + math.cos(ty) * ly, Z = D.at.Z + t.Z + lz }
end

OK.addTickJob("dusterDrive", 0.02, function()
    if not (D and valid(D.root)) then return end
    local now = clk()
    local dt = math.min(0.05, now - (D.last or now))
    D.last = now
    if dt <= 0 then return end
    if D.down then
        if now - D.down > (CFG.DUSTER_WRECK_SECONDS or 20) then clear("wreck gone") end
        return
    end
    if D.pk then D.speed = 0; return end   -- (held or thrown with PK)
    if state.enemyPaused and state.enemyPaused() then return end
    if now >= (D.pickAt or 0) then
        D.pickAt = now + 6
        local best, bd = nil, nil
        for _, p in ipairs(players()) do
            local dd = (p.l.X - D.at.X) ^ 2 + (p.l.Y - D.at.Y) ^ 2
            if not bd or dd < bd then best, bd = p, dd end
        end
        if best then D.tgt = best end
    end
    local T, V = nil, { X = 0, Y = 0, Z = 0 }
    pcall(function() if valid(D.tgt.pawn) then T = D.tgt.pawn:K2_GetActorLocation() end end)
    pcall(function() if valid(D.tgt.pawn) then V = D.tgt.pawn:GetVelocity() end end)
    if not T then return end
    local vsUFO = (OK.nameOf(D.tgt.pawn) or ""):find("UFO", 1, true) ~= nil
    -- drive: to 20-35 m from him, turning towards where it goes
    local dx, dy = T.X - D.at.X, T.Y - D.at.Y
    local d = math.sqrt(dx * dx + dy * dy)
    local want = 0
    if d > (CFG.DUSTER_FAR or 3500) then want = 1 elseif d < (CFG.DUSTER_NEAR or 2000) then want = -0.6 end
    local face = math.deg(math.atan(dy, dx))
    local turn = ((face - D.yaw + 540) % 360) - 180
    D.yaw = D.yaw + math.max(-35 * dt, math.min(35 * dt, turn))
    D.speed = (D.speed or 0) + ((want * (CFG.DUSTER_SPEED or 700)) - (D.speed or 0)) * math.min(1, dt * 1.5)
    local yr = math.rad(D.yaw)
    local nx, ny = D.at.X + math.cos(yr) * D.speed * dt, D.at.Y + math.sin(yr) * D.speed * dt
    if state.wallXY then nx, ny = state.wallXY("Duster", D.at, nx, ny, 350, D.parts, 120) end
    if not D.gz or now >= (D.gzAt or 0) then D.gzAt = now + 0.1; D.gz = groundUnder(nx, ny, D.at.Z + 500, D.parts) end
    local nz = D.gz or D.at.Z
    if math.abs(nz - D.at.Z) > 300 then nx, ny, nz = D.at.X, D.at.Y, D.at.Z; D.speed = 0 end   -- (a wall or a drop: stop)
    D.at = { X = nx, Y = ny, Z = D.at.Z + (nz - D.at.Z) * math.min(1, dt * 8) }
    pcall(function() D.root:K2_SetActorLocationAndRotation(D.at, { Pitch = 0, Yaw = D.yaw, Roll = 0 }, false, {}, true) end)
    -- the tracks: one of three shown, stepped every link / 3 of travel
    D.travel = D.travel + math.abs(D.speed) * dt
    local link = ((D.M.spots and D.M.spots.link) or 32.6) / 3
    local k = math.floor(D.travel / link) % 3 + 1
    if k ~= D.trackK then
        for j = 1, 3 do for _, a in pairs(D.tracks[j] or {}) do if valid(a) then pcall(function() a:SetActorHiddenInGame(j ~= k) end) end end end
        D.trackK = k
    end
    -- the turret and guns: aimed at him (a lead on a saucer)
    local lead = vsUFO and 0.9 or 0.3
    local aim = { X = T.X + V.X * lead, Y = T.Y + V.Y * lead, Z = T.Z + V.Z * lead }
    local ad = math.max(1, math.sqrt((aim.X - D.at.X) ^ 2 + (aim.Y - D.at.Y) ^ 2))
    local tw = ((math.deg(math.atan(aim.Y - D.at.Y, aim.X - D.at.X)) - D.yaw - D.turretYaw + 540) % 360) - 180
    D.turretYaw = D.turretYaw + math.max(-70 * dt, math.min(70 * dt, tw))
    local pw = math.max(0, math.min(60, math.deg(math.atan(aim.Z - (D.at.Z + 250), ad))))
    D.gunPitch = D.gunPitch + math.max(-40 * dt, math.min(40 * dt, pw - D.gunPitch))
    if valid(D.turret) then pcall(function() D.turret:K2_GetRootComponent():K2_SetRelativeLocationAndRotation((D.M.spots or {}).turret or { X = -15, Y = 0, Z = 174 }, { Pitch = 0, Yaw = D.turretYaw, Roll = 0 }, false, {}, true) end) end
    if valid(D.guns) then pcall(function() D.guns:K2_GetRootComponent():K2_SetRelativeLocationAndRotation((D.M.spots or {}).guns or { X = 86, Y = 0, Z = 78 }, { Pitch = D.gunPitch, Yaw = 0, Roll = 0 }, false, {}, true) end) end
    -- the barrels slide back 0.4 m when they fire, in turn, and come back
    for _, b in ipairs(D.barrels) do
        if valid(b.a) then
            local back = b.kick and math.max(0, 40 * (1 - (now - b.kick) / 0.15)) or 0
            if back <= 0 then b.kick = nil end
            pcall(function() b.a:K2_GetRootComponent():K2_SetRelativeLocation({ X = b.rel.X - back, Y = b.rel.Y, Z = b.rel.Z }, false, {}, true) end)
        end
    end
    for _, c in ipairs(D.crew) do
        if valid(c.a) and now >= (c.aimAt or 0) then c.aimAt = now + 1; pcall(function() c.a:SetCurrentTarget(D.tgt.pawn) end) end
    end
    if #D.todo > 0 or now - D.born < 5 then return end
    local aimed = math.abs(tw) < 12
    local gz = groundUnder(T.X, T.Y, T.Z + 200, D.parts) or (T.Z - 90)
    local flying = vsUFO or (T.Z - gz) > (CFG.DUSTER_FLAK_ABOVE or 350)
    local function kick()
        D.barrelN = (D.barrelN or 0) % math.max(1, #D.barrels) + 1
        local b = D.barrels[D.barrelN]
        if b then b.kick = now end
        local mz = (D.M.spots and D.M.spots.muzzle) or { X = 270, Y = 0, Z = 0 }
        local br = b and b.rel or { X = 40, Y = 0, Z = 2 }
        return gunWorld({ X = br.X + mz.X, Y = br.Y + mz.Y, Z = br.Z + mz.Z })
    end
    -- FLAK CURTAIN at a flier
    if flying and aimed and not D.curtain and now >= (D.curtainAt or 0) then
        D.curtain = { n = 0, nextAt = now, wide = vsUFO and 2400 or 1200 }
        dlog("flak curtain (%s)", vsUFO and "at a saucer" or "at a flier")
    end
    local C = D.curtain
    if C and now >= C.nextAt then
        C.n = C.n + 1
        C.nextAt = now + 0.22
        local from = kick()
        -- across his way, at his height (never under 3 m over the ground)
        local px, py = -(aim.Y - D.at.Y) / ad, (aim.X - D.at.X) / ad
        local s = ((C.n - 1) / 9 - 0.5) * C.wide
        local burstAt = { X = aim.X + px * s, Y = aim.Y + py * s, Z = math.max(gz + 300, aim.Z + (math.random() - 0.5) * 300) }
        D.shells[#D.shells + 1] = { from = from, to = burstAt, t0 = now }
        snd("gun", from, 1.0, 0.7)
        if C.n >= 10 then D.curtain = nil; D.curtainAt = now + (CFG.DUSTER_CURTAIN_EVERY or 7) end
    end
    -- short bursts from the twin guns at someone on foot
    if not flying and aimed and d < (CFG.DUSTER_GUN_RANGE or 6000) and state.fireProjectile then
        if not D.burst and now >= (D.burstAt or 0) then D.burst = 0 end
        if D.burst and now >= (D.shotAt or 0) then
            D.burst = D.burst + 1
            D.shotAt = now + 0.12
            local from = kick()
            local g = cls(GUN)
            local sp = 250
            if g then
                local okF, pr = pcall(state.fireProjectile, g, from, { X = T.X + (math.random() - 0.5) * sp, Y = T.Y + (math.random() - 0.5) * sp, Z = T.Z + (math.random() - 0.5) * 100 }, nil, 30000, 0, { ignore = D.root })
                if okF and pr then pcall(function() pr:K2_GetRootComponent():IgnoreActorWhenMoving(D.root, true) end) end
                if math.random() < (CFG.DUSTER_HIT_CHANCE or 0.25) and state.gameDamage and (not state.clearShot or state.clearShot(from, D.tgt.pawn, D.parts)) then pcall(state.gameDamage, D.tgt.pawn, CFG.DUSTER_GUN_DAMAGE or 3, nil) end
            end
            if now >= (D.gunSndAt or 0) then D.gunSndAt = now + 0.3; snd("gun", from, 1.0, 1.0) end
            if D.burst >= 8 then D.burst = nil; D.burstAt = now + (CFG.DUSTER_BURST_EVERY or 3) end
        end
    end
end)

-- the shells in flight (0.85 s) and the bursts hanging (2.6 s)
OK.addTickJob("dusterFlak", 0.05, function()
    if not D or D.down then return end
    local now = clk()
    local keep = {}
    for _, s in ipairs(D.shells) do
        if now - s.t0 >= 0.85 then
            -- burst: a pooled puff where the shell was going
            D.flakN = (D.flakN or 0) % math.max(1, #D.flak) + 1
            local f = D.flak[D.flakN]
            if f and valid(f.a) then
                pcall(function() f.a:K2_SetActorLocationAndRotation(s.to, { Pitch = math.random() * 360, Yaw = math.random() * 360, Roll = 0 }, false, {}, true) end)
                -- (build 363: Keaton, "new particle effects need work" - our blocky puff is left
                -- hidden; the game's own burst shows. CFG.DUSTER_FLAK_PUFF = true: both)
                if CFG.DUSTER_FLAK_PUFF == true then pcall(function() if valid(f.a) then f.a:SetActorHiddenInGame(false) end end) end
                f.at, f.until_ = s.to, now + 2.6
            end
            if state.playFx then pcall(state.playFx, "/Game/VFX/PFX/Destructions/Vehicle/PFX_Grenade_Explosion.PFX_Grenade_Explosion", s.to, 0.6) end
            if state.wreckAt then pcall(state.wreckAt, s.to, 40, false, "the Duster's shell") end
            snd("flak", s.to, 0.8, 1.6)
        else keep[#keep + 1] = s end
    end
    D.shells = keep
    local ps = nil
    for _, f in ipairs(D.flak) do
        if f.until_ then
            if now > f.until_ then f.until_ = nil; f.at = nil; pcall(function() if valid(f.a) then f.a:SetActorHiddenInGame(true) end end)
            else
                ps = ps or players()
                for _, p in ipairs(ps) do
                    local dd = (p.l.X - f.at.X) ^ 2 + (p.l.Y - f.at.Y) ^ 2 + (p.l.Z - f.at.Z) ^ 2
                    local r = (OK.nameOf(p.pawn) or ""):find("UFO", 1, true) and 500 or (CFG.DUSTER_FLAK_RADIUS or 150)
                    if dd < r * r and state.gameDamage then pcall(state.gameDamage, p.pawn, (CFG.DUSTER_FLAK_DPS or 20) * 0.05, nil) end
                end
            end
        end
    end
end)

-- a thrown car, or anything pushed into it with PK
OK.addTickJob("dusterThreats", 0.1, function()
    if not (D and D.root and not D.down) or (state.enemyPaused and state.enemyPaused()) then return end
    for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
        local okL, l = pcall(function() return v:K2_GetActorLocation() end)
        if okL and l and onIt(l, D.at, 200) then
            local sp = 0
            pcall(function() local u = v:GetVelocity(); sp = math.sqrt(u.X * u.X + u.Y * u.Y + u.Z * u.Z) end)
            if sp > (CFG.HELI_CAR_SPEED or 700) and os.clock() >= (D.carAt or 0) then D.carAt = os.clock() + 1; damage(CFG.DUSTER_CAR_DAMAGE or D.hpMax * 0.4, "a thrown car", l) end
        end
    end
    for _, p in ipairs(players()) do
        local okH, h = pcall(state.pkHeldOf or function() return nil end, p.pawn)
        if okH and valid(h) and os.clock() >= (D.pkAt or 0) then
            local okL, l = pcall(function() return h:K2_GetActorLocation() end)
            if okL and l and onIt(l, D.at, 150) then D.pkAt = os.clock() + 0.5; damage(25, "PK", l) end
        end
    end
end)

state.ourEnemies = state.ourEnemies or {}
state.ourEnemies.duster = function()
    if not (D and D.hp and D.hp > 0 and D.at and not D.down) then return nil end
    return { { n = "M42 Duster", f = D.hp / D.hpMax, l = D.at, x = D } }
end
dlog("ready")
-- (build 366: PK lifts and throws it - overkill_pkvehicles.lua)
state.pkReg = state.pkReg or {}
state.pkReg.duster = function()
    if D and valid(D.root) and D.down and #D.todo == 0 and state.pkWreck then
    -- (build 384: its wreck can be lifted too)
    return { state.pkWreck and state.pkWreck({ key = "duster", name = "M42 Duster", r = 330, root = D.root, flag = D, ign = D.parts, heavy = CFG.PK_HEAVY_DUSTER or 0.5,
        extra = { D.block }, onLand = function() if D and D.down then D.down = clk() end end,
        get = function() return D and D.at end, set = function(p) if D then D.at = { X = p.X, Y = p.Y, Z = p.Z } end end }) or nil }
    end
    if not (D and valid(D.root) and not D.down and #D.todo == 0) then return nil end
    return { { key = "duster", name = "M42 Duster", r = 330, root = D.root, flag = D, ign = D.parts, heavy = CFG.PK_HEAVY_DUSTER or 0.5,   -- (build 367: a tank, slower to lift and thrown shorter)
        get = function() return D and D.at end,
        set = function(p) if D then D.at = { X = p.X, Y = p.Y, Z = p.Z }; D.speed = 0 end end,
        hurt = function(d, w, at) damage(d, w, at) end,
        hpMax = function() return D.hpMax end } }
end

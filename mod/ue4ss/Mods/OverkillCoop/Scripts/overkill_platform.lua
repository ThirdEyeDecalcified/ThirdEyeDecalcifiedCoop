--[[
  FLYING PLATFORMS (build 355, round 5) - sent from the Spawn page's modded enemies

  A squad of three of our own one-man 1950s flying platforms (model_platform.lua, from the army
  vehicles design thread). Each carries one of the game's own soldiers standing on it, fighting
  with his own gun. The two props turn against each other; the platform tips the way it goes.

  ELECTRIC FENCE: every so often two of them pull out about 10 m apart either side of a
  player, aim their spark guns at each other, and after 1.6 s an arc links them. They sweep it
  across the player for 4 s; it hurts whoever is close to the line.
  RIDER OFF: kill the soldier, or take him (Puppet, PK): the platform spins up and away for 3 s
  and crashes. Shoot the platform itself (or ram it with a car or PK) and it goes the same way.
  A player in the saucer: they spread 25-30 m apart at its height and close the fence on it.
  Gone when every player is down, with the map, or when another squad is sent.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function plog(fmt, ...) log("Platforms: " .. fmt, ...) end
local function clk() return state.enemyNow and state.enemyNow() or os.clock() end

local M = nil
local function plainModel()
    if M then return M end
    local ok, m = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_platform.lua")
    if ok and type(m) == "table" and m.parts then M = m else plog("the model couldn't be read (%s)", tostring(m)) end
    return M
end
-- (build 387: the design's fitted picture over the whole model, as the Duster's - overkill_matprobe.lua)
local function model()
    local m = plainModel()
    return (m and state.fittedModel and state.fittedModel("platform", m)) or m
end
local PARTS = { "frame", "duct_left", "duct_right", "gun", "prop_top", "prop_low" }
local SPOT = { gun = "gun", prop_top = "prop_top", prop_low = "prop_low" }
local RIDERS = { "BP_Character_Enemy_Soldier_Base", "BP_Character_Enemy_Soldier_Sergeant" }
local SND = {
    hum = "/Game/Audio/Cues/Vehicle/s_vehicle_basic_cue.s_vehicle_basic_cue",
    hit = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_damage_hull_cue.s_vehicle_tank_damage_hull_cue",
    die = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_destroy_cue.s_vehicle_tank_destroy_cue",
}
if state.bankAdd then for _, p in pairs(SND) do pcall(state.bankAdd, p) end end
local function snd(key, at, vol, pitch) if state.enemySound then pcall(state.enemySound, SND[key], at, vol, pitch) end end

local Q = nil   -- the squad: { list = { platform... }, arcs = { a1, a2 }, mats, todo }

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

local function allParts()
    local out = {}
    if not Q then return out end
    for _, p in ipairs(Q.list) do for _, a in ipairs(p.parts) do out[#out + 1] = a end end
    return out
end

local function clear(why)
    if not Q then return end
    for _, p in ipairs(Q.list) do
        for _, a in ipairs(p.parts) do release(a) end
        if valid(p.rider) and not p.riderGone then pcall(function() p.rider:K2_DestroyActor() end) end
    end
    for _, a in ipairs(Q.arcs or {}) do release(a) end
    if state.shotWatch then state.shotWatch.platforms = nil end
    plog("taken away (%s)", why)
    Q = nil
end
OK.onWorldChange(function() Q = nil; if state.shotWatch then state.shotWatch.platforms = nil end end)
if state.onPlayersDown then state.onPlayersDown("flying platforms", function() if Q then clear("every player is down") end end) end

-- in the world: the platform's place and turn applied to one of its spots
local function toWorld(p, sp)
    local y = math.rad(p.yaw)
    return { X = p.at.X + math.cos(y) * sp.X - math.sin(y) * sp.Y, Y = p.at.Y + math.sin(y) * sp.X + math.cos(y) * sp.Y, Z = p.at.Z + sp.Z }
end
local function muzzleOf(p)
    local g = (Q.M.spots and Q.M.spots.gun) or { X = 86, Y = 0, Z = 183 }
    local m = (Q.M.spots and Q.M.spots.muzzle) or { X = 93, Y = 0, Z = 4 }
    return toWorld(p, { X = g.X + m.X, Y = g.Y + m.Y, Z = g.Z + m.Z })
end

-- the rider goes: spun up and away for 3 s, then a crash
local function knockOff(p, why)
    if p.down then return end
    p.down = { at = clk(), vz = 900, spin = 200 }
    if valid(p.rider) then
        if state.seatFree then state.seatFree(p.rider, true) end
    end
    p.riderGone = true
    plog("platform %d: %s - spinning away", p.k, why)
end
local function damage(p, dmg, what, at)
    if p.down or p.hp <= 0 then return end
    p.hp = p.hp - dmg
    if os.clock() >= (p.hitSndAt or 0) then p.hitSndAt = os.clock() + 0.3; snd("hit", at, 0.8, 1.4) end
    if p.hp <= 0 then knockOff(p, "shot down (" .. tostring(what) .. ")") end
end

local function onIt(l, c, pad)
    pad = pad or 0
    local dx, dy, dz = l.X - c.X, l.Y - c.Y, l.Z - c.Z
    return dx * dx + dy * dy < (200 + pad) ^ 2 and dz > -120 - pad and dz < 200 + pad
end

local function seatRider(p)
    if not state.spawnNpcAtQueued then return end
    local st = (Q.M.spots and Q.M.spots.stand) or { X = -6, Y = 0, Z = 65 }
    local at = toWorld(p, { X = st.X, Y = st.Y, Z = st.Z + 92 })
    local mine = Q
    local function seat(a)
        if not valid(a) then return false end
        if Q ~= mine or p.down or not valid(p.root) then pcall(function() a:K2_DestroyActor() end) return true end
        -- (build 363: held on the platform every frame, not attached - see overkill_seats.lua)
        if not (state.seatHold and state.seatHold(a, p.root, st, 0, "platform " .. p.k .. " rider")) then pcall(function() a:K2_DestroyActor() end) return true end
        p.rider, p.seated = a, true
        plog("platform %d: rider %s on board", p.k, OK.shortName(a) or "?")
        return true
    end
    state.spawnNpcAtQueued(CFG.PLATFORM_RIDER or RIDERS[1], at, p.yaw, function(a)
        if not seat(a) then state.spawnNpcAtQueued(RIDERS[2], at, p.yaw, seat) end
    end)
end

local function drawPart(p, name)
    local surf = Q.M.parts[name]
    if not surf then return end
    local list = {}
    for paint, d in pairs(surf) do list[#list + 1] = { paint, d, Q.mats[paint] } end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local ok, a, why = pcall(state.modelParts, list, "platform " .. name, false)
    if not ok then why = a; a = nil end
    if not valid(a) then
        plog("platform %d part %s couldn't be drawn (%s)", p.k, name, tostring(why))
        if name == "frame" then p.dead = true end
        return
    end
    p.parts[#p.parts + 1] = a
    if name == "frame" then
        p.root = a
        pcall(function() a:K2_SetActorLocationAndRotation(p.at, { Pitch = 0, Yaw = p.yaw, Roll = 0 }, false, {}, true) end)
        if state.enemyLoop and p.k == 1 then p.hum = state.enemyLoop(SND.hum, a, CFG.PLATFORM_HUM_VOLUME or 0.6, 1.9) end
        return
    end
    local rel = { X = 0, Y = 0, Z = 0 }
    if SPOT[name] and Q.M.spots and Q.M.spots[SPOT[name]] then rel = Q.M.spots[SPOT[name]] end
    pcall(function() a:K2_AttachToComponent(p.root:K2_GetRootComponent(), FName("None"), 0, 0, 0, false) end)
    pcall(function() a:K2_GetRootComponent():K2_SetRelativeLocationAndRotation(rel, { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true) end)
    if name == "prop_top" or name == "prop_low" then p.spin[#p.spin + 1] = { a = a, rate = name == "prop_top" and 1400 or -1400, rel = rel, yaw = 0 } end
    if name == "gun" then p.gun = { a = a, rel = rel } end
end
local function drawArc(name)
    local surf = Q.M.parts[name]
    if not surf then return end
    local list = {}
    for paint, d in pairs(surf) do list[#list + 1] = { paint, d, Q.arcMat or Q.mats[paint] } end
    local ok, a = pcall(state.modelParts, list, "platform " .. name, false)
    if ok and valid(a) then
        pcall(function() a:SetActorHiddenInGame(true) end)
        Q.arcs[#Q.arcs + 1] = a
    end
end

function state.spawnPlatforms()
    if not state.modelParts then return false end
    local m = model()
    if not m then return false end
    local ps = players()
    if #ps == 0 then return false end
    OK.runGame("platformsMake", function()
        if Q then clear("another squad was sent") end
        local p1 = ps[1]
        local yaw = 0
        pcall(function() yaw = p1.pawn:K2_GetActorRotation().Yaw end)
        local y = math.rad(yaw)
        Q = { M = m, list = {}, arcs = {}, todo = {}, mats = {}, glow = {}, tgt = p1, born = clk(), fenceAt = clk() + (CFG.PLATFORM_FENCE_FIRST or 10) }
        for name, c in pairs(m.colours or {}) do
            local g = name:find("^glow_") and 1 or nil
            local mid = state.paintMat and state.paintMat(c, g)
            if mid then if g then Q.glow[name] = mid end; Q.mats[name] = mid end
        end
        if m.fitted and state.fittedMats then state.fittedMats(m.fitted, Q.mats) end
        -- (the arc: a bright pale blue, lit)
        local arcMat = state.paintMat and state.paintMat({ 0.55, 0.8, 1.0 }, 1)
        Q.arcMat = arcMat
        local n = math.max(1, math.min(4, CFG.PLATFORM_SQUAD or 3))
        for k = 1, n do
            local a = y + (k - (n + 1) / 2) * 0.35
            local at = { X = p1.l.X + math.cos(a) * 5000, Y = p1.l.Y + math.sin(a) * 5000, Z = p1.l.Z + 1500 }
            Q.list[k] = { k = k, at = at, yaw = yaw + 180, parts = {}, spin = {}, hp = CFG.PLATFORM_HP or 60, vel = { X = 0, Y = 0, Z = 0 }, slot = (k - 1) / n * 2 * math.pi }
            for _, name in ipairs(PARTS) do Q.todo[#Q.todo + 1] = { k = k, name = name } end
            Q.todo[#Q.todo + 1] = { k = k, rider = true }
        end
        Q.todo[#Q.todo + 1] = { arc = "arc1" }
        Q.todo[#Q.todo + 1] = { arc = "arc2" }
        -- (build 392: a second wire under the first, so it reads as a fence)
        if CFG.PLATFORM_FENCE_WIRES ~= 1 then Q.todo[#Q.todo + 1] = { arc = "arc1" }; Q.todo[#Q.todo + 1] = { arc = "arc2" } end
        plog("a squad of %d coming in, 50 m ahead of P1 (%d steps to draw)", n, #Q.todo)
        state.shotWatch = state.shotWatch or {}
        state.shotWatch.platforms = function(e, powerOf)
            if not (Q and e.mine and e.at) then return end
            for _, p in ipairs(Q.list) do
                if not p.down and p.at and onIt(e.at, p.at) then damage(p, (powerOf and powerOf(e.n) or 1) * (CFG.PLATFORM_DAMAGE or 1.0), e.n, e.at) end
            end
        end
    end)
    return true
end

OK.addTickJob("platformDraw", 0.15, function()
    if not (Q and #Q.todo > 0) then return end
    local t = table.remove(Q.todo, 1)
    local ok, err = pcall(function()
        if t.arc then drawArc(t.arc)
        else
            local p = Q.list[t.k]
            if p and not p.dead then if t.rider then seatRider(p) else drawPart(p, t.name) end end
        end
    end)
    if not ok then plog("drawing stopped: %s", tostring(err)) end
    if Q and #Q.todo == 0 then plog("all drawn (%d parts)", #allParts()) end
end)

-- the fence: two platforms, the arc between their muzzles
local function arcShow(a, b, now)
    local A, B = muzzleOf(a), muzzleOf(b)
    local dx, dy, dz = B.X - A.X, B.Y - A.Y, B.Z - A.Z
    local d = math.sqrt(dx * dx + dy * dy + dz * dz)
    if d < 1 then return nil end
    local yaw = math.deg(math.atan(dy, dx))
    local pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy)))
    local which = (math.floor(now * 16) % 2) + 1
    -- (build 392, Keaton: "the laser attack the flying fans do is confusing". Two wires, one
    -- 90 cm under the other, each flickering between its two shapes: a fence, not a laser)
    for k, arc in ipairs(Q.arcs) do
        if valid(arc) then
            local wire = (k > 2) and 2 or 1
            local low = wire == 2 and (CFG.PLATFORM_FENCE_GAP or 90) or 0
            if (k - 1) % 2 + 1 == which then
                pcall(function()
                    arc:K2_SetActorLocationAndRotation({ X = A.X, Y = A.Y, Z = A.Z - low }, { Pitch = pitch, Yaw = yaw, Roll = math.random() * 360 }, false, {}, true)
                    arc:SetActorScale3D({ X = d / 100, Y = 1, Z = 1 })
                    arc:SetActorHiddenInGame(false)
                end)
            else pcall(function() arc:SetActorHiddenInGame(true) end) end
        end
    end
    return A, B
end
local function arcHide() for _, arc in ipairs((Q and Q.arcs) or {}) do if valid(arc) then pcall(function() arc:SetActorHiddenInGame(true) end) end end end
local function distToSeg(P, A, B)
    local abx, aby, abz = B.X - A.X, B.Y - A.Y, B.Z - A.Z
    local l2 = abx * abx + aby * aby + abz * abz
    local t = l2 > 0 and math.max(0, math.min(1, ((P.X - A.X) * abx + (P.Y - A.Y) * aby + (P.Z - A.Z) * abz) / l2)) or 0
    local x, y, z = A.X + abx * t - P.X, A.Y + aby * t - P.Y, A.Z + abz * t - P.Z
    return math.sqrt(x * x + y * y + z * z)
end

OK.addTickJob("platformFly", 0.02, function()
    if not Q then return end
    local now = clk()
    local dt = math.min(0.05, now - (Q.last or now))
    Q.last = now
    if dt <= 0 then return end
    local paused = state.enemyPaused and state.enemyPaused()
    -- the target: the nearest player to the squad, every 6 s
    if now >= (Q.pickAt or 0) then
        Q.pickAt = now + 6
        local c = Q.list[1] and Q.list[1].at
        local best, bd = nil, nil
        for _, pl in ipairs(players()) do
            local dd = c and ((pl.l.X - c.X) ^ 2 + (pl.l.Y - c.Y) ^ 2) or 0
            if not bd or dd < bd then best, bd = pl, dd end
        end
        if best then Q.tgt = best end
    end
    local T = nil
    pcall(function() if valid(Q.tgt.pawn) then T = Q.tgt.pawn:K2_GetActorLocation() end end)
    local vsUFO = T and (OK.nameOf(Q.tgt.pawn) or ""):find("UFO", 1, true) ~= nil
    -- the fence: who, and how far along
    local F = Q.fence
    local alive = {}
    for _, p in ipairs(Q.list) do if valid(p.root) and not p.down and not p.dead and not p.pk and #Q.todo == 0 then alive[#alive + 1] = p end end
    if not F and T and not paused and #alive >= 2 and now >= Q.fenceAt then
        local a, b = alive[1], alive[2]
        F = { a = a, b = b, t0 = now, side = (math.random() < 0.5) and -1 or 1 }
        Q.fence = F
        plog("electric fence: platforms %d and %d", a.k, b.k)
        -- (build 392: a warning while it charges - who it's for, what it is, what to do)
        if state.toast and CFG.PLATFORM_FENCE_WARN ~= false then pcall(state.toast, "ELECTRIC FENCE charging between two platforms - get clear or shoot one down!", 2.5, { R = 1, G = 0.55, B = 0.15, A = 1 }) end
    end
    -- (build 392: sparks gather at both guns during the 1.6 s charge, so you see where the wire will run)
    if F and now - F.t0 < 1.6 and state.playFx and now >= (Q.chargeFxAt or 0) then
        Q.chargeFxAt = now + 0.4
        for _, p in ipairs({ F.a, F.b }) do
            local okM, mz = pcall(muzzleOf, p)
            if okM and mz then
                local okF, c = pcall(state.playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtract_ripple_chargeUp.PFX_BrainExtract_ripple_chargeUp", mz, 0.6)
                if okF and c then OK.later(0.5, "fenceCharge" .. tostring(p.k) .. math.floor(now * 10), function() if valid(c) then pcall(function() c:Deactivate() end) end end, true) end
            end
        end
    end
    if F and (F.a.down or F.b.down or now - F.t0 > 1.6 + (CFG.PLATFORM_FENCE_SECONDS or 4)) then
        Q.fence, F = nil, nil
        arcHide()
        Q.fenceAt = now + (CFG.PLATFORM_FENCE_EVERY or 12)
    end
    local remaining = 0
    for _, p in ipairs(Q.list) do
        if valid(p.root) then
            remaining = remaining + 1
            for _, s in ipairs(p.spin) do
                s.yaw = (s.yaw + s.rate * dt) % 360
                if valid(s.a) then pcall(function() s.a:K2_GetRootComponent():K2_SetRelativeLocationAndRotation(s.rel, { Pitch = 0, Yaw = s.yaw, Roll = 0 }, false, {}, true) end) end
            end
            -- the rider gone (killed, or taken with Puppet or PK): it spins away
            if not p.down and valid(p.rider) then
                local dead = state.deadChar and state.deadChar(p.rider)
                -- (build 373: it asked whether he was attached - since 363 riders are held, not
                -- attached, so every platform "lost" its rider and spun away on its own)
                if dead then knockOff(p, "rider killed")
                elseif state.seatHeld and p.seated and not state.seatHeld(p.rider) then knockOff(p, "rider taken off") end
            end
            if p.down then
                local d = p.down
                if d.landed then
                    if now - d.landed > 8 then for _, a in ipairs(p.parts) do release(a) end; p.parts = {}; p.root = nil end
                else
                    local spinUp = now - d.at < (CFG.PLATFORM_SPIN_UP or 3)
                    d.vz = spinUp and 700 or (d.vz - 980 * dt)
                    d.spin = math.min(900, d.spin + 300 * dt)
                    p.yaw = p.yaw + d.spin * dt
                    local nxt = { X = p.at.X + p.vel.X * dt * 0.5, Y = p.at.Y + p.vel.Y * dt * 0.5, Z = p.at.Z + d.vz * dt }
                    if not d.gz or os.clock() >= (d.traceAt or 0) then d.traceAt = os.clock() + 0.1; d.gz = groundUnder(nxt.X, nxt.Y, nxt.Z + 200, p.parts) end
                    -- (another platform hit on the way: both go)
                    for _, o in ipairs(Q.list) do
                        if o ~= p and not o.down and o.at and (o.at.X - nxt.X) ^ 2 + (o.at.Y - nxt.Y) ^ 2 + (o.at.Z - nxt.Z) ^ 2 < 350 * 350 then knockOff(o, "hit by another platform") end
                    end
                    if (not spinUp and d.gz and nxt.Z - 92 <= d.gz) or now - d.at > 12 then
                        if d.gz then nxt.Z = d.gz + 92 end
                        d.landed = now
                        if state.bigBoom then pcall(state.bigBoom, nxt, 1.2) end
                        snd("die", nxt, 1.0, 1.2)
                        if valid(p.rider) and state.gameDamage then pcall(state.gameDamage, p.rider, 100000.0, nil) end
                        plog("platform %d crashed", p.k)
                    end
                    p.at = nxt
                    pcall(function() p.root:K2_SetActorLocationAndRotation(nxt, { Pitch = 20, Yaw = p.yaw, Roll = 25 }, false, {}, true) end)
                end
            elseif T and not paused and not p.pk then
                -- where it wants to be: its slot round the target, or its place in the fence
                local want
                local R = vsUFO and (CFG.PLATFORM_VS_SAUCER_RANGE or 1400) or (CFG.PLATFORM_RANGE or 1600)
                local inFence = F and (p == F.a or p == F.b)
                if inFence then
                    -- either side of him, 5 m out (14 m against a saucer), swept across him
                    local half = vsUFO and 1400 or 500
                    local base = math.atan(T.Y - p.at.Y, T.X - p.at.X)
                    F.ang = F.ang or base
                    local sweep = ((now - F.t0) - 1.6) / (CFG.PLATFORM_FENCE_SECONDS or 4)
                    local across = (math.max(0, math.min(1, sweep)) * 2 - 1) * 800 * F.side
                    local px, py = -math.sin(F.ang), math.cos(F.ang)
                    local s = (p == F.a) and -1 or 1
                    want = { X = T.X + math.cos(F.ang) * s * half + px * across, Y = T.Y + math.sin(F.ang) * s * half + py * across, Z = T.Z + (vsUFO and 0 or -150) }
                else
                    p.slot = p.slot + dt * (CFG.PLATFORM_CIRCLE or 0.25)
                    want = { X = T.X + math.cos(p.slot) * R, Y = T.Y + math.sin(p.slot) * R, Z = T.Z + (vsUFO and 0 or (CFG.PLATFORM_HEIGHT or 500)) }
                end
                -- never into the ground
                if not p.gz or now >= (p.gzAt or 0) then p.gzAt = now + 0.2; p.gz = groundUnder(p.at.X, p.at.Y, p.at.Z + 2000, allParts()) end
                if p.gz then want.Z = math.max(want.Z, p.gz + (inFence and 100 or 250)) end
                local mx, my, mz = want.X - p.at.X, want.Y - p.at.Y, want.Z - p.at.Z
                local md = math.sqrt(mx * mx + my * my + mz * mz)
                local top = (CFG.PLATFORM_SPEED or 1100)
                local k = md > 1 and math.min(top, md * 2) / md or 0
                local tv = { X = mx * k, Y = my * k, Z = mz * k }
                local a = math.min(1, dt * 2.5)
                p.vel = { X = p.vel.X + (tv.X - p.vel.X) * a, Y = p.vel.Y + (tv.Y - p.vel.Y) * a, Z = p.vel.Z + (tv.Z - p.vel.Z) * a }
                local px, py = p.at.X + p.vel.X * dt, p.at.Y + p.vel.Y * dt
                local blocked = false
                if state.wallXY then px, py, blocked = state.wallXY("platform " .. p.k, p.at, px, py, 150, Q.parts, 0) end
                if blocked then p.vel = { X = (px - p.at.X) / dt, Y = (py - p.at.Y) / dt, Z = p.vel.Z } end
                p.at = { X = px, Y = py, Z = p.at.Z + p.vel.Z * dt + math.sin(now * 2 + p.k) * 10 * dt }
                -- face: the other fence platform when fencing, else the target
                local fx, fy = T.X, T.Y
                if inFence then local o = (p == F.a) and F.b or F.a; fx, fy = o.at.X, o.at.Y end
                local face = math.deg(math.atan(fy - p.at.Y, fx - p.at.X))
                local dy = ((face - p.yaw + 540) % 360) - 180
                p.yaw = p.yaw + math.max(-120 * dt, math.min(120 * dt, dy))
                -- tipped the way it's going, up to 25 degrees
                local yr = math.rad(p.yaw)
                local fwd = p.vel.X * math.cos(yr) + p.vel.Y * math.sin(yr)
                local side = -p.vel.X * math.sin(yr) + p.vel.Y * math.cos(yr)
                local pitch = math.max(-25, math.min(25, -fwd / top * 25))
                local roll = math.max(-25, math.min(25, side / top * 25))
                pcall(function() p.root:K2_SetActorLocationAndRotation(p.at, { Pitch = pitch, Yaw = p.yaw, Roll = roll }, false, {}, true) end)
                if valid(p.rider) and now >= (p.aimAt or 0) then
                    p.aimAt = now + 1
                    pcall(function() p.rider:SetCurrentTarget(Q.tgt.pawn) end)
                end
            end
        end
    end
    -- the arc: linked after 1.6 s, hurting near the line
    if F then
        if now - F.t0 >= 1.6 then
            local A, B = arcShow(F.a, F.b, now)
            if A and now >= (Q.zapAt or 0) then
                Q.zapAt = now + 0.1
                for _, pl in ipairs(players()) do
                    -- (his body from the knees to the head)
                    local dmin = 1e9
                    for _, up in ipairs({ -40, 30, 90 }) do
                        dmin = math.min(dmin, distToSeg({ X = pl.l.X, Y = pl.l.Y, Z = pl.l.Z + up }, A, B))
                        if #Q.arcs > 2 then local g = CFG.PLATFORM_FENCE_GAP or 90; dmin = math.min(dmin, distToSeg({ X = pl.l.X, Y = pl.l.Y, Z = pl.l.Z + up }, { X = A.X, Y = A.Y, Z = A.Z - g }, { X = B.X, Y = B.Y, Z = B.Z - g })) end
                    end
                    if dmin < (vsUFO and 450 or (CFG.PLATFORM_FENCE_WIDTH or 150)) and state.gameDamage then
                        pcall(state.gameDamage, pl.pawn, (CFG.PLATFORM_FENCE_DPS or 25) * 0.1, nil)
                        if not Q.zapLogged then Q.zapLogged = true; plog("the fence caught a player") end
                    end
                end
                if state.bossShot and now >= (Q.teslaAt or 0) then
                    Q.teslaAt = now + (CFG.PLATFORM_FENCE_BOLT_EVERY or 0.6)
                    pcall(state.bossShot, "tesla", A, B, 5000, { ignore = F.a.root })
                end
            end
        else arcHide() end
    end
    if remaining == 0 and #Q.todo == 0 then clear("all down") end
end)

-- a thrown car, or anything pushed into one with PK
OK.addTickJob("platformThreats", 0.1, function()
    if not Q or (state.enemyPaused and state.enemyPaused()) then return end
    local cars = state.wheelCars and state.wheelCars() or {}
    for _, p in ipairs(Q.list) do
        if p.at and not p.down and valid(p.root) then
            for _, v in ipairs(cars) do
                local okL, l = pcall(function() return v:K2_GetActorLocation() end)
                if okL and l and onIt(l, p.at, 250) then
                    local sp = 0
                    pcall(function() local u = v:GetVelocity(); sp = math.sqrt(u.X * u.X + u.Y * u.Y + u.Z * u.Z) end)
                    if sp > 500 or l.Z > p.at.Z - 150 then damage(p, 1000, "a thrown car", l) end
                end
            end
            for _, pl in ipairs(players()) do
                local okH, h = pcall(state.pkHeldOf or function() return nil end, pl.pawn)
                if okH and valid(h) and not (valid(p.rider) and OK.keyOf(h) == OK.keyOf(p.rider)) then
                    local okL, l = pcall(function() return h:K2_GetActorLocation() end)
                    if okL and l and onIt(l, p.at, 200) then damage(p, 1000, "PK", l) end
                end
            end
        end
    end
end)

state.ourEnemies = state.ourEnemies or {}
state.ourEnemies.platforms = function()
    if not Q then return nil end
    local out = {}
    for _, p in ipairs(Q.list) do
        if p.at and not p.down and valid(p.root) then out[#out + 1] = { n = "Flying platform", f = math.max(0, p.hp) / (CFG.PLATFORM_HP or 60), l = p.at } end
    end
    return out
end
plog("ready")
-- (build 366: PK lifts and throws it - overkill_pkvehicles.lua)
state.pkReg = state.pkReg or {}
state.pkReg.platforms = function()
    if not (Q and #Q.todo == 0) then return nil end
    local out = {}
    for _, p in ipairs(Q.list) do
        if valid(p.root) and not p.down and not p.dead then
            local me = p
            out[#out + 1] = { key = "platform" .. p.k, name = "flying platform " .. p.k, r = 170, root = p.root, flag = p, ign = Q.parts, heavy = 0,
                get = function() return me.at end,
                set = function(pos) me.at = { X = pos.X, Y = pos.Y, Z = pos.Z }; me.vel = { X = 0, Y = 0, Z = 0 } end,
                hurt = function(d, w, at) damage(me, d, w, at) end,
                hpMax = function() return CFG.PLATFORM_HP or 60 end }
        end
    end
    return out
end

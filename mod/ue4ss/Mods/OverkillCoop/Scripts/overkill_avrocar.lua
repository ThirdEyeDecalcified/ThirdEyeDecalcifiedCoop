--[[
  AVROCAR (build 360, round 6) - sent from the Spawn page's modded enemies

  Our own Avrocar, the Army's 1959 test saucer (model_avrocar.lua, from the secret test craft
  design). It hovers 1.35 m off the ground, always wobbling, its fan turning, with two of the
  game's own soldiers standing in its two open seats and fighting with their own guns.

  SKIPPING STONE (its signature): 1.7 s of revving and spinning, then three hops, 0.95 s each,
  5.5 m long and 3 m high, at where the player stood (aimed again before each hop). Each landing
  sends out a dust ring to 7 m that only hurts someone on the ground. Then it is DIZZY for 2.5 s,
  wobbling twice as much: hits on it count double then.
  Beaten: at no health it flips over (1.1 s), spins on its back for 3.6 s and blows up; the
  soldiers fall off. A thrown car or PK hurts it like a shot.
  A player in the saucer: it can't climb, so it keeps under the saucer where it's hard to hit,
  and the soldiers shoot up.
  Gone when every player is down, with the map, or when another is sent.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function alog(fmt, ...) log("Avrocar: " .. fmt, ...) end
local function clk() return state.enemyNow and state.enemyNow() or os.clock() end

local M, RINGM = nil, nil
local function plainModel()
    if M then return M end
    local ok, m = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_avrocar.lua")
    if ok and type(m) == "table" and m.parts then M = m else alog("the model couldn't be read (%s)", tostring(m)) end
    -- (the dust ring: the Ontos model's "shock", a flat ring 1 m round)
    local ok2, o = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_ontos.lua")
    if ok2 and type(o) == "table" and o.parts and o.parts.shock then RINGM = { parts = { shock = o.parts.shock }, colours = o.colours } end
    return M
end
-- (build 387: the design's fitted picture over the whole model, as the Duster's - overkill_matprobe.lua)
local function model()
    local m = plainModel()
    return (m and state.fittedModel and state.fittedModel("avrocar", m)) or m
end
local CREW = { "BP_Character_Enemy_Soldier_Base", "BP_Character_Enemy_Soldier_Sergeant" }
local SND = {
    hum = "/Game/Audio/Cues/Vehicle/s_vehicle_basic_cue.s_vehicle_basic_cue",
    hit = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_damage_hull_cue.s_vehicle_tank_damage_hull_cue",
    die = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_destroy_cue.s_vehicle_tank_destroy_cue",
}
-- (build 363: the game's own ground smoke wave for its landings, not a grenade blast)
local DUST = "/Game/VFX/PFX/Destructions/Buildings/Phase_3/PFX_smokeWave_circle_01_small_chickenCoop.PFX_smokeWave_circle_01_small_chickenCoop"
if state.bankAdd then pcall(state.bankAdd, DUST); for _, p in pairs(SND) do pcall(state.bankAdd, p) end end
local function snd(key, at, vol, pitch) if state.enemySound then pcall(state.enemySound, SND[key], at, vol, pitch) end end

local A = nil
local HOVER = 135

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
    if not A then return end
    for _, a in ipairs(A.parts) do release(a) end
    for _, c in ipairs(A.crew) do if valid(c.a) and not c.off then pcall(function() c.a:K2_DestroyActor() end) end end
    if state.shotWatch then state.shotWatch.avrocar = nil end
    alog("taken away (%s)", why)
    A = nil
end
OK.onWorldChange(function() A = nil; if state.shotWatch then state.shotWatch.avrocar = nil end end)
if state.onPlayersDown then state.onPlayersDown("Avrocar", function() if A then clear("every player is down") end end) end

local function onIt(l, pad)
    pad = pad or 0
    local dx, dy, dz = l.X - A.at.X, l.Y - A.at.Y, l.Z - A.at.Z
    return dx * dx + dy * dy < (280 + pad) ^ 2 and dz > -110 - pad and dz < 130 + pad
end
local function crewOff()
    for _, c in ipairs(A.crew) do
        if valid(c.a) and not c.off then
            c.off = true
            if state.seatFree then state.seatFree(c.a, true) end
        end
    end
end
local function damage(dmg, what, at)
    if not A or A.flip or A.hp <= 0 then return end
    if A.dizzyUntil and clk() < A.dizzyUntil then dmg = dmg * 2 end
    A.hp = A.hp - dmg
    A.hits = A.hits + 1
    if A.hits <= 8 or A.hp <= 0 then alog("hit by %s (-%.1f, %.0f of %.0f left)", tostring(what), dmg, math.max(0, A.hp), A.hpMax) end
    if os.clock() >= (A.hitSndAt or 0) then A.hitSndAt = os.clock() + 0.3; snd("hit", at, 0.9, 1.3) end
    if A.hp <= 0 then
        A.flip = clk()
        A.hop, A.rev = nil, nil
        crewOff()
        alog("flipping over")
    end
end

local function draw(name, src)
    src = src or A.M
    local surf = src.parts[name]
    if not surf then return nil end
    local list = {}
    for paint, d in pairs(surf) do list[#list + 1] = { paint, d, A.mats[paint] } end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local ok, a, why = pcall(state.modelParts, list, "avrocar " .. name, false)
    if not ok then why = a; a = nil end
    if not valid(a) then alog("part %s couldn't be drawn (%s)", name, tostring(why)); return nil end
    A.parts[#A.parts + 1] = a
    return a
end
local function hang(a, rel)
    if not (valid(a) and valid(A.root)) then return end
    pcall(function() a:K2_AttachToComponent(A.root:K2_GetRootComponent(), FName("None"), 0, 0, 0, false) end)
    pcall(function() a:K2_GetRootComponent():K2_SetRelativeLocationAndRotation(rel or { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true) end)
end

local function steps()
    local S = A.M.spots or {}
    local out = {}
    out[#out + 1] = function()
        A.root = draw("frame")
        if not A.root then clear("no frame") return end
        pcall(function() A.root:K2_SetActorLocationAndRotation(A.at, { Pitch = 0, Yaw = A.yaw, Roll = 0 }, false, {}, true) end)
        if state.enemyLoop then state.enemyLoop(SND.hum, A.root, CFG.AVROCAR_HUM_VOLUME or 0.8, 1.5) end
    end
    for _, n in ipairs({ "rim_front", "rim_left", "rim_right" }) do out[#out + 1] = function() hang(draw(n)) end end
    out[#out + 1] = function() A.fan = draw("fan"); hang(A.fan, S.fan) end
    for k = 1, 2 do
        out[#out + 1] = function()
            if not RINGM then return end
            local a = draw("shock", RINGM)
            if a then pcall(function() a:SetActorHiddenInGame(true) end); A.rings[#A.rings + 1] = { a = a } end
        end
    end
    for k, sp in ipairs(S.stand or {}) do
        out[#out + 1] = function()
            if not (state.spawnNpcAtQueued and valid(A.root)) then return end
            local mine = A
            local at = { X = A.at.X, Y = A.at.Y, Z = A.at.Z + 300 }
            local function seat(a)
                if not valid(a) then return false end
                if A ~= mine or A.flip or not valid(A.root) then pcall(function() a:K2_DestroyActor() end) return true end
                -- (build 363: held on his seat every frame, not attached - see overkill_seats.lua)
                if not (state.seatHold and state.seatHold(a, A.root, sp, 0, "Avrocar crew " .. k)) then pcall(function() a:K2_DestroyActor() end) return true end
                A.crew[#A.crew + 1] = { a = a }
                alog("crew %d: %s on board", k, OK.shortName(a) or "?")
                return true
            end
            state.spawnNpcAtQueued(CREW[1], at, A.yaw, function(a) if not seat(a) then state.spawnNpcAtQueued(CREW[2], at, A.yaw, seat) end end)
        end
    end
    return out
end

function state.spawnAvrocar()
    if not state.modelParts then return false end
    local m = model()
    if not m then return false end
    local ps = players()
    if #ps == 0 then return false end
    OK.runGame("avrocarMake", function()
        if A then clear("another was sent") end
        local p = ps[1]
        local yaw = 0
        pcall(function() if valid(p.pawn) then yaw = p.pawn:K2_GetActorRotation().Yaw end end)
        local y = math.rad(yaw)
        local at = { X = p.l.X + math.cos(y) * 2500, Y = p.l.Y + math.sin(y) * 2500, Z = p.l.Z }
        local gz = groundUnder(at.X, at.Y, at.Z + 3000)
        at.Z = (gz or (p.l.Z - 90)) + HOVER
        A = { M = m, at = at, yaw = yaw + 180, parts = {}, crew = {}, rings = {}, mats = {}, hp = CFG.AVROCAR_HP or 200, hits = 0,
              tgt = p, born = clk(), fanYaw = 0, spinYaw = 0, skipAt = clk() + (CFG.AVROCAR_FIRST or 7) }
        A.hpMax = A.hp
        local cols = {}
        for k, v in pairs(m.colours or {}) do cols[k] = v end
        for k, v in pairs((RINGM and RINGM.colours) or {}) do if not cols[k] then cols[k] = v end end
        for name, c in pairs(cols) do
            local mid = state.paintMat and state.paintMat(c, name:find("^glow_") and 1 or nil)
            if mid then A.mats[name] = mid end
        end
        if m.fitted and state.fittedMats then state.fittedMats(m.fitted, A.mats) end
        A.todo = steps()
        alog("coming in, 25 m ahead of P1 (%d steps to draw)", #A.todo)
        state.shotWatch = state.shotWatch or {}
        state.shotWatch.avrocar = function(e, powerOf)
            if not (A and A.root and not A.flip and e.mine and e.at) then return end
            if onIt(e.at) then damage((powerOf and powerOf(e.n) or 1) * (CFG.AVROCAR_DAMAGE or 1.0), e.n, e.at) end
        end
    end)
    return true
end

OK.addTickJob("avrocarDraw", 0.15, function()
    if not (A and A.todo and #A.todo > 0) then return end
    local f = table.remove(A.todo, 1)
    local ok, err = pcall(f)
    if not ok then alog("drawing stopped: %s", tostring(err)) end
    if A and #A.todo == 0 then alog("all drawn (%d parts)", #A.parts) end
end)

local function ringOut(at, now)
    A.ringN = (A.ringN or 0) % math.max(1, #A.rings) + 1
    local r = A.rings[A.ringN]
    if r then r.at, r.t0, r.hit = at, now, {} end
    if state.playFx then pcall(state.playFx, DUST, at, 0.7) end
    -- (build 376, Keaton: effects "too solid ... not as realistic as real game style". The drawn
    -- yellow ring stays hidden - it still marks who's hurt - and the game's own shock wave shows
    -- instead. CFG.SOLID_RINGS = true: the drawn ring as before)
    if state.playFx and CFG.SOLID_RINGS ~= true then pcall(state.playFx, "/Game/VFX/PFX/Gameplay/Jetpack/PFX_Dash_ShockWave_LVL1.PFX_Dash_ShockWave_LVL1", { X = at.X, Y = at.Y, Z = at.Z + 20 }, 1.4) end
end

OK.addTickJob("avrocarFly", 0.02, function()
    if not (A and valid(A.root)) then return end
    local now = clk()
    local dt = math.min(0.05, now - (A.last or now))
    A.last = now
    if dt <= 0 then return end
    local ps = players()
    -- the fan, always
    A.fanYaw = (A.fanYaw + (A.rev and 1500 or 600) * dt) % 360
    if valid(A.fan) then pcall(function() A.fan:K2_GetRootComponent():K2_SetRelativeLocationAndRotation((A.M.spots or {}).fan or { X = 0, Y = 0, Z = 46 }, { Pitch = 0, Yaw = A.fanYaw, Roll = 0 }, false, {}, true) end) end
    -- the rings: 1 m to 7 m over 0.8 s; they hurt someone on the ground as the edge passes
    for k, r in ipairs(A.rings) do
        if r.t0 then
            local f = (now - r.t0) / 0.8
            if f > 1 then r.t0 = nil; pcall(function() if valid(r.a) then r.a:SetActorHiddenInGame(true) end end)
            else
                local R = 100 + f * 600
                pcall(function()
                    r.a:K2_SetActorLocationAndRotation({ X = r.at.X, Y = r.at.Y, Z = r.at.Z + 10 }, { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true)
                    r.a:SetActorScale3D({ X = R / 100, Y = R / 100, Z = 0.6 })
                    r.a:SetActorHiddenInGame(CFG.SOLID_RINGS ~= true)
                end)
                r.lastR = r.curR; r.curR = R
                for _, p in ipairs(ps) do
                    local dd = math.sqrt((p.l.X - r.at.X) ^ 2 + (p.l.Y - r.at.Y) ^ 2)
                    local key = tostring(p.pawn)
                    -- (build 373: the edge only hurt someone on it at that exact moment - it never hurt
                    -- Keaton; now anyone the ring sweeps past)
                    if (p.l.Z - r.at.Z) < 220 and dd <= R + 150 and dd >= (r.lastR or 0) - 150 and not r.hit[key] then
                        r.hit[key] = true
                        if state.gameDamage then pcall(state.gameDamage, p.pawn, CFG.AVROCAR_RING_DAMAGE or 8, nil) end
                    end
                end
            end
        end
    end
    if A.pk and not A.flip then A.hop, A.rev = nil, nil; return end   -- (held or thrown with PK)
    -- (build 373, Keaton: some "should stop moving when the soldiers inside die". An open
    -- vehicle with nobody left aboard settles to the ground and sits there - still PK-able, still
    -- something to shoot. CFG.EMPTY_VEHICLES_STOP = false: it carries on as before)
    if not A.empty and not A.flip and CFG.EMPTY_VEHICLES_STOP ~= false and #A.todo == 0 and #A.crew > 0 then
        local left = 0
        for _, c in ipairs(A.crew) do if valid(c.a) and not c.off and not (state.deadChar and state.deadChar(c.a)) then left = left + 1 end end
        if left == 0 then A.empty = true; A.hop, A.rev = nil, nil; log("Avrocar: nobody left aboard - it settles and stops") end
    end
    if A.empty and not A.flip then
        if not A.gz or now >= (A.gzAt or 0) then A.gzAt = now + 0.2; A.gz = groundUnder(A.at.X, A.at.Y, A.at.Z + 600, A.parts) end
        local gz = A.gz or (A.at.Z - 100)
        A.at = { X = A.at.X, Y = A.at.Y, Z = A.at.Z + ((gz + 40) - A.at.Z) * math.min(1, dt * 2) }
        pcall(function() A.root:K2_SetActorLocationAndRotation(A.at, { Pitch = 0, Yaw = A.yaw, Roll = 0 }, false, {}, true) end)
        return
    end
    if A.flip then
        local t = now - A.flip
        if A.boomed then
            if t > 4.7 + (CFG.AVROCAR_WRECK_SECONDS or 15) then clear("wreck gone") end
            return
        end
        local roll = math.min(180, t / 1.1 * 180)
        A.spinYaw = A.spinYaw + (t > 1.1 and 360 or 60) * dt
        local gz = A.gz or (A.at.Z - HOVER)
        local z = gz + HOVER * math.max(0.4, 1 - t / 1.1)
        pcall(function() A.root:K2_SetActorLocationAndRotation({ X = A.at.X, Y = A.at.Y, Z = z }, { Pitch = 0, Yaw = A.yaw + A.spinYaw, Roll = roll }, false, {}, true) end)
        if t > 4.7 and not A.boomed then
            A.boomed = true
            snd("die", A.at, 1.0, 1.0)
            if state.bigBoom then pcall(state.bigBoom, A.at, 1.6) end
            for _, c in ipairs(A.crew) do if valid(c.a) and state.gameDamage then pcall(state.gameDamage, c.a, 100000.0, nil) end end
            local blk = state.wreckBlock and state.wreckBlock({ X = A.at.X, Y = A.at.Y, Z = gz }, A.yaw, 540, 540, 120)
            if blk then A.parts[#A.parts + 1] = blk; A.block = blk end
            alog("blew up")
        end
        if t > 4.7 + (CFG.AVROCAR_WRECK_SECONDS or 15) then clear("wreck gone") end
        return
    end
    if state.enemyPaused and state.enemyPaused() then return end
    if #ps == 0 then return end
    if now >= (A.pickAt or 0) then
        A.pickAt = now + 6
        local best, bd = nil, nil
        for _, p in ipairs(ps) do
            local dd = (p.l.X - A.at.X) ^ 2 + (p.l.Y - A.at.Y) ^ 2
            if not bd or dd < bd then best, bd = p, dd end
        end
        if best then A.tgt = best end
    end
    local T = nil
    pcall(function() if valid(A.tgt.pawn) then T = A.tgt.pawn:K2_GetActorLocation() end end)
    if not T then return end
    local vsUFO = (OK.nameOf(A.tgt.pawn) or ""):find("UFO", 1, true) ~= nil
    local dizzy = A.dizzyUntil and now < A.dizzyUntil
    -- (build 391, Keaton: "would be interesting if the fan inside it did damage if you stand on
    -- it". A player on top of it, over the fan, is cut and thrown off - every half second while
    -- he stays. CFG.AVROCAR_FAN_DAMAGE, 0 = off)
    if (CFG.AVROCAR_FAN_DAMAGE or 6) > 0 and not A.flip and not A.boomed then
        for _, p in ipairs(ps) do
            local dx, dy = p.l.X - A.at.X, p.l.Y - A.at.Y
            local dh = math.sqrt(dx * dx + dy * dy)
            local up = p.l.Z - A.at.Z
            local key = tostring(p.pawn)
            A.fanHit = A.fanHit or {}
            if dh < (CFG.AVROCAR_FAN_RADIUS or 230) and up > 20 and up < 260 and now >= (A.fanHit[key] or 0) then
                A.fanHit[key] = now + 0.5
                if state.gameDamage then pcall(state.gameDamage, p.pawn, CFG.AVROCAR_FAN_DAMAGE or 6, nil) end
                local d = math.max(1, dh)
                pcall(function() if valid(p.pawn) then p.pawn:LaunchCharacter({ X = dx / d * 700, Y = dy / d * 700, Z = 650 }, true, true) end end)
                if not A.fanSaid then A.fanSaid = true; alog("the fan cuts someone standing on it") end
            end
        end
    end
    local wob = (dizzy and 10 or 5)
    local pitch, roll = math.sin(now * 2.3) * wob, math.cos(now * 1.9) * wob
    local nx, ny = A.at.X, A.at.Y
    local hopZ = 0
    if A.hop then
        -- one hop: 0.95 s, 5.5 m along, 3 m up
        local h = A.hop
        local f = math.min(1, (now - h.t0) / 0.95)
        nx, ny = h.from.X + (h.to.X - h.from.X) * f, h.from.Y + (h.to.Y - h.from.Y) * f
        hopZ = math.sin(f * math.pi) * 300
        if f >= 1 then
            h.n = h.n + 1
            local gz = groundUnder(nx, ny, A.at.Z + 500, A.parts) or (A.at.Z - HOVER)
            ringOut({ X = nx, Y = ny, Z = gz }, now)
            -- (build 391, Keaton: "it jumps on crypto and would be nice to do damage and make you
            -- get pushed away". Landing on someone: a hard hit and knocked away from it)
            for _, p in ipairs(ps) do
                local dx, dy = p.l.X - nx, p.l.Y - ny
                local dh = math.sqrt(dx * dx + dy * dy)
                if dh < (CFG.AVROCAR_LAND_RADIUS or 380) and math.abs(p.l.Z - gz) < 300 then
                    if state.gameDamage then pcall(state.gameDamage, p.pawn, CFG.AVROCAR_LAND_DAMAGE or 20, nil) end
                    local d = math.max(1, dh)
                    local push = CFG.AVROCAR_LAND_PUSH or 1300
                    pcall(function() if valid(p.pawn) then p.pawn:LaunchCharacter({ X = dx / d * push, Y = dy / d * push, Z = 600 }, true, true) end end)
                    alog("landed on a player: hit and knocked away")
                end
            end
            if h.n >= 3 then
                A.hop = nil
                A.dizzyUntil = now + 2.5
                A.skipAt = now + 2.5 + (CFG.AVROCAR_SKIP_EVERY or 6)
                alog("dizzy")
            else
                -- aimed again before each hop
                local dx, dy = T.X - nx, T.Y - ny
                local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
                local L = math.min(550, dl)
                A.hop = { t0 = now, n = h.n, from = { X = nx, Y = ny }, to = { X = nx + dx / dl * L, Y = ny + dy / dl * L } }
            end
        end
    elseif A.rev then
        A.spinYaw = A.spinYaw + 720 * dt
        if now - A.rev >= 1.7 then
            A.rev = nil
            local dx, dy = T.X - A.at.X, T.Y - A.at.Y
            local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
            local L = math.min(550, dl)
            A.hop = { t0 = now, n = 0, from = { X = A.at.X, Y = A.at.Y }, to = { X = A.at.X + dx / dl * L, Y = A.at.Y + dy / dl * L } }
            alog("skipping stone")
        end
    else
        A.spinYaw = A.spinYaw * math.max(0, 1 - dt * 2)
        -- drift: under a saucer, else 10-15 m from him
        local want
        if vsUFO then want = { X = T.X, Y = T.Y }
        else
            local dx, dy = A.at.X - T.X, A.at.Y - T.Y
            local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
            local R = CFG.AVROCAR_RANGE or 1200
            want = { X = T.X + dx / dl * R, Y = T.Y + dy / dl * R }
        end
        local mx, my = want.X - A.at.X, want.Y - A.at.Y
        local md = math.sqrt(mx * mx + my * my)
        local sp = (vsUFO and 1400 or 600) * dt
        if md > sp then nx, ny = A.at.X + mx / md * sp, A.at.Y + my / md * sp else nx, ny = want.X, want.Y end
        if not vsUFO and not dizzy and now >= A.skipAt and #A.todo == 0 then A.rev = now; alog("revving") end
    end
    if state.wallXY then
        local blocked
        nx, ny, blocked = state.wallXY("Avrocar", A.at, nx, ny, 300, A.parts, 0)
        if blocked and A.hop then A.hop.from, A.hop.to = { X = nx, Y = ny }, { X = nx, Y = ny } end
    end
    if not A.gz or now >= (A.gzAt or 0) then A.gzAt = now + 0.1; A.gz = groundUnder(nx, ny, A.at.Z + 600, A.parts) end
    local gz = A.gz or (A.at.Z - HOVER)
    A.at = { X = nx, Y = ny, Z = A.at.Z + ((gz + HOVER) - A.at.Z) * math.min(1, dt * 6) }
    local face = math.deg(math.atan(T.Y - A.at.Y, T.X - A.at.X))
    local dyaw = ((face - A.yaw + 540) % 360) - 180
    A.yaw = A.yaw + math.max(-60 * dt, math.min(60 * dt, dyaw))
    pcall(function() A.root:K2_SetActorLocationAndRotation({ X = A.at.X, Y = A.at.Y, Z = A.at.Z + hopZ }, { Pitch = pitch, Yaw = A.yaw + A.spinYaw, Roll = roll }, false, {}, true) end)
    for _, c in ipairs(A.crew) do
        if valid(c.a) and not c.off and now >= (c.aimAt or 0) then c.aimAt = now + 1; pcall(function() c.a:SetCurrentTarget(A.tgt.pawn) end) end
    end
end)

OK.addTickJob("avrocarThreats", 0.1, function()
    if not (A and A.root and not A.flip) or (state.enemyPaused and state.enemyPaused()) then return end
    for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
        local okL, l = pcall(function() return v:K2_GetActorLocation() end)
        if okL and l and onIt(l, 200) and os.clock() >= (A.carAt or 0) then
            local sp = 0
            pcall(function() local u = v:GetVelocity(); sp = math.sqrt(u.X * u.X + u.Y * u.Y + u.Z * u.Z) end)
            if sp > (CFG.HELI_CAR_SPEED or 700) then A.carAt = os.clock() + 1; damage(CFG.AVROCAR_CAR_DAMAGE or 150, "a thrown car", l) end
        end
    end
    for _, p in ipairs(players()) do
        local okH, h = pcall(state.pkHeldOf or function() return nil end, p.pawn)
        if okH and valid(h) and os.clock() >= (A.pkAt or 0) then
            local okL, l = pcall(function() return h:K2_GetActorLocation() end)
            if okL and l and onIt(l, 150) then A.pkAt = os.clock() + 0.5; damage(25, "PK", l) end
        end
    end
end)

state.ourEnemies = state.ourEnemies or {}
state.ourEnemies.avrocar = function()
    if not (A and A.hp and A.hp > 0 and A.at and not A.flip) then return nil end
    return { { n = "Avrocar", f = A.hp / A.hpMax, l = A.at, x = A } }
end
alog("ready")
-- (build 366: PK lifts and throws it - overkill_pkvehicles.lua)
state.pkReg = state.pkReg or {}
state.pkReg.avrocar = function()
    if A and valid(A.root) and A.flip and A.boomed and #A.todo == 0 and state.pkWreck then
    -- (build 384: its wreck can be lifted too)
    return { state.pkWreck and state.pkWreck({ key = "avrocar", name = "Avrocar", r = 300, root = A.root, flag = A, ign = A.parts, heavy = CFG.PK_HEAVY_AVROCAR or 0.15,
        extra = { A.block }, onLand = function() if A and A.flip then A.flip = clk() - 4.8 end end,
        get = function() return A and A.at end, set = function(p) if A then A.at = { X = p.X, Y = p.Y, Z = p.Z } end end }) or nil }
    end
    if not (A and valid(A.root) and not A.flip and #A.todo == 0) then return nil end
    return { { key = "avrocar", name = "Avrocar", r = 300, root = A.root, flag = A, ign = A.parts, heavy = CFG.PK_HEAVY_AVROCAR or 0.15,
        get = function() return A and A.at end,
        set = function(p) if A then A.at = { X = p.X, Y = p.Y, Z = p.Z }; A.hop, A.rev = nil, nil end end,
        hurt = function(d, w, at) damage(d, w, at) end,
        hpMax = function() return A.hpMax end } }
end

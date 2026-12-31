--[[
  MOTHMAN (build 358, round 5, first part) - sent from the Spawn page's modded enemies

  Our own Mothman (model_mothman.lua and its poses, from the cryptids design thread). Not a
  vehicle: twelve pieces on one hidden root, posed every frame by the model's own M.pose().

  PERCH: he sits on the highest spot near the players he can find (roofs count), wings shut like
  a cloak, red eyes lit, and his head follows the nearest player.
  SWOOP: every 9-15 s, if a player is within 40 m, he crouches, drops and swoops at them in
  silence, low through where they stand (jump or dodge) - a hit within 1.6 m hurts and knocks them up into the
  air (only that player, through their own body) - then climbs away to a new perch.
  Shot (any player's shot that ends on him), a car or PK: at nothing he drops, wings open, and is
  gone in a ripple a few seconds later. Grab-and-carry comes later.
  Gone when every player is down, with the map, or when another is sent.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function mlog(fmt, ...) log("Mothman: " .. fmt, ...) end
local function clk() return state.enemyNow and state.enemyNow() or os.clock() end

local M = nil
local function model()
    if M then return M end
    local ok, m = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_mothman.lua")
    if ok and type(m) == "table" and m.parts and type(m.pose) == "function" then M = m else mlog("the model couldn't be read (%s)", tostring(m)) end
    return M
end
local RIPPLE = "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtract_ripple_chargeUp.PFX_BrainExtract_ripple_chargeUp"
local SND = { hit = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_damage_hull_cue.s_vehicle_tank_damage_hull_cue" }
if state.bankAdd then pcall(state.bankAdd, RIPPLE); for _, p in pairs(SND) do pcall(state.bankAdd, p) end end

local H = nil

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
    if not H then return end
    for _, a in ipairs(H.parts) do release(a) end
    if valid(H.root) then pcall(function() H.root:K2_DestroyActor() end) end
    if state.shotWatch then state.shotWatch.mothman = nil end
    mlog("gone (%s)", why)
    H = nil
end
OK.onWorldChange(function() H = nil; if state.shotWatch then state.shotWatch.mothman = nil end end)
if state.onPlayersDown then state.onPlayersDown("Mothman", function() if H then clear("every player is down") end end) end

-- a perch: the highest of a ring of spots 20-35 m from where the players are (roofs count)
local function findPerch(around)
    local best, bz = nil, nil
    local base = math.random() * 2 * math.pi
    for k = 0, 11 do
        local a = base + k / 12 * 2 * math.pi
        local r = (CFG.MOTHMAN_PERCH_NEAR or 2000) + math.random() * 1500
        local x, y = around.X + math.cos(a) * r, around.Y + math.sin(a) * r
        local g = groundUnder(x, y, around.Z + 4000, H and H.parts)
        if g and g < around.Z + 3500 and (not bz or g > bz) then best, bz = { X = x, Y = y, Z = g }, g end
    end
    return best or { X = around.X + 2500, Y = around.Y, Z = around.Z - 90 }
end

local function damage(dmg, what, at)
    if not H or H.dead or H.hp <= 0 then return end
    H.hp = H.hp - dmg
    H.hits = H.hits + 1
    if H.hits <= 8 or H.hp <= 0 then mlog("hit by %s (-%.1f, %.0f of %.0f left)", tostring(what), dmg, math.max(0, H.hp), H.hpMax) end
    if H.hp <= 0 then
        H.dead = { at = clk(), vz = 0 }
        H.mode = "dead"
        mlog("brought down")
    elseif H.mode == "perch" and H.hp < H.hpMax * 0.6 and not H.spooked then
        H.spooked = true
        H.swoopAt = clk() + 0.5   -- (hurt on his perch: he comes at you)
    end
end
local function onIt(l)
    local c = H.at
    local dx, dy, dz = l.X - c.X, l.Y - c.Y, l.Z - (c.Z + 140)
    return dx * dx + dy * dy < 130 * 130 and math.abs(dz) < 170
end

local function draw(name)
    local surf = H.M.parts[name]
    if not surf then return nil end
    local list = {}
    for paint, d in pairs(surf) do list[#list + 1] = { paint, d, H.mats[paint] } end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local ok, a, why = pcall(state.modelParts, list, "mothman " .. name, false)
    if not ok then why = a; a = nil end
    if not valid(a) then mlog("piece %s couldn't be drawn (%s)", name, tostring(why)); return nil end
    pcall(function() a:SetActorHiddenInGame(true) end)
    H.parts[#H.parts + 1] = a
    H.piece[name] = a
    return a
end
local function makeRoot()
    local a = nil
    pcall(function()
        local CUBE = "/Engine/BasicShapes/Cube.Cube"
        local cube = StaticFindObject(CUBE)
        if not valid(cube) then pcall(function() LoadAsset(CUBE) end); cube = StaticFindObject(CUBE) end
        a = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), H.at, { Pitch = 0, Yaw = H.yaw, Roll = 0 })
        local sm = a.StaticMeshComponent
        sm:SetMobility(2)
        if valid(cube) then sm:SetStaticMesh(cube) end
        sm:SetCollisionEnabled(0)
        a:SetActorEnableCollision(false)
        sm:SetHiddenInGame(true, false)
    end)
    return valid(a) and a or nil
end

function state.spawnMothman()
    if not state.modelParts then return false end
    local m = model()
    if not m then return false end
    local ps = players()
    if #ps == 0 then return false end
    OK.runGame("mothmanMake", function()
        if H then clear("another was sent") end
        local p = ps[1]
        H = { M = m, parts = {}, piece = {}, mats = {}, hp = CFG.MOTHMAN_HP or 120, hits = 0, mode = "perch", born = clk(), flap = 0, look = 0, yaw = 0 }
        H.hpMax = H.hp
        H.at = findPerch(p.l)
        H.yaw = math.deg(math.atan(p.l.Y - H.at.Y, p.l.X - H.at.X))
        H.root = makeRoot()
        if not H.root then mlog("no root could be made"); H = nil; return end
        for name, c in pairs(m.colours or {}) do
            local mid = state.paintMat and state.paintMat(c, name:find("^glow_") and 1 or nil)
            if mid then H.mats[name] = mid end
        end
        H.todo = {}
        for name in pairs(m.parts) do H.todo[#H.todo + 1] = name end
        table.sort(H.todo)
        H.swoopAt = clk() + (CFG.MOTHMAN_FIRST_SWOOP or 8)
        mlog("perched %.0f m from P1, %.0f m up (%d pieces to draw)", math.sqrt((p.l.X - H.at.X) ^ 2 + (p.l.Y - H.at.Y) ^ 2) / 100, (H.at.Z - p.l.Z) / 100, #H.todo)
        state.shotWatch = state.shotWatch or {}
        state.shotWatch.mothman = function(e, powerOf)
            if not (H and not H.dead and H.shown and e.mine and e.at) then return end
            if onIt(e.at) then damage((powerOf and powerOf(e.n) or 1) * (CFG.MOTHMAN_DAMAGE or 1.0), e.n, e.at) end
        end
    end)
    return true
end

-- drawn hidden, a piece every 0.15 s; all shown together on the root once the last is done
OK.addTickJob("mothmanDraw", 0.15, function()
    if not (H and H.todo and #H.todo > 0) then return end
    local name = table.remove(H.todo, 1)
    local ok, err = pcall(draw, name)
    if not ok then mlog("drawing %s stopped: %s", name, tostring(err)) end
    if H and #H.todo == 0 then
        for _, a in pairs(H.piece) do
            pcall(function() a:K2_AttachToActor(H.root, FName("None"), 0, 0, 0, false) end)
            pcall(function() a:SetActorHiddenInGame(false) end)
        end
        H.shown = true
        mlog("all %d pieces drawn", #H.parts)
    end
end)

local function poseAll(o)
    local okP, P = pcall(H.M.pose, o)
    if not (okP and type(P) == "table") then
        if not H.poseErr then H.poseErr = true; mlog("pose failed: %s", tostring(P)) end
        return
    end
    for name, t in pairs(P) do
        local a = H.piece[name]
        if valid(a) then pcall(function() a:K2_GetRootComponent():K2_SetRelativeLocationAndRotation({ X = t.X, Y = t.Y, Z = t.Z }, { Pitch = t.Pitch, Yaw = t.Yaw, Roll = t.Roll }, false, {}, true) end) end
    end
end
-- a smooth curve: from, through a point over the target, on past it
local function bez(a, b, c, t)
    local u = 1 - t
    return { X = u * u * a.X + 2 * u * t * b.X + t * t * c.X, Y = u * u * a.Y + 2 * u * t * b.Y + t * t * c.Y, Z = u * u * a.Z + 2 * u * t * b.Z + t * t * c.Z }
end

OK.addTickJob("mothmanFly", 0.03, function()
    if not (H and H.shown and valid(H.root)) then return end
    local now = clk()
    local dt = math.min(0.06, now - (H.last or now))
    H.last = now
    if dt <= 0 then return end
    local o = { fold = 1, flap = H.flap, amp = 0, pitch = 0, legs = "stand", look = 0, crouch = 0 }
    if H.mode == "dead" then
        local d = H.dead
        if not d.landed then
            d.vz = d.vz - 980 * dt
            local nz = H.at.Z + d.vz * dt
            if not d.gz then d.gz = groundUnder(H.at.X, H.at.Y, H.at.Z + 200, H.parts) or (H.at.Z - 2000) end
            if nz <= d.gz then
                nz = d.gz
                d.landed = now
                if state.playFx then pcall(state.playFx, RIPPLE, { X = H.at.X, Y = H.at.Y, Z = nz + 100 }, 2.0) end
            end
            H.at.Z = nz
        elseif now - d.landed > (CFG.MOTHMAN_GONE_AFTER or 4) then
            clear("brought down")
            return
        end
        o.fold, o.amp, o.pitch, o.legs = 0, 0, 1.0, "back"
        pcall(function() H.root:K2_SetActorLocationAndRotation(H.at, { Pitch = 0, Yaw = H.yaw, Roll = 30 }, false, {}, true) end)
        poseAll(o)
        return
    end
    local ps = players()
    if #ps == 0 then return end
    if state.enemyPaused and state.enemyPaused() then poseAll(o) return end
    -- the nearest player
    local near, nd = nil, nil
    for _, p in ipairs(ps) do
        local dd = (p.l.X - H.at.X) ^ 2 + (p.l.Y - H.at.Y) ^ 2 + (p.l.Z - H.at.Z) ^ 2
        if not nd or dd < nd then near, nd = p, dd end
    end
    nd = math.sqrt(nd)
    if H.mode == "perch" then
        -- head follows him (body turns slowly if he goes too far round)
        local want = math.deg(math.atan(near.l.Y - H.at.Y, near.l.X - H.at.X))
        local rel = ((want - H.yaw + 540) % 360) - 180
        if math.abs(rel) > 100 then H.yaw = H.yaw + math.max(-40 * dt, math.min(40 * dt, rel)) end
        H.look = H.look + (math.max(-2.1, math.min(2.1, -math.rad(rel))) - H.look) * math.min(1, dt * 4)
        o.look = H.look
        H.flap = H.flap + 2 * dt
        o.flap = H.flap
        -- the swoop starts: a crouch first
        if now >= (H.swoopAt or 0) and nd < (CFG.MOTHMAN_REACH or 4000) then
            H.mode = "crouch"
            H.t0 = now
            H.tgt = near
        end
    elseif H.mode == "crouch" then
        local f = math.min(1, (now - H.t0) / 0.45)
        o.crouch = 18 * f
        o.fold = 1 - f * 0.6
        if f >= 1 then
            local T = H.tgt.l
            pcall(function() if valid(H.tgt.pawn) then T = H.tgt.pawn:K2_GetActorLocation() end end)
            H.from = { X = H.at.X, Y = H.at.Y, Z = H.at.Z }
            local dx, dy = T.X - H.from.X, T.Y - H.from.Y
            local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
            H.via = { X = T.X, Y = T.Y, Z = T.Z - (CFG.MOTHMAN_SWOOP_LOW or 40) }
            H.to = { X = T.X + dx / dl * 1500, Y = T.Y + dy / dl * 1500, Z = T.Z + 700 }
            H.dur = math.max(1.0, math.min(2.4, (dl + 1500) / (CFG.MOTHMAN_SWOOP_SPEED or 2200)))
            H.mode = "swoop"
            H.t0 = now
            H.hitDone = false
            mlog("swoops at a player (%.0f m)", dl / 100)
        end
    elseif H.mode == "swoop" then
        local t = math.min(1, (now - H.t0) / H.dur)
        -- (it bends its middle point towards where he is now, until it's half way)
        if t < 0.5 then pcall(function() local T = H.tgt.pawn:K2_GetActorLocation(); H.via = { X = T.X, Y = T.Y, Z = T.Z - (CFG.MOTHMAN_SWOOP_LOW or 40) } end) end
        local p = bez(H.from, { X = H.via.X * 2 - (H.from.X + H.to.X) / 2, Y = H.via.Y * 2 - (H.from.Y + H.to.Y) / 2, Z = H.via.Z * 2 - (H.from.Z + H.to.Z) / 2 }, H.to, t)
        local q = bez(H.from, { X = H.via.X * 2 - (H.from.X + H.to.X) / 2, Y = H.via.Y * 2 - (H.from.Y + H.to.Y) / 2, Z = H.via.Z * 2 - (H.from.Z + H.to.Z) / 2 }, H.to, math.min(1, t + 0.02))
        H.yaw = math.deg(math.atan(q.Y - p.Y, q.X - p.X))
        H.at = p
        o.fold, o.amp, o.pitch, o.legs = 0, 0.12, t < 0.5 and 1.0 or 0.4, t < 0.6 and "reach" or "back"
        H.flap = H.flap + 6 * dt
        o.flap = H.flap
        -- the hit: once, within 1.6 m of his middle (only the player swooped at)
        if not H.hitDone and valid(H.tgt.pawn) then
            local T = nil
            pcall(function() if valid(H.tgt.pawn) then T = H.tgt.pawn:K2_GetActorLocation() end end)
            if T and (T.X - p.X) ^ 2 + (T.Y - p.Y) ^ 2 + (T.Z - (p.Z + 120)) ^ 2 < (CFG.MOTHMAN_HIT_RADIUS or 160) ^ 2 then
                H.hitDone = true
                if state.gameDamage then pcall(state.gameDamage, H.tgt.pawn, CFG.MOTHMAN_SWOOP_DAMAGE or 12, nil) end
                local cant = state.cantHurt and state.cantHurt(H.tgt.pawn)
                if not cant or CFG.MOTHMAN_KNOCK_GOD == true then
                    local dx, dy = q.X - p.X, q.Y - p.Y
                    local dl = math.max(1, math.sqrt(dx * dx + dy * dy))
                    pcall(function() H.tgt.pawn:LaunchCharacter({ X = dx / dl * 500, Y = dy / dl * 500, Z = CFG.MOTHMAN_KNOCK_UP or 1100 }, true, true) end)
                end
                mlog("swoop hit")
            end
        end
        if t >= 1 then
            H.mode = "climb"
            H.t0 = now
            H.from = { X = H.at.X, Y = H.at.Y, Z = H.at.Z }
            H.perch = findPerch(H.tgt.l)
            H.dur = math.max(1.5, math.sqrt((H.perch.X - H.from.X) ^ 2 + (H.perch.Y - H.from.Y) ^ 2) / (CFG.MOTHMAN_FLY_SPEED or 1500))
        end
    elseif H.mode == "climb" then
        local t = math.min(1, (now - H.t0) / H.dur)
        local top = math.max(H.from.Z, H.perch.Z) + 800
        local p = bez(H.from, { X = (H.from.X + H.perch.X) / 2, Y = (H.from.Y + H.perch.Y) / 2, Z = top }, H.perch, t)
        H.yaw = math.deg(math.atan(H.perch.Y - H.from.Y, H.perch.X - H.from.X))
        H.at = p
        o.fold, o.amp, o.pitch, o.legs = 0, t < 0.8 and 1 or 0.5, t < 0.8 and 0.25 or 0, t < 0.85 and "back" or "stand"
        H.flap = H.flap + (t < 0.8 and 11 or 6) * dt
        o.flap = H.flap
        if t >= 1 then
            H.mode = "perch"
            H.at = H.perch
            H.spooked = false
            H.swoopAt = now + (CFG.MOTHMAN_SWOOP_MIN or 9) + math.random() * 6
            mlog("back on a perch")
        end
    end
    pcall(function() H.root:K2_SetActorLocationAndRotation(H.at, { Pitch = 0, Yaw = H.yaw, Roll = 0 }, false, {}, true) end)
    poseAll(o)
end)

-- a thrown car, or anything pushed into him with PK
OK.addTickJob("mothmanThreats", 0.1, function()
    if not (H and H.shown and not H.dead) or (state.enemyPaused and state.enemyPaused()) then return end
    for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
        local okL, l = pcall(function() return v:K2_GetActorLocation() end)
        if okL and l and (l.X - H.at.X) ^ 2 + (l.Y - H.at.Y) ^ 2 + (l.Z - H.at.Z - 120) ^ 2 < 350 * 350 then damage(1000, "a thrown car", l) end
    end
    for _, p in ipairs(players()) do
        local okH, h = pcall(state.pkHeldOf or function() return nil end, p.pawn)
        if okH and valid(h) and os.clock() >= (H.pkAt or 0) then
            local okL, l = pcall(function() return h:K2_GetActorLocation() end)
            if okL and l and (l.X - H.at.X) ^ 2 + (l.Y - H.at.Y) ^ 2 + (l.Z - H.at.Z - 120) ^ 2 < 250 * 250 then H.pkAt = os.clock() + 0.5; damage(40, "PK", l) end
        end
    end
end)

state.ourEnemies = state.ourEnemies or {}
state.ourEnemies.mothman = function()
    if not (H and H.shown and not H.dead and H.at) then return nil end
    return { { n = "Mothman", f = H.hp / H.hpMax, l = H.at } }
end
mlog("ready")

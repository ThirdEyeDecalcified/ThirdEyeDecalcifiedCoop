--[[
    Third Eye Decalcified Co-op: vehicles (TEST, Trainer > Fun)

    Vehicle pilot: Select + A (keyboard Ctrl+Shift+V) next to a car, truck or tank takes it
    over; the same again lets go. The game's own driver (its road-following) is switched off
    while you drive, and the vehicle is driven by the mod: it follows the ground, bumps off
    walls, and can go anywhere.
        Left stick: steer      RT: gas      LT: brake / reverse      RB (tank): fire the cannon
        Right stick: look around (the camera follows behind)

    Traffic off the rules: the traffic near the players stops following its lanes and
    wanders, chases the nearest player, or rams them.
]]

local OK = OverkillCoop
if not OK then return end
local state, log, valid = OK.state, OK.log, OK.valid
local CFG = OK.CFG or {}
local function vlog(fmt, ...) log("Vehicles: " .. fmt, ...) end

local function locOf(a)
    local ok, l = pcall(function() return a:K2_GetActorLocation() end)
    return (ok and l and type(l.X) == "number") and { X = l.X, Y = l.Y, Z = l.Z } or nil
end
local function axis(pc, name)
    local ok, v = pcall(function() return pc:GetInputAnalogKeyState(OK.axisKey(name)) end)
    return (ok and type(v) == "number") and v or 0
end
local function down(pc, name) return OK.kbDown(pc, name) end
local function short(o) return ((OK.shortName(o) or ""):gsub("_C$", "")) end
local function d2(a, b) return (a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2 end
local KSL = nil
local function ground(x, y, z, skip)
    KSL = KSL or StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    local g, nrm = nil, nil
    pcall(function()
        local hit = {}
        local ign = {}
        if skip then ign = { skip } end
        -- (the ground only - the world's fixed things, never people: driving over someone
        -- read them as a kerb and threw the car into the air)
        local okT = false
        if CFG.CAR_GROUND_STATIC ~= false then
            local okC, r2 = pcall(function() return KSL:LineTraceSingleForObjects(OK.getWorld(), { X = x, Y = y, Z = z + 400 }, { X = x, Y = y, Z = z - 3000 }, { 0 }, false, ign, 0, hit, true,
                { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0) end)
            okT = okC and r2 == true
        end
        if not okT then
            hit = {}
            okT = KSL:LineTraceSingle(OK.getWorld(), { X = x, Y = y, Z = z + 400 }, { X = x, Y = y, Z = z - 3000 }, 0, false, ign, 0, hit, true,
                { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        end
        local hp = hit.ImpactPoint or hit.Location
        if okT and hp and type(hp.Z) == "number" then g = hp.Z; nrm = hit.ImpactNormal end
    end)
    return g, nrm
end

-- an actor's own parts of a kind: its own list first, every part of that kind in the world
-- (owner checked) only if that comes back empty
local compsHow = nil
local function compsOf(a, cpath, short)
    local out = {}
    local cls = StaticFindObject(cpath)
    if not (valid(a) and valid(cls)) then return out end
    local ok, arr = pcall(function() return a:K2_GetComponentsByClass(cls) end)
    if ok and arr then out = OK.arrayToList(arr) or {} end
    if #out == 0 then
        for _, c in ipairs(FindAllOf(short) or {}) do
            local o = nil
            pcall(function() o = c:GetOwner() end)
            if valid(o) and OK.keyOf(o) == OK.keyOf(a) then out[#out + 1] = c end
        end
        if not compsHow then compsHow = "world list"; vlog("parts read from the world list (the actor's own list came back empty)") end
    elseif not compsHow then compsHow = "own list" end
    return out
end

local function isVehicle(a)
    if not valid(a) then return false end
    local cn = ""
    pcall(function() cn = OK.nameOf(a:GetClass()) end)
    return cn:find("Vehicle", 1, true) ~= nil and not cn:find("UFO", 1, true) and not cn:find("Saucer", 1, true)
end
local function isDead(v)
    local ok, d = pcall(function() return v.m_bIsDead end)
    if ok and d == true then return true end
    -- (a burnt-out wreck: no health left, or its name says so)
    local nm = OK.nameOf(v)
    if nm:find("Destroyed", 1, true) or nm:find("Wreck", 1, true) or nm:find("Burnt", 1, true) then return true end
    local okH, r2 = pcall(function() return OK.healthRatio(v) end)
    return okH and type(r2) == "number" and r2 <= 0.001
end
local function isTank(a) return OK.nameOf(a):find("Tank", 1, true) ~= nil end
local function vehiclesNear(at, r)
    local out = {}
    for _, cn in ipairs({ "BFGBasicVehicle", "BFGWheeledVehicle" }) do
        for _, v in ipairs(FindAllOf(cn) or {}) do
            local l = valid(v) and locOf(v)
            if l and d2(l, at) < r * r then out[#out + 1] = { v = v, d = d2(l, at) } end
        end
    end
    table.sort(out, function(a, b) return a.d < b.d end)
    return out
end

-- the game's own driver off (its road-following, crowd agent and physics swap), and back on
local function driverOff(v, off)
    for _, f in ipairs({ "m_pNetworkPathAgentComponent", "m_pCrowdAgentInterfaceComponent" }) do
        pcall(function()
            local c = v[f]
            if valid(c) then
                if off then c:Deactivate(); c:SetComponentTickEnabled(false) else c:Activate(true); c:SetComponentTickEnabled(true) end
            end
        end)
    end
    pcall(function() v.m_bUseVirtualVehicleAllowed = not off end)
    pcall(function() v:SetPhysicsEnabled(false) end)
end

local spinWheels   -- (below; drive() needs it)
-- BUMPER CARS: cars the mod drives hit other cars like bumper cars - the one hit is knocked
-- away, spinning, sliding to a stop; the one hitting bounces back a little. (The game's cars
-- never crash into each other, so they only clipped into one another.)
local carTables = {}   -- [car key] = the drive state of a car the mod drives
local sliding = {}     -- [car key] = { v, vx, vy, spin }
local function knock(v2, vx, vy, spin)
    local k = OK.keyOf(v2)
    local ct = carTables[k]
    if ct and ct.driven then
        ct.knockX, ct.knockY = (ct.knockX or 0) + vx, (ct.knockY or 0) + vy
        ct.yaw = ct.yaw + spin * 0.15
        return
    end
    local s0 = sliding[k]
    if s0 then s0.vx, s0.vy, s0.spin = s0.vx + vx, s0.vy + vy, spin
    else
        -- (its own road-following off while it slides: it pulled the car straight back to the road)
        pcall(driverOff, v2, true)
        sliding[k] = { v = v2, vx = vx, vy = vy, spin = spin, off = true }
    end
end
-- one step of the mod's own driving: speed and heading from the inputs, onto the ground
-- TANK TREADS THAT ROLL: the game rolls a tank's chain only from the tank's own speed, and
-- moved by the mod that reads 0 - the treads stayed on but stood still. The tank is told its
-- speed; if the game still doesn't roll them (checked for the first moment of driving), the
-- mod rolls the links itself: each link slides along to where the next one sits, smoothly,
-- forwards or back with the tank, and each side the other way when it turns on the spot.
local function treadsRoll(car, dt)
    if CFG.TANK_TREAD_ROLL == false or not car.tracks or #car.tracks == 0 or dt <= 0 then return end
    local v = car.v
    local yawNow = car.yaw or 0
    local yawRate = math.rad((yawNow - (car.treadYaw or yawNow)) / dt)
    car.treadYaw = yawNow
    local ry = math.rad(yawNow)
    pcall(function() v:K2_GetRootComponent().ComponentVelocity = { X = math.cos(ry) * car.speed, Y = math.sin(ry) * car.speed, Z = 0 } end)
    car.treads = car.treads or {}
    local now = os.clock()
    for ti, c in ipairs(car.tracks) do
        local t = car.treads[ti]
        if t == nil then
            t = { off = 0, moving = 0, at = 0 }
            car.treads[ti] = t
            pcall(function()
                local ism = c.m_pInstanceMeshComp
                if not valid(ism) then t.bad = "no links"; return end
                local n = ism:GetInstanceCount()
                if not n or n < 4 then t.bad = "only " .. tostring(n) .. " links"; return end
                local L, W = {}, {}
                for k = 0, n - 1 do
                    local a, b = {}, {}
                    ism:GetInstanceTransform(k, a, false)
                    ism:GetInstanceTransform(k, b, true)
                    local r, p, sc = a.Rotation, a.Translation, a.Scale3D
                    L[k] = { px = p.X, py = p.Y, pz = p.Z, qx = r.X, qy = r.Y, qz = r.Z, qw = r.W, sx = sc.X, sy = sc.Y, sz = sc.Z }
                    W[k] = { X = b.Translation.X, Y = b.Translation.Y, Z = b.Translation.Z }
                end
                -- link spacing (in the world) and where the loop jumps (not laid in order there)
                local gaps = {}
                for k = 0, n - 1 do local q = W[(k + 1) % n]; gaps[#gaps + 1] = math.sqrt(d2(W[k], q)) end
                local sorted = {}
                for k, g in ipairs(gaps) do sorted[k] = g end
                table.sort(sorted)
                local med = sorted[math.floor(#sorted / 2) + 1]
                t.brk, t.breaks = {}, 0
                for k = 0, n - 1 do if gaps[k + 1] > med * 3 then t.brk[k] = true; t.breaks = t.breaks + 1 end end
                -- which way round the loop is "forward" on top, and which side of the tank it's on
                local top, cx, cy = 0, 0, 0
                for k = 0, n - 1 do if W[k].Z > W[top].Z then top = k end; cx = cx + W[k].X; cy = cy + W[k].Y end
                cx, cy = cx / n, cy / n
                local nx = W[(top + 1) % n]
                local fx, fy = math.cos(ry), math.sin(ry)
                t.dir = (((nx.X - W[top].X) * fx + (nx.Y - W[top].Y) * fy) >= 0) and 1 or -1
                if CFG.TANK_TREAD_FLIP == true then t.dir = -t.dir end
                local l = locOf(v) or { X = cx, Y = cy }
                local rx, rty = -math.sin(ry), math.cos(ry)
                local sideD = (cx - l.X) * rx + (cy - l.Y) * rty
                t.side = sideD >= 0 and 1 or -1
                t.halfW = math.abs(sideD)
                t.ism, t.n, t.L, t.space, t.first = ism, n, L, math.max(1, med), L[0]
                vlog("tank tread %d: %d links %.0f cm apart, %s side, %d break(s) in the loop", ti, n, med, t.side > 0 and "right" or "left", t.breaks)
            end)
        end
        if t.bad then
            if not t.badLogged then t.badLogged = true; vlog("tank tread %d can't roll: %s", ti, t.bad) end
        elseif not t.native then
            local sp = car.speed - t.side * yawRate * t.halfW
            if math.abs(sp) > 120 then t.moving = t.moving + dt end
            -- (the first moment of driving: does the game roll them itself now it knows the speed?)
            if not t.decided then
                if t.moving > 0.6 then
                    t.decided = true
                    local a = {}
                    local same = true
                    pcall(function()
                        t.ism:GetInstanceTransform(0, a, false)
                        local p = a.Translation
                        same = math.abs(p.X - t.first.px) + math.abs(p.Y - t.first.py) + math.abs(p.Z - t.first.pz) < 0.5
                    end)
                    if not same or CFG.TANK_TREAD_ROLL == "game" then t.native = true; vlog("tank tread %d: the game rolls it now", ti)
                    else vlog("tank tread %d: the game doesn't roll it - the mod does", ti) end
                end
            else
                t.off = t.off + sp * dt / t.space * t.dir
                if now - t.at >= (CFG.TANK_TREAD_EVERY or 0.033) and math.abs(t.off - (t.drawn or 0)) > 0.02 then
                    t.at, t.drawn = now, t.off
                    local n, L = t.n, t.L
                    local base = math.floor(t.off)
                    local f = t.off - base
                    pcall(function()
                        for k = 0, n - 1 do
                            local i0 = (k + base) % n
                            local i1 = (i0 + 1) % n
                            local A, B = L[i0], L[i1]
                            local g = t.brk[i0] and 0 or f
                            local qx, qy, qz, qw = B.qx, B.qy, B.qz, B.qw
                            if A.qx * qx + A.qy * qy + A.qz * qz + A.qw * qw < 0 then qx, qy, qz, qw = -qx, -qy, -qz, -qw end
                            qx, qy, qz, qw = A.qx + (qx - A.qx) * g, A.qy + (qy - A.qy) * g, A.qz + (qz - A.qz) * g, A.qw + (qw - A.qw) * g
                            local m = math.sqrt(qx * qx + qy * qy + qz * qz + qw * qw)
                            if m > 0 then qx, qy, qz, qw = qx / m, qy / m, qz / m, qw / m end
                            t.ism:UpdateInstanceTransform(k, {
                                Rotation = { X = qx, Y = qy, Z = qz, W = qw },
                                Translation = { X = A.px + (B.px - A.px) * g, Y = A.py + (B.py - A.py) * g, Z = A.pz + (B.pz - A.pz) * g },
                                Scale3D = { X = A.sx, Y = A.sy, Z = A.sz } }, false, k == n - 1, true)
                        end
                    end)
                end
            end
        end
    end
end
local function drive(car, dt, steer, gas, brake)
    local v = car.v
    local l = locOf(v)
    if not l then return end
    local top = car.tank and (CFG.TANK_TOP_SPEED or 900) or (CFG.CAR_TOP_SPEED or 2400)
    local accel = car.tank and 500 or 1200
    -- (boost: LB held - a faster top speed and a hard shove)
    if car.boost then top = top * (CFG.CAR_BOOST_TOP or 1.7); accel = accel * (CFG.CAR_BOOST_PUSH or 3); if car.speed >= 0 then gas = math.max(gas, 1) end end
    if gas > 0.05 then car.speed = car.speed + gas * accel * dt end
    if brake > 0.05 then
        if car.speed > 50 then car.speed = car.speed - brake * accel * 2 * dt
        else car.speed = car.speed - brake * accel * 0.6 * dt end
    end
    if gas <= 0.05 and brake <= 0.05 then car.speed = car.speed * (1 - math.min(1, 0.8 * dt)) end
    car.speed = math.max(-top * 0.35, math.min(top, car.speed))
    -- turning: with the speed (a tank turns on the spot)
    local turn = (CFG.CAR_TURN or 85) * steer * dt
    car.steerIn = steer
    if (car.air or car.bailUntil) and CFG.CAR_TRICKS ~= false then turn = 0 end   -- (in the air the stick flips and spins it)
    if car.tank then car.yaw = car.yaw + turn * 1.2
    else car.yaw = car.yaw + turn * math.min(1, math.abs(car.speed) / 400) * (car.speed >= 0 and 1 or -1) end
    -- DRIFT (RB): the nose swings round faster than the car's travel follows it, so it slides
    -- sideways round the bend; let go and it grips again
    if car.drift and math.abs(car.speed) > (CFG.DRIFT_MIN_SPEED or 450) then
        car.yaw = car.yaw + (CFG.CAR_TURN or 85) * (CFG.DRIFT_TURN or 0.9) * (car.steerIn or 0) * dt
        car.moveYaw = car.moveYaw or car.yaw
        local diff = (car.yaw - car.moveYaw + 540) % 360 - 180
        car.moveYaw = car.moveYaw + diff * math.min(1, (CFG.DRIFT_GRIP or 1.6) * dt)
        car.speed = car.speed * (1 - math.min(1, (CFG.DRIFT_SLOW or 0.12) * dt))
        car.drifting = true
    else
        if car.moveYaw then
            local diff = (car.yaw - car.moveYaw + 540) % 360 - 180
            car.moveYaw = car.moveYaw + diff * math.min(1, (CFG.DRIFT_RECOVER or 6) * dt)
            if math.abs(diff) < 1 then car.moveYaw = nil end
        end
        if car.drifting and not car.moveYaw then car.drifting = false end
    end
    local ry = math.rad(car.moveYaw or car.yaw)
    local nx, ny = l.X + math.cos(ry) * car.speed * dt, l.Y + math.sin(ry) * car.speed * dt
    -- (knocked by another car: slides off, fading)
    if car.knockX or car.knockY then
        nx, ny = nx + (car.knockX or 0) * dt, ny + (car.knockY or 0) * dt
        local f = math.max(0, 1 - 2.5 * dt)
        car.knockX, car.knockY = (car.knockX or 0) * f, (car.knockY or 0) * f
        if math.abs(car.knockX) + math.abs(car.knockY) < 20 then car.knockX, car.knockY = nil, nil end
    end
    -- bumping other cars
    if CFG.BUMPER_CARS ~= false and car.carsNear and math.abs(car.speed) > 60 then
        car.bumpCool = car.bumpCool or {}
        local me = OK.keyOf(v)
        local fx, fy = math.cos(ry), math.sin(ry)
        local R = (CFG.BUMP_RADIUS or 300) * (car.tank and 1.3 or 1) * (car.scale or 1)
        for _, v2 in ipairs(car.carsNear) do
            local k2 = valid(v2) and OK.keyOf(v2)
            local l2 = k2 and k2 ~= me and locOf(v2)
            if l2 and math.abs(l2.Z - l.Z) < 250 and (not car.bumpCool[k2] or os.clock() - car.bumpCool[k2] > 0.4) then
                local dx, dy = l2.X - nx, l2.Y - ny
                local d = math.sqrt(dx * dx + dy * dy)
                local closing = (dx * fx + dy * fy) * (car.speed >= 0 and 1 or -1)
                local across = math.abs(dx * -fy + dy * fx)
                -- (a car is long: anything in a box the length of both cars ahead of the bumper)
                local reachA = (CFG.BUMP_REACH or 470) * (car.scale or 1) + math.abs(car.speed) * dt * 2
                if d > 1 and closing > 0 and closing < reachA and across < (CFG.BUMP_WIDTH or 210) * (car.scale or 1) then
                    car.bumpCool[k2] = os.clock()
                    local sp = math.abs(car.speed)
                    local ux, uy = dx / d, dy / d
                    local push = sp * (CFG.BUMP_PUSH or 1.1) * (car.tank and 1.8 or 1)
                    local side = (dx * -fy + dy * fx) >= 0 and 1 or -1
                    knock(v2, ux * push + fx * sp * 0.3 * (car.speed >= 0 and 1 or -1), uy * push + fy * sp * 0.3 * (car.speed >= 0 and 1 or -1), side * (CFG.BUMP_SPIN or 220) * math.min(1.5, sp / 900))
                    -- (and ours bounces back a little, nudged off its line)
                    if not car.tank then
                        car.speed = car.speed * -(CFG.BUMP_BOUNCE or 0.3)
                        car.yaw = car.yaw - side * (CFG.BUMP_TWIST or 10)
                    else
                        car.speed = car.speed * 0.85
                    end
                    car.bumpAt = os.clock()
                    if CFG.BUMP_HURT == true and state.gameDamage and sp > (CFG.BUMP_HURT_SPEED or 1400) then pcall(state.gameDamage, v2, sp * 0.02, car.driver) end
                    nx, ny = l.X, l.Y
                    if not car.bumpLogged then car.bumpLogged = true; vlog("bumper cars: knocked %s at %.0f", OK.shortName(v2:GetClass()) or "?", sp) end
                    break
                end
            end
        end
    end
    local gz, nrm = ground(nx, ny, l.Z, v)
    local floor = gz and (gz + car.lift) or l.Z
    -- height: up a slope or kerb at once; when the ground falls away faster than gravity he
    -- flies (keeping the climb he had going off the top of a hill), then lands
    car.vz = car.vz or 0
    local nz
    local G = CFG.CAR_GRAVITY or 1600
    -- (the ground's own climb under the wheels this frame)
    local gv = dt > 0 and (floor - l.Z) / dt or 0
    if math.abs(floor - l.Z) > math.max(CFG.CAR_KERB or 9, math.abs(car.speed) * dt * (CFG.CAR_RAMP_SLOPE or 0.45)) then gv = 0 end   -- (a kerb: up or down it at once, no flight from it)
    -- over a crest or off a ramp: when the ground drops away faster than gravity could pull the
    -- car down after it, the car keeps its climb and leaves the ground
    -- (only a real crest or ramp: small rises on a country road threw it up every few metres)
    if not car.air and car.vz > (CFG.CAR_LAUNCH_MIN or 480) and gv < car.vz - G * dt * 4 and math.abs(car.speed) > (CFG.CAR_LAUNCH_SPEED or 1300) then
        car.air = true
        car.airLogged = car.airLogged or false
        if not car.airLogged then car.airLogged = true; vlog("airborne off a crest (climbing %.0f, ground %.0f)", car.vz, gv) end
    end
    if not car.air and floor >= l.Z - 8 then
        nz = floor
        -- (the road's small bumps smoothed out: the ground under the wheels is eased toward, not
        -- snapped to - a big step still is)
        if CFG.CAR_SMOOTH ~= false and car.zs and math.abs(nz - car.zs) < (CFG.CAR_SMOOTH_STEP or 60) then
            car.zs = car.zs + (nz - car.zs) * math.min(1, (CFG.CAR_SMOOTH_RATE or 6) * dt)
            nz = car.zs
        else
            car.zs = nz
        end
        car.vz = math.max(-400, math.min(CFG.CAR_CLIMB_FLY or 650, gv))
    else
        car.vz = car.vz - G * dt
        nz = l.Z + car.vz * dt
        if not car.air and floor < l.Z - 8 and car.vz <= 0 and l.Z - floor < 40 then nz = floor end   -- (small dips: stays on the road)
        car.air = nz > floor + 2
        if not car.air then nz = floor; car.vz = 0 end
    end
    -- (before the move: see below)
    -- people in the way are run over: knocked flying and hurt with the speed
    if car.runOver and math.abs(car.speed) > (CFG.RUNOVER_SPEED or 300) and state.wx and state.wx.npcList then
        car.hitAt = car.hitAt or {}
        local fx, fy = math.cos(ry), math.sin(ry)
        local dir = car.speed >= 0 and 1 or -1
        for _, n in ipairs(car.people or {}) do
            local nl = valid(n) and locOf(n)
            if nl then
                local dx, dy = nl.X - nx, nl.Y - ny
                local along = (dx * fx + dy * fy) * dir
                local side = math.abs(-dx * fy + dy * fx)
                local k = OK.keyOf(n)
                if along > -150 and along < (car.tank and 420 or 330) + math.abs(car.speed) * dt * 3 and side < (car.tank and 230 or (car.doorsOpen and (CFG.CAR_DOOR_REACH or 280) or 170)) and math.abs(nl.Z - nz) < 250
                    and (not car.hitAt[k] or os.clock() - car.hitAt[k] > 1.5) then
                    car.hitAt[k] = os.clock()
                    -- (the car's move this frame passes through them: before, it was checked
                    -- after the move, whose sweep had already stopped dead on them like a wall)
                    pcall(function() v.RootComponent:IgnoreActorWhenMoving(n, true) end)
                    pcall(function() n.CapsuleComponent:IgnoreActorWhenMoving(v, true) end)
                    local sp = math.abs(car.speed)
                    -- (thrown well clear of the car, a little off to the side they were on, up
                    -- and over: the way a car sends people flying)
                    local sideSign = (-dx * fy + dy * fx) >= 0 and 1 or -1
                    -- (hit by an open door: knocked off to the side, hard)
                    if car.doorsOpen and side > 170 then sp = sp * 1.3 end
                    -- (over the top but with the speed: a slow bump sends them a few metres, flat
                    -- out - about 60 mph - sends them tumbling a good 40 m)
                    local throw = (CFG.RUNOVER_THROW or 1.5) * (car.tank and 1.3 or 1)
                    local vx = (fx * dir * 1.0 + -fy * sideSign * 0.35) * sp * throw
                    local vy = (fy * dir * 1.0 + fx * sideSign * 0.35) * sp * throw
                    local vz = (CFG.RUNOVER_LIFT or 300) + sp * (CFG.RUNOVER_LIFT_PER_SPEED or 0.4)
                    -- (limp first, then thrown: launched as they were, they flew off standing up)
                    local limp = false
                    if CFG.RUNOVER_LIMP ~= false and state.wheelGoLimp then limp = pcall(state.wheelGoLimp, n) end
                    if not limp then
                        pcall(function() n:OnPKPickUp() end)
                        pcall(function() n:OnPKDrop() end)
                        pcall(function() n:LaunchCharacter({ X = vx, Y = vy, Z = vz }, true, true) end)
                    end
                    -- (ragdolled bodies take a push on their physics too)
                    pcall(function() n.Mesh:AddImpulse({ X = vx * 60, Y = vy * 60, Z = vz * 60 }, FName("None"), false) end)
                    if limp then
                        local nn = n
                        OK.later(0.05, "runoverPush" .. tostring(k), function()
                            if valid(nn) then pcall(function() nn.Mesh:SetAllPhysicsLinearVelocity({ X = vx, Y = vy, Z = vz }, false) end) end
                        end)
                    end
                    if CFG.RUNOVER_JOLT == true then car.bumpAt = os.clock() end
                    if state.gameDamage then pcall(state.gameDamage, n, sp * (CFG.RUNOVER_DAMAGE or 0.08), car.driver) end
                    car.speed = car.speed * (car.tank and 0.998 or (CFG.RUNOVER_SLOW or 0.97))
                    car.ranOver = os.clock()
                end
            end
        end
    end
    -- the move: swept a kerb's height up (so kerbs and small steps don't stop it, walls do),
    -- then down to its height; not a teleport (a teleport each frame left a ghost trail)
    local step = CFG.CAR_STEP or 45
    local tp = car.tank == true   -- (a tank's tracks hang on physics: moved without teleporting they fell off)
    local sweepHit = {}
    local okM, moved = pcall(function() return v:K2_SetActorLocation({ X = nx, Y = ny, Z = nz + 2 }, true, sweepHit, tp) end)
    -- (a tank's treads are laid along bones of a posed copy of its model: that copy is told
    -- to take the real model's pose each move, so the line the links follow comes along)
    if car.tank and valid(car.poseMesh) and CFG.TANK_TRACK_COPY_POSE ~= false then
        local okP = pcall(function() car.poseMesh:CopyPoseFromSkeletalComponent(v.m_pMesh) end)
        if not car.poseCopyLogged then car.poseCopyLogged = true; vlog("tank treads: posed copy %s", okP and "follows the tank's model" or "couldn't copy its pose") end
    end
    if car.tank then pcall(treadsRoll, car, dt) end
    if okM and moved == false and CFG.CAR_IGNORE_UNSEEN ~= false then
        -- (stopped by something nobody can see - a hidden car or person kept for traffic, a
        -- blocking volume - like hitting an invisible wall: it's driven through, and named)
        pcall(function()
            local a = sweepHit.Actor
            if type(a) == "userdata" and not valid(a) then pcall(function() a = a:get() end) end
            if not valid(a) then return end
            local hidden = false
            pcall(function() hidden = a.bHidden == true end)
            local nm = OK.nameOf(a) or ""
            local unseen = hidden or nm:find("Volume", 1, true) or nm:find("Blocking", 1, true) or nm:find("Invisible", 1, true) or nm:find("Trigger", 1, true)
            car.blockSeen = car.blockSeen or {}
            local sn = OK.shortName(a:GetClass()) or nm
            if not car.blockSeen[sn] then car.blockSeen[sn] = true; vlog("driving: stopped by %s%s", sn, unseen and " (unseen: driven through from now on)" or "") end
            if unseen then
                pcall(function() v.RootComponent:IgnoreActorWhenMoving(a, true) end)
                okM, moved = pcall(function() return v:K2_SetActorLocation({ X = nx, Y = ny, Z = nz + 2 }, true, {}, tp) end)
            end
        end)
    end
    if okM and moved == false then
        -- (a kerb or a small step: up over it, then down)
        okM, moved = pcall(function() return v:K2_SetActorLocation({ X = nx, Y = ny, Z = math.max(l.Z, nz) + step }, true, {}, tp) end)
        if okM and moved ~= false then pcall(function() v:K2_SetActorLocation({ X = nx, Y = ny, Z = nz }, false, {}, tp) end) end
    end
    car.blocked = (okM and moved == false) and (car.blocked or 0) + 1 or 0
    if car.blocked == 1 and CFG.BUMPER_CARS ~= false and car.carsNear and math.abs(car.speed) > 60 then
        -- (stopped by a car the box missed: it's knocked all the same)
        local fx, fy = math.cos(ry), math.sin(ry)
        local best, bd = nil, (CFG.BUMP_BLOCK_REACH or 650) ^ 2
        for _, v2 in ipairs(car.carsNear) do
            local l2 = valid(v2) and OK.keyOf(v2) ~= OK.keyOf(v) and locOf(v2)
            if l2 then local dd = d2(l2, l); if dd < bd then best, bd = v2, dd end end
        end
        if best then
            local l2 = locOf(best)
            local dx, dy = l2.X - l.X, l2.Y - l.Y
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            local sp = math.abs(car.speed)
            knock(best, dx / d * sp * 1.1, dy / d * sp * 1.1, ((dx * -fy + dy * fx) >= 0 and 1 or -1) * (CFG.BUMP_SPIN or 220))
            car.bumpAt = os.clock()
        end
    end
    if car.blocked > 0 and car.air then
        -- (in the air: it carries on up or down where it is, losing some speed - a bounce back
        -- here stopped a flip dead for a moment)
        car.speed = car.speed * 0.6
        pcall(function() v:K2_SetActorLocation({ X = l.X, Y = l.Y, Z = nz }, true, {}, tp) end)
    elseif car.blocked > 0 and car.blocked < (CFG.CAR_STUCK_FRAMES or 4) then
        -- (a wall: a bump back, some speed lost)
        car.speed = -car.speed * 0.3
        pcall(function() v:K2_SetActorLocation({ X = l.X, Y = l.Y, Z = l.Z }, false, {}, false) end)
    elseif car.blocked > 0 then
        -- (blocked frame after frame: the car is caught on something it sits in; it moves
        -- on without the check rather than staying stuck)
        pcall(function() v:K2_SetActorLocation({ X = nx, Y = ny, Z = nz }, false, {}, tp) end)
    end
    -- tilted with the ground under it
    local pitch, roll = car.pitch or 0, car.roll or 0
    if car.air then
        pitch = math.max(-25, math.min(25, math.deg(math.atan(car.vz, math.max(200, math.abs(car.speed))))))
    elseif nrm and type(nrm.X) == "number" then
        local fx, fy = math.cos(ry), math.sin(ry)
        pitch = math.deg(math.atan(nrm.X * fx + nrm.Y * fy, nrm.Z)) * -1
        roll = math.deg(math.atan(-nrm.X * fy + nrm.Y * fx, nrm.Z))
    end
    -- (tilt eased too, so a rough road doesn't shake the car)
    if not car.air and CFG.CAR_SMOOTH ~= false then
        local k = math.min(1, (CFG.CAR_TILT_RATE or 3.5) * dt)
        pitch = (car.pitch or pitch) + (pitch - (car.pitch or pitch)) * k
        roll = (car.roll or roll) + (roll - (car.roll or roll)) * k
    end
    car.pitch, car.roll = pitch, roll
    -- STUNTS (skate-game style): in the air the left stick up / down flips it, left / right
    -- spins it (180s, 360s...), LB / RB barrel-roll it. Landing has to be on the wheels: a flip
    -- or roll not finished, or landing sideways off a spin, is a BAIL (the car bounces, spins
    -- out and stops). A 180 lands going backwards (fakie). Doors opened and shut in the air
    -- add a Door Slam.
    local fp, fr, fy = 0, 0, 0
    if CFG.CAR_TRICKS ~= false then
        if car.air then
            -- (only after a moment in the air, and only a firm push of the stick: a small hop
            -- with the stick held for steering turned the car round on its own)
            car.airAt = car.airAt or os.clock()
            local ready = os.clock() - car.airAt > (CFG.CAR_TRICK_DELAY or 0.25)
            local function firm(x) x = x or 0; if math.abs(x) < (CFG.CAR_TRICK_DEADZONE or 0.55) then return 0 end return x end
            if ready then
                car.flipP = (car.flipP or 0) - firm(car.trickY) * (CFG.CAR_FLIP_SPEED or 420) * dt
                car.flipY = (car.flipY or 0) + firm(car.trickX) * (CFG.CAR_SPIN_SPEED or 400) * dt
                car.flipR = (car.flipR or 0) + (car.trickRoll or 0) * (CFG.CAR_ROLL_SPEED or 420) * dt
            end
        elseif car.flipP or car.flipR or car.flipY or car.airAt then
            car.airAt = nil
            local p0, r0, y0 = car.flipP or 0, car.flipR or 0, car.flipY or 0
            local function off(a) local m = a % 360; if m > 180 then m = m - 360 end; return math.abs(m) end
            local tol = CFG.CAR_LAND_TOLERANCE or 30
            local spinOff = math.abs(((y0 % 180) + 180) % 180)
            if spinOff > 90 then spinOff = 180 - spinOff end
            local bail = off(p0) > tol or off(r0) > tol or spinOff > (CFG.CAR_SPIN_TOLERANCE or 35)
            local words = {}
            local fl = math.floor((math.abs(p0) + tol) / 360)
            local rl = math.floor((math.abs(r0) + tol) / 360)
            local sl = math.floor((math.abs(y0) + 35) / 180)
            if sl > 0 then words[#words + 1] = (y0 < 0 and "Left " or "Right ") .. tostring(sl * 180) end
            if fl > 0 then words[#words + 1] = (fl > 1 and (fl .. "x ") or "") .. (p0 < 0 and "Front flip" or "Backflip") end
            if rl > 0 then words[#words + 1] = (rl > 1 and (rl .. "x ") or "") .. "Barrel roll" end
            if car.doorSlam then words[#words + 1] = "Door Slam" end
            if bail then
                -- (it lands on its roof or side: bounces, spins out, all its speed gone)
                car.speed = car.speed * (CFG.CAR_BAIL_KEEP or 0.1)
                car.vz = CFG.CAR_BAIL_BOUNCE or 280
                car.air = true
                car.bailSpin = (math.random() < 0.5 and -1 or 1) * (CFG.CAR_BAIL_SPIN or 260)
                car.bailUntil = os.clock() + 0.9
                car.bumpAt = os.clock()
                if state.toast then pcall(state.toast, "BAIL!" .. (#words > 0 and ("  (" .. table.concat(words, " + ") .. ")") or ""), 1.5) end
                vlog("stunt bailed: %s (flip %.0f, roll %.0f, spin %.0f off)", table.concat(words, " + "), off(p0), off(r0), spinOff)
            else
                -- (a spin keeps the car's new facing: a 180 drives on backwards)
                if sl > 0 then
                    car.yaw = car.yaw + sl * 180 * (y0 < 0 and -1 or 1)
                    if sl % 2 == 1 then car.speed = -car.speed end
                end
                if #words > 0 then
                    if state.toast then pcall(state.toast, table.concat(words, " + ") .. "!", 1.5) end
                    vlog("stunt: %s", table.concat(words, " + "))
                end
            end
            car.flipP, car.flipR, car.flipY, car.doorSlam, car.doorsAir = nil, nil, nil, nil, nil
        end
        fp, fr, fy = car.flipP or 0, car.flipR or 0, car.flipY or 0
        -- (a bail spinning out on the ground)
        if car.bailUntil and not car.air then
            if os.clock() < car.bailUntil then car.yaw = car.yaw + (car.bailSpin or 0) * dt; car.speed = car.speed * (1 - math.min(1, 3 * dt))
            else car.bailUntil = nil end
        end
    end
    pcall(function() v:K2_SetActorRotation({ Pitch = pitch + fp, Yaw = car.yaw + fy, Roll = roll + fr }, car.tank == true) end)
    if not car.tank or CFG.TANK_WHEELS == true then pcall(spinWheels, car, dt) end
end

-- the wheels: bones named like wheels on the car's own posable model, turned with the speed
local function findWheels(v)
    local out = {}
    pcall(function()
        local m = v.m_pMesh
        local n = m:GetNumBones()
        for b = 0, n - 1 do
            local nm = m:GetBoneName(b):ToString()
            local l = nm:lower()
            if (l:find("wheel") or l:find("tire") or l:find("tyre")) and not l:find("steer") then
                local okR, rot = pcall(function() return m:GetBoneRotationByName(FName(nm), 1) end)
                if okR and rot then out[#out + 1] = { name = nm, base = { Pitch = rot.Pitch, Yaw = rot.Yaw, Roll = rot.Roll } } end
            end
        end
    end)
    return out
end
spinWheels = function(car, dt)
    -- (the car's own wheel turning goes by its last speed: kept up to date while we drive it)
    pcall(function() car.v.m_fLastSpeed = car.speed end)
    if not car.wheels or #car.wheels == 0 then return end
    car.spin = ((car.spin or 0) + car.speed * dt * (CFG.WHEEL_SPIN or 0.9)) % 360
    local ax = CFG.WHEEL_AXIS or "Pitch"
    for _, w in ipairs(car.wheels) do
        local rot = { Pitch = w.base.Pitch, Yaw = w.base.Yaw, Roll = w.base.Roll }
        rot[ax] = rot[ax] - car.spin
        pcall(function() car.v.m_pMesh:SetBoneRotationByName(FName(w.name), rot, 1) end)
    end
    if not car.wheelLogged and math.abs(car.speed) > 300 then
        car.wheelLogged = true
        local okR, now = pcall(function() return car.v.m_pMesh:GetBoneRotationByName(FName(car.wheels[1].name), 1) end)
        vlog("wheel %s: base %.0f/%.0f/%.0f, now %s (turned on %s)", car.wheels[1].name, car.wheels[1].base.Pitch, car.wheels[1].base.Yaw, car.wheels[1].base.Roll,
            okR and now and string.format("%.0f/%.0f/%.0f", now.Pitch, now.Yaw, now.Roll) or "?", ax)
    end
end
-- THE DOORS: the parts they turn on (the car's own list), and how they sat closed
local function readDoors(v)
    local out = {}
    pcall(function()
        for _, c in ipairs(OK.arrayToList(v.Doors) or {}) do
            if valid(c) then
                local r = nil
                pcall(function() r = c.RelativeRotation end)
                if r and type(r.Yaw) == "number" then out[#out + 1] = { c = c, r = { Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll } } end
            end
        end
    end)
    return out
end
local function closeDoors(d)
    local n = 0
    for _, e in ipairs(d.doors or {}) do
        if valid(e.c) and pcall(function() e.c:K2_SetRelativeRotation(e.r, false, {}, true) end) then n = n + 1 end
    end
    d.doorsOpen = false
    return n
end
-- open: each swung out on its own side (left-hand doors one way, right-hand the other)
local function openDoors(d)
    local n = 0
    for k, e in ipairs(d.doors or {}) do
        local side = (k % 2 == 1) and -1 or 1
        pcall(function() local rl = e.c.RelativeLocation; if type(rl.Y) == "number" and math.abs(rl.Y) > 5 then side = rl.Y < 0 and -1 or 1 end end)
        local a = (CFG.CAR_DOOR_ANGLE or 70) * side * (CFG.CAR_DOOR_FLIP or 1)
        if valid(e.c) and pcall(function() e.c:K2_SetRelativeRotation({ Pitch = e.r.Pitch, Yaw = e.r.Yaw + a, Roll = e.r.Roll }, false, {}, true) end) then n = n + 1 end
    end
    d.doorsOpen = n > 0
    return n
end
-- THE LIGHTS: a car's headlights (its two spot lights and its bulbs), and the street lamps
local carLit = {}       -- [car key] = on / off the mod set (and what it was)
local function carLights(v, on)
    local k = OK.keyOf(v)
    local first = carLit[k] == nil
    if first then
        local was = {}
        pcall(function() was.flag = v.m_bCarLightsOn end)
        pcall(function() was.vis = v.FrontLeftSpotLight:IsVisible() end)
        pcall(function() was.int = tonumber(v.FrontLeftSpotLight.Intensity) end)
        pcall(function() was.bulbs = v.LightBulbsMesh:IsVisible() end)
        carLit[k] = { was = was }
        if not state.carLightsLogged then
            state.carLightsLogged = true
            vlog("headlights of %s before: lights-on %s, spot visible %s, brightness %s, bulbs visible %s", short(v:GetClass()),
                tostring(was.flag), tostring(was.vis), tostring(was.int), tostring(was.bulbs))
        end
    end
    carLit[k].on = on
    local was = carLit[k].was
    pcall(function() v.m_bCarLightsOn = on end)
    for _, f in ipairs({ "FrontLeftSpotLight", "FrontRightSpotLight" }) do
        pcall(function()
            local l = v[f]
            if not valid(l) then return end
            l:SetVisibility(on, false)
            if on and (tonumber(l.Intensity) or 0) <= 0 then l:SetIntensity(CFG.CAR_LIGHT_BRIGHTNESS or 8000) end
            if not on and was.int then l:SetIntensity(was.int) end
        end)
    end
    pcall(function() v.LightBulbsMesh:SetVisibility(on or was.bulbs == true, false) end)
end
state.carLights = carLights
local LAMPS = { "BP_light_podium_streetlight_C", "BP_light_street02_C", "BP_light_street03_C", "BP_light_street03_pointLight_C",
    "BP_light_electirc_pole_C", "BP_light01_C", "BP_light03_C", "BP_light06_C", "BP_light_funfair_lamp_C" }
local lampSet = {}      -- [light part key] = { c, vis, int } as they were before
local function lampsNight(on)
    local n, firstLog = 0, nil
    -- (only the lamps near a player, at most 60 lit, with no shadows: 173 shadow-casting lights
    -- switched on at once is the likeliest cause of the two crashes with night on)
    local near = {}
    for _, pc in ipairs(state.allPCs and state.allPCs() or { OK.player1Controller(), state.p2 }) do
        local pw = valid(pc) and OK.getPawn(pc)
        local l = valid(pw) and locOf(pw)
        if l then near[#near + 1] = l end
    end
    local R = (CFG.STREET_LIGHT_RANGE or 9000) ^ 2
    local lit = 0
    for _ in pairs(lampSet) do lit = lit + 1 end
    for _, cn in ipairs(LAMPS) do
        for _, a in ipairs(on and FindAllOf(cn) or {}) do
            local al = valid(a) and locOf(a)
            local close = false
            if al then for _, l in ipairs(near) do if d2(al, l) < R then close = true end end end
            if close and lit < (CFG.STREET_LIGHT_MAX or 60) then
                -- (the lamp's own light parts by name: asking for its parts came back empty and
                -- the search of every light in the world took 0.65 s each time)
                local parts = {}
                for _, f in ipairs({ "PointLight", "SpotLight", "PointLight1", "SpotLight1", "PointLight2" }) do
                    pcall(function() local c = a[f]; if valid(c) then parts[#parts + 1] = c end end)
                end
                for _, c in ipairs(parts) do
                    local k = OK.keyOf(c)
                    if on and not lampSet[k] then
                        local e = { c = c }
                        pcall(function() e.vis = c:IsVisible() end)
                        pcall(function() e.int = tonumber(c.Intensity) end)
                        lampSet[k] = e
                        lit = lit + 1
                        firstLog = firstLog or string.format("%s: visible %s, brightness %s", cn, tostring(e.vis), tostring(e.int))
                        pcall(function() c:SetCastShadows(false) end)
                        pcall(function() c:SetVisibility(true, false) end)
                        if (tonumber(e.int) or 0) <= 0 then pcall(function() c:SetIntensity(CFG.STREET_LIGHT_BRIGHTNESS or 5000) end) end
                        n = n + 1
                    end
                end
            end
        end
    end
    if not on then
        for k, e in pairs(lampSet) do
            if valid(e.c) then
                if e.vis ~= nil then pcall(function() e.c:SetVisibility(e.vis, false) end) end
                if e.int ~= nil then pcall(function() e.c:SetIntensity(e.int) end) end
                n = n + 1
            end
        end
        lampSet = {}
    end
    return n, firstLog
end
-- night on or off from the trainer (its lighting sets and times of day): headlights and street
-- lamps follow it; nil = the game's own again
-- the row: street lamps and headlights with the night (the trainer's night sets and times),
-- always on (day or night), or left to the game
local nightMode = "With night"
local nightAsked = nil   -- (what night last asked for: put back when the row goes back to "With night")
state.nightLights = function(on, fromRow)
    if not fromRow then nightAsked = on end
    if nightMode == "Always on" then on = true elseif nightMode == "Off (the game's own)" then on = nil end
    -- (only night is forced: day or "game default" puts back what the mod changed, nothing more)
    if on ~= true then on = nil end
    if state.nightForced == on and on == nil and next(carLit) == nil and next(lampSet) == nil then return end
    state.nightForced = on
    local n, first = lampsNight(on == true)
    local cars = 0
    for _, v in ipairs(FindAllOf("BFGBasicVehicle") or {}) do
        if valid(v) and not isDead(v) then
            if on then carLights(v, true); cars = cars + 1
            elseif carLit[OK.keyOf(v)] then carLights(v, carLit[OK.keyOf(v)].was.flag == true); cars = cars + 1 end
        end
    end
    if on == nil then carLit = {} end
    vlog("night lights %s: %d street light(s) changed, %d car(s)%s", on == nil and "back to the game's" or (on and "on" or "off"), n, cars, first and (" (first lamp was " .. first .. ")") or "")
end
OK.onWorldChange(function() carLit, lampSet, state.nightForced, nightAsked = {}, {}, nil, nil
    if nightMode == "Always on" then OK.later(8, "nightLightsAlways", function() pcall(state.nightLights, true, true) end) end
end)
state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "w_nightlights", page = 4, label = "Street lamps and car headlights", options = { "With night", "Always on", "Off (the game's own)" },
    get = function() return nightMode end,
    set = function(v) nightMode = v; pcall(state.nightLights, v == "With night" and nightAsked or nil, true); vlog("street lamps and headlights: %s", v) end }
-- (cars and lamps that stream in later get the same)
-- (the game turns a car's lights back off by itself in daylight: they only blinked on. So
-- lit cars near the players are checked often and put back on whenever the game switched
-- them off)
OK.addTickJob("nightLights", CFG.CAR_LIGHTS_CHECK or 0.25, function()
    if state.nightForced == nil then return end
    local now = os.clock()
    local full = now >= (state.carLightsFullAt or 0)
    if full then state.carLightsFullAt = now + 4 end
    local near = {}
    for _, pc in ipairs(state.allPCs and state.allPCs() or { OK.player1Controller(), state.p2 }) do
        local pw = valid(pc) and OK.getPawn(pc)
        local l = valid(pw) and locOf(pw)
        if l then near[#near + 1] = l end
    end
    local R = (CFG.CAR_LIGHTS_NEAR or 8000) ^ 2
    for _, v in ipairs(FindAllOf("BFGBasicVehicle") or {}) do
        if valid(v) then
            local e = carLit[OK.keyOf(v)]
            local close = false
            local vl = locOf(v)
            if vl then for _, l in ipairs(near) do if d2(vl, l) < R then close = true end end end
            if not (e and e.on == state.nightForced) then
                if full or close then if not isDead(v) then pcall(carLights, v, state.nightForced) end end
            elseif close and state.nightForced == true then
                local off = false
                pcall(function() off = v.m_bCarLightsOn ~= true or not v.FrontLeftSpotLight:IsVisible() end)
                if off and not isDead(v) then
                    pcall(carLights, v, true)
                    if not state.carLightsFightLogged then state.carLightsFightLogged = true; vlog("headlights: the game switched a car's lights off again - put back on (kept on from now)") end
                end
            end
        end
    end
    if state.nightForced and os.clock() >= (state.lampScanAt or 0) then state.lampScanAt = os.clock() + 20; pcall(lampsNight, true) end
end)
local function newCar(v)
    local l = locOf(v) or { X = 0, Y = 0, Z = 0 }
    local gz = ground(l.X, l.Y, l.Z, v)
    local yaw = 0
    pcall(function() yaw = v:K2_GetActorRotation().Yaw end)
    local car = { v = v, speed = 0, yaw = yaw, lift = gz and math.max(0, l.Z - gz) or 0, tank = isTank(v), scale = 1, driven = true }
    carTables[OK.keyOf(v)] = car
    sliding[OK.keyOf(v)] = nil
    pcall(function() car.scale = v:GetActorScale3D().X end)
    car.wheels = findWheels(v)
    -- a tank's tracks: two track parts lay the chain along a line through its wheel bones, but
    -- only while the tank's own speed is over a minimum - moved by the mod its own speed reads
    -- 0, so the chain was left where it was and the tracks "came off". The minimum is dropped
    -- and the chain kept up to date every frame.
    if car.tank and CFG.TANK_TRACK_FIX ~= false then
        car.tracks = {}
        pcall(function()
            -- (by the world list too: its own list came back empty and nothing was fixed -
            -- the treads still came off)
            for _, c in ipairs(compsOf(v, "/Script/BFGCore.BFGActorComponent_TankTrack", "BFGActorComponent_TankTrack")) do
                if valid(c) then
                    pcall(function() local pm = c.m_pTankPoseableMeshComponent; if valid(pm) then car.poseMesh = pm end end)
                    local mv = nil
                    pcall(function() mv = c.m_fMinVelocity end)
                    pcall(function() c.m_fMinVelocity = -1.0 end)
                    pcall(function() c:SetComponentTickEnabled(true) end)
                    pcall(function() c:ShowInstances() end)
                    -- (every frame, not now and then)
                    pcall(function() c:SetTFrequence(CFG.TANK_TRACK_FREQ or 0.0) end)
                    car.tracks[#car.tracks + 1] = c
                    vlog("tank track part %s (its minimum speed was %s)", OK.nameOf(c) or "?", tostring(mv))
                    -- THE TREADS LEFT LYING ON THE ROAD: the chain links (one many-copies model)
                    -- and the line they're laid along were left where the tank started - not
                    -- riding on the tank, so moved by the mod it drove off without them. Each is
                    -- fastened to the tank where it is now, so it goes wherever the tank goes
                    -- (still laid by the game along the wheels when it does update)
                    local root = nil
                    pcall(function() root = v:K2_GetRootComponent() end)
                    local parts = {}
                    pcall(function() parts[#parts + 1] = { "links", c.m_pInstanceMeshComp } end)
                    pcall(function() parts[#parts + 1] = { "line", c.m_pSplineComponent } end)
                    pcall(function()
                        local arr = c.m_pSplineActorComponentArray
                        local n = 0
                        pcall(function() n = #arr end)
                        for k = 1, n do local e = arr[k]; if type(e) == "userdata" and not valid(e) then pcall(function() e = e:get() end) end; parts[#parts + 1] = { "line " .. k, e } end
                    end)
                    for _, pr in ipairs(parts) do
                        local comp = pr[2]
                        if valid(comp) and valid(root) then
                            local par, absL = "none", "?"
                            pcall(function() local p = comp:GetAttachParent(); par = valid(p) and (OK.shortName(p) or "?") or "none" end)
                            pcall(function() absL = tostring(comp.bAbsoluteLocation) end)
                            local cl = nil
                            pcall(function() local q = comp:K2_GetComponentLocation(); cl = string.format("%.0f m from the tank", math.sqrt((q.X - l.X) ^ 2 + (q.Y - l.Y) ^ 2 + (q.Z - l.Z) ^ 2) / 100) end)
                            local fixed = false
                            if par == "none" or absL == "true" or CFG.TANK_TRACK_ATTACH_ALWAYS == true then
                                pcall(function() comp:SetAbsolute(false, false, false) end)
                                fixed = pcall(function() comp:K2_AttachToComponent(root, FName("None"), 1, 1, 1, false) end)
                            end
                            vlog("tank %s %s: on %s, fixed in the world %s, %s%s", OK.shortName(c) or "track", pr[1], par, absL, cl or "?", fixed and " - fastened to the tank" or "")
                        end
                    end
                end
            end
        end)
    end
    return car
end

------------------------------------------------------------------------------------------
-- Vehicle pilot
------------------------------------------------------------------------------------------
local pilot = { mode = "Off" }
local driving = {}   -- [slot] = { car, cam, pc, pawn, yaw, pitch, fireAt }
local function controllers()
    return state.wx and state.wx.controllers and state.wx.controllers() or { OK.player1Controller() }
end
local VHUD = {}   -- (the driving HUD, below)
-- SIREN (cop cars): the game's own siren sound held on the car while it's switched on
local function isCop(v)
    local n = OK.nameOf(v)
    if n:find("Cop", 1, true) or n:find("Police", 1, true) or n:find("Sheriff", 1, true) then return true end
    local m = nil
    pcall(function() m = v.m_pSirenMaterial end)
    return valid(m)
end
local SIREN_CUE = nil
local function sirenCue()
    if valid(SIREN_CUE) then return SIREN_CUE end
    for _, path in ipairs({ "/Game/Audio/Cues/Vehicle/s_vehicle_siren_loop_mid_cue.s_vehicle_siren_loop_mid_cue",
        "/Game/Audio/Cues/Vehicle/s_vehicle_siren_loop_start_cue.s_vehicle_siren_loop_start_cue" }) do
        local c = StaticFindObject(path)
        if valid(c) then SIREN_CUE = c; return c end
    end
    pcall(function()
        for _, c in ipairs(FindAllOf("SoundCue") or {}) do
            if valid(c) and OK.nameOf(c):find("siren_loop", 1, true) then SIREN_CUE = c; break end
        end
    end)
    return SIREN_CUE
end
state.sirenOff = function(d)
    if valid(d.siren) then pcall(function() d.siren:Stop() end); pcall(function() d.siren:K2_DestroyComponent(d.siren) end) end
    d.siren = nil
    if valid(d.car.v) then pcall(function() d.car.v.m_driveInfo.m_bSirenOn = false end); pcall(function() d.car.v.m_driveInfo.m_bSirenLightOn = false end) end
end
local function sirenOn(d)
    local cue = sirenCue()
    if not cue then return false end
    local okS, ac = pcall(function()
        return OK.getStatics():SpawnSoundAttached(cue, d.car.v.RootComponent, FName("None"), { X = 0, Y = 0, Z = 100 }, { Pitch = 0, Yaw = 0, Roll = 0 }, 1, false, 1.0, 1.0, 0, nil, nil, false)
    end)
    if okS and valid(ac) then d.siren = ac end
    pcall(function() d.car.v.m_driveInfo.m_bSirenOn = true end)
    pcall(function() d.car.v.m_driveInfo.m_bSirenLightOn = true end)
    return valid(d.siren)
end
-- cars left rolling after an ejection (they coast on and stop), and cars set to blow up
local coasting = {}
local function leave(i)
    local d = driving[i]
    if not d then return end
    driving[i] = nil
    if d.car then d.car.driven = false; carTables[OK.keyOf(d.car.v)] = nil end
    -- (left parked, its own logic still off: handed back to the traffic, a car with nobody in
    -- it was taken away at once and disappeared)
    local park = CFG.CAR_PARK_ON_LEAVE ~= false and not d.car.tank
    if valid(d.car.v) and not park then driverOff(d.car.v, false) end
    if state.sirenOff then pcall(state.sirenOff, d) end
    if valid(d.driveGun) then pcall(function() d.driveGun:SetRequestWeaponFire(false) end) end
    for _, c in ipairs(d.mySounds or {}) do if valid(c) then pcall(function() c:SetVolumeMultiplier(1.0) end) end end
    -- (left off: given back, soldiers kept fighting the empty - even the wrecked - tank)
    if valid(d.carAiOff) and CFG.CAR_AI_TARGET_BACK == true then pcall(function() d.carAiOff:Activate(true) end) end
    if state.vehicleHushOff then pcall(state.vehicleHushOff, d) end
    for _, x in ipairs(d.quiet or {}) do if valid(x) then pcall(function() x:SetActorTickEnabled(true) end) end end
    for _, c in ipairs(d.bodies or {}) do if valid(c) then pcall(function() c:SetVisibility(true, true) end) end end
    if state.texMarkerHide then pcall(state.texMarkerHide, "tankAim" .. i) end
    if valid(d.car.v) and CFG.VEHICLE_TICK_OFF ~= false and not park then
        pcall(function() d.car.v:SetActorTickEnabled(true) end)
        for _, c in ipairs(d.ticks or {}) do if valid(c) then pcall(function() c:SetComponentTickEnabled(true) end) end end
    end
    if valid(d.pawn) then
        pcall(function() d.pawn:K2_DetachFromActor(1, 1, 1) end)
        local l = valid(d.car.v) and locOf(d.car.v)
        if l then pcall(function() d.pawn:K2_SetActorLocation({ X = l.X + 300, Y = l.Y, Z = l.Z + 150 }, false, {}, true) end) end
        pcall(function() d.pawn.Mesh:SetComponentTickEnabled(true) end)
        pcall(function() d.pawn:SetActorHiddenInGame(false) end)
        pcall(function() d.pawn:SetActorEnableCollision(true) end)
        pcall(function() d.pawn.CharacterMovement:SetMovementMode(1, 0) end)
        pcall(function() d.pawn:EnableInput(d.pc) end)
        if valid(d.pc) then pcall(function() d.pc:SetViewTargetWithBlend(d.pawn, 0.3, 0, 0, false) end) end
    end
    if valid(d.cam) then pcall(function() d.cam:K2_DestroyActor() end) end
    pcall(VHUD.close, i)
    if state.vehicleUnseenOff then pcall(state.vehicleUnseenOff, i, d) end
    if state.setHudHidden then pcall(state.setHudHidden, i, false) end
    vlog("P%d got out of %s", i, valid(d.car.v) and short(d.car.v:GetClass()) or "the vehicle")
end
-- EJECT: out and up into the air (jetpack ready), the car rolling on by itself; with boom,
-- the car blows up a moment later (self-destruct)
state.vehicleEject = function(i, boom)
    local d = driving[i]
    if not d then return end
    local car, pw = d.car, d.pawn
    local sp, yaw = car.speed or 0, car.yaw or 0
    leave(i)
    if valid(pw) then
        local ry = math.rad(yaw)
        pcall(function()
            local l = locOf(car.v) or locOf(pw)
            pw:K2_SetActorLocation({ X = l.X, Y = l.Y, Z = l.Z + 250 }, false, {}, true)
        end)
        pcall(function() pw:LaunchCharacter({ X = math.cos(ry) * sp * 0.4, Y = math.sin(ry) * sp * 0.4, Z = CFG.CAR_EJECT_UP or 1700 }, true, true) end)
    end
    if valid(car.v) then
        coasting[#coasting + 1] = { car = car, untilT = os.clock() + 5, boomAt = boom and (os.clock() + (CFG.CAR_SELF_DESTRUCT_DELAY or 2.5)) or nil, by = pw }
    end
    if state.toast then pcall(state.toast, boom and "Ejected - it's going to blow!" or "Ejected!", 1.5) end
    vlog("P%d ejected (%s)", i, boom and "self-destruct" or "the car rolls on")
end
local function coastStep(dt)
    for k = #coasting, 1, -1 do
        local e = coasting[k]
        local car = e.car
        local now = os.clock()
        if not valid(car.v) or (now > e.untilT and not e.boomAt) then table.remove(coasting, k)
        else
            if math.abs(car.speed or 0) > 30 or car.air then pcall(drive, car, dt, 0, 0, 0) end
            if e.boomAt and now >= e.boomAt then
                local l = locOf(car.v)
                -- (the game's own car death: its explosion and wreck; the mod's blast for the push)
                pcall(function() car.v.m_bExplodesOnDeath = true end)
                if state.gameDamage then pcall(state.gameDamage, car.v, 1000000, e.by) end
                pcall(function() OK.setRatio(OK.stat(car.v, "m_pHealthStat"), 0) end)
                if l and state.wheelBlast then pcall(state.wheelBlast, l, e.by, CFG.CAR_SELF_DESTRUCT_RADIUS or 700, OK.keyOf(car.v)) end
                vlog("self-destruct: boom")
                table.remove(coasting, k)
            end
        end
    end
end
local function enter(i, pc, pawn, picked)
    local me = locOf(pawn)
    if not me then return end
    local near = picked and { { v = picked } } or vehiclesNear(me, CFG.PILOT_REACH or 900)
    if #near == 0 then
        if state.toast then pcall(state.toast, "Vehicle pilot: no car or tank close by", 2) end
        return
    end
    local v = near[1].v
    for j, d in pairs(driving) do
        if OK.keyOf(d.car.v) == OK.keyOf(v) then
            if state.toast then pcall(state.toast, "Player " .. j .. " is already driving that one", 2) end
            return
        end
    end
    local doors = readDoors(v)
    driverOff(v, true)
    -- (the car's own logic off while driven: some cars were put back where they stood every
    -- frame - speed 2400 and not a metre moved - by their own traffic logic)
    local ticks = {}
    if CFG.VEHICLE_TICK_OFF ~= false then
        pcall(function() v:SetActorTickEnabled(false) end)
        pcall(function()
            for _, c in ipairs(OK.arrayToList(v:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.ActorComponent")))) do
                local cn = valid(c) and (OK.nameOf(c:GetClass()) or "") or ""
                if cn ~= "" and not cn:find("Mesh", 1, true) and not cn:find("Audio", 1, true) and not cn:find("Particle", 1, true) and not cn:find("Niagara", 1, true) then
                    local on = false
                    pcall(function() on = c:IsComponentTickEnabled() end)
                    if on then pcall(function() c:SetComponentTickEnabled(false) end); ticks[#ticks + 1] = c end
                end
            end
        end)
    end
    local quiet = {}
    pcall(function() local c = v:GetController(); if valid(c) then c.BrainComponent:StopLogic("Pilot") end end)
    pcall(function()
        local out = {}
        v:GetAttachedActors(out)
        for _, a in ipairs(out) do
            local x = a
            if type(a) == "userdata" and not valid(a) then pcall(function() x = a:get() end) end
            if valid(x) then
                pcall(function() x:SetRequestWeaponFire(false) end)
                pcall(function() x:SetActorTickEnabled(false) end)
                quiet[#quiet + 1] = x
            end
        end
    end)
    -- a tank's turret: the bone that turns it, found by name
    local turret = nil
    pcall(function()
        local m = v.m_pMesh
        for b = 0, m:GetNumBones() - 1 do
            local nm = m:GetBoneName(b):ToString()
            local l = nm:lower()
            if not turret and (l:find("turret") or l:find("tower") or l:find("head")) then turret = nm end
        end
    end)
    -- (the driver out: a person left at the wheel steered against us)
    local okC, cam = pcall(function() return OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.CameraActor"), locOf(v), { Pitch = 0, Yaw = 0, Roll = 0 }) end)
    pcall(function() pawn:DisableInput(pc) end)
    pcall(function() pawn:SetActorHiddenInGame(true) end)
    pcall(function() pawn:SetActorEnableCollision(false) end)
    pcall(function() pawn.CharacterMovement:DisableMovement() end)
    pcall(function() pawn:K2_AttachToActor(v, FName("None"), 2, 2, 1, false) end)
    -- (up in the cabin / the turret, not at the vehicle's base under it: soldiers aimed at a
    -- spot on the ground under the tank and hit each other)
    pcall(function() pawn:K2_SetActorRelativeLocation({ X = 0, Y = 0, Z = isTank(v) and (CFG.TANK_SEAT_UP or 220) or (CFG.CAR_SEAT_UP or 110) }, false, {}, true) end)
    if okC and valid(cam) then pcall(function() pc:SetViewTargetWithBlend(cam, 0.4, 0, 0, false) end) end
    if state.setHudHidden then pcall(state.setHudHidden, i, true) end
    local car = newCar(v)
    car.runOver = CFG.RUNOVER ~= false
    car.driver = pawn
    vlog("P%d %s: %d wheel(s) to turn%s", i, short(v:GetClass()), #car.wheels, #car.wheels > 0 and (" (" .. car.wheels[1].name .. "...)") or "")
    driving[i] = { car = car, cam = valid(cam) and cam or nil, pc = pc, pawn = pawn, yaw = car.yaw, pitch = -12, fireAt = 0, ticks = ticks, quiet = quiet, turret = turret,
        doors = doors, doorsAt = os.clock() + (CFG.CAR_DOORS_CLOSE_AFTER or 1.5) }
    if #doors > 0 then vlog("P%d %d door(s) (closed: %s)", i, #doors, string.format("%.0f/%.0f/%.0f", doors[1].r.Pitch, doors[1].r.Yaw, doors[1].r.Roll)) else vlog("P%d no doors listed on this one", i) end
    -- (the car isn't something people go after while you're hidden in it)
    -- (a tank is: soldiers shot at nothing and nobody fought it - it stays a target)
    if not (isTank(v) and CFG.TANK_STAYS_TARGET ~= false) then
        pcall(function() local ai = v.m_pAITargetComponent; if valid(ai) then ai:Deactivate(); driving[i].carAiOff = ai end end)
    end
    if car.tank then vlog("P%d tank: %d of its parts quietened, turret bone %s", i, #quiet, tostring(turret)) end
    -- the driver's view for this vehicle: a little behind its steering wheel at eye height
    -- (each car's own), or from its size if it has no steering-wheel bone
    pcall(function()
        local m = v.m_pMesh
        local cl, yaw = locOf(v), math.rad(car.yaw)
        local found, how = nil, nil
        for b = 0, m:GetNumBones() - 1 do
            local nm = m:GetBoneName(b):ToString()
            local l = nm:lower()
            if not found and (l:find("steer") or l:find("seat") or l:find("driver")) and not l:find("wheel_jnt") then
                local wp = m:GetSocketLocation(FName(nm))
                if wp and (wp.X ~= 0 or wp.Y ~= 0) then found, how = wp, nm end
            end
        end
        if found then
            local dx, dy = found.X - cl.X, found.Y - cl.Y
            local lx = dx * math.cos(-yaw) - dy * math.sin(-yaw)
            local ly = dx * math.sin(-yaw) + dy * math.cos(-yaw)
            local isSeat = how:lower():find("seat") ~= nil
            -- (the eye's distances grow and shrink with the car: a resized car put the view
            -- under its dashboard)
            local sc = car.scale or 1
            driving[i].fpLocal = { X = lx - (isSeat and 0 or (CFG.FP_BEHIND_WHEEL or 40)) * sc, Y = ly, Z = found.Z - cl.Z + (isSeat and (CFG.FP_EYE_OVER_SEAT or 75) or (CFG.FP_EYE_OVER_WHEEL or 45)) * sc }
        else
            local b = m.SkeletalMesh:GetBounds()
            local o, e = b.Origin, b.BoxExtent
            driving[i].fpLocal = { X = o.X + e.X * 0.02, Y = -e.Y * 0.35, Z = o.Z + e.Z * 0.62 }
            how = "its size"
        end
        local f = driving[i].fpLocal
        vlog("P%d driver's view from %s (%.0f forward, %.0f across, %.0f up)", i, tostring(how), f.X, f.Y, f.Z)
    end)
    -- (what it sounds like: its sound parts, once - something kept looping while driving)
    pcall(function()
        local names = {}
        for _, c in ipairs(compsOf(v, "/Script/Engine.AudioComponent", "AudioComponent")) do
            local snd, playing = nil, false
            pcall(function() snd = c.Sound end)
            pcall(function() playing = c:IsPlaying() end)
            names[#names + 1] = (valid(snd) and OK.shortName(snd) or "-") .. (playing and " (playing)" or "")
        end
        vlog("P%d %s's sounds: %s", i, short(v:GetClass()), #names > 0 and table.concat(names, ", ") or "none")
    end)
    vlog("P%d took over %s (%s)", i, short(v:GetClass()), car.tank and "tank: RB fires" or "car")
end
-- THE DRIVING HUD: a card like the puppet's (bottom middle of your part of the screen):
-- the vehicle's name, a speedometer dial, its health and the buttons. CFG.VEHICLE_HUD = false
-- falls back to a line of text at the top.
local function niceCar(v)
    local s = short(v:GetClass()):gsub("^BP_", ""):gsub("_", " "):gsub("(%l)(%u)", "%1 %2")
    return s
end
local function dialMax(car)
    local top = car.tank and (CFG.TANK_TOP_SPEED or 900) or (CFG.CAR_TOP_SPEED or 2400)
    local mph = CFG.SPEED_UNITS ~= "km/h"
    local u = top * (mph and 0.0223694 or 0.036)
    return math.max(10, math.ceil(u / 10) * 10), mph
end
function VHUD.build(i, d)
    local ui = state.wheelUI
    if CFG.VEHICLE_HUD == false or not ui then return end
    local okB, err = pcall(function()
        local w, tree = ui.newHost(d.pc)
        if not w then return end
        local U, nm, COL = ui.U, ui.nm, ui.COL
        local card = ui.border(tree, { R = 0.0, G = 0.06, B = 0.09, A = 0.72 }, 10)
        local v = U("VerticalBox", tree, nm("CarV"))
        -- header: a cyan DRIVING chip and the vehicle's name
        local top = U("HorizontalBox", tree, nm("CarTop"))
        local chip = ui.border(tree, COL.cyan, 0)
        pcall(function() chip:SetPadding({ Left = 6, Top = 0, Right = 6, Bottom = 0 }) end)
        pcall(function() chip:SetContent(ui.textBlock(tree, d.car.tank and "TANK" or "DRIVING", 12, { R = 0.0, G = 0.1, B = 0.12, A = 1 })) end)
        local name = ui.textBlock(tree, niceCar(d.car.v), 16, COL.yellow)
        pcall(function() local sl = top:AddChildToHorizontalBox(chip); sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 0, Top = 0, Right = 8, Bottom = 0 }) end)
        pcall(function() local sl = top:AddChildToHorizontalBox(name); sl:SetVerticalAlignment(2) end)
        pcall(function() local sl = v:AddChildToVerticalBox(top); sl:SetHorizontalAlignment(2) end)
        -- the speedometer: ticks around a 240-degree arc, lit up to the speed (cyan, then
        -- yellow, then red near the top), the number and its unit in the middle
        local TICKS = CFG.VEHICLE_DIAL_TICKS or 25
        local R = CFG.VEHICLE_DIAL_RADIUS or 70
        local ov = U("Overlay", tree, nm("CarDial"))
        local ticks = {}
        for k = 1, TICKS do
            local a = -120 + (k - 1) * 240 / (TICKS - 1)
            local tb = ui.border(tree, { R = 0.05, G = 0.18, B = 0.22, A = 0.8 }, 0)
            local sz = ui.sized(tree, tb, 4, (k - 1) % 4 == 0 and 16 or 10)
            ticks[k] = tb
            pcall(function()
                local sl = ov:AddChildToOverlay(sz)
                sl:SetHorizontalAlignment(2); sl:SetVerticalAlignment(2)
            end)
            pcall(function()
                sz:SetRenderTransform({ Translation = { X = math.sin(math.rad(a)) * R, Y = -math.cos(math.rad(a)) * R + 18 }, Scale = { X = 1, Y = 1 }, Shear = { X = 0, Y = 0 }, Angle = a })
            end)
        end
        local mid = U("VerticalBox", tree, nm("CarMid"))
        local num = ui.textBlock(tree, "0", 34, COL.white)
        local _, mph = dialMax(d.car)
        local unit = ui.textBlock(tree, mph and "MPH" or "KM/H", 12, COL.cyan)
        pcall(function() local sl = mid:AddChildToVerticalBox(num); sl:SetHorizontalAlignment(2) end)
        pcall(function() local sl = mid:AddChildToVerticalBox(unit); sl:SetHorizontalAlignment(2) end)
        pcall(function() local sl = ov:AddChildToOverlay(mid); sl:SetHorizontalAlignment(2); sl:SetVerticalAlignment(2) end)
        pcall(function() mid:SetRenderTransform({ Translation = { X = 0, Y = 22 }, Scale = { X = 1, Y = 1 }, Shear = { X = 0, Y = 0 }, Angle = 0 }) end)
        pcall(function() local sl = v:AddChildToVerticalBox(ui.sized(tree, ov, 2 * R + 40, 2 * R + 10)); sl:SetHorizontalAlignment(2) end)
        -- its health: the slanted pill row of the game's HUD
        local PILLS = 16
        local rim = ui.border(tree, COL.cyan, 1)
        local glass = ui.border(tree, { R = 0.0, G = 0.05, B = 0.07, A = 0.85 }, 3)
        local row = U("HorizontalBox", tree, nm("CarHp"))
        local pills = {}
        for k = 1, PILLS do
            local pb = ui.border(tree, COL.cyan, 0)
            pills[k] = pb
            pcall(function() local sl = row:AddChildToHorizontalBox(ui.sized(tree, pb, 7, 12)); sl:SetPadding({ Left = 2, Top = 0, Right = 2, Bottom = 0 }) end)
        end
        pcall(function() glass:SetContent(row) end)
        pcall(function() rim:SetContent(glass) end)
        pcall(function() rim:SetRenderShear({ X = -12, Y = 0 }) end)
        pcall(function() local sl = v:AddChildToVerticalBox(rim); sl:SetHorizontalAlignment(2); sl:SetPadding({ Left = 0, Top = 2, Right = 0, Bottom = 6 }) end)
        local ctl = ui.textBlock(tree, "", 13, COL.cyanDim or COL.grey)
        pcall(function() ctl:SetJustification(0) end)
        pcall(function() local sl = v:AddChildToVerticalBox(ctl); sl:SetHorizontalAlignment(0) end)
        pcall(function() card:SetContent(v) end)
        pcall(function() tree.RootWidget = card end)
        pcall(function() w:SetVisibility(4) end)
        if not pcall(function() w:AddToPlayerScreen(6) end) then return end
        pcall(function() w:SetAlignmentInViewport({ X = 0.5, Y = 1 }) end)
        VHUD[i] = { w = w, num = num, ticks = ticks, pills = pills, ctl = ctl, shown = {}, nextAt = 0, placeAt = 0 }
        vlog("P%d driving HUD up", i)
    end)
    if not okB then vlog("P%d driving HUD failed: %s", i, tostring(err)) end
end
function VHUD.close(i)
    local h = VHUD[i]
    VHUD[i] = nil
    if h and valid(h.w) then pcall(function() h.w:RemoveFromParent() end) end
end
function VHUD.update(i, d, now)
    local h = VHUD[i]
    if not h then return false end
    if now < h.nextAt then return true end
    h.nextAt = now + 0.1
    if not valid(h.w) then VHUD[i] = nil return false end
    local ui = state.wheelUI
    pcall(function() local vv = h.w:GetVisibility(); if vv == 1 or vv == 2 then h.w:SetVisibility(4) end end)
    if now >= h.placeAt then
        h.placeAt = now + 2
        pcall(function()
            local wbl = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
            local size = wbl:GetViewportSize(OK.getWorld())
            local sc = wbl:GetViewportScale(OK.getWorld())
            sc = (type(sc) == "number" and sc > 0) and sc or 1
            local aw, ah = ui.areaOf(i, size)
            h.w:SetPositionInViewport({ X = aw * (CFG.VEHICLE_HUD_X or 0.5), Y = ah - (CFG.VEHICLE_HUD_BOTTOM or 30) * sc }, true)
        end)
    end
    local mx, mph = dialMax(d.car)
    local val = math.abs(d.car.speed) * (mph and 0.0223694 or 0.036)
    local shownNum = math.floor(val + 0.5)
    if h.shown.num ~= shownNum then h.shown.num = shownNum; ui.setText(h.num, tostring(shownNum)) end
    local lit = math.floor(math.min(1, val / mx) * #h.ticks + 0.5)
    if h.shown.lit ~= lit then
        h.shown.lit = lit
        for k, tb in ipairs(h.ticks) do
            local f = k / #h.ticks
            local col = { R = 0.05, G = 0.18, B = 0.22, A = 0.8 }
            if k <= lit then col = f > 0.85 and { R = 1, G = 0.3, B = 0.2, A = 1 } or (f > 0.6 and { R = 1, G = 0.82, B = 0.2, A = 1 } or ui.COL.cyan) end
            pcall(function() tb:SetBrushColor(col) end)
        end
    end
    local hp = OK.healthRatio and OK.healthRatio(d.car.v)
    if type(hp) == "number" then
        local on = math.floor(math.max(0, math.min(1, hp)) * #h.pills + 0.5)
        if h.shown.hp ~= on then
            h.shown.hp = on
            for k, pb in ipairs(h.pills) do
                local col = k <= on and (hp < 0.3 and { R = 1, G = 0.35, B = 0.25, A = 1 } or ui.COL.cyan) or { R = 0.05, G = 0.18, B = 0.22, A = 0.7 }
                pcall(function() pb:SetBrushColor(col) end)
            end
        end
    end
    local lines = { "RT  Gas          LT  Brake / reverse", "Left stick  Steer     Right stick  Look" }
    if d.car.tank then lines[#lines + 1] = "RB  Cannon" else lines[#lines + 1] = "Y  Headlights     RB  Drift     LB  Boost     D-right  Doors" end
    lines[#lines + 1] = "A  Hop (hold: stunt jump)     B  Horn     X  " .. (d.fp and "Outside view" or "Driver's view")
    if not d.car.tank then lines[#lines + 1] = "In the air: stick flips / spins, LB RB roll, D-right doors (Door Slam)" end
    lines[#lines + 1] = "L3  Eject     D-down (hold)  Self-destruct" .. (isCop(d.car.v) and "     D-left  Siren" or "")
    if not d.car.tank and CFG.DRIVEBY == true then lines[#lines + 1] = d.driveBy and "D-up  Drive-by off     RB  Fire" or "D-up  Drive-by (shoot from the car)" end
    lines[#lines + 1] = "R3  PK: pick up / throw     Select + A  Get out"
    local txt = table.concat(lines, "\n")
    if h.shown.ctl ~= txt then h.shown.ctl = txt; ui.setText(h.ctl, txt) end
    return true
end
local function hudLine(d)
    local nm = short(d.car.v:GetClass()):gsub("^BP_", ""):gsub("_", " ")
    local mph = CFG.SPEED_UNITS ~= "km/h"
    return string.format("DRIVING  %s   %d " .. (mph and "mph" or "km/h") .. "\nRT gas   LT brake / reverse   Left stick steer   Right stick look%s\nSelect + A  get out",
        nm, math.floor(math.abs(d.car.speed) * (mph and 0.0223694 or 0.036) + 0.5), d.car.tank and "   RB cannon" or "")
end
state.vehiclePilotAt = function(i) return driving[i] ~= nil end
state.vehicleCarOf = function(i) return driving[i] and driving[i].car and driving[i].car.v or nil end
-- (the EMP: a car's own driver and its lights off, and back)
state.vehicleDriverOff = function(v, off) return driverOff(v, off) end
state.vehicleCarLights = function(v, on) return carLights(v, on) end
state.vehicleDrivenKey = function(k) for _, d in pairs(driving) do if d.car and OK.keyOf(d.car.v) == k then return true end end return false end
-- (Swap Places on a car puts you in its driver's seat)
state.vehicleEnter = function(i, pc, pawn) if not driving[i] then enter(i, pc, pawn) end return driving[i] ~= nil end
do
    local orig = state.puppetBusy
    state.puppetBusy = function(i) return (orig and orig(i)) or driving[i] ~= nil end
end
OK.onWorldChange(function() for i in pairs(driving) do driving[i] = nil end; carTables = {}; sliding = {} end)
-- knocked cars sliding off, spinning, to a stop (moved with a sweep: walls stop them)
OK.addTickJob("carSlides", 0.0, function()
    if next(sliding) == nil then return end
    local now = os.clock()
    for k, sl in pairs(sliding) do
        local dt = math.min(0.05, now - (sl.at or now))
        sl.at = now
        local l = valid(sl.v) and locOf(sl.v)
        local sp = math.abs(sl.vx) + math.abs(sl.vy)
        if not l or sp < 25 then
            sliding[k] = nil
            -- (it sits a moment, then drives on)
            if sl.off and valid(sl.v) then local vv = sl.v; OK.later(CFG.BUMP_RESUME or 2.5, "bumpResume" .. k, function() if valid(vv) and not carTables[OK.keyOf(vv)] then pcall(driverOff, vv, false) end end) end
        elseif dt > 0 then
            local moved = true
            pcall(function() moved = sl.v:K2_SetActorLocation({ X = l.X + sl.vx * dt, Y = l.Y + sl.vy * dt, Z = l.Z }, true, {}, false) end)
            if moved == false then sl.vx, sl.vy = -sl.vx * 0.3, -sl.vy * 0.3 end
            pcall(function()
                local r = sl.v:K2_GetActorRotation()
                sl.v:K2_SetActorRotation({ Pitch = r.Pitch, Yaw = r.Yaw + (sl.spin or 0) * dt, Roll = r.Roll }, false)
            end)
            local f = math.max(0, 1 - (CFG.BUMP_FRICTION or 1.6) * dt)
            sl.vx, sl.vy, sl.spin = sl.vx * f, sl.vy * f, (sl.spin or 0) * f
        end
    end
end)

local pressed = {}
local function toggle(i, pc, pawn)
    if driving[i] then leave(i) else enter(i, pc, pawn) end
end
-- (build 353, Keaton: "difficult to puppet vehicles ... a way to designate only vehicles like
-- L3 or R3 on puppet". Puppet with L3 or R3 held takes the car, truck or tank nearest your aim
-- line within CFG.PUPPET_CAR_RANGE (60 m), and you drive it as the vehicle pilot does - the
-- pilot row needn't be on. True if one was taken)
state.vehiclePuppet = function(i, pc, pawn)
    if driving[i] then leave(i) return true end
    local cm, eye, f = nil, nil, nil
    pcall(function()
        cm = pc.PlayerCameraManager
        eye = cm:GetCameraLocation()
        local r = cm:GetCameraRotation()
        local cp = math.cos(math.rad(r.Pitch))
        f = { X = cp * math.cos(math.rad(r.Yaw)), Y = cp * math.sin(math.rad(r.Yaw)), Z = math.sin(math.rad(r.Pitch)) }
    end)
    if not (eye and f) then return false end
    local R = CFG.PUPPET_CAR_RANGE or 6000
    local best, bs = nil, nil
    for _, e in ipairs(vehiclesNear(eye, R)) do
        local l = locOf(e.v)
        if l and not isDead(e.v) then
            local wx, wy, wz = l.X - eye.X, l.Y - eye.Y, l.Z - eye.Z
            local t = wx * f.X + wy * f.Y + wz * f.Z
            if t > 0 then
                local px, py, pz = wx - f.X * t, wy - f.Y * t, wz - f.Z * t
                local off = math.sqrt(px * px + py * py + pz * pz)
                -- (within a cone: up to 6 m off the line close by, wider far off)
                local score = off / math.max(600, t * 0.25)
                if score < 1 and (not bs or score < bs) then best, bs = e.v, score end
            end
        end
    end
    if not best then
        if state.toast then pcall(state.toast, "Puppet: no vehicle where you're aiming", 2) end
        return true
    end
    enter(i, pc, pawn, best)
    if driving[i] then
        driving[i].byPuppet = true
        vlog("P%d took %s with Puppet (L3/R3)", i, short(best:GetClass()))
    end
    return true
end
if Key and Key.V then
    pcall(state.realBind or RegisterKeyBind, Key.V, { ModifierKey.CONTROL, ModifierKey.SHIFT }, function()
        ExecuteInGameThread(function()
            if pilot.mode == "Off" then return end
            local pc = OK.player1Controller()
            local pawn = valid(pc) and OK.getPawn(pc)
            if valid(pawn) then pcall(toggle, 1, pc, pawn) end
        end)
    end)
end
local lastT = os.clock()
OK.addTickJob("vehiclePilot", 0.0, function()
    local now = os.clock()
    local dt = math.min(0.1, now - lastT)
    lastT = now
    if #coasting > 0 then pcall(coastStep, dt) end
    if pilot.mode == "Off" then
        local any = false
        for i, d in pairs(driving) do if d.byPuppet then any = true else leave(i) end end
        if not any then return end
    end
    for i, pc in ipairs(controllers()) do
        if valid(pc) then
            local combo = down(pc, "Gamepad_Special_Left") and down(pc, "Gamepad_FaceButton_Bottom")
            if combo and not pressed[i] and not state.trainerOpen then
                local pawn = driving[i] and driving[i].pawn or OK.getPawn(pc)
                if valid(pawn) then pcall(toggle, i, pc, pawn) end
            end
            pressed[i] = combo
            local d = driving[i]
            if d then
                -- (the game took the vehicle back under you: an army tank was put away at the
                -- world's middle, out at sea, with Crypto still in it)
                local cl0 = valid(d.car.v) and locOf(d.car.v)
                local jumped = cl0 and d.lastGood and (math.abs(cl0.X) + math.abs(cl0.Y) < 50 or d2(cl0, d.lastGood) > (CFG.CAR_JUMP_LOST or 4000) ^ 2)
                if jumped then
                    vlog("P%d the game moved %s away (to %.0f %.0f %.0f): out of it, back where it was", i, short(d.car.v:GetClass()), cl0.X, cl0.Y, cl0.Z)
                    local back, pw = d.lastGood, d.pawn
                    leave(i)
                    if valid(pw) then pcall(function() pw:K2_SetActorLocation({ X = back.X, Y = back.Y, Z = back.Z + 200 }, false, {}, true) end) end
                elseif not valid(d.car.v) or isDead(d.car.v) then leave(i)
                else
                    if cl0 then d.lastGood = cl0 end
                    local steer = axis(pc, "Gamepad_LeftX")
                    local gas = axis(pc, "Gamepad_RightTriggerAxis")
                    local brake = axis(pc, "Gamepad_LeftTriggerAxis")
                    if gas == 0 and down(pc, "W") then gas = 1 end
                    if brake == 0 and down(pc, "S") then brake = 1 end
                    if steer == 0 then steer = (down(pc, "D") and 1 or 0) - (down(pc, "A") and 1 or 0) end
                    if now >= (d.peopleAt or 0) then
                        d.peopleAt = now + 0.5
                        -- (arcade: the car you drive takes no damage from bumps, landings or the
                        -- road - only its self-destruct blows it up)
                        if CFG.CAR_INVINCIBLE ~= false and not d.car.tank then pcall(function() OK.setRatio(OK.stat(d.car.v, "m_pHealthStat"), 1.0) end) end
                        -- (Crypto's own buttons stay off: boost, jetpack, guns; the game's own
                        -- driver stays off too: a fleeing driver turned it back on and the
                        -- wheels stopped)
                        if not (state.startPauseOn and state.startPauseOn(pc)) then pcall(function() d.pawn:DisableInput(pc) end) end
                        pcall(driverOff, d.car.v, true)
                        local cl = locOf(d.car.v)
                        local list = {}
                        for _, n in ipairs(state.wx and state.wx.npcList and state.wx.npcList() or {}) do
                            local nl = valid(n) and locOf(n)
                            if nl and cl and d2(nl, cl) < 2500 ^ 2 then list[#list + 1] = n end
                        end
                        d.car.people = list
                        -- (and the cars about, for bumping)
                        local cars = {}
                        for _, v2 in ipairs(state.wx and state.wx.carList and state.wx.carList() or {}) do
                            local vl = valid(v2) and locOf(v2)
                            if vl and cl and d2(vl, cl) < 3000 ^ 2 then cars[#cars + 1] = v2 end
                        end
                        d.car.carsNear = cars
                        -- (his jetpack's boost sound kept looping in the car: his own sounds off)
                        -- (every sound of his: his own, and those of what he carries - guns, jetpack;
                        -- an on-foot sound kept looping. Read from him, not from every sound in the
                        -- world: walking all of those can crash UE4SS)
                        if not d.mySounds then pcall(function()
                            local owners = { d.pawn }
                            pcall(function()
                                local out = {}
                                d.pawn:GetAttachedActors(out)
                                for _, a in ipairs(out) do local x = a; if type(a) == "userdata" and not valid(a) then pcall(function() x = a:get() end) end; if valid(x) then owners[#owners + 1] = x end end
                            end)
                            pcall(function() for _, w in ipairs(OK.arrayToList(d.pawn.m_pEquipmentManagerComponent.m_aWeaponList) or {}) do if valid(w) then owners[#owners + 1] = w end end end)
                            d.mySounds = {}
                            local keys = {}
                            for _, o in ipairs(owners) do keys[OK.keyOf(o)] = true end
                            for _, c in ipairs(FindAllOf("AudioComponent") or {}) do
                                local o = nil
                                pcall(function() o = c:GetOwner() end)
                                if valid(o) and keys[OK.keyOf(o)] then d.mySounds[#d.mySounds + 1] = c end
                            end
                            vlog("P%d Crypto's sound parts: %d", i, #d.mySounds)
                        end) end
                        -- (and turned right down: the shield's water sound came back again and again
                            -- with the car under water)
                        if not d.muted and d.mySounds then
                            d.muted = true
                            for _, c in ipairs(d.mySounds) do if valid(c) then pcall(function() c:SetVolumeMultiplier(0.0) end) end end
                        end
                        pcall(function()
                            local stopped = {}
                            for _, c in ipairs(d.mySounds or {}) do
                                if valid(c) then
                                    local playing = false
                                    pcall(function() playing = c:IsPlaying() end)
                                    if playing then
                                        local snd = nil
                                        pcall(function() snd = c.Sound end)
                                        stopped[#stopped + 1] = valid(snd) and (OK.shortName(snd) or "?") or "?"
                                        pcall(function() c:Stop() end)
                                    end
                                end
                            end
                            if #stopped > 0 and (d.soundLogN or 0) < 3 then d.soundLogN = (d.soundLogN or 0) + 1; vlog("P%d Crypto's sounds stopped in the car: %s", i, table.concat(stopped, ", ")) end
                        end)
                        -- (his body's animation paused while he sits unseen in the car: its footstep
                        -- and landing sounds kept playing)
                        if not d.animOff then d.animOff = true; pcall(function() d.pawn.Mesh:SetComponentTickEnabled(false) end) end
                    end
                    if not d.hudTried then d.hudTried = true; pcall(VHUD.build, i, d) end
                    local okH, up = pcall(VHUD.update, i, d, now)
                    if not (okH and up) and now >= (d.hudAt or 0) and state.toast then
                        d.hudAt = now + 0.5
                        pcall(state.toast, hudLine(d), 0.8)
                    end
                    -- the car's size changed (the trainer's vehicle size): its height off the road
                    -- and the driver's eye go with it
                    pcall(function()
                        local s = d.car.v:GetActorScale3D().X
                        if type(s) == "number" and s > 0 and math.abs(s - (d.car.scale or 1)) > 0.001 then
                            local r = s / (d.car.scale or 1)
                            d.car.lift = (d.car.lift or 0) * r
                            if d.fpLocal then d.fpLocal = { X = d.fpLocal.X * r, Y = d.fpLocal.Y * r, Z = d.fpLocal.Z * r } end
                            vlog("P%d the car's size went from x%.2f to x%.2f while driving", i, d.car.scale or 1, s)
                            d.car.scale = s
                        end
                    end)
                    -- (the doors the driver opened getting out: shut a moment after)
                    if d.doorsAt and now >= d.doorsAt then
                        d.doorsAt = (d.doorsN or 0) < 1 and now + 1.5 or nil
                        d.doorsN = (d.doorsN or 0) + 1
                        if CFG.CAR_DOORS_AUTO_CLOSE ~= false and not d.userDoors then pcall(closeDoors, d) end
                    end
                    -- (something else moving the car - PK, the saucer's beam: let it, and pick
                    -- the drive up again from where it ends up)
                    local cnow = locOf(d.car.v)
                    if cnow and d.lastPut and d2(cnow, d.lastPut) > (CFG.CAR_PUSHED_DIST or 120) ^ 2 then
                        d.extUntil = now + 0.5
                        if not d.extLogged then d.extLogged = true; vlog("P%d something else is moving the car (PK or a beam): the driving lets it", i) end
                    end
                    d.car.boost = (down(pc, "Gamepad_LeftShoulder") or down(pc, "LeftShift")) and not d.car.tank
                    d.car.drift = (down(pc, "Gamepad_RightShoulder") or down(pc, "LeftControl")) and not d.car.tank and not d.car.air
                    d.car.trickX, d.car.trickY = steer, axis(pc, "Gamepad_LeftY")
                    if d.car.trickY == 0 then d.car.trickY = (down(pc, "W") and 1 or 0) - (down(pc, "S") and 1 or 0) end
                    -- (barrel rolls in the air on LB / RB, or Q / E... Q and Z on the keyboard)
                    d.car.trickRoll = ((down(pc, "Gamepad_RightShoulder") or down(pc, "Z")) and 1 or 0) - ((down(pc, "Gamepad_LeftShoulder") or down(pc, "Q")) and 1 or 0)
                    if d.car.air then d.car.boost = false end
                    local okD, errD = true, nil
                    if d.extUntil and now < d.extUntil then
                        d.car.speed = d.car.speed * 0.9
                        pcall(function() d.car.yaw = d.car.v:K2_GetActorRotation().Yaw end)
                    else
                        d.extUntil = nil
                        okD, errD = pcall(drive, d.car, dt, steer, gas, brake)
                    end
                    d.lastPut = locOf(d.car.v)
                    if not okD and not d.errLogged then d.errLogged = true; vlog("P%d driving failed: %s", i, tostring(errD)) end
                    d.reportN = d.reportN or 0
                    if now >= (d.stuckAt or 0) then
                        d.stuckAt = now + 2
                        local cl0 = locOf(d.car.v)
                        if cl0 and d.lastAt and math.abs(d.car.speed) > 600 and now - d.lastT > 1.5 then
                            local went = math.sqrt((cl0.X - d.lastAt.X) ^ 2 + (cl0.Y - d.lastAt.Y) ^ 2)
                            if went < 150 and not d.stuckLogged then
                                d.stuckLogged = true
                                vlog("P%d %s: speed %.0f but only %.0f cm moved in %.1f s (%d of its parts' own updates were off)", i, short(d.car.v:GetClass()), d.car.speed, went, now - d.lastT, #(d.ticks or {}))
                            end
                        end
                        d.lastAt, d.lastT = cl0, now
                    end
                    if d.reportN < 6 and now >= (d.reportAt or 0) then
                        d.reportAt = now + 2
                        d.reportN = d.reportN + 1
                        local cl = locOf(d.car.v)
                        vlog("P%d drive: gas %.2f brake %.2f steer %.2f | speed %.0f | blocked %d | air %s | at %s",
                            i, gas, brake, steer, d.car.speed, d.car.blocked or 0, tostring(d.car.air),
                            cl and string.format("%.0f %.0f %.0f", cl.X, cl.Y, cl.Z) or "?")
                    end
                    -- camera behind, the right stick looks around
                    local lx, ly = axis(pc, "Gamepad_RightX"), axis(pc, "Gamepad_RightY")
                    if d.car.tank then
                        d.aimYaw = (d.aimYaw or d.car.yaw) + lx * (CFG.TANK_AIM_SPEED or 90) * dt
                        d.look = ((d.aimYaw - d.car.yaw + 540) % 360) - 180
                    else
                        d.look = (d.look or 0) + lx * 120 * dt
                        if math.abs(lx) < 0.1 then d.look = d.look * (1 - math.min(1, 2 * dt)) end
                    end
                    d.pitch = math.max(-45, math.min(10, d.pitch - ly * 60 * dt * (CFG.VEHICLE_LOOK_INVERT and -1 or 1)))
                    d.btn = d.btn or {}
                    local function tap(k) local on = down(pc, k); local e2 = on and not d.btn[k]; d.btn[k] = on; return e2 end
                    local sel = down(pc, "Gamepad_Special_Left")
                    -- A: a hop (over what's in the way)
                    -- (held a moment and let go: a stunt jump, high enough for flips)
                    local aOn = down(pc, "Gamepad_FaceButton_Bottom")
                    if aOn and not d.aWas then d.aAt = now end
                    if not aOn and d.aWas and d.aAt and not sel and not d.car.air and now >= (d.hopAt or 0) then
                        local held = now - d.aAt
                        d.hopAt = now + 0.8
                        d.car.air = true
                        d.car.vz = held >= (CFG.CAR_STUNT_HOLD or 0.35) and (CFG.CAR_STUNT_JUMP or 1500) or (CFG.CAR_HOP or 750)
                        if held >= (CFG.CAR_STUNT_HOLD or 0.35) and state.toast then pcall(state.toast, "Stunt jump: the left stick flips and rolls", 1.5) end
                    end
                    d.aWas = aOn
                    d.btn["Gamepad_FaceButton_Bottom"] = aOn
                    -- B: the horn
                    if tap("Gamepad_FaceButton_Right") then
                        if not d.hornCue then pcall(function()
                            for _, cue in ipairs(FindAllOf("SoundCue") or {}) do
                                if valid(cue) and OK.nameOf(cue):lower():find("vehicle_horn", 1, true) then d.hornCue = cue break end
                            end
                        end) end
                        local hl = locOf(d.car.v)
                        if d.hornCue and hl then pcall(function() OK.getStatics():PlaySoundAtLocation(OK.getWorld(), d.hornCue, hl, { Pitch = 0, Yaw = 0, Roll = 0 }, 1.0, 1.0, 0, nil, nil, nil) end)
                        elseif not d.hornMiss then d.hornMiss = true; vlog("no horn sound loaded yet") end
                    end
                    -- D-pad up (or G): DRIVE-BY - Crypto's own gun out of the window, RB fires it
                    -- where the camera looks. Seen by everyone the moment it's on.
                    local kbG = down(pc, "G")
                    local gEdge = kbG and not d.btn.kbG
                    d.btn.kbG = kbG
                    if (tap("Gamepad_DPad_Up") or gEdge) and not d.car.tank and CFG.DRIVEBY == true then
                        d.driveBy = not d.driveBy
                        pcall(function() d.pawn:SetActorHiddenInGame(not d.driveBy) end)
                        pcall(function() d.pawn.Mesh:SetComponentTickEnabled(d.driveBy) end)
                        -- (up through the roof like a sunroof gunner: where he stood when he got in,
                        -- shots went into the car itself)
                        pcall(function()
                            if d.driveBy then
                                if not d.driveRel0 then local r0 = d.pawn.RootComponent.RelativeLocation; d.driveRel0 = { X = r0.X, Y = r0.Y, Z = r0.Z } end
                                local o, e = {}, {}
                                d.car.v:GetActorBounds(true, o, e)
                                d.pawn:K2_SetActorLocation({ X = o.X, Y = o.Y, Z = o.Z + e.Z + (CFG.DRIVEBY_ABOVE or 60) }, false, {}, true)
                            elseif d.driveRel0 then
                                local r = d.driveRel0
                                d.pawn:K2_SetActorRelativeLocation({ X = r.X, Y = r.Y, Z = r.Z }, false, {}, true)
                            end
                        end)
                        if d.driveBy then
                            pcall(function()
                                local eq = d.pawn.m_pEquipmentManagerComponent
                                local w = eq:GetCurrentWeapon()
                                if not valid(w) then w = OK.arrayToList(eq:GetCurrentWeapons())[1] end
                                d.driveGun = valid(w) and w or nil
                                if d.driveGun then pcall(function() d.driveGun:SetActorHiddenInGame(false) end) end
                            end)
                        elseif valid(d.driveGun) then
                            pcall(function() d.driveGun:SetRequestWeaponFire(false) end)
                        end
                        if state.toast then pcall(state.toast, d.driveBy and ("Drive-by: RB fires" .. (d.driveGun and "" or " (no gun in hand)") .. " - everyone can see you") or "Drive-by off", 2) end
                        vlog("P%d drive-by %s (%s)", i, d.driveBy and "on" or "off", d.driveGun and short(d.driveGun:GetClass()) or "no gun")
                    end
                    if d.driveBy then
                        -- (his own gun is put away in the car, and when held it aimed into the car:
                        -- the shots are a soldier's gun fired by the mod, from Crypto on the roof
                        -- straight to where the camera looks, passing through the car and him)
                        local cam = nil
                        pcall(function() cam = pc.PlayerCameraManager end)
                        pcall(function()
                            local cr = cam:GetCameraRotation()
                            d.pawn:K2_SetActorRotation({ Pitch = 0, Yaw = cr.Yaw, Roll = 0 }, false)
                        end)
                        if valid(d.driveGun) then pcall(function() d.driveGun:SetActorHiddenInGame(false) end) end
                        local fire = down(pc, "Gamepad_RightShoulder") or down(pc, "LeftMouseButton")
                        if fire and now >= (d.dbShotAt or 0) and state.shootAt then
                            d.dbShotAt = now + (CFG.DRIVEBY_GAP or 0.12)
                            if not d.dbGun and state.npcGuns then
                                local pick, any = nil, nil
                                for name in pairs(state.npcGuns) do
                                    if not name:find("Boss", 1, true) then
                                        any = any or name
                                        for _, w in ipairs({ CFG.DRIVEBY_GUN or "Tommy", "MachineGun", "Machinegun", "SMG", "Rifle" }) do
                                            if name:find(w, 1, true) then pick = pick or name end
                                        end
                                    end
                                end
                                d.dbGun = pick or any
                                vlog("P%d drive-by gun: %s", i, tostring(d.dbGun))
                            end
                            pcall(function()
                                local cl, f = cam:GetCameraLocation(), cam:GetActorForwardVector()
                                local pl = d.pawn:K2_GetActorLocation()
                                local from = { X = pl.X + f.X * 60, Y = pl.Y + f.Y * 60, Z = pl.Z + 40 }
                                local reach = CFG.DRIVEBY_REACH or 9000
                                local to = { X = cl.X + f.X * reach, Y = cl.Y + f.Y * reach, Z = cl.Z + f.Z * reach }
                                local hit = state.aimHit and state.aimHit(pc, d.pawn, reach)
                                -- (only a hit well past the car counts: the camera's line can catch the car's own roof)
                                if hit and ((hit.X - pl.X) ^ 2 + (hit.Y - pl.Y) ^ 2) > 600 ^ 2 then to = hit end
                                state.gunSkipSet = { d.car.v, d.pawn }
                                if d.dbGun then state.shootAt(d.dbGun, from, to, d.pawn, nil, nil) end
                                state.gunSkipSet = nil
                            end)
                        end
                    end
                    -- L3 (or E): the ejector seat - Crypto shot up out of it, the car rolls on
                    local kbE = down(pc, "E")
                    local eEdge = kbE and not d.btn.kbE
                    d.btn.kbE = kbE
                    if (tap("Gamepad_LeftThumbstick") or eEdge) and state.vehicleEject then
                        pcall(state.vehicleEject, i, false)
                        return
                    end
                    -- D-pad down held a second (or hold X on the keyboard... no: hold Delete): self-destruct
                    local sdOn = down(pc, "Gamepad_DPad_Down") or down(pc, "Delete")
                    if sdOn then
                        d.sdAt = d.sdAt or now
                        if now - d.sdAt >= (CFG.CAR_SELF_DESTRUCT_HOLD or 1.0) and state.vehicleEject then
                            pcall(state.vehicleEject, i, true)
                            return
                        end
                        if not d.sdWarned and now - d.sdAt > 0.15 then d.sdWarned = true; if state.toast then pcall(state.toast, "Self-destruct: keep holding...", 1.0) end end
                    else d.sdAt, d.sdWarned = nil, nil end
                    -- D-pad left (or N): the siren, on cop cars
                    local kbN = down(pc, "N")
                    local nEdge = kbN and not d.btn.kbN
                    d.btn.kbN = kbN
                    if (tap("Gamepad_DPad_Left") or nEdge) then
                        if not isCop(d.car.v) then
                            if state.toast then pcall(state.toast, "No siren on this one", 1.2) end
                        elseif valid(d.siren) then state.sirenOff(d); if state.toast then pcall(state.toast, "Siren off", 1.0) end
                        else
                            local okS = sirenOn(d)
                            if state.toast then pcall(state.toast, okS and "Siren on" or "Siren on (its sound isn't loaded yet: a cop car has to use its siren once)", 1.5) end
                        end
                    end
                    -- (siren on: people ahead get out of the way)
                    if valid(d.siren) and state.runAway and now >= (d.sirenScareAt or 0) then
                        d.sirenScareAt = now + 1.0
                        local cl = locOf(d.car.v)
                        for _, n in ipairs(d.car.people or {}) do
                            local nl = valid(n) and locOf(n)
                            if nl and cl and d2(nl, cl) < (CFG.SIREN_SCARE or 1500) ^ 2 then pcall(state.runAway, n, cl, 3) end
                        end
                    end
                    -- Y (or L): the headlights
                    local kbL = down(pc, "L")
                    local lEdge = kbL and not d.btn.kbL
                    d.btn.kbL = kbL
                    if (tap("Gamepad_FaceButton_Top") or lEdge) and not d.car.tank then
                        local e = carLit[OK.keyOf(d.car.v)]
                        local on = not (e and e.on)
                        pcall(carLights, d.car.v, on)
                        if state.toast then pcall(state.toast, on and "Headlights on" or "Headlights off", 1.2) end
                    end
                    -- RB (or K): shut the doors
                    local kbK = down(pc, "K")
                    local kEdge = kbK and not d.btn.kbK
                    d.btn.kbK = kbK
                    if kEdge and not d.car.tank and not d.driveBy and not d.car.air then
                        local n = 0
                        if d.doorsOpen then n = closeDoors(d) else n = openDoors(d) end
                        d.car.doorsOpen = d.doorsOpen; d.userDoors = true
                        if state.toast then pcall(state.toast, n == 0 and "No doors on this one" or (d.doorsOpen and "Doors open" or "Doors shut"), 1.0) end
                    end
                    -- (in the air RB is a barrel roll; the doors on Y + RB... kept simple: the doors
                    -- slam in the air with D-pad right - open, then shut, for the Door Slam)
                    if d.car.air and tap("Gamepad_DPad_Right") and not d.car.tank then
                        if d.doorsOpen then closeDoors(d); if d.car.doorsAir then d.car.doorSlam = true end
                        else openDoors(d); d.car.doorsAir = true end
                        d.car.doorsOpen = d.doorsOpen; d.userDoors = true
                    elseif not d.car.air and tap("Gamepad_DPad_Right") and not d.car.tank then
                        if d.doorsOpen then closeDoors(d) else openDoors(d) end
                        d.car.doorsOpen = d.doorsOpen; d.userDoors = true
                    end
                    -- X: the driver's own view, from behind the wheel
                    if tap("Gamepad_FaceButton_Left") then
                        d.fp = not d.fp
                        -- (in the driver's view, any body baked into the car is hidden: the view was
                        -- inside a driver's head)
                        if d.bodies == nil then
                            d.bodies = {}
                            for _, c in ipairs(compsOf(d.car.v, "/Script/Engine.SkeletalMeshComponent", "SkeletalMeshComponent")) do
                                local main = false
                                pcall(function() main = OK.keyOf(c) == OK.keyOf(d.car.v.m_pMesh) end)
                                if not main then d.bodies[#d.bodies + 1] = c end
                            end
                            vlog("P%d driver's view: %d other body part(s) in the car", i, #d.bodies)
                        end
                        for _, c in ipairs(d.bodies) do if valid(c) then pcall(function() c:SetVisibility(not d.fp, true) end) end end
                    end
                    -- a tank wrecks what it drives into (other tanks aside), and isn't hurt by it
                    if d.car.tank and now >= (d.ramAt or 0) and math.abs(d.car.speed) > (CFG.TANK_RAM_SPEED or 150) and state.wheelCars and state.wheelWreck then
                        d.ramAt = now + 0.2
                        local tl = locOf(d.car.v)
                        for _, v2 in ipairs(state.wheelCars() or {}) do
                            if valid(v2) and OK.keyOf(v2) ~= OK.keyOf(d.car.v) and not OK.nameOf(v2:GetClass()):find("Tank", 1, true) then
                                local l2 = locOf(v2)
                                if tl and l2 and d2(l2, tl) < (CFG.TANK_RAM_REACH or 480) ^ 2 and not isDead(v2) then
                                    pcall(state.wheelWreck, v2, d.pawn)
                                    if not d.ramLogged then d.ramLogged = true; vlog("P%d tank rammed %s", i, short(v2:GetClass())) end
                                end
                            end
                        end
                    end
                    local c = locOf(d.car.v)
                    if c and d.cam then
                        local yaw = d.car.yaw + d.look
                        -- (the camera stands back as far as the car is big: a toy car was a dot, a
                        -- giant one filled the screen)
                        local sc = math.max(0.35, math.min(12, d.car.scale or 1))
                        local back = (d.car.tank and 1100 or 850) * sc
                        local ry, rp = math.rad(yaw), math.rad(d.pitch)
                        local camL = { X = c.X - math.cos(ry) * math.cos(rp) * back, Y = c.Y - math.sin(ry) * math.cos(rp) * back, Z = c.Z + 280 * sc - math.sin(rp) * back }
                        -- (a person hit: a short jolt)
                        local since = now - (d.car.bumpAt or -10)
                        if since < 0.25 then
                            local j = (1 - since / 0.25) * (CFG.RUNOVER_JOLT or 22)
                            camL.Z = camL.Z + math.sin(since * 60) * j
                            camL.X = camL.X + math.cos(since * 47) * j * 0.5
                        end
                        if d.fp then
                            local cy = math.rad(d.car.yaw)
                            local fwd, side, up = CFG.FP_FORWARD or (d.car.tank and 60 or -10), CFG.FP_SIDE or (d.car.tank and 0 or -40), CFG.FP_UP or (d.car.tank and 300 or 175)
                            if d.fpLocal and not CFG.FP_UP then fwd, side, up = d.fpLocal.X, d.fpLocal.Y, d.fpLocal.Z end
                            camL = { X = c.X + math.cos(cy) * fwd - math.sin(cy) * side, Y = c.Y + math.sin(cy) * fwd + math.cos(cy) * side, Z = c.Z + up }
                        end
                        pcall(function() d.cam:K2_SetActorLocation(camL, false, {}, true) end)
                        -- (the driver's view looks out level through the windscreen)
                        pcall(function() d.cam:K2_SetActorRotation({ Pitch = d.pitch + (d.fp and (CFG.FP_PITCH or 12) or 0), Yaw = yaw, Roll = 0 }, false) end)
                    end
                    -- a tank: the turret turns with the view, the cannon fires its own shell where
                    -- the camera looks (from well out past the barrel: fired behind, it hit the tank)
                    if d.car.tank and c then
                        -- the turret turns toward the aim at its own pace, and the shell leaves where
                        -- the turret points (the head looked elsewhere)
                        local want = d.car.yaw + d.look
                        d.turYaw = d.turYaw or d.car.yaw
                        local diff = ((want - d.turYaw + 540) % 360) - 180
                        local stepT = (CFG.TANK_TURRET_SPEED or 140) * dt
                        d.turYaw = d.turYaw + math.max(-stepT, math.min(stepT, diff))
                        local aimYaw = d.turYaw
                        if d.turret then pcall(function()
                            -- (the posed model the tracks use, when there is one: the turret didn't
                            -- turn on the other one)
                            local mesh = valid(d.car.poseMesh) and d.car.poseMesh or d.car.v.m_pMesh
                            if not d.turretOff then
                                local b0 = mesh:GetBoneRotationByName(FName(d.turret), 0)
                                d.turretOff = { P = b0.Pitch, Y = b0.Yaw - d.car.yaw, R = b0.Roll }
                                vlog("P%d tank turret on %s (its yaw %.0f, the tank's %.0f)", i, OK.shortName(mesh) or "?", b0.Yaw, d.car.yaw)
                            end
                            local o = d.turretOff
                            mesh:SetBoneRotationByName(FName(d.turret), { Pitch = d.car.pitch or 0, Yaw = aimYaw + o.Y, Roll = o.R }, 0)
                        end) end
                        local ay, ap = math.rad(aimYaw), math.rad(d.pitch + (CFG.TANK_AIM_UP or 12))
                        local dir = { X = math.cos(ay) * math.cos(ap), Y = math.sin(ay) * math.cos(ap), Z = math.sin(ap) }
                        local base = { X = c.X, Y = c.Y, Z = c.Z + (CFG.TANK_GUN_UP or 230) }
                        local from = { X = base.X + dir.X * (CFG.TANK_GUN_OUT or 650), Y = base.Y + dir.Y * (CFG.TANK_GUN_OUT or 650), Z = base.Z + dir.Z * (CFG.TANK_GUN_OUT or 650) }
                        local to = { X = from.X + dir.X * 12000, Y = from.Y + dir.Y * 12000, Z = from.Z + dir.Z * 12000 }
                        -- the tank's own turret aiming (the game's AI tanks turn theirs this way): told
                        -- where to aim, it turns the real turret itself
                        if CFG.TANK_NATIVE_AIM ~= false then pcall(function()
                            local ti = d.car.v.m_tankInfo
                            if not d.tankInfoLogged then
                                d.tankInfoLogged = true
                                local mode, yw = "?", "?"
                                pcall(function() mode = tostring(ti.m_eAimingMode) end)
                                pcall(function() yw = tostring(ti.m_yaw) end)
                                vlog("P%d tank aiming: mode %s, yaw %s, gun socket %s", i, mode, yw, tostring((function() local n = "?"; pcall(function() n = d.car.v.m_strWeaponSocketName:ToString() end); return n end)()))
                            end
                            ti.m_vTargetLocation = { X = to.X, Y = to.Y, Z = to.Z }
                        end) end
                        -- the shell leaves from the gun's own muzzle along the barrel, wherever the
                        -- barrel really points (it went off to one side of where the gun showed)
                        pcall(function()
                            local mesh = d.car.v.m_pMesh
                            local sock = d.car.v.m_strWeaponSocketName
                            local sl = mesh:GetSocketLocation(sock)
                            local sr = mesh:GetSocketRotation(sock)
                            if sl and type(sl.X) == "number" and (sl.X ~= 0 or sl.Y ~= 0) and CFG.TANK_FROM_MUZZLE ~= false then
                                local my, mp = math.rad(sr.Yaw), math.rad(sr.Pitch)
                                local md = { X = math.cos(my) * math.cos(mp), Y = math.sin(my) * math.cos(mp), Z = math.sin(mp) }
                                -- (the barrel's yaw, the view's pitch: the gun barely lifts)
                                local mdir = { X = math.cos(my) * math.cos(ap), Y = math.sin(my) * math.cos(ap), Z = math.sin(ap) }
                                if CFG.TANK_MUZZLE_PITCH == true then mdir = md end
                                from = { X = sl.X + mdir.X * 80, Y = sl.Y + mdir.Y * 80, Z = sl.Z + mdir.Z * 80 }
                                to = { X = from.X + mdir.X * 12000, Y = from.Y + mdir.Y * 12000, Z = from.Z + mdir.Z * 12000 }
                                if not d.muzzleLogged then d.muzzleLogged = true; vlog("P%d tank: shells from its muzzle (barrel yaw %.0f, view yaw %.0f)", i, sr.Yaw, aimYaw) end
                            end
                        end)
                        -- (prototype crosshair 4 where the shell lands, only while you drive it
                        -- and outside cutscenes, like the mod's other reticles)
                        if state.texMarkerAt then
                            local hit = nil
                            pcall(function()
                                local h = {}
                                local okT = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):LineTraceSingle(OK.getWorld(), from, to, 0, false, { d.car.v, d.pawn }, 0, h, true,
                                    { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
                                local hp = h.ImpactPoint or h.Location
                                if okT and hp and type(hp.X) == "number" and (hp.X ~= 0 or hp.Y ~= 0) then hit = { X = hp.X, Y = hp.Y, Z = hp.Z } end
                            end)
                            if hit then hit.Z = hit.Z - (CFG.TANK_RETICLE_DROP or 120) end
                            local cut = state.inCutscene and state.inCutscene(pc)
                            if cut then pcall(state.texMarkerHide, "tankAim" .. i)
                            else pcall(state.texMarkerAt, "tankAim" .. i, pc, CFG.TANK_RETICLE or "Crosshair_GRD_Ion_Detonator", hit or { X = from.X + dir.X * 6000, Y = from.Y + dir.Y * 6000, Z = from.Z + dir.Z * 6000 }, CFG.TANK_RETICLE_SIZE or 64, nil) end
                        end
                        if (down(pc, "Gamepad_RightShoulder") or down(pc, "LeftMouseButton")) and now >= d.fireAt and state.fireProjectile then
                            d.fireAt = now + (CFG.TANK_FIRE_EVERY or 1.2)
                            local cls = StaticFindObject("/Game/Blueprints/Projectiles/BP_ProjectileBullet_Tank.BP_ProjectileBullet_Tank_C")
                            if valid(cls) then
                                local okF, pr = pcall(state.fireProjectile, cls, from, to, d.pawn, CFG.TANK_SHELL_SPEED or 6000, 0)
                                if okF and pr then
                                    pcall(function() pr:K2_GetRootComponent():IgnoreActorWhenMoving(d.car.v, true) end)
                                    local last, t0s, tank, by = from, now, d.car.v, d.pawn
                                    local function boom(at)
                                        if state.wheelBlast then pcall(state.wheelBlast, at, by, CFG.TANK_BLAST_RADIUS or 750, OK.keyOf(tank)) end
                                        if CFG.TANK_SHELL_BOOM == true and state.wheelBoom then pcall(state.wheelBoom, at, by) end
                                    end
                                    state.tankShells = state.tankShells or {}
                                    state.tankShells[#state.tankShells + 1] = { pr = pr, last = last, t0 = t0s, boom = boom }
                                end
                            elseif not d.noShell then d.noShell = true; vlog("the tank's shell isn't loaded") end
                        end
                    end
                end
            end
        end
    end
end)

-- tank shells in flight: where one ends (hit, gone or after 4 s), its blast
OK.addTickJob("tankShells", 0.0, function()
    local list = state.tankShells
    if not list or #list == 0 then return end
    for k = #list, 1, -1 do
        local e = list[k]
        local gone = not valid(e.pr)
        if not gone then
            local okH, h = pcall(function() return e.pr.bHidden end)
            gone = okH and h == true
            local l = locOf(e.pr)
            if l then e.last = l end
        end
        if gone or os.clock() - e.t0 > 4 then
            table.remove(list, k)
            pcall(e.boom, e.last)
        end
    end
end)
OK.onWorldChange(function() state.tankShells = {} end)

-- ENEMY TANKS FIGHT YOUR TANK: soldiers shot at a player's tank but the game's own tanks never
-- did (they look for the player on foot). A crewed tank near a player's tank, with a clear
-- line to it, turns its turret onto it and fires a shell now and then - a little off at first,
-- closer the longer it keeps shooting. A shell landing near the player's tank hurts the driver.
state.tankFoes = state.tankFoes or { mode = "On" }
OK.addTickJob("tankFoes", 0.1, function()
    if state.tankFoes.mode ~= "On" then return end
    local mine = {}
    for i, d in pairs(driving) do
        if d.car and d.car.tank and valid(d.car.v) then mine[#mine + 1] = { i = i, d = d, l = locOf(d.car.v) } end
    end
    if #mine == 0 then return end
    state.tankFoeSeen = state.tankFoeSeen or {}
    local now = os.clock()
    local range = CFG.TANK_FOE_RANGE or 9000
    for _, m in ipairs(mine) do
        if m.l then
            for _, e in ipairs(vehiclesNear(m.l, range)) do
                local v = e.v
                local k = OK.keyOf(v)
                if isTank(v) and not carTables[k] and not isDead(v) then
                    local f = state.tankFoeSeen[k]
                    if not f then
                        local crew = false
                        pcall(function() local c = v:GetController(); crew = valid(c) end)
                        if not crew then pcall(function() local c = v.Controller; crew = valid(c) end) end
                        if CFG.TANK_FOE_NEEDS_CREW == false then crew = true end
                        f = { crew = crew, fireAt = now + 2 + math.random() * 2, shots = 0 }
                        state.tankFoeSeen[k] = f
                        vlog("enemy tank %s %.0f m away: %s", short(v:GetClass()), math.sqrt(e.d) / 100, crew and "crewed - it fights your tank" or "no crew - left alone")
                    end
                    if f.crew then
                        local aim = { X = m.l.X, Y = m.l.Y, Z = m.l.Z + 120 }
                        pcall(function() v.m_tankInfo.m_vTargetLocation = aim end)
                        if now >= f.fireAt then
                            f.fireAt = now + (CFG.TANK_FOE_EVERY or 4.5) + math.random() * 2
                            local from = nil
                            pcall(function()
                                local mesh = v.m_pMesh
                                local sl = mesh:GetSocketLocation(v.m_strWeaponSocketName)
                                if sl and (sl.X ~= 0 or sl.Y ~= 0) then from = { X = sl.X, Y = sl.Y, Z = sl.Z } end
                            end)
                            local vl = locOf(v)
                            if not from and vl then from = { X = vl.X, Y = vl.Y, Z = vl.Z + 230 } end
                            -- (only with the turret near enough on target and a clear line)
                            local clear = false
                            if from then
                                local dx, dy, dz = aim.X - from.X, aim.Y - from.Y, aim.Z - from.Z
                                local dl = math.sqrt(dx * dx + dy * dy + dz * dz)
                                from = { X = from.X + dx / dl * 120, Y = from.Y + dy / dl * 120, Z = from.Z + dz / dl * 120 }
                                pcall(function()
                                    local h = {}
                                    local hitAny = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):LineTraceSingle(OK.getWorld(), from, aim, 0, false, { v, m.d.car.v, m.d.pawn }, 0, h, true,
                                        { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
                                    clear = not hitAny
                                end)
                            end
                            if clear and state.fireProjectile then
                                local cls = StaticFindObject("/Game/Blueprints/Projectiles/BP_ProjectileBullet_Tank.BP_ProjectileBullet_Tank_C")
                                if valid(cls) then
                                    f.shots = f.shots + 1
                                    local miss = (CFG.TANK_FOE_MISS or 450) * math.max(0.25, 1 - f.shots * 0.2)
                                    local to = { X = aim.X + (math.random() * 2 - 1) * miss, Y = aim.Y + (math.random() * 2 - 1) * miss, Z = aim.Z - 60 }
                                    local okF, pr = pcall(state.fireProjectile, cls, from, to, v, CFG.TANK_SHELL_SPEED or 6000, 0)
                                    if okF and pr then
                                        pcall(function() pr:K2_GetRootComponent():IgnoreActorWhenMoving(v, true) end)
                                        local target, driver = m.d.car.v, m.d.pawn
                                        local function boom(at)
                                            local tl = valid(target) and locOf(target)
                                            if tl and at and d2(tl, at) < (CFG.TANK_FOE_HURT_REACH or 600) ^ 2 and valid(driver) and state.gameDamage then
                                                pcall(state.gameDamage, driver, CFG.TANK_FOE_HURT or 60, v)
                                            end
                                            if state.wheelBlast then pcall(state.wheelBlast, at, v, (CFG.TANK_BLAST_RADIUS or 750) * 0.6, OK.keyOf(target)) end
                                        end
                                        state.tankShells = state.tankShells or {}
                                        state.tankShells[#state.tankShells + 1] = { pr = pr, last = from, t0 = now, boom = boom }
                                        if f.shots == 1 then vlog("enemy tank fires at P%d's tank", m.i) end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end)
OK.onWorldChange(function() state.tankFoeSeen = {} end)

------------------------------------------------------------------------------------------
-- Driving unseen: while a player drives, the people around don't count them (the game's
-- own "invisible" state, as the trainer's "NPCs ignore you"), and the alert doesn't climb
-- from just driving around. "Unless you run people over": running someone over lets the
-- game raise it as normal for a while.
------------------------------------------------------------------------------------------
local stealth = { mode = "Hidden unless you run people over" }
local VOCLS = nil
local function setUnseen(pawn, on)
    local inv = OK.stat and OK.stat(pawn, "m_pIsInvisibleStat")
    if inv then
        pcall(function() inv:SetValue(on, true, true, false) end)
        pcall(function() inv:SetValue(on) end)
        pcall(function() inv.m_bValue = on end)
    end
    local ai = OK.subObj(pawn, "m_pAITargetComponent")
    if ai then if on then pcall(function() ai:Deactivate() end) else pcall(function() ai:Activate(true) end) end end
end
local function alertMgr()
    local gs = FindFirstOf("GameStateBase")
    local ok, mgr = pcall(function() return gs:GetAlertSystemManager() end)
    return ok and valid(mgr) and mgr or nil
end
OK.addTickJob("vehicleStealth", 0.25, function()
    local any = false
    for i, d in pairs(driving) do
        any = true
        -- (a tank is never hidden: people see and react to you as on foot; CFG.TANK_HIDDEN = true hides it too)
        local hide = stealth.mode ~= "Seen as normal" and not (d.car.tank and CFG.TANK_HIDDEN ~= true) and not d.driveBy
        local ranRecently = d.car.ranOver and os.clock() - d.car.ranOver < (CFG.RUNOVER_SEEN_FOR or 20)
        if stealth.mode == "Hidden unless you run people over" and ranRecently then hide = false end
        if hide ~= d.unseen then
            d.unseen = hide; pcall(setUnseen, d.pawn, hide); vlog("P%d driving %s", i, hide and "unseen" or "seen")
            if not hide and state.vehicleHushOff then pcall(state.vehicleHushOff, d) end
        end
        -- (people near the car kept shouting about aliens while you were hidden in it: their
        -- voice part is quietened while they're near, and given back after)
        if hide and CFG.CAR_HUSH_PEOPLE ~= false then pcall(function()
            VOCLS = VOCLS or StaticFindObject("/Script/BFGCore.BFGActorComponent_NPCBehaviorVO")
            d.hushed = d.hushed or {}
            local states = {}
            for _, n in ipairs(d.car.people or {}) do
                local k = valid(n) and OK.keyOf(n)
                if k and not d.hushed[k] then
                    local c = n:GetComponentByClass(VOCLS)
                    if valid(c) then
                        local st = nil
                        pcall(function() st = c.m_currentAIState end)
                        if st and st ~= 0 then states[#states + 1] = tostring(st) end
                        pcall(function() c:Deactivate() end)
                        pcall(function() c:SetComponentTickEnabled(false) end)
                        d.hushed[k] = c
                    end
                end
            end
            if #states > 0 and (d.hushLogN or 0) < 3 then d.hushLogN = (d.hushLogN or 0) + 1; vlog("P%d hidden in the car: %d nearby people quietened (their states: %s)", i, #states, table.concat(states, " ")) end
        end) end
        -- the alert held where it was when they got in (it can still fall)
        local mgr = alertMgr()
        if mgr then
            local okC, cur = pcall(function() return mgr:GetCurrentResponseLevelIndex() end)
            if okC and type(cur) == "number" then
                if d.level0 == nil then d.level0 = cur end
                if hide and cur > d.level0 then pcall(function() mgr:SetResponseLevelIndex(d.level0, false) end) end
                if cur < d.level0 then d.level0 = cur end
            end
        end
    end
    if not any then stealth.lastAny = false end
end)
state.vehicleHushOff = function(d)
    for _, c in pairs(d.hushed or {}) do
        if valid(c) then pcall(function() c:Activate(true) end); pcall(function() c:SetComponentTickEnabled(true) end) end
    end
    d.hushed = {}
end
state.vehicleUnseenOff = function(i, d) if d and d.unseen and valid(d.pawn) and state.trIgnore ~= "On" then pcall(setUnseen, d.pawn, false) end end

------------------------------------------------------------------------------------------
-- Traffic off the rules
------------------------------------------------------------------------------------------
local traffic = { mode = "Normal" }
local wild = {}   -- [key] = car
OK.onWorldChange(function() wild = {} end)
-- while anyone drives: the world's far detail kept (things far off swapped their detail back
-- and forth as the car went along). Put back when nobody drives.
do
    local lodOn = false
    local function cmd(c) pcall(function() StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):ExecuteConsoleCommand(OK.getWorld(), c, nil) end) end
    OK.addTickJob("carViewDistance", 0.5, function()
        if CFG.CAR_VIEW_DISTANCE == false then return end
        local any = next(driving) ~= nil
        if any and not lodOn then
            lodOn = true
            cmd("r.ViewDistanceScale " .. tostring(CFG.CAR_VIEW_DISTANCE or 3))
            cmd("r.StaticMeshLODDistanceScale " .. tostring(CFG.CAR_LOD_SCALE or 0.5))
            cmd("r.LandscapeLODDistributionScale " .. tostring(CFG.CAR_LANDSCAPE_LOD or 2))
            vlog("driving: far detail kept (view distance x%s)", tostring(CFG.CAR_VIEW_DISTANCE or 3))
        elseif not any and lodOn then
            lodOn = false
            cmd("r.ViewDistanceScale 1"); cmd("r.StaticMeshLODDistanceScale 1"); cmd("r.LandscapeLODDistributionScale 1")
        end
    end)
end
local function releaseTraffic()
    for k, car in pairs(wild) do if valid(car.v) then driverOff(car.v, false) end wild[k] = nil end
end
OK.addTickJob("trafficWild", 0.0, function()
    if traffic.mode == "Normal" then if next(wild) then releaseTraffic() end return end
    local now = os.clock()
    -- (20 times a second is plenty for them: every frame cost up to 170 ms a second)
    if now < (traffic.stepAt or 0) then return end
    traffic.stepAt = now + 0.05
    local pcs = controllers()
    local players = {}
    for _, pc in ipairs(pcs) do local pw = OK.getPawn(pc); local l = valid(pw) and locOf(pw); if l then players[#players + 1] = { pw = pw, l = l } end end
    if #players == 0 then return end
    -- the cars near the players join in (a few at a time), and leave when far
    if now >= (traffic.scanAt or 0) then
        traffic.scanAt = now + 3
        local mine = {}
        for _, d in pairs(driving) do mine[OK.keyOf(d.car.v)] = true end
        local count = 0
        for _ in pairs(wild) do count = count + 1 end
        for _, p in ipairs(players) do
            for _, e in ipairs(vehiclesNear(p.l, CFG.WILD_RANGE or 6000)) do
                local k = OK.keyOf(e.v)
                if not wild[k] and not mine[k] and count < (CFG.WILD_MAX or 8) and not isDead(e.v) then
                    driverOff(e.v, true)
                    local car = newCar(e.v)
                    car.speed = 800
                    car.turnAt = 0
                    wild[k] = car
                    count = count + 1
                end
            end
        end
        for k, car in pairs(wild) do
            local l = valid(car.v) and locOf(car.v)
            local near = false
            if l then for _, p in ipairs(players) do if d2(l, p.l) < (CFG.WILD_KEEP or 9000) ^ 2 then near = true end end end
            if not near then if valid(car.v) then driverOff(car.v, false) end wild[k] = nil end
        end
        if not traffic.logged then traffic.logged = true; vlog("traffic off the rules (%s): %d vehicles", traffic.mode, count) end
    end
    local dt = math.min(0.1, now - (traffic.lastT or now))
    traffic.lastT = now
    for k, car in pairs(wild) do
        if valid(car.v) and not isDead(car.v) then
            local l = locOf(car.v)
            local steer, gas = 0, 0.6
            if traffic.mode == "Drive anywhere (wander)" then
                if now >= car.turnAt then car.turnAt = now + math.random(2, 5); car.wantSteer = (math.random() - 0.5) * 1.6 end
                steer = car.wantSteer or 0
            else
                -- toward the nearest player (ram: flat out)
                local best, bd = nil, nil
                for _, p in ipairs(players) do local dd = d2(l, p.l); if not bd or dd < bd then best, bd = p, dd end end
                if best then
                    local want = math.deg(math.atan(best.l.Y - l.Y, best.l.X - l.X))
                    local diff = (want - car.yaw + 540) % 360 - 180
                    steer = math.max(-1, math.min(1, diff / 45))
                    gas = traffic.mode == "Ram the players" and 1 or ((bd > 1500 ^ 2) and 0.7 or 0)
                end
            end
            pcall(drive, car, dt, steer, gas, 0)
        else wild[k] = nil end
    end
end)

------------------------------------------------------------------------------------------
-- Trainer rows (Fun)
------------------------------------------------------------------------------------------
state.trainerExtras = state.trainerExtras or {}
local function add(e) state.trainerExtras[#state.trainerExtras + 1] = e end
add({ key = "v_pilot", page = 1, label = "Vehicle pilot (Select + A or Ctrl+Shift+V by a car or tank)", options = { "Off", "On" },
    get = function() return pilot.mode end,
    set = function(v) pilot.mode = v; vlog("pilot %s", v) end })
add({ key = "v_stealth", page = 1, label = "While driving, people see you", options = { "Hidden unless you run people over", "Hidden always", "Seen as normal" },
    get = function() return stealth.mode end,
    set = function(v) stealth.mode = v; vlog("while driving: %s", v) end })
add({ key = "v_tankfoes", page = 1, label = "Enemy tanks fire at your tank", options = { "On", "Off" },
    get = function() return state.tankFoes.mode end,
    set = function(v) state.tankFoes.mode = v; vlog("enemy tanks vs your tank: %s", v) end })
add({ key = "v_traffic", page = 11, label = "TEST Traffic off the rules (near the players)", options = { "Normal", "Drive anywhere (wander)", "Chase the players", "Ram the players" },
    get = function() return traffic.mode end,
    set = function(v) traffic.mode = v; traffic.logged = nil; vlog("traffic: %s", v) end })
vlog("loaded (Trainer > Fun)")

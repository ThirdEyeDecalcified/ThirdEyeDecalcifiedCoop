--[[
    Third Eye Decalcified Co-op - extra touches for the mind powers (loaded after the wheel)
    Cryokinesis: a frozen person who is hit slides away like a curling stone, bowling over
    anyone in the way, and shatters if it hits a wall going fast. Cars caught in the cold
    skid to a stop and stay iced up for a while.
    (overkill_wheel.lua calls state.cryoSlide and state.cryoCarFreeze; turn them off with
    CFG.CRYO_SLIDE = false and CFG.CRYO_CARS = false.)
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function plog(fmt, ...) log("Powers: " .. fmt, ...) end
local keyOf = OK.keyOf   -- (the shared one: no new function made per call)
local function locOf(a) local ok, l = pcall(function() return a:K2_GetActorLocation() end); return ok and l or nil end
local function dist2(a, b) local x, y = a.X - b.X, a.Y - b.Y; return math.sqrt(x * x + y * y) end

local function playerPawns()
    local out = {}
    local pcs = { OK.player1Controller and OK.player1Controller() or nil, state.p2 }
    for s = 3, 4 do pcs[#pcs + 1] = state.extraPlayers and state.extraPlayers[s] or nil end
    for _, pc in pairs(pcs) do
        local pw = nil
        if valid(pc) then pcall(function() pw = pc.Pawn end) end
        if valid(pw) then out[#out + 1] = pw end
    end
    return out
end

------------------------------------------------------------------------------------------
-- Frozen people sliding
------------------------------------------------------------------------------------------
local slides = {}

state.cryoSlide = function(n, by, onShatter)
    local l = locOf(n)
    if not l then return end
    -- pushed away from whoever is nearest (the one most likely to have hit them)
    local from, best = nil, 1e12
    for _, pw in ipairs(playerPawns()) do
        local pl = locOf(pw)
        if pl and dist2(pl, l) < best then from, best = pl, dist2(pl, l) end
    end
    if valid(by) and not from then from = locOf(by) end
    local dx, dy = 1, 0
    if from then
        dx, dy = l.X - from.X, l.Y - from.Y
        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
        dx, dy = dx / d, dy / d
    end
    slides[#slides + 1] = { n = n, vx = dx * (CFG.CRYO_SLIDE_SPEED or 1300), vy = dy * (CFG.CRYO_SLIDE_SPEED or 1300),
        onShatter = onShatter, spin = (math.random() < 0.5 and -1 or 1) * 240, t0 = os.clock(), hitKeys = {} }
    plog("a frozen person sent sliding")
end

OK.addTickJob("cryoSlides", 0.0, function()
    if #slides == 0 then return end
    local now = os.clock()
    for k = #slides, 1, -1 do
        local s = slides[k]
        local dt = math.min(0.05, now - (s.at or now))
        s.at = now
        local l = valid(s.n) and locOf(s.n)
        local sp = math.sqrt(s.vx * s.vx + s.vy * s.vy)
        if not l or sp < 40 or now - s.t0 > 6 then
            table.remove(slides, k)
        elseif dt > 0 then
            local want = { X = l.X + s.vx * dt, Y = l.Y + s.vy * dt, Z = l.Z }
            pcall(function() s.n:K2_SetActorLocation(want, true, {}, true) end)
            pcall(function()
                local r = s.n:K2_GetActorRotation()
                s.n:K2_SetActorRotation({ Pitch = r.Pitch, Yaw = (r.Yaw + s.spin * dt) % 360, Roll = r.Roll }, false)
            end)
            local got = locOf(s.n)
            local moved = got and dist2(got, l) or 0
            local meant = sp * dt
            if meant > 2 and moved < meant * 0.35 then
                -- stopped dead: a wall
                if sp > (CFG.CRYO_SHATTER_SPEED or 350) then
                    plog("a sliding frozen person hit a wall at %.0f and shattered", sp)
                    if s.onShatter then pcall(s.onShatter) end
                end
                table.remove(slides, k)
            else
                -- (slows like ice: a little friction)
                local f = math.max(0, 1 - (CFG.CRYO_SLIDE_FRICTION or 0.55) * dt)
                s.vx, s.vy = s.vx * f, s.vy * f
                -- people in the way are knocked flying
                if state.wheelNpcs and state.wheelFling and got and sp > 250 then
                    local nk = keyOf(s.n)
                    for _, m in ipairs(state.wheelNpcs()) do
                        local mk = valid(m) and keyOf(m)
                        local ml = mk and mk ~= nk and not s.hitKeys[mk] and locOf(m)
                        if ml and dist2(ml, got) < 130 and math.abs(ml.Z - got.Z) < 150 then
                            s.hitKeys[mk] = true
                            pcall(state.wheelFling, m, { X = s.vx * 0.9, Y = s.vy * 0.9, Z = 380 }, false)
                            s.vx, s.vy = s.vx * 0.8, s.vy * 0.8
                        end
                    end
                end
            end
        end
    end
end)

------------------------------------------------------------------------------------------
-- Frozen cars: skid to a stop, then iced up
------------------------------------------------------------------------------------------
state.cryoCars = {}
local skids = {}

state.cryoCarFreeze = function(v, by, secs)
    local k = keyOf(v)
    if not k or state.cryoCars[k] then return end
    -- (not one a player is driving)
    if state.vehicleDrivenKey and state.vehicleDrivenKey(k) then return end
    local vel = { X = 0, Y = 0, Z = 0 }
    pcall(function() vel = v:GetVelocity() end)
    state.cryoCars[k] = { v = v, untilT = os.clock() + (secs or CFG.CRYO_CAR_SECONDS or 10) + 1.2 }
    skids[#skids + 1] = { v = v, k = k, vx = vel.X or 0, vy = vel.Y or 0, t0 = os.clock(), spin = (math.random() < 0.5 and -1 or 1) * (CFG.CRYO_CAR_SPIN or 160) }
    plog("a car iced up (moving at %.0f)", math.sqrt((vel.X or 0) ^ 2 + (vel.Y or 0) ^ 2))
end

OK.addTickJob("cryoCars", 0.0, function()
    local now = os.clock()
    for k = #skids, 1, -1 do
        local s = skids[k]
        local dt = math.min(0.05, now - (s.at or now))
        s.at = now
        if not valid(s.v) then
            table.remove(skids, k)
        elseif now - s.t0 > (CFG.CRYO_CAR_SKID or 1.2) then
            -- stalled: frozen where it stopped
            pcall(function() s.v.CustomTimeDilation = 0.0001 end)
            table.remove(skids, k)
        elseif dt > 0 then
            local l = locOf(s.v)
            local sp = math.sqrt(s.vx * s.vx + s.vy * s.vy)
            if l and sp > 30 then
                pcall(function() s.v:K2_SetActorLocation({ X = l.X + s.vx * dt, Y = l.Y + s.vy * dt, Z = l.Z }, true, {}, true) end)
            end
            pcall(function()
                local r = s.v:K2_GetActorRotation()
                s.v:K2_SetActorRotation({ Pitch = r.Pitch, Yaw = (r.Yaw + s.spin * dt * math.min(1, sp / 600 + 0.3)) % 360, Roll = r.Roll }, false)
            end)
            local f = math.max(0, 1 - 1.2 * dt)
            s.vx, s.vy = s.vx * f, s.vy * f
            pcall(function() s.v.CustomTimeDilation = 0.3 end)
        end
    end
    for k, c in pairs(state.cryoCars) do
        if now > c.untilT or not valid(c.v) then
            if valid(c.v) then pcall(function() c.v.CustomTimeDilation = 1.0 end) end
            state.cryoCars[k] = nil
        end
    end
end)

OK.onWorldChange(function() slides = {}; skids = {}; state.cryoCars = {} end)

------------------------------------------------------------------------------------------
-- Zero-G as an Abducto-Beam: a beam of light comes down where you aim and stays a while,
-- drawing in everyone and every car nearby and lifting them up it; when it switches off they
-- all drop at once. (CFG.ZEROG_BEAM = false brings back the old cone.)
------------------------------------------------------------------------------------------
local BEAM_CLASS = "/Game/Blueprints/Weapon/Crypto/BP_AbductoBeam_effectActor.BP_AbductoBeam_effectActor_C"
local BEAM_MESH = "/Game/VFX/Meshes/Misc/SM_Abducto_Beam_24_256.SM_Abducto_Beam_24_256"
if state.bankAdd then pcall(state.bankAdd, BEAM_CLASS); pcall(state.bankAdd, BEAM_MESH) end
local beams = {}

-- (the game's own beam actor: it draws its beam from where it stands to the point it's given
-- (StartBeam, then UpdateBeam each frame) - so it stands high above the spot, unscaled and
-- unturned, and is pointed straight down. Before, it was scaled and stood on the ground,
-- which drew it slanted off to one side)
local function beamAim(b)
    if not valid(b.actor) or not b.real then return end
    pcall(function() b.actor:UpdateBeam(nil, b.at, { X = 0, Y = 0, Z = 1 }) end)
end
local function beamActor(at, height, radius)
    local world = OK.getWorld and OK.getWorld()
    if not world then return nil end
    local a = nil
    local cls = StaticFindObject(BEAM_CLASS)
    local top = { X = at.X, Y = at.Y, Z = at.Z + height }
    if valid(cls) then pcall(function() a = world:SpawnActor(cls, top, { Pitch = 0, Yaw = 0, Roll = 0 }) end) end
    if valid(a) then
        local started = pcall(function() a:StartBeam() end)
        local aimed = pcall(function() a:UpdateBeam(nil, at, { X = 0, Y = 0, Z = 1 }) end)
        plog("Abducto-Beam: the game's beam up (start %s, aimed %s)", started and "ok" or "failed", aimed and "ok" or "failed")
        return a, true
    end
    -- (no beam actor: its mesh, stood upright)
    local mesh = StaticFindObject(BEAM_MESH)
    local smCls = StaticFindObject("/Script/Engine.StaticMeshActor")
    if not (valid(mesh) and valid(smCls)) then return nil end
    pcall(function() a = world:SpawnActor(smCls, at, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
    if not valid(a) then return nil end
    local mc = a.StaticMeshComponent
    pcall(function() mc:SetMobility(2) end)
    pcall(function() mc:SetStaticMesh(mesh) end)
    pcall(function() mc:SetCollisionEnabled(0) end)
    pcall(function() a:SetActorScale3D({ X = radius / 24, Y = radius / 24, Z = height / 256 }) end)
    plog("Abducto-Beam: beam up (its mesh only)")
    return a, false
end

state.abductoBeam = function(i, pc, pawn)
    local at = state.aimHit and state.aimHit(pc, pawn, CFG.ABDUCTO_RANGE or 6000)
    if not at then plog("P%d Abducto-Beam: nothing under the crosshair", i) return false end
    local secs = CFG.ABDUCTO_SECONDS or 7
    local R = CFG.ABDUCTO_PULL_RADIUS or 1100
    local b = { at = at, t0 = os.clock(), untilT = os.clock() + secs, people = {}, cars = {}, by = pawn, R = R }
    b.actor, b.real = beamActor(at, CFG.ABDUCTO_HEIGHT or 2600, CFG.ABDUCTO_BEAM_RADIUS or 260)
    -- (the saucer's beam piece showed nothing on its own: a glowing column of light, the
    -- mod's own, an outer soft one and a bright core)
    b.glow = {}
    if state.wx and state.wx.spawnSphere and CFG.ABDUCTO_GLOW == true then
        local H = CFG.ABDUCTO_HEIGHT or 2600
        for _, spec in ipairs({ { r = CFG.ABDUCTO_BEAM_RADIUS or 260, op = 0.22, glow = 12 }, { r = (CFG.ABDUCTO_BEAM_RADIUS or 260) * 0.45, op = 0.4, glow = 40 } }) do
            local a = nil
            pcall(function()
                a = state.wx.spawnSphere({ X = at.X, Y = at.Y, Z = at.Z + H / 2 }, 1, { R = 0.55, G = 1.0, B = 0.65, A = 1, op = spec.op, glow = spec.glow, lines = 0 }, true)
                local cyl = StaticFindObject("/Engine/BasicShapes/Cylinder.Cylinder")
                if valid(a) and valid(cyl) then
                    a.StaticMeshComponent:SetStaticMesh(cyl)
                    a.StaticMeshComponent:SetCastShadow(false)
                    a:SetActorEnableCollision(false)
                    a:SetActorScale3D({ X = spec.r / 50, Y = spec.r / 50, Z = H / 100 })
                end
            end)
            if valid(a) then b.glow[#b.glow + 1] = a end
        end
    end
    if state.playSound then
        local ok, snd = pcall(state.playSound, CFG.ABDUCTO_SOUND or "/Game/Audio/Cues/Character/NPC/Silhouette/Tornado/s_silhouette_Tornado_Loop_cue.s_silhouette_Tornado_Loop_cue", at, 0.6)
        if ok then b.snd = snd end
    end
    if not b.actor and state.bankAdd then pcall(state.bankAdd, BEAM_CLASS); pcall(state.bankAdd, BEAM_MESH) end
    beams[#beams + 1] = b
    plog("P%d Abducto-Beam: down for %ds", i, secs)
    return true
end

local function beamEnd(b)
    if valid(b.actor) then pcall(function() if b.real then b.actor:StopBeam() end end); pcall(function() b.actor:K2_DestroyActor() end) end
    for _, a in ipairs(b.glow or {}) do if valid(a) then pcall(function() a:K2_DestroyActor() end) end end
    if b.snd then pcall(function() if valid(b.snd) then b.snd:Stop() end end) end
    local down = -(CFG.ZEROG_DROP_SPEED or 1600)
    local nP, nC = 0, 0
    for _, e in pairs(b.people) do
        if valid(e.cm) and e.g then pcall(function() e.cm.GravityScale = e.g end) end
        if valid(e.n) then
            nP = nP + 1
            pcall(function() e.n:LaunchCharacter({ X = 0, Y = 0, Z = down }, true, true) end)
        end
    end
    for _, e in pairs(b.cars) do
        if valid(e.v) then
            nC = nC + 1
            local vv = e.v
            if e.off then OK.later(4, "abductoCar" .. (keyOf(vv) or ""), function() if valid(vv) and not (state.vehicleDrivenKey and state.vehicleDrivenKey(OK.keyOf(vv))) then pcall(state.vehicleDriverOff, vv, false) end end) end
            if state.wheelFling then pcall(state.wheelFling, e.v, { X = 0, Y = 0, Z = down }, true) end
        end
    end
    plog("Abducto-Beam: off - dropped %d people and %d cars", nP, nC)
end

OK.addTickJob("abductoBeams", 0.0, function()
    if #beams == 0 then return end
    local now = os.clock()
    local pk = {}
    for _, pw in ipairs(playerPawns()) do pk[keyOf(pw) or ""] = true end
    for k = #beams, 1, -1 do
        local b = beams[k]
        local dt = math.min(0.05, now - (b.at2 or now))
        b.at2 = now
        if now > b.untilT then
            pcall(beamEnd, b)
            table.remove(beams, k)
        else
            beamAim(b)
            local age = now - b.t0
            -- every 0.3 s: anyone new in reach is caught
            if now >= (b.scanAt or 0) then
                b.scanAt = now + 0.3
                for _, m in ipairs(state.wheelNpcs and state.wheelNpcs() or {}) do
                    local mk = valid(m) and keyOf(m)
                    local ml = mk and not pk[mk] and not b.people[mk] and locOf(m)
                    if ml and dist2(ml, b.at) < b.R and math.abs(ml.Z - b.at.Z) < 1500 and not (state.deadChar and state.deadChar(m)) then
                        local cm = nil
                        pcall(function() cm = m.CharacterMovement end)
                        if valid(cm) then
                            local g = 1
                            pcall(function() g = cm.GravityScale end)
                            pcall(function() cm.GravityScale = 0 end)
                            pcall(function() cm:SetMovementMode(5, 0) end)   -- (flying: drawn up off their feet)
                            local cnt = 0
                            for _ in pairs(b.people) do cnt = cnt + 1 end
                            b.people[mk] = { n = m, cm = cm, g = g, h = ((CFG.ABDUCTO_LIFT or 900) + (cnt % 6) * 220 + math.random(0, 160)) * (CFG.ABDUCTO_LIFT_MULT or 1), ph = math.random() * 6.28 }
                        end
                    end
                end
                if CFG.ABDUCTO_CARS ~= false then
                    for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
                        local vk = valid(v) and keyOf(v)
                        local vl = vk and not b.cars[vk] and locOf(v)
                        if vl and dist2(vl, b.at) < b.R and math.abs(vl.Z - b.at.Z) < 1500 and not (state.vehicleDrivenKey and state.vehicleDrivenKey(vk)) then
                            -- (its driver switched off while it's held: the traffic's own driving
                            -- pulled it straight back down onto the road)
                            local off = state.vehicleDriverOff and pcall(state.vehicleDriverOff, v, true)
                            pcall(function() v.RootComponent:SetSimulatePhysics(false) end)
                            b.cars[vk] = { v = v, off = off, h = ((CFG.ABDUCTO_CAR_LIFT or 700) + math.random(0, 600)) * (CFG.ABDUCTO_LIFT_MULT or 1), ph = math.random() * 6.28 }
                        end
                    end
                end
            end
            -- people: drawn in to the beam and up it, turning slowly round it
            for mk, e in pairs(b.people) do
                local l = valid(e.n) and locOf(e.n)
                if not l then b.people[mk] = nil
                else
                    local an = e.ph + age * 0.8
                    local rr = math.max(60, 180 - age * 30)
                    local tx, ty = b.at.X + math.cos(an) * rr, b.at.Y + math.sin(an) * rr
                    local tz = b.at.Z + math.min(e.h, age * (CFG.ABDUCTO_RISE or 420)) + math.sin(age * 2 + e.ph) * 40
                    local dx, dy, dz = tx - l.X, ty - l.Y, tz - l.Z
                    local d = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
                    local sp = math.min(CFG.ABDUCTO_PULL_SPEED or 650, d * 3)
                    pcall(function() e.cm.Velocity = { X = dx / d * sp, Y = dy / d * sp, Z = dz / d * sp } end)
                end
            end
            -- cars: the same, more slowly, turning as they rise
            for vk, e in pairs(b.cars) do
                local l = valid(e.v) and locOf(e.v)
                if not l then b.cars[vk] = nil
                elseif dt > 0 then
                    local an = e.ph + age * 0.5
                    local tx, ty = b.at.X + math.cos(an) * 250, b.at.Y + math.sin(an) * 250
                    local tz = b.at.Z + math.min(e.h, age * (CFG.ABDUCTO_CAR_RISE or 300))
                    local dx, dy, dz = tx - l.X, ty - l.Y, tz - l.Z
                    local d = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
                    local st = math.min(d, (CFG.ABDUCTO_CAR_SPEED or 650) * dt)
                    pcall(function() e.v:K2_SetActorLocation({ X = l.X + dx / d * st, Y = l.Y + dy / d * st, Z = l.Z + dz / d * st }, false, {}, true) end)
                    pcall(function()
                        local r = e.v:K2_GetActorRotation()
                        e.v:K2_SetActorRotation({ Pitch = r.Pitch, Yaw = (r.Yaw + 30 * dt) % 360, Roll = r.Roll }, false)
                    end)
                    pcall(function() if valid(e.v.RootComponent) then e.v.RootComponent:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false, FName("None")) end end)
                end
            end
        end
    end
end)

OK.onWorldChange(function() beams = {} end)

------------------------------------------------------------------------------------------
-- Saucer: an EMP beam (X on the saucer wheel) and a boost (D-pad up)
-- EMP: a beam from the saucer to the crosshair; cars there stall and skid to a stop, turrets
-- shut down, robots, mechs and bosses are knocked down (or short out) for a few seconds.
-- People aren't affected. Also tries the game's own (unused) saucer EMP effect on each.
------------------------------------------------------------------------------------------
local function controllers()
    local out = { { slot = 1, pc = OK.player1Controller and OK.player1Controller() or nil } }
    if valid(state.p2) then out[#out + 1] = { slot = 2, pc = state.p2 } end
    for s = 3, 4 do
        local xp = state.extraPlayers and state.extraPlayers[s]
        if valid(xp) then out[#out + 1] = { slot = s, pc = xp } end
    end
    return out
end
local MACHINE = { "Turret", "Robot", "PowerSuit", "Powersuit", "Mech", "Sentry", "Drone", "Tank", "Armquist", "Roboprez", "Boss", "Silhouette" }
local function isMachine(a)
    local n = ""
    pcall(function() n = OK.nameOf(a:GetClass()) or "" end)
    for _, m in ipairs(MACHINE) do if n:find(m, 1, true) then return true end end
    return false
end
local empAt = {}

state.saucerEMP = function(i, pc, ufo)
    if (empAt[i] or 0) > os.clock() then plog("P%d EMP: still charging", i) return end
    empAt[i] = os.clock() + (CFG.EMP_COOLDOWN or 1.3)
    local at = state.aimHit and state.aimHit(pc, ufo, CFG.EMP_RANGE or 15000)
    if not at then plog("P%d EMP: nothing under the crosshair", i) return end
    local R = CFG.EMP_RADIUS or 1200
    -- the beam: Silhouette's own beam (no harm from it), the plain blue line if it isn't loaded
    local beamOk = false
    if state.gunFire and CFG.EMP_SILHOUETTE_BEAM ~= false then
        beamOk = pcall(state.gunFire, "BP_Weapon_BossBeam_Shockomator", i, {}, pc, ufo, true, true,
            { aimPawn = ufo, origin = ufo, owner = ufo, clear = CFG.SAUCER_BEAM_CLEAR or 450, noHurt = true, beamCol = { R = 0.3, G = 0.6, B = 1.0 } })
    end
    -- (Silhouette's beam fired but showed nothing in the saucer: the plain line always shows too)
    if (not beamOk or CFG.EMP_LINE ~= false) and state.linkToPoint then
        local tEnd = os.clock() + 0.9
        local saved = CFG.TETHER_HAND
        CFG.TETHER_HAND = false
        pcall(state.linkToPoint, ufo, function() return at end, { R = 0.3, G = 0.6, B = 1.0 }, function() return os.clock() > tEnd end)
        CFG.TETHER_HAND = saved
    end
    local spark = CFG.EMP_SPARK or "/Game/VFX/PFX/Gameplay/Weapons/PFX_Zap-o-Matic_hit_impact_01.PFX_Zap-o-Matic_hit_impact_01"
    if state.playFx then
        pcall(state.playFx, spark, at, 2.5)
        for k = 1, 6 do
            local an = k / 6 * math.pi * 2
            pcall(state.playFx, spark, { X = at.X + math.cos(an) * R * 0.5, Y = at.Y + math.sin(an) * R * 0.5, Z = at.Z + 40 }, 1.2)
        end
    end
    local mental, empCls = nil, StaticFindObject("/Game/Blueprints/MentalAbilities/BP_UFOAbility_EMP.BP_UFOAbility_EMP_C")
    pcall(function() mental = ufo.MentalAbilityComponent end)
    if not valid(mental) then pcall(function() mental = OK.subObj(ufo, "m_pMentalAbilityComponent") end) end
    local function gameEMP(t)
        if valid(mental) and valid(empCls) then return pcall(function() mental:ActivateAbilityEffectOnTarget(empCls, t) end) end
        return false
    end
    local nCars, nBots, nGame = 0, 0, 0
    -- cars: stall and skid to a stop, dead for a while
    for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
        local vl = valid(v) and locOf(v)
        if vl and dist2(vl, at) < R and math.abs(vl.Z - at.Z) < 800 then
            nCars = nCars + 1
            if gameEMP(v) then nGame = nGame + 1 end
            -- (the game's traffic drives by its own path-following, not physics: its driver is
            -- switched off for the stall, then the car skids to a stop and sits dead)
            local secs2 = CFG.EMP_CAR_SECONDS or 8
            if state.vehicleDriverOff and not (state.vehicleDrivenKey and state.vehicleDrivenKey(OK.keyOf(v))) then
                pcall(state.vehicleDriverOff, v, true)
                local vv = v
                OK.later(secs2 + 1.3, "empCar" .. (keyOf(v) or ""), function() if valid(vv) and not (state.vehicleDrivenKey and state.vehicleDrivenKey(OK.keyOf(vv))) then pcall(state.vehicleDriverOff, vv, false) end end)
            end
            if state.cryoCarFreeze then pcall(state.cryoCarFreeze, v, ufo, secs2) end
            -- (sparks off it now and then while it's dead)
            for k3 = 1, math.floor(secs2 / 1.5) do
                local vv = v
                OK.later(k3 * 1.5, "empSpark" .. (keyOf(v) or "") .. k3, function() local l3 = valid(vv) and locOf(vv); if l3 and state.playFx then pcall(state.playFx, spark, l3, 1.0) end end)
            end
            if state.playFx then pcall(state.playFx, spark, vl, 1.4) end
        end
    end
    -- machines: turrets switch off, robots / mechs / bosses knocked down or shorted out
    local secs = CFG.EMP_STUN_SECONDS or 4
    for _, m in ipairs(state.wheelNpcs and state.wheelNpcs() or {}) do
        local ml = valid(m) and isMachine(m) and locOf(m)
        if ml and dist2(ml, at) < R and math.abs(ml.Z - at.Z) < 1000 then
            nBots = nBots + 1
            if gameEMP(m) then nGame = nGame + 1 end
            if state.playFx then pcall(state.playFx, spark, ml, 1.6) end
            local brain = nil
            pcall(function() brain = m:GetController().BrainComponent end)
            if valid(brain) then pcall(function() brain:StopLogic("EMP") end) end
            if state.wheelGoLimp then pcall(state.wheelGoLimp, m) end
            OK.later(0.3, "empCheck" .. (keyOf(m) or ""), function()
                if valid(m) and not (state.wIsLimp and state.wIsLimp(m)) then pcall(function() m.CustomTimeDilation = 0.02 end) end
            end)
            OK.later(secs, "empWake" .. (keyOf(m) or ""), function()
                if not valid(m) then return end
                pcall(function() m.CustomTimeDilation = 1.0 end)
                local b2 = nil
                pcall(function() b2 = m:GetController().BrainComponent end)
                if valid(b2) then pcall(function() b2:RestartLogic() end) end
            end)
        end
    end
    local near = nil
    for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do local vl = valid(v) and locOf(v); if vl then local d = dist2(vl, at); if not near or d < near then near = d end end end
    local ul = locOf(ufo)
    plog("P%d EMP: %d car(s) stalled, %d machine(s) shorted out (the game's own EMP took %d); hit %.0f m out, nearest car %s m from it", i, nCars, nBots, nGame,
        ul and math.sqrt((ul.X - at.X) ^ 2 + (ul.Y - at.Y) ^ 2 + (ul.Z - at.Z) ^ 2) / 100 or -1, near and string.format("%.0f", near / 100) or "-")
end

-- The saucer's input locks: the game's own lock groups on its input (0 movement, 1 weapons,
-- 2 abilities, 3 camera, 4 other). Several reasons can hold locks at once (the weapon wheel
-- open, the EMP picked); what was locked before is put back when none are left.
local locks = {}
local function iaOf(pawn, pc)
    local ia = nil
    if valid(pawn) then ia = OK.subObj(pawn, "m_pInputActionsComponent") end
    if not valid(ia) and valid(pc) then ia = OK.subObj(pc, "m_pInputActionsComponent") end
    return valid(ia) and ia or nil
end
state.saucerLock = function(i, pawn, pc, reason, groups)
    -- (only the mod's own entries are added and taken back out: before, the whole list was
    -- copied when the first lock went on and written back when the last came off - anything
    -- the game had locked in between (taking off, a transmog) stayed locked for good, and the
    -- saucer's abilities stopped working)
    local L = locks[i] or { reasons = {}, added = {} }
    locks[i] = L
    if pawn then L.pawn, L.pc = pawn, pc end
    L.reasons[reason] = groups
    local ia = iaOf(L.pawn, L.pc)
    if not ia then return false end
    -- (compared by address: a fresh handle every call never matched, so the list of the mod's
    -- own locks was forgotten each time and they were never taken back off - after the Zap /
    -- EMP the saucer's own weapons stayed locked: {1,2,1,1,2,1} with no reason left)
    if keyOf(L.ia) ~= keyOf(ia) then L.ia, L.added = ia, {} end
    local want, seen = {}, {}
    for _, gs in pairs(L.reasons) do for _, g in ipairs(gs) do if not seen[g] then seen[g] = true; want[#want + 1] = g end end end
    local ok = pcall(function()
        local arr = ia.m_aLockedGroups
        local cur = {}
        arr:ForEach(function(_, e) cur[#cur + 1] = e:get() end)
        -- ours out (one entry each, from the end)
        for _, g in ipairs(L.added) do
            for k = #cur, 1, -1 do if cur[k] == g then table.remove(cur, k) break end end
        end
        -- ours in
        L.added = {}
        for _, g in ipairs(want) do cur[#cur + 1] = g; L.added[#L.added + 1] = g end
        arr:Empty()
        for k, g in ipairs(cur) do arr[k] = g end
    end)
    pcall(function() ia:RefreshCache() end)
    if not L.logged then L.logged = true; plog("P%d saucer input locks %s (%d group(s))", i, ok and "set" or "couldn't be set", #want) end
    return ok
end
-- (in case one is ever left behind: out of the saucer, or nothing holding them, ours come off)
OK.addTickJob("saucerLockCheck", 1.0, function()
    for i, L in pairs(locks) do
        if #(L.added or {}) > 0 then
            local stillIn = false
            pcall(function() stillIn = valid(L.pc) and valid(L.pawn) and OK.keyOf(L.pc.Pawn) == OK.keyOf(L.pawn) end)
            if not stillIn then
                L.reasons = {}
                pcall(state.saucerLock, i, nil, nil, "check", nil)
                L.reasons = {}
            end
        end
    end
end)
OK.onWorldChange(function() locks = {} end)

-- The EMP Beam as a saucer weapon: picked on the wheel (X), the saucer's own guns are locked
-- and RT fires the EMP (again every few seconds while held); any other pick puts them back.
local emp = {}
local MODW = { emp = "EMP Beam", robo = "Robo-Prez Beam", zap = "Zap-O-Matic Storm" }
-- the saucer's weapon colour (the light strips that go red with the Death Ray...): for the
-- mod's weapons its colour numbers are set - EMP yellow and purple, pulsing. Every colour
-- number of the saucer's materials is written to the log once, to find the right ones.
local tint = {}
local TINT_WORDS = CFG.SAUCER_TINT_WORDS or { "Weapon", "Indicator", "Mode" }
local function saucerTintScan(i, ufo)
    -- (the first try found no parts at all: the components are listed per mesh class now, and
    -- the colour names read off each material's own list of set colours)
    local list = {}
    local comps = {}
    for _, cn in ipairs({ "StaticMeshComponent", "SkeletalMeshComponent" }) do
        pcall(function()
            local arr = state.partsOf(ufo, StaticFindObject("/Script/Engine." .. cn))
            local got = OK.arrayToList(arr) or {}
            if #got == 0 then pcall(function() for _, c in ipairs(arr) do got[#got + 1] = c end end) end
            for _, c in ipairs(got) do
                local cc = c
                if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end
                if valid(cc) then comps[#comps + 1] = cc end
            end
        end)
    end
    -- (the list by class came back empty on the saucer: its own mesh parts by name, and
    -- everything under its root)
    if #comps == 0 then
        local seen = {}
        local function take(c)
            if valid(c) and not seen[OK.keyOf(c)] then
                local okM = pcall(function() return c:GetNumMaterials() end)
                if okM then seen[OK.keyOf(c)] = true; comps[#comps + 1] = c end
            end
        end
        for _, nm in ipairs({ "Mesh", "StaticMesh", "m_pMesh", "m_pMeshComponent", "SkeletalMesh", "UFOMesh", "m_pUFOMesh" }) do
            pcall(function() take(ufo[nm]) end)
        end
        pcall(function()
            local out = {}
            ufo:K2_GetRootComponent():GetChildrenComponents(true, out)
            for _, c in ipairs(out) do
                local cc = c
                if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end
                take(cc)
            end
        end)
        pcall(function() take(ufo:K2_GetRootComponent()) end)
    end
    for _, c in ipairs(comps) do
        local n = 0
        pcall(function() n = c:GetNumMaterials() end)
        for k = 0, n - 1 do
            local mat = nil
            pcall(function() mat = c:GetMaterial(k) end)
            if valid(mat) then
                local names, seen = {}, {}
                local function take(m, depth)
                    if not valid(m) or depth > 3 then return end
                    pcall(function()
                        local vals = m.VectorParameterValues
                        for j = 1, #vals do
                            local nm = vals[j].ParameterInfo.Name:ToString()
                            if not seen[nm] then seen[nm] = true; names[#names + 1] = nm end
                        end
                    end)
                    pcall(function() take(m.Parent, depth + 1) end)
                end
                take(mat, 0)
                list[#list + 1] = { c = c, k = k, mat = mat, names = names }
            end
        end
    end
    if not state.saucerTintLogged then
        state.saucerTintLogged = true
        plog("saucer colour scan: %d part(s), %d material slot(s)", #comps, #list)
        for _, e in ipairs(list) do
            local vals = {}
            for _, nm in ipairs(e.names) do
                local v = nil
                pcall(function() v = e.mat:K2_GetVectorParameterValue(FName(nm)) end)
                vals[#vals + 1] = string.format("%s=%s", nm, v and type(v.R) == "number" and string.format("%.2f/%.2f/%.2f", v.R, v.G, v.B) or "?")
            end
            plog("saucer material %s slot %d (%s): %s", OK.shortName(e.c) or "?", e.k, OK.shortName(e.mat) or "?", table.concat(vals, ", "))
        end
    end
    return list
end
local function saucerTint(i, ufo, on, kind)
    if CFG.SAUCER_TINT == false then return end
    local t = tint[i]
    if not on then
        if t then for _, e in ipairs(t.set) do if valid(e.mid) then pcall(function() e.mid:SetVectorParameterValue(FName(e.name), e.was) end) end end end
        tint[i] = nil
        return
    end
    if t then return end
    t = { set = {}, kind = kind, ufo = ufo }
    for _, e in ipairs(saucerTintScan(i, ufo)) do
        for _, nm in ipairs(e.names) do
            local hit = false
            for _, w in ipairs(TINT_WORDS) do if nm:find(w, 1, true) then hit = true end end
            -- (every colour of the weapon-system material: its lights are the weapon's colour)
            local mn = OK.shortName(e.mat) or ""
            -- (the saucer's weapon light: GlowColor of its SpaceshipGlow material - red for the Death Ray)
            if nm == "GlowColor" and (mn:find("SpaceshipGlow", 1, true) or (CFG.SAUCER_TINT_ALL_GLOW == true)) then hit = true end
            if mn:find("WeaponSystem", 1, true) and (nm:lower():find("emis") or nm:lower():find("color") or nm:lower():find("colour") or nm:lower():find("light")) then hit = true end
            if hit then
                local mid = e.mat
                if not (mid.SetVectorParameterValue and OK.nameOf(mid):find("MaterialInstanceDynamic", 1, true)) then
                    pcall(function() mid = e.c:CreateDynamicMaterialInstance(e.k, e.mat, FName("None")) end)
                end
                local was = nil
                pcall(function() was = mid:K2_GetVectorParameterValue(FName(nm)) end)
                if valid(mid) and was then t.set[#t.set + 1] = { mid = mid, name = nm, was = { R = was.R, G = was.G, B = was.B, A = was.A or 1 } } end
            end
        end
    end
    tint[i] = t
    plog("P%d saucer colour: %d colour number(s) taken for the %s", i, #t.set, kind)
end
OK.addTickJob("saucerTint", 0.05, function()
    local now = os.clock()
    for _, t in pairs(tint) do
        local flip = math.floor(now * 2) % 2 == 0
        local c = (t.kind == "robo") and { R = 1.0, G = 0.15, B = 0.05, A = 1 } or (flip and { R = 1.0, G = 0.85, B = 0.05, A = 1 } or { R = 0.6, G = 0.1, B = 1.0, A = 1 })
        -- (the Zap-O-Matic: electric blue, flickering to white)
        if t.kind == "zap" then c = (math.random() < 0.25) and { R = 0.9, G = 0.95, B = 1.0, A = 1 } or { R = 0.1, G = 0.55, B = 1.0, A = 1 } end
        for _, e in ipairs(t.set) do
            if valid(e.mid) then
                -- (kept as bright as the colour it replaced)
                local k = math.max(1, math.max(e.was.R, e.was.G, e.was.B))
                pcall(function() e.mid:SetVectorParameterValue(FName(e.name), { R = c.R * k, G = c.G * k, B = c.B * k, A = 1 }) end)
            end
        end
    end
end)
-- ZAP-O-MATIC STORM (the saucer's X weapon, in place of the EMP Beam): hold RT and lightning
-- leaps from under the saucer to whoever is nearest the crosshair, then jumps from them to the
-- next nearest and on and on - a long chain through crowds, cars and machines - each bolt a
-- little weaker. Cars and machines it passes through are shorted out for a moment.
state.saucerZap = function(i, e, pc, ufo, pressed)
    local now = os.clock()
    if now < (e.zapAt or 0) then return end
    e.zapAt = now + (CFG.SZAP_EVERY or 0.3)
    local at = state.aimHit and state.aimHit(pc, ufo, CFG.SZAP_RANGE or 18000)
    if not at then return end
    local X = state.wx or {}
    local arc = X.arcTo
    local cands = {}
    local me = keyOf(ufo)
    for _, n in ipairs(X.npcList and X.npcList() or {}) do if valid(n) and keyOf(n) ~= me and not (state.deadChar and state.deadChar(n)) then cands[#cands + 1] = { a = n, car = false } end end
    for _, v in ipairs(X.carList and X.carList() or {}) do if valid(v) then cands[#cands + 1] = { a = v, car = true } end end
    local skip = X.playerKeys and X.playerKeys() or {}
    local function nearest(from, reach, used)
        local best, bd = nil, reach * reach
        for _, c in ipairs(cands) do
            local k = keyOf(c.a)
            if not used[k] and not skip[k] then
                local l = locOf(c.a)
                if l then
                    local d = (l.X - from.X) ^ 2 + (l.Y - from.Y) ^ 2 + (l.Z - from.Z) ^ 2
                    if d < bd then bd, best = d, c end
                end
            end
        end
        return best
    end
    local used = {}
    local first = nearest(at, CFG.SZAP_CATCH or 1500, used)
    local life = (CFG.SZAP_EVERY or 0.3) + 0.08
    local col = { R = 0.25, G = 0.65, B = 1.0 }
    local function bolt(fromA, toA, fromFn)
        if not arc then return end
        local a = arc(fromA, toA, life, { force = true, fromFn = fromFn })
        if a and X.tintArc then pcall(X.tintArc, a, col) end
    end
    local under = function() local l = locOf(ufo); return l and { X = l.X, Y = l.Y, Z = l.Z - (CFG.SZAP_UNDER or 160) } or nil end
    -- (the game's lightning never showed from the saucer: the mod draws its own jagged bolts
    -- for every jump, flickering, kept up until the next zap)
    e.boltActors = nil
    if not first then
        -- (nothing near the crosshair: sparks where it hits)
        if state.playFx then pcall(state.playFx, "/Game/VFX/PFX/Gameplay/Weapons/PFX_Zap-o-Matic_hit_impact_01.PFX_Zap-o-Matic_hit_impact_01", at, 1.6) end
        return
    end
    local chain = { first }
    used[keyOf(first.a)] = true
    local jumps = CFG.SZAP_JUMPS or 14
    while #chain < jumps + 1 do
        local l = locOf(chain[#chain].a)
        local nx = l and nearest(l, CFG.SZAP_HOP or 2200, used)
        if not nx then break end
        used[keyOf(nx.a)] = true
        chain[#chain + 1] = nx
    end
    if CFG.SZAP_GAME_ARCS == true then bolt(ufo, first.a, under) end
    e.bolts = { { from = under, to = function() local l = locOf(first.a); return l and { X = l.X, Y = l.Y, Z = l.Z + 30 } end, segs = CFG.SZAP_SEGS_MAIN or 7, w = CFG.SZAP_WIDTH_MAIN or 9 } }
    local dmg = CFG.SZAP_DAMAGE or 30
    for k, c in ipairs(chain) do
        if k > 1 then
            if CFG.SZAP_GAME_ARCS == true then bolt(chain[k - 1].a, c.a) end
            local pa, pb = chain[k - 1].a, c.a
            e.bolts[#e.bolts + 1] = { from = function() local l = locOf(pa); return l and { X = l.X, Y = l.Y, Z = l.Z + 30 } end,
                to = function() local l = locOf(pb); return l and { X = l.X, Y = l.Y, Z = l.Z + 30 } end, segs = CFG.SZAP_SEGS_HOP or 4, w = CFG.SZAP_WIDTH_HOP or 5 }
        end
        local amount = dmg * ((CFG.SZAP_FALLOFF or 0.92) ^ (k - 1))
        local l = locOf(c.a)
        if c.car then
            if state.gameDamage then pcall(state.gameDamage, c.a, amount * 2, ufo) end
            if state.vehicleDriverOff and not (state.vehicleDrivenKey and state.vehicleDrivenKey(keyOf(c.a))) and not (e.stalled or {})[keyOf(c.a)] then
                e.stalled = e.stalled or {}
                e.stalled[keyOf(c.a)] = true
                local vv, kk = c.a, keyOf(c.a)
                pcall(state.vehicleDriverOff, vv, true)
                OK.later(CFG.SZAP_STALL or 4, "szapCar" .. kk, function()
                    if e.stalled then e.stalled[kk] = nil end
                    if valid(vv) and not (state.vehicleDrivenKey and state.vehicleDrivenKey(keyOf(vv))) then pcall(state.vehicleDriverOff, vv, false) end
                end)
            end
        else
            if X.hurt then pcall(X.hurt, c.a, amount, ufo) end
            -- (a jolt: they hop where they stand)
            if not (state.wIsLimp and state.wIsLimp(c.a)) then pcall(function() if valid(c.a) then c.a:LaunchCharacter({ X = 0, Y = 0, Z = CFG.SZAP_JOLT or 220 }, false, true) end end) end
            if isMachine(c.a) then
                pcall(function() local b = c.a:GetController().BrainComponent; b:StopLogic("Zap") end)
                local m = c.a
                OK.later(CFG.SZAP_STALL or 4, "szapBot" .. (keyOf(m) or ""), function() if valid(m) then pcall(function() m:GetController().BrainComponent:RestartLogic() end) end end)
            end
        end
        if l and state.playFx and (k == 1 or math.random() < 0.5) then pcall(state.playFx, "/Game/VFX/PFX/Gameplay/Weapons/PFX_Zap-o-Matic_hit_impact_01.PFX_Zap-o-Matic_hit_impact_01", l, 0.9) end
    end
    e.boltUntil = now + (CFG.SZAP_EVERY or 0.3) + 0.12
    e.zapN = (e.zapN or 0) + 1
    e.zapMax = math.max(e.zapMax or 0, #chain)
end
-- the bolts: glowing pieces (a pool kept per player), each bolt broken into a few pieces with
-- random kinks, re-kinked every few hundredths of a second so it crackles
state.saucerZapDraw = function(e)
    local now = os.clock()
    local pool = e.boltPool or {}
    e.boltPool = pool
    local used = 0
    if e.bolts and now < (e.boltUntil or 0) then
        if now < (e.boltRedraw or 0) then return end
        e.boltRedraw = now + (CFG.SZAP_FLICKER or 0.045)
        local X = state.wx or {}
        local cyl = StaticFindObject("/Engine/BasicShapes/Cylinder.Cylinder")
        local function piece()
            used = used + 1
            local a = pool[used]
            if a == nil or not valid(a) then
                if used > (CFG.SZAP_PIECES_MAX or 80) or not (X.spawnSphere and valid(cyl)) then return nil end
                a = X.spawnSphere({ X = 0, Y = 0, Z = -100000 }, 0.05, { R = 0.45, G = 0.75, B = 1.0, A = 1, op = CFG.SZAP_OPACITY or 0.95, glow = CFG.SZAP_GLOW or 14, lines = 0.25 }, true)
                if not valid(a) then return nil end
                pcall(function() a.StaticMeshComponent:SetStaticMesh(cyl) end)
                pcall(function() a.StaticMeshComponent:SetCastShadow(false) end)
                pool[used] = a
            end
            return a
        end
        for _, b in ipairs(e.bolts) do
            local p0, p1 = b.from(), b.to()
            if p0 and p1 then
                local dx, dy, dz = p1.X - p0.X, p1.Y - p0.Y, p1.Z - p0.Z
                local len = math.sqrt(dx * dx + dy * dy + dz * dz)
                local jag = math.min(len * 0.12, CFG.SZAP_JAG or 160)
                local pts = { p0 }
                for k = 1, b.segs - 1 do
                    local t = k / b.segs
                    pts[#pts + 1] = { X = p0.X + dx * t + (math.random() * 2 - 1) * jag, Y = p0.Y + dy * t + (math.random() * 2 - 1) * jag, Z = p0.Z + dz * t + (math.random() * 2 - 1) * jag }
                end
                pts[#pts + 1] = p1
                for k = 1, #pts - 1 do
                    local a = piece()
                    if not a then break end
                    local q0, q1 = pts[k], pts[k + 1]
                    local ex, ey, ez = q1.X - q0.X, q1.Y - q0.Y, q1.Z - q0.Z
                    local d = math.sqrt(ex * ex + ey * ey + ez * ez)
                    if d > 1 then
                        local th = b.w / 100 * (0.7 + math.random() * 0.6)
                        pcall(function()
                            a:K2_SetActorLocationAndRotation({ X = (q0.X + q1.X) / 2, Y = (q0.Y + q1.Y) / 2, Z = (q0.Z + q1.Z) / 2 },
                                { Pitch = math.deg(math.atan(ez, math.sqrt(ex * ex + ey * ey))) - 90, Yaw = math.deg(math.atan(ey, ex)), Roll = 0 }, false, {}, true)
                            a:SetActorScale3D({ X = th, Y = th, Z = d / 100 })
                            a:SetActorHiddenInGame(false)
                        end)
                    end
                end
            end
        end
    end
    -- (the rest of the pool put away)
    for k = used + 1, #pool do
        local a = pool[k]
        if valid(a) and not (e.hiddenFrom and k >= e.hiddenFrom) then pcall(function() a:SetActorHiddenInGame(true) end) end
    end
    e.hiddenFrom = used + 1
end
-- the HUD while the Zap-O-Matic Storm is picked: the Death Ray's weapon icon and crosshair
-- (the saucer's own gun underneath) show the Zap-O-Matic's instead, put back after
local ZAP_HUD = {
    { from = "Icon_Weapon_DeathRay", to = "/Game/UI/Textures/basic/Frames/Tex2D_Icon_Weapon_ZapOMatic01_png.Tex2D_Icon_Weapon_ZapOMatic01_png" },
    { from = "Crosshair_UFO_Death_Ray", to = "/Game/UI/Textures/basic/Frames/Tex2D_Crosshair_GRD_Zapo_Matic_png.Tex2D_Crosshair_GRD_Zapo_Matic_png" },
}
state.saucerZapHud = function(e, on)
    if CFG.SZAP_HUD == false then return end
    e.hud = e.hud or {}
    if not on then
        for _, h in ipairs(e.hud) do if valid(h.im) and valid(h.was) then state.setPic(h.im, h.was) end end
        e.hud = {}
        return
    end
    local n = 0
    for _, im in ipairs(FindAllOf("Image") or {}) do
        local res = nil
        pcall(function() res = im.Brush.ResourceObject end)
        local rn = valid(res) and (OK.shortName(res) or "") or ""
        for _, z in ipairs(ZAP_HUD) do
            if rn ~= "" and rn:find(z.from, 1, true) then
                local to = StaticFindObject(z.to)
                if not valid(to) then pcall(function() LoadAsset(z.to) end); to = StaticFindObject(z.to) end
                if valid(to) and state.setPic(im, to) then
                    local known = false
                    for _, h in ipairs(e.hud) do if keyOf(h.im) == keyOf(im) then known = true end end
                    if not known then e.hud[#e.hud + 1] = { im = im, was = res } end
                    n = n + 1
                end
            end
        end
    end
    if n > 0 and not e.hudLogged then e.hudLogged = true; plog("Zap-O-Matic Storm: %d HUD picture(s) switched to the Zap-O-Matic's", n) end
end
state.saucerZapClear = function(e)
    pcall(state.saucerZapHud, e, false)
    for _, a in ipairs(e.boltPool or {}) do if valid(a) then pcall(function() a:K2_DestroyActor() end) end end
    e.boltPool, e.bolts = nil, nil
end
state.saucerEmpOn = function(i) return emp[i] and emp[i].kind or nil end
state.saucerEmpMode = function(i, pc, ufo, on, kind)
    if on then
        if emp[i] then pcall(saucerTint, i, emp[i].ufo, false); if state.saucerZapClear then pcall(state.saucerZapClear, emp[i]) end end
        emp[i] = { pc = pc, ufo = ufo, kind = kind or "emp", gunState = {} }
        pcall(state.saucerLock, i, ufo, pc, "emp", { 1 })
        pcall(saucerTint, i, ufo, true, kind or "emp")
        if state.toast then pcall(state.toast, (MODW[kind or "emp"] or "?") .. " - RT fires", 2) end
        plog("P%d %s picked (saucer guns locked)", i, MODW[kind or "emp"] or "?")
    elseif emp[i] then
        if state.saucerZapClear then pcall(state.saucerZapClear, emp[i]) end
        pcall(saucerTint, i, emp[i].ufo, false)
        emp[i] = nil
        pcall(state.saucerLock, i, nil, nil, "emp", nil)
        plog("P%d saucer's own guns back", i)
        -- (after the Zap the saucer's own weapons stopped working: what's still locked on its
        -- input, written down; a weapons lock left with no reason of the mod's is taken off)
        local ii = i
        OK.later(0.5, "gunsBackCheck" .. i, function()
            local L = locks[ii]
            local ia = L and iaOf(L.pawn, L.pc)
            if not ia then return end
            local cur = {}
            pcall(function() ia.m_aLockedGroups:ForEach(function(_, e2) cur[#cur + 1] = e2:get() end) end)
            local reasons = {}
            for r, g in pairs(L.reasons or {}) do if g then reasons[#reasons + 1] = r end end
            plog("P%d saucer guns back: input locks now {%s}, the mod's reasons {%s}", ii, table.concat(cur, ","), table.concat(reasons, ","))
        end)
    end
end
OK.addTickJob("saucerEmp", 0.0, function()
    for i, e in pairs(emp) do
        local ufo = nil
        if valid(e.pc) then pcall(function() ufo = e.pc.Pawn end) end
        if not (valid(ufo) and state.wheelInSaucer and state.wheelInSaucer(ufo)) then
            state.saucerEmpMode(i, nil, nil, false)
        else
            local held = not state.trainerOpen and (OK.kbDown(e.pc, "Gamepad_RightTrigger") or (i == 1 and OK.kbDown(e.pc, "LeftMouseButton"))) or false
            local pressed = held and not e.was
            e.was = held
            if e.kind == "robo" then
                -- (Robo-Prez's twin beam, through the mod's gun powers, from under the saucer:
                -- held, a new beam takes over as each one ends - no reload - and it burns
                -- whatever it lands on)
                if state.gunFire and held and os.clock() >= (e.nextBeam or 0) then
                    e.nextBeam = os.clock() + (CFG.SAUCER_BEAM_SECONDS or 1.5) - 0.1
                    e.gunState.guns = nil
                    local ok, err = pcall(state.gunFire, "BP_Weapon_BossBeam_Roboprez", i, e.gunState, e.pc, ufo, true, true,
                        { aimPawn = ufo, origin = ufo, owner = ufo, clear = CFG.SAUCER_BEAM_CLEAR or 450, endHurt = true })
                    if not ok and not e.errLogged then e.errLogged = true; plog("P%d Robo-Prez Beam failed: %s", i, tostring(err)) end
                end
            elseif e.kind == "zap" then
                if state.saucerZapDraw then pcall(state.saucerZapDraw, e) end
                -- (the game sets its weapon pictures back now and then: kept switched)
                if os.clock() >= (e.hudAt or 0) and state.saucerZapHud then e.hudAt = os.clock() + (CFG.SZAP_HUD_EVERY or 1.5); pcall(state.saucerZapHud, e, true) end
                if held and state.saucerZap then
                    local ok, err = pcall(state.saucerZap, i, e, e.pc, ufo, pressed)
                    if not ok and not e.errLogged then e.errLogged = true; plog("P%d Zap-O-Matic Storm failed: %s", i, tostring(err)) end
                elseif not held and e.zapN then
                    plog("P%d Zap-O-Matic Storm: %d bolt(s), longest chain %d", i, e.zapN, e.zapMax or 0)
                    e.zapN, e.zapMax = nil, nil
                end
            elseif held and (empAt[i] or 0) <= os.clock() then
                pcall(state.saucerEMP, i, e.pc, ufo)
            end
        end
    end
end)
OK.onWorldChange(function() emp = {}; locks = {} end)

-- boost: tap D-pad up in the saucer for a burst of speed straight ahead.
-- Gravity drive: hold D-pad up and the saucer "falls" wherever the left stick points (aimed
-- with the camera, so look up to climb) at huge speed, with no drift: it turns on a dime and
-- stops dead the moment you let go of the stick or the button.
-- (setting its movement's speed did nothing you could feel - the saucer's own flying sets it
-- back every frame - so the saucer itself is moved, swept so walls still stop it)
local boostState = {}
local function stickAxis(pc, name)
    local ok, v = pcall(function() return pc:GetInputAnalogKeyState(OK.axisKey(name)) end)
    return (ok and type(v) == "number") and v or 0
end
local function shove(ufo, vx, vy, vz, dt)
    pcall(function()
        local l = ufo:K2_GetActorLocation()
        ufo:K2_SetActorLocation({ X = l.X + vx * dt, Y = l.Y + vy * dt, Z = l.Z + vz * dt }, true, {}, false)
    end)
    -- (its own movement told the same speed, so it doesn't fight back: that was the judder)
    pcall(function() local cm = ufo:GetMovementComponent(); cm.Velocity = { X = vx, Y = vy, Z = vz } end)
end
-- (the smooth way: the saucer's own flying, made much faster with no drift - its top speed
-- raised and its speeding up and stopping made instant - so the game moves it every frame
-- itself. Moving it from the mod judders: the mod's ticks don't line up with the frames.
-- CFG.SAUCER_DRIVE_MODE = "shove" brings the old way back)
local TUNE = { m_fLateralMaxSpeed = "speed", m_fLateralMaxAcceleration = "acc", m_fLateralBreakDeceleration = "acc", m_fLateralFriction = "fric" }
local function tune(b, ufo, on, mult)
    local mc = nil
    pcall(function() mc = ufo:GetMovementComponent() end)
    if not valid(mc) then return false end
    if on then
        -- (compared by address: a fresh handle each frame never matched, so the already-sped-up
        -- values were saved and multiplied again every frame - up to infinity, and the saucer
        -- was thrown out over the map)
        if not b.saved or keyOf(b.savedMc) ~= keyOf(mc) then
            b.saved, b.savedMc = {}, mc
            for k in pairs(TUNE) do pcall(function() local v = mc[k]; if type(v) == "number" then b.saved[k] = v end end) end
        end
        local any = false
        for k, what in pairs(TUNE) do
            local v0 = b.saved[k]
            if v0 then
                local v = (what == "speed") and v0 * mult or ((what == "acc") and math.max(v0, 1) * (CFG.SAUCER_DRIVE_ACCEL or 6) or math.max(v0, 1) * (CFG.SAUCER_DRIVE_FRICTION or 4))
                pcall(function() mc[k] = v end)
                any = true
            end
        end
        if not b.tuneLogged then
            b.tuneLogged = true
            local parts = {}
            for k, v in pairs(b.saved) do parts[#parts + 1] = string.format("%s %.0f", k, v) end
            plog("gravity drive: the saucer's own flying sped up (was %s)", #parts > 0 and table.concat(parts, ", ") or "none readable")
        end
        return any
    elseif b.saved and valid(b.savedMc) then
        for k, v in pairs(b.saved) do pcall(function() b.savedMc[k] = v end) end
        b.saved, b.savedMc = nil, nil
    end
    return true
end
OK.addTickJob("saucerBoost", 0.0, function()
    if CFG.SAUCER_BOOST == false or not state.wheelInSaucer then return end
    local now = os.clock()
    for _, c in ipairs(controllers()) do
        local pc, i = c.pc, c.slot
        local ufo = nil
        if valid(pc) then pcall(function() ufo = pc.Pawn end) end
        local b = boostState[i] or {}
        boostState[i] = b
        local dt = math.min(0.05, now - (b.at or now))
        b.at = now
        local inS = valid(ufo) and state.wheelInSaucer(ufo) and not state.trainerOpen
        local down = inS and OK.kbDown(pc, CFG.SAUCER_BOOST_KEY or "Gamepad_DPad_Up") or false
        if down and not b.was then b.pressAt = now end
        local held = down and b.pressAt and now - b.pressAt >= (CFG.SAUCER_DRIVE_HOLD or 0.3)
        if held and CFG.SAUCER_GRAVITY_DRIVE ~= false then
            if not b.driving then b.driving = true; plog("P%d gravity drive on", i) end
            local tuned = CFG.SAUCER_DRIVE_MODE ~= "shove" and tune(b, ufo, true, CFG.SAUCER_DRIVE_MULT or 3)
            -- (it held its height: last time it was flung far up out of the map)
            if tuned and CFG.SAUCER_DRIVE_HOLD_HEIGHT ~= false then pcall(function()
                local l = ufo:K2_GetActorLocation()
                b.z0 = b.z0 or l.Z
                if l.Z > b.z0 + 60 then
                    ufo:K2_SetActorLocation({ X = l.X, Y = l.Y, Z = b.z0 + 60 }, false, {}, false)
                    local mc = ufo:GetMovementComponent()
                    local v = mc.Velocity
                    if v.Z > 0 then mc.Velocity = { X = v.X, Y = v.Y, Z = 0 } end
                end
            end) end
            if not tuned then pcall(function()
                local cam = pc.PlayerCameraManager
                local f, r = cam:GetActorForwardVector(), cam:GetActorRightVector()
                -- (level: forward and back follow the stick's direction only, not the camera's tilt)
                local fl = math.max(0.001, math.sqrt(f.X * f.X + f.Y * f.Y))
                f = { X = f.X / fl, Y = f.Y / fl, Z = 0 }
                local rl = math.max(0.001, math.sqrt(r.X * r.X + r.Y * r.Y))
                r = { X = r.X / rl, Y = r.Y / rl, Z = 0 }
                local lx, ly = stickAxis(pc, "Gamepad_LeftX"), stickAxis(pc, "Gamepad_LeftY")
                if i == 1 and math.abs(lx) + math.abs(ly) < 0.1 then
                    -- (keyboard: W A S D)
                    ly = (OK.kbDown(pc, "W") and 1 or 0) - (OK.kbDown(pc, "S") and 1 or 0)
                    lx = (OK.kbDown(pc, "D") and 1 or 0) - (OK.kbDown(pc, "A") and 1 or 0)
                end
                local mag = math.min(1, math.sqrt(lx * lx + ly * ly))
                if mag > 0.15 then
                    local sp = (CFG.SAUCER_DRIVE_SPEED or 15000) * mag
                    local vx, vy, vz = f.X * ly + r.X * lx, f.Y * ly + r.Y * lx, f.Z * ly + r.Z * lx
                    local l = math.max(0.001, math.sqrt(vx * vx + vy * vy + vz * vz))
                    shove(ufo, vx / l * sp, vy / l * sp, vz / l * sp, dt)
                else
                    shove(ufo, 0, 0, 0, dt)   -- (hangs dead still)
                end
            end) end
        else
            if b.driving then b.driving = false; plog("P%d gravity drive off", i) end
            b.z0 = nil
            if b.saved and not (b.untilT and now < b.untilT) then tune(b, ufo, false) end
            -- a quick tap: the burst
            if not down and b.was and b.pressAt and now - b.pressAt < (CFG.SAUCER_DRIVE_HOLD or 0.3) and now > (b.readyAt or 0) and inS then
                b.untilT, b.readyAt = now + (CFG.SAUCER_BOOST_SECONDS or 1.2), now + (CFG.SAUCER_BOOST_COOLDOWN or 2.5)
                plog("P%d saucer boost", i)
            end
            -- (the burst through the game's own flying left the saucer stuck in place afterwards:
            -- the burst moves it directly now, and its flying is left alone)
            if b.untilT and now < b.untilT and inS and CFG.SAUCER_BOOST_TUNE == true and tune(b, ufo, true, CFG.SAUCER_BOOST_MULT or 2.5) then
                -- (the burst: straight ahead, through the game's own flying)
                pcall(function()
                    local f = pc.PlayerCameraManager:GetActorForwardVector()
                    local fl = math.max(0.001, math.sqrt(f.X * f.X + f.Y * f.Y))
                    ufo:AddMovementInput({ X = f.X / fl, Y = f.Y / fl, Z = 0 }, 1.0, true)
                end)
            elseif b.untilT and now < b.untilT and inS then
                pcall(function()
                    local f = pc.PlayerCameraManager:GetActorForwardVector()
                    local fl = math.max(0.001, math.sqrt(f.X * f.X + f.Y * f.Y))
                    f = { X = f.X / fl, Y = f.Y / fl, Z = 0 }
                    -- (eases off over the burst instead of ending at full speed)
                    local left = math.max(0, (b.untilT - now) / (CFG.SAUCER_BOOST_SECONDS or 1.2))
                    local sp = (CFG.SAUCER_BOOST_SPEED or 6000) * (0.3 + 0.7 * left)
                    shove(ufo, f.X * sp, f.Y * sp, 0, dt)
                end)
            end
            if b.untilT and (now >= b.untilT or not inS) then
                b.untilT = nil
                -- (its speed taken off at the end: left at the burst's speed, the saucer kept going
                -- and went far out over the map)
                pcall(function() local mc = ufo:GetMovementComponent(); mc.Velocity = { X = 0, Y = 0, Z = 0 } end)
                pcall(function()
                    local mc = ufo:GetMovementComponent()
                    plog("P%d saucer boost over: its flying now max speed %s, accel %s, brake %s, friction %s, movement mode %s", i,
                        tostring(mc.m_fLateralMaxSpeed), tostring(mc.m_fLateralMaxAcceleration), tostring(mc.m_fLateralBreakDeceleration), tostring(mc.m_fLateralFriction), tostring(mc.MovementMode))
                end)
            end
        end
        if not down then b.pressAt = nil end
        b.was = down
    end
end)

-- (for the saucer bodyguard idea: does the saucer stay in the world while you're on foot?)
local probe = { was = nil }
OK.addTickJob("saucerProbe", 1.0, function()
    local pc = OK.player1Controller and OK.player1Controller()
    local pw = nil
    if valid(pc) then pcall(function() pw = pc.Pawn end) end
    if not (valid(pw) and state.wheelInSaucer) then return end
    local inS = state.wheelInSaucer(pw)
    if probe.was == true and not inS then probe.at = os.clock() + 5 end
    probe.was = inS
    if probe.at and os.clock() > probe.at then
        probe.at = nil
        local list = {}
        pcall(function() list = FindAllOf("BP_PlayerUFO_C") or {} end)
        local parts = {}
        for _, u in ipairs(list) do
            local l, hid = locOf(u), nil
            pcall(function() hid = u.bHidden end)
            local pl = locOf(pw)
            parts[#parts + 1] = string.format("%s %s m away, hidden %s", OK.shortName(u) or "?", (l and pl) and string.format("%.0f", dist2(l, pl) / 100) or "?", tostring(hid))
        end
        plog("Saucer probe on foot: %d saucer(s) in the world%s", #list, #parts > 0 and (": " .. table.concat(parts, "; ")) or "")
    end
end)

------------------------------------------------------------------------------------------
-- Crypto's PK from a puppet or a vehicle (R3): his mind still reaches out while he drives a
-- body or a car. R3 picks up the person or car under the crosshair, it hangs in front of you
-- and follows where you look; R3 again throws it where you look. (Puppets whose own moves
-- use R3 - the bosses - keep that button for their moves.)
------------------------------------------------------------------------------------------
local held = {}
local function srcFor(i)
    if state.vehiclePilotAt and state.vehiclePilotAt(i) and state.vehicleCarOf then return state.vehicleCarOf(i), "car" end
    if state.puppetBusy and state.puppetBusy(i) and state.puppetBody then
        if state.puppetR3Free and not state.puppetR3Free(i) then return nil, "busy" end
        return state.puppetBody(i), "puppet"
    end
    return nil
end
local function letGo(i, throw, pc)
    local h = held[i]
    held[i] = nil
    if not h then return end
    if h.cm and valid(h.cm) then
        pcall(function() h.cm.GravityScale = h.g or 1 end)
        pcall(function() h.cm:SetMovementMode(3, 0) end)
    end
    if throw and valid(h.t) and valid(pc) then
        local f = nil
        pcall(function() f = pc.PlayerCameraManager:GetActorForwardVector() end)
        -- (build 353, Keaton: "pk as puppets is buggy not like crypto pk": it flew along the
        -- camera's line, not at what the crosshair is on - Crypto's goes where he aims)
        pcall(function()
            local src = h.src
            local at = state.aimHit and valid(src) and state.aimHit(pc, src, CFG.BODY_PK_THROW_RANGE or 8000)
            local l = h.t:K2_GetActorLocation()
            if at and l then
                local dx, dy, dz = at.X - l.X, at.Y - l.Y, at.Z - l.Z
                local d = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
                if d > 150 then f = { X = dx / d, Y = dy / d, Z = dz / d } end
            end
        end)
        if f and state.wheelFling then
            local sp = CFG.BODY_PK_THROW or 3200
            pcall(state.wheelFling, h.t, { X = f.X * sp, Y = f.Y * sp, Z = f.Z * sp + 300 }, h.car)
        end
        plog("P%d PK (%s): threw %s", i, h.from, OK.nameOf(h.t) or "?")
    end
end
OK.addTickJob("bodyPK", 0.0, function()
    if CFG.BODY_PK == false then return end
    local now = os.clock()
    for _, c in ipairs(controllers()) do
        local pc, i = c.pc, c.slot
        local src, from = nil, nil
        if valid(pc) then src, from = srcFor(i) end
        -- (a puppet: RB, as Crypto's own PK; a car: R3 - RB drifts)
        local pkKey = (from == "puppet") and (CFG.BODY_PK_PUPPET_KEY or "Gamepad_RightShoulder") or "Gamepad_RightThumbstick"
        local r3 = valid(pc) and OK.kbDown(pc, pkKey) or false
        local edge = r3 and not boostState["pk" .. i]
        -- (a puppet's PK works like Crypto's own: hold RB to hold it, let go to throw - a second
        -- press never came through to throw)
        local released = (from == "puppet") and CFG.BODY_PK_PUPPET_TAP ~= true and not r3 and boostState["pk" .. i] == true
        -- (not with L3 down too - L3 + R3 calls the saucer - or Select, or the trainer open)
        if edge and valid(pc) and (state.trainerOpen or OK.kbDown(pc, "Gamepad_Special_Left") or (pkKey == "Gamepad_RightThumbstick" and OK.kbDown(pc, "Gamepad_LeftThumbstick"))) then edge = false end
        boostState["pk" .. i] = r3
        if not valid(src) then
            if held[i] then letGo(i, false, pc) end
            if boostState["pkRetOn" .. i] and state.texMarkerHide then pcall(state.texMarkerHide, "puppetPK" .. i); boostState["pkRetOn" .. i] = nil end
        else
            if released and held[i] then
                letGo(i, true, pc)
            elseif edge then
                if held[i] then
                    letGo(i, true, pc)
                else
                    -- pick up: a person under the crosshair, else a car near where you aim
                    local t, isCar = nil, false
                    if state.wheelAimedNPC then pcall(function() t = state.wheelAimedNPC(pc, src, CFG.BODY_PK_RANGE or 5000) end) end
                    if valid(t) and OK.keyOf(t) == OK.keyOf(src) then t = nil end
                    if not valid(t) and state.aimHit and state.wheelCars then
                        local at = state.aimHit(pc, src, CFG.BODY_PK_RANGE or 5000)
                        if at then
                            for _, v in ipairs(state.wheelCars()) do
                                local vl = valid(v) and OK.keyOf(v) ~= OK.keyOf(src) and locOf(v)
                                if vl and dist2(vl, at) < 450 then t, isCar = v, true break end
                            end
                        end
                    end
                    if valid(t) then
                        local h = { t = t, car = isCar, from = from, src = src }
                        if not isCar then
                            pcall(function() h.cm = t.CharacterMovement end)
                            pcall(function() h.g = h.cm.GravityScale; h.cm.GravityScale = 0; h.cm:SetMovementMode(5, 0) end)
                        end
                        held[i] = h
                        plog("P%d PK (%s): picked up %s", i, from, OK.nameOf(t) or "?")
                    else
                        plog("P%d PK (%s): nothing to pick up there", i, from)
                    end
                end
            end
            local h = held[i]
            if h then
                if not valid(h.t) or (state.deadChar and not h.car and state.deadChar(h.t) and now - (h.deadAt or now) > 3) then
                    letGo(i, false, pc)
                else
                    -- it hangs in front of the body or the car, where you look
                    pcall(function()
                        local cam = pc.PlayerCameraManager
                        local f = cam:GetActorForwardVector()
                        local sl = src:K2_GetActorLocation()
                        local d = h.car and (CFG.BODY_PK_CAR_DIST or 900) or (CFG.BODY_PK_DIST or 450)
                        local want = { X = sl.X + f.X * d, Y = sl.Y + f.Y * d, Z = sl.Z + 150 + f.Z * d * 0.6 }
                        local l = h.t:K2_GetActorLocation()
                        local dx, dy, dz = want.X - l.X, want.Y - l.Y, want.Z - l.Z
                        if h.car then
                            local k = math.min(1, (CFG.BODY_PK_CAR_FOLLOW or 6) * (now - (h.at or now)))
                            h.t:K2_SetActorLocation({ X = l.X + dx * k, Y = l.Y + dy * k, Z = l.Z + dz * k }, false, {}, true)
                            pcall(function() if valid(h.t.RootComponent) then h.t.RootComponent:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false, FName("None")) end end)
                        elseif valid(h.cm) then
                            -- (held steady where you look, as Crypto's PK holds: no overshoot,
                            -- a top speed, and kept turning slowly)
                            local k = CFG.BODY_PK_FOLLOW or 8
                            local vx, vy, vz = dx * k, dy * k, dz * k
                            local vm = math.sqrt(vx * vx + vy * vy + vz * vz)
                            local top = CFG.BODY_PK_TOP_SPEED or 2500
                            if vm > top then vx, vy, vz = vx / vm * top, vy / vm * top, vz / vm * top end
                            h.cm.Velocity = { X = vx, Y = vy, Z = vz }
                            pcall(function() h.t:K2_AddActorWorldRotation({ Pitch = 0, Yaw = 90 * (now - (h.at or now)), Roll = 0 }, false, {}, true) end)
                        end
                    end)
                    h.at = now
                end
            end
            -- (a puppet's PK marked with prototype reticle 9 - the psi lock - on what it holds,
            -- or on who it would pick up)
            if from == "puppet" and CFG.BODY_PK_RETICLE ~= false and state.texMarkerAt then
                local tgt = held[i] and held[i].t or nil
                if not tgt and state.wheelAimedNPC and now >= (boostState["pkAimAt" .. i] or 0) then
                    boostState["pkAimAt" .. i] = now + 0.1
                    pcall(function() boostState["pkAim" .. i] = state.wheelAimedNPC(pc, src, CFG.BODY_PK_RANGE or 5000) end)
                end
                tgt = tgt or boostState["pkAim" .. i]
                local tl = valid(tgt) and OK.keyOf(tgt) ~= OK.keyOf(src) and locOf(tgt)
                if tl then
                    pcall(state.texMarkerAt, "puppetPK" .. i, pc, CFG.BODY_PK_RETICLE_NAME or "Crosshair_PSI_Lock", { X = tl.X, Y = tl.Y, Z = tl.Z + 40 }, held[i] and 72 or 52, nil)
                    boostState["pkRetOn" .. i] = true
                elseif boostState["pkRetOn" .. i] and state.texMarkerHide then
                    pcall(state.texMarkerHide, "puppetPK" .. i); boostState["pkRetOn" .. i] = nil
                end
            elseif boostState["pkRetOn" .. i] and state.texMarkerHide then
                pcall(state.texMarkerHide, "puppetPK" .. i); boostState["pkRetOn" .. i] = nil
            end
        end
    end
end)
OK.onWorldChange(function() held = {} end)

------------------------------------------------------------------------------------------
-- L3 / R3 as a power's second use (Tether hook, spider legs, cloak decoys): only a clean tap
-- counts. It fires when the stick is let go, and only if, all the while it was down, nothing
-- else was using the sticks or the shoulder buttons: the other stick (L3 + R3 calls the saucer),
-- PK (RB held, something held, the game's own PK button), LB (the weapon wheel), Select (skins),
-- the power wheel or the trainer open, the free camera, a cutscene, a puppet, a car or the
-- saucer, the game's own mind power in use - and not if it was held long (over 0.6 s).
------------------------------------------------------------------------------------------
local taps = {}
local function stickBusy(i, pc, pawn, other)
    local kb = OK.kbDown
    if state.trainerOpen or state.freecamOn then return "menu" end
    if kb(pc, other) then return "both sticks" end
    if kb(pc, "Gamepad_RightShoulder") or kb(pc, "Gamepad_LeftShoulder") or kb(pc, "Gamepad_Special_Left") or kb(pc, "Gamepad_Special_Right") then return "a shoulder or Select" end
    if (state.pkRB and state.pkRB[i]) or (state.pkHolding and state.pkHolding[i]) then return "PK" end
    if state.pkHeldOf then local okH, t = pcall(state.pkHeldOf, pawn); if okH and t then return "PK" end end
    local P = state.wheelP
    if P and P[i] and P[i].overlay then return "power wheel" end
    if state.inCutscene and state.inCutscene(pc) then return "cutscene" end
    if (state.puppetBusy and state.puppetBusy(i)) or (state.vehiclePilotAt and state.vehiclePilotAt(i)) then return "puppet or car" end
    if state.wheelInSaucer and state.wheelInSaucer(pawn) then return "saucer" end
    local busy = nil
    pcall(function()
        local v = pawn.Mesh:GetAnimInstance().m_pVariables
        if v.m_bIsPKButtonBeeingHeld == true then busy = "PK" end
    end)
    return busy
end
state.stickBusy = stickBusy
-- which: "L3" or "R3"; true once, on letting go of a clean tap
state.stickTap = function(i, pc, pawn, which)
    local key = (which == "R3") and "Gamepad_RightThumbstick" or "Gamepad_LeftThumbstick"
    local other = (which == "R3") and "Gamepad_LeftThumbstick" or "Gamepad_RightThumbstick"
    local t = taps[i .. which] or {}
    taps[i .. which] = t
    local down = valid(pc) and OK.kbDown(pc, key) or false
    if i == 1 and which == "L3" and not down and valid(pc) then down = OK.kbDown(pc, "MiddleMouseButton") end
    local now = os.clock()
    if down then
        if not t.at then t.at, t.spoiled = now, nil end
        local why = stickBusy(i, pc, pawn, other)
        if why then t.spoiled = why end
        return false
    end
    if not t.at then return false end
    local held = now - t.at
    local spoiled = t.spoiled
    t.at, t.spoiled = nil, nil
    if spoiled or held > (CFG.STICK_TAP_MAX or 0.6) then
        if not state.stickTapLogged then state.stickTapLogged = true; plog("P%d %s not used for the power (%s)", i, which, spoiled or "held too long") end
        return false
    end
    return true
end
OK.onWorldChange(function() taps = {} end)

------------------------------------------------------------------------------------------
-- Spider Legs (power wheel, LT turns them on and off): four long mechanical legs from
-- Crypto's back, in the saucer's own metal, stepping on their own as he walks. He walks
-- much faster with them, and walking into a wall climbs it. (First version: the legs are
-- drawn by the mod from simple shapes, each step placed by the mod.)
------------------------------------------------------------------------------------------
local spider = {}
local CYL, SPH = "/Engine/BasicShapes/Cylinder.Cylinder", "/Engine/BasicShapes/Sphere.Sphere"
local UFO_MESH = "/Game/Meshes/Vehicles/UFO.UFO"
if state.bankAdd then pcall(state.bankAdd, UFO_MESH); pcall(state.bankAdd, "/Game/Animation/Characters/Crypto/Locomotion_Unarmed/Flying/c_unarmed_fly_N_ascent.c_unarmed_fly_N_ascent") end
local function legMetal()
    -- the saucer's plain hull metal (its glowing light-strip material looked like neon tubes):
    -- the slot whose name says hull / body / metal, else its first
    local m, names = nil, {}
    pcall(function()
        local mesh = StaticFindObject(UFO_MESH)
        local n = mesh.Materials:GetArrayNum()
        local pick = nil
        for k = 1, n do
            local mi = nil
            pcall(function() mi = mesh.Materials[k].MaterialInterface end)
            local nm = valid(mi) and (OK.shortName(mi) or "?") or "-"
            names[#names + 1] = k .. "=" .. nm
            local lo = nm:lower()
            if not pick and valid(mi) and (lo:find("hull") or lo:find("body") or lo:find("metal") or lo:find("base") or lo:find("main")) and not lo:find("light") and not lo:find("glow") then pick = mi end
            -- (the saucer's own hull: the first pick was its cockpit's, neon lines all over)
            if valid(mi) and (nm == (CFG.SPIDER_MATERIAL or "Spaceship_01")) then pick = mi; names[#names] = names[#names] .. "*" end
        end
        if CFG.SPIDER_MATERIAL_SLOT then pcall(function() pick = mesh.Materials[CFG.SPIDER_MATERIAL_SLOT].MaterialInterface end) end
        m = pick or mesh.Materials[1].MaterialInterface
    end)
    if not state.spiderMatLogged then state.spiderMatLogged = true; plog("Spider Legs: saucer materials %s; using %s", table.concat(names, ", "), valid(m) and OK.shortName(m) or "none") end
    return valid(m) and m or nil
end
local function piece(meshPath, mat)
    local mesh = StaticFindObject(meshPath)
    local cls = StaticFindObject("/Script/Engine.StaticMeshActor")
    if not (valid(mesh) and valid(cls)) then return nil end
    local a = nil
    pcall(function() a = OK.getWorld():SpawnActor(cls, { X = 0, Y = 0, Z = -100000 }, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
    if not valid(a) then return nil end
    pcall(function()
        local c = a.StaticMeshComponent
        c:SetMobility(2)
        c:SetStaticMesh(mesh)
        c:SetCollisionEnabled(0)
        c:SetCastShadow(true)
        if mat then state.setMat(c, 0, mat) end
    end)
    return a
end
local function lay(a, p0, p1, w)
    if not valid(a) then return end
    local dx, dy, dz = p1.X - p0.X, p1.Y - p0.Y, p1.Z - p0.Z
    local d = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
    pcall(function()
        a:K2_SetActorLocationAndRotation({ X = (p0.X + p1.X) / 2, Y = (p0.Y + p1.Y) / 2, Z = (p0.Z + p1.Z) / 2 },
            { Pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy))) - 90, Yaw = math.deg(math.atan(dy, dx)), Roll = 0 }, false, {}, true)
        a:SetActorScale3D({ X = w, Y = w, Z = d / 100 })
    end)
end
local function put(a, p, s)
    if not valid(a) then return end
    pcall(function() a:K2_SetActorLocation(p, false, {}, true); a:SetActorScale3D({ X = s, Y = s, Z = s }) end)
end
-- four legs: front-left, front-right, back-left, back-right (forward, side); diagonal pairs step together
local LEGS = { { 0.75, -1 }, { 0.75, 1 }, { -0.75, -1 }, { -0.75, 1 } }
local PAIR = { 1, 2, 2, 1 }
-- The legs' look (Trainer > Test run): the plain metal pieces (default), or the new 3D leg
-- (model_spider_leg.lua, our own design, the same one Reprobed uses), drawn a part at a time
-- after the legs come out; until a part is drawn, and if drawing fails, the plain pieces stay.
local LOOKS = { "Plain metal (default)", "New 3D legs (test)" }
-- (build 333: Keaton liked the new 3D legs - they're the Tether's own look now; if they can't
-- be drawn the plain ones stay, as before. CFG.SPIDER_PLAIN = true keeps the plain ones)
state.spiderLook = state.spiderLook or (CFG.SPIDER_PLAIN == true and LOOKS[1] or LOOKS[2])
state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_spiderlook", page = 15,
    label = "TEST  Spider Legs look (takes effect the next time they come out)", options = LOOKS,
    show = function() return CFG.SPIDER_LOOK_ROW == true end,
    get = function() return state.spiderLook end,
    set = function(v) state.spiderLook = v; plog("Spider Legs look: %s", v) end }
-- a rotation whose X runs along x and whose Z faces z (the 3D leg runs along its X from its joint)
local function turn(x, z)
    local l = math.max(1e-6, math.sqrt(x.X ^ 2 + x.Y ^ 2 + x.Z ^ 2))
    x = { X = x.X / l, Y = x.Y / l, Z = x.Z / l }
    local d = x.X * z.X + x.Y * z.Y + x.Z * z.Z
    z = { X = z.X - x.X * d, Y = z.Y - x.Y * d, Z = z.Z - x.Z * d }
    l = math.max(1e-6, math.sqrt(z.X ^ 2 + z.Y ^ 2 + z.Z ^ 2))
    z = { X = z.X / l, Y = z.Y / l, Z = z.Z / l }
    local y = { X = z.Y * x.Z - z.Z * x.Y, Y = z.Z * x.X - z.X * x.Z }
    local yaw = math.atan(x.Y, x.X)
    local sx, sy = -math.sin(yaw), math.cos(yaw)
    return { Pitch = math.deg(math.atan(x.Z, math.sqrt(x.X ^ 2 + x.Y ^ 2))), Yaw = math.deg(yaw), Roll = math.deg(math.atan(z.X * sx + z.Y * sy, y.X * sx + y.Y * sy)) }
end
local function spiderOff(i)
    local s = spider[i]
    spider[i] = nil
    if not s then return end
    if s.posed and valid(s.pawn) then pcall(function() s.pawn.Mesh:GetAnimInstance():StopSlotAnimation(0.25, FName("DefaultSlot")) end) end
    if s.paused and valid(s.pawn) then pcall(function() s.pawn.Mesh.bPauseAnims = false end) end
    for _, a in ipairs(s.parts) do if valid(a) then pcall(function() a:K2_DestroyActor() end) end end
    if valid(s.cm) then
        if s.speed then pcall(function() s.cm.MaxWalkSpeed = s.speed end) end
        pcall(function() s.cm:SetMovementMode(3, 0) end)
    end
    if s.meshRel and valid(s.pawn) then pcall(function() s.pawn.Mesh:K2_SetRelativeLocation(s.meshRel, false, {}, true) end) end
    if s.capH and valid(s.cap) then pcall(function() s.cap:SetCapsuleHalfHeight(s.capH, true) end) end
    plog("P%d Spider Legs off", i)
end
local function spiderOn(i, pawn)
    local mat = legMetal()
    local s = { pawn = pawn, parts = {}, legs = {} }
    pcall(function() s.cm = pawn.CharacterMovement end)
    for k = 1, 4 do
        -- (shaped like the saucer's own landing legs: a thick strut out from the pack, a big
        -- knee joint, a shin that narrows to a piston, a flat foot pad)
        local leg = { thigh = piece(CYL, mat), shin = piece(CYL, mat), shin2 = piece(CYL, mat), knee = piece(SPH, mat), pad = piece(SPH, mat), foot = nil, stepT = nil }
        for _, a in ipairs({ leg.thigh, leg.shin, leg.shin2, leg.knee, leg.pad }) do if a then s.parts[#s.parts + 1] = a end end
        s.legs[k] = leg
    end
    local hub = piece(SPH, mat)
    if hub then s.hub = hub; s.parts[#s.parts + 1] = hub end
    -- (every part rides on his capsule between updates: placed 30 times a second while he
    -- moves every frame, they lagged a frame or two behind him and shook)
    pcall(function() s.cap = pawn.CapsuleComponent end)
    if not valid(s.cap) then pcall(function() s.cap = pawn:K2_GetRootComponent() end) end
    for _, a in ipairs(s.parts) do pcall(function() a:K2_AttachToComponent(s.cap, FName("None"), 1, 1, 1, false) end) end
    pcall(function() s.capH = s.cap:GetUnscaledCapsuleHalfHeight() end)
    -- where his jetpack really is (its effect actor rides on his back), kept as a fixed spot
    -- relative to him, so the legs come out of it without swinging with his walk
    pcall(function()
        local B = pawn:K2_GetActorLocation()
        local yaw = math.rad(pawn:K2_GetActorRotation().Yaw)
        local fx, fy = math.cos(yaw), math.sin(yaw)
        for _, jp in ipairs(FindAllOf("BP_Jetpack_FX_C") or {}) do
            local par = nil
            pcall(function() par = jp:GetAttachParentActor() end)
            if valid(par) and OK.keyOf(par) == OK.keyOf(pawn) then
                local l = jp:K2_GetActorLocation()
                local dx, dy = l.X - B.X, l.Y - B.Y
                s.jp = { f = dx * fx + dy * fy, r = dx * -fy + dy * fx, z = l.Z - B.Z }
                break
            end
        end
    end)
    plog("P%d Spider Legs: jetpack spot %s, capsule half height %s", i,
        s.jp and string.format("%.0f back, %.0f side, %.0f up", -s.jp.f, s.jp.r, s.jp.z) or "not found (a guess)", tostring(s.capH))
    if valid(s.cm) then
        pcall(function() s.speed = s.cm.MaxWalkSpeed; s.cm.MaxWalkSpeed = s.speed * (CFG.SPIDER_SPEED or 2.0) end)
    end
    spider[i] = s
    if state.spiderLook == LOOKS[2] then
        if state.modelPart and state.modelLeg and state.modelLeg() then
            s.todo, s.mat = {}, mat
            for k = 1, 4 do s.todo[#s.todo + 1] = { k, "upper" }; s.todo[#s.todo + 1] = { k, "lower" } end
        else plog("P%d Spider Legs: the 3D leg isn't available, plain legs", i) end
    end
    plog("P%d Spider Legs on (%d parts, saucer metal %s, walk speed %s)", i, #s.parts, mat and "yes" or "no", tostring(s.speed))
end
OK.addTickJob("spiderLook", 0.25, function()
    for i, s in pairs(spider) do
        local t = s.todo and table.remove(s.todo, 1)
        if t then
            local leg, what = s.legs[t[1]], t[2]
            local a, why = nil, nil
            local okM, r1, r2 = pcall(state.modelPart, state.modelLeg()[what], what .. " leg " .. t[1], s.mat)
            if okM then a, why = r1, r2 else why = tostring(r1) end
            if valid(a) and valid(s.cap) then
                pcall(function() a:K2_AttachToComponent(s.cap, FName("None"), 1, 1, 1, false) end)
                s.parts[#s.parts + 1] = a
                leg[what .. "M"] = a
                -- the plain pieces it stands in for go away
                local old = what == "upper" and { leg.thigh, leg.knee } or { leg.shin, leg.shin2, leg.pad }
                for _, o in ipairs(old) do if valid(o) then pcall(function() o:SetActorHiddenInGame(true) end) end end
                if #s.todo == 0 then plog("P%d Spider Legs: 3D legs drawn", i) end
            else
                plog("P%d Spider Legs: the 3D leg couldn't be drawn (%s): plain legs", i, tostring(why))
                s.todo = nil
            end
        end
    end
end)
state.spiderToggle = function(i, pawn)
    if spider[i] then spiderOff(i) else spiderOn(i, pawn) end
end
state.spiderOn = function(i) return spider[i] ~= nil end

OK.addTickJob("spiderLegs", CFG.SPIDER_TICK or 0.03, function()   -- (30 times a second: every frame cost 70 ms a second)
    local now = os.clock()
    for i, s in pairs(spider) do
        local pawn = s.pawn
        local pc = nil
        for _, c in ipairs(controllers()) do if c.slot == i then pc = c.pc end end
        local cur = nil
        if valid(pc) then pcall(function() cur = pc.Pawn end) end
        -- (off too once the Psychic Tether isn't the power picked: they stayed on before)
        local tetherOn = true
        pcall(function()
            local P, POW = state.wheelP, state.wheelPOWERS
            local pw = P and P[i] and POW and POW[P[i].power or 1]
            if pw and CFG.SPIDER_OWN_POWER ~= true then tetherOn = (pw.cast == "tether") end
        end)
        if not valid(pawn) or not cur or OK.keyOf(cur) ~= OK.keyOf(pawn) or (state.deadChar and state.deadChar(pawn)) or not tetherOn then
            spiderOff(i)
        else
            local B = locOf(pawn)
            local yaw = 0
            pcall(function() yaw = math.rad(pawn:K2_GetActorRotation().Yaw) end)
            local fx, fy = math.cos(yaw), math.sin(yaw)
            local rx, ry = -fy, fx
            local vel = { X = 0, Y = 0, Z = 0 }
            pcall(function() vel = pawn:GetVelocity() end)
            local hsp = math.sqrt(vel.X * vel.X + vel.Y * vel.Y)
            -- the jetpack: rising through the air for a while (not climbing) folds the legs
            -- away for good - turned on again from the wheel when wanted
            local mm = nil
            pcall(function() mm = s.cm.MovementMode end)
            -- (the jetpack flies him in the "flying" movement mode, not falling: that was missed)
            local jetting = false
            pcall(function()
                local jc = pawn.m_pJetpackPilotComponent
                if valid(jc) then
                    for _, f in ipairs({ "m_bIsJetpackActive", "m_bJetpackActive", "m_bIsActive", "bIsActive" }) do
                        local okJ, v = pcall(function() return jc[f] end)
                        if okJ and v == true then jetting = true end
                    end
                end
            end)
            local rising = (mm == 3 or mm == 5) and vel.Z > (CFG.SPIDER_JET_RISE or 150)
            if not s.climb and (jetting or rising or (mm == 5 and (s.groundD or 0) - (s.lift or 0) > 250)) then s.riseSince = s.riseSince or now else s.riseSince = nil end
            if mm ~= s.mmLogged then s.mmLogged = mm; plog("P%d Spider Legs: his movement mode %s%s", i, tostring(mm), jetting and " (jetpack)" or "") end
            if CFG.SPIDER_JETPACK_FOLDS ~= false and s.riseSince and now - s.riseSince > (CFG.SPIDER_JET_SECONDS or 0.6) then
                plog("P%d Spider Legs: jetpack used - legs folded away (turn them on again from the wheel)", i)
                spiderOff(i)
                -- (the rest of this pass finds its parts gone; its height is already put back)
                s.capH, s.posed = nil, false
            end
            -- his own legs still: he rides, in his flying pose, while the legs walk
            if CFG.SPIDER_RIDE_POSE ~= false and spider[i] and now >= (s.poseAt or 0) then
                s.poseAt = now + (CFG.SPIDER_POSE_EVERY or 5)
                pcall(function()
                    local an = StaticFindObject(CFG.SPIDER_RIDE_ANIM or "/Game/Animation/Characters/Crypto/Locomotion_Unarmed/Flying/c_unarmed_fly_N_ascent.c_unarmed_fly_N_ascent")
                    if not valid(an) then if not s.poseMiss then s.poseMiss = true; plog("Spider Legs: his riding pose isn't loaded") end return end
                    local ai = pawn.Mesh:GetAnimInstance()
                    if not s.pauseInstead and not ai:IsPlayingSlotAnimation(an, FName("DefaultSlot")) then
                        ai:PlaySlotAnimationAsDynamicMontage(an, FName("DefaultSlot"), 0.25, 0.25, 1.0, 1000, -1, 0)
                        s.posed = true
                        s.tries = (s.tries or 0) + 1
                        -- (his animations had no slot for it: he kept walking. Then his own
                        -- animation is held still instead, at a moment he's standing)
                        if s.tries >= 2 then s.pauseInstead = true; plog("P%d Spider Legs: his riding pose didn't take - his own animation is held still instead", i) end
                    end
                end)
            end
            -- (the slot pose showed as playing but he went on walking: held still is the default)
            if CFG.SPIDER_RIDE_SLOT ~= true then s.pauseInstead = true end
            if s.pauseInstead and not s.paused and hsp < 40 then
                pcall(function() pawn.Mesh.bPauseAnims = true end)
                s.paused = true
            end
            -- climbing: walking into a wall (pushing on, barely moving) climbs it
            if valid(s.cm) and CFG.SPIDER_CLIMB ~= false then
                local inp = { X = 0, Y = 0, Z = 0 }
                pcall(function() inp = pawn:GetLastMovementInputVector() end)
                local im = math.sqrt((inp.X or 0) ^ 2 + (inp.Y or 0) ^ 2)
                if im > 0.5 and hsp < 60 and not s.climb and now - (s.pushAt or now) > 0.25 then
                    s.climb = true
                    pcall(function() s.cm:SetMovementMode(5, 0) end)
                    plog("P%d Spider Legs: climbing", i)
                elseif im > 0.5 and hsp < 60 then
                    s.pushAt = s.pushAt or now
                else
                    s.pushAt = nil
                end
                if s.climb then
                    s.climbAt = s.climbAt or now
                    -- (over the top: no wall in front any more for a moment - it kept climbing
                    -- up into the air before, since the old check was reset every tick)
                    if s.wallAhead then s.noWallSince = nil else s.noWallSince = s.noWallSince or now end
                    local cleared = s.noWallSince and now - s.noWallSince > (CFG.SPIDER_CLIMB_CLEAR or 0.25) and now - s.climbAt > 0.4
                    if im < 0.3 or cleared then
                        s.climb, s.climbAt, s.noWallSince = false, nil, nil
                        pcall(function() s.cm:SetMovementMode(3, 0) end)
                        -- (a little push forward on to the roof)
                        if cleared then pcall(function() s.cm.Velocity = { X = fx * 300, Y = fy * 300, Z = 150 } end) end
                    else
                        pcall(function() s.cm.Velocity = { X = (inp.X or 0) * 150, Y = (inp.Y or 0) * 150, Z = CFG.SPIDER_CLIMB_SPEED or 550 } end)
                        s.climbHop = now
                    end
                end
            end
            -- the ground under him and a wall in front (10 times a second)
            if now >= (s.traceAt or 0) then
                s.traceAt = now + 0.1
                local ks = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
                pcall(function()
                    local hit = {}
                    local ok = ks:LineTraceSingle(OK.getWorld(), B, { X = B.X, Y = B.Y, Z = B.Z - 2000 }, 0, false, { pawn }, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
                    local hp = ok and (hit.ImpactPoint or hit.Location)
                    s.groundD = (hp and type(hp.Z) == "number") and (B.Z - hp.Z) or 2000
                end)
                pcall(function()
                    local hit = {}
                    local to = { X = B.X + fx * 110, Y = B.Y + fy * 110, Z = B.Z }
                    s.wallAhead = ks:LineTraceSingle(OK.getWorld(), B, to, 0, false, { pawn }, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0) == true
                end)
            end
            -- (a wall right in front while pushing into it also starts the climb: on some walls
            -- he never stopped dead, so it didn't)
            if s.wallAhead and not s.climb and valid(s.cm) and CFG.SPIDER_CLIMB ~= false then
                local inp = { X = 0, Y = 0, Z = 0 }
                pcall(function() inp = pawn:GetLastMovementInputVector() end)
                if (inp.X or 0) * fx + (inp.Y or 0) * fy > 0.5 then
                    s.climb = true
                    pcall(function() s.cm:SetMovementMode(5, 0) end)
                end
            end
            -- in the air: the legs fold in (part way off a ledge, all the way up on the jetpack)
            local gd = (s.groundD or 90) - (s.lift or 0)
            local air = math.max(0, math.min(1, (gd - (CFG.SPIDER_AIR_FROM or 200)) / (CFG.SPIDER_AIR_RANGE or 350)))
            if s.climb then air = 0 end
            -- carried up on the legs: his body lifted off the ground on them while they're down
            -- (his capsule made taller: he stands that much higher, feet off the ground, the
            -- way the game itself would carry him - moving only his model didn't take)
            if CFG.SPIDER_BODY_LIFT ~= 0 and s.capH and valid(s.cap) then
                pcall(function()
                    local want = (CFG.SPIDER_BODY_LIFT or 110) * (1 - air) * (s.climb and 0.3 or 1)
                    local was = s.lift or 0
                    s.lift = was + (want - was) * 0.2
                    if math.abs(s.lift - was) > 0.5 or not s.liftSet then
                        s.liftSet = true
                        s.cap:SetCapsuleHalfHeight(s.capH + s.lift, true)
                    end
                end)
            end
            -- (the ground under him, from the trace, eased: it was a fixed distance below him)
            local gz = B.Z - math.min(s.groundD or 90, 400)
            s.feetZ = s.feetZ and (s.feetZ + (gz - s.feetZ) * 0.3) or gz
            local feetZ = (s.groundD or 90) < 400 and s.feetZ or (B.Z - (CFG.SPIDER_FEET_DOWN or 90))
            -- (they come out of his jetpack, on his back: placed from his body, not a bone - the
            -- bone swings with every step and the legs shook with it - and eased each tick)
            local want
            if s.jp then
                want = { X = B.X + fx * s.jp.f + rx * s.jp.r, Y = B.Y + fy * s.jp.f + ry * s.jp.r, Z = B.Z + s.jp.z }
            else
                want = { X = B.X - fx * (CFG.SPIDER_BACK or 24), Y = B.Y - fy * (CFG.SPIDER_BACK or 24), Z = B.Z + (CFG.SPIDER_HUB_UP or 40) }
            end
            if s.hubS then
                local k = CFG.SPIDER_SMOOTH or 1.0   -- (the parts ride on him now: no easing needed)
                s.hubS = { X = s.hubS.X + (want.X - s.hubS.X) * k, Y = s.hubS.Y + (want.Y - s.hubS.Y) * k, Z = s.hubS.Z + (want.Z - s.hubS.Z) * k }
                -- (a big jump - a teleport, the saucer - snaps)
                if math.abs(want.X - s.hubS.X) + math.abs(want.Y - s.hubS.Y) + math.abs(want.Z - s.hubS.Z) > 400 then s.hubS = want end
            else s.hubS = want end
            local hubP = s.hubS
            put(s.hub, hubP, 0.16)
            -- (as the drawing: knees high over his head, long legs reaching far out to the ground)
            local reach = CFG.SPIDER_REACH or 170
            for k, leg in ipairs(s.legs) do
                local f, sd = LEGS[k][1], LEGS[k][2]
                local hip = { X = hubP.X + fx * f * 10 + rx * sd * 12, Y = hubP.Y + fy * f * 10 + ry * sd * 12, Z = hubP.Z + (f > 0 and 8 or 0) }
                local ix, iy = fx * f * reach * 0.9 + rx * sd * reach * 0.8, fy * f * reach * 0.9 + ry * sd * reach * 0.8
                local ideal = { X = B.X + ix + vel.X * 0.18, Y = B.Y + iy + vel.Y * 0.18, Z = feetZ }
                if s.climb then ideal = { X = B.X + ix * 0.5 + fx * 70, Y = B.Y + iy * 0.5 + fy * 70, Z = B.Z + (f > 0 and 60 or -60) } end
                if air > 0 then
                    -- (folded: the feet drawn in under the hub, up close to him at full)
                    local tuck = { X = hip.X + (ix * 0.25), Y = hip.Y + (iy * 0.25), Z = hip.Z - 40 }
                    ideal = { X = ideal.X + (tuck.X - ideal.X) * air, Y = ideal.Y + (tuck.Y - ideal.Y) * air, Z = ideal.Z + (tuck.Z - ideal.Z) * air }
                    if air > 0.3 then leg.stepT = nil; leg.foot = { X = leg.foot.X + (ideal.X - leg.foot.X) * 0.25, Y = leg.foot.Y + (ideal.Y - leg.foot.Y) * 0.25, Z = leg.foot.Z + (ideal.Z - leg.foot.Z) * 0.25 } end
                end
                if not leg.foot then leg.foot = { X = ideal.X, Y = ideal.Y, Z = ideal.Z } end
                -- a step when the foot falls too far behind, and its partner pair isn't stepping
                local fd = math.sqrt((leg.foot.X - ideal.X) ^ 2 + (leg.foot.Y - ideal.Y) ^ 2 + (leg.foot.Z - ideal.Z) ^ 2)
                if not leg.stepT and fd > (CFG.SPIDER_STRIDE or 90) + hsp * 0.1 then
                    local busy = false
                    for k2, l2 in ipairs(s.legs) do if PAIR[k2] ~= PAIR[k] and l2.stepT then busy = true end end
                    if not busy then leg.stepT, leg.from, leg.to = now, { X = leg.foot.X, Y = leg.foot.Y, Z = leg.foot.Z }, ideal end
                end
                if leg.stepT then
                    local dur = math.max(0.1, (CFG.SPIDER_STEP_TIME or 0.22) - hsp * 0.00005)
                    local t = math.min(1, (now - leg.stepT) / dur)
                    leg.to = ideal
                    local lift = math.sin(t * math.pi) * (CFG.SPIDER_LIFT or 60)
                    leg.foot = { X = leg.from.X + (leg.to.X - leg.from.X) * t, Y = leg.from.Y + (leg.to.Y - leg.from.Y) * t, Z = leg.from.Z + (leg.to.Z - leg.from.Z) * t + lift }
                    if t >= 1 then leg.stepT = nil end
                end
                -- the knee: high above, spider-like (two segments of fixed length)
                local L1, L2 = CFG.SPIDER_THIGH or 140, CFG.SPIDER_SHIN or 230
                local dx, dy, dz = leg.foot.X - hip.X, leg.foot.Y - hip.Y, leg.foot.Z - hip.Z
                local d = math.max(1, math.min(L1 + L2 - 1, math.sqrt(dx * dx + dy * dy + dz * dz)))
                local ux, uy, uz = dx / d, dy / d, dz / d
                local a = (L1 * L1 - L2 * L2 + d * d) / (2 * d)
                local h = math.sqrt(math.max(0, L1 * L1 - a * a))
                -- (bent outward and a little up, like the saucer's legs: knees out to the side at
                -- about his shoulder height, not high over his head)
                -- (like the saucer's own landing legs in the screenshots: thin, the knee standing
                -- high above him, a long straight lower leg down to a sharp point - built to fold)
                local ox, oy, oz = (rx * sd * 0.6 + fx * f * 0.2), (ry * sd * 0.6 + fy * f * 0.2), CFG.SPIDER_KNEE_UP or 1.3
                local dot = ox * ux + oy * uy + oz * uz
                local nx, ny, nz = ox - ux * dot, oy - uy * dot, oz - uz * dot
                local nl = math.max(0.001, math.sqrt(nx * nx + ny * ny + nz * nz))
                local knee = { X = hip.X + ux * a + nx / nl * h, Y = hip.Y + uy * a + ny / nl * h, Z = hip.Z + uz * a + nz / nl * h }
                -- (the 3D leg: from its joint, along to the next, its outer side to the outside of the
                -- bend; it's drawn 140 / 230 long, the same as these joints)
                if valid(leg.upperM) then
                    local o = { X = nx / nl, Y = ny / nl, Z = nz / nl }
                    pcall(function() leg.upperM:K2_SetActorLocationAndRotation(hip, turn({ X = knee.X - hip.X, Y = knee.Y - hip.Y, Z = knee.Z - hip.Z }, o), false, {}, true) end)
                end
                if valid(leg.lowerM) then
                    local o = { X = nx / nl, Y = ny / nl, Z = nz / nl }
                    pcall(function() leg.lowerM:K2_SetActorLocationAndRotation(knee, turn({ X = leg.foot.X - knee.X, Y = leg.foot.Y - knee.Y, Z = leg.foot.Z - knee.Z }, o), false, {}, true) end)
                end
                lay(leg.thigh, hip, knee, CFG.SPIDER_THIGH_W or 0.065)
                local mid = { X = knee.X + (leg.foot.X - knee.X) * 0.45, Y = knee.Y + (leg.foot.Y - knee.Y) * 0.45, Z = knee.Z + (leg.foot.Z - knee.Z) * 0.45 }
                lay(leg.shin, knee, mid, CFG.SPIDER_SHIN_W or 0.05)
                lay(leg.shin2, mid, leg.foot, CFG.SPIDER_PISTON_W or 0.028)
                put(leg.knee, knee, CFG.SPIDER_KNEE_SIZE or 0.09)
                -- (the sharp point: a thin stretched tip along the lower leg, its end at the foot)
                if valid(leg.pad) then pcall(function()
                    local ex, ey, ez = leg.foot.X - mid.X, leg.foot.Y - mid.Y, leg.foot.Z - mid.Z
                    local el = math.max(1, math.sqrt(ex * ex + ey * ey + ez * ez))
                    local tip = { X = leg.foot.X - ex / el * 10, Y = leg.foot.Y - ey / el * 10, Z = leg.foot.Z - ez / el * 10 }
                    lay(leg.pad, tip, leg.foot, 0.012)
                end) end
            end
        end
    end
end)
OK.onWorldChange(function() spider = {} end)

-- on the power wheel
pcall(function()
    local POW, CST = state.wheelPOWERS, state.wheelCAST
    if not (POW and CST) or CFG.SPIDER_LEGS == false or CFG.SPIDER_OWN_POWER ~= true then return end
    POW[#POW + 1] = { name = "Spider Legs", cost = "free", ready = true, beta = true, cast = "spiderlegs",
        desc = "LT: four long saucer-metal legs from Crypto's back (LT again: off). He walks much faster, and walking into a wall climbs it." }
    CST.spiderlegs = function(i, p, pc, pawn, pressed)
        if not pressed then return end
        state.spiderToggle(i, pawn)
    end
end)

------------------------------------------------------------------------------------------
-- Brain Drain: a little brain-ripping drone, one of the gadgets packed in Crypto's jetpack.
-- It pops out of his back, hunts down the nearest people, rips their brains out (the game's
-- own brain-extract death), flies each brain back to him for a burst of concentration and
-- drops it at his feet as a DNA brain, and keeps going until his concentration is full; then
-- it tucks itself back into the jetpack. LT again calls it home early.
------------------------------------------------------------------------------------------
;(function()
    local BD = { drones = {} }
    local A = {
        dmg = "/Game/Blueprints/MentalAbilities/BP_DamageType_ExtractBrain.BP_DamageType_ExtractBrain_C",
        dna = "/Game/Blueprints/Items/Pickups_Generic/BP_ItemDNABrain.BP_ItemDNABrain_C",
        sStart = "/Game/Audio/Cues/Ability/s_ability_ufo_brainextract_start_cue.s_ability_ufo_brainextract_start_cue",
        sDone = "/Game/Audio/Cues/Ability/s_ability_ufo_brainextract_done_cue.s_ability_ufo_brainextract_done_cue",
        fxRip = "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtract_ripple_chargeUp.PFX_BrainExtract_ripple_chargeUp",
        fxPop = "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtractPSI_Explode.PFX_BrainExtractPSI_Explode",
        -- the game's own Furon Probe (the collectible: a chrome ball with a green eye on
        -- tentacles - the drawing's probe) and its idle animation
        probe = "/Game/Meshes/Items/probe_skeletal_mesh.probe_skeletal_mesh",
        probeAnim = "/Game/Animation/items/probe/probe_stand_shake.probe_stand_shake",
        probeAnim2 = "/Game/Animation/items/probe/probe_stand.probe_stand",
    }
    if state.bankAdd then for _, p in pairs(A) do pcall(state.bankAdd, p) end end
    local function wx() return state.wx or {} end
    local function obj(p) local o = StaticFindObject(p); if not valid(o) then pcall(function() LoadAsset(p) end); o = StaticFindObject(p) end; return valid(o) and o or nil end
    local function sound(p, at)
        if not state.playSound then return end
        local ok, c = pcall(state.playSound, p, at, CFG.BRAIN_DRONE_VOLUME or 0.8)
        -- (the start cue loops by itself: it went on for ever. Every sound is stopped after a
        -- moment)
        if ok and c then OK.later(CFG.BRAIN_DRONE_SOUND_SECONDS or 1.6, "bdSnd" .. tostring(os.clock()), function() pcall(function() c:Stop() end) end) end
    end
    local function fx(p, at, s) if state.playFx then local ok, c = pcall(state.playFx, p, at, s or 1); return ok and c or nil end end
    local function d3(a, b) local x, y, z = a.X - b.X, a.Y - b.Y, a.Z - b.Z; return math.sqrt(x * x + y * y + z * z) end
    local function headOf(n)
        local l = nil
        pcall(function() local v = n.Mesh:GetSocketLocation(FName("head")); if v and (v.X ~= 0 or v.Y ~= 0) then l = { X = v.X, Y = v.Y, Z = v.Z } end end)
        if not l then local b = locOf(n); if b then l = { X = b.X, Y = b.Y, Z = b.Z + 80 } end end
        return l
    end
    local function person(n)
        if state.isGunPerson then local ok, r = pcall(state.isGunPerson, n); if ok then return r end end
        local cn = OK.nameOf(n)
        return cn:find("Human", 1, true) ~= nil and not cn:find("Animal", 1, true)
    end
    -- the jetpack's spot: behind and above his shoulders
    local function packAt(pawn)
        local l = locOf(pawn)
        if not l then return nil end
        local yaw = 0
        pcall(function() yaw = math.rad(pawn:K2_GetActorRotation().Yaw) end)
        return { X = l.X - math.cos(yaw) * 45, Y = l.Y - math.sin(yaw) * 45, Z = l.Z + 70 }
    end
    local function flyTo(d, to, speed, dt)
        local dx, dy, dz = to.X - d.at.X, to.Y - d.at.Y, to.Z - d.at.Z
        local len = math.sqrt(dx * dx + dy * dy + dz * dz)
        local step = math.min(len, speed * dt)
        if len > 0.01 then d.at = { X = d.at.X + dx / len * step, Y = d.at.Y + dy / len * step, Z = d.at.Z + dz / len * step } end
        return len
    end
    -- (built like the brain-probe drawing: a chrome ball with a big green lens at the front,
    -- a coiled tail of shrinking rings trailing behind it, thin tentacles hanging under it that
    -- reach down and grip a head while it rips)
    local SZ = function() return CFG.BRAIN_DRONE_SIZE or 0.095 end
    -- the ground under a spot (it floats just above it)
    local function groundZ(x, y, z, ignore)
        local gz = nil
        pcall(function()
            local ks = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
            local hit = {}
            if ks:LineTraceSingle(OK.getWorld(), { X = x, Y = y, Z = z + 150 }, { X = x, Y = y, Z = z - 1500 }, 0, false, ignore or {}, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0) then
                local p = hit.ImpactPoint or hit.Location
                if p and type(p.Z) == "number" then gz = p.Z end
            end
        end)
        return gz
    end
    local function low(d, p)
        -- (a spot moved down to just above the ground, checked a few times a second)
        local now = os.clock()
        if not d.gAt or now >= d.gAt or math.abs((d.gX or 0) - p.X) + math.abs((d.gY or 0) - p.Y) > 300 then
            d.gAt, d.gX, d.gY = now + 0.15, p.X, p.Y
            d.gz = groundZ(p.X, p.Y, p.Z, { d.pawn }) or d.gz
        end
        if not d.gz then return p end
        return { X = p.X, Y = p.Y, Z = d.gz + (CFG.BRAIN_DRONE_HOVER or 35) }
    end
    local function place(d)
        local now = os.clock()
        local bob = math.sin(now * 7 + d.i) * 8
        local p = { X = d.at.X, Y = d.at.Y, Z = d.at.Z + bob }
        -- which way it's facing: where it's going, eased
        local mv = { X = p.X - (d.prev and d.prev.X or p.X), Y = p.Y - (d.prev and d.prev.Y or p.Y), Z = p.Z - (d.prev and d.prev.Z or p.Z) }
        local ml = math.sqrt(mv.X * mv.X + mv.Y * mv.Y + mv.Z * mv.Z)
        d.dir = d.dir or { X = 1, Y = 0, Z = 0 }
        if ml > 0.5 then
            d.dir = { X = d.dir.X * 0.8 + mv.X / ml * 0.2, Y = d.dir.Y * 0.8 + mv.Y / ml * 0.2, Z = (d.dir.Z * 0.8 + mv.Z / ml * 0.2) * 0.6 }
            local l = math.sqrt(d.dir.X ^ 2 + d.dir.Y ^ 2 + d.dir.Z ^ 2); d.dir = { X = d.dir.X / l, Y = d.dir.Y / l, Z = d.dir.Z / l }
        end
        if d.mode == "rip" then d.dir = { X = d.dir.X * 0.5, Y = d.dir.Y * 0.5, Z = -0.85 }; local l = math.sqrt(d.dir.X ^ 2 + d.dir.Y ^ 2 + d.dir.Z ^ 2); d.dir = { X = d.dir.X / l, Y = d.dir.Y / l, Z = d.dir.Z / l } end
        d.prev = p
        local r = 50 * SZ()                       -- (the ball's radius in cm)
        local D = d.dir
        if valid(d.probe) then
            local H = d.probeH or 30
            pcall(function() d.probe:K2_SetActorLocationAndRotation({ X = p.X, Y = p.Y, Z = p.Z - (d.probeLift or 0) }, { Pitch = 0, Yaw = math.deg(math.atan(D.Y, D.X)) + (CFG.BRAIN_DRONE_YAW or 0), Roll = 0 }, false, {}, true) end)
            -- (the ball sits in the top part of the model: lens on its front, tail out its back)
            local bc = { X = p.X, Y = p.Y, Z = p.Z + H * (CFG.BRAIN_DRONE_BALL_UP or 0.62) }
            local br = H * 0.2
            if valid(d.eye) then pcall(function() d.eye:K2_SetActorLocation({ X = bc.X + D.X * br, Y = bc.Y + D.Y * br, Z = bc.Z }, false, {}, true) end) end
            d.trail = d.trail or {}
            for k, seg in ipairs(d.tail or {}) do
                local spin = now * 6 + k * 1.3
                local back = br * (0.9 + k * 0.45)
                local want = { X = bc.X - D.X * back + (-D.Y) * math.cos(spin) * br * 0.2, Y = bc.Y - D.Y * back + D.X * math.cos(spin) * br * 0.2, Z = bc.Z + math.sin(spin) * br * 0.2 }
                local cur = d.trail[k] or want
                cur = { X = cur.X + (want.X - cur.X) * 0.5, Y = cur.Y + (want.Y - cur.Y) * 0.5, Z = cur.Z + (want.Z - cur.Z) * 0.5 }
                d.trail[k] = cur
                local w = H / 100 * (0.42 - k * 0.055)
                if valid(seg) then pcall(function()
                    seg:K2_SetActorLocationAndRotation(cur, { Pitch = -90 + math.sin(spin) * 12, Yaw = math.deg(math.atan(D.Y, D.X)), Roll = math.cos(spin) * 12 }, false, {}, true)
                    seg:SetActorScale3D({ X = w, Y = w, Z = H / 100 * 0.05 })
                end) end
            end
            if valid(d.brain) then pcall(function() d.brain:K2_SetActorLocation({ X = p.X, Y = p.Y, Z = p.Z + H + 18 }, false, {}, true) end) end
            return
        end
        if valid(d.body) then pcall(function() d.body:K2_SetActorLocation(p, false, {}, true) end) end
        if valid(d.eye) then pcall(function() d.eye:K2_SetActorLocation({ X = p.X + D.X * r * 0.8, Y = p.Y + D.Y * r * 0.8, Z = p.Z + D.Z * r * 0.8 }, false, {}, true) end) end
        if valid(d.ring) then pcall(function()
            d.ring:K2_SetActorLocationAndRotation({ X = p.X + D.X * r * 0.55, Y = p.Y + D.Y * r * 0.55, Z = p.Z + D.Z * r * 0.55 },
                { Pitch = math.deg(math.asin(math.max(-1, math.min(1, D.Z)))) - 90, Yaw = math.deg(math.atan(D.Y, D.X)), Roll = 0 }, false, {}, true)
        end) end
        -- the coiled tail: each ring follows the one ahead, spiralling round the line behind
        d.trail = d.trail or {}
        for k, seg in ipairs(d.tail or {}) do
            local back = r * (0.85 + k * 0.32)
            local spin = now * 6 + k * 1.3
            local sx, sy = -D.Y, D.X
            local wob = r * 0.25 * (1 - k / 7)
            local want = { X = p.X - D.X * back + sx * math.cos(spin) * wob, Y = p.Y - D.Y * back + sy * math.cos(spin) * wob, Z = p.Z - D.Z * back + math.sin(spin) * wob }
            local cur = d.trail[k] or want
            cur = { X = cur.X + (want.X - cur.X) * 0.5, Y = cur.Y + (want.Y - cur.Y) * 0.5, Z = cur.Z + (want.Z - cur.Z) * 0.5 }
            d.trail[k] = cur
            local w = SZ() * (0.85 - k * 0.11)
            if valid(seg) then pcall(function()
                seg:K2_SetActorLocationAndRotation(cur, { Pitch = math.deg(math.asin(math.max(-1, math.min(1, D.Z)))) - 90 + math.sin(spin) * 12, Yaw = math.deg(math.atan(D.Y, D.X)), Roll = math.cos(spin) * 12 }, false, {}, true)
                seg:SetActorScale3D({ X = w, Y = w, Z = 0.07 })
            end) end
        end
        -- tentacles: hanging and swaying, or reaching down to the head while it rips
        local head = (d.mode == "rip" and valid(d.target)) and headOf(d.target) or nil
        for k, t in ipairs(d.tent or {}) do
            local a = k / #d.tent * math.pi * 2 + now * 0.7
            local root = { X = p.X + math.cos(a) * r * 0.5 - D.X * r * 0.3, Y = p.Y + math.sin(a) * r * 0.5 - D.Y * r * 0.3, Z = p.Z - r * 0.6 }
            local tip
            if head then
                tip = { X = head.X + math.cos(a) * 12, Y = head.Y + math.sin(a) * 12, Z = head.Z + 4 }
            else
                local sw = math.sin(now * 4 + k * 1.7) * 14
                tip = { X = root.X + math.cos(a) * 18 - D.X * 30 + sw, Y = root.Y + math.sin(a) * 18 - D.Y * 30, Z = root.Z - (CFG.BRAIN_DRONE_TENTACLE or 70) }
            end
            lay(t, root, tip, CFG.BRAIN_DRONE_TENTACLE_W or 0.022)
        end
        if valid(d.brain) then pcall(function() d.brain:K2_SetActorLocation({ X = p.X, Y = p.Y, Z = p.Z - r - 22 }, false, {}, true) end) end
    end
    local function scale(a, s) if valid(a) then pcall(function() a:SetActorScale3D({ X = s, Y = s, Z = s }) end) end end
    local function gone(d)
        for _, a in ipairs({ d.body, d.eye, d.ring, d.brain, d.probe }) do if valid(a) then pcall(function() a:K2_DestroyActor() end) end end
        for _, a in ipairs(d.tail or {}) do if valid(a) then pcall(function() a:K2_DestroyActor() end) end end
        for _, a in ipairs(d.tent or {}) do if valid(a) then pcall(function() a:K2_DestroyActor() end) end end
        BD.drones[d.i] = nil
        plog("P%d Brain Drain: drone back in the jetpack (%d brain%s)", d.i, d.count, d.count == 1 and "" or "s")
    end
    local function sphere(at, s, c)
        local sp = wx().spawnSphere
        if not sp then return nil end
        local ok, a = pcall(sp, at, s, c, true)
        if ok and valid(a) then pcall(state.holoFar, a); return a end
        return nil
    end
    state.brainDrone = function(i, pc, pawn, p)
        local d = BD.drones[i]
        if d then d.mode = "home"; plog("P%d Brain Drain: called home", i) return true end
        local at = packAt(pawn)
        if not at then return false end
        d = { i = i, pc = pc, pawn = pawn, p = p, at = at, mode = "out", t0 = os.clock(), count = 0, claimed = {}, idleSince = nil, lastT = os.clock() }
        -- the game's own Furon Probe model, playing its idle shake, if it's loaded
        pcall(function()
            local sk = obj(A.probe)
            local cls = StaticFindObject("/Script/Engine.SkeletalMeshActor")
            if not (sk and valid(cls)) then return end
            local a = OK.getWorld():SpawnActor(cls, at, { Pitch = 0, Yaw = 0, Roll = 0 })
            if not valid(a) then return end
            local c = a.SkeletalMeshComponent
            c:SetSkeletalMesh(sk, true)
            c:SetCollisionEnabled(0)
            -- (sized from its own bounds: CFG.BRAIN_DRONE_HEIGHT cm tall)
            local h = 100
            pcall(function() local b = sk:GetBounds(); h = math.max(1, b.BoxExtent.Z * 2); d.probeBase = b.Origin.Z - b.BoxExtent.Z end)
            local sc = (CFG.BRAIN_DRONE_HEIGHT or 30) / h
            a:SetActorScale3D({ X = sc, Y = sc, Z = sc })
            d.probeH = h * sc
            d.probeScale = sc
            d.probeLift = 0
            local an = obj(A.probeAnim) or obj(A.probeAnim2)
            if an then pcall(function() c:PlayAnimation(an, true) end) end
            d.probe = a
            plog("Brain Drain: the game's Furon Probe model (%.0f cm tall model, scale %.2f, animation %s)", h, sc, an and "on" or "none")
        end)
        if d.probe then
            -- (made its own: the drawing's big green lens glowing on its front, and the coiled
            -- tail of shrinking discs spinning behind it)
            -- (just the collector's own model: the added lens and tail are off unless asked for)
            if CFG.BRAIN_DRONE_EXTRAS == true then
                local metal = legMetal()
                d.eye = sphere(at, (CFG.BRAIN_DRONE_HEIGHT or 30) / 100 * 0.32, { R = 0.25, G = 1.0, B = 0.3, op = 1.0, glow = 90, lines = 0 })
                d.tail = {}
                for k = 1, CFG.BRAIN_DRONE_TAIL or 6 do local a = piece(CYL, metal); if a then d.tail[#d.tail + 1] = a end end
            end
            BD.drones[i] = d
            sound(A.sStart, at)
            fx(A.fxPop, at, 0.3)
            plog("P%d Brain Drain: drone out of the jetpack (concentration %.0f%%)", i, (p.pool or 0) * 100)
            return true
        end
        -- (not loaded: one built from shapes)
        -- the body: a ball of the saucer's metal, a glowing green lens in a metal collar, a
        -- coiled tail, four tentacles
        local metal = legMetal()
        d.body = piece(SPH, metal)
        if d.body then put(d.body, at, SZ()) else d.body = sphere(at, SZ(), { R = 0.8, G = 0.85, B = 0.9, op = 0.9, glow = 3, lines = 0.2 }) end
        d.eye = sphere(at, SZ() * 0.5, { R = 0.2, G = 1.0, B = 0.25, op = 1.0, glow = 80, lines = 0 })
        d.ring = piece(CYL, metal)
        if d.ring then pcall(function() d.ring:SetActorScale3D({ X = SZ() * 0.8, Y = SZ() * 0.8, Z = 0.06 }) end) end
        d.tail, d.tent = {}, {}
        for k = 1, CFG.BRAIN_DRONE_TAIL or 7 do local a = piece(CYL, metal); if a then d.tail[#d.tail + 1] = a end end
        for k = 1, CFG.BRAIN_DRONE_TENTACLES or 4 do local a = piece(CYL, metal); if a then d.tent[#d.tent + 1] = a end end
        if not d.body and not d.probe then plog("P%d Brain Drain: the drone couldn't be made", i) return false end
        BD.drones[i] = d
        sound(A.sStart, at)
        fx(A.fxPop, at, 0.5)
        plog("P%d Brain Drain: drone out of the jetpack (concentration %.0f%%)", i, (p.pool or 0) * 100)
        return true
    end
    OK.addTickJob("brainDrone", 0.03, function()
        if not next(BD.drones) then return end
        local now = os.clock()
        for i, d in pairs(BD.drones) do
            local dt = math.min(0.1, now - d.lastT)
            d.lastT = now
            -- (the probe model has no "body" part: it went straight back in the jetpack)
            if not valid(d.pawn) or not (valid(d.body) or valid(d.probe)) then gone(d)
            else
                local pack = packAt(d.pawn) or d.at
                -- (it stays out with him - full concentration or not - until called home with LT:
                -- with his concentration full it waits by his shoulder, ready for when he uses it)
                if CFG.BRAIN_DRONE_SECONDS and d.mode ~= "home" and now - d.t0 > CFG.BRAIN_DRONE_SECONDS then d.mode = "home" end
                local full = (d.p.pool or 0) >= 0.999
                if d.mode == "out" then
                    -- (pops up out of the pack first)
                    flyTo(d, low(d, { X = pack.X, Y = pack.Y, Z = pack.Z }), 600, dt)
                    if now - d.t0 > 0.35 then d.mode = "seek" end
                elseif d.mode == "seek" and full and not d.target then
                    flyTo(d, low(d, { X = pack.X, Y = pack.Y, Z = pack.Z }), 1200, dt)
                elseif d.mode == "seek" then
                    if not (d.target and valid(d.target)) or (state.deadChar and state.deadChar(d.target)) then
                        d.target = nil
                        local me, best, bestD = locOf(d.pawn), nil, (CFG.BRAIN_DRONE_RANGE or 3500)
                        local keys = wx().playerKeys and wx().playerKeys() or {}
                        for _, n in ipairs(wx().npcList and wx().npcList() or {}) do
                            local k = valid(n) and keyOf(n)
                            if k and not keys[k] and not d.claimed[k] and person(n) and not (state.deadChar and state.deadChar(n)) then
                                local l = locOf(n)
                                local dd = l and me and d3(l, me)
                                if dd and dd < bestD then best, bestD = n, dd end
                            end
                        end
                        d.target = best
                        if best then d.claimed[keyOf(best)] = true; d.idleSince = nil end
                    end
                    if d.target then
                        local h = headOf(d.target)
                        if h then
                            local flat = math.sqrt((h.X - d.at.X) ^ 2 + (h.Y - d.at.Y) ^ 2)
                            local to = flat > 150 and low(d, { X = h.X, Y = h.Y, Z = h.Z }) or { X = h.X, Y = h.Y, Z = h.Z + 25 }
                            if flyTo(d, to, CFG.BRAIN_DRONE_SPEED or 1800, dt) < 40 and flat <= 150 then
                                d.mode, d.ripT = "rip", now
                                sound(A.sStart, h)
                                d.ripFx = fx(A.fxRip, h, 0.6)
                            end
                        end
                    else
                        -- nobody near: it waits by his shoulder
                        if not d.idleSince then d.idleSince = now; plog("P%d Brain Drain: nobody near - waiting by his shoulder", i) end
                        flyTo(d, low(d, { X = pack.X, Y = pack.Y, Z = pack.Z }), 1200, dt)
                    end
                elseif d.mode == "rip" then
                    local n = d.target
                    local h = valid(n) and headOf(n)
                    if h then d.at = { X = h.X, Y = h.Y, Z = h.Z + 20 + math.sin((now - d.ripT) * 30) * 4 } end
                    if now - d.ripT > (CFG.BRAIN_DRONE_RIP or 1.1) then
                        -- the game's own brain-extract death; a plain kill if that isn't taken
                        -- (the game's brain-extract death made them vanish: a plain kill unless asked)
                        local dt_ = CFG.BRAIN_DRONE_EXTRACT == true and obj(A.dmg) or nil
                        local before = valid(n) and state.deadChar and state.deadChar(n)
                        if valid(n) and dt_ then pcall(function() OK.getStatics():ApplyDamage(n, 100000, d.pc, d.pawn, dt_) end) end
                        if valid(n) and state.deadChar and not state.deadChar(n) and wx().kill then pcall(wx().kill, n, d.pawn) end
                        if valid(n) and wx().goLimp then pcall(wx().goLimp, n) end
                        if h then fx(A.fxPop, h, 0.6) end
                        if not BD.loggedRip then BD.loggedRip = true; plog("Brain Drain: brain ripped (brain-extract damage %s, dead before %s)", dt_ and "found" or "not loaded", tostring(before)) end
                        if valid(d.ripFx) then pcall(function() d.ripFx:Deactivate() end) end
                        d.brain = sphere(d.at, CFG.BRAIN_DRONE_BRAIN_SIZE or 0.22, { R = 1.0, G = 0.55, B = 0.65, op = 0.95, glow = 12, lines = 0.2 })
                        d.mode, d.target = "carry", nil
                    end
                elseif d.mode == "carry" then
                    if flyTo(d, low(d, { X = pack.X, Y = pack.Y, Z = pack.Z }), CFG.BRAIN_DRONE_SPEED or 1800, dt) < 70 then
                        local gain = CFG.BRAIN_DRONE_GAIN or 0.25
                        d.p.pool = math.min(1, (d.p.pool or 0) + gain)
                        d.count = d.count + 1
                        sound(A.sDone, pack)
                        fx(A.fxPop, pack, 0.35)
                        if valid(d.brain) then pcall(function() d.brain:K2_DestroyActor() end) end
                        d.brain = nil
                        -- and the brain itself, dropped at his feet as the game's DNA brain
                        if CFG.BRAIN_DRONE_DNA ~= false then
                            local cls, l = obj(A.dna), locOf(d.pawn)
                            if cls and l then pcall(function() OK.getWorld():SpawnActor(cls, { X = l.X + 60, Y = l.Y, Z = l.Z - 40 }, { Pitch = 0, Yaw = 0, Roll = 0 }) end) end
                        end
                        plog("P%d Brain Drain: brain %d delivered, concentration %.0f%%", i, d.count, d.p.pool * 100)
                        d.mode = "seek"
                    end
                elseif d.mode == "home" then
                    if valid(d.ripFx) then pcall(function() d.ripFx:Deactivate() end) end
                    local left = flyTo(d, pack, 1600, dt)
                    if left < 50 then
                        d.shrink = (d.shrink or 1) - dt * 4
                        if valid(d.probe) and d.probeScale then local s0 = d.probeScale * math.max(0.05, d.shrink); pcall(function() d.probe:SetActorScale3D({ X = s0, Y = s0, Z = s0 }) end) end
                        scale(d.body, SZ() * math.max(0.05, d.shrink))
                        scale(d.eye, SZ() * 0.5 * math.max(0.05, d.shrink))
                        for _, a in ipairs(d.tail or {}) do if valid(a) then pcall(function() a:SetActorHiddenInGame(true) end) end end
                        for _, a in ipairs(d.tent or {}) do if valid(a) then pcall(function() a:SetActorHiddenInGame(true) end) end end
                        if valid(d.ring) then pcall(function() d.ring:SetActorHiddenInGame(true) end) end
                        if d.shrink <= 0 then gone(d) end
                    end
                end
                if BD.drones[i] then place(d) end
            end
        end
    end)
    OK.onWorldChange(function() BD.drones = {} end)
    pcall(function()
        local POW, CST = state.wheelPOWERS, state.wheelCAST
        if not (POW and CST) or CFG.BRAIN_DRONE == false then return end
        POW[#POW + 1] = { name = "Brain Drain", cost = "free", ready = true, beta = true, cast = "braindrain",
            desc = "LT: a brain-ripping drone pops out of your jetpack, rips out the nearest people's brains and brings them to you (concentration and DNA) until your concentration is full, then tucks itself away. LT again: called home." }
        CST.braindrain = function(i, p, pc, pawn, pressed)
            if not pressed then return end
            local ok, err = pcall(state.brainDrone, i, pc, pawn, p)
            if not ok then plog("P%d Brain Drain failed: %s", i, tostring(err)) end
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- Saucer free look: click L3 in the saucer and the view (and with it the aim) can tilt all the
-- way up and down, not only the game's fixed downward angle. Click again for the game's own.
------------------------------------------------------------------------------------------
;(function()
    local FL = {}
    OK.addTickJob("saucerFreeLook", 0.0, function()
        if CFG.SAUCER_FREE_LOOK == false or not state.wheelInSaucer then return end
        for _, c in ipairs(controllers()) do
            local pc, i = c.pc, c.slot
            local ufo = nil
            if valid(pc) then pcall(function() ufo = pc.Pawn end) end
            local f = FL[i] or {}
            FL[i] = f
            local inS = valid(ufo) and state.wheelInSaucer(ufo) and not state.trainerOpen
            local cm = nil
            if valid(pc) then pcall(function() cm = pc.PlayerCameraManager end) end
            if not inS then
                if f.on and valid(cm) and f.saved then pcall(function() cm.ViewPitchMin, cm.ViewPitchMax = f.saved[1], f.saved[2] end) end
                if f.on then for _, e in ipairs(f.handles or {}) do if valid(e.h) then pcall(function() e.h.m_fViewPitchMin = e.min; e.h.m_fViewPitchMax = e.max end) end end end
                f.handles = nil
                f.on, f.was = false, false
            else
                local down = OK.kbDown(pc, CFG.SAUCER_FREE_LOOK_KEY or "Gamepad_LeftThumbstick")
                -- (not while the saucer wheel or another L3 use has it)
                if down and not f.was and not (state.stickBusy and state.stickBusy(i)) then
                    f.on = not f.on
                    if valid(cm) then
                        if f.on then
                            pcall(function() f.saved = { cm.ViewPitchMin, cm.ViewPitchMax } end)
                            pcall(function() cm.ViewPitchMin, cm.ViewPitchMax = -88, 88 end)
                            -- (the saucer's own camera holds the tilt itself - -45 to -30 - in its
                            -- camera handle and that handle's mode overrides: those are opened up too)
                            f.handles = {}
                            pcall(function()
                                local list = {}
                                pcall(function() local h = ufo.m_pFollowCam; if valid(h) then list[#list + 1] = h end end)
                                for _, h in ipairs(FindAllOf("BFGActorComponent_CameraHandle") or {}) do
                                    local ow = nil
                                    pcall(function() ow = h:GetOwner() end)
                                    if valid(ow) and keyOf(ow) == keyOf(ufo) then list[#list + 1] = h end
                                end
                                for _, h in ipairs(list) do
                                    local e = { h = h }
                                    pcall(function() e.min, e.max, e.clamp = h.m_fViewPitchMin, h.m_fViewPitchMax, h.m_fPitchClamp end)
                                    if e.min ~= nil then
                                        pcall(function() h.m_fViewPitchMin = -85; h.m_fViewPitchMax = 70 end)
                                        pcall(function() h.m_fPitchClamp = 89 end)
                                        e.ovr = {}
                                        pcall(function()
                                            local arr = h.m_aCurrentModeOverrides
                                            local n = #arr
                                            for k = 1, n do
                                                local o = arr[k]
                                                e.ovr[k] = { o.m_fViewPitchMin, o.m_fViewPitchMax }
                                                o.m_fViewPitchMin = -85; o.m_fViewPitchMax = 70
                                            end
                                        end)
                                        f.handles[#f.handles + 1] = e
                                        plog("P%d saucer free look: its camera %s tilt was %s to %s (clamp %s), %d mode override(s) opened", i, OK.shortName(h) or "?", tostring(e.min), tostring(e.max), tostring(e.clamp), #e.ovr)
                                    end
                                end
                            end)
                            -- (the saucer's own limit on how far its view tilts)
                            pcall(function() ufo.bUseControllerRotationPitch = false end)
                            plog("P%d saucer free look on (the game's view tilt was %s to %s)", i, tostring(f.saved and f.saved[1]), tostring(f.saved and f.saved[2]))
                        else
                            if f.saved then pcall(function() cm.ViewPitchMin, cm.ViewPitchMax = f.saved[1], f.saved[2] end) end
                            for _, e in ipairs(f.handles or {}) do
                                if valid(e.h) then
                                    pcall(function() e.h.m_fViewPitchMin = e.min; e.h.m_fViewPitchMax = e.max end)
                                    if e.clamp then pcall(function() e.h.m_fPitchClamp = e.clamp end) end
                                    pcall(function() local arr = e.h.m_aCurrentModeOverrides; for k, v in pairs(e.ovr or {}) do arr[k].m_fViewPitchMin = v[1]; arr[k].m_fViewPitchMax = v[2] end end)
                                end
                            end
                            f.handles = nil
                            plog("P%d saucer free look off", i)
                        end
                    end
                end
                f.was = down
                -- (kept wide: the saucer sets its own tilt limits again)
                if f.on and valid(cm) then pcall(function() if cm.ViewPitchMax < 80 or cm.ViewPitchMin > -80 then cm.ViewPitchMin, cm.ViewPitchMax = -88, 88 end end) end
                if f.on then for _, e in ipairs(f.handles or {}) do if valid(e.h) then pcall(function() if e.h.m_fViewPitchMin > -80 then e.h.m_fViewPitchMin = -85; e.h.m_fViewPitchMax = 70 end end) end end end
                -- (build 353, Keaton: "holding LT aims down". Holding LT puts the saucer's camera
                -- in its aiming mode, a mode override added then - not opened at the click - with
                -- its own fixed downward tilt. Every override is kept open while free look is on,
                -- new ones too; what each was is kept to give back)
                if f.on then for _, e in ipairs(f.handles or {}) do if valid(e.h) then pcall(function()
                    local arr = e.h.m_aCurrentModeOverrides
                    for k = 1, #arr do
                        local o = arr[k]
                        if o.m_fViewPitchMin > -80 or o.m_fViewPitchMax < 60 then
                            e.ovr = e.ovr or {}
                            if not e.ovr[k] then e.ovr[k] = { o.m_fViewPitchMin, o.m_fViewPitchMax } end
                            o.m_fViewPitchMin = -85; o.m_fViewPitchMax = 70
                        end
                    end
                end) end end end
                -- (opening the limits alone changed nothing: the saucer never turns the right
                -- stick into tilt. The mod tilts the view itself from the right stick, up and
                -- down, and writes down once a second whether the camera followed)
                if f.on and CFG.SAUCER_FREE_LOOK_DRIVE ~= false then
                    local now = os.clock()
                    local dtf = math.min(0.1, now - (f.last or now))
                    f.last = now
                    local cr = nil
                    pcall(function() cr = pc:GetControlRotation() end)
                    if cr then
                        -- (build 353, Keaton: "free aim is jittery when it turns on": it started from
                        -- the control tilt while the view showed the saucer's own; now from what
                        -- the camera shows, so nothing jumps)
                        if f.pitch == nil then
                            local cp = nil
                            pcall(function() cp = cm:GetCameraRotation().Pitch end)
                            local p0 = type(cp) == "number" and cp or cr.Pitch
                            f.pitch = p0 > 180 and p0 - 360 or p0
                            f.diag = now + 0.5; f.diagN = 0
                        end
                        local ry = stickAxis(pc, "Gamepad_RightY")
                        if math.abs(ry) > 0.15 then f.pitch = math.max(-85, math.min(70, f.pitch - ry * (CFG.SAUCER_FREE_LOOK_SPEED or 90) * dtf * (CFG.SAUCER_FREE_LOOK_INVERT and -1 or 1))) end
                        local cur = cr.Pitch > 180 and cr.Pitch - 360 or cr.Pitch
                        if math.abs(cur - f.pitch) > 0.3 then pcall(function() pc:SetControlRotation({ Pitch = f.pitch, Yaw = cr.Yaw, Roll = 0 }) end) end
                        -- (the camera follows the control tilt by itself - the log showed it - so its
                        -- handle isn't turned as well: the two fought and it juddered)
                        if CFG.SAUCER_FREE_LOOK_TURN_HANDLE == true then
                            for _, e in ipairs(f.handles or {}) do
                                if valid(e.h) then pcall(function() e.h:K2_SetWorldRotation({ Pitch = f.pitch, Yaw = cr.Yaw, Roll = 0 }, false, {}, true) end) end
                            end
                        end
                        if now >= (f.diag or 0) and (f.diagN or 0) < 6 then
                            f.diag, f.diagN = now + 1, (f.diagN or 0) + 1
                            local camP = "?"
                            pcall(function() camP = string.format("%.0f", cm:GetCameraRotation().Pitch) end)
                            plog("P%d saucer free look: wanted tilt %.0f, control %.0f, camera shows %s", i, f.pitch, cr.Pitch > 180 and cr.Pitch - 360 or cr.Pitch, camP)
                        end
                    end
                else f.pitch, f.last = nil, nil end
            end
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- PK WHIRLWIND (Black Hole PK picked, something held with PK): click L3 and whatever you hold
-- swings round you anticlockwise like a bat on a rope, R3 clockwise - anyone in its path is
-- batted away. Click the same stick again to let fly (thrown off along the swing), the other
-- stick to swing the other way. It lets fly by itself after a few seconds.
------------------------------------------------------------------------------------------
;(function()
    local W = {}
    local function wx() return state.wx or {} end
    local function picked(i)
        local ok, cast = pcall(function()
            local P, POW = state.wheelP, state.wheelPOWERS
            return POW[P[i].power or 1].cast
        end)
        return ok and cast or nil
    end
    local function stop(i, throw)
        local w = W[i]
        if not w then return end
        W[i] = nil
        local t = w.t
        if valid(t) then
            -- (back to itself)
            if w.isNpc then pcall(function() t.CharacterMovement:SetMovementMode(3, 0) end) end
            for _, cc in ipairs(w.frozen or {}) do if valid(cc) then pcall(function() cc:SetSimulatePhysics(true) end) end end
            if throw and wx().fling then
                local sp = CFG.PK_WHIRL_THROW or 3200
                local tx, ty = -math.sin(w.ang) * w.dir, math.cos(w.ang) * w.dir
                pcall(wx().fling, t, { X = tx * sp, Y = ty * sp, Z = sp * 0.3 }, not w.isNpc)
            end
        end
        plog("P%d PK whirlwind %s (%d batted away)", i, throw and "let fly" or "over", w.hits or 0)
    end
    state.pkWhirling = function(i) return W[i] ~= nil end
    local function start(i, pc, pawn, dir)
        if not state.pkHeldOf then return end
        local t, ab = state.pkHeldOf(pawn)
        if not valid(t) then return end
        local isNpc = wx().isNPC and wx().isNPC(t) or false
        if wx().letGo and ab then pcall(wx().letGo, ab, t) end
        local frozen = {}
        if isNpc then
            pcall(function() t.CharacterMovement:DisableMovement() end)
        else
            -- (its physics off while it swings, or the physics wins and it flies off)
            pcall(function()
                local r = t:K2_GetRootComponent()
                if r:IsSimulatingPhysics(FName("None")) then r:SetSimulatePhysics(false); frozen[#frozen + 1] = r end
            end)
            pcall(function()
                local m = t.m_pMesh
                if valid(m) and m:IsSimulatingPhysics(FName("None")) then m:SetSimulatePhysics(false); frozen[#frozen + 1] = m end
            end)
        end
        local me, tl = locOf(pawn), locOf(t)
        local ang = (me and tl) and math.atan(tl.Y - me.Y, tl.X - me.X) or 0
        local car = not isNpc and (OK.nameOf(t:GetClass()) or ""):find("Vehicle", 1, true) ~= nil
        W[i] = { t = t, isNpc = isNpc, car = car, dir = dir, ang = ang, t0 = os.clock(), last = os.clock(), frozen = frozen, hits = 0, hitAt = 0, struck = {}, spin = 0 }
        plog("P%d PK whirlwind: %s swings %s", i, OK.shortName(t:GetClass()) or "?", dir > 0 and "anticlockwise" or "clockwise")
    end
    local stick = {}
    OK.addTickJob("pkWhirl", 0.0, function()
        local now = os.clock()
        -- (the shared list is of controllers, not {pc, slot}: it read nothing and never ran)
        for _, c in ipairs(controllers()) do
            local pc, i = c.pc, c.slot
            local pawn = nil
            if valid(pc) then pcall(function() pawn = pc.Pawn end) end
            local st = stick[i] or {}
            stick[i] = st
            local l3 = valid(pc) and OK.kbDown(pc, "Gamepad_LeftThumbstick") or false
            local r3 = valid(pc) and OK.kbDown(pc, "Gamepad_RightThumbstick") or false
            local l3e, r3e = l3 and not st.l3, r3 and not st.r3
            st.l3, st.r3 = l3, r3
            if CFG.PK_WHIRL ~= false and valid(pawn) and not state.trainerOpen then
                local w = W[i]
                if w then
                    if (l3e and w.dir > 0) or (r3e and w.dir < 0) then stop(i, true)
                    elseif l3e or r3e then w.dir = -w.dir; plog("P%d PK whirlwind: the other way", i) end
                elseif (l3e or r3e) then
                    -- (it never started last time: what it saw is written down each click)
                    local held = state.pkHeldOf and state.pkHeldOf(pawn) or nil
                    local pk = picked(i)
                    if pk == "blackhole" or valid(held) then plog("P%d PK whirlwind check: %s clicked, power %s, holding %s", i, l3e and "L3" or "R3", tostring(pk), valid(held) and (OK.shortName(held:GetClass()) or "?") or "nothing") end
                    if (pk == "blackhole" or CFG.PK_WHIRL_ANY_POWER == true) and valid(held) then
                        local ok, err = pcall(start, i, pc, pawn, l3e and 1 or -1)
                        if not ok then plog("P%d PK whirlwind failed: %s", i, tostring(err)) end
                    end
                end
            end
            local w = W[i]
            if w then
                local dt = math.min(0.05, now - w.last)
                w.last = now
                local me = valid(pawn) and locOf(pawn)
                if not (me and valid(w.t)) or now - w.t0 > (CFG.PK_WHIRL_SECONDS or 5) then
                    stop(i, valid(w.t))
                else
                    -- swing up to speed, round him at chest height
                    local spd = math.rad(CFG.PK_WHIRL_SPEED or 560) * math.min(1, (now - w.t0) / 0.5 + 0.2)
                    w.ang = w.ang + spd * dt * w.dir
                    local R = w.car and (CFG.PK_WHIRL_CAR_RADIUS or 520) or (CFG.PK_WHIRL_RADIUS or 340)
                    local at = { X = me.X + math.cos(w.ang) * R, Y = me.Y + math.sin(w.ang) * R, Z = me.Z + (w.car and 120 or 60) }
                    w.spin = w.spin + dt * 900 * w.dir
                    pcall(function()
                        w.t:K2_SetActorLocationAndRotation(at, { Pitch = w.isNpc and 90 or 0, Yaw = math.deg(w.ang) + w.spin * (w.isNpc and 0 or 1), Roll = 0 }, false, {}, true)
                        local r = w.t:K2_GetRootComponent()
                        r:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false, FName("None"))
                    end)
                    if w.isNpc then pcall(function() w.t.Mesh:K2_SetWorldLocation(at, false, {}, true) end) end
                    -- anyone it sweeps through: batted off along the swing
                    if now >= w.hitAt then
                        w.hitAt = now + 0.05
                        local skip = wx().playerKeys and wx().playerKeys() or {}
                        local tk = OK.keyOf(w.t)
                        local tx, ty = -math.sin(w.ang) * w.dir, math.cos(w.ang) * w.dir
                        local function bat(a, isCar)
                            local k = valid(a) and OK.keyOf(a)
                            if not k or k == tk or skip[k] or (w.struck[k] and now - w.struck[k] < 1.0) then return end
                            local l = locOf(a)
                            if not l then return end
                            local reach = (isCar and 330 or 170) + (w.car and 120 or 0)
                            if (l.X - at.X) ^ 2 + (l.Y - at.Y) ^ 2 + ((l.Z - at.Z) * 0.5) ^ 2 > reach * reach then return end
                            w.struck[k] = now
                            w.hits = w.hits + 1
                            local sp = (isCar and 1500 or 2400) * (CFG.PK_WHIRL_BAT or 1.0)
                            -- (out from him as well as along the swing, and up)
                            local ox, oy = l.X - me.X, l.Y - me.Y
                            local ol = math.max(1, math.sqrt(ox * ox + oy * oy))
                            pcall(wx().fling, a, { X = (tx * 0.7 + ox / ol * 0.5) * sp, Y = (ty * 0.7 + oy / ol * 0.5) * sp, Z = sp * 0.45 }, isCar)
                            if wx().hurt then pcall(wx().hurt, a, isCar and 60 or 35, pawn) end
                            if wx().playFx then pcall(wx().playFx, "/Game/VFX/PFX/Gameplay/Weapons/PFX_Zap-o-Matic_hit_impact_01.PFX_Zap-o-Matic_hit_impact_01", l, 0.8) end
                        end
                        for _, n in ipairs(wx().npcList and wx().npcList() or {}) do bat(n, false) end
                        for _, v in ipairs(wx().carList and wx().carList() or {}) do bat(v, true) end
                    end
                end
            end
        end
    end)
    OK.onWorldChange(function() W = {} end)
end)()

------------------------------------------------------------------------------------------
-- SHRINK RAY: hold LT and sweep the crosshair over people, cars and things - each one it
-- passes is caught in the ray (up to six, marked). While still holding LT: hold R3 to shrink
-- them all, hold L3 to grow them (L3 + R3 together: back to their own size). Let go of LT and
-- they stay that size. Tiny cops, giant cows. Costs concentration while it resizes.
------------------------------------------------------------------------------------------
;(function()
    local SR = {}            -- [slot] = { list = { {a, key, base, speed0} }, keys = {} }
    local sizes = {}         -- [key] = { a, base scale, walk speed } for everything ever resized
    local function wx() return state.wx or {} end
    local function scaleOf(a) local s = 1; pcall(function() s = a:GetActorScale3D().X end); return (type(s) == "number" and s > 0) and s or 1 end
    local function setSize(e, s)
        local a = e.a
        if not valid(a) then return end
        s = math.max(CFG.SHRINK_MIN or 0.15, math.min(CFG.GROW_MAX or 4.0, s))
        pcall(function() a:SetActorScale3D({ X = s, Y = s, Z = s }) end)
        -- (people walk at their size: small steps for the tiny, big strides for giants)
        if e.speed0 then pcall(function() a.CharacterMovement.MaxWalkSpeed = e.speed0 * math.sqrt(s / e.base) end) end
        e.cur = s
    end
    local function pick(pc, pawn, skip)
        local from, dir = nil, nil
        pcall(function()
            local cm = pc.PlayerCameraManager
            from = cm:GetCameraLocation()
            local r = cm:GetCameraRotation()
            local y, pt = math.rad(r.Yaw), math.rad(r.Pitch)
            dir = { X = math.cos(pt) * math.cos(y), Y = math.cos(pt) * math.sin(y), Z = math.sin(pt) }
        end)
        if not from then return nil end
        -- (the crosshair sits a little above the middle of the view)
        local up = CFG.SHRINK_AIM_UP or 0.06
        dir = { X = dir.X, Y = dir.Y, Z = dir.Z + up }
        local dl = math.sqrt(dir.X ^ 2 + dir.Y ^ 2 + dir.Z ^ 2); dir = { X = dir.X / dl, Y = dir.Y / dl, Z = dir.Z / dl }
        local range = (CFG.SHRINK_RANGE or 3500) * (CFG.POWER_RANGE_MULT or 2.0)
        local best, bestCos = nil, math.cos(math.rad(CFG.SHRINK_CONE or 6))
        local function try(a)
            local k = valid(a) and OK.keyOf(a)
            if not k or skip[k] then return end
            local l = locOf(a)
            if not l then return end
            local dx, dy, dz = l.X - from.X, l.Y - from.Y, l.Z + 40 - from.Z
            local d = math.sqrt(dx * dx + dy * dy + dz * dz)
            if d < 50 or d > range then return end
            -- (a big thing is easier to hit: the cone widens by its size)
            local c = (dx * dir.X + dy * dir.Y + dz * dir.Z) / d
            local widen = math.min(0.012, (scaleOf(a) * 25) / d)
            if c + widen > bestCos then bestCos, best = c + widen, a end
        end
        local me = valid(pawn) and OK.keyOf(pawn)
        for _, n in ipairs(wx().npcList and wx().npcList() or {}) do if OK.keyOf(n) ~= me then try(n) end end
        for _, v in ipairs(wx().carList and wx().carList() or {}) do try(v) end
        -- and whatever's held with PK
        if state.pkHeldOf then local t = state.pkHeldOf(pawn); if valid(t) then try(t) end end
        return best
    end
    local function markers(i, pc, s, on)
        for k = 1, 6 do
            local e = s and s.list[k]
            local l = on and e and valid(e.a) and locOf(e.a)
            if l and state.texMarkerAt then
                pcall(state.texMarkerAt, "shrink" .. i .. "_" .. k, pc, CFG.SHRINK_RETICLE or "Crosshair_PSI_Lock", { X = l.X, Y = l.Y, Z = l.Z + 60 * (e.cur or e.base) }, 46, nil)
            elseif state.texMarkerHide then pcall(state.texMarkerHide, "shrink" .. i .. "_" .. k) end
        end
    end
    local function cast(i, p, pc, pawn, pressed, lt, dt)
        local s = SR[i]
        if pressed then
            s = { list = {}, keys = {}, scanAt = 0, fxAt = 0 }
            SR[i] = s
        end
        if not s then return end
        local now = os.clock()
        dt = dt or 0.03
        if not lt then
            -- (let go: they drop where they are, and the sticks still resize them for a few seconds)
            if not s.released then
                s.released = now
                for _, e in ipairs(s.list) do
                    if valid(e.a) then
                        if e.lifted == "npc" then pcall(function() e.a.CharacterMovement:SetMovementMode(3, 0) end)
                        elseif e.lifted == "phys" then pcall(function() if valid(e.liftComp) then e.liftComp:SetSimulatePhysics(true) end end) end
                        e.lifted = nil
                    end
                end
                if #s.list > 0 then plog("P%d Shrink Ray let go: %d held (the sticks still resize them for %d s)", i, #s.list, CFG.SHRINK_ARMED or 6) end
            end
            -- (LT is only for catching now: the sticks resize what was caught whenever the Shrink
            -- Ray is the picked power, LT or not. The markers show for a few seconds after LT
            -- or the last resize)
            s.noCatch = true
            if #s.list == 0 then markers(i, pc, s, false); SR[i] = nil; return end
            markers(i, pc, s, now - s.released <= (CFG.SHRINK_ARMED or 6))
        end
        -- catch what the crosshair sweeps over
        if not s.noCatch and now >= s.scanAt and #s.list < (CFG.SHRINK_MAX_TARGETS or 6) then
            s.scanAt = now + 0.15
            local a = pick(pc, pawn, s.keys)
            if a then
                local k = OK.keyOf(a)
                local e = sizes[k]
                if not e or not valid(e.a) then
                    e = { a = a, base = scaleOf(a) }
                    pcall(function() e.speed0 = a.CharacterMovement.MaxWalkSpeed end)
                    e.cur = e.base
                    sizes[k] = e
                end
                s.keys[k] = true
                s.list[#s.list + 1] = e
                if wx().playFx then local l = locOf(a); if l then pcall(wx().playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtract_ripple_chargeUp.PFX_BrainExtract_ripple_chargeUp", l, 0.4) end end
                plog("P%d Shrink Ray caught %s (%d)", i, OK.shortName(a:GetClass()) or "?", #s.list)
            end
        end
        if lt then markers(i, pc, s, true) end
        -- (held up with PK while LT is held: everything caught floats in a ring in front of him)
        if lt and CFG.SHRINK_LIFT ~= false and #s.list > 0 then
            local me = locOf(pawn)
            local yaw = 0
            pcall(function() yaw = math.rad(pc.PlayerCameraManager:GetCameraRotation().Yaw) end)
            if me then
                for k, e in ipairs(s.list) do
                    local a = e.a
                    if valid(a) then
                        if not e.lifted then
                            if wx().isNPC and wx().isNPC(a) then
                                pcall(function() a.CharacterMovement:DisableMovement() end); e.lifted = "npc"
                            else
                                pcall(function()
                                    local r = a:K2_GetRootComponent()
                                    if r:IsSimulatingPhysics(FName("None")) then r:SetSimulatePhysics(false); e.lifted = "phys"; e.liftComp = r else e.lifted = "move" end
                                end)
                                e.lifted = e.lifted or "move"
                            end
                        end
                        local n = #s.list
                        local an = yaw + (k - (n + 1) / 2) * math.rad(CFG.SHRINK_LIFT_SPREAD or 28)
                        local dist = (CFG.SHRINK_LIFT_DIST or 700) + (e.cur or 1) * 120
                        local want = { X = me.X + math.cos(an) * dist, Y = me.Y + math.sin(an) * dist, Z = me.Z + (CFG.SHRINK_LIFT_UP or 220) + math.sin(now * 2 + k) * 20 }
                        local cl = locOf(a) or want
                        local f = math.min(1, dt * 4)
                        local to = { X = cl.X + (want.X - cl.X) * f, Y = cl.Y + (want.Y - cl.Y) * f, Z = cl.Z + (want.Z - cl.Z) * f }
                        pcall(function() a:K2_SetActorLocation(to, false, {}, true) end)
                        pcall(function() a:K2_GetRootComponent():SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false, FName("None")) end)
                    end
                end
            end
        end
        local l3 = OK.kbDown(pc, "Gamepad_LeftThumbstick")
        local r3 = OK.kbDown(pc, "Gamepad_RightThumbstick")
        if #s.list == 0 then return end
        if l3 and r3 then
            if not s.resetDone then
                s.resetDone = true
                for _, e in ipairs(s.list) do setSize(e, e.base) end
                plog("P%d Shrink Ray: back to their own size", i)
            end
            return
        end
        s.resetDone = nil
        local dirS = (l3 and 1 or 0) - (r3 and 1 or 0)
        if dirS == 0 then return end
        if s.released then s.released = now end
        -- (concentration drains while it resizes)
        if not state.endlessConc then
            p.pool = (p.pool or 0) - dt * (CFG.SHRINK_COST or 0.12)
            if p.pool <= 0 then p.pool = 0; return end
        end
        local rate = (CFG.SHRINK_RATE or 1.9) ^ (dt * dirS)
        for _, e in ipairs(s.list) do setSize(e, (e.cur or e.base) * rate) end
        if now >= s.fxAt and wx().playFx then
            s.fxAt = now + 0.35
            for _, e in ipairs(s.list) do
                local l = valid(e.a) and locOf(e.a)
                if l then pcall(wx().playFx, "/Game/VFX/PFX/Gameplay/Weapons/PFX_Zap-o-Matic_hit_impact_01.PFX_Zap-o-Matic_hit_impact_01", l, 0.5 * (e.cur or 1)) end
            end
        end
    end
    OK.onWorldChange(function() SR, sizes = {}, {} end)
    -- (L3 / R3 are the Shrink Ray's and the Black Hole whirlwind's while those are picked: the
    -- PK pull-in / push-out on the same sticks is off then)
    state.pkSticksTaken = function(pc)
        if CFG.PK_STICKS_YIELD == false or not valid(pc) then return false end
        for _, c in ipairs(controllers()) do
            if valid(c.pc) and keyOf(c.pc) == keyOf(pc) then
                local ok, cast = pcall(function() local P, POW = state.wheelP, state.wheelPOWERS; return POW[P[c.slot].power or 1].cast end)
                return ok and (cast == "shrinkray" or cast == "blackhole")
            end
        end
        return false
    end
    pcall(function()
        local POW, CST = state.wheelPOWERS, state.wheelCAST
        if not (POW and CST) or CFG.SHRINK_RAY == false then return end
        POW[#POW + 1] = { name = "Shrink Ray", cost = "drain", ready = true, beta = true, cast = "shrinkray",
            desc = "Hold LT and sweep the crosshair over people, cars and things to catch up to six - they float up in front of you while LT is held. Any time this power is picked: hold R3 to shrink them, L3 to grow them, both together to put them back. The next LT starts a new catch." }
        CST.shrinkray = function(i, p, pc, pawn, pressed, lt, dt)
            local ok, err = pcall(cast, i, p, pc, pawn, pressed, lt, dt)
            if not ok then plog("P%d Shrink Ray failed: %s", i, tostring(err)) end
        end
    end)
end)()

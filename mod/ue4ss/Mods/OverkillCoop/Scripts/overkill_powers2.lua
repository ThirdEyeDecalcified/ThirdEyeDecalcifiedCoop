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
local function keyOf(o) local k = nil; pcall(function() k = tostring(o:GetAddress()) end); return k end
local function locOf(a) local l = nil; pcall(function() l = a:K2_GetActorLocation() end); return l end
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

local function beamActor(at, height, radius)
    local world = OK.getWorld and OK.getWorld()
    if not world then return nil end
    local a = nil
    local cls = StaticFindObject(BEAM_CLASS)
    if valid(cls) then pcall(function() a = world:SpawnActor(cls, at, { Pitch = 0, Yaw = 0, Roll = 0 }) end) end
    local mc = nil
    if valid(a) then
        pcall(function()
            for _, c in ipairs(OK.arrayToList(a:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.StaticMeshComponent")))) do
                if valid(c) then mc = c break end
            end
        end)
    else
        local mesh = StaticFindObject(BEAM_MESH)
        local smCls = StaticFindObject("/Script/Engine.StaticMeshActor")
        if not (valid(mesh) and valid(smCls)) then return nil end
        pcall(function() a = world:SpawnActor(smCls, at, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
        if not valid(a) then return nil end
        mc = a.StaticMeshComponent
        pcall(function() mc:SetMobility(2) end)
        pcall(function() mc:SetStaticMesh(mesh) end)
    end
    if not valid(a) then return nil end
    if valid(mc) then pcall(function() mc:SetCollisionEnabled(0) end) end
    -- which way the beam mesh runs, so it can be stood upright and sized
    local ext = nil
    pcall(function() ext = mc.StaticMesh:GetBounds().BoxExtent end)
    local ex, ey, ez = 24, 24, 128
    if ext and type(ext.X) == "number" then ex, ey, ez = math.max(1, ext.X), math.max(1, ext.Y), math.max(1, ext.Z) end
    local rot, sc = { Pitch = 0, Yaw = 0, Roll = 0 }, nil
    if ex > ez and ex > ey then
        rot = { Pitch = 90, Yaw = 0, Roll = 0 }   -- (runs along X: stood up)
        sc = { X = height / (2 * ex), Y = radius / ey, Z = radius / ez }
    else
        sc = { X = radius / ex, Y = radius / ey, Z = height / (2 * ez) }
    end
    pcall(function() a:K2_SetActorRotation(rot, false) end)
    pcall(function() a:SetActorScale3D(sc) end)
    -- its bottom on the ground
    pcall(function()
        local o, e = { X = 0, Y = 0, Z = 0 }, { X = 0, Y = 0, Z = 0 }
        a:GetActorBounds(false, o, e)
        if type(o.Z) == "number" and type(e.Z) == "number" and e.Z > 1 then
            local l = a:K2_GetActorLocation()
            a:K2_SetActorLocation({ X = l.X + (at.X - o.X), Y = l.Y + (at.Y - o.Y), Z = l.Z + (at.Z - (o.Z - e.Z)) }, false, {}, true)
        end
    end)
    plog("Abducto-Beam: beam up (mesh %.0f x %.0f x %.0f, %s)", ex, ey, ez, valid(cls) and "the saucer's beam" or "its mesh")
    return a
end

state.abductoBeam = function(i, pc, pawn)
    local at = state.aimHit and state.aimHit(pc, pawn, CFG.ABDUCTO_RANGE or 6000)
    if not at then plog("P%d Abducto-Beam: nothing under the crosshair", i) return false end
    local secs = CFG.ABDUCTO_SECONDS or 7
    local R = CFG.ABDUCTO_PULL_RADIUS or 1100
    local b = { at = at, t0 = os.clock(), untilT = os.clock() + secs, people = {}, cars = {}, by = pawn,
        actor = beamActor(at, CFG.ABDUCTO_HEIGHT or 2600, CFG.ABDUCTO_BEAM_RADIUS or 260), R = R }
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
    if valid(b.actor) then pcall(function() b.actor:K2_DestroyActor() end) end
    if b.snd then pcall(function() b.snd:Stop() end) end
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
                            b.people[mk] = { n = m, cm = cm, g = g, h = 350 + (cnt % 6) * 170 + math.random(0, 120), ph = math.random() * 6.28 }
                        end
                    end
                end
                if CFG.ABDUCTO_CARS ~= false then
                    for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
                        local vk = valid(v) and keyOf(v)
                        local vl = vk and not b.cars[vk] and locOf(v)
                        if vl and dist2(vl, b.at) < b.R and math.abs(vl.Z - b.at.Z) < 1500 and not (state.vehicleDrivenKey and state.vehicleDrivenKey(vk)) then
                            b.cars[vk] = { v = v, h = 250 + math.random(0, 500), ph = math.random() * 6.28 }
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
                    local tz = b.at.Z + math.min(e.h, age * 260) + math.sin(age * 2 + e.ph) * 40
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
                    local tz = b.at.Z + math.min(e.h, age * 180)
                    local dx, dy, dz = tx - l.X, ty - l.Y, tz - l.Z
                    local d = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
                    local st = math.min(d, (CFG.ABDUCTO_CAR_SPEED or 420) * dt)
                    pcall(function() e.v:K2_SetActorLocation({ X = l.X + dx / d * st, Y = l.Y + dy / d * st, Z = l.Z + dz / d * st }, false, {}, true) end)
                    pcall(function()
                        local r = e.v:K2_GetActorRotation()
                        e.v:K2_SetActorRotation({ Pitch = r.Pitch, Yaw = (r.Yaw + 30 * dt) % 360, Roll = r.Roll }, false)
                    end)
                    pcall(function() e.v.RootComponent:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false, FName("None")) end)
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
    empAt[i] = os.clock() + (CFG.EMP_COOLDOWN or 3)
    local at = state.aimHit and state.aimHit(pc, ufo, CFG.EMP_RANGE or 15000)
    if not at then plog("P%d EMP: nothing under the crosshair", i) return end
    local R = CFG.EMP_RADIUS or 1200
    -- the beam: the mind-link's straight line, electric blue, saucer to the spot
    if state.linkToPoint then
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
            if state.cryoCarFreeze then pcall(state.cryoCarFreeze, v, ufo, CFG.EMP_CAR_SECONDS or 8) end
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
    plog("P%d EMP: %d car(s) stalled, %d machine(s) shorted out (the game's own EMP took %d)", i, nCars, nBots, nGame)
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
    local L = locks[i] or { reasons = {} }
    locks[i] = L
    if pawn then L.pawn, L.pc = pawn, pc end
    L.reasons[reason] = groups
    local ia = iaOf(L.pawn, L.pc)
    if not ia then return false end
    if L.ia ~= ia then L.ia, L.base = ia, nil end
    if not L.base then
        L.base = {}
        pcall(function() ia.m_aLockedGroups:ForEach(function(_, e) L.base[#L.base + 1] = e:get() end) end)
    end
    local want, seen = {}, {}
    for _, g in ipairs(L.base) do if not seen[g] then seen[g] = true; want[#want + 1] = g end end
    for _, gs in pairs(L.reasons) do for _, g in ipairs(gs) do if not seen[g] then seen[g] = true; want[#want + 1] = g end end end
    local ok = pcall(function()
        local arr = ia.m_aLockedGroups
        arr:Empty()
        for k, g in ipairs(want) do arr[k] = g end
    end)
    pcall(function() ia:RefreshCache() end)
    if next(L.reasons) == nil then L.base = nil end
    if not L.logged then L.logged = true; plog("P%d saucer input locks %s (%d group(s))", i, ok and "set" or "couldn't be set", #want) end
    return ok
end

-- The EMP Beam as a saucer weapon: picked on the wheel (X), the saucer's own guns are locked
-- and RT fires the EMP (again every few seconds while held); any other pick puts them back.
local emp = {}
state.saucerEmpOn = function(i) return emp[i] ~= nil end
state.saucerEmpMode = function(i, pc, ufo, on)
    if on then
        emp[i] = { pc = pc, ufo = ufo }
        pcall(state.saucerLock, i, ufo, pc, "emp", { 1 })
        if state.toast then pcall(state.toast, "EMP Beam - RT fires", 2) end
        plog("P%d EMP Beam picked (saucer guns locked)", i)
    elseif emp[i] then
        emp[i] = nil
        pcall(state.saucerLock, i, nil, nil, "emp", nil)
        plog("P%d EMP Beam put away", i)
    end
end
OK.addTickJob("saucerEmp", 0.0, function()
    for i, e in pairs(emp) do
        local ufo = nil
        if valid(e.pc) then pcall(function() ufo = e.pc.Pawn end) end
        if not (valid(ufo) and state.wheelInSaucer and state.wheelInSaucer(ufo)) then
            state.saucerEmpMode(i, nil, nil, false)
        elseif not state.trainerOpen and (OK.kbDown(e.pc, "Gamepad_RightTrigger") or (i == 1 and OK.kbDown(e.pc, "LeftMouseButton"))) then
            if (empAt[i] or 0) <= os.clock() then pcall(state.saucerEMP, i, e.pc, ufo) end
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
    local ok, v = pcall(function() return pc:GetInputAnalogKeyState({ KeyName = FName(name) }) end)
    return (ok and type(v) == "number") and v or 0
end
local function shove(ufo, vx, vy, vz, dt)
    pcall(function()
        local l = ufo:K2_GetActorLocation()
        ufo:K2_SetActorLocation({ X = l.X + vx * dt, Y = l.Y + vy * dt, Z = l.Z + vz * dt }, true, {}, false)
    end)
    pcall(function() local cm = ufo:GetMovementComponent(); cm.Velocity = { X = 0, Y = 0, Z = 0 } end)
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
            pcall(function()
                local cam = pc.PlayerCameraManager
                local f, r = cam:GetActorForwardVector(), cam:GetActorRightVector()
                local lx, ly = stickAxis(pc, "Gamepad_LeftX"), stickAxis(pc, "Gamepad_LeftY")
                if i == 1 and math.abs(lx) + math.abs(ly) < 0.1 then
                    -- (keyboard: W A S D)
                    ly = (OK.kbDown(pc, "W") and 1 or 0) - (OK.kbDown(pc, "S") and 1 or 0)
                    lx = (OK.kbDown(pc, "D") and 1 or 0) - (OK.kbDown(pc, "A") and 1 or 0)
                end
                local mag = math.min(1, math.sqrt(lx * lx + ly * ly))
                if mag > 0.15 then
                    local sp = (CFG.SAUCER_DRIVE_SPEED or 12000) * mag
                    local vx, vy, vz = f.X * ly + r.X * lx, f.Y * ly + r.Y * lx, f.Z * ly + r.Z * lx
                    local l = math.max(0.001, math.sqrt(vx * vx + vy * vy + vz * vz))
                    shove(ufo, vx / l * sp, vy / l * sp, vz / l * sp, dt)
                else
                    shove(ufo, 0, 0, 0, dt)   -- (hangs dead still)
                end
            end)
        else
            if b.driving then b.driving = false; plog("P%d gravity drive off", i) end
            -- a quick tap: the burst
            if not down and b.was and b.pressAt and now - b.pressAt < (CFG.SAUCER_DRIVE_HOLD or 0.3) and now > (b.readyAt or 0) and inS then
                b.untilT, b.readyAt = now + (CFG.SAUCER_BOOST_SECONDS or 1.2), now + (CFG.SAUCER_BOOST_COOLDOWN or 2.5)
                plog("P%d saucer boost", i)
            end
            if b.untilT and now < b.untilT and inS then
                pcall(function()
                    local f = pc.PlayerCameraManager:GetActorForwardVector()
                    local sp = CFG.SAUCER_BOOST_SPEED or 9000
                    shove(ufo, f.X * sp, f.Y * sp, f.Z * sp * 0.5, dt)
                end)
            end
            if b.untilT and (now >= b.untilT or not inS) then b.untilT = nil end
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

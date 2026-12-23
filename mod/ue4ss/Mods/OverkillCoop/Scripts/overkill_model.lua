--[[
    Third Eye Decalcified Co-op - EXPERIMENTAL: can the mod show a 3D model of its own?
    (Trainer > Test run > "Test model". Off unless picked; nothing is saved.)

    Reprobed draws its own spider legs with Unreal's shape-building part (ProceduralMeshComponent).
    This game has that part too, but its older engine has no way for a script to add one to an
    actor (Actor.AddComponentByClass came later).
    Build 311 borrowed the game's custom-shape mission zone, which has one in the editor, but
    on Dec 23 its copy had none: the game ships that zone without it ("the stand has no shape
    part"). Build 315 uses the older engine's own way instead: Actor.AddComponent makes a part
    from a template a blueprint class holds by name. The mod makes one shape-part template,
    adds it to Player 1's blueprint class's template list under its own name, and asks a plain
    stand (StaticMeshActor) in front of Player 1 to add a part from it. Each step is logged.

    Steps are written to the log first ("model: ..."), so if it takes the game down, the last
    line says where. The model is taken away on "Off" and before a map change.
    "Helicopter (test)": the 1959 soldier-drop helicopter (model_helicopter.lua, our own design,
    8 parts, about 14,300 triangles), 15 m ahead. It only stands there: no flying, no soldiers.
    The leg's shape (model_spider_leg.lua) is our own, made for the Reprobed spider legs; it is
    not from either game.
]]

local OK = OverkillCoop
if not OK then return end
local state, log, valid = OK.state, OK.log, OK.valid
local PAGE = 15
local TEMPLATE = "TE_ShapeTemplate"
local made, shape, turn = nil, nil, 0

-- the saucer's own metal, from its body (the saucer's mesh asset)
local asked = false
local function metal()
    local m, n = nil, nil
    -- (on foot the saucer isn't in memory: asked for once, it's loaded at the next visit to the
    -- main menu and kept, so the metal is there from then on)
    if not asked and not valid(StaticFindObject("/Game/Meshes/Vehicles/UFO.UFO")) then
        asked = true
        if type(LoadAsset) == "function" then pcall(LoadAsset, "/Game/Meshes/Vehicles/UFO.UFO") end
    end
    pcall(function()
        local sm = StaticFindObject("/Game/Meshes/Vehicles/UFO.UFO")
        if valid(sm) then
            local mt = sm:GetMaterial(0)
            if valid(mt) then m, n = mt, OK.shortName(mt) end
        end
    end)
    return m, n
end

local function pitched(deg) local h = math.rad(deg) / 2; return { X = 0, Y = -math.sin(h), Z = 0, W = math.cos(h) } end

local function box()
    local d = { pos = {}, nor = {}, tri = {} }
    local function side(n, u, w)
        local b = #d.pos / 3
        for _, q in ipairs({ { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }) do
            for a = 1, 3 do d.pos[#d.pos + 1] = (n[a] + u[a] * q[1] + w[a] * q[2]) * 40; d.nor[#d.nor + 1] = n[a] end
        end
        for _, k in ipairs({ 0, 2, 1, 0, 3, 2 }) do d.tri[#d.tri + 1] = b + k end
    end
    for s = -1, 1, 2 do
        side({ s, 0, 0 }, { 0, s, 0 }, { 0, 0, 1 }); side({ 0, s, 0 }, { 0, 0, s }, { 1, 0, 0 }); side({ 0, 0, s }, { s, 0, 0 }, { 0, 1, 0 })
    end
    return d
end

-- rotate a point by a quaternion (for putting the leg's two parts into one shape)
local function rotate(q, x, y, z)
    local qx, qy, qz, qw = q.X, q.Y, q.Z, q.W
    local tx, ty, tz = 2 * (qy * z - qz * y), 2 * (qz * x - qx * z), 2 * (qx * y - qy * x)
    return x + qw * tx + (qy * tz - qz * ty), y + qw * ty + (qz * tx - qx * tz), z + qw * tz + (qx * ty - qy * tx)
end

-- one section per part (the zone's shape part takes several sections)
local function draw(c, section, what, d, at, rot, plain)
    local P, N, U, T = {}, {}, {}, {}
    for i = 1, #d.pos, 3 do
        local x, y, z = rotate(rot, d.pos[i], d.pos[i + 1], d.pos[i + 2])
        local a, b, e = rotate(rot, d.nor[i], d.nor[i + 1], d.nor[i + 2])
        P[#P + 1] = { X = x + at.X, Y = y + at.Y, Z = z + at.Z }
        N[#N + 1] = { X = a, Y = b, Z = e }
        local ax, by, ez = math.abs(a), math.abs(b), math.abs(e)
        U[#U + 1] = ax > by and ax > ez and { X = y / 100, Y = z / 100 } or by > ez and { X = x / 100, Y = z / 100 } or { X = x / 100, Y = y / 100 }
    end
    for i = 1, #d.tri, 3 do T[i], T[i + 1], T[i + 2] = d.tri[i], d.tri[i + 1], d.tri[i + 2] end
    log("model: %s: drawing %d points, %d triangles", what, #P, #T // 3)
    -- (this engine's version has no colour-conversion flag at the end: 11 values, not 12)
    c:CreateMeshSection_LinearColor(section, P, T, N, U, {}, {}, {}, {}, {}, false)
    local got = -1
    pcall(function() got = c.ProcMeshSections[section + 1].ProcVertexBuffer:GetArrayNum() end)
    log("model: %s: the game holds %d of %d points", what, got, #P)
    local m, n = nil, nil
    if not plain then m, n = metal() end
    if plain then log("model: %s: left plain (the game's default grey)", what)
    elseif m then log("model: %s: saucer metal %s", what, n); pcall(function() c:SetMaterial(section, m) end)
    else log("model: %s: no saucer metal in memory, left plain", what) end
    return got ~= 0
end

-- a shape part for the stand: AddComponentByClass where the engine has it, else the template way
local PMC = "/Script/ProceduralMeshComponent.ProceduralMeshComponent"
local IDENT = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
local function hasTemplate(bp)
    local found = false
    pcall(function()
        local arr = bp.ComponentTemplates
        for i = 1, arr:GetArrayNum() do
            local t = arr[i]
            if valid(t) and t:GetFName():ToString() == TEMPLATE then found = true end
        end
    end)
    return found
end
local function addShape(a, ctx)
    local cls = StaticFindObject(PMC)
    if not valid(cls) then log("model: the shape-building kind isn't loaded"); return nil end
    local okN, c = pcall(function() return a:AddComponentByClass(cls, false, IDENT, false) end)
    if okN and valid(c) then return c, "AddComponentByClass" end
    local bp = nil
    pcall(function() bp = ctx:GetClass() end)
    if not valid(bp) then log("model: no blueprint class to hold the template"); return nil end
    log("model: template list on %s", OK.shortName(bp))
    if not hasTemplate(bp) then
        local okT, t = pcall(function() return StaticConstructObject(cls, bp, FName(TEMPLATE)) end)
        if not (okT and valid(t)) then log("model: couldn't make the template (%s)", tostring(t)); return nil end
        log("model: template made (%s)", OK.shortName(t))
        local tries = {
            { "add at the end", function() local arr = bp.ComponentTemplates; arr[arr:GetArrayNum() + 1] = t end },
            { "whole list", function()
                local list = {}
                local arr = bp.ComponentTemplates
                for i = 1, arr:GetArrayNum() do list[#list + 1] = arr[i] end
                list[#list + 1] = t
                bp.ComponentTemplates = list
            end },
        }
        for _, tr in ipairs(tries) do
            if not hasTemplate(bp) then
                local okA, err = pcall(tr[2])
                log("model: template on the list (%s): %s", tr[1], okA and (hasTemplate(bp) and "yes" or "no") or tostring(err))
            end
        end
        if not hasTemplate(bp) then log("model: the template couldn't be put on the list"); return nil end
    end
    log("model: asking the stand to add a part from the template")
    local okC, c2 = pcall(function() return a:AddComponent(FName(TEMPLATE), false, IDENT, ctx) end)
    if okC and valid(c2) then return c2, "AddComponent from a template" end
    log("model: the stand gave no part (%s)", tostring(c2))
    return nil
end

-- For other parts of the mod (the Spider Legs' 3D look): one shape on its own stand, far below
-- the map, ready to be placed. d = { pos, nor, tri } as in the model files; mat = a material or
-- nil (the saucer's). Returns the stand, or nil and why.
local legCache = nil
state.modelLeg = function()
    if legCache == nil then
        local okL, leg = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_spider_leg.lua")
        legCache = (okL and type(leg) == "table") and leg or false
    end
    return legCache or nil
end
state.modelPart = function(d, what, mat)
    local me = OK.getPawn(OK.player1Controller())
    local cls = StaticFindObject("/Script/Engine.StaticMeshActor")
    if not (valid(me) and valid(cls)) then return nil, "not in a level" end
    local xf = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = -100000 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local gs = OK.getStatics()
    local a = gs:BeginDeferredActorSpawnFromClass(OK.getWorld(), cls, xf, 1, nil)
    if not valid(a) then return nil, "no stand" end
    pcall(function() a.StaticMeshComponent:SetMobility(2) end)
    a = gs:FinishSpawningActor(a, xf)
    if not valid(a) then return nil, "stand not finished" end
    pcall(function() a:SetActorEnableCollision(false) end)
    local c = addShape(a, me)
    if not c then pcall(function() a:K2_DestroyActor() end); return nil, "no shape part" end
    local okD, drawn = pcall(draw, c, 0, what, d, { X = 0, Y = 0, Z = 0 }, { X = 0, Y = 0, Z = 0, W = 1 }, mat ~= nil)
    if not (okD and drawn) then pcall(function() a:K2_DestroyActor() end); return nil, okD and "nothing drawn" or tostring(drawn) end
    if mat then pcall(function() c:SetMaterial(0, mat) end) end
    pcall(function() c:SetCollisionEnabled(0) end)
    pcall(function() c:SetCastShadow(true) end)
    return a
end

-- the helicopter's rotors (each on its own stand, riding on the body) and its flight
local rig = { fly = false }
local function clear()
    turn = turn + 1
    for _, a in ipairs({ rig.rotor, rig.tail }) do if valid(a) then pcall(function() a:K2_DestroyActor() end) end end
    rig = { fly = false }
    if made and valid(made) then log("model: taking it away"); pcall(function() made:K2_DestroyActor() end) end
    made, shape = nil, nil
end
OK.onWorldChange(function() made, shape = nil, nil; rig = { fly = false }; turn = turn + 1 end)

-- rotors spin (they come up to speed over 3 s); with the flying test it lifts off after 3 s,
-- climbs 20 m over 6 s, then circles Player 1 30 m out, nose along the way it's going, banked
OK.addTickJob("heliFly", 0.02, function()
    if not (made and valid(made)) or not rig.t0 then return end
    local now = os.clock()
    local dt = math.min(0.1, now - (rig.last or now))
    rig.last = now
    local age = now - rig.t0
    local rpm = math.min(1, age / 3)
    if valid(rig.rotor) then pcall(function() rig.rotor:K2_AddActorLocalRotation({ Pitch = 0, Yaw = 1400 * rpm * dt, Roll = 0 }, false, {}, true) end) end
    if valid(rig.tail) then pcall(function() rig.tail:K2_AddActorLocalRotation({ Pitch = 2600 * rpm * dt, Yaw = 0, Roll = 0 }, false, {}, true) end) end
    if not rig.fly or age < 3 then return end
    local me = OK.getPawn(OK.player1Controller())
    if not valid(me) then return end
    local okP, P = pcall(function() return me:K2_GetActorLocation() end)
    if not okP then return end
    local cur = rig.pos
    if not cur then local okC, c = pcall(function() return made:K2_GetActorLocation() end); if not okC then return end; cur = { X = c.X, Y = c.Y, Z = c.Z }; rig.ground = c.Z end
    local up = math.min(1, (age - 3) / 6)
    local want
    if up < 1 then
        want = { X = cur.X, Y = cur.Y, Z = rig.ground + 2000 * (0.5 - 0.5 * math.cos(up * math.pi)) }
    else
        rig.ang = rig.ang or math.atan(cur.Y - P.Y, cur.X - P.X)
        rig.ang = rig.ang + dt * 800 / 3000
        want = { X = P.X + math.cos(rig.ang) * 3000, Y = P.Y + math.sin(rig.ang) * 3000, Z = P.Z + 2000 }
    end
    local k = up < 1 and 1 or math.min(1, dt * 1.5)
    local nxt = { X = cur.X + (want.X - cur.X) * k, Y = cur.Y + (want.Y - cur.Y) * k, Z = cur.Z + (want.Z - cur.Z) * k }
    local vx, vy = nxt.X - cur.X, nxt.Y - cur.Y
    if vx * vx + vy * vy > 1 then rig.yaw = math.deg(math.atan(vy, vx)) end
    rig.pos = nxt
    local bank = up < 1 and 0 or 12
    pcall(function() made:K2_SetActorLocationAndRotation(nxt, { Pitch = up < 1 and 0 or -6, Yaw = rig.yaw or 0, Roll = bank }, false, {}, true) end)
end)

local function make(v)
    local me = OK.getPawn(OK.player1Controller())
    if not valid(me) then log("model: not in a level yet"); return end
    local cls = StaticFindObject("/Script/Engine.StaticMeshActor")
    if not valid(cls) then log("model: no stand kind"); return end
    local l, f, half = me:K2_GetActorLocation(), me:GetActorForwardVector(), 90
    pcall(function() half = me.CapsuleComponent:GetUnscaledCapsuleHalfHeight() end)
    local heli = v:find("Helicopter", 1, true) ~= nil
    -- (side on to the player, at their feet: 4 m ahead, the 12 m helicopter 15 m ahead)
    local ahead = heli and 1500 or 400
    local yaw = math.atan(f.X, -f.Y)
    local xf = { Rotation = { X = 0, Y = 0, Z = math.sin(yaw / 2), W = math.cos(yaw / 2) },
        Translation = { X = l.X + f.X * ahead, Y = l.Y + f.Y * ahead, Z = l.Z - half }, Scale3D = { X = 1, Y = 1, Z = 1 } }
    log("model: making a stand for: %s", v)
    local gs = OK.getStatics()
    local a = gs:BeginDeferredActorSpawnFromClass(OK.getWorld(), cls, xf, 1, nil)
    if not valid(a) then log("model: the game wouldn't make the stand"); return end
    pcall(function() a.StaticMeshComponent:SetMobility(2) end)
    a = gs:FinishSpawningActor(a, xf)
    if not valid(a) then log("model: the stand wasn't finished"); return end
    made = a
    pcall(function() a:SetActorEnableCollision(false) end)
    local c, how = addShape(a, me)
    if not c then log("model: no shape part, nothing drawn"); clear(); return end
    shape = c
    log("model: shape part made with %s (%s)", how, OK.shortName(c))
    pcall(function() c:ClearAllMeshSections() end)
    pcall(function() c:SetCollisionEnabled(0) end)
    pcall(function() c:SetHiddenInGame(false, false) end)
    pcall(function() c:SetVisibility(true, false) end)
    if v == "Small box" then
        if not draw(c, 0, "box", box(), { X = 0, Y = 0, Z = 60 }, pitched(0)) then clear() end
        return
    end
    if heli then
        local okH, h = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_helicopter.lua")
        if not (okH and type(h) == "table") then log("model: the helicopter's file didn't load: %s", tostring(h)); clear(); return end
        -- one part at a time, a moment apart (8 sections in one shape part); the rotors are drawn
        -- around their hubs. Metal on the body, fittings and rotors; the rest plain for now.
        local PARTS = { "body", "glass", "dark", "metal", "markings", "canvas", "rotor", "tail_rotor" }
        local METAL = { body = true, metal = true, rotor = true, tail_rotor = true }
        local hubs, mine = h.hubs or {}, turn
        local function step(i)
            if i > #PARTS or mine ~= turn or not (made and valid(made)) then
                if i > #PARTS then log("model: helicopter done") end
                return
            end
            local nm = PARTS[i]
            local d = h[nm]
            local c2 = valid(shape) and shape or nil
            if type(d) == "table" and d.pos and c2 then
                local at = hubs[nm] or { X = 0, Y = 0, Z = 0 }
                local okD, err = pcall(draw, c2, i - 1, nm, d, { X = at.X, Y = at.Y, Z = at.Z }, pitched(0), not METAL[nm])
                if not okD then log("model: %s: %s", nm, tostring(err)) end
            else
                log("model: helicopter has no part %s", nm)
            end
            OK.later(0.2, "modelHeli", function() OK.runGame("modelHeli", function() step(i + 1) end) end)
        end
        -- (build 320: the rotors on stands of their own, so they can turn; the body takes the
        -- other six parts)
        local nParts = #PARTS
        PARTS = { "body", "glass", "dark", "metal", "markings", "canvas" }
        local function rotors()
            if mine ~= turn or not (made and valid(made)) then return end
            for _, r in ipairs({ { "rotor", "rotor" }, { "tail_rotor", "tail" } }) do
                local d = h[r[1]]
                local hub = hubs[r[1]] or { X = 0, Y = 0, Z = 0 }
                if type(d) == "table" and d.pos and state.modelPart then
                    local okR, a = pcall(state.modelPart, d, r[1], nil)
                    if okR and valid(a) then
                        pcall(function() a:K2_AttachToComponent(made:K2_GetRootComponent(), FName("None"), 0, 0, 0, false) end)
                        pcall(function() a:K2_SetActorRelativeLocation({ X = hub.X, Y = hub.Y, Z = hub.Z }, false, {}, true) end)
                        pcall(function() a:K2_SetActorRelativeRotation({ Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true) end)
                        rig[r[2]] = a
                        log("model: %s on its own stand, at its hub", r[1])
                    else
                        log("model: %s couldn't get its own stand", r[1])
                    end
                end
            end
            rig.fly = v:find("flying", 1, true) ~= nil
            rig.t0 = os.clock()
            log("model: helicopter rotors %s%s", (rig.rotor or rig.tail) and "turning" or "missing", rig.fly and ", flying test: lifting off in 3 s" or "")
        end
        local stepRaw = step
        step = function(i)
            if i > #PARTS then if mine == turn then OK.later(0.2, "modelHeliRotors", function() OK.runGame("modelHeliRotors", rotors) end) end; return stepRaw(nParts + 1) end
            return stepRaw(i)
        end
        step(1)
        return
    end
    local okL, leg = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_spider_leg.lua")
    if not (okL and type(leg) == "table") then log("model: the leg's file didn't load: %s", tostring(leg)); clear(); return end
    -- hip, knee 140 up and out at 30 degrees, foot 230 down at 80 degrees, its tip 10 into the ground
    local U, L = 30, -80
    local hip = { X = -80, Y = 0, Z = -10 + 230 * math.sin(math.rad(80)) - 140 * math.sin(math.rad(U)) }
    local knee = { X = hip.X + 140 * math.cos(math.rad(U)), Y = 0, Z = hip.Z + 140 * math.sin(math.rad(U)) }
    if not draw(c, 0, "upper leg", leg.upper, hip, pitched(U)) then clear(); return end
    local mine = turn
    OK.later(0.5, "modelLowerLeg", function()
        if mine == turn and made and valid(made) then
            local c2 = valid(shape) and shape or nil
            if c2 then pcall(draw, c2, 1, "lower leg", leg.lower, knee, pitched(L)) end
        end
    end)
end

local current = "Off"
state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_model", page = PAGE,
    label = "TEST  Test model: our own 3D shape in front of Player 1 (may crash the game)",
    options = { "Off", "Small box", "Spider leg", "Helicopter (test)", "Helicopter (flying test)" },
    get = function() return current end,
    set = function(v)
        current = v
        OK.runGame("testModel", function()
            clear()
            if v ~= "Off" then
                local ok, err = pcall(make, v)
                if not ok then log("model: stopped: %s", tostring(err)); clear() end
            end
        end)
    end }

--[[
    Third Eye Decalcified Co-op - EXPERIMENTAL: can the mod show a 3D model of its own?
    (Trainer > Test run > "Test model". Off unless picked; nothing is saved.)

    Reprobed draws its own spider legs with Unreal's shape-building part (ProceduralMeshComponent).
    This game has that part too, but its older engine has no way for a script to add one to an
    actor (Actor.AddComponentByClass came later). So this borrows an actor that already has one:
    the game's own custom-shape mission zone (BP_MissionTriggerZone_CustomShape, used on maps).
    A copy is made in front of Player 1 with its touching, ticking and mission side switched off,
    and the model is drawn into its shape part. If the game hasn't got that zone loaded on this
    map, the log says so and nothing is made.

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
local ZONE = "/Game/Blueprints/Missions/Triggers/BP_MissionTriggerZone_CustomShape.BP_MissionTriggerZone_CustomShape_C"
local made, turn = nil, 0

-- the saucer's own metal, from its body (the saucer's mesh asset)
local function metal()
    local m, n = nil, nil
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

local function clear()
    turn = turn + 1
    if made and valid(made) then log("model: taking it away"); pcall(function() made:K2_DestroyActor() end) end
    made = nil
end
OK.onWorldChange(function() made = nil; turn = turn + 1 end)

local function make(v)
    local me = OK.getPawn(OK.player1Controller())
    if not valid(me) then log("model: not in a level yet"); return end
    local cls = StaticFindObject(ZONE)
    if not valid(cls) then log("model: this map hasn't loaded the game's custom-shape zone, so there's nothing to draw into"); return end
    local l, f, half = me:K2_GetActorLocation(), me:GetActorForwardVector(), 90
    pcall(function() half = me.CapsuleComponent:GetUnscaledCapsuleHalfHeight() end)
    local heli = v:find("Helicopter", 1, true) ~= nil
    -- (side on to the player, at their feet: 4 m ahead, the 12 m helicopter 15 m ahead)
    local ahead = heli and 1500 or 400
    local yaw = math.atan(f.X, -f.Y)
    local xf = { Rotation = { X = 0, Y = 0, Z = math.sin(yaw / 2), W = math.cos(yaw / 2) },
        Translation = { X = l.X + f.X * ahead, Y = l.Y + f.Y * ahead, Z = l.Z - half }, Scale3D = { X = 1, Y = 1, Z = 1 } }
    log("model: making a stand for: %s (a copy of the game's custom-shape zone)", v)
    local gs = OK.getStatics()
    local a = gs:BeginDeferredActorSpawnFromClass(OK.getWorld(), cls, xf, 1, nil)
    if not valid(a) then log("model: the game wouldn't make the stand"); return end
    -- (no touching, so it can never set off anything as a mission zone)
    pcall(function() a:SetActorEnableCollision(false) end)
    a = gs:FinishSpawningActor(a, xf)
    if not valid(a) then log("model: the stand wasn't finished"); return end
    made = a
    pcall(function() a:SetActorEnableCollision(false) end)
    pcall(function() a:SetActorTickEnabled(false) end)
    pcall(function() a:SetActorHiddenInGame(false) end)
    local c = OK.subObj(a, "ProceduralMesh")
    if not c then log("model: the stand has no shape part"); clear(); return end
    log("model: shape part found (%s)", OK.shortName(c))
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
            local c2 = OK.subObj(made, "ProceduralMesh")
            if type(d) == "table" and d.pos and c2 then
                local at = hubs[nm] or { X = 0, Y = 0, Z = 0 }
                local okD, err = pcall(draw, c2, i - 1, nm, d, { X = at.X, Y = at.Y, Z = at.Z }, pitched(0), not METAL[nm])
                if not okD then log("model: %s: %s", nm, tostring(err)) end
            else
                log("model: helicopter has no part %s", nm)
            end
            OK.later(0.2, "modelHeli", function() OK.runGame("modelHeli", function() step(i + 1) end) end)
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
            local c2 = OK.subObj(made, "ProceduralMesh")
            if c2 then pcall(draw, c2, 1, "lower leg", leg.lower, knee, pitched(L)) end
        end
    end)
end

local current = "Off"
state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_model", page = PAGE,
    label = "TEST  Test model: our own 3D shape in front of Player 1 (may crash the game)",
    options = { "Off", "Small box", "Spider leg", "Helicopter (test)" },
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

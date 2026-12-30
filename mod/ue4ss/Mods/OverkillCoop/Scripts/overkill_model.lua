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
local CFG = OK.CFG or {}
local PAGE = 15
local TEMPLATE = "TE_ShapeTemplate"
local made, shape, turn = nil, nil, 0
state.shotWatch = state.shotWatch or {}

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
local quiet = false       -- (many small parts drawn at once: their lines left out of the log)
local solidNext = false   -- (the next section drawn gets collision: the helicopter's body)
local function draw(c, section, what, d, at, rot, plain)
    local P, N, U, T, G = {}, {}, {}, {}, {}
    -- (build 365: a model with its own picture layout - d.uv, two numbers a point, and d.tan,
    -- four a point - is drawn with it, so one fitted picture covers the whole model; others get
    -- the box-projected metre tiles as before)
    local uv, tan = d.uv, d.tan
    for i = 1, #d.pos, 3 do
        local x, y, z = rotate(rot, d.pos[i], d.pos[i + 1], d.pos[i + 2])
        local a, b, e = rotate(rot, d.nor[i], d.nor[i + 1], d.nor[i + 2])
        P[#P + 1] = { X = x + at.X, Y = y + at.Y, Z = z + at.Z }
        N[#N + 1] = { X = a, Y = b, Z = e }
        local v = (i - 1) // 3
        if uv and uv[v * 2 + 2] then
            U[#U + 1] = { X = uv[v * 2 + 1], Y = uv[v * 2 + 2] }
        else
            local ax, by, ez = math.abs(a), math.abs(b), math.abs(e)
            U[#U + 1] = ax > by and ax > ez and { X = y / 100, Y = z / 100 } or by > ez and { X = x / 100, Y = z / 100 } or { X = x / 100, Y = y / 100 }
        end
        if tan and tan[v * 4 + 4] then
            local tx, ty, tz = rotate(rot, tan[v * 4 + 1], tan[v * 4 + 2], tan[v * 4 + 3])
            G[#G + 1] = { TangentX = { X = tx, Y = ty, Z = tz }, bFlipTangentY = tan[v * 4 + 4] < 0 }
        end
    end
    if #G ~= #P then G = {} end
    for i = 1, #d.tri, 3 do T[i], T[i + 1], T[i + 2] = d.tri[i], d.tri[i + 1], d.tri[i + 2] end
    if not quiet then log("model: %s: drawing %d points, %d triangles", what, #P, #T // 3) end
    -- (this engine's version has no colour-conversion flag at the end: 11 values, not 12)
    local solid = solidNext
    solidNext = false
    c:CreateMeshSection_LinearColor(section, P, T, N, U, {}, {}, {}, {}, G, solid)
    if solid then
        pcall(function() c:SetCollisionProfileName(FName("BlockAllDynamic")) end)
        pcall(function() c:SetCollisionEnabled(3) end)
        if not quiet then log("model: %s: solid (shots and people bump into it)", what) end
    end
    local got = -1
    pcall(function() got = c.ProcMeshSections[section + 1].ProcVertexBuffer:GetArrayNum() end)
    if not quiet then log("model: %s: the game holds %d of %d points", what, got, #P) end
    local m, n = nil, nil
    if not plain then m, n = metal() end
    if plain then if not quiet then log("model: %s: left plain (the game's default grey)", what) end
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

-- (build 345) STANDS ARE KEPT AND USED AGAIN. Three crashes (05:29, 05:44, 06:06) came from inside
-- the game while it made a shape part from the template - the helicopter, its rotors, the
-- planes and the saucer made dozens a session, all over again each time one came back. Now a
-- stand that's done with is hidden under the map with its shape cleared, and the next model
-- takes it: after the first of each, almost no new parts are made. state.modelRelease(a) for
-- any stand (anything else is simply destroyed).
local pool = { free = {}, comp = {} }
OK.onWorldChange(function() pool = { free = {}, comp = {} } end)
local function newStand(me, xf)
    while #pool.free > 0 do
        local e = table.remove(pool.free)
        if valid(e.a) and valid(e.c) then
            pcall(function() e.a:K2_SetActorLocationAndRotation(xf.Translation, { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true) end)
            pcall(function() e.a:SetActorHiddenInGame(false) end)
            pool.reused = (pool.reused or 0) + 1
            return e.a, e.c, "a kept stand"
        end
    end
    local cls = StaticFindObject("/Script/Engine.StaticMeshActor")
    local gs = OK.getStatics()
    local a = gs:BeginDeferredActorSpawnFromClass(OK.getWorld(), cls, xf, 1, nil)
    if not valid(a) then return nil, nil, "no stand" end
    pcall(function() a.StaticMeshComponent:SetMobility(2) end)
    a = gs:FinishSpawningActor(a, xf)
    if not valid(a) then return nil, nil, "stand not finished" end
    local c, how = addShape(a, me)
    if not c then pcall(function() a:K2_DestroyActor() end); return nil, nil, "no shape part" end
    pool.comp[OK.keyOf(a)] = c
    pool.made = (pool.made or 0) + 1
    return a, c, how
end
function state.modelRelease(a)
    if not valid(a) then return end
    local c = pool.comp[OK.keyOf(a)]
    if not (c and valid(c)) or #pool.free >= (CFG.MODEL_POOL_MAX or 120) then
        pool.comp[OK.keyOf(a)] = nil
        pcall(function() a:K2_DestroyActor() end)
        return
    end
    for _, e in ipairs(pool.free) do if e.a == a then return end end
    pcall(function() a:K2_DetachFromActor(1, 1, 1) end)
    pcall(function() a:SetActorHiddenInGame(true) end)
    pcall(function() a:SetActorEnableCollision(false) end)
    pcall(function() c:SetCollisionEnabled(0) end)
    pcall(function() c:ClearAllMeshSections() end)
    pcall(function() a:SetActorScale3D({ X = 1, Y = 1, Z = 1 }) end)
    pcall(function() a:K2_SetActorLocationAndRotation({ X = 0, Y = 0, Z = -100000 }, { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true) end)
    pool.free[#pool.free + 1] = { a = a, c = c }
end
function state.modelPoolSays() return string.format("%d made, %d used again, %d waiting", pool.made or 0, pool.reused or 0, #pool.free) end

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
    if not valid(me) then return nil, "not in a level" end
    local xf = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = -100000 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local a, c, why = newStand(me, xf)
    if not c then return nil, why end
    pcall(function() a:SetActorEnableCollision(false) end)
    local okD, drawn = pcall(draw, c, 0, what, d, { X = 0, Y = 0, Z = 0 }, { X = 0, Y = 0, Z = 0, W = 1 }, mat ~= nil)
    if not (okD and drawn) then state.modelRelease(a); return nil, okD and "nothing drawn" or tostring(drawn) end
    if mat then pcall(function() c:SetMaterial(0, mat) end) end
    pcall(function() c:SetCollisionEnabled(0) end)
    pcall(function() c:SetCastShadow(true) end)
    return a
end

-- the helicopter's rotors (each on its own stand, riding on the body) and its flight
-- (build 352, Keaton: "wrecks should be solid objects". Our models' shapes have no body the
-- game's physics meets; a wreck gets a hidden box of its size that blocks people, cars and
-- shots. state.wreckBlock(at, yaw, length, width, height) -> the box (take it away with the wreck))
function state.wreckBlock(at, yaw, lx, wy, hz)
    if CFG.SOLID_WRECKS == false or not at then return nil end
    local a = nil
    pcall(function()
        local CUBE = "/Engine/BasicShapes/Cube.Cube"
        local cube = StaticFindObject(CUBE)
        if not valid(cube) then pcall(function() LoadAsset(CUBE) end); cube = StaticFindObject(CUBE) end
        if not valid(cube) then return end
        a = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), { X = at.X, Y = at.Y, Z = at.Z + hz / 2 }, { Pitch = 0, Yaw = yaw or 0, Roll = 0 })
        local sm = a.StaticMeshComponent
        -- (build 379: hidden FIRST. The profile call below took one value and was given two, so it
        -- failed and every hiding line after it was skipped: Keaton's grey box over each wreck)
        pcall(function() a:SetActorHiddenInGame(true) end)
        pcall(function() sm:SetHiddenInGame(true, false) end)
        pcall(function() sm:SetVisibility(false, false) end)
        sm:SetMobility(2)
        sm:SetStaticMesh(cube)
        a:SetActorScale3D({ X = lx / 100, Y = wy / 100, Z = hz / 100 })
        pcall(function() sm:SetCollisionProfileName(FName("BlockAll")) end)
        sm:SetCollisionEnabled(3)
        sm:SetHiddenInGame(true, false)
        -- (build 369: it showed - a grey grid box under every wreck, the "black box". Hidden
        -- every way there is; hiding doesn't take its collision away)
        pcall(function() sm:SetVisibility(false, false) end)
        pcall(function() a:SetActorHiddenInGame(true) end)
        sm:SetCastShadow(false)
    end)
    return valid(a) and a or nil
end
local rig = { fly = false }
local function unblock() if rig and valid(rig.block) then pcall(function() rig.block:K2_DestroyActor() end) end end
-- (build 354) the door gunners: real game soldiers standing in the open cabin of helicopter v2.
-- Taken away with it; when it's shot down they fall out (and don't live through it)
local function gunnersOff(fall)
    for _, g in ipairs((rig and rig.gunners) or {}) do
        if valid(g.a) then
            if state.seatFree then state.seatFree(g.a, fall) end
            if fall then
                local a = g.a
                OK.later(1.5, "heliGunnerFall", function() if valid(a) and state.gameDamage then pcall(state.gameDamage, a, 100000.0, nil) end end, true)
            else
                pcall(function() g.a:K2_DestroyActor() end)
            end
        end
    end
    if rig then rig.gunners = nil end
end
-- several paints on one stand (the dragon's parts): list = { { name, d, mat }, ... }, each its
-- own section with its own material; with collide, the "red" section (the main surface) is solid
state.modelParts = function(list, what, collide)
    local me = OK.getPawn(OK.player1Controller())
    if not valid(me) then return nil, "not in a level" end
    local xf = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = 0, Y = 0, Z = -100000 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local a, c, why = newStand(me, xf)
    if not c then return nil, why end
    pcall(function() a:SetActorEnableCollision(collide == true) end)
    pcall(function() c:SetCollisionEnabled(collide and 3 or 0) end)
    quiet = true
    local drawn = 0
    for i, sct in ipairs(list) do
        if collide and sct[1] == "red" then solidNext = true end
        local okD, r = pcall(draw, c, i - 1, what .. "/" .. tostring(sct[1]), sct[2], { X = 0, Y = 0, Z = 0 }, { X = 0, Y = 0, Z = 0, W = 1 }, true)
        if okD and r then drawn = drawn + 1 end
        if sct[3] then pcall(function() c:SetMaterial(i - 1, sct[3]) end) end
    end
    quiet = false
    solidNext = false
    pcall(function() c:SetCastShadow(true) end)
    if drawn == 0 then state.modelRelease(a); return nil, "nothing drawn" end
    return a
end

local function clear()
    turn = turn + 1
    if rig.drop then for _, c in pairs(rig.drop.cables or {}) do if valid(c) then pcall(function() c:K2_DestroyActor() end) end end end
    for _, a in ipairs({ rig.rotor, rig.tail }) do state.modelRelease(a) end
    unblock()
    gunnersOff(false)
    rig = { fly = false }
    state.shotWatch.heli = nil
    if made and valid(made) then log("model: taking it away"); state.modelRelease(made) end
    made, shape = nil, nil
end
OK.onWorldChange(function() made, shape = nil, nil; unblock(); rig = { fly = false }; state.shotWatch.heli = nil; turn = turn + 1 end)
-- (build 337: gone when every player is down; the next one a minute after they're up)
if state.onPlayersDown then state.onPlayersDown("helicopter", function()
    if made or rig.rotor then clear() end
    heliNextAt = (state.enemyNow and state.enemyNow() or os.clock()) + (CFG.HELI_RESPAWN or 60)
end) end

-- rotors spin (they come up to speed over 3 s); with the flying test it lifts off after 3 s,
-- climbs 20 m over 6 s, then circles Player 1 30 m out, nose along the way it's going, banked
-- Build 324: it's a target. Health CFG.HELI_HP (150); each player's shot that ends on it takes
-- off what the Wreck job counts for a building hit (a stronger gun more). Smoke under half
-- health; at nothing it blows up, its rotors wind down, and it falls spinning; on the ground
-- a second blast, fire, and the wreck stays CFG.HELI_WRECK_SECONDS (45) before it's taken away.
-- (the enemy clock - stops while the trainer is open or people are frozen - and its sounds)
local function clk() return state.enemyNow and state.enemyNow() or os.clock() end
local HSND = {
    thump = "/Game/Audio/Cues/Destruction/Impact/s_pk_impact_earth_cue.s_pk_impact_earth_cue",
    hum = "/Game/Audio/Cues/Vehicle/s_vehicle_basic_cue.s_vehicle_basic_cue",
    hit = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_damage_hull_cue.s_vehicle_tank_damage_hull_cue",
    die = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_destroy_cue.s_vehicle_tank_destroy_cue",
}
if state.bankAdd then for _, p in pairs(HSND) do pcall(state.bankAdd, p) end end
local function hsnd(k, at, v, p) if state.enemySound and at then pcall(state.enemySound, HSND[k], at, v, p) end end
local HFX = {
    hit   = "/Game/VFX/PFX/Destructions/Vehicle/PFX_Grenade_Explosion.PFX_Grenade_Explosion",
    smoke = "/Game/VFX/PFX/Destructions/Vehicle/PFX_afterburn_car_01.PFX_afterburn_car_01",
    boom  = "/Game/VFX/PFX/Destructions/Vehicle/PFX_explosion_military_truck_01.PFX_explosion_military_truck_01",
    fire  = "/Game/VFX/PFX/Destructions/Vehicle/PFX_afterburn_military_truck_01.PFX_afterburn_military_truck_01",
    sound = "/Game/Audio/Cues/Weapon/NPC/s_weap_explosion_cue.s_weap_explosion_cue",
}
if state.bankAdd then for _, p in pairs(HFX) do pcall(state.bankAdd, p) end end
local function hfx(key, at, scale, attach)
    if not state.playFx then return nil end
    local tpl = StaticFindObject(HFX[key])
    if not valid(tpl) then
        if not rig["miss" .. key] then rig["miss" .. key] = true; log("model: helicopter %s effect isn't loaded yet (it loads at the next main menu visit)", key) end
        return nil
    end
    local okF, c = pcall(state.playFx, tpl, at, scale, attach)
    return okF and c or nil
end
-- whether a spot is on the helicopter (its body or its main rotor's disc), with c its middle
local function heliBox(pt, c, margin)
    local yaw = math.rad(rig.yaw or 0)
    local dx, dy, dz = pt.X - c.X, pt.Y - c.Y, pt.Z - c.Z
    local lx, ly = dx * math.cos(yaw) + dy * math.sin(yaw), -dx * math.sin(yaw) + dy * math.cos(yaw)
    local m = margin or CFG.HELI_HIT_MARGIN or 150
    local body = lx > -950 - m and lx < 450 + m and math.abs(ly) < 250 + m and dz > -m and dz < 500 + m
    local rx, ry = lx + 105, ly
    local disc = dz > 350 - m and dz < 550 + m and rx * rx + ry * ry < (550 + m) ^ 2
    return body or disc
end
local heliDamage
local function heliHit(e, powerOf)
    if not (rig.hp and rig.hp > 0 and e.mine and made and valid(made)) then return end
    local okC, c = pcall(function() return made:K2_GetActorLocation() end)
    if not okC then return end
    if not heliBox(e.at, c) then return end
    heliDamage((powerOf and powerOf(e.n) or 1) * (CFG.HELI_DAMAGE or 1.0), e.by, e.n, e.at, c)
end
-- damage to it from anything: a shot, a thrown car, a beam
heliDamage = function(dmg, by, what, at, c)
    if not (rig.hp and rig.hp > 0) then return end
    local e = { n = what, at = at, by = by }
    rig.hp = rig.hp - dmg
    rig.hits = (rig.hits or 0) + 1
    if rig.hits <= 8 or rig.hp <= 0 then log("model: helicopter hit by %s (-%.1f, %.0f of %.0f left)", e.n, dmg, math.max(0, rig.hp), rig.hpMax) end
    if rig.hits % 3 == 1 then hfx("hit", e.at, 0.4) end
    if clk() >= (rig.hitSndAt or 0) then rig.hitSndAt = clk() + 0.3; hsnd("hit", e.at, 0.8) end
    if rig.hp < rig.hpMax / 2 and not rig.smoke then
        rig.smoke = hfx("smoke", nil, 1.0, made:K2_GetRootComponent()) or true
        log("model: helicopter smoking")
    end
    if rig.hp <= 0 then
        rig.down = { at = clk(), vz = 0, spin = 0, by = e.by }
        gunnersOff(true)
        if state.heliFreeDrop then pcall(state.heliFreeDrop) end
        hsnd("die", c, 1.0)
        hfx(CFG.HELI_BIG_FIRE and "boom" or "hit", { X = c.X, Y = c.Y, Z = c.Z + 250 }, CFG.HELI_BIG_FIRE and 1.3 or 1.4)   -- (build 380: the truck blast read as solid blocks of fire; the grenade burst unless CFG.HELI_BIG_FIRE)
        pcall(state.playSound, HFX.sound, c, 1.0)
        log("model: helicopter shot down")
    end
end

------------------------------------------------------------------------------------------
-- Build 328: THE HELICOPTER AS AN ENEMY. It comes in from far off, circles the nearest
-- player 26 m out and 12 m up with its nose on them, fires bursts from its gun and now and
-- then a homing missile (the jets' own). It can be shot down (as before), a car thrown with
-- PK that hits it knocks it out of the sky, and beams (the Zap, the saucer's ray) burn it.
-- Combat page: "Helicopter gunship" - off, at wanted level 3 and up, or always (test); one at
-- a time, the next a minute after the last one's wreck is gone. At wanted level 3 it leaves
-- when the wanted level drops.
------------------------------------------------------------------------------------------
-- its paint: the engine's plain material tinted per part, the design's colours (sRGB)
local HCOL = { body = { 0.30, 0.33, 0.20 }, glass = { 0.30, 0.42, 0.48 }, dark = { 0.07, 0.07, 0.07 }, metal = { 0.42, 0.42, 0.44 },
    markings = { 0.92, 0.92, 0.88 }, canvas = { 0.46, 0.36, 0.22 }, rotor = { 0.10, 0.10, 0.10 }, tail_rotor = { 0.10, 0.10, 0.10 } }
-- (build 334: the paint never took - the dragon logged "0 paints", the helicopter stayed
-- grey. The material library's way of making a tinted copy gives nothing in this game; the
-- way that works, as the mind chain's shapes do, is a part's own: so one hidden cube, the
-- "paint pot", makes each colour on itself and it's put on the model's parts from there)
local pot, potLogged = nil, false
-- glow (optional, 0..1): a lit paint (the dragon's eyes) - the colour is pushed past full, which
-- this plain material shows as brighter; there's no light of its own in it
-- (build 369: a paint is made once per colour and kept: each one sits on a hidden "keeper"
-- cube so the engine never frees it while a part still shows it. The 04:18 crash came the
-- moment a Duster started drawing after two Dusters' paints had been made and thrown away)
local kept = {}
local function keep(mid)
    pcall(function()
        local cube = StaticFindObject("/Engine/BasicShapes/Cube.Cube")
        local k = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), { X = 0, Y = 0, Z = -200500 }, { Pitch = 0, Yaw = 0, Roll = 0 })
        k.StaticMeshComponent:SetMobility(2)
        if valid(cube) then k.StaticMeshComponent:SetStaticMesh(cube) end
        k.StaticMeshComponent:SetCollisionEnabled(0)
        k.StaticMeshComponent:SetMaterial(0, mid)
        k:SetActorHiddenInGame(true)
    end)
end
state.paintKeep = keep
local paintMatRaw
function state.paintMat(c, glow)
    if type(c) ~= "table" then return nil end
    local key = string.format("%.3f,%.3f,%.3f|%s|%s|%s", c[1] or 0, c[2] or 0, c[3] or 0, tostring(glow), (state.paintBase and not glow) and tostring(OK.keyOf(state.paintBase)) or "-",
        table.concat(state.paintColourParams or {}, ","))
    if valid(kept[key]) then return kept[key] end
    local mid = paintMatRaw(c, glow)
    if valid(mid) then kept[key] = mid; keep(mid) end
    return mid
end
paintMatRaw = function(c, glow)
    local mid = nil
    local okAll, errAll = pcall(function()
        local SHAPE = "/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"
        local base = StaticFindObject(SHAPE)
        if not valid(base) then pcall(function() base = LoadAsset(SHAPE) end); base = StaticFindObject(SHAPE) end
        if not valid(pot) then
            local cube = StaticFindObject("/Engine/BasicShapes/Cube.Cube")
            if not valid(cube) then pcall(function() LoadAsset("/Engine/BasicShapes/Cube.Cube") end); cube = StaticFindObject("/Engine/BasicShapes/Cube.Cube") end
            pot = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), { X = 0, Y = 0, Z = -200000 }, { Pitch = 0, Yaw = 0, Roll = 0 })
            pot.StaticMeshComponent:SetMobility(2)
            if valid(cube) then pot.StaticMeshComponent:SetStaticMesh(cube) end
            pot.StaticMeshComponent:SetCollisionEnabled(0)
            pot:SetActorHiddenInGame(true)
        end
        local smc = pot.StaticMeshComponent
        if not valid(base) then pcall(function() base = smc:GetMaterial(0) end) end
        -- (build 364: the Test page's vehicle paint - one of the game's own vehicle materials)
        local game = state.paintBase and valid(state.paintBase) and not glow
        if game then base = state.paintBase end
        -- (build 337: 335 logged "couldn't be made" - each way is tried now and the first
        -- time each step is written down, so the log says which one works)
        local tries = {
            { "part's own, 3 values", function() return smc:CreateDynamicMaterialInstance(0, base, FName("None")) end },
            { "part's own, 2 values", function() return smc:CreateDynamicMaterialInstance(0, base) end },
            { "material library", function() return StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary"):CreateDynamicMaterialInstance(OK.getWorld(), base, FName("None")) end },
            { "part's own, then read back", function() smc:CreateDynamicMaterialInstance(0, base, FName("None")); return smc:GetMaterial(0) end },
        }
        local said = {}
        for _, t in ipairs(tries) do
            local ok, r = pcall(t[2])
            said[#said + 1] = t[1] .. ": " .. (ok and (valid(r) and ((OK.nameOf(r:GetClass()) or "?"):match("[^%.]+$") or "made") or "nothing") or ("error " .. tostring(r):sub(1, 80)))
            if ok and valid(r) and (OK.nameOf(r:GetClass()) or ""):find("Dynamic", 1, true) then mid = r; break end
        end
        if not potLogged then
            log("model: paint pot: base %s, cube %s; %s", valid(base) and (OK.shortName(base) or "?") or "missing",
                valid(smc.StaticMesh) and "on" or "missing", table.concat(said, " | "))
        end
        local k = 1 + (tonumber(glow) or 0) * (CFG.PAINT_GLOW or 4)
        if valid(mid) then
            local col = { R = (c[1] or 0) ^ 2.2 * k, G = (c[2] or 0) ^ 2.2 * k, B = (c[3] or 0) ^ 2.2 * k, A = 1 }
            if game then
                for _, n in ipairs(state.paintColourParams or {}) do pcall(function() mid:SetVectorParameterValue(FName(n), col) end) end
            else
                mid:SetVectorParameterValue(FName("Color"), col)
            end
        end
    end)
    if not potLogged then potLogged = true; log("model: paint %s%s", valid(mid) and "made (the paint pot works)" or "couldn't be made: parts stay plain", okAll and "" or (" (" .. tostring(errAll) .. ")")) end
    return valid(mid) and mid or nil
end
OK.onWorldChange(function() pot = nil; kept = {} end)
local heliMats = {}
local function heliPaint(part)
    if CFG.HELI_PAINT == false then return nil end
    if state.heliFitted and state.pictureMat then
        if valid(heliMats.picture) then return heliMats.picture end
        local pic = state.pictureMat("helicopter", state.dusterFitted)
        if pic then heliMats.picture = pic; return pic end
        state.heliFitted = nil
    end
    local c = HCOL[part] or (part == "surface" and HCOL.body) or nil
    if not c then return nil end
    if valid(heliMats[part]) then return heliMats[part] end
    heliMats[part] = state.paintMat(c)
    return heliMats[part]
end
OK.onWorldChange(function() heliMats = {} end)
state.paintReset = function() heliMats = {} end
-- (build 365) a copy of one of the game's materials, the base of a picture paint: made in the
-- paint pot the same way as the colour paints (the only way that works in this game)
function state.materialCopy(base)
    if not valid(base) then return nil end
    local keepB, keepC = state.paintBase, state.paintColourParams
    state.paintBase, state.paintColourParams = base, {}
    local ok, mid = pcall(paintMatRaw, { 1, 1, 1 })
    state.paintBase, state.paintColourParams = keepB, keepC
    if ok and valid(mid) then keep(mid) end
    return ok and mid or nil
end
local HGUN = "/Game/Blueprints/Projectiles/BP_ProjectileBullet_ArmquistMachineGun.BP_ProjectileBullet_ArmquistMachineGun_C"
local HMIS = "/Game/Blueprints/Projectiles/BP_Projectile_HomingMissile.BP_Projectile_HomingMissile_C"
local HGUNSND = "/Game/Audio/Cues/Weapon/NPC/s_weap_armquist_machinegun_shoot_cue.s_weap_armquist_machinegun_shoot_cue"
if state.bankAdd then for _, p in ipairs({ HGUN, HMIS, HGUNSND }) do pcall(state.bankAdd, p) end end
local heliMode, heliNextAt = "Off", 0
local function heliPlayers()
    local out = {}
    for _, pc in ipairs(state.allPCs and state.allPCs() or {}) do
        local p = valid(pc) and OK.getPawn(pc) or nil
        local okL, l = pcall(function() return p:K2_GetActorLocation() end)
        if valid(p) and okL and l then out[#out + 1] = { pc = pc, pawn = p, l = l } end
    end
    return out
end
local function wantedLv()
    local lv = 0
    pcall(function() lv = FindFirstOf("GameStateBase"):GetAlertSystemManager():GetCurrentResponseLevelIndex() end)
    return tonumber(lv) or 0
end
local function cls(p) local o = StaticFindObject(p); if not valid(o) then pcall(function() LoadAsset(p) end); o = StaticFindObject(p) end; return valid(o) and o or nil end
-- where it wants to be this frame, which way its nose points; its guns
-- (build 339) THE TROOP DROP: once per helicopter, a while into the fight, it hovers 15 m up
-- near its target and lets CFG.HELI_DROP_COUNT (3) of the game's soldiers down on cables, one
-- after another, then goes back to fighting. They're the trainer's spawned people, so the
-- clean-up when every player is down takes them too. CFG.HELI_DROP = false: no drop.
local function groundUnder(x, y, z)
    local gz = nil
    pcall(function()
        local hit = {}
        local ks = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        local ok = ks:LineTraceSingle(OK.getWorld(), { X = x, Y = y, Z = z }, { X = x, Y = y, Z = z - 50000 }, 0, false, { made, rig.rotor, rig.tail }, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        local hp = ok and (hit.ImpactPoint or hit.Location)
        if hp and type(hp.Z) == "number" then gz = hp.Z end
    end)
    return gz
end
local function cableTo(top, bottom, a)
    if not valid(a) then
        pcall(function()
            a = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), top, { Pitch = 0, Yaw = 0, Roll = 0 })
            local c = a.StaticMeshComponent
            c:SetMobility(2)
            c:SetStaticMesh(cls("/Engine/BasicShapes/Cylinder.Cylinder"))
            c:SetCollisionEnabled(0)
            local m = state.paintMat and state.paintMat({ 0.08, 0.08, 0.08 })
            if m then c:SetMaterial(0, m) end
        end)
    end
    if valid(a) then
        local len = math.max(10, top.Z - bottom.Z)
        pcall(function()
            a:K2_SetActorLocationAndRotation({ X = top.X, Y = top.Y, Z = top.Z - len / 2 }, { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true)
            a:SetActorScale3D({ X = 0.05, Y = 0.05, Z = len / 100 })
        end)
    end
    return a
end
local function dropStep(cur, dt, now, T)
    local D = rig.drop
    if not D then
        if rig.dropped or CFG.HELI_DROP == false or not state.spawnNpcAtQueued then return nil end
        rig.fightFrom = rig.fightFrom or now
        if now - rig.fightFrom < (CFG.HELI_DROP_AFTER or 15) then return nil end
        -- a spot 15 m from the target, on its side of him
        local a = math.atan(cur.Y - T.Y, cur.X - T.X)
        local px, py = T.X + math.cos(a) * (CFG.HELI_DROP_OUT or 1500), T.Y + math.sin(a) * (CFG.HELI_DROP_OUT or 1500)
        local gz = groundUnder(px, py, T.Z + 3000)
        if not gz then rig.dropped = true; return nil end
        rig.drop = { x = px, y = py, gz = gz, t0 = now, n = 0, men = {}, cables = {} }
        rig.dropped = true
        log("model: helicopter coming down to drop soldiers")
        return nil
    end
    local hover = { X = D.x, Y = D.y, Z = D.gz + (CFG.HELI_DROP_HEIGHT or 1100) }
    local face = math.deg(math.atan(T.Y - cur.Y, T.X - cur.X))
    local dist = math.sqrt((cur.X - hover.X) ^ 2 + (cur.Y - hover.Y) ^ 2 + (cur.Z - hover.Z) ^ 2)
    if now - D.t0 > 40 then state.heliFreeDrop(); return nil end   -- (never got there: back to the fight)
    if dist > 300 and not D.at then return hover, face end
    D.at = D.at or now
    -- one man every CFG.HELI_DROP_EVERY (1.5 s): made 6 m up on the cable, let down in 1.2 s
    local N = CFG.HELI_DROP_COUNT or 3
    if D.n < N and now >= (D.nextAt or 0) then
        D.n = D.n + 1
        D.nextAt = now + (CFG.HELI_DROP_EVERY or 1.5)
        local k = D.n
        local side = (k - (N + 1) / 2) * 120
        local y = math.rad(rig.yaw or 0)
        -- (build 349, Keaton: "rope soldiers hang too low". They were made 7 m off the ground,
        -- far under the helicopter; now each starts just under its door and slides the whole
        -- rope down at CFG.HELI_ROPE_SPEED, 4 m/s)
        local top = math.max(D.gz + 400, cur.Z - (CFG.HELI_ROPE_TOP or 260))
        local at = { X = cur.X - math.sin(y) * side, Y = cur.Y + math.cos(y) * side, Z = top }
        state.spawnNpcAtQueued(CFG.HELI_DROP_SOLDIER or "BP_Character_Enemy_Soldier_Sergeant", at, face, function(a)
            if valid(a) then D.men[#D.men + 1] = { a = a, t0 = os.clock(), x = at.X, y = at.Y, top = top } end
        end)
    end
    -- the men slide down their cables
    for i, m in ipairs(D.men) do
        local len = math.max(100, (m.top or D.gz + 700) - (D.gz + 100))
        local f = math.min(1, (os.clock() - m.t0) / math.max(1.2, len / (CFG.HELI_ROPE_SPEED or 400)))
        if valid(m.a) and f >= 1 and not m.free then m.free = true; pcall(state.heliFreeMan, m) end
        if valid(m.a) and f < 1 then
            local z = (m.top or D.gz + 700) - len * f
            pcall(function() m.a:K2_SetActorLocation({ X = m.x, Y = m.y, Z = z }, false, {}, true) end)
            D.cables[i] = cableTo({ X = m.x, Y = m.y, Z = cur.Z - 150 }, { X = m.x, Y = m.y, Z = z + 90 }, D.cables[i])
        elseif valid(D.cables[i]) then
            pcall(function() D.cables[i]:K2_DestroyActor() end); D.cables[i] = false
        end
    end
    if D.n >= N and now >= (D.nextAt or 0) + 1.5 then
        for _, c in pairs(D.cables) do if valid(c) then pcall(function() c:K2_DestroyActor() end) end end
        log("model: helicopter dropped %d soldier(s), back to the fight", #D.men)
        rig.drop = nil
        return nil
    end
    return hover, face
end

-- (build 386, Keaton: "helicopter spawns marines that stand in sky". A man made in the air
-- and slid down his rope was left in whatever state the slide left him; if the drop was cut
-- short - the helicopter shot down or taken with PK - he stayed on air for good. At the
-- rope's end, or when the drop stops, each is set falling with his movement running)
function state.heliFreeMan(m)
    local a = m and m.a
    if not valid(a) then return end
    pcall(function() a.CharacterMovement.GravityScale = 1.0 end)
    pcall(function() a.CharacterMovement.bRunPhysicsWithNoController = true end)
    pcall(function() a:SetActorEnableCollision(true) end)
    pcall(function() a.CharacterMovement:SetMovementMode(3, 0) end)
end
function state.heliFreeDrop()
    local D = rig and rig.drop
    if not D then return end
    for _, m in ipairs(D.men or {}) do if not m.free then m.free = true; pcall(state.heliFreeMan, m) end end
    for _, c in pairs(D.cables or {}) do if valid(c) then pcall(function() c:K2_DestroyActor() end) end end
    rig.drop = nil
end
local function enemyStep(cur, dt, now)
    if rig.leaving then
        local a = rig.leaveYaw or 0
        if now - rig.leaving > (CFG.HELI_LEAVE_SECONDS or 15) then rig.gone = true end
        return { X = cur.X + math.cos(a) * 4000, Y = cur.Y + math.sin(a) * 4000, Z = cur.Z + 1500 }, math.deg(a)
    end
    local ps = heliPlayers()
    if #ps == 0 then return nil end
    if not (rig.tgt and valid(rig.tgt.pawn)) or now >= (rig.tgtAt or 0) then
        local best, bd = nil, nil
        for _, p in ipairs(ps) do local d = (p.l.X - cur.X) ^ 2 + (p.l.Y - cur.Y) ^ 2; if not bd or d < bd then best, bd = p, d end end
        if best and (not rig.tgt or OK.keyOf(best.pawn) ~= OK.keyOf(rig.tgt.pawn)) then log("model: helicopter goes after P%d", (function() for i, p in ipairs(ps) do if p == best then return i end end return 0 end)()) end
        rig.tgt, rig.tgtAt = best, now + 6
    end
    local T = nil
    pcall(function() T = rig.tgt.pawn:K2_GetActorLocation() end)
    if not T then return nil end
    -- (build 338: it circles a spot that follows the target slowly - 700 cm/s across, 120 cm/s
    -- up - so a player jetpacking up to it can reach it; it went up as fast as he did)
    local A = rig.anchor or { X = T.X, Y = T.Y, Z = T.Z }
    do
        local ax, ay = T.X - A.X, T.Y - A.Y
        local ad = math.sqrt(ax * ax + ay * ay)
        local mv = (CFG.HELI_FOLLOW or 700) * dt
        if ad > mv then A.X, A.Y = A.X + ax / ad * mv, A.Y + ay / ad * mv else A.X, A.Y = T.X, T.Y end
        if T.Z > A.Z then A.Z = math.min(T.Z, A.Z + (CFG.HELI_FOLLOW_UP or 120) * dt) else A.Z = math.max(T.Z, A.Z - 800 * dt) end
    end
    rig.anchor = A
    local aim = T
    T = A
    do
        local okD, hw, hf = pcall(dropStep, cur, dt, now, aim)
        if okD and hw then return hw, hf end
    end
    local R, H = CFG.HELI_ENEMY_RANGE or 2600, CFG.HELI_ENEMY_HEIGHT or 1200
    rig.ang = rig.ang or math.atan(cur.Y - T.Y, cur.X - T.X)
    if now >= (rig.dirAt or 0) then rig.dirAt = now + 8 + math.random() * 8; rig.dir = (math.random() < 0.5) and -1 or 1 end
    rig.ang = rig.ang + dt * (CFG.HELI_ENEMY_CIRCLE or 350) / R * (rig.dir or 1)
    local want = { X = T.X + math.cos(rig.ang) * R, Y = T.Y + math.sin(rig.ang) * R, Z = T.Z + H }
    T = aim   -- (it still faces and shoots at where he really is)
    local dx, dy, dz = T.X - cur.X, T.Y - cur.Y, T.Z - cur.Z
    local d = math.sqrt(dx * dx + dy * dy)
    local face = math.deg(math.atan(dy, dx))
    -- the gun: a burst every few seconds once it's close and its nose is on them
    local off = math.abs(((face - (rig.yaw or face) + 540) % 360) - 180)
    if d < (CFG.HELI_GUN_RANGE or 6000) and off < 25 then
        if now >= (rig.burstAt or 0) then rig.burstAt = now + (CFG.HELI_BURST_EVERY or 3.5); rig.burstTo = now + (CFG.HELI_BURST or 1.2); rig.bursts = (rig.bursts or 0) + 1
            if rig.bursts <= 3 then local hr = "?"; pcall(function() hr = string.format("%.2f", OK.healthRatio(rig.tgt.pawn)) end); rig.hrBefore = hr; log("model: helicopter fires a burst (target's health %s)", hr) end
        end
        local y = math.rad(rig.yaw or face)
        local nose = { X = cur.X + math.cos(y) * 520, Y = cur.Y + math.sin(y) * 520, Z = cur.Z + 60 }
        if now < (rig.burstTo or 0) and now >= (rig.fireAt or 0) and state.fireProjectile then
            rig.fireAt = now + (CFG.HELI_FIRE_EVERY or 0.09)
            local g = cls(HGUN)
            local sp = CFG.HELI_SPREAD or 300
            if g then
                -- (THE CRASH, build 328: the helicopter - a stand, not a person - was given to its
                -- shells as their shooter; when one hit, the game read it as a person and crashed.
                -- They have no shooter now, and the hits on the player are the mod's own)
                local okF, pr = pcall(state.fireProjectile, g, nose, { X = T.X + (math.random() - 0.5) * sp, Y = T.Y + (math.random() - 0.5) * sp, Z = T.Z + (math.random() - 0.5) * 120 }, nil, CFG.HELI_BULLET_SPEED or 30000, 0, { ignore = made })
                if okF and pr then pcall(function() pr:K2_GetRootComponent():IgnoreActorWhenMoving(made, true) end) end
                -- (build 345: only with a clear line from the nose to them - Keaton was dying on
                -- roofs and behind walls with nothing reaching him)
                if math.random() < (CFG.HELI_HIT_CHANCE or 0.3) and state.gameDamage and CFG.HELI_OWN_HITS ~= false
                    and (not state.clearShot or state.clearShot(nose, rig.tgt.pawn, { made, rig.rotor, rig.tail })) then
                    pcall(state.gameDamage, rig.tgt.pawn, CFG.HELI_GUN_DAMAGE or 2, nil)
                end
            end
            if now >= (rig.gunSndAt or 0) then rig.gunSndAt = now + 0.35; if state.enemySound then pcall(state.enemySound, HGUNSND, nose, 0.9) end end
        end
        -- a missile now and then, homing on them as the jets' do
        if now >= (rig.misAt or 0) and state.fireProjectile then
            rig.misAt = now + (CFG.HELI_MISSILE_EVERY or 10)
            local m = cls(HMIS)
            rig.misN = (rig.misN or 0) + 1
            -- (build 343: every third, a salvo of three of Robo-Prez's SAMs instead)
            local salvo = 0
            -- (build 352: against a player in a saucer - a fast, high target - every other one)
            local vsUFO = (OK.nameOf(rig.tgt.pawn) or ""):find("UFO", 1, true) ~= nil
            if d > 800 and rig.misN % (vsUFO and 2 or 3) == 0 and state.bossShot then
                local y = math.rad(rig.yaw or 0)
                for s = -1, 1 do
                    local from = { X = nose.X - math.sin(y) * s * 150, Y = nose.Y + math.cos(y) * s * 150, Z = nose.Z - 120 }
                    if state.bossShot("sam", from, { X = T.X + s * 200, Y = T.Y, Z = T.Z + 60 }, CFG.HELI_MISSILE_SPEED or 4000, { homingTarget = rig.tgt.pawn, ignore = made }) then salvo = salvo + 1 end
                end
                if salvo > 0 then log("model: helicopter SAM salvo (%d)", salvo) end
            end
            if m and d > 800 and salvo == 0 then
                local okM, pr = pcall(state.fireProjectile, m, { X = nose.X, Y = nose.Y, Z = nose.Z - 120 }, { X = T.X, Y = T.Y, Z = T.Z + 60 }, nil, CFG.HELI_MISSILE_SPEED or 4000, 0, { homingTarget = rig.tgt.pawn, ignore = made })
                if okM and pr then pcall(function() pr:K2_GetRootComponent():IgnoreActorWhenMoving(made, true) end) end
                if okM and pr and state.missileWarn then pcall(state.missileWarn, pr) end
                if state.toast and CFG.JET_MISSILE_TOAST == true then pcall(state.toast, "Incoming missile!", 1.2) end
                log("model: helicopter missile away")
            end
        end
    end
    if rig.bursts and rig.bursts <= 3 and rig.hrBefore and now >= (rig.burstTo or 0) + 0.5 and not rig["told" .. rig.bursts] then
        rig["told" .. rig.bursts] = true
        local hr = "?"; pcall(function() hr = string.format("%.2f", OK.healthRatio(rig.tgt.pawn)) end)
        log("model: after the burst the target's health is %s (was %s)", hr, rig.hrBefore)
    end
    -- (build 354: with door gunners it turns its open side to them between the nose gun's
    -- bursts, so the soldiers can shoot; 1.5 s before a burst it turns nose-on again)
    local gs = rig.gunners
    if gs and #gs > 0 and CFG.HELI_SIDE_ON ~= false then
        local g = nil
        for _, x in ipairs(gs) do if valid(x.a) and not (state.deadChar and state.deadChar(x.a)) then g = x break end end
        if g then
            if now >= (rig.gunAimAt or 0) then
                rig.gunAimAt = now + 1
                for _, x in ipairs(gs) do if valid(x.a) then pcall(function() x.a:SetCurrentTarget(rig.tgt.pawn) end) end end
            end
            if now < (rig.burstAt or 0) - 1.5 then return want, face - (g.s.yaw or 90) end
        end
    end
    return want, face
end
-- what else can bring it down: a thrown car (or anything thrown with PK) hitting it, beams
local beamMemo = {}
OK.addTickJob("heliThreats", 0.1, function()
    if not (made and valid(made) and rig.enemy and rig.hp and rig.hp > 0 and not rig.down) then return end
    if state.enemyPaused and state.enemyPaused() then return end
    local okC, c = pcall(function() return made:K2_GetActorLocation() end)
    if not okC then return end
    local p1 = OK.getPawn(OK.player1Controller())
    -- cars flying fast (thrown) that reach it
    for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
        local okL, l = pcall(function() return v:K2_GetActorLocation() end)
        if okL and l and math.abs(l.X - c.X) + math.abs(l.Y - c.Y) + math.abs(l.Z - c.Z) < 2500 and heliBox(l, c, 250) then
            local sp = 0
            pcall(function() local u = v:GetVelocity(); sp = math.sqrt(u.X * u.X + u.Y * u.Y + u.Z * u.Z) end)
            if sp > (CFG.HELI_CAR_SPEED or 700) or l.Z > c.Z - 100 then
                log("model: helicopter hit by a thrown car (%.0f m/s)", sp / 100)
                heliDamage(CFG.HELI_CAR_DAMAGE or 1000, p1, "a thrown car", l, c)
                pcall(function() v:GetRootComponent():SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = -500 }, true, FName("None")) end)
                return
            end
        end
    end
    -- anything held with PK pushed into it (a car hard, anything else a little)
    for _, p in ipairs(heliPlayers()) do
        local okH, h = pcall(state.pkHeldOf or function() return nil end, p.pawn)
        if okH and valid(h) then
            local okL, l = pcall(function() return h:K2_GetActorLocation() end)
            if okL and l and heliBox(l, c, 200) and os.clock() >= (rig.pkHitAt or 0) then
                rig.pkHitAt = os.clock() + 0.5
                local nm = (OK.shortName(h) or ""):lower()
                local car = nm:find("vehicle", 1, true) or nm:find("car", 1, true) or nm:find("truck", 1, true)
                log("model: helicopter rammed with %s held in PK", OK.shortName(h) or "?")
                heliDamage(car and (CFG.HELI_CAR_DAMAGE or 1000) or (CFG.HELI_PK_DAMAGE or 25), p.pawn, "PK", l, c)
            end
        end
    end
    -- beams, five times a second: a player's beam pointing through it burns it
    -- (build 345: OFF. Four crashes - 04:38, 04:40, 05:31, 05:49 - all in the same spot, Lua
    -- calling into a game object: this scan walked every projectile in the world five times a
    -- second and called on ones the game was recycling. CFG.HELI_BEAM_SCAN = true brings it back)
    if CFG.HELI_BEAM_SCAN ~= true then
        -- (the safe way instead: no walk through the world's projectiles. A player holding the
        -- trigger with a beam gun in hand, aiming through it from within reach, burns it. Only
        -- the player's own weapon, camera and buttons are read)
        rig.beamTick = (rig.beamTick or 0) + 1
        if rig.beamTick % 2 ~= 0 then return end
        for _, p in ipairs(heliPlayers()) do
            pcall(function()
                if not (OK.kbDown(p.pc, "Gamepad_RightTrigger") or OK.kbDown(p.pc, "LeftMouseButton")) then return end
                local w = nil
                -- (build 383: the equipment manager has no GetCurrentWeapon here - the call failed
                -- quietly and no player gun ever hurt a vehicle. The wheel's way: the current list)
                pcall(function()
                    local eq = p.pawn.m_pEquipmentManagerComponent
                    pcall(function() w = eq:GetCurrentWeapon() end)
                    if not valid(w) then w = OK.arrayToList(eq:GetCurrentWeapons())[1] end
                end)
                local wn = valid(w) and (OK.nameOf(w) or "") or ""
                if not (wn:find("Zap", 1, true) or wn:find("Beam", 1, true) or wn:find("Disintegrat", 1, true)) then return end
                local cm = p.pc.PlayerCameraManager
                local b = cm:GetCameraLocation()
                local r = cm:GetCameraRotation()
                local cp, sp = math.cos(math.rad(r.Pitch)), math.sin(math.rad(r.Pitch))
                local f = { X = cp * math.cos(math.rad(r.Yaw)), Y = cp * math.sin(math.rad(r.Yaw)), Z = sp }
                local wx, wy, wz = c.X - b.X, c.Y - b.Y, c.Z + 250 - b.Z
                local t = wx * f.X + wy * f.Y + wz * f.Z
                local px, py, pz = wx - f.X * t, wy - f.Y * t, wz - f.Z * t
                local perp = math.sqrt(px * px + py * py + pz * pz)
                if t > 0 and t < (CFG.HELI_BEAM_REACH or 9000) and perp < (CFG.HELI_BEAM_WIDTH or 600) then
                    if not rig.beamSeen then rig.beamSeen = true; log("model: helicopter burned by a player's beam gun (%s)", OK.shortName(w) or "?") end
                    heliDamage((CFG.HELI_BEAM_DPS or 30) * 0.2, p.pawn, OK.shortName(w) or "beam", { X = b.X + f.X * t, Y = b.Y + f.Y * t, Z = b.Z + f.Z * t }, c)
                end
            end)
        end
        return
    end
    rig.beamTick = (rig.beamTick or 0) + 1
    if rig.beamTick % 2 ~= 0 then return end
    local isP = {}
    for _, p in ipairs(heliPlayers()) do isP[OK.keyOf(p.pawn)] = p.pawn end
    pcall(function()
        local arr = {}
        OK.getStatics():GetAllActorsOfClass(OK.getWorld(), StaticFindObject("/Script/BFGCore.BFGProjectile"), arr)
        for _, a in ipairs(arr) do
            local v = a
            if type(a) == "userdata" and not valid(a) then pcall(function() v = a:get() end) end
            local okH, hid = pcall(function() return v.bHidden end)
            if not (okH and hid == true) and valid(v) then
                local k = OK.keyOf(v)
                local beam = beamMemo[k]
                if beam == nil then beam = (OK.nameOf(v) or ""):find("Beam") ~= nil; beamMemo[k] = beam end
                if beam then
                    local okI, inst = pcall(function() return v:GetInstigator() end)
                    if okI and valid(inst) and isP[OK.keyOf(inst)] then
                        local b = v:K2_GetActorLocation()
                        local f = v:GetActorForwardVector()
                        local wx, wy, wz = c.X - b.X, c.Y - b.Y, c.Z + 250 - b.Z
                        local t = wx * f.X + wy * f.Y + wz * f.Z
                        local px, py, pz = wx - f.X * t, wy - f.Y * t, wz - f.Z * t
                        local perp = math.sqrt(px * px + py * py + pz * pz)
                        if not rig.beamSeen then rig.beamSeen = true; log("model: a player's beam seen (%s): %.0f m along it, %.0f m off it", OK.shortName(v) or "?", t / 100, perp / 100) end
                        if t > 0 and t < (CFG.HELI_BEAM_REACH or 9000) and perp < (CFG.HELI_BEAM_WIDTH or 600) then
                            heliDamage((CFG.HELI_BEAM_DPS or 30) * 0.2, inst, OK.shortName(v) or "beam", { X = b.X + f.X * t, Y = b.Y + f.Y * t, Z = b.Z + f.Z * t }, c)
                        end
                    end
                end
            end
        end
    end)
end)
OK.onWorldChange(function() beamMemo = {} end)

OK.addTickJob("heliFly", 0.02, function()
    if not (made and valid(made)) or not rig.t0 then return end
    local now = clk()
    -- (paused: it hangs where it is, rotors still and quiet)
    if state.enemyPaused and state.enemyPaused() then rig.last = now; return end
    local dt = math.min(0.1, now - (rig.last or now))
    rig.last = now
    if rig.pk and not rig.down then if rig.drop then pcall(state.heliFreeDrop) end return end   -- (build 366: held or thrown with PK)
    local age = now - rig.t0
    local rpm = math.min(1, age / 3)
    if rig.down then
        -- shot down: rotors wind down, it falls spinning until it hits the ground
        local d = rig.down
        rpm = math.max(0, 1 - (now - d.at) / 4)
        if valid(rig.rotor) then pcall(function() rig.rotor:K2_AddActorLocalRotation({ Pitch = 0, Yaw = 1400 * rpm * dt, Roll = 0 }, false, {}, true) end) end
        if d.landed then
            if now - d.landed > (CFG.HELI_WRECK_SECONDS or 45) then
                log("model: helicopter wreck taken away")
                heliNextAt = clk() + (CFG.HELI_RESPAWN or 60)
                state.shotWatch.heli = nil
                state.modelRelease(made)
                for _, a in ipairs({ rig.rotor, rig.tail }) do state.modelRelease(a) end
                made, shape = nil, nil
                unblock()
                rig = { fly = false }
            end
            return
        end
        local okC, c = pcall(function() return made:K2_GetActorLocation() end)
        if not okC then return end
        d.vz = d.vz - 980 * dt
        d.spin = math.min(220, d.spin + 160 * dt)
        rig.yaw = (rig.yaw or 0) + d.spin * dt
        local nxt = { X = c.X, Y = c.Y, Z = c.Z + d.vz * dt }
        -- the ground under it
        if not d.groundZ or now >= (d.traceAt or 0) then
            d.traceAt = now + 0.1
            pcall(function()
                local hit = {}
                local ks = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
                local ok = ks:LineTraceSingle(OK.getWorld(), { X = c.X, Y = c.Y, Z = c.Z - 50 }, { X = c.X, Y = c.Y, Z = c.Z - 50000 }, 0, false, { made, rig.rotor, rig.tail }, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
                local hp = ok and (hit.ImpactPoint or hit.Location)
                if hp and type(hp.Z) == "number" then d.groundZ = hp.Z end
            end)
        end
        if d.groundZ and nxt.Z <= d.groundZ then
            nxt.Z = d.groundZ
            d.landed = now
            hfx(CFG.HELI_BIG_FIRE and "boom" or "hit", { X = nxt.X, Y = nxt.Y, Z = nxt.Z + 150 }, CFG.HELI_BIG_FIRE and 1.6 or 1.6)
            pcall(state.playSound, HFX.sound, nxt, 1.0)
            hfx("fire", nil, CFG.HELI_BIG_FIRE and 1.2 or 0.6, made:K2_GetRootComponent())
            -- (the people and things where it comes down get the blast, as a smashed building does)
            if state.smashAround then pcall(state.smashAround, valid(d.by) and d.by or OK.getPawn(OK.player1Controller()), nxt, 1.0) end
            log("model: helicopter crashed")
            rig.block = state.wreckBlock(nxt, rig.yaw, CFG.HELI_WRECK_LENGTH or 1000, 320, 300)
        end
        pcall(function() made:K2_SetActorLocationAndRotation(nxt, { Pitch = -10, Yaw = rig.yaw or 0, Roll = d.landed and 18 or 25 }, false, {}, true) end)
        return
    end
    if valid(rig.rotor) then pcall(function() rig.rotor:K2_AddActorLocalRotation({ Pitch = 0, Yaw = 1400 * rpm * dt, Roll = 0 }, false, {}, true) end) end
    -- (its sound: an engine hum riding on it, and the blades' beat - a low thud each pass,
    -- faster as they spin up; only played when a player is within earshot)
    if not rig.hum and state.enemyLoop then rig.hum = state.enemyLoop(HSND.hum, made, CFG.HELI_HUM_VOLUME or 0.6, 0.55) or false end
    if rpm > 0.2 and now >= (rig.beatAt or 0) then
        rig.beatAt = now + (CFG.HELI_BEAT or 0.12) / rpm
        local okC, c = pcall(function() return made:K2_GetActorLocation() end)
        local me = OK.getPawn(OK.player1Controller())
        local okP, P = pcall(function() return me:K2_GetActorLocation() end)
        if okC and okP and (c.X - P.X) ^ 2 + (c.Y - P.Y) ^ 2 < (CFG.HELI_HEAR or 12000) ^ 2 then hsnd("thump", { X = c.X, Y = c.Y, Z = c.Z + 400 }, (CFG.HELI_BEAT_VOLUME or 0.8) * rpm, 0.45) end
    end
    if valid(rig.tail) then pcall(function() rig.tail:K2_AddActorLocalRotation({ Pitch = 2600 * rpm * dt, Yaw = 0, Roll = 0 }, false, {}, true) end) end
    if rig.enemy and age >= 1 then
        if rig.gone then log("model: helicopter gone"); clear(); heliNextAt = clk() + (CFG.HELI_RESPAWN or 60); return end
        local cur = rig.pos
        if not cur then local okC, c = pcall(function() return made:K2_GetActorLocation() end); if not okC then return end; cur = { X = c.X, Y = c.Y, Z = c.Z } end
        local want, face = enemyStep(cur, dt, now)
        if not want then return end
        local mx, my, mz = want.X - cur.X, want.Y - cur.Y, want.Z - cur.Z
        local md = math.sqrt(mx * mx + my * my + mz * mz)
        local top = (CFG.HELI_SPEED or 1400) * dt
        local k = md > top and top / md or 1
        local nxt = { X = cur.X + mx * k, Y = cur.Y + my * k, Z = cur.Z + mz * k }
        -- (and it climbs at most CFG.HELI_CLIMB, 300 cm/s)
        local cz = (CFG.HELI_CLIMB or 300) * dt
        -- (build 363: a building in the way - it slides along it and climbs over it)
        if state.wallXY then
            local blocked
            nxt.X, nxt.Y, blocked = state.wallXY("helicopter", cur, nxt.X, nxt.Y, 700, nil, 0)
            if blocked then nxt.Z = cur.Z + cz end
        end
        if nxt.Z - cur.Z > cz then nxt.Z = cur.Z + cz end
        -- nose round towards the target (a turn rate, not a snap), tipped forward as it moves
        local want_y = face or rig.yaw or 0
        local dy = ((want_y - (rig.yaw or want_y) + 540) % 360) - 180
        rig.yaw = (rig.yaw or want_y) + math.max(-90 * dt, math.min(90 * dt, dy))
        rig.pos = nxt
        local fwd = (mx * math.cos(math.rad(rig.yaw)) + my * math.sin(math.rad(rig.yaw))) / math.max(1, md)
        pcall(function() made:K2_SetActorLocationAndRotation(nxt, { Pitch = -8 * fwd * math.min(1, md / 600), Yaw = rig.yaw, Roll = math.max(-15, math.min(15, dy * 0.3)) }, false, {}, true) end)
        return
    end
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
        want = { X = cur.X, Y = cur.Y, Z = rig.ground + (CFG.HELI_HEIGHT or 900) * (0.5 - 0.5 * math.cos(up * math.pi)) }
    else
        rig.ang = rig.ang or math.atan(cur.Y - P.Y, cur.X - P.X)
        -- (build 324: closer and lower, in reach of Crypto's weapons: 18 m out, 9 m up)
        local R, H = CFG.HELI_ORBIT or 1800, CFG.HELI_HEIGHT or 900
        rig.ang = rig.ang + dt * 800 / R
        want = { X = P.X + math.cos(rig.ang) * R, Y = P.Y + math.sin(rig.ang) * R, Z = P.Z + H }
    end
    local k = up < 1 and 1 or math.min(1, dt * 1.5)
    local nxt = { X = cur.X + (want.X - cur.X) * k, Y = cur.Y + (want.Y - cur.Y) * k, Z = cur.Z + (want.Z - cur.Z) * k }
    local vx, vy = nxt.X - cur.X, nxt.Y - cur.Y
    if vx * vx + vy * vy > 1 then rig.yaw = math.deg(math.atan(vy, vx)) end
    rig.pos = nxt
    local bank = up < 1 and 0 or 12
    pcall(function() made:K2_SetActorLocationAndRotation(nxt, { Pitch = up < 1 and 0 or -6, Yaw = rig.yaw or 0, Roll = bank }, false, {}, true) end)
end, function() return made == nil or not rig.t0 end)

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
    local up = 0
    -- (the enemy: far off ahead and up, coming in; turned to face the player)
    if v:find("enemy", 1, true) then
        local sa = (math.random() - 0.5) * 1.6
        local fx, fy = f.X * math.cos(sa) - f.Y * math.sin(sa), f.X * math.sin(sa) + f.Y * math.cos(sa)
        f = { X = fx, Y = fy, Z = 0 }
        ahead, up = CFG.HELI_ENEMY_FROM or 12000, CFG.HELI_ENEMY_UP or 2500
        yaw = math.atan(-f.Y, -f.X)
        rig.yaw = math.deg(yaw)
    end
    local xf = { Rotation = { X = 0, Y = 0, Z = math.sin(yaw / 2), W = math.cos(yaw / 2) },
        Translation = { X = l.X + f.X * ahead, Y = l.Y + f.Y * ahead, Z = l.Z - half + up }, Scale3D = { X = 1, Y = 1, Z = 1 } }
    log("model: making a stand for: %s", v)
    local a, c, how = newStand(me, xf)
    if not c then log("model: no stand or shape part (%s), nothing drawn", tostring(how)); return end
    made = a
    pcall(function() a:K2_SetActorLocationAndRotation(xf.Translation, { Pitch = 0, Yaw = math.deg(yaw), Roll = 0 }, false, {}, true) end)
    pcall(function() a:SetActorEnableCollision(false) end)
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
        local okH, h = false, nil
        -- (build 354: version 2 - lighter, with two soldier spots in an open cabin. Its pieces
        -- are joined paint by paint into the one body version 1 had, so it's drawn the same way;
        -- CFG.HELI_V2 = false keeps version 1)
        if CFG.HELI_V2 ~= false then
            local ok2, h2 = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_helicopter2.lua")
            -- (build 387: with the design's fitted picture, as the Duster's - overkill_matprobe.lua)
            state.heliFitted = nil
            if ok2 and type(h2) == "table" and state.fittedModel then
                local f = state.fittedModel("helicopter", h2)
                if f then h2 = f; state.heliFitted = true end
            end
            if ok2 and type(h2) == "table" and type(h2.parts) == "table" then
                local function join(into, d)
                    if not (type(d) == "table" and d.pos and d.tri) then return into end
                    into = into or { pos = {}, nor = {}, tri = {}, uv = d.uv and {} or nil, tan = d.tan and {} or nil }
                    local base = #into.pos // 3
                    for _, v in ipairs(d.pos) do into.pos[#into.pos + 1] = v end
                    for _, v in ipairs(d.nor or {}) do into.nor[#into.nor + 1] = v end
                    if into.uv then for _, v in ipairs(d.uv or {}) do into.uv[#into.uv + 1] = v end end
                    if into.tan then for _, v in ipairs(d.tan or {}) do into.tan[#into.tan + 1] = v end end
                    for _, v in ipairs(d.tri) do into.tri[#into.tri + 1] = v + base end
                    return into
                end
                local flat = { hubs = h2.hubs, soldiers = h2.soldiers, v2 = true }
                for _, piece in ipairs({ "nose", "cabin", "tail" }) do
                    for paint, d in pairs(h2.parts[piece] or {}) do
                        local nm = (paint == "white") and "markings" or paint
                        flat[nm] = join(flat[nm], d)
                    end
                end
                for _, r in ipairs({ "rotor", "tail_rotor" }) do
                    for _, d in pairs(h2.parts[r] or {}) do flat[r] = join(flat[r], d) end
                end
                okH, h = true, flat
                log("model: helicopter version 2 (%d soldier spots)", #(h2.soldiers or {}))
            else
                log("model: helicopter version 2 didn't load (%s): version 1", tostring(h2))
            end
        end
        if not okH then okH, h = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_helicopter.lua") end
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
                if (nm == "body" or nm == "surface") and CFG.HELI_SOLID ~= false then solidNext = true end
                local okD, err = pcall(draw, c2, i - 1, nm, d, { X = at.X, Y = at.Y, Z = at.Z }, pitched(0), not METAL[nm])
                -- (build 332: painted in the design's colours - it showed plain grey, "missing textures")
                local pm = heliPaint(nm)
                if pm then pcall(function() c2:SetMaterial(i - 1, pm) end) end
                if not okD then log("model: %s: %s", nm, tostring(err)) end
            else
                log("model: helicopter has no part %s", nm)
            end
            OK.later(0.2, "modelHeli", function() OK.runGame("modelHeli", function() step(i + 1) end) end)
        end
        -- (build 320: the rotors on stands of their own, so they can turn; the body takes the
        -- other six parts)
        local nParts = #PARTS
        PARTS = state.heliFitted and { "surface" } or { "body", "glass", "dark", "metal", "markings", "canvas" }
        local function rotors()
            if mine ~= turn or not (made and valid(made)) then return end
            for _, r in ipairs({ { "rotor", "rotor" }, { "tail_rotor", "tail" } }) do
                local d = h[r[1]]
                local hub = hubs[r[1]] or { X = 0, Y = 0, Z = 0 }
                if type(d) == "table" and d.pos and state.modelPart then
                    local okR, a = pcall(state.modelPart, d, r[1], heliPaint(r[1]))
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
            rig.enemy = v:find("enemy", 1, true) ~= nil
            rig.t0 = clk()
            rig.hpMax = rig.enemy and (CFG.HELI_ENEMY_HP or 300) or (CFG.HELI_HP or 150)
            rig.hp = rig.hpMax
            state.shotWatch.heli = heliHit
            -- (build 354: door gunners - Keaton wanted real soldiers in it, firing from the open
            -- side. The game's own soldiers with their own guns, standing at the soldier spots;
            -- they don't walk, fall or bump the helicopter while in it)
            if rig.enemy and h.soldiers and CFG.HELI_GUNNERS ~= false and state.spawnNpcAtQueued then
                rig.gunners = {}
                for k, s in ipairs(h.soldiers) do
                    if k <= (CFG.HELI_GUNNERS_MAX or 2) and s.feet then
                        local cl = nil
                        pcall(function() cl = made:K2_GetActorLocation() end)
                        if cl then
                            local y = math.rad(rig.yaw or 0)
                            local fx, fy = s.feet.X, s.feet.Y
                            local at = { X = cl.X + fx * math.cos(y) - fy * math.sin(y), Y = cl.Y + fx * math.sin(y) + fy * math.cos(y), Z = cl.Z + s.feet.Z + 92 }
                            local labels = { k == 1 and (CFG.HELI_GUNNER_A or "BP_Character_Enemy_Soldier_Rocket") or (CFG.HELI_GUNNER_B or "BP_Character_Enemy_Soldier_Base"), CFG.HELI_DROP_SOLDIER or "BP_Character_Enemy_Soldier_Sergeant" }
                            local function seat(a)
                                if not valid(a) then return false end
                                if mine ~= turn or not (made and valid(made)) or not rig.gunners then pcall(function() a:K2_DestroyActor() end) return true end
                                -- (build 363: held at the door every frame, not attached - they
                                -- were seen in the sky and falling out; see overkill_seats.lua)
                                if not (state.seatHold and state.seatHold(a, made, s.feet, s.yaw or 0, "helicopter gunner (" .. tostring(s.side) .. " door)")) then pcall(function() a:K2_DestroyActor() end) return true end
                                rig.gunners[#rig.gunners + 1] = { a = a, s = s }
                                log("model: helicopter door gunner %s at the %s door", OK.shortName(a) or "?", s.side or "?")
                                return true
                            end
                            state.spawnNpcAtQueued(labels[1], at, (rig.yaw or 0) + (s.yaw or 0), function(a)
                                if not seat(a) then state.spawnNpcAtQueued(labels[2], at, (rig.yaw or 0) + (s.yaw or 0), seat) end
                            end)
                        end
                    end
                end
            end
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
    label = "TEST  Helicopter test (our own model, in front of Player 1; may crash the game)",
    -- (build 333: the box and spider leg tests are gone - the 3D legs are the Tether's own now)
    options = { "Off", "Helicopter (test)", "Helicopter (flying test)", "Helicopter (enemy test)" },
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

-- the Combat page row: the helicopter as one of the enemies, on its own
state.trainerExtras[#state.trainerExtras + 1] = { key = "c_heli", page = 10,
    label = "Helicopter gunship (our own model; may crash the game)",
    options = { "Off", "Wanted level 3 and up", "Always (test)" },
    get = function() return heliMode end,
    set = function(v) heliMode = v; heliNextAt = 0; log("model: helicopter gunship %s", v) end }
-- (build 340: one sent now, from the Spawn page's modded enemies)
function state.spawnHeliNow()
    if made and valid(made) then return false end
    OK.runGame("heliSpawn", function()
        clear()
        local ok, err = pcall(make, "Helicopter (enemy)")
        if not ok then log("model: stopped: %s", tostring(err)); clear() end
    end)
    return true
end
OK.addTickJob("heliEnemy", 2.0, function()
    if heliMode == "Off" or not state.inLiveMap then return end
    local w = heliMode == "Always (test)" or wantedLv() >= 3
    if made and valid(made) then
        -- (at wanted level 3: when the wanted level drops it turns away and leaves)
        if rig.enemy and not w and not rig.down and not rig.leaving then
            rig.leaving = clk(); rig.leaveYaw = math.rad((rig.yaw or 0) + 180)
            log("model: the wanted level dropped: helicopter leaving")
        end
        return
    end
    if not w or clk() < heliNextAt or current ~= "Off" then return end
    heliNextAt = clk() + 10
    log("model: sending the helicopter gunship")
    OK.runGame("heliEnemy", function()
        clear()
        local ok, err = pcall(make, "Helicopter (enemy)")
        if not ok then log("model: stopped: %s", tostring(err)); clear() end
    end)
end)

-- (build 352) its health for the modded enemies' health bar (overkill_enemybars.lua)
state.ourEnemies = state.ourEnemies or {}
state.ourEnemies.heli = function()
    if not (made and valid(made) and rig.enemy and rig.hp and rig.hpMax and rig.hp > 0 and not rig.down) then return nil end
    local ok, l = pcall(function() return made:K2_GetActorLocation() end)
    if ok and l then return { { n = "Army helicopter", f = rig.hp / rig.hpMax, l = l } } end
end
-- (build 366: PK lifts and throws it - overkill_pkvehicles.lua)
state.pkReg = state.pkReg or {}
state.pkReg.helicopter = function()
    if made and valid(made) and rig.enemy and rig.down and rig.down.landed and state.pkWreck then
        -- (build 384: its wreck can be lifted too, rotors and box carried along)
        return { state.pkWreck({ key = "helicopter", name = "helicopter", r = 650, root = made, flag = rig, heavy = CFG.PK_HEAVY_HELICOPTER or 0.4,
            extra = { rig.rotor, rig.tail, rig.block }, onLand = function() if rig.down then rig.down.landed = clk() end end,
            get = function() local ok, l = pcall(function() return made:K2_GetActorLocation() end); return ok and l and { X = l.X, Y = l.Y, Z = l.Z } or nil end,
            set = function(p) end }) }
    end
    if not (made and valid(made) and rig.enemy and rig.hp and rig.hp > 0 and not rig.down and rig.t0) then return nil end
    return { { key = "helicopter", name = "helicopter", r = 650, root = made, flag = rig, heavy = CFG.PK_HEAVY_HELICOPTER or 0.4,
        get = function()
            if rig.pos then return rig.pos end
            local ok, l = pcall(function() return made:K2_GetActorLocation() end)
            return ok and l and { X = l.X, Y = l.Y, Z = l.Z } or nil
        end,
        set = function(p) rig.pos = { X = p.X, Y = p.Y, Z = p.Z } end,
        hurt = function(d, w, at) heliDamage(d, OK.getPawn(OK.player1Controller()), w, at, rig.pos or at) end,
        hpMax = function() return rig.hpMax end } }
end

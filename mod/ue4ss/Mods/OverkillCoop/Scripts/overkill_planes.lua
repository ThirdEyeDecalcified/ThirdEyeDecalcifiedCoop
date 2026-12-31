--[[
  OUR OWN JET AND BOMBER (build 336)

  The game's planes come with their wheels down and the bomber's propellers can't turn
  (Keaton: "bombers propellers never move and have wheels", "jets have wheels"). The plane
  design thread made our own: model_jet.lua and model_bomber.lua, no wheels, the bomber's four
  propellers separate. Here they go on the Area 42 jets and bombers as they fly:

    - once a plane's game model is found, our parts are drawn one at a time (body, wings, tail,
      then the bomber's propellers), each on its own stand, fixed to the game model's part with
      the game model's middle, turn and wingspan (so ours is the game plane's size)
    - when the body is drawn the game's model is hidden (not its children: ours)
    - they go in the plane's parts list, so a shot-down plane throws them apart as before
    - the propellers turn
    - if ours can't be drawn the game's model stays, as before

  (build 377: ON again, placed every frame rather than attached. Build 345 had turned them
  OFF unless CFG.OUR_PLANES = true. The last three crashes of Keaton's session -
  06:06, 06:13, 06:20 - each came seconds after "fitting ours on the game's model". Back on once
  the kept-stand change has been tried.)
  CFG.OUR_PLANES = false: the game's planes. CFG.OUR_PLANE_SCALE: a size of our own instead of
  the game model's wingspan. CFG.PROP_SPIN: propeller turns a second (default 6).
]]
local OK = OverkillCoop
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local said = 0
local function plog(fmt, ...) if said < 60 then said = said + 1; log("Our planes: " .. fmt, ...) end end

local files = {}
local function model(bomber)
    local k = bomber and "bomber" or "jet"
    if files[k] == nil then
        local ok, m = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_" .. k .. ".lua")
        files[k] = (ok and type(m) == "table" and m.parts) and m or false
        plog("%s model %s", k, files[k] and "loaded" or ("didn't load: " .. tostring(m)))
    end
    return files[k] or nil
end
local mats = {}
local function paintsOf(k, M)
    if mats[k] then return mats[k] end
    local out = {}
    for name, c in pairs(M.colours or {}) do out[name] = state.paintMat and state.paintMat(c) or nil end
    mats[k] = out
    return out
end
OK.onWorldChange(function() mats = {} end)

local function listOf(M, P, name)
    local surf = M.parts[name]
    if not surf then return nil end
    local list = {}
    for paint, d in pairs(surf) do list[#list + 1] = { paint, d, P[paint] } end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    return list
end

local function rotYaw(v, deg)
    local r = math.rad(deg)
    local c, s = math.cos(r), math.sin(r)
    return { X = v.X * c - v.Y * s, Y = v.X * s + v.Y * c, Z = v.Z }
end

-- where ours sits on the game model's part: its middle, the turn that undoes the part's own
-- quarter turn, and the size of the game model's wingspan
local function fitOn(comp, M)
    local f = { at = { X = 0, Y = 0, Z = 0 }, yaw = 0, s = 1 }
    pcall(function()
        local mesh = comp.StaticMesh
        if not valid(mesh) then mesh = comp.SkeletalMesh end
        local b = mesh:GetBounds()
        f.at = { X = b.Origin.X, Y = b.Origin.Y, Z = b.Origin.Z }
        local span = 2 * math.max(b.BoxExtent.X, b.BoxExtent.Y)
        f.s = CFG.OUR_PLANE_SCALE or (span / math.max(1, M.size.Y))
        f.box = string.format("%.0f x %.0f x %.0f", b.BoxExtent.X * 2, b.BoxExtent.Y * 2, b.BoxExtent.Z * 2)
    end)
    pcall(function() f.yaw = -(comp.RelativeRotation.Yaw or 0) end)
    return f
end

-- (build 377: not attached any more. Ours were fixed onto the game plane's part, and the three
-- crashes that turned them off (build 345) came seconds after they were fitted. Like every
-- vehicle since 363, each part is placed from the plane every frame instead - see ourPlanesFollow)
local function rotBy(v, r)
    local p, y, ro = math.rad(r.Pitch or 0), math.rad(r.Yaw or 0), math.rad(r.Roll or 0)
    local SP, CP, SY, CY, SR, CR = math.sin(p), math.cos(p), math.sin(y), math.cos(y), math.sin(ro), math.cos(ro)
    return {
        X = v.X * CP * CY + v.Y * (SR * SP * CY - CR * SY) + v.Z * -(CR * SP * CY + SR * SY),
        Y = v.X * CP * SY + v.Y * (SR * SP * SY + CR * CY) + v.Z * (CY * SR - CR * SP * SY),
        Z = v.X * SP + v.Y * -(SR * CP) + v.Z * (CR * CP),
    }
end
local KML = nil
local function compose(a, b)
    if not KML then KML = StaticFindObject("/Script/Engine.Default__KismetMathLibrary") end
    local ok, out = pcall(function() return KML:ComposeRotators(a, b) end)
    if ok and out and type(out.Yaw) == "number" then return { Pitch = out.Pitch, Yaw = out.Yaw, Roll = out.Roll } end
    return { Pitch = b.Pitch, Yaw = b.Yaw + a.Yaw, Roll = b.Roll + a.Roll }
end
local function placeAll(s)
    if not valid(s.comp) then return end
    local at, rot, sc
    local ok = pcall(function()
        local l = s.comp:K2_GetComponentLocation(); at = { X = l.X, Y = l.Y, Z = l.Z }
        local r = s.comp:K2_GetComponentRotation(); rot = { Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll }
        local c = s.comp:K2_GetComponentScale(); sc = { X = c.X, Y = c.Y, Z = c.Z }
    end)
    if not ok or not at then return end
    for _, e in ipairs(s.place) do
        if valid(e.a) then
            local v = rotBy({ X = e.rel.X * sc.X, Y = e.rel.Y * sc.Y, Z = e.rel.Z * sc.Z }, rot)
            local wr = compose({ Pitch = 0, Yaw = e.yaw, Roll = e.prop and (s.spin or 0) or 0 }, rot)
            pcall(function() e.a:K2_SetActorLocationAndRotation({ X = at.X + v.X, Y = at.Y + v.Y, Z = at.Z + v.Z }, wr, false, {}, true) end)
            if not e.scaled then e.scaled = true; pcall(function() e.a:SetActorScale3D({ X = e.s * sc.X, Y = e.s * sc.Y, Z = e.s * sc.Z }) end) end
        end
    end
end
local function putOn(a, s, rel, yaw, sz, prop)
    s.place[#s.place + 1] = { a = a, rel = rel, yaw = yaw, s = sz, prop = prop }
    placeAll(s)
end

local planes = {}   -- jet table -> our state
OK.onWorldChange(function() planes = {} end)

local function start(jet)
    local J = state.area42J
    local comp = nil
    if jet.bomber then
        if valid(jet.body) then pcall(function() comp = jet.body.StaticMeshComponent end) end
    else
        comp = J and J.skelOf and J.skelOf[OK.keyOf(jet.a)]
    end
    if not valid(comp) then return false end
    local M = model(jet.bomber)
    if not M then return false end
    local P = paintsOf(jet.bomber and "bomber" or "jet", M)
    local f = fitOn(comp, M)
    local todo = { "body", "wing_left", "wing_right", "tail" }
    if jet.bomber and M.parts.propeller then for h = 1, #(M.hubs or {}) do todo[#todo + 1] = "prop" .. h end end
    planes[jet] = { comp = comp, M = M, P = P, f = f, todo = todo, props = {}, mine = {}, place = {}, spin = 0 }
    plog("%s: fitting ours on the game's model (%s cm; ours scaled %.2f, turned %.0f)", jet.bomber and "bomber" or "jet", f.box or "?", f.s, f.yaw)
    return true
end

local function giveUp(jet, s, why)
    plog("%s: ours couldn't be drawn (%s): the game's plane stays", jet.bomber and "bomber" or "jet", tostring(why))
    for _, a in ipairs(s.mine) do (state.modelRelease or function(x) if valid(x) then pcall(function() x:K2_DestroyActor() end) end end)(a) end
    pcall(function() if valid(s.comp) then s.comp:SetVisibility(true, false) end end)
    s.todo, s.failed = {}, true
end

local function drawNext(jet, s)
    local name = table.remove(s.todo, 1)
    if not name then return end
    local prop = name:match("^prop(%d)$")
    local list = listOf(s.M, s.P, prop and "propeller" or name)
    if not list then return end
    local ok, a, why = pcall(state.modelParts, list, (jet.bomber and "bomber " or "jet ") .. name, false)
    if not ok then why = a; a = nil end
    if not valid(a) then
        if name == "body" then giveUp(jet, s, why) end
        return
    end
    local f = s.f
    local rel = f.at
    if prop then
        local h = s.M.hubs[tonumber(prop)]
        local v = rotYaw({ X = h.X * f.s, Y = h.Y * f.s, Z = h.Z * f.s }, f.yaw)
        rel = { X = f.at.X + v.X, Y = f.at.Y + v.Y, Z = f.at.Z + v.Z }
        s.props[#s.props + 1] = a
    end
    putOn(a, s, rel, f.yaw, f.s, prop and true or false)
    s.mine[#s.mine + 1] = a
    -- (in the plane's parts: thrown apart when it's shot down, taken away with it)
    jet.parts = jet.parts or {}
    jet.parts[#jet.parts + 1] = a
    if name == "body" then
        pcall(function() if valid(s.comp) then s.comp:SetVisibility(false, false) end end)
        plog("%s: ours is on, the game's model hidden", jet.bomber and "bomber" or "jet")
    end
    if #s.todo == 0 then plog("%s: all %d of our parts on", jet.bomber and "bomber" or "jet", #s.mine) end
end

OK.addTickJob("ourPlanes", 0.15, function()
    -- (build 394: off again. The 07:44 crash (UE4SS+b59fb5, outside every mod job) came 2 s after a
    -- jet with our parts on it was shot down - the same crash signature as the three in a row
    -- right after our planes were fitted on 12-29 that turned them off in 345. CFG.OUR_PLANES = true: on)
    if CFG.OUR_PLANES ~= true or not state.modelParts then return end
    local J = state.area42J
    if not J or not J.jets then return end
    local alive = {}
    for _, jet in ipairs(J.jets) do
        alive[jet] = true
        if not planes[jet] and jet.modelDone and jet.mode ~= "down" and valid(jet.a) then pcall(start, jet) end
    end
    for jet, s in pairs(planes) do
        if not alive[jet] then
            -- (not attached now, so they don't go with it: ours are let go here; the break-up
            -- already took them over if it crashed)
            if jet.parts then for _, a in ipairs(s.mine) do if state.modelRelease then state.modelRelease(a) end end end
            planes[jet] = nil
        end
    end
    -- one part a tick, for all the planes together
    for jet, s in pairs(planes) do
        if #s.todo > 0 and jet.mode ~= "down" then pcall(drawNext, jet, s); break end
    end
end)

-- (build 385, Keaton: "jets shooting not out of guns - new model working gunfire too low". Where
-- our jet's guns are: the wing roots of the body we drew, either side by turns)
function state.ourPlaneNose(jet)
    local s = planes[jet]
    local e = s and s.place and s.place[1]
    if not (e and valid(e.a)) or jet.mode == "down" then return nil end
    local out = nil
    pcall(function()
        local l = e.a:K2_GetActorLocation()
        local f = e.a:GetActorForwardVector()
        local r = e.a:GetActorRightVector()
        local sc = e.s or 1
        s.gunSide = -(s.gunSide or 1)
        local fwd = (s.M.size.X or 1100) * 0.42 * sc
        local side = (s.M.size.Y or 1200) * 0.12 * sc * s.gunSide
        out = { X = l.X + f.X * fwd + r.X * side, Y = l.Y + f.Y * fwd + r.Y * side, Z = l.Z + f.Z * fwd + r.Z * side }
    end)
    return out
end
-- every frame: ours follow the plane (not once it's going down - then the break-up has them)
OK.addTickJob("ourPlanesFollow", 0.0, function()
    if not next(planes) then return end
    for jet, s in pairs(planes) do
        if jet.mode ~= "down" and not s.failed and jet.parts then placeAll(s) end
    end
end, function() return next(planes) == nil end)

-- (build 389, Keaton: "PK on the bomber killed it and it dropped a normal jet destroyed body but
-- not bomber body parts and the bomber model stayed in air when dead". The break-up sets each
-- piece falling with physics, but our drawn parts have no physics body: they hung in the air,
-- while the game's own plane (a jet underneath the bomber) fell as its wreck. Now our parts
-- tumble down from the blast here, lie a while and go; the game's own model stays hidden)
local debris = {}
function state.ourPlaneBreak(jet, gz)
    local s = planes[jet]
    if not s then return end
    planes[jet] = nil
    local mine = {}
    for _, a in ipairs(s.mine) do mine[OK.keyOf(a) or a] = true end
    -- out of the plane's own list, so the game-physics break-up leaves them alone
    if jet.parts then
        local keep = {}
        for _, b in ipairs(jet.parts) do if not mine[OK.keyOf(b) or b] then keep[#keep + 1] = b end end
        jet.parts = keep
    end
    local c0 = jet.at or { X = 0, Y = 0, Z = 0 }
    local y = math.rad(jet.yaw or 0)
    local sp = jet.speed or 0
    for _, a in ipairs(s.mine) do
        if valid(a) then
            local l = nil
            pcall(function() l = a:K2_GetActorLocation() end)
            l = l or c0
            local dx, dy = l.X - c0.X, l.Y - c0.Y
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            local out = CFG.JET_PIECE_SPEED or 1400
            debris[#debris + 1] = { a = a, at = { X = l.X, Y = l.Y, Z = l.Z },
                v = { X = dx / d * out * 0.6 + math.cos(y) * sp * 0.25 + (math.random() - 0.5) * 500, Y = dy / d * out * 0.6 + math.sin(y) * sp * 0.25 + (math.random() - 0.5) * 500, Z = 400 + math.random() * 700 },
                spin = { P = (math.random() - 0.5) * 300, Y = (math.random() - 0.5) * 300, R = (math.random() - 0.5) * 300 },
                gz = gz or (c0.Z - 3000), t0 = os.clock() }
        end
    end
    -- the game's own model of the plane: hidden again over the next two seconds (its death shows it)
    local a0 = jet.a
    for _, t in ipairs({ 0.0, 0.3, 0.8, 1.5, 2.5 }) do
        OK.later(t, "planeHide" .. tostring(OK.keyOf(a0)) .. t, function()
            if not valid(a0) then return end
            pcall(function()
                for _, c in ipairs(state.partsOf(a0, "/Script/Engine.MeshComponent")) do
                    pcall(function() c:SetVisibility(false, true) end)
                    pcall(function() c:SetHiddenInGame(true, true) end)
                end
            end)
        end, true)
    end
    plog("%s: shot down - our %d parts fall apart, the game's model hidden", jet.bomber and "bomber" or "jet", #s.mine)
end
OK.addTickJob("ourPlaneDebris", 0.0, function()
    if #debris == 0 then return end
    local now = os.clock()
    for k = #debris, 1, -1 do
        local p = debris[k]
        local dt = math.min(0.05, now - (p.last or now))
        p.last = now
        if not valid(p.a) then
            table.remove(debris, k)
        elseif now - p.t0 > (CFG.JET_WRECK_SECONDS or 25) then
            if state.modelRelease then state.modelRelease(p.a) end
            table.remove(debris, k)
        elseif not p.landed and dt > 0 then
            p.v.Z = p.v.Z - 980 * dt
            p.at = { X = p.at.X + p.v.X * dt, Y = p.at.Y + p.v.Y * dt, Z = p.at.Z + p.v.Z * dt }
            if p.at.Z <= p.gz + 40 then p.at.Z = p.gz + 40; p.landed = true end
            pcall(function()
                local r = p.a:K2_GetActorRotation()
                local f = p.landed and 0 or dt
                p.a:K2_SetActorLocationAndRotation(p.at, { Pitch = r.Pitch + p.spin.P * f, Yaw = r.Yaw + p.spin.Y * f, Roll = r.Roll + p.spin.R * f }, false, {}, true)
            end)
        end
    end
end)
OK.onWorldChange(function() debris = {} end)
if state.onPlayersDown then state.onPlayersDown("plane debris", function() for _, p in ipairs(debris) do if valid(p.a) and state.modelRelease then state.modelRelease(p.a) end end; debris = {} end) end

-- the bomber's propellers turn (not once it's going down)
local lastSpin = os.clock()
OK.addTickJob("ourProps", 0.05, function()
    local now = os.clock()
    local dt = math.min(0.2, now - lastSpin)
    lastSpin = now
    if not next(planes) then return end
    if state.enemyPaused and state.enemyPaused() then return end
    local deg = (CFG.PROP_SPIN or 6) * 360 * dt
    for jet, s in pairs(planes) do
        if jet.mode ~= "down" then
            s.spin = ((s.spin or 0) + deg) % 360
        end
    end
end)

-- (build 340) SPAWN PAGE: MODDED ENEMIES - each of our own enemies sent on its own. Keaton:
-- "lets add them to spawn page as modded enemies so they can be individually spawned". New ones
-- (the Majestic saucer...) join this list as they're finished. They all go in the clean-up when
-- every player is down.
local MODDED = {
    { "REMOVE everything spawned for testing", function() return state.clearSpawned and state.clearSpawned() end },
    { "Helicopter gunship", function() return state.spawnHeliNow and state.spawnHeliNow() end },
    { "Area 42 jet", function() return state.spawnPlaneNow and state.spawnPlaneNow("jet") end },
    { "Area 42 bomber", function() return state.spawnPlaneNow and state.spawnPlaneNow("bomber") end },
    { "Seven-headed dragon", function() return state.trainerSetRow and state.trainerSetRow("x_dragon", "Dragon") end },
    { "Majestic saucer", function() return state.spawnMajestic and state.spawnMajestic() end },
    { "Flying platforms (squad of 3)", function() return state.spawnPlatforms and state.spawnPlatforms() end },
    { "M42 Duster (anti-aircraft tank)", function() return state.spawnDuster and state.spawnDuster() end },
    { "M50 Ontos (six-gun tank)", function() return state.spawnOntos and state.spawnOntos() end },
    { "Mothman", function() return state.spawnMothman and state.spawnMothman() end },
    { "Rocket belt soldiers (three)", function() return state.spawnRocketBelts and state.spawnRocketBelts() end },
    { "Avrocar (Army test saucer)", function() return state.spawnAvrocar and state.spawnAvrocar() end },
    { "Flying jeep", function() return state.spawnAirJeep and state.spawnAirJeep() end },
    { "Project 1794 (supersonic saucer, boss)", function() return state.spawnP1794 and state.spawnP1794() end },
    { "Seven-headed dragon + flood", function() return state.trainerSetRow and state.trainerSetRow("x_dragon", "Dragon + flood") end },
}
local PICK = "Pick one to send"
local opts = { PICK }
for _, m in ipairs(MODDED) do opts[#opts + 1] = m[1] end
function state.trainerSetRow(key, v)
    for _, e in ipairs(state.trainerExtras or {}) do
        if e.key == key and e.set then local ok = pcall(e.set, v); return ok end
    end
    return false
end
state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "s_modded", page = 5,
    label = "Modded enemies: send one of our own (helicopter, jet, bomber, Majestic saucer, dragon)",
    options = opts,
    get = function() return PICK end,
    set = function(v)
        if v == PICK then return end
        for _, m in ipairs(MODDED) do
            if m[1] == v then
                local ok, r = pcall(m[2])
                log("Spawn page: modded enemy %s %s", v, (ok and r ~= false) and "sent" or "couldn't be sent")
            end
        end
    end }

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

  (build 345: OFF unless CFG.OUR_PLANES = true. The last three crashes of Keaton's session -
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

local function putOn(a, comp, rel, yaw, s)
    pcall(function() a:K2_AttachToComponent(comp, FName("None"), 0, 0, 0, false) end)
    pcall(function() a:K2_GetRootComponent():K2_SetRelativeLocationAndRotation(rel, { Pitch = 0, Yaw = yaw, Roll = 0 }, false, {}, true) end)
    pcall(function() a:SetActorRelativeScale3D({ X = s, Y = s, Z = s }) end)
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
    planes[jet] = { comp = comp, M = M, P = P, f = f, todo = todo, props = {}, mine = {} }
    plog("%s: fitting ours on the game's model (%s cm; ours scaled %.2f, turned %.0f)", jet.bomber and "bomber" or "jet", f.box or "?", f.s, f.yaw)
    return true
end

local function giveUp(jet, s, why)
    plog("%s: ours couldn't be drawn (%s): the game's plane stays", jet.bomber and "bomber" or "jet", tostring(why))
    for _, a in ipairs(s.mine) do (state.modelRelease or function(x) if valid(x) then pcall(function() x:K2_DestroyActor() end) end end)(a) end
    pcall(function() s.comp:SetVisibility(true, false) end)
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
    putOn(a, s.comp, rel, f.yaw, f.s)
    s.mine[#s.mine + 1] = a
    -- (in the plane's parts: thrown apart when it's shot down, taken away with it)
    jet.parts = jet.parts or {}
    jet.parts[#jet.parts + 1] = a
    if name == "body" then
        pcall(function() s.comp:SetVisibility(false, false) end)
        plog("%s: ours is on, the game's model hidden", jet.bomber and "bomber" or "jet")
    end
    if #s.todo == 0 then plog("%s: all %d of our parts on", jet.bomber and "bomber" or "jet", #s.mine) end
end

OK.addTickJob("ourPlanes", 0.15, function()
    if CFG.OUR_PLANES ~= true or not state.modelParts then return end
    local J = state.area42J
    if not J or not J.jets then return end
    local alive = {}
    for _, jet in ipairs(J.jets) do
        alive[jet] = true
        if not planes[jet] and jet.modelDone and jet.mode ~= "down" and valid(jet.a) then pcall(start, jet) end
    end
    for jet in pairs(planes) do if not alive[jet] then planes[jet] = nil end end
    -- one part a tick, for all the planes together
    for jet, s in pairs(planes) do
        if #s.todo > 0 and jet.mode ~= "down" then pcall(drawNext, jet, s); break end
    end
end)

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
            for _, p in ipairs(s.props) do
                if valid(p) then pcall(function() p:K2_AddActorLocalRotation({ Pitch = 0, Yaw = 0, Roll = deg }, false, {}, true) end) end
            end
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

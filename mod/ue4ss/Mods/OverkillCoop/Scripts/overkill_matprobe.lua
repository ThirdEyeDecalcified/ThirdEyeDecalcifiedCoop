--[[
  VEHICLE PAINT TEST (build 364) - Test page, off by default

  Keaton (362): the vehicles "could use more detail in texture so they do not look so
  cartoony/ps1 -> more realism to the textures". Our parts are painted with the engine's plain
  material, a colour and nothing else. This tries the game's own vehicle materials on them
  instead - real metal, wear and bumps, made for the game's tanks, jeeps and trucks - tinted
  with our colours or left as the game paints them.

  "List the game's vehicle materials": every material on the vehicles in the level now (and
  every one already loaded whose name says vehicle, tank, jeep, truck or military), each with
  its colour, picture and number settings, written to vehicle_materials.txt in the mod folder
  and to the log. Then "Game material 1" to "8" (in that list's order) paints every modded
  vehicle sent after it; "Plain (ours)" goes back. The tint row picks tinted or the game's own
  colours. Nothing of the game's goes in the repository: it's all read at run time.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local DIR = "ue4ss/Mods/OverkillCoop/"

local found = {}     -- { mat, name, parent, vec, tex, num }
local mode, tint = "Plain (ours)", "Tinted with our colours"

local function names(arr)
    local out = {}
    pcall(function()
        for i = 1, arr:GetArrayNum() do
            local okN, n = pcall(function() return arr[i].ParameterInfo.Name:ToString() end)
            if okN and n then out[#out + 1] = n end
        end
    end)
    return out
end
local function read(m)
    local e = { mat = m, name = OK.nameOf(m) or "?", vec = names(m.VectorParameterValues), tex = names(m.TextureParameterValues), num = names(m.ScalarParameterValues) }
    pcall(function() e.parent = OK.nameOf(m.Parent) end)
    return e
end
local function wanted(n)
    n = n:lower()
    return n:find("vehicle", 1, true) or n:find("tank", 1, true) or n:find("jeep", 1, true) or n:find("truck", 1, true) or n:find("military", 1, true) or n:find("army", 1, true)
end

local function list()
    found = {}
    local seen = {}
    local function add(m)
        if not valid(m) then return end
        local key = OK.keyOf(m)
        if not key or seen[key] then return end
        seen[key] = true
        found[#found + 1] = read(m)
    end
    -- on the vehicles in the level
    local mc = StaticFindObject("/Script/Engine.MeshComponent")
    for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
        pcall(function()
            local comps = v:K2_GetComponentsByClass(mc)
            for i = 1, comps:GetArrayNum() do
                local c = comps[i]
                local n = 0
                pcall(function() n = c:GetNumMaterials() end)
                for s = 0, n - 1 do pcall(function() add(c:GetMaterial(s)) end) end
            end
        end)
    end
    -- and any loaded one named for a vehicle
    for _, cls in ipairs({ "MaterialInstanceConstant", "Material" }) do
        pcall(function()
            for _, m in ipairs(FindAllOf(cls) or {}) do
                local n = OK.nameOf(m) or ""
                if n:find("/Game/", 1, true) and wanted(n) and #found < 60 then add(m) end
            end
        end)
    end
    -- vehicle-named ones first
    table.sort(found, function(a, b)
        local wa, wb = wanted(a.name) and 1 or 0, wanted(b.name) and 1 or 0
        if wa ~= wb then return wa > wb end
        return a.name < b.name
    end)
    local lines = { "# The game's vehicle materials the mod found (build 364 test). Number = 'Game material N' on the Test page." }
    for k, e in ipairs(found) do
        lines[#lines + 1] = string.format("%d  %s", k, e.name)
        lines[#lines + 1] = "     parent: " .. tostring(e.parent or "-")
        lines[#lines + 1] = "     colours: " .. table.concat(e.vec, ", ")
        lines[#lines + 1] = "     pictures: " .. table.concat(e.tex, ", ")
        lines[#lines + 1] = "     numbers: " .. table.concat(e.num, ", ")
    end
    local f = io.open(DIR .. "vehicle_materials.txt", "w")
    if f then f:write(table.concat(lines, "\n"), "\n"); f:close() end
    log("Vehicle paint: %d game materials found (on %d vehicles in the level), written to vehicle_materials.txt", #found, #(state.wheelCars and state.wheelCars() or {}))
    for k = 1, math.min(8, #found) do
        local e = found[k]
        log("Vehicle paint: %d %s | colours: %s | pictures: %s", k, OK.shortName(e.mat) or e.name, table.concat(e.vec, ", "), table.concat(e.tex, ", "))
    end
end

local function use(k)
    if k == nil then
        state.paintBase, state.paintColourParams = nil, nil
        if state.paintReset then pcall(state.paintReset) end
        log("Vehicle paint: plain (ours)")
        return
    end
    if #found == 0 then list() end
    local e = found[k]
    if not e then log("Vehicle paint: there's no game material %d (%d found) - list them first, near some vehicles", k, #found); return end
    state.paintBase = e.mat
    local cp = {}
    if tint ~= "The game's own colours" then
        for _, n in ipairs(e.vec) do
            local l = n:lower()
            if l:find("color", 1, true) or l:find("colour", 1, true) or l:find("tint", 1, true) or l:find("albedo", 1, true) then cp[#cp + 1] = n end
        end
    end
    state.paintColourParams = cp
    if state.paintReset then pcall(state.paintReset) end
    log("Vehicle paint: game material %d (%s) on modded vehicles sent from now on; tinted through: %s", k, OK.shortName(e.mat) or e.name, #cp > 0 and table.concat(cp, ", ") or "nothing (the game's own colours)")
end

local OPTS = { "Plain (ours)", "List the game's vehicle materials" }
for k = 1, 8 do OPTS[#OPTS + 1] = "Game material " .. k end
state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_vehpaint", page = 15,
    label = "TEST  Vehicle paint: the game's own vehicle materials on our modded vehicles",
    options = OPTS,
    get = function() return mode end,
    set = function(v)
        OK.runGame("vehiclePaint", function()
            if v == "List the game's vehicle materials" then list(); return end
            mode = v
            use(tonumber(v:match("Game material (%d+)")))
        end)
    end }
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_vehpainttint", page = 15,
    label = "TEST  Vehicle paint: tinted with our colours, or the game's own",
    options = { "Tinted with our colours", "The game's own colours" },
    get = function() return tint end,
    set = function(v) tint = v; local k = tonumber(mode:match("Game material (%d+)")); if k then OK.runGame("vehiclePaint", function() use(k) end) end end }
OK.onWorldChange(function() found = {} end)
log("Vehicle paint test: ready")

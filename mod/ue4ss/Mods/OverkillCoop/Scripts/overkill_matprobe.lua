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

-- (build 365) THE FITTED PICTURE: the design thread's Duster, one 2048 picture laid over the
-- whole model by its own layout (model_duster_tex.lua), on one of the game's lit materials that
-- takes a colour picture. The pictures sit in the mod folder's Textures (the PC only, not the
-- repository): <name>_color.png, and for "with bumps and shine" <name>_normal.png and
-- <name>_shine.png (red = shade, green = roughness, blue = metal).
local pics, picMat = {}, {}
local function lc(n) return (n or ""):lower() end
local function pick(e)
    local col, nrm, orm
    for _, n in ipairs(e.tex) do
        local l = lc(n)
        if not col and (l:find("basecolor", 1, true) or l:find("albedo", 1, true) or l:find("diffuse", 1, true) or l == "color" or l == "colormap" or l:find("basecolour", 1, true)) then col = n end
        if not nrm and l:find("normal", 1, true) then nrm = n end
        if not orm and (l:find("orm", 1, true) or l:find("mra", 1, true) or l:find("rough", 1, true) or l:find("mask", 1, true)) then orm = n end
    end
    return col, nrm, orm
end
local function picture(file)
    if valid(pics[file]) then return pics[file] end
    local t = nil
    pcall(function() t = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary"):ImportFileAsTexture2D(OK.getWorld(), DIR .. "Textures/" .. file) end)
    if valid(t) then pics[file] = t else log("Vehicle paint: the picture Textures/%s couldn't be read", file) end
    return valid(t) and t or nil
end
function state.pictureMat(name, how)
    if valid(picMat[name]) then return picMat[name] end
    if #found == 0 then list() end
    local best, col, nrm, orm = nil, nil, nil, nil
    -- (build 369: 367 took Scrapmetal_Debris_Tank, a burning-scrap material: the whole Duster
    -- glowed orange. Wrecks, debris, burnt things and suits are passed over; the clean military
    -- ones (crates, launchers) come first)
    local function bad(e) local l = lc(e.name); return l:find("debris", 1, true) or l:find("destroy", 1, true) or l:find("scrap", 1, true) or l:find("burn", 1, true) or l:find("suit", 1, true) or l:find("wreck", 1, true) end
    for pass = 1, 2 do
        for _, e in ipairs(found) do
            local c, n, o = pick(e)
            local l = lc(e.name)
            if c and not bad(e) and (pass == 2 or l:find("military", 1, true) or l:find("army", 1, true)) then best, col, nrm, orm = e, c, n, o; break end
        end
        if best then break end
    end
    if not best then
        -- (none of the vehicles' own: any loaded game material that takes a colour picture and
        -- isn't for people, hair, glass or effects)
        pcall(function()
            local n = 0
            for _, m in ipairs(FindAllOf("MaterialInstanceConstant") or {}) do
                n = n + 1
                if n > 4000 or best then break end
                local nm = lc(OK.nameOf(m))
                if nm:find("/game/", 1, true) and not (nm:find("character", 1, true) or nm:find("hair", 1, true) or nm:find("glass", 1, true) or nm:find("vfx", 1, true) or nm:find("ui", 1, true) or nm:find("decal", 1, true)) then
                    local e = read(m)
                    local c, nn, o = pick(e)
                    if c then best, col, nrm, orm = e, c, nn, o end
                end
            end
        end)
    end
    if not best then log("Vehicle paint: no loaded game material takes a colour picture (%d vehicle ones looked at)", #found); return nil end
    local mid = state.materialCopy and state.materialCopy(best.mat)
    if not valid(mid) then log("Vehicle paint: a copy of %s couldn't be made", OK.shortName(best.mat) or "?"); return nil end
    local said = {}
    local t = picture(name .. "_color.png")
    if t then pcall(function() mid:SetTextureParameterValue(FName(col), t) end); said[#said + 1] = "colour through " .. col end
    if how == "Colour + bumps + shine" then
        local tn = nrm and picture(name .. "_normal.png")
        if tn then pcall(function() tn.SRGB = false end); pcall(function() mid:SetTextureParameterValue(FName(nrm), tn) end); said[#said + 1] = "bumps through " .. nrm end
        local ts = orm and picture(name .. "_shine.png")
        if ts then pcall(function() ts.SRGB = false end); pcall(function() mid:SetTextureParameterValue(FName(orm), ts) end); said[#said + 1] = "shine through " .. orm end
    end
    -- (any colour setting on it back to white, so the picture shows as painted)
    for _, n in ipairs(best.vec) do
        local l = lc(n)
        if l:find("color", 1, true) or l:find("tint", 1, true) then pcall(function() mid:SetVectorParameterValue(FName(n), { R = 1, G = 1, B = 1, A = 1 }) end) end
    end
    -- (and no glow of its own)
    for _, n in ipairs(best.num or {}) do
        local l = lc(n)
        if l:find("emiss", 1, true) or l:find("glow", 1, true) or l:find("heat", 1, true) or l:find("burn", 1, true) then pcall(function() mid:SetScalarParameterValue(FName(n), 0) end); said[#said + 1] = n .. " off" end
    end
    log("Vehicle paint: %s picture on %s (%s)", name, OK.shortName(best.mat) or best.name, #said > 0 and table.concat(said, ", ") or "no picture set")
    picMat[name] = mid
    return mid
end
state.dusterFitted = CFG.DUSTER_FITTED or "Colour picture only"   -- (build 369: on by default; the Test page row turns it off)
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_dusterfitted", page = 15,
    label = "TEST  Duster: the design's fitted picture (one painted picture over the whole model)",
    options = { "Off", "Colour picture only", "Colour + bumps + shine" },
    get = function() return state.dusterFitted end,
    set = function(v) state.dusterFitted = v; picMat = {}; log("Vehicle paint: fitted Duster %s - send a Duster to see it", v) end }
OK.onWorldChange(function() found = {}; pics = {}; picMat = {} end)
log("Vehicle paint test: ready")

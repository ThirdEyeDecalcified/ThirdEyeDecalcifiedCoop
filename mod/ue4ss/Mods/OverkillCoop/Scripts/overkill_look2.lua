--[[
    Third Eye Decalcified Co-op - film looks and sky pictures
    Display & camera > "Film look": the whole picture graded like an old film (Newsreel,
    Drive-in sepia, Technicolor, Noir, Furon vision), through one screen-wide post-process
    volume the mod spawns and removes.
    World > "Sky picture": any panorama image (2:1, .png or .jpg) from the mod's skies folder
    (ue4ss/Mods/OverkillCoop/skies) put on the game's own sky sphere with the game's sky
    material, loaded from disk while the game runs. "Game's own" puts everything back.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
state.trainerExtras = state.trainerExtras or {}
local function add(e) state.trainerExtras[#state.trainerExtras + 1] = e end
local function llog(fmt, ...) log("Look: " .. fmt, ...) end

------------------------------------------------------------------------------------------
-- Film looks
------------------------------------------------------------------------------------------
local FILM = {
    -- saturation (1 = normal), contrast, gamma, tint (r g b), grain, vignette, fringe, bloom
    ["Newsreel (black and white)"] = { sat = 0.0, con = 1.25, gam = 1.05, grain = 0.6, vig = 0.8, fringe = 0.0 },
    ["Drive-in (sepia)"]           = { sat = 0.05, con = 1.1, gam = 1.0, tint = { 1.0, 0.82, 0.58 }, grain = 0.4, vig = 0.65 },
    ["Technicolor"]                = { sat = 1.6, con = 1.15, gam = 0.95, tint = { 1.0, 0.97, 0.9 }, grain = 0.1, vig = 0.3 },
    ["Noir"]                       = { sat = 0.0, con = 1.7, gam = 0.85, grain = 0.35, vig = 1.1 },
    ["Furon vision"]               = { sat = 0.6, con = 1.2, gam = 1.0, tint = { 0.6, 1.0, 0.65 }, grain = 0.15, vig = 0.5, fringe = 4.0 },
}
local FILM_ORDER = { "Off", "Newsreel (black and white)", "Drive-in (sepia)", "Technicolor", "Noir", "Furon vision" }
local film = { mode = "Off", vol = nil }

local function filmOff()
    if valid(film.vol) then pcall(function() film.vol:K2_DestroyActor() end) end
    film.vol = nil
end
local function filmApply()
    filmOff()
    local f = FILM[film.mode]
    if not f then return end
    local cls = StaticFindObject("/Script/Engine.PostProcessVolume")
    local world = OK.getWorld and OK.getWorld()
    if not (valid(cls) and world) then llog("film look: no post-process volume class") return end
    local v = nil
    pcall(function() v = world:SpawnActor(cls, { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
    if not valid(v) then llog("film look: the volume couldn't be made") return end
    film.vol = v
    local okN, bad = 0, {}
    local function set(name, fn)
        local ok, err = pcall(fn)
        if ok then okN = okN + 1 else bad[#bad + 1] = name end
    end
    set("unbound", function() v.bUnbound = true end)
    set("priority", function() v.Priority = 1000.0 end)
    set("weight", function() v.BlendWeight = 1.0 end)
    set("enabled", function() v.bEnabled = true end)
    local s = v.Settings
    set("saturation", function() s.bOverride_ColorSaturation = true; s.ColorSaturation = { X = f.sat, Y = f.sat, Z = f.sat, W = 1.0 } end)
    set("contrast", function() s.bOverride_ColorContrast = true; s.ColorContrast = { X = f.con, Y = f.con, Z = f.con, W = 1.0 } end)
    set("gamma", function() s.bOverride_ColorGamma = true; s.ColorGamma = { X = f.gam, Y = f.gam, Z = f.gam, W = 1.0 } end)
    if f.tint then set("tint", function() s.bOverride_SceneColorTint = true; s.SceneColorTint = { R = f.tint[1], G = f.tint[2], B = f.tint[3], A = 1.0 } end) end
    set("grain", function() s.bOverride_GrainIntensity = true; s.GrainIntensity = f.grain or 0 end)
    set("grainJitter", function() s.bOverride_GrainJitter = true; s.GrainJitter = 0.5 end)
    set("vignette", function() s.bOverride_VignetteIntensity = true; s.VignetteIntensity = f.vig or 0.4 end)
    if f.fringe then set("fringe", function() s.bOverride_SceneFringeIntensity = true; s.SceneFringeIntensity = f.fringe end) end
    llog("film look %s: %d settings on%s", film.mode, okN, #bad > 0 and (" (refused: " .. table.concat(bad, ", ") .. ")") or "")
end
add({ key = "v_film", page = 14, label = "Film look", options = FILM_ORDER,
    get = function() return film.mode end,
    set = function(v) film.mode = v; filmApply() end })
OK.onWorldChange(function()
    film.vol = nil
    if film.mode ~= "Off" then OK.later(3, "filmAgain", function() pcall(filmApply) end) end
end)

------------------------------------------------------------------------------------------
-- Sky pictures
------------------------------------------------------------------------------------------
local SKY_DIR = "ue4ss\\Mods\\OverkillCoop\\skies"
local SKY_MAT = "/Game/Materials/MaterialsBase/Material_sky.Material_sky"
local SKY_MESH = "/Game/Meshes/Skies/Sky_Sphere.Sky_Sphere"
if state.bankAdd then pcall(state.bankAdd, SKY_MAT); pcall(state.bankAdd, SKY_MESH) end
local sky = { mode = "Game's own", bright = "Normal", spin = "Still", options = { "Game's own" }, changed = {}, made = nil, hidden = {}, tex = {} }
local BRIGHT = { ["Dim (x0.5)"] = 0.5, ["Normal"] = 1, ["Bright (x2)"] = 2, ["Glowing (x4)"] = 4 }
local SPIN = { ["Still"] = 0, ["Slow"] = 0.5, ["Fast"] = 4 }

-- (the folder is listed through UE4SS, as the jukebox does: a "dir" command flashes a window)
local function skyFolder()
    local d = nil
    pcall(function() d = IterateGameDirectories().Game.Binaries.Win64.ue4ss.Mods.OverkillCoop.skies end)
    return d
end
local skyPaths = {}
-- skies\_delete.txt: one picture name per line; those files are deleted when the mod starts
-- (pictures you don't want, without digging through folders)
local function skyDeletes()
    local d = skyFolder()
    if not d then return end
    local listPath = nil
    for _, f in pairs(d.__files or {}) do if type(f.__name) == "string" and f.__name:lower() == "_delete.txt" then listPath = f.__absolute_path end end
    if not listPath then return end
    local fh = io.open(listPath, "r")
    if not fh then return end
    local want = {}
    for line in fh:lines() do local n = line:gsub("^%s+", ""):gsub("%s+$", ""); if n ~= "" and not n:find("^#") then want[n:lower()] = true end end
    fh:close()
    local gone = {}
    for _, f in pairs(d.__files or {}) do
        local n = f.__name
        if type(n) == "string" and want[n:lower()] then
            local ok = os.remove(f.__absolute_path)
            gone[#gone + 1] = n .. (ok and "" or " (couldn't)")
        end
    end
    if #gone > 0 then llog("sky pictures deleted (skies\\_delete.txt): %s", table.concat(gone, ", ")) end
end
pcall(skyDeletes)
local function scanSkies()
    local list = { "Game's own" }
    skyPaths = {}
    pcall(function()
        local d = skyFolder()
        if not d then return end
        local names = {}
        for _, f in pairs(d.__files or {}) do
            local n = f.__name
            local lo = type(n) == "string" and n:lower() or ""
            if lo:match("%.png$") or lo:match("%.jpe?g$") then
                names[#names + 1] = n
                skyPaths[n] = f.__absolute_path
            end
        end
        table.sort(names)
        for _, n in ipairs(names) do list[#list + 1] = n end
    end)
    -- (the row's list is kept as the same table, so the trainer sees new files)
    for k = #sky.options, 1, -1 do sky.options[k] = nil end
    for k, v in ipairs(list) do sky.options[k] = v end
    return #list - 1
end
local nSkies = scanSkies()
llog("sky pictures: %d in %s%s", nSkies, SKY_DIR, skyFolder() and "" or " (no skies folder)")

local paramNames = nil
local function skyParams()
    if paramNames then return paramNames end
    paramNames = {}
    pcall(function()
        local e = StaticFindObject(SKY_MAT .. ":MaterialExpressionTextureSampleParameter2D_3")
        if valid(e) then paramNames.tex = e.ParameterName:ToString() end
    end)
    pcall(function()
        local e = StaticFindObject(SKY_MAT .. ":MaterialExpressionScalarParameter_0")
        if valid(e) then paramNames.scalar = e.ParameterName:ToString() end
    end)
    llog("sky material: picture %s, number %s", tostring(paramNames.tex), tostring(paramNames.scalar))
    return paramNames
end

local function loadPicture(file)
    if sky.tex[file] and valid(sky.tex[file]) then return sky.tex[file] end
    local krl = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
    if not valid(krl) then return nil end
    local path = skyPaths[file] or (SKY_DIR .. "\\" .. file)
    local t = nil
    -- (said before, in case loading it is what crashes the game: two pictures did)
    llog("sky picture %s: loading...", file)
    local ok, err = pcall(function() t = krl:ImportFileAsTexture2D(OK.getWorld(), path) end)
    local w, h = nil, nil
    if valid(t) then pcall(function() w = t:Blueprint_GetSizeX(); h = t:Blueprint_GetSizeY() end) end
    llog("sky picture %s: %s", file, valid(t) and string.format("loaded (%s x %s)", tostring(w), tostring(h)) or ("not loaded: " .. tostring(err)))
    sky.lastLoadAt = os.clock()
    -- (the game didn't know the mod still wanted the picture: it threw it away while it was
    -- still on the sky, and the next sky change went down. Each picture is put on the game's
    -- keep-alive list now and loaded only once; going back to one reuses it)
    if valid(t) then
        sky.tex[file] = t
        if state.keepObj then local okK = pcall(state.keepObj, t); if not okK then llog("sky picture %s: couldn't be kept alive", file) end end
    end
    return valid(t) and t or nil
end

-- the game's sky sphere(s) in this map
local function skySpheres()
    local out = {}
    -- the map's sky actor's own dome (its SkyDome part, which wears the game's day / night sky
    -- pictures): the search of every model part found nothing
    -- (its parts read through the engine: the property by name came back empty; the biggest
    -- model part is the dome)
    local found = {}
    for _, sd in ipairs(FindAllOf("BP_Tool_Skydome_C") or {}) do
        if valid(sd) then
            local best, br = nil, 0
            pcall(function()
                local cls = StaticFindObject("/Script/Engine.StaticMeshComponent")
                for _, c in ipairs(OK.arrayToList(sd:K2_GetComponentsByClass(cls)) or {}) do
                    if valid(c) then
                        local r = 0
                        pcall(function() r = c.Bounds.SphereRadius end)
                        if not (type(r) == "number" and r > 0) then pcall(function() r = c.StaticMesh:GetBounds().SphereRadius * c:K2_GetComponentScale().X end) end
                        found[#found + 1] = string.format("%s r=%.0f", OK.shortName(c) or "?", r or 0)
                        if (r or 0) > br then best, br = c, r end
                    end
                end
            end)
            if not valid(best) then pcall(function() local c = sd.SkyDome; if valid(c) then best = c end end) end
            if valid(best) then out[#out + 1] = best end
        end
    end
    if not state.skyPartsLogged then state.skyPartsLogged = true; llog("sky actor's model parts: %s", #found > 0 and table.concat(found, ", ") or "none found") end
    if #out > 0 then return out end
    local mesh = StaticFindObject(SKY_MESH)
    pcall(function()
        for _, c in ipairs(FindAllOf("StaticMeshComponent") or {}) do
            if valid(c) then
                local m = nil
                pcall(function() m = c.StaticMesh end)
                if valid(m) and ((valid(mesh) and OK.keyOf(m) == OK.keyOf(mesh)) or (OK.nameOf(m) or ""):find("Sky_Sphere", 1, true)) then out[#out + 1] = c end
            end
        end
    end)
    return out
end

local function skyBack()
    for _, ch in pairs(sky.changed) do
        if valid(ch.c) then
            pcall(function() ch.c:SetMaterial(0, ch.mat) end)
            if ch.rot then pcall(function() ch.c:K2_SetRelativeRotation(ch.rot, false, {}, true) end) end
        end
    end
    sky.changed = {}
    if valid(sky.made) then pcall(function() sky.made:K2_DestroyActor() end) end
    sky.made = nil
    for _, a in ipairs(sky.hidden) do if valid(a) then pcall(function() a:SetActorHiddenInGame(false) end) end end
    sky.hidden = {}
    sky.mids = {}
end

local function skyApply()
    -- (already showing a picture: only the picture is swapped on the same material copies -
    -- no materials put back and made again, nothing let go mid-frame. Taking the sky apart
    -- and building it again on every change is what kept going down)
    if sky.mode ~= "Game's own" and sky.shown and sky.shown ~= "Game's own" and sky.mids and #sky.mids > 0 then
        local allOk = true
        for _, m in ipairs(sky.mids) do if not valid(m) then allOk = false end end
        local pn = skyParams()
        if allOk and pn.tex then
            local tex = loadPicture(sky.mode)
            if not tex then return end
            for _, m in ipairs(sky.mids) do pcall(function() m:SetTextureParameterValue(FName(pn.tex), tex) end) end
            sky.shown = sky.mode
            llog("sky picture %s: swapped in on the same sky", sky.mode)
            sky.applyAt = os.clock()
            return
        end
    end
    skyBack()
    sky.shown = sky.mode
    if sky.mode == "Game's own" then llog("sky picture: the game's own sky") return end
    local tex = loadPicture(sky.mode)
    if not tex then return end
    local pn = skyParams()
    local base = StaticFindObject(SKY_MAT)
    sky.mids = {}
    local targets = skySpheres()
    local how = "the map's own sky dome"
    if #targets == 0 then
        -- none in this map: one of our own, very big, around the players, and the dynamic
        -- sky hidden while it's up (the game's sky sphere model if it's loaded, else the
        -- engine's plain sphere turned inside out so it's seen from within)
        local mesh = StaticFindObject(SKY_MESH)
        local inside = false
        if not valid(mesh) then mesh = StaticFindObject("/Engine/BasicShapes/Sphere.Sphere"); inside = true end
        local smCls = StaticFindObject("/Script/Engine.StaticMeshActor")
        if valid(mesh) and valid(smCls) then
            local a = nil
            pcall(function() a = OK.getWorld():SpawnActor(smCls, { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
            if valid(a) then
                local c = a.StaticMeshComponent
                pcall(function() c:SetMobility(2) end)
                pcall(function() c:SetStaticMesh(mesh) end)
                pcall(function() c:SetCollisionEnabled(0) end)
                pcall(function() c.CastShadow = false end)
                -- (as big as the sky: radius about 1,500 m... a guess, set by CFG.SKY_PICTURE_SCALE)
                local s = CFG.SKY_PICTURE_SCALE or 0
                if s <= 0 then
                    local r = 1
                    pcall(function() r = mesh:GetBounds().SphereRadius end)
                    s = (CFG.SKY_PICTURE_RADIUS or 400000) / math.max(1, r)
                end
                pcall(function() a:SetActorScale3D({ X = inside and -s or s, Y = s, Z = s }) end)
                sky.made = a
                targets = { c }
                how = string.format("a sky sphere of the mod's own (x%.0f)", s)
            end
        end
        local sd = FindFirstOf("BP_Tool_Skydome_C")
        if valid(sd) and valid(sky.made) and CFG.SKY_PICTURE_HIDE_DOME ~= false then
            pcall(function() sd:SetActorHiddenInGame(true) end)
            sky.hidden[#sky.hidden + 1] = sd
        end
    end
    if #targets == 0 then llog("sky picture: no sky sphere to put it on, and none could be made") return end
    local done = 0
    for _, c in ipairs(targets) do
        local old = nil
        pcall(function() old = c:GetMaterial(0) end)
        local rot = nil
        pcall(function() rot = c.RelativeRotation end)
        sky.changed[#sky.changed + 1] = { c = c, mat = old, rot = rot and { Pitch = rot.Pitch, Yaw = rot.Yaw, Roll = rot.Roll } or nil }
        local mid, err1, err2 = nil, nil, nil
        local okA, eA = pcall(function() mid = c:CreateDynamicMaterialInstance(0, valid(base) and base or old, FName("None")) end)
        if not okA then err1 = eA end
        -- (that came back with nothing on every sky sphere - the picture never showed: the
        -- copy made first, then put on, the way the cloak's see-through look does it)
        if not valid(mid) then
            local okB, eB = pcall(function()
                mid = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary"):CreateDynamicMaterialInstance(OK.getWorld(), valid(base) and base or old, FName("None"))
                c:SetMaterial(0, mid)
            end)
            if not okB then err2 = eB end
        end
        if not valid(mid) and not state.skyMidLogged then
            state.skyMidLogged = true
            llog("sky picture: no copy of the sky material could be made (%s / %s; base %s)", tostring(err1 or "nothing back"), tostring(err2 or "nothing back"), valid(base) and "found" or "not loaded")
        end
        if valid(mid) then
            if state.keepObj then pcall(state.keepObj, mid) end
            if pn.tex then pcall(function() mid:SetTextureParameterValue(FName(pn.tex), tex) end) end
            if pn.scalar then pcall(function() mid:SetScalarParameterValue(FName(pn.scalar), BRIGHT[sky.bright] or 1) end) end
            sky.mids[#sky.mids + 1] = mid
            done = done + 1
        end
    end
    llog("sky picture %s on %d sphere(s): %s", sky.mode, done, how)
    sky.applyAt = os.clock()
end

add({ key = "w_skypic", page = 4, label = "Sky picture (skies folder)", options = sky.options,
    get = function() return sky.mode end,
    -- (not loaded the moment the row changes: scrolling past five pictures loaded all five,
    -- one after another, and the game went down on the third or fourth. Only the one you
    -- stop on is loaded, once the row has been still a moment)
    set = function(v)
        sky.mode = v
        if not state.trainerOpen then local ok, err = pcall(skyApply); if not ok then llog("sky picture failed: %s", tostring(err)) end return end
        sky.pendingAt = os.clock() + (CFG.SKY_PICTURE_SETTLE or 1.2)
    end })
OK.addTickJob("skyPicSettle", 0.25, function()
    if not sky.pendingAt or os.clock() < sky.pendingAt then return end
    -- (and never two loads closer than a few seconds apart)
    if sky.lastLoadAt and os.clock() - sky.lastLoadAt < (CFG.SKY_PICTURE_GAP or 3) then return end
    sky.pendingAt = nil
    if sky.mode == sky.shown then return end
    local ok, err = pcall(skyApply)
    if not ok then llog("sky picture failed: %s", tostring(err)) end
end)
add({ key = "w_skypicbright", page = 4, label = "Sky picture brightness", options = { "Dim (x0.5)", "Normal", "Bright (x2)", "Glowing (x4)" },
    get = function() return sky.bright end,
    set = function(v)
        sky.bright = v
        local pn = skyParams()
        for _, m in ipairs(sky.mids or {}) do if valid(m) and pn.scalar then pcall(function() m:SetScalarParameterValue(FName(pn.scalar), BRIGHT[v] or 1) end) end end
    end })
add({ key = "w_skypicspin", page = 4, label = "Sky picture turning", options = { "Still", "Slow", "Fast" },
    get = function() return sky.spin end,
    set = function(v) sky.spin = v end })

OK.addTickJob("skyPicture", 0.1, function()
    if sky.mode == "Game's own" then return end
    -- our own sphere stays centred on the first player
    if valid(sky.made) then
        pcall(function()
            local pc = OK.player1Controller()
            local l = pc.PlayerCameraManager:GetCameraLocation()
            sky.made:K2_SetActorLocation({ X = l.X, Y = l.Y, Z = l.Z }, false, {}, true)
        end)
    end
    -- the sky actor swaps its own sky material back with the time of day: put ours back on
    if os.clock() - (sky.checkAt or 0) > 2 then
        sky.checkAt = os.clock()
        for k, ch in ipairs(sky.changed) do
            local m = sky.mids and sky.mids[k]
            if valid(ch.c) and valid(m) then
                local cur = nil
                pcall(function() cur = ch.c:GetMaterial(0) end)
                if cur and OK.keyOf(cur) ~= OK.keyOf(m) then pcall(function() ch.c:SetMaterial(0, m) end) end
            end
        end
    end
    local sp = SPIN[sky.spin] or 0
    if sp > 0 then
        for _, ch in ipairs(sky.changed) do
            if valid(ch.c) then pcall(function() ch.c:K2_AddRelativeRotation({ Pitch = 0, Yaw = sp * 0.1, Roll = 0 }, false, {}, true) end) end
        end
    end
end)

OK.onWorldChange(function()
    sky.changed, sky.hidden, sky.made, sky.mids = {}, {}, nil, {}
    scanSkies()
    -- (a picture belongs to the map it was put up in: it came along to the mothership and
    -- into the next mission. A new map starts with its own sky)
    if sky.mode ~= "Game's own" then llog("sky picture %s left behind with the old map", sky.mode) end
    sky.mode, sky.shown, sky.pendingAt = "Game's own", nil, nil
end)

------------------------------------------------------------------------------------------
-- The real mothership in the sky: the game's own model of it (the one in the main menu),
-- hung far off over the map - as sharp as anything else in the game, unlike a picture.
------------------------------------------------------------------------------------------
;(function()
    local MS = "/Game/Meshes/Mothership/Mothership_Exterior.Mothership_Exterior"
    if state.bankAdd then pcall(state.bankAdd, MS) end
    local M = { mode = "Off", a = nil }
    local PLACES = {
        -- distance (m), height (m), how big across (m), angle round from the map's north
        ["High overhead"] = { 600, 900, 900, 30 },
        ["Over the horizon"] = { 2500, 450, 1400, 210 },
        ["Hovering close"] = { 350, 320, 450, 120 },
    }
    local function remove()
        if valid(M.a) then pcall(function() M.a:K2_DestroyActor() end) end
        M.a = nil
    end
    local function place()
        remove()
        local p = PLACES[M.mode]
        if not p then return end
        -- (not inside the mothership itself, nor the menus)
        local wn = ""
        pcall(function() wn = OK.getWorld():GetFullName() end)
        if wn:find("Mothership", 1, true) or wn:find("Menu", 1, true) then return end
        local mesh = StaticFindObject(MS)
        if not valid(mesh) then pcall(function() LoadAsset(MS) end); mesh = StaticFindObject(MS) end
        if not valid(mesh) then llog("mothership in the sky: its model isn't loaded (start from the main menu)") return end
        local pc = OK.player1Controller()
        local pawn = valid(pc) and OK.getPawn(pc)
        local c0 = { X = 0, Y = 0, Z = 0 }
        pcall(function() local l = pawn:K2_GetActorLocation(); c0 = { X = l.X, Y = l.Y, Z = l.Z } end)
        -- (kept out of the sun: in front of it, it washed out pink and see-through)
        local deg = p[4]
        pcall(function()
            local sun = FindFirstOf("DirectionalLight")
            local yaw = sun:K2_GetActorRotation().Yaw
            local sunAz = (yaw + 180) % 360
            local off = ((deg - sunAz + 540) % 360) - 180
            if math.abs(off) < (CFG.SKY_MOTHERSHIP_SUN_GAP or 70) then deg = sunAz + (off >= 0 and 1 or -1) * (CFG.SKY_MOTHERSHIP_SUN_GAP or 70) + 40 end
        end)
        local ang = math.rad(deg)
        local at = { X = c0.X + math.cos(ang) * p[1] * 100, Y = c0.Y + math.sin(ang) * p[1] * 100, Z = c0.Z + p[2] * 100 }
        local cls = StaticFindObject("/Script/Engine.StaticMeshActor")
        local a = nil
        pcall(function() a = OK.getWorld():SpawnActor(cls, at, { Pitch = 0, Yaw = math.deg(ang) + 180, Roll = 0 }) end)
        if not valid(a) then llog("mothership in the sky: couldn't be made") return end
        local r = 1
        pcall(function() r = mesh:GetBounds().SphereRadius end)
        local sc = (p[3] * 100 / 2) / math.max(1, r)
        pcall(function()
            local c = a.StaticMeshComponent
            c:SetMobility(2)
            c:SetStaticMesh(mesh)
            c:SetCollisionEnabled(0)
            c:SetCastShadow(false)
            -- (never culled for being far away)
            c.LDMaxDrawDistance = 0
            c.CachedMaxDrawDistance = 0
            c.bNeverDistanceCull = true
            a:SetActorScale3D({ X = sc, Y = sc, Z = sc })
        end)
        M.a = a
        llog("mothership in the sky: %s (%.0f m off, %.0f m up, model radius %.0f cm, scale %.1f)", M.mode, p[1], p[2], r, sc)
    end
    add({ key = "w_mothership", page = 4, label = "The real mothership in the sky", options = { "Off", "High overhead", "Hovering close", "Over the horizon" },
        get = function() return M.mode end,
        set = function(v) M.mode = v; local ok, e = pcall(place); if not ok then llog("mothership in the sky failed: %s", tostring(e)) end end })
    -- (a slow turn, like it's holding station)
    -- (every frame, by the time passed: ten steps a second looked choppy)
    OK.addTickJob("skyMothership", 0.0, function()
        if not valid(M.a) then M.last = nil return end
        local now = os.clock()
        local dt = math.min(0.1, now - (M.last or now))
        M.last = now
        pcall(function() local r = M.a:K2_GetActorRotation(); M.a:K2_SetActorRotation({ Pitch = 0, Yaw = r.Yaw + (CFG.SKY_MOTHERSHIP_TURN or 1.5) * dt, Roll = 0 }, false) end)
    end)
    OK.onWorldChange(function()
        M.a = nil
        if M.mode ~= "Off" then OK.later(6, "skyMothershipAgain", function() pcall(place) end) end
    end)
end)()

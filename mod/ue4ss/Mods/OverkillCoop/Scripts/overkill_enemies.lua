--[[
    Third Eye Decalcified Co-op - the mod's own enemies, shared (build 327)

    THE PAUSE: the planes, bombers, helicopter and dragon the mod adds kept flying and shooting
    while the trainer was open, and while the game's people were frozen with bullet time. They
    now go by an enemy clock of their own (state.enemyNow) that stops while the trainer is
    open or bullet time is on "Frozen (filming)", and runs slow with bullet time's slower
    settings. Their sounds pause with them.

    THEIR SOUNDS: state.enemySound plays one of the game's own sounds at a spot, fading with
    distance (the game's vehicle fall-off); state.enemyLoop keeps a sound riding on an enemy,
    paused with the pause and gone with the enemy.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local E = { t = 0, last = nil, loops = {} }

-- (bullet time's speed: set by the bullet time row, 1 when it's off)
state.aiTimeScale = state.aiTimeScale or 1
function state.enemyPaused()
    if state.trainerOpen and CFG.ENEMY_PAUSE_IN_TRAINER ~= false then return true end
    return (state.aiTimeScale or 1) <= 0
end
-- the enemy clock: seconds that pass only while they aren't paused (called every frame by
-- each enemy's own job; a long gap - a load, a hitch - counts as at most a quarter second)
function state.enemyNow()
    local c = os.clock()
    if E.last then
        local d = c - E.last
        if d > 0 then
            d = math.min(d, 0.25)
            if not state.enemyPaused() then E.t = E.t + d * math.max(0, math.min(1, state.aiTimeScale or 1)) end
        end
    end
    E.last = c
    return E.t
end

local ATT = "/Game/Audio/Attenuation/SAttenuation_Vehicle.SAttenuation_Vehicle"
local function asset(p)
    local a = StaticFindObject(p)
    if not valid(a) then pcall(function() LoadAsset(p) end); a = StaticFindObject(p) end
    return valid(a) and a or nil
end
local said = {}
local function once(k, fmt, ...) if not said[k] then said[k] = true; log(fmt, ...) end end
-- one sound at a spot (path to the game's sound), fading with distance
function state.enemySound(path, at, vol, pitch)
    local s = asset(path)
    if not s then once("miss" .. path, "Enemy sound missing: %s", path); return nil end
    local gs = OK.getStatics()
    local att = asset(ATT)
    local ok, c = pcall(function() return gs:SpawnSoundAtLocation(OK.getWorld(), s, at, { Pitch = 0, Yaw = 0, Roll = 0 }, vol or 1, pitch or 1, 0, att, nil, true) end)
    if ok and valid(c) then return c end
    pcall(function() gs:PlaySoundAtLocation(OK.getWorld(), s, at, { Pitch = 0, Yaw = 0, Roll = 0 }, vol or 1, pitch or 1, 0, att, nil, nil) end)
    return nil
end
-- a sound riding on an enemy (its actor), kept going and paused with the pause
function state.enemyLoop(path, actor, vol, pitch)
    local s = asset(path)
    if not (s and valid(actor)) then once("loopmiss" .. path, "Enemy sound missing: %s", path); return nil end
    local c = nil
    pcall(function()
        c = OK.getStatics():SpawnSoundAttached(s, actor:K2_GetRootComponent(), FName("None"), { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, 0, false, vol or 1, pitch or 1, 0, asset(ATT), nil, false)
    end)
    if valid(c) then E.loops[#E.loops + 1] = { c = c, a = actor, vol = vol or 1 } end
    return valid(c) and c or nil
end
-- (loops: paused while the enemies are, gone with their enemy)
OK.addTickJob("enemyLoops", 0.1, function()
    if #E.loops == 0 then return end
    local p = state.enemyPaused()
    for i = #E.loops, 1, -1 do
        local l = E.loops[i]
        if not (valid(l.c) and valid(l.a)) then
            if valid(l.c) then pcall(function() l.c:Stop() end) end
            table.remove(E.loops, i)
        elseif p ~= l.paused then
            l.paused = p
            local ok = pcall(function() l.c:SetPaused(p) end)
            if not ok then pcall(function() l.c:SetVolumeMultiplier(p and 0 or l.vol) end) end
        end
    end
end)
OK.onWorldChange(function() E.loops = {} end)

-- THE PLANES' WHEELS (a look, nothing changed): the jets and bombers fly as the game's own
-- plane models, wheels down. Whether the wheels are a part of their own (a paint slot or a
-- section that could be hidden), and whether the game lets the mod read the model's shape
-- (to make a wheel-less copy), is written to the log once each model is in memory.
local PLANES = { "/Game/Meshes/Vehicles/Military_Jet.Military_Jet", "/Game/Meshes/Vehicles/Big_Airplane.Big_Airplane" }
local probed = {}
OK.addTickJob("planeProbe", 5.0, function()
    if CFG.PLANE_PROBE == false then return end
    for _, p in ipairs(PLANES) do
        if not probed[p] then
            local m = StaticFindObject(p)
            if valid(m) then
                probed[p] = true
                local out = {}
                pcall(function() out[#out + 1] = "sections " .. tostring(m:GetNumSections(0)) end)
                pcall(function() out[#out + 1] = "LODs " .. tostring(m:GetNumLODs()) end)
                pcall(function()
                    local mats = m.StaticMaterials
                    for i = 1, mats:GetArrayNum() do
                        local sm = mats[i]
                        local slot, mat = "?", "?"
                        pcall(function() slot = sm.MaterialSlotName:ToString() end)
                        pcall(function() mat = OK.shortName(sm.MaterialInterface) or "?" end)
                        out[#out + 1] = string.format("slot %d %s = %s", i - 1, slot, mat)
                    end
                end)
                pcall(function() local b = m:GetBounds(); out[#out + 1] = string.format("size %.0f x %.0f x %.0f m", b.BoxExtent.X / 50, b.BoxExtent.Y / 50, b.BoxExtent.Z / 50) end)
                local verts = -1
                pcall(function()
                    local v, t, n, uv, tg = {}, {}, {}, {}, {}
                    StaticFindObject("/Script/ProceduralMeshComponent.Default__KismetProceduralMeshLibrary"):GetSectionFromStaticMesh(m, 0, 0, v, t, n, uv, tg)
                    verts = #v
                end)
                out[#out + 1] = verts > 0 and ("shape readable (" .. verts .. " points in section 0)") or "shape NOT readable by the mod"
                log("Plane model %s: %s", p:match("[^/.]+$") or p, table.concat(out, "; "))
            end
        end
    end
end)

--[[
  WATER LEVEL (build 340) - World page, off by default

  Keaton: "we are learning a lot about flooding to be able to create a world setting of water
  level up down for specific heights of a (floor is lava type mode". The map's own water is laid
  out flat at one height - a level, like a sea - in a carpet of tiles that follows the players
  (CFG.WATER_TILE 200 m, CFG.WATER_GRID 12 x 12 = 2.4 km across), so wherever you go the low
  ground is under water and only the high ground is safe. The height is set from the ground
  under Player 1 when it's switched on: fixed (1, 2, 4 or 8 m) or rising and falling between
  0 and 6 m at the speed picked. Standing in it hurts Crypto (CFG.WATER_DAMAGE, 8 every half
  second) the way the dragon's flood does; people aren't hurt (CFG.WATER_HURTS_PEOPLE is for
  later). Gone when every player is down, and with the map.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid

local W = { mode = "Off", speed = "Medium (90 s up and down)" }
-- (build 345, Keaton: "too high, didn't go down, didn't cover the whole world". The level is
-- now measured from the street - the lowest ground in a ring round Player 1, not the roof he
-- stood on - the heights are lower, the rise is 0 to 6 m, and the carpet is 2.4 km across)
local MODES = { "Off", "Fixed: 1 m", "Fixed: 2 m", "Fixed: 4 m", "Fixed: 8 m", "Rising and falling (0 to 6 m)" }
local SPEEDS = { ["Slow (3 min up and down)"] = 180, ["Medium (90 s up and down)"] = 90, ["Fast (40 s up and down)"] = 40 }
local SPEED_LIST = { "Slow (3 min up and down)", "Medium (90 s up and down)", "Fast (40 s up and down)" }

local function players()
    local out = {}
    for _, pc in ipairs(state.allPCs and state.allPCs() or {}) do
        local p = valid(pc) and OK.getPawn(pc) or nil
        local ok, l = pcall(function() return p:K2_GetActorLocation() end)
        if valid(p) and ok and l then out[#out + 1] = { p = p, l = l } end
    end
    return out
end
local function groundZ(x, y, z)
    local gz = nil
    pcall(function()
        local hit = {}
        local ks = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        local ok = ks:LineTraceSingle(OK.getWorld(), { X = x, Y = y, Z = z + 3000 }, { X = x, Y = y, Z = z - 5000 }, 0, false, {}, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        local hp = ok and (hit.ImpactPoint or hit.Location)
        if hp and type(hp.Z) == "number" then gz = hp.Z end
    end)
    return gz
end
local function waterSurface()
    local src = nil
    pcall(function()
        local wm = FindFirstOf("BFGGameState"):GetWaterManager()
        wm.m_oWaterActorCache:ForEach(function(k, v)
            if src then return end
            local okV, e = pcall(function() return v:get() end)
            e = okV and e or v
            pcall(function()
                for i = 1, e.aMeshes:GetArrayNum() do
                    local m = e.aMeshes[i].pMesh
                    if valid(m) and not src then src = m end
                end
            end)
        end)
    end)
    return src
end

local function clear(why)
    for _, t in ipairs(W.tiles or {}) do if valid(t) then pcall(function() t:K2_DestroyActor() end) end end
    if W.tiles and #W.tiles > 0 then log("Water level: taken away (%s)", why) end
    W.tiles, W.base, W.cx, W.cy = nil, nil, nil, nil
end
OK.onWorldChange(function() W.tiles, W.base, W.cx, W.cy, W.flood = nil, nil, nil, nil, nil end)
if state.onPlayersDown then state.onPlayersDown("water level", function() if W.tiles then clear("every player is down"); W.waitUp = true end end) end

local function build()
    local ps = players()
    if #ps == 0 then return false end
    local src = waterSurface()
    if not src then log("Water level: no water on this map to copy - only the damage"); W.tiles = {} end
    -- the street: the lowest ground under Player 1 and in a ring 15 and 30 m round him
    local low = groundZ(ps[1].l.X, ps[1].l.Y, ps[1].l.Z)
    for _, r in ipairs({ 1500, 3000 }) do
        for k = 0, 7 do
            local a = k * math.pi / 4
            local g = groundZ(ps[1].l.X + math.cos(a) * r, ps[1].l.Y + math.sin(a) * r, ps[1].l.Z)
            if g and (not low or g < low) then low = g end
        end
    end
    W.base = low or (ps[1].l.Z - 90)
    W.t0 = os.clock()
    if not src then return true end
    local T, G = CFG.WATER_TILE or 20000, CFG.WATER_GRID or 12
    W.T, W.G = T, G
    local ok = pcall(function()
        W.mesh, W.mat = src.StaticMesh, src:GetMaterial(0)
        local b = src.StaticMesh:GetBounds()
        local o, e = b.Origin, b.BoxExtent
        local sx, sy = T * 1.04 / math.max(1, 2 * e.X), T * 1.04 / math.max(1, 2 * e.Y)
        local sz = math.min(1, 10 / math.max(1, 2 * e.Z))
        W.scale = { X = sx, Y = sy, Z = sz }
        W.off = { X = -o.X * sx, Y = -o.Y * sy, Z = -(o.Z + e.Z) * sz }
        -- (build 363, Keaton: the water "appears in circles not one solid plane" - the map's water
        -- piece is round, so its tiles left gaps between them. The map's water look now goes on
        -- the engine's flat square, 1 m across, laid edge to edge. CFG.WATER_PLANE = false: the
        -- map's own piece as before)
        if CFG.WATER_PLANE ~= false then
            local plane = StaticFindObject("/Engine/BasicShapes/Plane.Plane")
            if not valid(plane) then pcall(function() LoadAsset("/Engine/BasicShapes/Plane.Plane") end); plane = StaticFindObject("/Engine/BasicShapes/Plane.Plane") end
            if valid(plane) then
                W.mesh = plane
                W.scale = { X = T * 1.01 / 100, Y = T * 1.01 / 100, Z = 1 }
                W.off = { X = 0, Y = 0, Z = 0 }
                W.square = true
            end
        end
    end)
    W.tiles = {}
    if not ok then log("Water level: the water surface couldn't be read - only the damage"); return true end
    local cls = StaticFindObject("/Script/Engine.StaticMeshActor")
    for _ = 1, G * G do
        local a = nil
        pcall(function()
            a = OK.getWorld():SpawnActor(cls, { X = 0, Y = 0, Z = -100000 }, { Pitch = 0, Yaw = 0, Roll = 0 })
            local sm = a.StaticMeshComponent
            sm:SetMobility(2)
            sm:SetStaticMesh(W.mesh)
            if valid(W.mat) then state.setMat(sm, 0, W.mat) end
            sm:SetCollisionEnabled(0)
            sm:SetCastShadow(false)
            a:SetActorScale3D(W.scale)
        end)
        if valid(a) then W.tiles[#W.tiles + 1] = a end
    end
    log("Water level: %s, %d tiles of the map's water%s (%.0f m across), from %.0f", W.flood and "the dragon's flood" or W.mode, #W.tiles, W.square and " on flat squares" or "", G * T / 100, W.base)
    return true
end

-- (build 363: the dragon's flood uses this sheet - flat at street height - when the World
-- page's own water level is Off; it rises to the flood's depth and goes with the dragon)
function state.waterFlood(depth, secs)
    W.flood = { depth = depth or 120, secs = secs or 15, t0 = os.clock() }
    log("Water level: the dragon's flood (%.1f m)", (depth or 120) / 100)
end
function state.waterFloodOff()
    if not W.flood then return end
    W.flood = nil
    if W.mode == "Off" then clear("the dragon's flood is over") end
end
local function levelNow()
    if W.mode == "Off" and W.flood then
        return W.base - 60 + W.flood.depth * math.min(1, (os.clock() - W.flood.t0) / W.flood.secs)
    end
    local h = tonumber(W.mode:match("Fixed: (%d+) m"))
    if h then return W.base + h * 100 end
    local per = SPEEDS[W.speed] or 90
    local t = os.clock() - (W.t0 or os.clock())
    return W.base - 50 + ((CFG.WATER_MAX or 600) + 50) * (0.5 - 0.5 * math.cos(t / per * 2 * math.pi))
end

OK.addTickJob("waterLevel", 0.1, function()
    if (W.mode == "Off" and not W.flood) or not state.inLiveMap then return end
    if state.deathHold and state.deathHold() then return end
    if not W.tiles then
        if W.waitUp then W.waitUp = false end
        if not build() then return end
    end
    local z = levelNow()
    if W.T and #W.tiles > 0 then
        -- the carpet's middle: the players' middle, to a whole tile; all of it at the level
        local ps = players()
        if #ps > 0 then
            local x, y = 0, 0
            for _, p in ipairs(ps) do x, y = x + p.l.X, y + p.l.Y end
            local cx = math.floor(x / #ps / W.T + 0.5) * W.T
            local cy = math.floor(y / #ps / W.T + 0.5) * W.T
            if cx ~= W.cx or cy ~= W.cy or math.abs(z - (W.z or -1e9)) > 8 then
                W.cx, W.cy, W.z = cx, cy, z
                for k, a in ipairs(W.tiles) do
                    local ix, iy = (k - 1) % W.G, math.floor((k - 1) / W.G)
                    local tx = cx + (ix - (W.G - 1) / 2) * W.T
                    local ty = cy + (iy - (W.G - 1) / 2) * W.T
                    pcall(function() a:K2_SetActorLocation({ X = tx + W.off.X, Y = ty + W.off.Y, Z = z + W.off.Z }, false, {}, true) end)
                end
            end
        end
    end
    -- in it: hurt (Crypto, as the flood does)
    if os.clock() < (W.dmgAt or 0) then return end
    W.dmgAt = os.clock() + 0.5
    if CFG.WATER_DAMAGE == 0 then return end
    local wdt = nil
    pcall(function() wdt = FindFirstOf("BFGGameState").m_pWaterDamageType end)
    if not valid(wdt) then pcall(function() wdt = StaticFindObject("/Game/Blueprints/DamageTypes/BP_DamageType_Environment_Water.BP_DamageType_Environment_Water_C") end) end
    for i, pl in ipairs(players()) do
        local feet = pl.l.Z - 90
        pcall(function() feet = pl.l.Z - pl.p.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
        if feet < z - 30 and not (state.cantHurt and state.cantHurt(pl.p)) then
            if not W.toldIn then W.toldIn = true; log("Water level: P%d is in the water", i) end
            local amt = CFG.WATER_DAMAGE or 8
            local done = false
            pcall(function()
                local dc = OK.subObj(pl.p, "m_pDamageComponent")
                if dc and valid(wdt) then dc:ApplyAndReportDamage(pl.p, amt, state.ctrlOf and state.ctrlOf(pl.p) or nil, pl.p, wdt, true); done = true end
            end)
            if not done and state.gameDamage then pcall(state.gameDamage, pl.p, amt, pl.p) end
        end
    end
end)

state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "w_waterlevel", page = 4,
    label = "Water level (the floor is lava): the map's water over the low ground at one height, from where Player 1 stands",
    options = MODES,
    get = function() return W.mode end,
    set = function(v)
        if v ~= W.mode then clear("switched") end
        if v ~= "Off" then W.flood = nil end
        W.mode = v
        log("Trainer: water level %s", v)
    end }
state.trainerExtras[#state.trainerExtras + 1] = { key = "w_waterspeed", page = 4,
    label = "Water level: how fast it rises and falls",
    options = SPEED_LIST,
    get = function() return W.speed end,
    set = function(v) W.speed = v; log("Trainer: water level speed %s", v) end }

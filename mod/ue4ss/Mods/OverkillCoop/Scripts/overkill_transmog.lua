--[[
  TRANSMOG OUR VEHICLES (build 353) - Keaton: transmogrify the modded vehicles into ammo.

  The game's Transmogrify only knows the game's own things: our helicopter, Majestic saucer,
  dragon and planes are the mod's shapes. While a player's Transmogrify link is up
  (BP_Transmog_Link_C in the world) and their aim is on one of ours within
  CFG.TRANSMOG_REACH (60 m) for CFG.TRANSMOG_SECONDS (1.5 s), it is destroyed through its own
  damage path (as a shot that ended on it), and ammo drops where it was: a copy of an ammo pickup
  the game already has in the level (Disintegrator, Ion Detonator, saucer ammo), CFG.TRANSMOG_AMMO
  (3) of them. If the level has no ammo pickup to copy, it says so and drops none.
  CFG.TRANSMOG_OURS = false turns it off.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function tlog(fmt, ...) log("Transmog: " .. fmt, ...) end

local AMMO = { "BP_ItemIonDetonatorAmmo_C", "BP_ItemDisintegratorRayAmmo_C", "BP_ItemSaucerDeconstructorAmmo_C", "BP_ItemSaucerSonicBoomAmmo_C" }
local ammoCls = {}     -- [name] = class, once one was seen
local aim = {}         -- [slot] = { key, t }
local logged = false

local function ammoClasses()
    local out = {}
    for _, n in ipairs(AMMO) do
        local c = ammoCls[n]
        if not valid(c) then
            c = nil
            pcall(function() local a = FindFirstOf(n); if valid(a) then c = a:GetClass() end end)
            ammoCls[n] = c
        end
        if valid(c) then out[#out + 1] = c end
    end
    return out
end

local function dropAmmo(at)
    local list = ammoClasses()
    if #list == 0 then
        tlog("no ammo pickup in this level to copy - none dropped")
        if state.toast then pcall(state.toast, "Transmogrified (no ammo pickups in this level to copy)", 3) end
        return 0
    end
    local n = 0
    for k = 1, (CFG.TRANSMOG_AMMO or 3) do
        local cls = list[(k - 1) % #list + 1]
        local a = (k - 1) * 2.1
        local p = { X = at.X + math.cos(a) * 180, Y = at.Y + math.sin(a) * 180, Z = at.Z + 80 }
        local ok = pcall(function() OK.getWorld():SpawnActor(cls, p, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
        if ok then n = n + 1 end
    end
    tlog("dropped %d ammo", n)
    return n
end

local KSL = nil
local function groundAt(l)
    KSL = KSL or StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    local g = nil
    pcall(function()
        local hit = {}
        if KSL:LineTraceSingleForObjects(OK.getWorld(), { X = l.X, Y = l.Y, Z = l.Z + 100 }, { X = l.X, Y = l.Y, Z = l.Z - 30000 }, { 0 }, false, {}, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0) then
            local h = hit.ImpactPoint or hit.Location
            if h and type(h.Z) == "number" then g = h.Z end
        end
    end)
    return g and { X = l.X, Y = l.Y, Z = g } or l
end

-- what of ours is on this player's aim line: the one closest to the line
local function aimedOurs(pc)
    local eye, f = nil, nil
    pcall(function()
        local cm = pc.PlayerCameraManager
        eye = cm:GetCameraLocation()
        local r = cm:GetCameraRotation()
        local cp = math.cos(math.rad(r.Pitch))
        f = { X = cp * math.cos(math.rad(r.Yaw)), Y = cp * math.sin(math.rad(r.Yaw)), Z = math.sin(math.rad(r.Pitch)) }
    end)
    if not (eye and f) then return nil end
    local best, bs = nil, nil
    for kind, fn in pairs(state.ourEnemies or {}) do
        local ok, list = pcall(fn)
        if ok and type(list) == "table" then
            for k, e in ipairs(list) do
                local l = e.l
                if l then
                    local wx, wy, wz = l.X - eye.X, l.Y - eye.Y, l.Z - eye.Z
                    local t = wx * f.X + wy * f.Y + wz * f.Z
                    if t > 0 and t < (CFG.TRANSMOG_REACH or 6000) then
                        local px, py, pz = wx - f.X * t, wy - f.Y * t, wz - f.Z * t
                        local off = math.sqrt(px * px + py * py + pz * pz)
                        if off < (CFG.TRANSMOG_WIDTH or 700) and (not bs or off < bs) then best, bs = { kind = kind, k = k, e = e }, off end
                    end
                end
            end
        end
    end
    return best
end

local function finish(i, hit)
    local at = hit.e.l
    local okD = false
    if hit.kind == "planes" then
        -- (the planes are the game's own characters: the game's damage)
        local J = state.area42J
        local jet = nil
        for _, j in ipairs((J and J.jets) or {}) do
            if j.at and math.abs(j.at.X - at.X) + math.abs(j.at.Y - at.Y) < 1 then jet = j break end
        end
        if jet and valid(jet.a) and state.gameDamage then okD = pcall(state.gameDamage, jet.a, 100000) end
    else
        local fn = state.shotWatch and state.shotWatch[hit.kind]
        if fn then
            okD = pcall(fn, { mine = true, at = { X = at.X, Y = at.Y, Z = at.Z }, n = "Transmogrify" }, function() return CFG.TRANSMOG_DAMAGE or 100000 end)
        end
    end
    tlog("P%d transmogrified %s (%s)", i, hit.e.n or hit.kind, okD and "destroyed" or "couldn't hurt it")
    if okD then dropAmmo(groundAt(at)) end
end

OK.addTickJob("transmogOurs", 0.2, function()
    if CFG.TRANSMOG_OURS == false or not state.ourEnemies or next(state.ourEnemies) == nil then return end
    local link = nil
    pcall(function() link = FindFirstOf("BP_Transmog_Link_C") end)
    if not valid(link) then aim = {} return end
    local who = nil
    pcall(function() who = link:GetOwner() end)
    for i, pc in ipairs(state.allPCs and state.allPCs() or {}) do
        local pawn = valid(pc) and OK.getPawn(pc)
        local mine = valid(pawn) and (not valid(who) or OK.keyOf(who) == OK.keyOf(pawn) or OK.keyOf(who) == OK.keyOf(pc))
        local hit = mine and aimedOurs(pc) or nil
        if not hit then aim[i] = nil
        else
            local key = hit.kind .. "#" .. hit.k
            local a = aim[i]
            if not a or a.key ~= key then aim[i] = { key = key, t = 0 }; a = aim[i] end
            a.t = a.t + 0.2
            if not logged then logged = true; tlog("P%d's Transmogrify is on %s", i, hit.e.n or hit.kind) end
            if a.t >= (CFG.TRANSMOG_SECONDS or 1.5) then
                aim[i] = nil
                pcall(finish, i, hit)
            end
        end
    end
end)
OK.onWorldChange(function() aim = {}; ammoCls = {} end)
tlog("ready")

--[[
    Third Eye Decalcified Co-op - TEST: the seven-headed dragon (Trainer > Test run, off)

    A first working version, made of the engine's own plain shapes (balls and rods) in red,
    until the dragon's own model parts are ready: a coiled body, seven necks swaying with a
    head and an opening jaw on each, and a tail whose tip flings falling stars.
      - The heads turn towards the nearest player.
      - Falling stars: every few seconds a heavy shell (the game's own tank shell, so its own
        blast and damage) arcs from the tail tip down near a player.
      - It can be shot: players' shots that end on its body or heads take off its health;
        at nothing it blows up, head by head, and is gone.
      - "Dragon + flood": water rises round it. The game's own water is tried first: one of
        the map's water surfaces is copied, laid round the dragon and handed to the game's
        water manager, so the game itself should count Crypto as in water (and water is
        deadly to him). Whether the game takes it is logged. If it doesn't, or the map has
        no water to copy, the mod does the drowning itself: a player whose feet are under
        the surface takes damage of the game's own water kind.
    Cost: only the necks, heads and tail move (20 and 10 times a second), and what it costs
    is logged every 30 s ("Dragon:" lines), to see what a full model would cost in co-op.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local DR = nil
local said = 0
local function dlog(fmt, ...) if said < 120 then said = said + 1; log("Dragon: " .. fmt, ...) end end
local SPH, CYL = "/Engine/BasicShapes/Sphere.Sphere", "/Engine/BasicShapes/Cylinder.Cylinder"
local STAR = "/Game/Blueprints/Projectiles/BP_ProjectileBullet_Tank.BP_ProjectileBullet_Tank_C"
local BOOM = "/Game/VFX/PFX/Destructions/Vehicle/PFX_explosion_military_truck_01.PFX_explosion_military_truck_01"
if state.bankAdd then pcall(state.bankAdd, STAR); pcall(state.bankAdd, BOOM) end

local function locOf(a) local ok, l = pcall(function() return a:K2_GetActorLocation() end); return ok and l or nil end
local function players()
    local out = {}
    for _, pc in ipairs(state.allPCs and state.allPCs() or {}) do
        local p = valid(pc) and OK.getPawn(pc) or nil
        local l = valid(p) and locOf(p)
        if l then out[#out + 1] = { p = p, l = l } end
    end
    return out
end
local function groundZ(x, y, z, ignore)
    local gz = nil
    pcall(function()
        local hit = {}
        local ks = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        local ok = ks:LineTraceSingle(OK.getWorld(), { X = x, Y = y, Z = z + 3000 }, { X = x, Y = y, Z = z - 5000 }, 0, false, ignore or {}, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        local hp = ok and (hit.ImpactPoint or hit.Location)
        if hp and type(hp.Z) == "number" then gz = hp.Z end
    end)
    return gz
end

-- a plain shape in the dragon's red (the engine's basic material, its colour set)
local red = nil
local function piece(path, s)
    local mesh, cls = StaticFindObject(path), StaticFindObject("/Script/Engine.StaticMeshActor")
    if not (valid(mesh) and valid(cls)) then return nil end
    local a = nil
    pcall(function() a = OK.getWorld():SpawnActor(cls, { X = 0, Y = 0, Z = -100000 }, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
    if not valid(a) then return nil end
    pcall(function()
        local c = a.StaticMeshComponent
        c:SetMobility(2)
        c:SetStaticMesh(mesh)
        c:SetCastShadow(true)
        -- (solid, so shots stop on it; people bump into it)
        c:SetCollisionProfileName(FName("BlockAllDynamic"), true)
        local mid = c:CreateDynamicMaterialInstance(0, nil, FName("None"))
        if valid(mid) then
            mid:SetVectorParameterValue(FName("Color"), CFG.DRAGON_COLOR or { R = 0.55, G = 0.02, B = 0.02, A = 1 })
            red = red or mid
        end
    end)
    pcall(function() a:SetActorScale3D({ X = s, Y = s, Z = s }) end)
    DR.parts[#DR.parts + 1] = a
    return a
end
local function put(a, p, rot, sc)
    if not valid(a) then return end
    DR.calls = DR.calls + 1
    pcall(function()
        a:K2_SetActorLocationAndRotation(p, rot or { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true)
        if sc then a:SetActorScale3D(sc) end
    end)
end

------------------------------------------------------------------------------- the flood
-- the game's water: its water manager keeps the map's water surfaces (static mesh parts)
local function waterManager()
    local wm = nil
    pcall(function() wm = FindFirstOf("BFGGameState"):GetWaterManager() end)
    if not valid(wm) then pcall(function() wm = FindFirstOf("BFGWaterManager") end) end
    return valid(wm) and wm or nil
end
local function waterMeshes(wm)
    local list = {}
    pcall(function()
        wm.m_oWaterActorCache:ForEach(function(k, v)
            local okV, e = pcall(function() return v:get() end)
            e = okV and e or v
            pcall(function()
                for i = 1, e.aMeshes:GetArrayNum() do
                    local m = e.aMeshes[i].pMesh
                    if valid(m) then list[#list + 1] = m end
                end
            end)
        end)
    end)
    return list
end
local function waterDamageType()
    local dt = nil
    pcall(function() dt = FindFirstOf("BFGGameState").m_pWaterDamageType end)
    if not valid(dt) then pcall(function() dt = StaticFindObject("/Game/Blueprints/DamageTypes/BP_DamageType_Environment_Water.BP_DamageType_Environment_Water_C") end) end
    return valid(dt) and dt or nil
end
local function floodStart(c)
    local F = { at = c, base = (groundZ(c.X, c.Y, c.Z) or c.Z) - 60, t0 = os.clock(), how = "the mod's own" }
    DR.flood = F
    local wm = waterManager()
    local meshes = wm and waterMeshes(wm) or {}
    dlog("flood: the game's water manager %s, %d water surface(s) on this map", wm and "found" or "not found", #meshes)
    for n = 1, math.min(3, #meshes) do
        local m = meshes[n]
        local okO, owner = pcall(function() return m:GetOwner() end)
        dlog("  water %d: %s on %s", n, OK.shortName(m) or "?", okO and (OK.shortName(owner) or "?") or "?")
    end
    local src = meshes[1]
    if src and CFG.DRAGON_GAME_WATER ~= false then
        pcall(function()
            local cls = StaticFindObject("/Script/Engine.StaticMeshActor")
            local a = OK.getWorld():SpawnActor(cls, { X = c.X, Y = c.Y, Z = F.base }, { Pitch = 0, Yaw = 0, Roll = 0 })
            local sm = a.StaticMeshComponent
            sm:SetMobility(2)
            sm:SetStaticMesh(src.StaticMesh)
            local mat = src:GetMaterial(0)
            if valid(mat) then sm:SetMaterial(0, mat) end
            sm:SetCollisionEnabled(0)
            -- (as wide as CFG.DRAGON_FLOOD_SIZE, 120 m, whatever size the copied surface was)
            local o, e = {}, {}
            src:GetOwner():GetActorBounds(false, o, e)
            local w = math.max(100, (e.X or 50) * 2, (e.Y or 50) * 2)
            local sc = (CFG.DRAGON_FLOOD_SIZE or 12000) / w
            local s0 = src:GetOwner():GetActorScale3D()
            a:SetActorScale3D({ X = sc * (s0.X or 1), Y = sc * (s0.Y or 1), Z = s0.Z or 1 })
            F.actor = a
            DR.parts[#DR.parts + 1] = a
            -- handed to the game's water manager, as the map's own water is
            local arr = wm.m_aPendingActors
            arr[arr:GetArrayNum() + 1] = a
            F.how = "the game's own (if it takes it)"
        end)
        dlog("flood: a copy of the map's water %s", F.actor and "laid round the dragon and handed to the game" or "couldn't be made: the mod's own drowning only")
    elseif not src then
        dlog("flood: no water on this map to copy: the mod's own drowning only (no water to see)")
    end
end
local function floodTick(now)
    local F = DR.flood
    if not F then return end
    local rise = math.min(1, (now - F.t0) / (CFG.DRAGON_FLOOD_SECONDS or 15))
    F.z = F.base + (CFG.DRAGON_FLOOD_DEPTH or 260) * rise
    if valid(F.actor) then
        pcall(function() F.actor:K2_SetActorLocation({ X = F.at.X, Y = F.at.Y, Z = F.z }, false, {}, true) end)
        -- did the game take it? (its cache lists our surface)
        if not F.checked and now - F.t0 > 2 then
            F.checked = true
            local wm = waterManager()
            local got = false
            for _, m in ipairs(wm and waterMeshes(wm) or {}) do
                local okO, o = pcall(function() return m:GetOwner() end)
                if okO and valid(o) and OK.keyOf(o) == OK.keyOf(F.actor) then got = true end
            end
            F.gameHas = got
            dlog("flood: the game %s the copied water", got and "took" or "didn't take")
        end
    end
    if now < (F.dmgAt or 0) then return end
    F.dmgAt = now + 0.5
    local R = (CFG.DRAGON_FLOOD_SIZE or 12000) / 2
    local wdt = waterDamageType()
    for i, pl in ipairs(players()) do
        local dx, dy = pl.l.X - F.at.X, pl.l.Y - F.at.Y
        local inside = math.abs(dx) < R and math.abs(dy) < R
        local feet = pl.l.Z - 90
        pcall(function() feet = pl.l.Z - pl.p.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
        if inside and feet < F.z - 30 then
            local gameSays = false
            pcall(function() gameSays = pl.p.m_bIsInWater ~= 0 and pl.p.m_bIsInWater ~= false and pl.p.m_bIsInWater ~= nil end)
            if not F.toldIn then F.toldIn = true; dlog("flood: P%d is under the water; the game says he's in water: %s", i, tostring(gameSays)) end
            if not gameSays and CFG.DRAGON_MOD_DROWN ~= false then
                local amt = CFG.DRAGON_FLOOD_DAMAGE or 8
                local done = false
                pcall(function()
                    local dc = OK.subObj(pl.p, "m_pDamageComponent")
                    if dc and wdt then dc:ApplyAndReportDamage(pl.p, amt, pl.p, pl.p, wdt, true); done = true end
                end)
                if not done and state.gameDamage then pcall(state.gameDamage, pl.p, amt, pl.p) end
            end
        end
    end
end

------------------------------------------------------------------------------- the body
local NECKS, SEG, COIL, TAIL = 7, 5, 12, 8
local function build(v)
    local me = players()[1]
    if not me then dlog("not in a level"); return end
    local f = { X = 1, Y = 0 }
    pcall(function() local fv = me.p:GetActorForwardVector(); f = { X = fv.X, Y = fv.Y } end)
    local cx, cy = me.l.X + f.X * (CFG.DRAGON_AHEAD or 3500), me.l.Y + f.Y * (CFG.DRAGON_AHEAD or 3500)
    local gz = groundZ(cx, cy, me.l.Z) or (me.l.Z - 90)
    DR = { parts = {}, calls = 0, cost = 0, costAt = os.clock(), t0 = os.clock(), c = { X = cx, Y = cy, Z = gz },
        hpMax = CFG.DRAGON_HP or 900, necks = {}, tail = {}, coil = {}, flood = nil, starAt = os.clock() + 4 }
    DR.hp = DR.hpMax
    -- the coil: balls in a rising spiral (placed once: they don't move)
    for k = 1, COIL do
        local a = piece(SPH, 3.2 - k * 0.08)
        local ang = k * 0.9
        local p = { X = cx + math.cos(ang) * 520, Y = cy + math.sin(ang) * 520, Z = gz + 150 + k * 45 }
        put(a, p)
        DR.coil[k] = { a = a, p = p, r = 160 }
    end
    DR.top = { X = cx, Y = cy, Z = gz + 150 + COIL * 45 + 120 }
    local chest = piece(SPH, 3.6)
    put(chest, DR.top)
    DR.coil[#DR.coil + 1] = { a = chest, p = DR.top, r = 180 }
    for n = 1, NECKS do
        local nk = { seg = {}, base = (n - 4) * 0.42 }
        for s = 1, SEG do nk.seg[s] = piece(SPH, 1.35 - s * 0.1) end
        nk.head = piece(SPH, 1.0)
        nk.jaw = piece(CYL, 0.6)
        DR.necks[n] = nk
    end
    for t = 1, TAIL do DR.tail[t] = piece(SPH, 2.2 - t * 0.22) end
    dlog("made at %.0f m: %d parts (%s)", (CFG.DRAGON_AHEAD or 3500) / 100, #DR.parts, valid(red) and "red" or "plain: no colour")
    if v:find("flood", 1, true) then floodStart(DR.c) end
    state.shotWatch = state.shotWatch or {}
    state.shotWatch.dragon = function(e, powerOf)
        if not (DR and DR.hp > 0 and e.mine) then return end
        local hitIt = false
        for _, c in ipairs(DR.coil) do
            if math.abs(e.at.X - c.p.X) + math.abs(e.at.Y - c.p.Y) + math.abs(e.at.Z - c.p.Z) < c.r * 2.2 then hitIt = true break end
        end
        if not hitIt then
            for _, nk in ipairs(DR.necks) do
                local h = nk.at
                if h and math.abs(e.at.X - h.X) + math.abs(e.at.Y - h.Y) + math.abs(e.at.Z - h.Z) < 300 then hitIt = true break end
            end
        end
        if not hitIt then return end
        local dmg = (powerOf and powerOf(e.n) or 10) * (CFG.DRAGON_DAMAGE or 1)
        DR.hp = DR.hp - dmg
        DR.hits = (DR.hits or 0) + 1
        if DR.hits <= 6 or DR.hp <= 0 then dlog("hit by %s (-%.0f, %.0f of %.0f left)", e.n, dmg, math.max(0, DR.hp), DR.hpMax) end
        if DR.hp <= 0 then DR.dying = os.clock(); dlog("slain") end
    end
end

local function clear(why)
    if not DR then return end
    for _, a in ipairs(DR.parts) do if valid(a) then pcall(function() a:K2_DestroyActor() end) end end
    if state.shotWatch then state.shotWatch.dragon = nil end
    dlog("taken away (%s)", why)
    DR = nil
end
OK.onWorldChange(function() DR = nil; if state.shotWatch then state.shotWatch.dragon = nil end end)

local function nearest(p)
    local best, bd = nil, nil
    for _, pl in ipairs(players()) do
        local d = (pl.l.X - p.X) ^ 2 + (pl.l.Y - p.Y) ^ 2
        if not bd or d < bd then best, bd = pl, d end
    end
    return best
end

-- necks and heads, 20 times a second
OK.addTickJob("dragonNecks", 0.05, function()
    if not DR then return end
    local t0 = os.clock()
    local t = t0 - DR.t0
    if DR.dying then
        -- head by head, a blast every 0.4 s, then gone
        local k = math.floor((t0 - DR.dying) / 0.4) + 1
        if k ~= DR.lastBoom and k <= NECKS then
            DR.lastBoom = k
            local h = DR.necks[k] and DR.necks[k].at
            local tpl = StaticFindObject(BOOM)
            if h and valid(tpl) and state.playFx then pcall(state.playFx, tpl, h, 1.2) end
            if h and state.playSound then pcall(state.playSound, "boomSound", h, 1) end
            if DR.necks[k] then for _, a in ipairs({ DR.necks[k].head, DR.necks[k].jaw }) do if valid(a) then pcall(function() a:SetActorHiddenInGame(true) end) end end end
        end
        if k > NECKS + 3 then clear("slain") end
        return
    end
    local top = DR.top
    local tgt = nearest(top)
    local aim = tgt and math.atan(tgt.l.Y - top.Y, tgt.l.X - top.X) or 0
    for n, nk in ipairs(DR.necks) do
        -- each neck fans out round the way the dragon faces, rises and sways on its own beat
        local yaw = aim + nk.base + math.sin(t * 0.7 + n) * 0.12
        local lean = 0.55 + 0.2 * math.sin(t * 0.9 + n * 1.7)
        local prev = top
        for s = 1, SEG do
            local u = s / SEG
            local reach = 170
            local up = math.cos(lean * u) * reach
            local out = math.sin(lean * u + 0.3) * reach
            local wob = math.sin(t * 1.6 + n + s * 0.6) * 25
            local p = { X = prev.X + math.cos(yaw) * out - math.sin(yaw) * wob, Y = prev.Y + math.sin(yaw) * out + math.cos(yaw) * wob, Z = prev.Z + up }
            put(nk.seg[s], p)
            prev = p
        end
        -- the head looks at the nearest player; the jaw drops and shuts
        local hp = { X = prev.X + math.cos(yaw) * 140, Y = prev.Y + math.sin(yaw) * 140, Z = prev.Z + 40 }
        nk.at = hp
        local pitch = 0
        if tgt then pitch = math.deg(math.atan(tgt.l.Z - hp.Z, math.sqrt((tgt.l.X - hp.X) ^ 2 + (tgt.l.Y - hp.Y) ^ 2))) end
        local hy = tgt and math.deg(math.atan(tgt.l.Y - hp.Y, tgt.l.X - hp.X)) or math.deg(yaw)
        put(nk.head, hp, { Pitch = pitch, Yaw = hy, Roll = 0 }, { X = 2.1, Y = 1.1, Z = 0.9 })
        local open = 0.5 + 0.5 * math.sin(t * 2.3 + n * 0.9)
        local r = math.rad(hy)
        local jp = { X = hp.X + math.cos(r) * 70, Y = hp.Y + math.sin(r) * 70, Z = hp.Z - 45 - open * 25 }
        put(nk.jaw, jp, { Pitch = pitch - 90 + open * 25, Yaw = hy, Roll = 0 }, { X = 0.5, Y = 0.5, Z = 1.6 })
    end
    floodTick(t0)
    DR.cost = DR.cost + (os.clock() - t0)
end)

-- the tail (10 times a second) and its falling stars
OK.addTickJob("dragonTail", 0.1, function()
    if not DR or DR.dying then return end
    local now = os.clock()
    local t = now - DR.t0
    local base = DR.coil[1].p
    local prev = base
    local ang0 = 0.9 - 1.4
    for k = 1, TAIL do
        local sw = math.sin(t * 1.2 - k * 0.5) * 0.35 * (k / TAIL)
        local a = ang0 - k * 0.18 + sw
        local p = { X = prev.X + math.cos(a) * 190, Y = prev.Y + math.sin(a) * 190, Z = math.max(DR.c.Z + 60, prev.Z - 15) + math.sin(t * 2 + k) * 20 * (k / TAIL) }
        put(DR.tail[k], p)
        prev = p
    end
    DR.tip = prev
    if now >= DR.starAt and CFG.DRAGON_STARS ~= false then
        DR.starAt = now + (CFG.DRAGON_STAR_EVERY or 3.0)
        local cls = StaticFindObject(STAR)
        local tgt = nearest(prev)
        if valid(cls) and tgt and state.fireProjectile then
            local ang = math.random() * math.pi * 2
            local d = 400 + math.random() * 1400
            local to = { X = tgt.l.X + math.cos(ang) * d, Y = tgt.l.Y + math.sin(ang) * d, Z = tgt.l.Z - 80 }
            local from = { X = prev.X, Y = prev.Y, Z = prev.Z + 2500 }
            local okF, pr = pcall(state.fireProjectile, cls, from, to, nil, CFG.DRAGON_STAR_SPEED or 2500, false)
            DR.stars = (DR.stars or 0) + 1
            if DR.stars <= 3 then dlog("falling star %d: %s", DR.stars, (okF and pr) and "on its way" or "couldn't be thrown") end
        elseif not DR.starMiss then
            DR.starMiss = true
            dlog("falling stars: the tank shell isn't loaded yet (it loads at the next main menu visit)")
        end
    end
    DR.cost = DR.cost + (os.clock() - now)
    if now - DR.costAt >= 30 then
        dlog("cost %.1f ms per second for %d parts (%d moves a second)", DR.cost * 1000 / (now - DR.costAt), #DR.parts, math.floor(DR.calls / (now - DR.costAt)))
        DR.cost, DR.calls, DR.costAt = 0, 0, now
    end
end)

local current = "Off"
state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_dragon", page = 15,
    label = "TEST  Seven-headed dragon (plain shapes for now; may crash the game)",
    options = { "Off", "Dragon", "Dragon + flood" },
    get = function() return current end,
    set = function(v)
        current = v
        OK.runGame("dragon", function()
            clear("switched")
            if v ~= "Off" then
                local ok, err = pcall(build, v)
                if not ok then dlog("stopped: %s", tostring(err)); clear("error") end
            end
        end)
    end }

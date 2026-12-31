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
-- (build 327: it goes by the enemy clock - still while the trainer is open or people are
-- frozen - and it's heard: a roar now and then (the game's cow, pitched far down), a thud on
-- each hit, a rush as each star is thrown, and the water)
local function clk() return state.enemyNow and state.enemyNow() or os.clock() end
local DSND = {
    roar = "/Game/Audio/Cues/Character/Animals/v_behav_death_cow_cue.v_behav_death_cow_cue",
    hit = "/Game/Audio/Cues/Destruction/Impact/s_pk_impact_skin_cue.s_pk_impact_skin_cue",
    star = "/Game/Audio/Cues/Weapon/NPC/s_weap_armquist_rocket_pass_cue.s_weap_armquist_rocket_pass_cue",
    water = "/Game/Audio/Cues/Character/NPC/s_char_npc_water_splash_cue.s_char_npc_water_splash_cue",
}
if state.bankAdd then for _, p in pairs(DSND) do pcall(state.bankAdd, p) end end
local function dsnd(k, at, v, p) if state.enemySound and at then pcall(state.enemySound, DSND[k], at, v, p) end end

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
        c:SetCollisionProfileName(FName("BlockAllDynamic"))
        local mid = c:CreateDynamicMaterialInstance(0, c:GetMaterial(0), FName("None"))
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
-- (build 337: THE FLOOD COVERS EVERYWHERE AROUND THE PLAYERS. One flat surface had gaps -
-- Keaton: "the floods visuals do not cover the full map it has gaps": the ground rises above a
-- flat sheet of water. Now it's a carpet of tiles, CFG.DRAGON_FLOOD_TILE (25 m) each, a
-- CFG.DRAGON_FLOOD_GRID (14 x 14, 350 m) square that moves with the players, every tile at the
-- ground under it plus the depth, overlapping a little, so it lies over hills and hollows
-- alike. A whole map at once would be thousands of parts; the carpet goes wherever you go.)
local function floodStart(c)
    local F = { at = { X = c.X, Y = c.Y, Z = c.Z }, base = c.Z - 60, t0 = clk(), how = "the mod's own", tiles = {}, queue = {} }
    dsnd("water", c, 1.0, 0.5)
    DR.flood = F
    -- (build 363, Keaton: "dragon creates water on buildings and things. also it appears in
    -- circles not one solid plane". Each tile sat on the ground under it - roofs too - and the
    -- map's water piece is round. Now the flood is the World page's water level: one flat sheet
    -- at street height, its tiles 200 m and overlapping, rising to the flood's depth.
    -- CFG.DRAGON_FLOOD_OWN = true: the old carpet)
    if state.waterFlood and CFG.DRAGON_FLOOD_OWN ~= true then
        F.viaWorld = true
        pcall(state.waterFlood, CFG.DRAGON_FLOOD_DEPTH or 120, CFG.DRAGON_FLOOD_SECONDS or 15)
        dlog("flood: one flat sheet at street height (the World page's water level)")
        return
    end
    local wm = waterManager()
    local meshes = wm and waterMeshes(wm) or {}
    dlog("flood: the game's water manager %s, %d water surface(s) on this map", wm and "found" or "not found", #meshes)
    local src = meshes[1]
    if not src or CFG.DRAGON_GAME_WATER == false then
        dlog("flood: no water on this map to copy: the mod's own drowning only (no water to see)")
        return
    end
    local T, G = CFG.DRAGON_FLOOD_TILE or 2500, CFG.DRAGON_FLOOD_GRID or 14
    F.T, F.G = T, G
    local okB = pcall(function()
        F.mesh, F.mat = src.StaticMesh, src:GetMaterial(0)
        local b = src.StaticMesh:GetBounds()
        local o, e = b.Origin, b.BoxExtent
        local sx, sy = T * 1.06 / math.max(1, 2 * e.X), T * 1.06 / math.max(1, 2 * e.Y)
        local sz = math.min(1, 10 / math.max(1, 2 * e.Z))
        F.scale = { X = sx, Y = sy, Z = sz }
        F.off = { X = -o.X * sx, Y = -o.Y * sy, Z = -(o.Z + e.Z) * sz }
    end)
    if not okB then dlog("flood: the water surface couldn't be read: the mod's own drowning only"); return end
    local cls = StaticFindObject("/Script/Engine.StaticMeshActor")
    for k = 1, G * G do
        local a = nil
        pcall(function()
            a = OK.getWorld():SpawnActor(cls, { X = c.X, Y = c.Y, Z = -100000 }, { Pitch = 0, Yaw = 0, Roll = 0 })
            local sm = a.StaticMeshComponent
            sm:SetMobility(2)
            sm:SetStaticMesh(F.mesh)
            if valid(F.mat) then state.setMat(sm, 0, F.mat) end
            sm:SetCollisionEnabled(0)
            sm:SetCastShadow(false)
            a:SetActorScale3D(F.scale)
        end)
        if valid(a) then F.tiles[#F.tiles + 1] = { a = a }; DR.parts[#DR.parts + 1] = a end
    end
    dlog("flood: %d tiles of the map's water, %.0f m each, %.0f m across", #F.tiles, T / 100, G * T / 100)
end
-- the carpet's middle: the players' middle, to a whole tile
local function floodCentre(F)
    local ps = players()
    if #ps == 0 then return nil end
    local x, y, z = 0, 0, 0
    for _, p in ipairs(ps) do x, y, z = x + p.l.X, y + p.l.Y, z + p.l.Z end
    x, y, z = x / #ps, y / #ps, z / #ps
    return math.floor(x / F.T + 0.5) * F.T, math.floor(y / F.T + 0.5) * F.T, z
end
local function floodTick(now)
    local F = DR.flood
    if not F or F.viaWorld then return end
    local rise = math.min(1, (now - F.t0) / (CFG.DRAGON_FLOOD_SECONDS or 15))
    local depth = (CFG.DRAGON_FLOOD_DEPTH or 120) * rise
    F.z = F.base + depth
    if #F.tiles > 0 then
        -- moved a tile or more: every tile's spot again (its ground looked up a few a tick)
        local cx, cy, pz = floodCentre(F)
        if cx and (cx ~= F.cx or cy ~= F.cy) then
            F.cx, F.cy, F.pz = cx, cy, pz
            F.queue = {}
            for k = 1, #F.tiles do F.queue[#F.queue + 1] = k end
            -- (the ground looks pass through the dragon's solid parts, not every part it has)
            F.ign = {}
            if valid(DR.mcoil) then F.ign[#F.ign + 1] = DR.mcoil end
            for _, c in ipairs(DR.coil) do if valid(c.a) then F.ign[#F.ign + 1] = c.a end end
            for _, nk in ipairs(DR.necks) do if valid(nk.mhead) then F.ign[#F.ign + 1] = nk.mhead end end
        end
        local G, T = F.G, F.T
        for _ = 1, CFG.DRAGON_FLOOD_PER_TICK or 10 do
            local k = table.remove(F.queue, 1)
            if not k then break end
            local t = F.tiles[k]
            local ix, iy = (k - 1) % G, math.floor((k - 1) / G)
            t.x = F.cx + (ix - (G - 1) / 2) * T
            t.y = F.cy + (iy - (G - 1) / 2) * T
            t.gz = groundZ(t.x, t.y, (F.pz or F.at.Z) + 500, F.ign) or ((F.pz or F.at.Z) - 90)
            t.z = nil
        end
        -- up with the water (4 times a second while it rises; once placed it stays)
        if now >= (F.liftAt or 0) then
            F.liftAt = now + 0.25
            for _, t in ipairs(F.tiles) do
                if t.gz and valid(t.a) then
                    local z = t.gz - 60 + depth
                    if t.z ~= z then
                        t.z = z
                        pcall(function() t.a:K2_SetActorLocation({ X = t.x + F.off.X, Y = t.y + F.off.Y, Z = z + F.off.Z }, false, {}, true) end)
                    end
                end
            end
        end
    end
    if now < (F.dmgAt or 0) then return end
    F.dmgAt = now + 0.5
    local wdt = waterDamageType()
    for i, pl in ipairs(players()) do
        -- the water where he stands: his tile's, or the ground under him plus the depth
        local wz = nil
        if F.G and F.cx then
            local ix = math.floor((pl.l.X - F.cx) / F.T + (F.G - 1) / 2 + 0.5)
            local iy = math.floor((pl.l.Y - F.cy) / F.T + (F.G - 1) / 2 + 0.5)
            local t = (ix >= 0 and ix < F.G and iy >= 0 and iy < F.G) and F.tiles[iy * F.G + ix + 1] or nil
            if t and t.gz then wz = t.gz - 60 + depth end
        else
            local dx, dy = pl.l.X - F.at.X, pl.l.Y - F.at.Y
            local R = (CFG.DRAGON_FLOOD_SIZE or 12000) / 2
            if math.abs(dx) < R and math.abs(dy) < R then wz = F.z end
        end
        local feet = pl.l.Z - 90
        pcall(function() feet = pl.l.Z - pl.p.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
        if wz and feet < wz - 30 then
            local gameSays = false
            pcall(function() gameSays = pl.p.m_bIsInWater ~= 0 and pl.p.m_bIsInWater ~= false and pl.p.m_bIsInWater ~= nil end)
            if not F.toldIn then F.toldIn = true; dlog("flood: P%d is under the water; the game says he's in water: %s", i, tostring(gameSays)) end
            if not gameSays and CFG.DRAGON_MOD_DROWN ~= false then
                local amt = CFG.DRAGON_FLOOD_DAMAGE or 8
                local done = false
                pcall(function()
                    local dc = OK.subObj(pl.p, "m_pDamageComponent")
                    if dc and wdt then dc:ApplyAndReportDamage(pl.p, amt, state.ctrlOf and state.ctrlOf(pl.p) or nil, pl.p, wdt, true); done = true end
                end)
                if not done and state.gameDamage then pcall(state.gameDamage, pl.p, amt, pl.p) end
            end
        end
    end
end

------------------------------------------------------------------------------- the model
-- Build 326: the dragon's own model (model_dragon.lua, our own design: a red serpent, seven
-- heads, no wings). Each part is drawn on its own stand, one every 0.1 s, in its paints; each
-- replaces its red stand-in as it comes, so if the model can't be drawn the stand-ins stay.
-- The coil and the seven heads are solid (shots stop on them); the rest isn't, to save cost.
local function turnRot(x, z)
    local l = math.max(1e-6, math.sqrt(x.X ^ 2 + x.Y ^ 2 + x.Z ^ 2))
    x = { X = x.X / l, Y = x.Y / l, Z = x.Z / l }
    local d = x.X * z.X + x.Y * z.Y + x.Z * z.Z
    z = { X = z.X - x.X * d, Y = z.Y - x.Y * d, Z = z.Z - x.Z * d }
    l = math.max(1e-6, math.sqrt(z.X ^ 2 + z.Y ^ 2 + z.Z ^ 2))
    z = { X = z.X / l, Y = z.Y / l, Z = z.Z / l }
    local y = { X = z.Y * x.Z - z.Z * x.Y, Y = z.Z * x.X - z.X * x.Z }
    local yaw = math.atan(x.Y, x.X)
    local sx, sy = -math.sin(yaw), math.cos(yaw)
    return { Pitch = math.deg(math.atan(x.Z, math.sqrt(x.X ^ 2 + x.Y ^ 2))), Yaw = math.deg(yaw), Roll = math.deg(math.atan(z.X * sx + z.Y * sy, y.X * sx + y.Y * sy)) }, x, z
end
local function v3(t) return { X = t[1] or t.X, Y = t[2] or t.Y, Z = t[3] or t.Z } end
local function rotZ(v, a) local c, s2 = math.cos(a), math.sin(a); return { X = v.X * c - v.Y * s2, Y = v.X * s2 + v.Y * c, Z = v.Z } end
-- the dragon's own frame (ground under its chest, facing yaw0) to the world
local function toWorld(lp) local r = rotZ(lp, DR.yaw0); return { X = DR.c.X + r.X, Y = DR.c.Y + r.Y, Z = DR.c.Z + r.Z } end
local function dirWorld(lv) return rotZ(lv, DR.yaw0) end
local modelFile = nil
local function loadModel()
    if modelFile == nil then
        local ok, m = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_dragon.lua")
        modelFile = (ok and type(m) == "table" and m.parts) and m or false
        if not modelFile then dlog("the dragon's model file didn't load (%s): red stand-ins", tostring(m)) end
    end
    return modelFile or nil
end
local function paints(M)
    -- (build 334: from the paint pot - the material library's copy gave "0 paints")
    local out = {}
    for name, c in pairs(M.colours or {}) do
        local mid = state.paintMat and state.paintMat(c, M.glow and M.glow[name])
        if mid then out[name] = mid end
    end
    return out
end
local function drawPiece(name, collide)
    local M = DR.model
    local surf = M.parts[name]
    if not surf or not state.modelParts then return nil, "no part " .. tostring(name) end
    local list = {}
    for paint, d in pairs(surf) do list[#list + 1] = { paint, d, DR.mats[paint] } end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local ok, a, why = pcall(state.modelParts, list, "dragon " .. name, collide)
    if not ok then return nil, tostring(a) end
    if valid(a) then DR.parts[#DR.parts + 1] = a end
    return a, why
end
local function gone(a) if valid(a) then (state.modelRelease or function(x) if valid(x) then pcall(function() x:K2_DestroyActor() end) end end)(a) end end
-- (build 347, Keaton: "the dragon should appear whole, not slowly in pieces". Each part is
-- still drawn one every 0.1 s, but hidden; the red stand-ins stay until the last part is
-- ready, then every part is put in place in one go)
local function putIn(t, a)
    if t[1] == "coil" then
        if a then
            for _, c in ipairs(DR.coil) do gone(c.a) end
            pcall(function() a:K2_SetActorLocationAndRotation(DR.c, { Pitch = 0, Yaw = math.deg(DR.yaw0), Roll = 0 }, false, {}, true) end)
            pcall(function() local o, e = {}, {}; a:GetActorBounds(false, o, e); DR.coilBox = { o = o, e = e } end)
            DR.mcoil = a
        end
    elseif t[1] == "neck" then
        local nk = DR.necks[t[2]]
        if t[3] <= 5 then
            if a then nk.mseg = nk.mseg or {}; nk.mseg[t[3]] = a; gone(nk.seg[t[3]]); nk.seg[t[3]] = nil end
        elseif t[3] == 6 then
            if a then nk.mhead = a; gone(nk.head); nk.head = nil end
        else
            if a then nk.mjaw = a; gone(nk.jaw); nk.jaw = nil end
        end
    else
        if a then DR.mtail = DR.mtail or {}; DR.mtail[t[2]] = a; gone(DR.tail[t[2]]); DR.tail[t[2]] = nil end
    end
end
local function pieceName(t)
    if t[1] == "coil" then return "coil", true end
    if t[1] == "tail" then return "tail" .. t[2], false end
    if t[3] <= 5 then return "neck" .. t[3], false end
    if t[3] == 6 then return DR.model.rest.necks[t[2]].two_horns and "head_two_horns" or "head_one_horn", true end
    return "jaw", false
end
OK.addTickJob("dragonDraw", 0.1, function()
    if not (DR and DR.todo and #DR.todo > 0) or DR.dying then return end
    local t = table.remove(DR.todo, 1)
    local nm, collide = pieceName(t)
    local a, why = drawPiece(nm, collide)
    if a then
        pcall(function() a:SetActorHiddenInGame(true) end)
        DR.ready = DR.ready or {}
        DR.ready[#DR.ready + 1] = { t, a }
    end
    if a and #DR.todo == 0 then
        for _, r in ipairs(DR.ready) do
            pcall(putIn, r[1], r[2])
            pcall(function() r[2]:SetActorHiddenInGame(false) end)
        end
        DR.ready = nil
    end
    if not a then
        -- (the parts made so far go too: all the model or all stand-ins)
        for _, r in ipairs(DR.ready or {}) do gone(r[2]) end
        DR.ready = nil
        dlog("the model's %s %s couldn't be drawn (%s): the red stand-ins stay", t[1], tostring(t[2] or ""), tostring(why))
        DR.todo = nil
    elseif #DR.todo == 0 then
        dlog("the model is drawn (%d parts on stands)", #DR.parts)
    end
end)
-- the model's necks, heads and jaws (in the neck job)
local function poseModelNecks(t, tgt)
    local R = DR.model.rest
    local aimL = 0
    if tgt then
        local a = math.atan(tgt.l.Y - DR.c.Y, tgt.l.X - DR.c.X) - DR.yaw0
        aimL = math.atan(math.sin(a), math.cos(a))
        aimL = math.max(-0.6, math.min(0.6, aimL))
    end
    local up = { X = 0, Y = 0, Z = 1 }
    for n, nk in ipairs(DR.necks) do
        local rn = R.necks[n]
        if rn and (nk.mseg or nk.mhead or nk.mjaw) then
            local j1 = v3(rn.joints[1])
            local yawOff = aimL * 0.5 + 0.12 * math.sin(t * 0.7 + n)
            local lift = 0.08 * math.sin(t * 0.9 + n * 1.7)
            local J = {}
            for k = 1, 6 do
                local u = (k - 1) / 5
                local v = v3(rn.joints[k])
                v = { X = v.X - j1.X, Y = v.Y - j1.Y, Z = v.Z - j1.Z }
                v = rotZ(v, yawOff * u)
                v.Z = v.Z * (1 + lift * u)
                J[k] = toWorld({ X = j1.X + v.X, Y = j1.Y + v.Y, Z = j1.Z + v.Z })
            end
            local hd = dirWorld(rotZ(v3(rn.head), yawOff))
            if tgt then
                local tx, ty, tz = tgt.l.X - J[6].X, tgt.l.Y - J[6].Y, tgt.l.Z - J[6].Z
                local tl = math.max(1, math.sqrt(tx * tx + ty * ty + tz * tz))
                hd = { X = hd.X * 0.5 + tx / tl * 0.5, Y = hd.Y * 0.5 + ty / tl * 0.5, Z = hd.Z * 0.5 + tz / tl * 0.5 }
            end
            local facing = { X = hd.X, Y = hd.Y, Z = 0 }
            local hint = { X = -0.7 * facing.X, Y = -0.7 * facing.Y, Z = 0.7 }
            for s2 = 1, 5 do
                local a = nk.mseg and nk.mseg[s2]
                if valid(a) then
                    local dx, dy, dz = J[s2 + 1].X - J[s2].X, J[s2 + 1].Y - J[s2].Y, J[s2 + 1].Z - J[s2].Z
                    local rot = turnRot({ X = dx, Y = dy, Z = dz }, hint)
                    put(a, J[s2], rot, { X = math.sqrt(dx * dx + dy * dy + dz * dz) / (DR.model.neck_len or 170), Y = 1, Z = 1 })
                end
            end
            local hrot, hx, hz = turnRot(hd, up)
            if valid(nk.mhead) then put(nk.mhead, J[6], hrot) end
            nk.at = { X = J[6].X + hx.X * 80, Y = J[6].Y + hx.Y * 80, Z = J[6].Z + hx.Z * 80 }
            if valid(nk.mjaw) then
                local hg = DR.model.jaw_hinge or { X = 39.4, Y = 0, Z = -22.4 }
                local jp = { X = J[6].X + hx.X * hg.X + hz.X * hg.Z, Y = J[6].Y + hx.Y * hg.X + hz.Y * hg.Z, Z = J[6].Z + hx.Z * hg.X + hz.Z * hg.Z }
                local o = math.rad(15 + 15 * (0.5 + 0.5 * math.sin(t * 2.3 + n * 0.9)))
                local jx = { X = hx.X * math.cos(o) - hz.X * math.sin(o), Y = hx.Y * math.cos(o) - hz.Y * math.sin(o), Z = hx.Z * math.cos(o) - hz.Z * math.sin(o) }
                local jz = { X = hz.X * math.cos(o) + hx.X * math.sin(o), Y = hz.Y * math.cos(o) + hx.Y * math.sin(o), Z = hz.Z * math.cos(o) + hx.Z * math.sin(o) }
                put(nk.mjaw, jp, (turnRot(jx, jz)))
            end
        end
    end
end
-- the model's tail: its rest curve, swaying more towards the tip; the tip is where stars go from
local function poseModelTail(t)
    local R = DR.model.rest.tail
    if not (R and R[1] and DR.mtail) then return end
    local p = toWorld(v3(R[1].at))
    local sway = 0
    for k = 1, #R do
        sway = sway + 0.05 * math.sin(t * 1.2 - k * 0.5) * (k / #R)
        local X = rotZ(dirWorld(v3(R[k].X)), sway)
        local Z = rotZ(dirWorld(v3(R[k].Z)), sway)
        local a = DR.mtail[k]
        if valid(a) then put(a, p, (turnRot(X, Z))) end
        local L = R[k].length or 340
        p = { X = p.X + X.X * L, Y = p.Y + X.Y * L, Z = p.Z + X.Z * L }
    end
    DR.tip = p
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
    DR = { parts = {}, calls = 0, cost = 0, costAt = os.clock(), t0 = clk(), c = { X = cx, Y = cy, Z = gz },
        hpMax = CFG.DRAGON_HP or 900, necks = {}, tail = {}, coil = {}, flood = nil, starAt = clk() + 4, roarAt = clk() + 2 }
    DR.hp = DR.hpMax
    DR.yaw0 = math.atan(me.l.Y - cy, me.l.X - cx)
    if not v:find("stand-in", 1, true) then
        local M = loadModel()
        if M then
            DR.model, DR.mats = M, paints(M)
            DR.todo = { { "coil" } }
            for n = 1, NECKS do for s2 = 1, 7 do DR.todo[#DR.todo + 1] = { "neck", n, s2 } end end
            for k = 1, #(M.rest.tail or {}) do DR.todo[#DR.todo + 1] = { "tail", k } end
            local np = 0
            for _ in pairs(DR.mats) do np = np + 1 end
            dlog("drawing its own model: %d parts, %d paints, one every 0.1 s", #DR.todo, np)
        end
    end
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
        if DR.coilBox then
            local o, ex = DR.coilBox.o, DR.coilBox.e
            if math.abs(e.at.X - o.X) < ex.X + 100 and math.abs(e.at.Y - o.Y) < ex.Y + 100 and math.abs(e.at.Z - o.Z) < ex.Z + 100 then hitIt = true end
        end
        for _, c in ipairs(DR.coil) do
            if math.abs(e.at.X - c.p.X) + math.abs(e.at.Y - c.p.Y) + math.abs(e.at.Z - c.p.Z) < c.r * 2.2 then hitIt = true break end
        end
        if not hitIt then
            for _, nk in ipairs(DR.necks) do
                local h = nk.at
                if h and math.abs(e.at.X - h.X) + math.abs(e.at.Y - h.Y) + math.abs(e.at.Z - h.Z) < (CFG.DRAGON_HEAD_HIT or 400) then hitIt = true break end
            end
        end
        if not hitIt then return end
        local dmg = (powerOf and powerOf(e.n) or 10) * (CFG.DRAGON_DAMAGE or 1)
        DR.hp = DR.hp - dmg
        DR.hits = (DR.hits or 0) + 1
        if DR.hits <= 6 or DR.hp <= 0 then dlog("hit by %s (-%.0f, %.0f of %.0f left)", e.n, dmg, math.max(0, DR.hp), DR.hpMax) end
        if clk() >= (DR.hitSndAt or 0) then DR.hitSndAt = clk() + 0.3; dsnd("hit", e.at, 1.0, 0.6) end
        if DR.hp <= 0 then DR.dying = clk(); dlog("slain"); dsnd("roar", DR.top, 1.0, 0.25) end
    end
end

local function clear(why)
    if not DR then return end
    for _, a in ipairs(DR.parts) do (state.modelRelease or function(x) if valid(x) then pcall(function() x:K2_DestroyActor() end) end end)(a) end
    if state.shotWatch then state.shotWatch.dragon = nil end
    if DR.flood and DR.flood.viaWorld and state.waterFloodOff then pcall(state.waterFloodOff) end
    dlog("taken away (%s)", why)
    DR = nil
end
OK.onWorldChange(function() DR = nil; if state.shotWatch then state.shotWatch.dragon = nil end end)
-- (build 337: gone when every player is down; the trainer row goes back to Off)
if state.onPlayersDown then state.onPlayersDown("dragon", function() if DR then clear("every player is down") end end) end

local function nearest(p)
    local best, bd = nil, nil
    for _, pl in ipairs(players()) do
        local d = (pl.l.X - p.X) ^ 2 + (pl.l.Y - p.Y) ^ 2
        if not bd or d < bd then best, bd = pl, d end
    end
    return best
end

-- (build 334) the whole dragon turns to the nearest player and slithers after them, keeping
-- CFG.DRAGON_KEEP (25 m) away; "it swayed but didn't turn to face me or move around"
local function moveDragon(dt, tgt)
    if CFG.DRAGON_MOVES == false or not tgt or dt <= 0 then return end
    dt = math.min(dt, 0.25)
    local want = math.atan(tgt.l.Y - DR.c.Y, tgt.l.X - DR.c.X)
    local da = math.atan(math.sin(want - DR.yaw0), math.cos(want - DR.yaw0))
    local turn = (CFG.DRAGON_TURN or 0.6) * dt
    da = math.max(-turn, math.min(turn, da))
    local d = math.sqrt((tgt.l.X - DR.c.X) ^ 2 + (tgt.l.Y - DR.c.Y) ^ 2)
    local step = 0
    if d > (CFG.DRAGON_KEEP or 2500) then step = (CFG.DRAGON_SPEED or 350) * dt end
    if math.abs(da) < 1e-4 and step == 0 then return end
    local ox, oy = DR.c.X, DR.c.Y
    DR.yaw0 = DR.yaw0 + da
    local mx, my = math.cos(DR.yaw0) * step, math.sin(DR.yaw0) * step
    DR.c = { X = ox + mx, Y = oy + my, Z = DR.c.Z }
    -- keep to the ground (twice a second; past its own parts)
    DR.gAt = DR.gAt or 0
    local dz = 0
    if os.clock() >= DR.gAt and step > 0 then
        DR.gAt = os.clock() + 0.5
        local g = groundZ(DR.c.X, DR.c.Y, DR.c.Z + 200, DR.parts)
        if g and math.abs(g - DR.c.Z) < 600 then dz = g - DR.c.Z; DR.c.Z = g end
    end
    -- the stand-in coil and chest turn and move with it
    local ca, sa = math.cos(da), math.sin(da)
    local function carry(p)
        local rx, ry = p.X - ox, p.Y - oy
        return { X = ox + rx * ca - ry * sa + mx, Y = oy + rx * sa + ry * ca + my, Z = p.Z + dz }
    end
    for _, c in ipairs(DR.coil) do
        c.p = carry(c.p)
        if valid(c.a) then put(c.a, c.p) end
    end
    DR.top = carry(DR.top)
    if valid(DR.mcoil) then
        put(DR.mcoil, DR.c, { Pitch = 0, Yaw = math.deg(DR.yaw0), Roll = 0 })
        if DR.coilBox then local o = DR.coilBox.o; DR.coilBox.o = { X = o.X + mx, Y = o.Y + my, Z = o.Z + dz } end
    end
    if DR.flood then DR.flood.at = { X = DR.c.X, Y = DR.c.Y, Z = DR.c.Z } end
end

-- necks and heads, 20 times a second
OK.addTickJob("dragonNecks", 0.05, function()
    if not DR then return end
    if state.enemyPaused and state.enemyPaused() then clk(); return end
    local r0 = os.clock()
    local t0 = clk()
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
            if DR.necks[k] then for _, a in ipairs({ DR.necks[k].head, DR.necks[k].jaw, DR.necks[k].mhead, DR.necks[k].mjaw }) do if valid(a) then pcall(function() a:SetActorHiddenInGame(true) end) end end end
        end
        if k > NECKS + 3 then clear("slain") end
        return
    end
    local tgt = nearest(DR.top)
    pcall(moveDragon, t0 - (DR.lastT or t0), tgt)
    DR.lastT = t0
    local top = DR.top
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
    if DR.model then pcall(poseModelNecks, t, tgt) end
    local okFl, errFl = pcall(floodTick, t0)
    if not okFl and not DR.floodErr then DR.floodErr = true; dlog("flood: stopped: %s", tostring(errFl)) end
    -- a roar now and then, from one of the heads
    if t0 >= (DR.roarAt or 0) then
        DR.roarAt = t0 + (CFG.DRAGON_ROAR_EVERY or 7) + math.random() * 5
        local nk = DR.necks[math.random(#DR.necks)]
        dsnd("roar", nk and nk.at or DR.top, CFG.DRAGON_ROAR_VOLUME or 1.0, 0.28 + math.random() * 0.1)
    end
    DR.cost = DR.cost + (os.clock() - r0)
end, function() return DR == nil end)

-- the tail (10 times a second) and its falling stars
OK.addTickJob("dragonTail", 0.1, function()
    if not DR or DR.dying then return end
    if state.enemyPaused and state.enemyPaused() then return end
    local r0 = os.clock()
    local now = clk()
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
    if DR.model then pcall(poseModelTail, t) end
    prev = DR.tip
    -- (build 343: a head breathes Robo-Prez's firebomb at its target every 9 s)
    if now >= (DR.fireAt or (now + 4)) and state.bossShot and #DR.necks > 0 then
        DR.fireAt = now + (CFG.DRAGON_FIRE_EVERY or 9)
        local nk = DR.necks[math.random(#DR.necks)]
        local tgt = nk and nk.at and nearest(nk.at)
        if tgt then
            local pr = state.bossShot("firebomb", { X = nk.at.X, Y = nk.at.Y, Z = nk.at.Z + 50 }, { X = tgt.l.X, Y = tgt.l.Y, Z = tgt.l.Z - 60 }, CFG.DRAGON_FIRE_SPEED or 2200, nil)
            if pr then dsnd("roar", nk.at, 0.8, 0.5) end
        end
    elseif not DR.fireAt then DR.fireAt = now + 4 end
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
            dsnd("star", prev, 1.0, 0.5)
            if DR.stars <= 3 then dlog("falling star %d: %s", DR.stars, (okF and pr) and "on its way" or "couldn't be thrown") end
        elseif not DR.starMiss then
            DR.starMiss = true
            dlog("falling stars: the tank shell isn't loaded yet (it loads at the next main menu visit)")
        end
    end
    DR.cost = DR.cost + (os.clock() - r0)
    if r0 - DR.costAt >= 30 then
        dlog("cost %.1f ms per second for %d parts (%d moves a second)", DR.cost * 1000 / (r0 - DR.costAt), #DR.parts, math.floor(DR.calls / (r0 - DR.costAt)))
        DR.cost, DR.calls, DR.costAt = 0, 0, r0
    end
end)

local current = "Off"
state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_dragon", page = 15,
    label = "TEST  Seven-headed dragon (may crash the game)",
    options = { "Off", "Dragon", "Dragon + flood", "Dragon (red stand-ins)" },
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

-- (build 352) its health for the modded enemies' health bar (overkill_enemybars.lua)
state.ourEnemies = state.ourEnemies or {}
state.ourEnemies.dragon = function()
    if not (DR and DR.hp and DR.hp > 0 and DR.hpMax and DR.c and not DR.dying) then return nil end
    return { { n = "Seven-headed dragon", f = DR.hp / DR.hpMax, l = DR.top or DR.c } }
end

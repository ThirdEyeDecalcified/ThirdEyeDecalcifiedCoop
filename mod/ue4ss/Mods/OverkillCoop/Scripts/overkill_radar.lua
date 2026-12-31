--[[
    Third Eye Decalcified Co-op - each player's own radar
    The game keeps one list of everything on the radar (its radar manager) and draws every
    radar around one "main player", so in split screen both radars showed Player 2's
    surroundings. Here each radar whose player isn't the main player gets its blips drawn by
    the mod, around its own player and turned with its own camera, using the game's own
    pictures and rules for each kind of blip (in range / off range, turning, closest only,
    draw order). The game's own blips on that radar are hidden; the frame, ring and the
    player's arrow stay the game's. The main player's radar is left entirely to the game.
    Trainer > World > "Radars: the mod's own drawing for each player" (off until a co-op test).
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local subObj, getPawn = OK.subObj, OK.getPawn
local function rlog(fmt, ...) log("Radar: " .. fmt, ...) end
local keyOf = OK.keyOf   -- (the shared one: no new function made per call)

local R = { mode = CFG.OWN_RADARS_DEFAULT or "Off", radars = {}, objs = {}, objsAt = -10, logged = {} }

local function players()
    local out = { { slot = 1, pc = OK.player1Controller() } }
    if valid(state.p2) then out[#out + 1] = { slot = 2, pc = state.p2 } end
    for s = 3, 4 do
        local xp = state.extraPlayers and state.extraPlayers[s]
        if valid(xp) then out[#out + 1] = { slot = s, pc = xp } end
    end
    return out
end
local function once(key, fmt, ...) if not R.logged[key] then R.logged[key] = true; rlog(fmt, ...) end end

-- the radar widget on a player's own HUD
local function radarOf(pc)
    for _, hud in ipairs(OK.hudWidgetsOf(pc) or {}) do
        local mm = subObj(hud, "BPW_UI_Minimap")
        local radar = mm and subObj(mm, "BPW_UI_HUDRadar")
        if radar then return radar end
    end
    return nil
end

-- a radar entry (the game keeps them as interfaces): the object behind it
local function objOf(e)
    local o = nil
    pcall(function() o = e:get() end)
    if o and not valid(o) then
        pcall(function() local x = o.ObjectPointer; if valid(x) then o = x end end)
        pcall(function() if not valid(o) then local x = o:GetObject(); if valid(x) then o = x end end end)
    end
    if not valid(o) then pcall(function() if valid(e) then o = e end end) end
    return valid(o) and o or nil
end
local function locAndYawOf(o)
    local l, yaw = nil, 0
    pcall(function() l = o:K2_GetActorLocation(); yaw = o:K2_GetActorRotation().Yaw end)
    if not l then
        pcall(function()
            local ow = o:GetOwner()
            l = ow:K2_GetActorLocation(); yaw = ow:K2_GetActorRotation().Yaw
        end)
    end
    if not l then pcall(function() l = o:K2_GetComponentLocation(); yaw = o:K2_GetComponentRotation().Yaw end) end
    if l and type(l.X) == "number" then return { X = l.X, Y = l.Y, Z = l.Z }, yaw or 0 end
    return nil
end

-- everything on the radar, by kind (read twice a second: the list changes slowly)
local function refreshObjects()
    local now = os.clock()
    if now - R.objsAt < (CFG.OWN_RADAR_LIST_EVERY or 1.0) then return R.objs end
    R.objsAt = now
    local list = {}
    local gs = FindFirstOf("GameStateBase")
    local mgr = nil
    pcall(function() mgr = gs:GetRadarManager() end)
    if not valid(mgr) then return list end
    local nl, no = 0, 0
    pcall(function()
        mgr.m_apLayers:ForEach(function(_, le)
            local layer = le:get()
            local info = nil
            pcall(function() info = layer.m_pStaticInfo end)
            if not valid(info) then return end
            nl = nl + 1
            local entry = { info = info, objs = {} }
            pcall(function()
                local inf = {}
                pcall(function() inf.order = info.m_iDrawOrder end)
                pcall(function() inf.clip = info.m_bClipObjectsOffRange end)
                pcall(function() inf.rot = info.m_bRotateObjects end)
                pcall(function() inf.rotOff = info.m_bRotateObjectsOffRange end)
                pcall(function() inf.closest = info.m_bShowOnlyClosestObject end)
                pcall(function() inf.hideCrypto = info.m_bHideForCrypto end)
                pcall(function() inf.poly = info.m_bPolygon_InRange end)
                pcall(function() local b = info.m_brush; inf.res = b.ResourceObject; inf.size = { X = b.ImageSize.X, Y = b.ImageSize.Y }; local t = b.TintColor.SpecifiedColor; inf.tint = { R = t.R, G = t.G, B = t.B, A = t.A } end)
                pcall(function() local b = info.m_brushOffRange; inf.resOff = b.ResourceObject; inf.sizeOff = { X = b.ImageSize.X, Y = b.ImageSize.Y }; local t = b.TintColor.SpecifiedColor; inf.tintOff = { R = t.R, G = t.G, B = t.B, A = t.A } end)
                entry.inf = inf
            end)
            pcall(function()
                layer.m_apObjects:ForEach(function(_, oe)
                    local o = objOf(oe)
                    -- (kept as the actor it belongs to: one position read per blip after)
                    if o then
                        local act = nil
                        pcall(function() o:K2_GetActorLocation(); act = o end)
                        if not act then pcall(function() local ow = o:GetOwner(); if valid(ow) then act = ow end end) end
                        if act then entry.objs[#entry.objs + 1] = act; no = no + 1 end
                    end
                end)
            end)
            list[#list + 1] = entry
        end)
    end)
    R.objs = list
    once("objs", "%d kinds of blip, %d things on the game's radar list", nl, no)
    if no == 0 and nl > 0 then once("objsNone", "the list's entries couldn't be read as objects") end
    return list
end

-- the mod's blips go into the game's own radar panel (its middle and scale are the game's),
-- and the game's own blips there are made see-through each update
-- the radar's real size on screen and in the world. Its picture radius was never read: a guessed
-- 110 stood in for it, so every blip's distance was off by however wrong that guess was. Read
-- again every 2 s, as the partner dots do (it can still be 0 just after joining).
local function readSize(r)
    if os.clock() < (r.sizeAt or 0) then return end
    r.sizeAt = os.clock() + 2.0
    local function num(f)
        local ok, v = pcall(function() return r.radar[f] end)
        return ok and type(v) == "number" and v > 1 and v or nil
    end
    r.canvasR = num("m_fCanvasRadius") or r.canvasR
    r.worldR = num("m_fWorldRadius") or r.worldR
    r.worldRUFO = num("m_fWorldRadiusUFO") or r.worldRUFO
    if r.canvasR and not r.sizeTold then
        r.sizeTold = true
        rlog("Player %d: the game's radar is %.0f across its radius, showing %s (saucer %s)", r.slot, r.canvasR, tostring(r.worldR), tostring(r.worldRUFO))
    end
end
-- the angle our layer needs for north to sit right for this camera. (The layer lies on the
-- game's own panel: when the game has turned that panel, its turn is taken off, or the blips
-- would turn twice - the partner dots found it turned on some radars.)
local function turnLayer(r, yaw)
    local pa = 0
    pcall(function() local a = r.game.RenderTransform.Angle; if type(a) == "number" then pa = a end end)
    local want = -yaw - pa
    if r.layerAng and math.abs(r.layerAng - want) < 0.3 then return end
    pcall(function() r.layer:SetRenderTransformAngle(want) end)
    r.layerAng = want
    if math.abs(pa) > 0.01 and not r.turnTold then r.turnTold = true; rlog("Player %d: the game turns this radar's panel itself (%.0f degrees): allowed for", r.slot, pa) end
end

local function setupRadar(slot, pc)
    local r = R.radars[slot]
    local radar = radarOf(pc)
    if not radar then return nil end
    if r and valid(r.game) and r.radarKey == keyOf(radar) then return r end
    if r then for _, bb in pairs(r.pool or {}) do pcall(function() if valid(bb.img) then bb.img:RemoveFromParent() end end) end end
    r = { slot = slot, radarKey = keyOf(radar), radar = radar, pool = {}, mine = {}, pc = pc }
    local game = nil
    pcall(function() game = radar.m_pCanvasPanel end)
    if not valid(game) then game = subObj(radar, "Canvas_RadarPanel") end
    if not valid(game) then once("noCanvas" .. slot, "Player %d's radar panel wasn't found", slot) return nil end
    r.game, r.canvas = game, game
    -- (a turning layer in the middle of the game's panel: the blips sit on it north-up and
    -- the whole layer turns with the camera, so a camera turn moves one thing, not every blip)
    if CFG.OWN_RADAR_LAYER ~= false then
        pcall(function()
            local tree = subObj(radar, "WidgetTree")
            local layer = StaticConstructObject(StaticFindObject("/Script/UMG.CanvasPanel"), tree, FName("OK_RadarLayer" .. slot))
            local sl = game:AddChildToCanvas(layer)
            sl:SetAnchors({ Minimum = { X = 0.5, Y = 0.5 }, Maximum = { X = 0.5, Y = 0.5 } })
            sl:SetAlignment({ X = 0.5, Y = 0.5 })
            sl:SetPosition({ X = 0, Y = 0 })
            sl:SetSize({ X = 0, Y = 0 })
            layer:SetVisibility(4)
            r.layer, r.canvas = layer, layer
        end)
    end
    readSize(r)
    R.radars[slot] = r
    rlog("Player %d's own radar: drawing into the game's panel (canvas radius %s, world radius %s)", slot, tostring(r.canvasR), tostring(r.worldR))
    return r
end

-- the game's own blips on that radar: see-through (and back when the mod lets go)
local function gameBlips(r, op)
    local sample = nil
    pcall(function()
        r.radar.m_apWidgetsInUse:ForEach(function(_, e)
            local pr = e:get()
            local w = pr.m_pWidget
            local wk = valid(w) and keyOf(w)
            if wk and not r.mine[wk] then
                -- (each game blip told once; a new one when the game adds it)
                r.hid = r.hid or {}
                if r.hid[wk] ~= op then w:SetRenderOpacity(op); r.hid[wk] = op end
                if not sample then sample = pr.m_pSlot end
            end
        end)
    end)
    -- (how the game places its blips: copied once for the mod's)
    if sample and not r.anch then
        pcall(function()
            local an, al = sample:GetAnchors(), sample:GetAlignment()
            r.anch = { Minimum = { X = an.Minimum.X, Y = an.Minimum.Y }, Maximum = { X = an.Maximum.X, Y = an.Maximum.Y } }
            r.align = { X = al.X, Y = al.Y }
            local ps, sz = sample:GetPosition(), sample:GetSize()
            once("sample", "the game places its blips with anchors %.2f,%.2f alignment %.2f,%.2f (one at %.0f,%.0f size %.0f x %.0f)",
                r.anch.Minimum.X, r.anch.Minimum.Y, r.align.X, r.align.Y, ps.X, ps.Y, sz.X, sz.Y)
        end)
    end
end

local function blip(r, i)
    local b = r.pool[i]
    if b and valid(b.img) then return b end
    local tree = subObj(r.radar, "WidgetTree")
    local img = tree and StaticConstructObject(StaticFindObject("/Script/UMG.Image"), tree, FName("OK_Blip" .. keyOf(r.canvas) .. "_" .. i)) or nil
    if not valid(img) then return nil end
    local sl = nil
    pcall(function() sl = r.canvas:AddChildToCanvas(img) end)
    if not sl then return nil end
    r.mine[keyOf(img)] = true
    if r.layer then
        pcall(function() sl:SetAnchors({ Minimum = { X = 0, Y = 0 }, Maximum = { X = 0, Y = 0 } }) end)
        pcall(function() sl:SetAlignment({ X = 0.5, Y = 0.5 }) end)
    else
        pcall(function() sl:SetAnchors(r.anch or { Minimum = { X = 0.5, Y = 0.5 }, Maximum = { X = 0.5, Y = 0.5 } }) end)
        pcall(function() sl:SetAlignment(r.align or { X = 0.5, Y = 0.5 }) end)
    end
    pcall(function() img:SetVisibility(4) end)
    b = { img = img, slot = sl }
    r.pool[i] = b
    return b
end

local function hideFrom(r, n)
    for i = n, #r.pool do
        local b = r.pool[i]
        if b and valid(b.img) and b.shown ~= false then pcall(function() b.img:SetVisibility(1) end); b.shown = false end
    end
end

local function restore(slot)
    local r = R.radars[slot]
    if not r then return end
    r.hid = {}; pcall(gameBlips, r, 1.0)
    if r.layer then pcall(function() r.layer:RemoveFromParent() end) end
    for _, bb in pairs(r.pool or {}) do pcall(function() if valid(bb.img) then bb.img:RemoveFromParent() end end) end
    R.radars[slot] = nil
end

local function drawRadar(slot, pc, objs)
    local r = setupRadar(slot, pc)
    if not r then return end
    local pawn = getPawn(pc)
    local me = pawn and locAndYawOf(pawn)
    if not me then return end
    local yaw = 0
    pcall(function() yaw = pc.PlayerCameraManager:GetCameraRotation().Yaw end)
    local inUFO = false
    pcall(function() inUFO = OK.nameOf(pawn):find("UFO", 1, true) ~= nil end)
    -- the game's own blips on this radar stay drawn but unseen (it keeps moving them)
    if os.clock() >= (r.hideAt or 0) then r.hideAt = os.clock() + 0.25; gameBlips(r, 0.0) end
    if r.layer then turnLayer(r, yaw) end
    readSize(r)
    local cr = (type(r.canvasR) == "number" and r.canvasR > 1) and r.canvasR or (CFG.OWN_RADAR_CANVAS_R or 110)
    local wr = inUFO and r.worldRUFO or r.worldR
    wr = (type(wr) == "number" and wr > 1) and wr or (CFG.OWN_RADAR_WORLD_R or 10000)
    local scale = cr / wr
    local ry = math.rad(yaw)
    local fx, fy = math.cos(ry), math.sin(ry)
    local n = 0
    local myKey = keyOf(pawn)
    -- (only what is near this player is looked at each update: the list held ~700 things,
    -- and reading every position 20 times a second was most of the frame)
    if r.candAt ~= R.objsAt then
        r.candAt = R.objsAt
        r.cand = {}
        local reach = math.max(wr, (type(r.worldRUFO) == "number" and r.worldRUFO or 0)) * (CFG.OWN_RADAR_KEEP or 1.6)
        local reach2 = reach * reach
        for ki, kind in ipairs(objs) do
            local inf0 = kind.inf or {}
            local keep = {}
            for _, o in ipairs(kind.objs) do
                local l = nil
                pcall(function() l = o:K2_GetActorLocation() end)
                if l then
                    local dx, dy = l.X - me.X, l.Y - me.Y
                    -- (pinned to the edge when far: those kinds keep everything)
                    if dx * dx + dy * dy < reach2 or ((not inf0.clip or inf0.closest) and #kind.objs <= 24) then keep[#keep + 1] = o end
                end
            end
            r.cand[ki] = keep
        end
    end
    for ki, kind in ipairs(objs) do
        local inf = kind.inf or {}
        if not (inf.hideCrypto and not inUFO) and not inf.poly then
            local picks = {}
            for _, o in ipairs(r.cand and r.cand[ki] or {}) do
                if valid(o) then
                    local l, oy = nil, 0
                    pcall(function() l = o:K2_GetActorLocation() end)
                    if l and (inf.rot or inf.rotOff) then pcall(function() oy = o:K2_GetActorRotation().Yaw end) end
                    if l and keyOf(o) ~= myKey then
                        local dx, dy = l.X - me.X, l.Y - me.Y
                        picks[#picks + 1] = { dx = dx, dy = dy, d = math.sqrt(dx * dx + dy * dy), yaw = oy }
                    end
                end
            end
            if inf.closest and #picks > 1 then
                table.sort(picks, function(a, b) return a.d < b.d end)
                picks = { picks[1] }
            end
            for _, p in ipairs(picks) do
                -- turned so the camera's forward is up (or north-up on the turning layer)
                local x, y
                if r.layer then
                    x, y = p.dy * scale, -p.dx * scale
                else
                    local fwd = p.dx * fx + p.dy * fy
                    local right = -p.dx * fy + p.dy * fx
                    x, y = right * scale, -fwd * scale
                end
                local dd = math.sqrt(x * x + y * y)
                local off = dd > cr
                if not (off and inf.clip) then
                    if off then x, y = x / dd * cr, y / dd * cr end
                    local res = off and (inf.resOff or inf.res) or inf.res
                    if valid(res) then
                        n = n + 1
                        local b = blip(r, n)
                        if b then
                            local size = (off and inf.sizeOff) or inf.size or { X = 16, Y = 16 }
                            if not (type(size.X) == "number" and size.X > 1) then size = { X = 16, Y = 16 } end
                            local tint = (off and inf.tintOff) or inf.tint or { R = 1, G = 1, B = 1, A = 1 }
                            pcall(function()
                                if b.res ~= res then
                                    -- (the game's whole brush first: picture, size, tint, its drawing mode)
                                    local okB = pcall(function() b.img:SetBrush(off and kind.info.m_brushOffRange or kind.info.m_brush) end)
                                    if not okB then b.img:SetBrushResourceObject(res) end
                                    b.res, b.whole = res, okB
                                    if not R.logged["brush" .. tostring(inf.order)] then
                                        R.logged["brush" .. tostring(inf.order)] = true
                                        rlog("blip kind %s: picture %s, size %.0f x %.0f (%s)", tostring(inf.order), OK.shortName(res) or "?", size.X, size.Y, okB and "whole brush" or "picture only")
                                    end
                                end
                                if not (b.sx == size.X and b.sy == size.Y) then b.slot:SetSize(size); b.sx, b.sy = size.X, size.Y end
                                -- (only what changed is told to the picture: every call costs)
                                if b.tintRes ~= res then
                                    b.tintRes = res
                                    b.img:SetColorAndOpacity(b.whole and { R = 1, G = 1, B = 1, A = 1 } or tint)
                                    b.slot:SetZOrder(inf.order or 0)
                                end
                                if not (b.px and math.abs(b.px - x) < 0.6 and math.abs(b.py - y) < 0.6) then
                                    b.slot:SetPosition({ X = x, Y = y }); b.px, b.py = x, y
                                end
                                local turn = (off and inf.rotOff) or (not off and inf.rot)
                                local ang
                                if r.layer then
                                    -- (on the layer: its own heading; a picture that mustn't turn is
                                    -- turned back against the layer, the small dots needn't be)
                                    ang = turn and (p.yaw or 0) or (off and math.deg(math.atan(y, x)) + 90 or ((size.X >= 20) and yaw or 0))
                                else
                                    ang = turn and ((p.yaw or 0) - yaw) or (off and math.deg(math.atan(y, x)) + 90 or 0)
                                end
                                if not (b.ang and math.abs(b.ang - ang) < 1) then b.img:SetRenderTransformAngle(ang); b.ang = ang end
                                if b.shown ~= true then b.img:SetVisibility(4); b.shown = true end
                            end)
                        end
                    end
                end
            end
        end
    end
    hideFrom(r, n + 1)
    if not R.logged["drew" .. slot] and n > 0 then R.logged["drew" .. slot] = true; rlog("Player %d's own radar: %d blips around them", slot, n) end
end

OK.onWorldChange(function() R.radars = {}; R.objs = {}; R.objsAt = -10 end)

OK.addTickJob("ownRadars", CFG.OWN_RADAR_EVERY or 0.1, function()
    local ps = players()
    local on = R.mode == "On" and #ps > 1
    if not on then
        for slot in pairs(R.radars) do restore(slot) end
        return
    end
    local gs = FindFirstOf("GameStateBase")
    local mainKey = nil
    pcall(function() mainKey = keyOf(gs.m_pLastKnownPrimaryPlayerPawn) end)
    if not R.logged.mainKey and mainKey then
        R.logged.mainKey = true
        local ks = {}
        for _, p in ipairs(ps) do ks[#ks + 1] = string.format("P%d %s", p.slot, tostring(keyOf(getPawn(p.pc)))) end
        rlog("main player %s; players %s", tostring(mainKey), table.concat(ks, ", "))
    end
    local objs = refreshObjects()
    for _, p in ipairs(ps) do
        local pawn = getPawn(p.pc)
        -- the main player's radar is the game's own, right as it is
        if valid(pawn) and keyOf(pawn) ~= mainKey then
            local okD, err = pcall(drawRadar, p.slot, p.pc, objs)
            if not okD then once("err" .. p.slot, "Player %d's own radar: %s", p.slot, tostring(err)) end
        elseif R.radars[p.slot] then
            restore(p.slot)
        end
    end
end)

-- the turning layers follow the cameras every frame (one call per radar)
OK.addTickJob("ownRadarTurn", 0.0, function()
    for _, r in pairs(R.radars) do
        if r.layer and valid(r.pc) then
            local yaw = nil
            pcall(function() yaw = r.pc.PlayerCameraManager:GetCameraRotation().Yaw end)
            if yaw then turnLayer(r, yaw) end
        end
    end
end)

-- The game's own radars (the default now): they worked for both players until someone
-- boosted, used the jetpack, got in or out of the saucer, or the game handed the "main
-- player" to the other one. Each time one of those happens, every radar is looked at again and
-- hooked back up (the radar feed decides afresh whether it is connected or needs feeding).
local watch = { last = {} }
OK.onWorldChange(function() watch.last = {} end)
OK.addTickJob("radarRehook", 0.1, function()
    if R.mode == "On" then return end
    local ps = players()
    if #ps < 2 then return end
    local why = nil
    local gs = FindFirstOf("GameStateBase")
    local mk = nil
    pcall(function() mk = keyOf(gs.m_pLastKnownPrimaryPlayerPawn) end)
    if mk ~= watch.last.main then if watch.last.main ~= nil then why = "the main player changed" end; watch.last.main = mk end
    for _, p in ipairs(ps) do
        local pawn = getPawn(p.pc)
        local pk = valid(pawn) and keyOf(pawn) or "-"
        local ufo = false
        pcall(function() ufo = OK.nameOf(pawn):find("UFO", 1, true) ~= nil end)
        local jet, dash = false, false
        pcall(function() local v = pawn.Mesh:GetAnimInstance().m_pVariables; jet = v.m_bJetpackDeployed == true; dash = v.m_bDashing == true end)
        local sig = pk .. (ufo and "U" or "") .. (jet and "J" or "") .. (dash and "D" or "")
        local was = watch.last[p.slot]
        if was and was ~= sig then
            why = why or string.format("Player %d %s", p.slot, (ufo and "is in the saucer") or (jet and "used the jetpack") or (dash and "boosted") or "changed body or landed")
        end
        watch.last[p.slot] = sig
    end
    if why then
        -- (once now and once just after, when the game has finished its own switch)
        if state.resetRadarState then pcall(state.resetRadarState) end
        OK.later(0.6, "radarRehookAgain", function() if state.resetRadarState then pcall(state.resetRadarState) end end)
        watch.n = (watch.n or 0) + 1
        if watch.n <= 10 or watch.n % 50 == 0 then rlog("radars hooked up again (%s)", why) end
    end
end)

state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = {
    key = "w_ownradar", page = 4, label = "Radars: the mod's own drawing for each player (instead of the game's, re-hooked)", options = { "Off", "On" },
    get = function() return R.mode end,
    set = function(v) R.mode = v; rlog("each player's own: %s", v) end }

log("Own radars: loaded (Trainer > World)")

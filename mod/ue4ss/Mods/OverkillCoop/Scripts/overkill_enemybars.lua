--[[
  MODDED ENEMIES' HEALTH BAR (build 352) - Keaton: "health bars" for the modded vehicles.

  Each player's part of the screen shows, top middle, the name and health of the nearest of
  the mod's own enemies within CFG.ENEMY_BAR_RANGE (150 m): the helicopter, the Majestic
  saucer, the dragon, the Area 42 jets and bombers. Drawn as the puppet card's bar is: a
  slanted row of pills in a thin rim, here orange. Hidden when none is near.
  Each enemy's file adds state.ourEnemies[name] = function() return { { n, f (0..1), l } } end.
  CFG.ENEMY_BARS = false turns it off. (Radar blips for them are not in yet: the radar has
  crashed the game before, so that waits for a safe way.)
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
state.ourEnemies = state.ourEnemies or {}

-- the Area 42 planes (the game's own characters: their health is the game's)
state.ourEnemies.planes = function()
    local J = state.area42J
    if not (J and J.jets and #J.jets > 0) then return nil end
    local out = {}
    for _, jet in ipairs(J.jets) do
        if valid(jet.a) and jet.at and jet.mode ~= "down" and jet.mode ~= "puppet" then
            local f = OK.healthRatio and OK.healthRatio(jet.a)
            if type(f) == "number" and f > 0 then out[#out + 1] = { n = jet.bomber and "Area 42 bomber" or "Area 42 jet", f = f, l = jet.at } end
        end
    end
    return out
end

-- (build 388, Keaton: "healthbars could be improved because if there is more than one of these
-- at a time it is not easy to tell what is going on. also could use a color and ui pass").
-- Now up to CFG.ENEMY_BAR_ROWS (3) of the nearest, one row each: its name, how far and which
-- way ("85 m, left"), and its health as pills coloured by how much is left (green, amber, red).
-- The one the player is looking at comes first, with a white name and a bright rim; the rest
-- are dimmed. The rim is the game HUD's cyan. Each player's own part of the screen, as before.
local PILLS = 20
local CYAN = { R = 0.25, G = 0.95, B = 1.0, A = 1 }
local CYAN_DIM = { R = 0.12, G = 0.45, B = 0.5, A = 0.8 }
local WHITE = { R = 1, G = 1, B = 1, A = 1 }
local GREY = { R = 0.7, G = 0.78, B = 0.8, A = 1 }
local DARK = { R = 0.05, G = 0.1, B = 0.12, A = 0.6 }
local function hpColour(f)
    if f > 0.5 then return { R = 0.35, G = 1.0, B = 0.45, A = 1 } end
    if f > 0.25 then return { R = 1.0, G = 0.75, B = 0.15, A = 1 } end
    return { R = 1.0, G = 0.22, B = 0.15, A = 1 }
end
local BARS = {}
OK.onWorldChange(function() BARS = {} end)

local function build(i, pc)
    local ui = state.wheelUI
    if not ui then return nil end
    local b = nil
    pcall(function()
        local w, tree = ui.newHost(pc)
        if not w then return end
        local U, nm = ui.U, ui.nm
        local card = ui.border(tree, { R = 0.0, G = 0.03, B = 0.05, A = 0.55 }, 6)
        local v = U("VerticalBox", tree, nm("EnBarV" .. i))
        local rows = {}
        for r = 1, math.max(1, math.min(4, CFG.ENEMY_BAR_ROWS or 3)) do
            local box = U("VerticalBox", tree, nm("EnBarR" .. i .. "_" .. r))
            local name = ui.textBlock(tree, "", r == 1 and 15 or 12, WHITE)
            pcall(function() name:SetJustification(1) end)
            pcall(function() local sl = box:AddChildToVerticalBox(name); sl:SetHorizontalAlignment(2) end)
            local rim = ui.border(tree, CYAN, 1)
            local glass = ui.border(tree, { R = 0.0, G = 0.04, B = 0.06, A = 0.85 }, 2)
            local row = U("HorizontalBox", tree, nm("EnBarRow" .. i .. "_" .. r))
            local pills = {}
            local pw, ph = r == 1 and 9 or 6, r == 1 and 12 or 8
            for k = 1, PILLS do
                local pb = ui.border(tree, CYAN, 0)
                pills[k] = pb
                pcall(function() local sl = row:AddChildToHorizontalBox(ui.sized(tree, pb, pw, ph)); sl:SetPadding({ Left = 1, Top = 0, Right = 1, Bottom = 0 }) end)
            end
            pcall(function() glass:SetContent(row) end)
            pcall(function() rim:SetContent(glass) end)
            pcall(function() rim:SetRenderShear({ X = -12, Y = 0 }) end)
            pcall(function() local sl = box:AddChildToVerticalBox(rim); sl:SetHorizontalAlignment(2) end)
            pcall(function() local sl = v:AddChildToVerticalBox(box); sl:SetHorizontalAlignment(2); sl:SetPadding({ Left = 0, Top = r == 1 and 0 or 4, Right = 0, Bottom = 0 }) end)
            rows[r] = { box = box, name = name, rim = rim, pills = pills, shown = {} }
        end
        pcall(function() card:SetContent(v) end)
        pcall(function() tree.RootWidget = card end)
        pcall(function() w:SetVisibility(1) end)
        if not pcall(function() w:AddToPlayerScreen(5) end) then return end
        pcall(function() w:SetAlignmentInViewport({ X = 0.5, Y = 0 }) end)
        b = { w = w, rows = rows, shown = {}, placeAt = 0 }
    end)
    if b then log("Enemy health bars: up on P%d's screen (%d rows)", i, #b.rows) end
    return b
end

-- which way it is from where the player looks, and how far
local function where(pc, pl, e)
    local dx, dy = e.l.X - pl.X, e.l.Y - pl.Y
    local d = math.sqrt(dx * dx + dy * dy + (e.l.Z - pl.Z) ^ 2)
    local yaw = 0
    pcall(function() yaw = pc.PlayerCameraManager:GetCameraRotation().Yaw end)
    local rel = (math.deg(math.atan(dy, dx)) - yaw + 540) % 360 - 180
    local side = math.abs(rel) < 25 and "ahead" or math.abs(rel) > 135 and "behind" or rel < 0 and "left" or "right"
    return d, rel, side
end

-- (build 394, Keaton: "sometimes they will keep healthbars on screen even when pilots dead and
-- nothing actively going on with said vehicle". A vehicle whose crew are all gone (or that has
-- settled empty) drops off the bars - back the moment it's hurt again (CFG.ENEMY_BAR_HURT_KEEP,
-- 12 s) or lifted with PK. Up to three of every kind show together, nearest or aimed first.)
local lastF = {}
OK.onWorldChange(function() lastF = {} end)
function state.enemyBarActive(e)
    local x = e.x
    if type(x) ~= "table" then return true end
    local k = tostring(x)
    local now = os.clock()
    local L = lastF[k]
    if not L or e.f < L.f - 0.001 then lastF[k] = { f = e.f, at = (L and now) or -100 } elseif e.f > L.f then L.f = e.f end
    L = lastF[k]
    if now - L.at < (CFG.ENEMY_BAR_HURT_KEEP or 12) or x.pk then return true end
    if x.empty then return false end
    if type(x.crew) == "table" and #x.crew > 0 then
        for _, c in ipairs(x.crew) do
            local a = type(c) == "table" and c.a or c
            if valid(a) and not (state.deadChar and state.deadChar(a)) then return true end
        end
        return false
    end
    return true
end
OK.addTickJob("enemyBars", 0.2, function()
    if CFG.ENEMY_BARS == false or not state.inLiveMap then return end
    local all = {}
    for _, f in pairs(state.ourEnemies) do
        local ok, list = pcall(f)
        if ok and type(list) == "table" then for _, e in ipairs(list) do if e.l and e.f and state.enemyBarActive(e) then all[#all + 1] = e end end end
    end
    local R = CFG.ENEMY_BAR_RANGE or 30000   -- (build 394: 300 m - a mix spread wider than 150 m showed one bar)
    local now = os.clock()
    for i, pc in ipairs(state.allPCs and state.allPCs() or {}) do
        local pw = valid(pc) and OK.getPawn(pc) or nil
        local okL, pl = pcall(function() return pw:K2_GetActorLocation() end)
        local near = {}
        if okL and pl then
            for _, e in ipairs(all) do
                local d, rel, side = where(pc, pl, e)
                if d < R then near[#near + 1] = { e = e, d = d, rel = rel, side = side } end
            end
            -- the one looked at (nearest the middle of the view, within 20 degrees) first, then by distance
            local aim, ad = nil, 20
            for _, x in ipairs(near) do if math.abs(x.rel) < ad then aim, ad = x, math.abs(x.rel) end end
            table.sort(near, function(a, c)
                if a == aim then return true elseif c == aim then return false end
                return a.d < c.d
            end)
            if aim then aim.aimed = true end
        end
        local b = BARS[i]
        if #near > 0 and not (b and valid(b.w)) then b = build(i, pc); BARS[i] = b end
        if b and valid(b.w) then
            if #near == 0 then
                if b.shown.vis ~= 1 then b.shown.vis = 1; pcall(function() b.w:SetVisibility(1) end) end
            else
                if b.shown.vis ~= 4 then b.shown.vis = 4; pcall(function() b.w:SetVisibility(4) end) end
                if now >= b.placeAt then
                    b.placeAt = now + 2
                    pcall(function()
                        local wbl = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
                        local size = wbl:GetViewportSize(OK.getWorld())
                        local aw, ah = state.wheelUI.areaOf(i, size)
                        b.w:SetPositionInViewport({ X = aw * 0.5, Y = ah * (CFG.ENEMY_BAR_Y or 0.07) }, true)
                    end)
                end
                for r, row in ipairs(b.rows) do
                    local x = near[r]
                    local sh = row.shown
                    if not x then
                        if sh.vis ~= 1 then sh.vis = 1; pcall(function() if valid(row.box) then row.box:SetVisibility(1) end end) end
                    else
                        if sh.vis ~= 4 then sh.vis = 4; pcall(function() if valid(row.box) then row.box:SetVisibility(4) end end) end
                        local txt = string.format("%s   %d m, %s", x.e.n or "?", math.floor(x.d / 100 + 0.5), x.side)
                        if sh.txt ~= txt then sh.txt = txt; pcall(state.wheelUI.setText, row.name, txt) end
                        local lead = x.aimed or (r == 1 and not near[1].aimed)
                        if sh.lead ~= lead then
                            sh.lead = lead
                            pcall(function() if valid(row.name) then row.name:SetColorAndOpacity({ SpecifiedColor = lead and WHITE or GREY, ColorUseRule = 0 }) end end)
                            pcall(function() if valid(row.rim) then row.rim:SetBrushColor(lead and CYAN or CYAN_DIM) end end)
                        end
                        local f = math.max(0, math.min(1, x.e.f))
                        local lit = math.max(0, math.min(PILLS, math.ceil(f * PILLS)))
                        local band = f > 0.5 and 1 or f > 0.25 and 2 or 3
                        if sh.lit ~= lit or sh.band ~= band then
                            sh.lit, sh.band = lit, band
                            local c = hpColour(f)
                            for k, pb in ipairs(row.pills) do pcall(function() pb:SetBrushColor(k <= lit and c or DARK) end) end
                        end
                    end
                end
            end
        end
    end
end)
if state.onPlayersDown then state.onPlayersDown("enemy bars", function() for _, b in pairs(BARS) do if valid(b.w) then pcall(function() b.w:SetVisibility(1) end) end end end) end
if state.HUD_JOBS then state.HUD_JOBS.enemyBars = true end

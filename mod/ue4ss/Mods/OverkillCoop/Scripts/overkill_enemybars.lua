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

local PILLS = 20
local ORANGE = { R = 1, G = 0.55, B = 0.12, A = 1 }
local DARK = { R = 0.18, G = 0.1, B = 0.05, A = 0.6 }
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
        local card = ui.border(tree, { R = 0.04, G = 0.02, B = 0.0, A = 0.6 }, 6)
        local v = U("VerticalBox", tree, nm("EnBarV" .. i))
        local name = ui.textBlock(tree, "", 15, ORANGE)
        pcall(function() name:SetJustification(1) end)
        pcall(function() local sl = v:AddChildToVerticalBox(name); sl:SetHorizontalAlignment(2) end)
        local rim = ui.border(tree, ORANGE, 1)
        local glass = ui.border(tree, { R = 0.05, G = 0.02, B = 0.0, A = 0.85 }, 3)
        local row = U("HorizontalBox", tree, nm("EnBarRow" .. i))
        local pills = {}
        for k = 1, PILLS do
            local pb = ui.border(tree, ORANGE, 0)
            pills[k] = pb
            pcall(function() local sl = row:AddChildToHorizontalBox(ui.sized(tree, pb, 9, 12)); sl:SetPadding({ Left = 2, Top = 0, Right = 2, Bottom = 0 }) end)
        end
        pcall(function() glass:SetContent(row) end)
        pcall(function() rim:SetContent(glass) end)
        pcall(function() rim:SetRenderShear({ X = -12, Y = 0 }) end)
        pcall(function() local sl = v:AddChildToVerticalBox(rim); sl:SetHorizontalAlignment(2) end)
        pcall(function() card:SetContent(v) end)
        pcall(function() tree.RootWidget = card end)
        pcall(function() w:SetVisibility(1) end)
        if not pcall(function() w:AddToPlayerScreen(5) end) then return end
        pcall(function() w:SetAlignmentInViewport({ X = 0.5, Y = 0 }) end)
        b = { w = w, name = name, pills = pills, shown = {}, placeAt = 0 }
    end)
    if b then log("Enemy health bar: up on P%d's screen", i) end
    return b
end

OK.addTickJob("enemyBars", 0.2, function()
    if CFG.ENEMY_BARS == false or not state.inLiveMap then return end
    local all = {}
    for _, f in pairs(state.ourEnemies) do
        local ok, list = pcall(f)
        if ok and type(list) == "table" then for _, e in ipairs(list) do all[#all + 1] = e end end
    end
    local R = CFG.ENEMY_BAR_RANGE or 15000
    local now = os.clock()
    for i, pc in ipairs(state.allPCs and state.allPCs() or {}) do
        local pw = valid(pc) and OK.getPawn(pc) or nil
        local okL, pl = pcall(function() return pw:K2_GetActorLocation() end)
        local best, bd = nil, R * R
        if okL and pl then
            for _, e in ipairs(all) do
                local d = (e.l.X - pl.X) ^ 2 + (e.l.Y - pl.Y) ^ 2 + (e.l.Z - pl.Z) ^ 2
                if d < bd then best, bd = e, d end
            end
        end
        local b = BARS[i]
        if best and not (b and valid(b.w)) then b = build(i, pc); BARS[i] = b end
        if b and valid(b.w) then
            if not best then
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
                if b.shown.n ~= best.n then b.shown.n = best.n; pcall(state.wheelUI.setText, b.name, best.n) end
                local lit = math.max(0, math.min(PILLS, math.ceil(best.f * PILLS)))
                if b.shown.lit ~= lit then
                    b.shown.lit = lit
                    for k, pb in ipairs(b.pills) do pcall(function() pb:SetBrushColor(k <= lit and ORANGE or DARK) end) end
                end
            end
        end
    end
end)
if state.onPlayersDown then state.onPlayersDown("enemy bars", function() for _, b in pairs(BARS) do if valid(b.w) then pcall(function() b.w:SetVisibility(1) end) end end end) end
if state.HUD_JOBS then state.HUD_JOBS.enemyBars = true end

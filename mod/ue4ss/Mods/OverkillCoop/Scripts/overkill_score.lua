--[[
    Third Eye Decalcified Co-op - the co-op scoreboard
    Trainer > Welcome > "Co-op scoreboard": kills, cars wrecked and brains extracted for each
    player, and the team's DNA earned, in a small panel at the top of the screen. A kill is
    credited to the player who was aiming closest at them when they died (the game doesn't
    say who killed whom), or the nearest player if nobody was. Says so when the lead changes.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
state.trainerExtras = state.trainerExtras or {}
local function slog(fmt, ...) log("Score: " .. fmt, ...) end
local function keyOf(o) local k = nil; pcall(function() k = tostring(o:GetAddress()) end); return k end
local function locOf(a) local l = nil; pcall(function() l = a:K2_GetActorLocation() end); return l end

local SC = { mode = "Off", p = {}, counted = {}, dna0 = nil, dnaGain = 0, leader = nil, hud = nil, seen = {} }
local function fresh() return { kills = 0, cars = 0, brains = 0 } end
local function reset()
    SC.p = { fresh(), fresh(), fresh(), fresh() }
    SC.counted, SC.dna0, SC.dnaGain, SC.leader, SC.seen = {}, nil, 0, nil, {}
end
reset()

local function controllers()
    local out = { { slot = 1, pc = OK.player1Controller and OK.player1Controller() or nil } }
    if valid(state.p2) then out[#out + 1] = { slot = 2, pc = state.p2 } end
    for s = 3, 4 do
        local xp = state.extraPlayers and state.extraPlayers[s]
        if valid(xp) then out[#out + 1] = { slot = s, pc = xp } end
    end
    return out
end

-- who gets it: whoever's camera points closest at the spot (within reach), else the nearest
local function creditFor(at)
    if not at then return nil end
    local bestA, bestDot, bestN, bestD = nil, CFG.SCORE_AIM_DOT or 0.9, nil, nil
    for _, c in ipairs(controllers()) do
        if valid(c.pc) then
            pcall(function()
                local cam = c.pc.PlayerCameraManager
                local cl, f = cam:GetCameraLocation(), cam:GetActorForwardVector()
                local dx, dy, dz = at.X - cl.X, at.Y - cl.Y, at.Z - cl.Z
                local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                if d > 1 and d < (CFG.SCORE_AIM_REACH or 12000) then
                    local dot = (dx * f.X + dy * f.Y + dz * f.Z) / d
                    if dot > bestDot then bestA, bestDot = c.slot, dot end
                end
                local pw = c.pc.Pawn
                local pl = valid(pw) and locOf(pw)
                if pl then
                    local dd = (pl.X - at.X) ^ 2 + (pl.Y - at.Y) ^ 2
                    if not bestD or dd < bestD then bestN, bestD = c.slot, dd end
                end
            end)
        end
    end
    return bestA or bestN
end

local function isPlayerPawn(a)
    for _, c in ipairs(controllers()) do
        local pw = nil
        if valid(c.pc) then pcall(function() pw = c.pc.Pawn end) end
        if valid(pw) and keyOf(pw) == keyOf(a) then return true end
    end
    return false
end

local function count(kind, at, key, what)
    if SC.mode == "Off" then return end
    if key then
        if SC.counted[key] then return end
        SC.counted[key] = true
    end
    local who = creditFor(at)
    if not who or not SC.p[who] then return end
    SC.p[who][kind] = SC.p[who][kind] + 1
    if CFG.SCORE_LOG_EACH == true then slog("P%d +1 %s (%s)", who, kind, what or "?") end
end

-- a death: the game's own death-stat change for people (and a slow check as a back-up)
local hooked = false
local function hook()
    if hooked then return end
    hooked = true
    local okP = pcall(RegisterHook, "/Script/BFGCore.BFGNPCCharacterGameplay:OnDeathStatChanged", function(ctx, actor)
        local a, at = nil, nil
        pcall(function() a = actor:get() end)
        if not valid(a) then pcall(function() a = ctx:get() end) end
        if valid(a) then at = locOf(a) end
        local k = valid(a) and keyOf(a) or nil
        OK.runGame("scoreDeath", function()
            if valid(a) and state.deadChar and not state.deadChar(a) then return end   -- (a stat change that wasn't a death)
            if valid(a) and isPlayerPawn(a) then return end
            count("kills", at, k, valid(a) and OK.shortName(a:GetClass()) or nil)
        end)
    end)
    local okC = false
    for _, fn in ipairs({ "/Script/BFGCore.BFGWheeledVehicle:OnVehicleDeath", "/Script/BFGCore.BFGBasicVehicle:OnVehicleDeath" }) do
        local ok = pcall(RegisterHook, fn, function(ctx)
            local v = nil
            pcall(function() v = ctx:get() end)
            local at = valid(v) and locOf(v) or nil
            local k = valid(v) and ("car" .. keyOf(v)) or nil
            OK.runGame("scoreCar", function() count("cars", at, k, "vehicle") end)
        end)
        okC = okC or ok
    end
    local okB = pcall(RegisterHook, "/Script/BFGCore.BFGMentalAbility_Holobob:OnBrainExtracted", function(ctx, target)
        local at = nil
        pcall(function() local l = target:get():K2_GetActorLocation(); at = { X = l.X, Y = l.Y, Z = l.Z } end)
        OK.runGame("scoreBrain", function() count("brains", at, nil, "brain") end)
    end)
    slog("watching deaths %s, wrecks %s, brains %s", okP and "yes" or "no", okC and "yes" or "no", okB and "yes" or "no")
end

-- back-up: people seen alive, then seen dead, count too (if the hook didn't)
OK.addTickJob("scoreWatch", 1.0, function()
    if SC.mode == "Off" or not state.wheelNpcs then return end
    for _, n in ipairs(state.wheelNpcs()) do
        local k = valid(n) and keyOf(n)
        if k then
            local dead = state.deadChar and state.deadChar(n)
            if not dead then SC.seen[k] = true
            elseif SC.seen[k] and not SC.counted[k] then count("kills", locOf(n), k, "seen dead") end
        end
    end
    -- the team's DNA: what's been gained since the board started
    pcall(function()
        local dna = OK.player1Controller().PlayerState.m_iDNA
        if type(dna) == "number" then
            if SC.dna0 and dna > SC.dna0 then SC.dnaGain = SC.dnaGain + (dna - SC.dna0) end
            SC.dna0 = dna
        end
    end)
end)

------------------------------------------------------------------------------------------
-- The panel
------------------------------------------------------------------------------------------
local function points(s) return s.kills + s.cars * 3 + s.brains * 5 end
local function hudOff()
    if SC.hud and valid(SC.hud.w) then pcall(function() SC.hud.w:RemoveFromParent() end) end
    SC.hud = nil
end
local function hudBuild()
    local ui = state.wheelUI
    if not ui then return end
    local pc = OK.player1Controller()
    local w, tree = ui.newHost(pc)
    if not w then return end
    local U, nm, COL = ui.U, ui.nm, ui.COL
    local card = ui.border(tree, { R = 0.0, G = 0.06, B = 0.09, A = 0.62 }, 8)
    local v = U("VerticalBox", tree, nm("ScoreV"))
    local lines = {}
    local head = ui.textBlock(tree, "CO-OP SCORE", 13, COL.cyan)
    pcall(function() local sl = v:AddChildToVerticalBox(head); sl:SetHorizontalAlignment(2) end)
    for k = 1, 4 do
        local t = ui.textBlock(tree, "", 13, COL.white)
        pcall(function() local sl = v:AddChildToVerticalBox(t); sl:SetHorizontalAlignment(2) end)
        lines[k] = t
    end
    pcall(function() card:SetContent(v) end)
    pcall(function() tree.RootWidget = card end)
    pcall(function() w:SetVisibility(4) end)
    if not pcall(function() w:AddToViewport(5) end) then return end
    pcall(function() w:SetAlignmentInViewport({ X = 0.5, Y = 0 }) end)
    SC.hud = { w = w, head = head, lines = lines, shown = {}, placeAt = 0 }
    slog("scoreboard on screen")
end
local PCOL = { { R = 0.3, G = 0.95, B = 1, A = 1 }, { R = 1, G = 0.85, B = 0.3, A = 1 }, { R = 0.6, G = 1, B = 0.4, A = 1 }, { R = 1, G = 0.5, B = 0.9, A = 1 } }
OK.addTickJob("scoreHud", 0.5, function()
    if SC.mode == "Off" then if SC.hud then hudOff() end return end
    if state.hudAllHidden or state.trainerOpen then if SC.hud then pcall(function() SC.hud.w:SetVisibility(1) end) end return end
    if not (SC.hud and valid(SC.hud.w)) then pcall(hudBuild) end
    local h = SC.hud
    if not h then return end
    pcall(function() local vv = h.w:GetVisibility(); if vv ~= 4 then h.w:SetVisibility(4) end end)
    local now = os.clock()
    if now >= h.placeAt then
        h.placeAt = now + 2
        pcall(function()
            local wbl = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
            local size = wbl:GetViewportSize(OK.getWorld())
            h.w:SetPositionInViewport({ X = size.X * 0.5, Y = (CFG.SCORE_TOP or 12) }, true)
        end)
    end
    local ui = state.wheelUI
    local present, best, bestPts, tie = {}, nil, -1, false
    for _, c in ipairs(controllers()) do present[c.slot] = true end
    for k = 1, 4 do
        local s = SC.p[k]
        local str = ""
        if present[k] then
            str = string.format("P%d   %d kills   %d cars   %d brains   (%d)", k, s.kills, s.cars, s.brains, points(s))
            local pts = points(s)
            if pts > bestPts then best, bestPts, tie = k, pts, false elseif pts == bestPts then tie = true end
        end
        if h.shown[k] ~= str then
            h.shown[k] = str
            pcall(ui.setText, h.lines[k], str)
            pcall(ui.setColor, h.lines[k], PCOL[k])
            pcall(function() h.lines[k]:SetVisibility(str == "" and 1 or 4) end)
        end
    end
    local head = string.format("CO-OP SCORE      team DNA +%d", SC.dnaGain)
    if h.shown.head ~= head then h.shown.head = head; pcall(ui.setText, h.head, head) end
    -- the lead changing hands
    local count2 = 0
    for _ in pairs(present) do count2 = count2 + 1 end
    if count2 > 1 and best and not tie and bestPts > 0 and SC.leader ~= best then
        if SC.leader and state.toast then pcall(state.toast, string.format("Player %d takes the lead!", best), 3) end
        SC.leader = best
    end
end)

state.trainerExtras[#state.trainerExtras + 1] = { key = "x_scoreboard", page = 1, label = "Co-op scoreboard (kills, cars, brains)",
    options = { "Off", "On", "On (start over)" },
    get = function() return SC.mode end,
    set = function(v)
        if v == "On (start over)" then reset(); v = "On" end
        SC.mode = v
        if v ~= "Off" then hook() else hudOff() end
        slog("%s", v)
    end }
OK.onWorldChange(function() SC.hud = nil; SC.seen = {}; SC.dna0 = nil end)

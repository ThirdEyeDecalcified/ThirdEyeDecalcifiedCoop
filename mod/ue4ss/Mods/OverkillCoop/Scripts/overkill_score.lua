--[[
    Third Eye Decalcified Co-op - the scoreboard
    Trainer > Welcome > "Scoreboard": one score for everyone playing (works solo too), and a
    row of little pictures of what's been destroyed - civilians, enemies, robots and turrets,
    bosses, cows, cars, trucks, tanks, brains taken - each with its count, plus the DNA earned.
    The pictures are the game's own map icons.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
state.trainerExtras = state.trainerExtras or {}
local function slog(fmt, ...) log("Score: " .. fmt, ...) end
local keyOf = OK.keyOf   -- (the shared one: no new function made per call)
local function locOf(a) local ok, l = pcall(function() return a:K2_GetActorLocation() end); return ok and l or nil end

local ICON_DIR = "/Game/UI/Textures/basic/Frames/"
local KINDS = {
    { key = "civ",    icon = "Tex2D_Icon_Map_NPC_Civ_png",     pts = 1,  col = { R = 0.85, G = 0.9, B = 0.95, A = 1 } },
    { key = "enemy",  icon = "Tex2D_Icon_Map_NPC_Hostile_png", pts = 1,  col = { R = 1, G = 0.45, B = 0.35, A = 1 } },
    { key = "robot",  icon = "Tex2D_Icon_Map_Tesla_png",       pts = 1,  col = { R = 0.5, G = 0.85, B = 1, A = 1 } },
    { key = "boss",   icon = "Tex2D_Icon_Map_Kill_png",        pts = 1, col = { R = 1, G = 0.85, B = 0.2, A = 1 } },
    { key = "cow",    icon = "Tex2D_Icon_Map_cow_png",         pts = 1,   col = { R = 0.95, G = 0.95, B = 0.95, A = 1 } },
    { key = "car",    icon = "Tex2D_Icon_Map_Car_png",         pts = 1,  col = { R = 0.85, G = 0.9, B = 0.95, A = 1 } },
    { key = "truck",  icon = "Tex2D_Icon_Map_truck_png",       pts = 1,  col = { R = 0.85, G = 0.9, B = 0.95, A = 1 } },
    { key = "tank",   icon = "Tex2D_Icon_Map_Tank_png",        pts = 1, col = { R = 1, G = 0.6, B = 0.3, A = 1 } },
    { key = "brain",  icon = "Tex2D_Icon_Map_extract_png",     pts = 1,  col = { R = 1, G = 0.5, B = 0.9, A = 1 } },
    { key = "dna",    icon = "Tex2D_Icon_Map_dna_png",         pts = 0,   col = { R = 0.3, G = 1, B = 0.5, A = 1 } },
}
for _, k in ipairs(KINDS) do if state.bankAdd then pcall(state.bankAdd, ICON_DIR .. k.icon .. "." .. k.icon) end end

local SC = { mode = "Off", n = {}, counted = {}, dna0 = nil, hud = nil, seen = {} }
local function reset()
    SC.n, SC.counted, SC.dna0, SC.seen = {}, {}, nil, {}
    for _, k in ipairs(KINDS) do SC.n[k.key] = 0 end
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
local function isPlayerPawn(a)
    for _, c in ipairs(controllers()) do
        local pw = nil
        if valid(c.pc) then pcall(function() pw = c.pc.Pawn end) end
        if valid(pw) and keyOf(pw) == keyOf(a) then return true end
    end
    return false
end
local function has(n, list) for _, w in ipairs(list) do if n:find(w, 1, true) then return true end end return false end
local function personKind(a)
    local n = ""
    pcall(function() n = OK.nameOf(a:GetClass()) or "" end)
    if has(n, { "Cow" }) then return "cow" end
    if has(n, { "Armquist", "Roboprez", "Silhouette", "Boss" }) then return "boss" end
    if has(n, { "Robot", "Turret", "PowerSuit", "Powersuit", "Mech", "Sentry", "Drone", "Tesla" }) then return "robot" end
    if has(n, { "Enemy", "Cop", "Police", "Soldier", "Military", "Army", "Majestic", "Agent", "Marine", "Guard" }) then return "enemy" end
    return "civ"
end
local function carKind(v)
    local n = ""
    pcall(function() n = OK.nameOf(v:GetClass()) or "" end)
    if has(n, { "Tank" }) then return "tank" end
    if has(n, { "Truck", "Van", "Bus", "Jeep" }) then return "truck" end
    return "car"
end
local function count(kind, key)
    if SC.mode == "Off" or not SC.n[kind] then return end
    if key then
        if SC.counted[key] then return end
        SC.counted[key] = true
    end
    SC.n[kind] = SC.n[kind] + 1
end

-- a death: the game's own death-stat change for people, vehicle deaths, brains taken (and a
-- slow check as a back-up for people)
local hooked = false
local function hook()
    if hooked then return end
    hooked = true
    local okP = pcall(RegisterHook, "/Script/BFGCore.BFGNPCCharacterGameplay:OnDeathStatChanged", function(ctx, actor)
        local a = nil
        pcall(function() a = actor:get() end)
        if not valid(a) then pcall(function() a = ctx:get() end) end
        if not valid(a) then return end
        local k, kind = keyOf(a), personKind(a)
        OK.runGame("scoreDeath", function()
            if valid(a) and state.deadChar and not state.deadChar(a) then return end   -- (a stat change that wasn't a death)
            if valid(a) and isPlayerPawn(a) then return end
            count(kind, k)
        end)
    end)
    local okC = false
    for _, fn in ipairs({ "/Script/BFGCore.BFGWheeledVehicle:OnVehicleDeath", "/Script/BFGCore.BFGBasicVehicle:OnVehicleDeath" }) do
        local ok = pcall(RegisterHook, fn, function(ctx)
            local v = nil
            pcall(function() v = ctx:get() end)
            if not valid(v) then return end
            local k, kind = "car" .. (keyOf(v) or ""), carKind(v)
            OK.runGame("scoreCar", function() count(kind, k) end)
        end)
        okC = okC or ok
    end
    local okB = pcall(RegisterHook, "/Script/BFGCore.BFGMentalAbility_Holobob:OnBrainExtracted", function()
        OK.runGame("scoreBrain", function() count("brain", nil) end)
    end)
    slog("watching deaths %s, wrecks %s, brains %s", okP and "yes" or "no", okC and "yes" or "no", okB and "yes" or "no")
end

OK.addTickJob("scoreWatch", 1.0, function()
    if SC.mode == "Off" then return end
    for _, n in ipairs(state.wheelNpcs and state.wheelNpcs() or {}) do
        local k = valid(n) and keyOf(n)
        if k then
            local dead = state.deadChar and state.deadChar(n)
            if not dead then SC.seen[k] = true
            elseif SC.seen[k] and not SC.counted[k] and not isPlayerPawn(n) then count(personKind(n), k) end
        end
    end
    -- DNA earned since the board started
    pcall(function()
        local dna = OK.player1Controller().PlayerState.m_iDNA
        if type(dna) == "number" then
            if SC.dna0 and dna > SC.dna0 then SC.n.dna = SC.n.dna + (dna - SC.dna0) end
            SC.dna0 = dna
        end
    end)
end)

------------------------------------------------------------------------------------------
-- The panel: SCORE (one point for everything destroyed: 1, 2, 3...) and a row of icon +
-- count (only what's been destroyed shows)
------------------------------------------------------------------------------------------
local function total()
    local t = 0
    for _, k in ipairs(KINDS) do t = t + SC.n[k.key] * k.pts end
    return t
end
local function hudOff()
    if SC.hud and valid(SC.hud.w) then pcall(function() SC.hud.w:RemoveFromParent() end) end
    SC.hud = nil
end
local function hudBuild()
    local ui = state.wheelUI
    if not ui then return end
    local w, tree = ui.newHost(OK.player1Controller())
    if not w then return end
    local U, nm, COL = ui.U, ui.nm, ui.COL
    local card = ui.border(tree, { R = 0.0, G = 0.06, B = 0.09, A = 0.6 }, 8)
    local v = U("VerticalBox", tree, nm("ScoreV"))
    local head = ui.textBlock(tree, "SCORE 0", 18, COL.cyan)
    pcall(function() local sl = v:AddChildToVerticalBox(head); sl:SetHorizontalAlignment(2) end)
    local row = U("HorizontalBox", tree, nm("ScoreRow"))
    local slots, missing = {}, {}
    local size = CFG.SCORE_ICON or 26
    for _, k in ipairs(KINDS) do
        local box = U("HorizontalBox", tree, nm("ScoreK"))
        local tex = StaticFindObject(ICON_DIR .. k.icon .. "." .. k.icon)
        local img = nil
        if valid(tex) then
            img = U("Image", tree, nm("ScoreI"))
            pcall(function() img:SetBrushFromTexture(tex, false) end)
            pcall(function() img:SetColorAndOpacity(k.col) end)
            pcall(function() local sl = box:AddChildToHorizontalBox(ui.sized(tree, img, size, size)); sl:SetVerticalAlignment(2) end)
        else
            missing[#missing + 1] = k.key
            local t0 = ui.textBlock(tree, k.key, 11, k.col)
            pcall(function() local sl = box:AddChildToHorizontalBox(t0); sl:SetVerticalAlignment(2) end)
        end
        local num = ui.textBlock(tree, "0", 15, COL.white)
        pcall(function() local sl = box:AddChildToHorizontalBox(num); sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 4, Top = 0, Right = 0, Bottom = 0 }) end)
        pcall(function() local sl = row:AddChildToHorizontalBox(box); sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 8, Top = 2, Right = 8, Bottom = 2 }) end)
        pcall(function() box:SetVisibility(1) end)
        slots[k.key] = { box = box, num = num }
    end
    pcall(function() local sl = v:AddChildToVerticalBox(row); sl:SetHorizontalAlignment(2) end)
    pcall(function() card:SetContent(v) end)
    pcall(function() tree.RootWidget = card end)
    pcall(function() w:SetVisibility(4) end)
    if not pcall(function() w:AddToViewport(5) end) then return end
    pcall(function() w:SetAlignmentInViewport({ X = 0.5, Y = 0 }) end)
    SC.hud = { w = w, head = head, slots = slots, shown = {}, placeAt = 0 }
    slog("scoreboard on screen%s", #missing > 0 and (" (pictures not loaded: " .. table.concat(missing, ", ") .. ")") or "")
end
OK.addTickJob("scoreHud", 0.5, function()
    if SC.mode == "Off" then if SC.hud then hudOff() end return end
    if state.hudAllHidden or state.trainerOpen then if SC.hud then pcall(function() if valid(SC.hud.w) then SC.hud.w:SetVisibility(2) end end) end return end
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
    local head = "SCORE " .. tostring(total())
    if h.shown.head ~= head then h.shown.head = head; pcall(ui.setText, h.head, head) end
    for _, k in ipairs(KINDS) do
        local n = SC.n[k.key]
        local sl = h.slots[k.key]
        if sl and h.shown[k.key] ~= n then
            h.shown[k.key] = n
            pcall(ui.setText, sl.num, tostring(n))
            pcall(function() if valid(sl.box) then sl.box:SetVisibility(n > 0 and 4 or 1) end end)
        end
    end
end)

state.trainerExtras[#state.trainerExtras + 1] = { key = "x_scoreboard", page = 1, label = "Scoreboard (what you've destroyed)",
    options = { "Off", "On", "On (start over)" },
    get = function() return SC.mode end,
    set = function(v)
        if v == "On (start over)" then reset(); v = "On" end
        SC.mode = v
        if v ~= "Off" then hook() else hudOff() end
        slog("%s", v)
    end }
OK.onWorldChange(function() SC.hud = nil; SC.seen = {}; SC.dna0 = nil end)

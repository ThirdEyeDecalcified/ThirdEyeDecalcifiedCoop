--[[
    Third Eye Decalcified Co-op - Players 3 and 4 (groundwork, TEST)
    Adds a third and fourth local player next to Player 1, each with their own controller,
    body, part of the screen, HUD and name tag. Players 1 and 2 are left exactly as they are.
    Not there yet: pads 3 and 4 driving them (the controller DLL routes pad 2 only so far),
    and everything the mod adds for Player 2 (PK arcs, lock-on, wheel, skins...).
    Trainer > Players: "Players 3 and 4". Ctrl+Shift+F3 / Ctrl+Shift+F4 add or remove them too.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local getPawn = OK.getPawn

state.extraPlayers = state.extraPlayers or {}     -- [3] / [4] = controller
local TAG_COLORS = { [3] = { R = 255, G = 40, B = 40, A = 255 }, [4] = { R = 40, G = 110, B = 255, A = 255 } }   -- P3 red, P4 blue
local tags = {}                                     -- [slot] = text actor over that player's head

local function setLayout()
    -- three players: Player 1 gets the whole top half (the "favour top" layout)
    pcall(function()
        local gms = StaticFindObject("/Script/EngineSettings.Default__GameMapsSettings")
        gms.ThreePlayerSplitscreenLayout = 0
    end)
end

local function nextToP1(pc, slot, toPc)
    local p1 = getPawn(toPc or OK.player1Controller())
    local pw = getPawn(pc)
    if not (valid(p1) and valid(pw)) then return false end
    local ok = pcall(function()
        local l = p1:K2_GetActorLocation()
        local r = p1:K2_GetActorRotation()
        local side = slot == 3 and -250 or 250
        local yaw = math.rad(r.Yaw)
        local at = { X = l.X - math.sin(yaw) * side - math.cos(yaw) * 150, Y = l.Y + math.cos(yaw) * side - math.sin(yaw) * 150, Z = l.Z + 40 }
        pw:K2_SetActorLocation(at, false, {}, true)
        pw:K2_SetActorRotation(r, true)
    end)
    return ok
end

local function moveHud(pc)
    for i, w in ipairs(OK.hudWidgetsOf(pc)) do
        if valid(w) then
            pcall(function() w:RemoveFromParent() end)
            pcall(function() w:SetOwningPlayer(pc) end)
            pcall(function() w:AddToPlayerScreen(i - 1) end)
        end
    end
end

local function makeTag(slot, pw)
    -- the co-op tags (name, distance, skin icon) cover Players 3 and 4 now
    if OK.CFG.PARTNER_MARKERS then return end
    local cls = StaticFindObject("/Script/Engine.TextRenderActor")
    if not (valid(cls) and valid(pw)) then return end
    pcall(function()
        local a = OK.getWorld():SpawnActor(cls, pw:K2_GetActorLocation(), { Pitch = 0, Yaw = 0, Roll = 0 })
        local tr = a.TextRender
        tr:K2_SetText(FText("P" .. slot))
        tr:SetTextRenderColor(TAG_COLORS[slot])
        tr:SetHorizontalAlignment(1)
        pcall(function() tr:SetWorldSize(40) end)
        a:SetActorEnableCollision(false)
        pcall(function() a:SetOwner(pw) end)
        pcall(function() tr:SetOwnerNoSee(true) end)     -- not over your own head
        a:K2_AttachToActor(pw, FName("None"), 2, 1, 1, false)
        a:K2_SetActorRelativeLocation({ X = 0, Y = 0, Z = 130 }, false, {}, true)
        tags[slot] = a
    end)
end

local function addPlayer(slot)
    if valid(state.extraPlayers[slot]) then return end
    -- the game counts local players in order: without Player 2, a "Player 3" would take Player 2's
    -- place (and pad 2 would drive it), so Player 2 has to be in first
    if not valid(state.p2) then log("Player %d: bring in Player 2 first (Start on pad 2)", slot) return end
    if slot == 4 and not valid(state.extraPlayers[3]) then addPlayer(3) end
    local world, statics = OK.getWorld(), OK.getStatics()
    if not (world and statics) then return end
    setLayout()
    local ok, pc = pcall(function() return statics:CreatePlayer(world, slot - 1, true) end)
    if not (ok and valid(pc)) then log("Player %d: couldn't be created (%s)", slot, tostring(pc)) return end
    state.extraPlayers[slot] = pc
    log("=== Player %d joined (ControllerId %d, TEST: no pad yet) ===", slot, slot - 1)
    for _, t in ipairs({ 0.1, 0.6, 1.5 }) do OK.later(t, "padlinkSoon" .. slot .. t, function() if state.padlinkSoon then pcall(state.padlinkSoon) end end) end
    nextToP1(pc, slot)
    OK.later(0.1, "p" .. slot .. "NextToP1", function() if valid(pc) then nextToP1(pc, slot) end end)
    OK.later(1.0, "p" .. slot .. "Setup", function()
        if not valid(pc) then return end
        nextToP1(pc, slot)
        moveHud(pc)
        makeTag(slot, getPawn(pc))
        -- same look settings as Player 2 (up/down on the right stick was the wrong way round)
        if OK.CFG.P2_INVERT_LOOK_Y then
            pcall(function() StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):ExecuteConsoleCommand(OK.getWorld(), "InvertAxisKey Gamepad_RightY", pc) end)
        end
        if OK.CFG.P2_INVERT_LOOK_X then
            pcall(function() StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):ExecuteConsoleCommand(OK.getWorld(), "InvertAxisKey Gamepad_RightX", pc) end)
        end
        log("Player %d: body %s, HUD on their own part of the screen", slot, OK.shortName(getPawn(pc)))
        -- the same pass Player 2 gets: nothing of theirs may point at Player 1's things
        -- (a few frames later, not in the same frame as the HUD move: joining stuttered)
        OK.later(OK.CFG.JOIN_STEP_GAP or 0.08, "p" .. slot .. "RewireNow", function() if valid(pc) and state.rewirePlayer then pcall(state.rewirePlayer, pc, "Player " .. slot) end end)
        OK.later(2.0, "p" .. slot .. "Rewire", function() if valid(pc) and state.rewirePlayer then pcall(state.rewirePlayer, pc, "Player " .. slot .. " +2s") end end)
        OK.later(0.3, "p" .. slot .. "Upgrades", function() if valid(pc) and state.syncProgressTo then pcall(state.syncProgressTo, pc, "Player " .. slot) end end)
    end)
end

local function removePlayer(slot)
    if slot == 3 and valid(state.extraPlayers[4]) then removePlayer(4) end
    -- (out of their saucer first, back in their own body)
    if state.trXSaucer then pcall(state.trXSaucer, slot, "On foot") end
    local pc = state.extraPlayers[slot]
    state.extraPlayers[slot] = nil
    if valid(tags[slot]) then pcall(function() tags[slot]:K2_DestroyActor() end) end
    tags[slot] = nil
    if valid(pc) then pcall(function() OK.getStatics():RemovePlayer(pc, true) end) end
    -- forget everything that pointed at this player's things, so a rejoin starts clean (as for Player 2)
    if state.slotLeft then pcall(state.slotLeft, slot) end
    if state.wheelPlayerLeft then pcall(state.wheelPlayerLeft, slot) end
    if not valid(pc) then return end
    log("=== Player %d left ===", slot)
end
-- after a game over: a Player 3 / 4 with no living body gets a fresh one from the game
-- (RestartPlayer), then their HUD and tag are set up again
state.partyFixBodies = function()
    for slot = 3, 4 do
        local pc = state.extraPlayers and state.extraPlayers[slot]
        if valid(pc) then
            local pw = getPawn(pc)
            local hp = valid(pw) and OK.healthRatio(pw) or nil
            local dead = not valid(pw) or (type(hp) == "number" and hp <= 0.001)
            pcall(function() if valid(pw) and pw:IsDead() then dead = true end end)
            if dead then
                local gm = nil
                pcall(function() gm = OK.getStatics():GetGameMode(OK.getWorld()) end)
                if valid(pw) then pcall(function() pc:UnPossess() end); pcall(function() pw:K2_DestroyActor() end) end
                local ok = valid(gm) and pcall(function() gm:RestartPlayer(pc) end)
                log("Player %d had no living body after the game over: %s", slot, ok and "given a new one" or "couldn't restart them")
                OK.later(1.0, "p" .. slot .. "Reborn", function()
                    if not valid(pc) then return end
                    nextToP1(pc, slot)
                    moveHud(pc)
                    if valid(tags[slot]) then pcall(function() tags[slot]:K2_DestroyActor() end) end
                    makeTag(slot, getPawn(pc))
                end)
            else
                nextToP1(pc, slot)
            end
        end
    end
end
-- teleport combo: Players 3 and 4 come to whoever pressed it
state.partyBringTo = function(toPc)
    for slot = 3, 4 do
        local pc = state.extraPlayers and state.extraPlayers[slot]
        if valid(pc) and OK.keyOf(pc) ~= OK.keyOf(toPc) then nextToP1(pc, slot, toPc) end
    end
end
state.removeExtraPlayers = function() removePlayer(3) end
state.partyAdd = function(slot) return addPlayer(slot) end
state.partyRemove = function(slot) return removePlayer(slot) end

-- the tags turn to face Player 1's camera (they read backwards otherwise)
OK.addTickJob("partyTags", 0.1, function()
    if not (tags[3] or tags[4]) then return end
    local cam = nil
    pcall(function() cam = OK.player1Controller().PlayerCameraManager:GetCameraLocation() end)
    if not cam then return end
    for _, a in pairs(tags) do
        if valid(a) then
            pcall(function()
                local l = a:K2_GetActorLocation()
                local yaw = math.deg(math.atan(cam.Y - l.Y, cam.X - l.X))
                a:K2_SetActorRotation({ Pitch = 0, Yaw = yaw, Roll = 0 }, false)
            end)
        end
    end
end)

-- Players 3 and 4 have no downed / revive system yet: instead of dying (the game has no way
-- back for them) they're knocked out: back to full and next to Player 1
OK.addTickJob("partyKnockout", 0.0, function()   -- every frame: one big hit must not get through
    if OK.CFG.DOWNED_SYSTEM then return end   -- the downed / revive system looks after Players 3 and 4 now
    local g = state.trGod
    for slot = 3, 4 do
        local god = g == "On" or g == "Both players" or g == "All players" or g == ("Player " .. slot .. " only")
        local pc = state.extraPlayers[slot]
        local pw = valid(pc) and getPawn(pc) or nil
        if valid(pw) then
            local hp = OK.healthRatio(pw)
            if god then
                if type(hp) == "number" and hp < 1.0 then pcall(function() OK.setRatio(OK.stat(pw, "m_pHealthStat"), 1.0) end) end
                pcall(function() OK.setRatio(OK.stat(pw, "m_pShieldStat"), 1.0) end)
            elseif type(hp) == "number" and hp <= 0.35 then
                -- knocked out: never a real death (that's a game over for everyone).
                -- Back to full health, a few seconds of cover, next to Player 1
                pcall(function() OK.setRatio(OK.stat(pw, "m_pHealthStat"), 1.0) end)
                pcall(function() OK.setRatio(OK.stat(pw, "m_pShieldStat"), 1.0) end)
                state.partySafeUntil = state.partySafeUntil or {}
                state.partySafeUntil[slot] = os.clock() + 3.0
                nextToP1(pc, slot)
                log("Player %d was knocked out: back on their feet next to Player 1", slot)
            elseif state.partySafeUntil and os.clock() < (state.partySafeUntil[slot] or 0) then
                pcall(function() OK.setRatio(OK.stat(pw, "m_pHealthStat"), 1.0) end)
            end
        end
    end
end)

-- map changes: take them out first, like Player 2
OK.onWorldChange(function() state.extraPlayers = {}; tags = {} end)
if type(RegisterLoadMapPreHook) == "function" then
    pcall(function() RegisterLoadMapPreHook(function() pcall(removePlayer, 3) end) end)
end

for slot, key in pairs({ [3] = Key.F3, [4] = Key.F4 }) do
    RegisterKeyBind(key, { ModifierKey.CONTROL, ModifierKey.SHIFT }, function()
        OK.runGame("extraPlayer" .. slot, function()
            if valid(state.extraPlayers[slot]) then removePlayer(slot) else addPlayer(slot) end
        end)
    end)
end

state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = {
    key = "x_party", page = 12, label = "Players 3 and 4 (Ctrl+Y adds the next player, Ctrl+I takes the last one out)",
    options = { "Off", "Player 3", "Players 3 + 4" },
    get = function()
        if valid(state.extraPlayers[4]) then return "Players 3 + 4" end
        if valid(state.extraPlayers[3]) then return "Player 3" end
        return "Off"
    end,
    set = function(v)
        if v == "Off" then removePlayer(3)
        elseif v == "Player 3" then removePlayer(4); addPlayer(3)
        else addPlayer(3); addPlayer(4) end
    end,
    reset = function() removePlayer(3) end,
}

log("Players 3 and 4: groundwork loaded (Trainer > Players, or Ctrl+Shift+F3 / Ctrl+Shift+F4)")

-- Player 1's lock-on crosshair (the game's focused-target widget) is a screen-space widget
-- component, and those draw on every split-screen view. Tie it to Player 1's view only.
OK.addTickJob("partyLockMarker", 1.0, function()
    -- 3-4 players only: with two this same widget is the PK yellow marker Player 2 needs
    local any = false
    for slot = 3, 4 do if valid(state.extraPlayers[slot]) then any = true end end
    if not any then return end
    local p1 = OK.player1Controller()
    local lp = nil
    pcall(function() lp = p1.Player end)
    if not valid(lp) then return end
    local gs = FindFirstOf("GameStateBase")
    local okM, mgr = pcall(function() return gs:GetHighlightableSceneObjectManager() end)
    if not (okM and valid(mgr)) then return end
    for _, name in ipairs({ "m_pFocusedOpportunityWidget_Mental", "m_pFocusedOpportunityWidget_Weapon", "m_pFocusedOpportunityWidget" }) do
        local comp = OK.subObj(mgr, name)
        if comp then
            local okO, cur = pcall(function() return comp:GetOwnerPlayer() end)
            if not (okO and valid(cur) and OK.keyOf(cur) == OK.keyOf(lp)) then
                local ok = pcall(function() comp:SetOwnerPlayer(lp) end)
                if not state["lockMarkerLogged" .. name] then
                    state["lockMarkerLogged" .. name] = true
                    log("Lock-on crosshair %s: only on Player 1's screen %s", name, ok and "(set)" or "(couldn't set)")
                end
            end
        end
    end
end)

-- Crosshair middle (the game's three-star crosshair) for Players 2-4 with three or four in.
-- With three players, Player 3's middle went missing on the bottom-right screen (the hexagon
-- around it was in place); with four, everyone's was fine. Twice a second each player's middle
-- is found where it was last drawn: if it is outside that player's own part of the screen, it is
-- slid to where it belongs there (the middle across, the game's crosshair height down - the same
-- spot the controller DLL aims them at). One drawn inside its own view is never touched.
-- CFG.PARTY_STAR_FIX = false: off.
;(function()
    local S = { imgs = {}, imgsAt = -10, moved = {}, logged = {} }
    OK.onWorldChange(function() S.imgs, S.imgsAt, S.moved, S.logged = {}, -10, {}, {} end)
    local function centreOf(im)
        local out = nil
        pcall(function()
            local sbl = StaticFindObject("/Script/UMG.Default__SlateBlueprintLibrary")
            local geo = im:GetCachedGeometry()
            local size = sbl:GetLocalSize(geo)
            if not (size and size.X > 0) then return end
            local pix, vp = {}, {}
            sbl:LocalToViewport(OK.getWorld(), geo, { X = size.X / 2, Y = size.Y / 2 }, pix, vp)
            if type(pix.X) == "number" then out = { X = pix.X, Y = pix.Y } end
        end)
        return out
    end
    -- each player's own part of the screen, as the engine lays it out (Player 1 across the top
    -- with three; quarters with four) - the same as the controller DLL's
    local function viewOf(slot, n, w, h)
        if n == 3 then
            if slot == 1 then return 0, 0, w, h / 2 end
            return (slot == 3) and w / 2 or 0, h / 2, w / 2, h / 2
        end
        return (slot == 2 or slot == 4) and w / 2 or 0, slot >= 3 and h / 2 or 0, w / 2, h / 2
    end
    OK.addTickJob("partyStarFix", 0.5, function()
        local n = 1 + (valid(state.p2) and 1 or 0) + (valid(state.extraPlayers[3]) and 1 or 0) + (valid(state.extraPlayers[4]) and 1 or 0)
        if CFG.PARTY_STAR_FIX == false or n < 3 then
            -- (back to one or two players: the game's own place again)
            for k, e in pairs(S.moved) do
                if valid(e.w) then pcall(function() e.w:SetRenderTranslation({ X = e.baseX, Y = e.baseY }) end) end
                S.moved[k] = nil
            end
            return
        end
        local now = os.clock()
        if now - S.imgsAt > 2 then
            -- (the middles' pictures, looked up every 2 s: looking every time cost a lot)
            S.imgsAt = now
            local l = {}
            for _, im in ipairs(FindAllOf("Image") or {}) do
                local okF, full = pcall(function() return im:GetFullName() end)
                full = okF and tostring(full) or ""
                if not full:find("Default__", 1, true) and full:find("BPW_UI_3StarCrosshair_C_", 1, true) then l[#l + 1] = im end
            end
            S.imgs = l
        end
        local lib = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
        local w, h, scale = nil, nil, 1
        pcall(function() local v = lib:GetViewportSize(OK.getWorld()); w, h = v.X, v.Y end)
        pcall(function() local v = lib:GetViewportScale(OK.getWorld()); if type(v) == "number" and v > 0 then scale = v end end)
        if type(w) ~= "number" or w <= 0 then return end
        -- each middle widget's owner, and where its shown pictures are on the screen
        local byOwner = {}
        for _, im in ipairs(S.imgs) do
            local shown = false
            pcall(function() shown = im:IsVisible() and im:GetRenderOpacity() > 0.01 end)
            if valid(im) and shown then
                local wd = nil
                pcall(function() wd = im:GetOuter(); while valid(wd) and not OK.shortName(wd):find("3StarCrosshair", 1, true) do wd = wd:GetOuter() end end)
                local own = nil
                pcall(function() own = OK.keyOf(wd:GetOwningPlayer()) end)
                local c = own and centreOf(im)
                if c then
                    local o = byOwner[own] or { pts = {} }
                    byOwner[own] = o
                    o.w = o.w or wd
                    o.pts[#o.pts + 1] = c
                end
            end
        end
        for slot = 2, 4 do
            local pc = slot == 2 and state.p2 or state.extraPlayers[slot]
            local o = valid(pc) and byOwner[OK.keyOf(pc)]
            if o and o.w and #o.pts > 0 then
                local sx, sy = 0, 0
                for _, c in ipairs(o.pts) do sx, sy = sx + c.X, sy + c.Y end
                sx, sy = sx / #o.pts, sy / #o.pts
                local ox, oy, vw, vh = viewOf(slot, n, w, h)
                local inside = sx >= ox and sx <= ox + vw and sy >= oy and sy <= oy + vh
                local e = S.moved[OK.keyOf(o.w)]
                if not inside or e then
                    local off = -0.3
                    pcall(function() local v = OK.subObj(getPawn(pc), "m_pTargetComponent").m_fCrosshairOffsetY; if type(v) == "number" and v > -1 and v < 1 then off = v end end)
                    local tx, ty = ox + vw / 2, oy + (off + 1) * vh / 2
                    local dx, dy = tx - sx, ty - sy
                    -- (once moved, kept on that spot: only a big change is followed)
                    -- (and never twice on the same reading: where it was drawn is only known again
                    -- once it has been drawn after the last move)
                    local fresh = not (e and e.sx and math.abs(e.sx - sx) < 0.5 and math.abs(e.sy - sy) < 0.5)
                    if fresh and (not inside or dx * dx + dy * dy > 30 * 30) then
                        if not e then
                            local bx, by = 0, 0
                            pcall(function() local t = o.w.RenderTransform.Translation; bx, by = t.X, t.Y end)
                            e = { w = o.w, baseX = bx, baseY = by, x = bx, y = by }
                            S.moved[OK.keyOf(o.w)] = e
                        end
                        e.x, e.y = e.x + dx / scale, e.y + dy / scale
                        e.sx, e.sy = sx, sy
                        pcall(function() o.w:SetRenderTranslation({ X = e.x, Y = e.y }) end)
                        local tag = slot .. ":" .. n .. ":" .. math.floor(dx / 100) .. ":" .. math.floor(dy / 100)
                        if not S.logged[tag] then
                            S.logged[tag] = true
                            log("Crosshair middle P%d (%d players): was drawn at %.0f,%.0f, %s their view -> moved to %.0f,%.0f",
                                slot, n, sx, sy, inside and "inside" or "OUTSIDE", tx, ty)
                        end
                    end
                end
            end
        end
    end)
end)()

-- Start on pad 3 / 4 (from the DLL): join, or hold it 2 s to drop out, like Player 2
OK.addTickJob("partyPadStart", 0.25, function()
    local f = io.open("padrouter_party_request.txt", "r")
    if not f then return end
    local text = f:read("*a") or ""
    f:close()
    os.remove("padrouter_party_request.txt")
    for word, who in text:gmatch("(%a+)(%d)") do
        local slot = tonumber(who)
        if slot == 3 or slot == 4 then
            if word == "join" then
                log("Start on pad %d: Player %d joins", slot, slot)
                OK.runGame("padJoin" .. slot, function() addPlayer(slot) end)
            elseif word == "drop" then
                log("Start held on pad %d: Player %d drops out", slot, slot)
                OK.runGame("padDrop" .. slot, function() removePlayer(slot) end)
            end
        end
    end
end)

-- PLAYERS 3 AND 4, WHAT'S GOING ON: a line per player in every Guide-button snapshot (their
-- body, where it is, health, whether their pad is reaching them, their camera, HUD, wheel and
-- PK), and every 20 s while they're in: how much of that time their pad was felt and how far
-- they moved - so "Player 3 can't move" or "Player 4's screen is wrong" can be told apart.
local PAD_KEYS = { "Gamepad_FaceButton_Bottom", "Gamepad_FaceButton_Right", "Gamepad_FaceButton_Left", "Gamepad_FaceButton_Top",
    "Gamepad_LeftShoulder", "Gamepad_RightShoulder", "Gamepad_LeftTrigger", "Gamepad_RightTrigger", "Gamepad_Special_Right", "Gamepad_Special_Left",
    "Gamepad_DPad_Up", "Gamepad_DPad_Down", "Gamepad_DPad_Left", "Gamepad_DPad_Right", "Gamepad_LeftThumbstick", "Gamepad_RightThumbstick" }
local function padFelt(pc)
    for _, k in ipairs(PAD_KEYS) do if OK.kbDown(pc, k) then return k end end
    for _, a in ipairs({ "Gamepad_LeftX", "Gamepad_LeftY", "Gamepad_RightX", "Gamepad_RightY" }) do
        local ok, v = pcall(function() return pc:GetInputAnalogKeyState({ KeyName = FName(a) }) end)
        if ok and type(v) == "number" and math.abs(v) > 0.25 then return a end
    end
    return nil
end
local function slotPC(slot)
    if slot == 1 then return OK.player1Controller() end
    if slot == 2 then return state.p2 end
    return state.extraPlayers and state.extraPlayers[slot]
end
state.partyReport = function()
    if not (valid(state.extraPlayers[3]) or valid(state.extraPlayers[4])) then return end
    local p1l = nil
    pcall(function() p1l = getPawn(OK.player1Controller()):K2_GetActorLocation() end)
    for slot = 1, 4 do
        local pc = slotPC(slot)
        if valid(pc) then
            local pw = getPawn(pc)
            local l, cl = nil, nil
            pcall(function() l = pw:K2_GetActorLocation() end)
            pcall(function() cl = pc.PlayerCameraManager:GetCameraLocation() end)
            local hp = valid(pw) and OK.healthRatio(pw) or nil
            local huds = 0
            pcall(function() for _, w in ipairs(OK.hudWidgetsOf(pc)) do if valid(w) and w:IsInViewport() then huds = huds + 1 end end end)
            local P = state.wheelP and state.wheelP[slot]
            log("  Player %d: %s%s, health %s, pad %s, camera %s, HUD widgets on screen %d, concentration %s, PK %s",
                slot, valid(pw) and OK.shortName(pw) or "NO BODY",
                (l and p1l and slot > 1) and string.format(" %.0f m from P1", math.sqrt((l.X - p1l.X) ^ 2 + (l.Y - p1l.Y) ^ 2) / 100) or "",
                type(hp) == "number" and string.format("%d%%", math.floor(hp * 100 + 0.5)) or "?",
                padFelt(pc) or "idle right now",
                (cl and l) and string.format("%.0f m from the body", math.sqrt((cl.X - l.X) ^ 2 + (cl.Y - l.Y) ^ 2 + (cl.Z - l.Z) ^ 2) / 100) or "?",
                huds, P and string.format("%.2f", P.pool or -1) or "?",
                (state.pkHolding and state.pkHolding[slot]) and "holding" or "-")
        elseif slot >= 3 then
            log("  Player %d: not in", slot)
        end
    end
end
do
    local watch = {}
    OK.addTickJob("partyInputWatch", 0.1, function()
        local now = os.clock()
        for slot = 3, 4 do
            local pc = state.extraPlayers[slot]
            if valid(pc) then
                local w = watch[slot]
                if not w then w = { t0 = now, ticks = 0, felt = 0, moved = 0, last = nil }; watch[slot] = w end
                w.ticks = w.ticks + 1
                if padFelt(pc) then w.felt = w.felt + 1 end
                local l = nil
                pcall(function() l = getPawn(pc):K2_GetActorLocation() end)
                if l and w.last then w.moved = w.moved + math.sqrt((l.X - w.last.X) ^ 2 + (l.Y - w.last.Y) ^ 2) end
                w.last = l
                if now - w.t0 >= 20 then
                    log("Player %d over the last 20 s: pad felt %d%% of the time, moved %.0f m%s", slot, math.floor(w.felt / math.max(1, w.ticks) * 100 + 0.5), w.moved / 100,
                        (w.felt == 0) and " - NOTHING from their pad reached them" or "")
                    watch[slot] = nil
                end
            else
                watch[slot] = nil
            end
        end
    end)
end

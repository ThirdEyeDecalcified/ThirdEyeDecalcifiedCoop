--[[
    Third Eye Decalcified Co-op - free camera for filming (NumPad . or Ctrl+Shift+F12)
    A free-flying camera that goes through anything, shown over the WHOLE screen (split screen
    or not), with every HUD (the game's and the mod's) hidden. Nobody's view or controls are
    touched: however many players there are, they all keep playing underneath. The camera
    films into a picture that covers the screen; Ctrl+Shift+F12 again takes it away.
    Keys (free while the camera is on; only Player 2's optional keyboard mode also uses them):
      NumPad 8 / 5 / 4 / 6 or the arrow keys   forward / back / left / right
      Page Up / Page Down    up / down
      Mouse, or NumPad 7 / 9 and 1 / 3   look around (turn / tilt)
      NumPad + / -           faster / slower (hold Left Shift: 4x)
      NumPad * / /           zoom in / out
]]

local OK = OverkillCoop
if not OK then return end
local state, log, valid = OK.state, OK.log, OK.valid
local CFG = OK.CFG or {}

local cam = nil          -- the scene capture (the free camera)
local reticle = nil      -- the reticle viewer's widget (NumPad -)
local screen = nil       -- the full-screen picture it films into
local fc = { on = false, speed = 900, fov = 90, yaw = 0, pitch = 0, hidden = {}, texts = {} }

local function key(pc, name) return OK.kbDown(pc, name) end
local function axis(pc, name)
    local ok, v = pcall(function() return pc:GetInputAnalogKeyState({ KeyName = FName(name) }) end)
    return (ok and type(v) == "number") and v or 0
end

-- every HUD off: the game's widgets, the mod's, and the words floating in the world
local function hideAll()
    for _, w in ipairs(FindAllOf("UserWidget") or {}) do
        if valid(w) then
            local k = OK.keyOf(w)
            if screen and k == OK.keyOf(screen) then
                -- the free camera's own picture stays
            elseif reticle and k == OK.keyOf(reticle) then
                -- the reticle viewer stays too
            elseif valid(state.trainerWidget) and k == OK.keyOf(state.trainerWidget) then
                -- and the trainer menu (that's where you switch this off)
            elseif fc.hidden[k] == nil then
                local okS, vis = pcall(function() return w:GetVisibility() end)
                -- anything showing (0 visible, 3/4 visible but not clickable), wherever it sits
                if okS and (vis == 0 or vis == 3 or vis == 4) then
                    fc.hidden[k] = { w = w, vis = vis }
                    pcall(function() w:SetVisibility(2) end)
                end
            elseif fc.hidden[k] then
                pcall(function() w:SetVisibility(2) end)
            end
        end
    end
    -- health bars and tags drawn in the world (widget components): left out of the camera's
    -- picture only, so nobody's own view changes
    if valid(cam) then
        for _, wc in ipairs(FindAllOf("WidgetComponent") or {}) do
            if valid(wc) then pcall(function() cam.CaptureComponent2D:HideComponent(wc) end) end
        end
    end
    for _, a in ipairs(FindAllOf("TextRenderActor") or {}) do
        if valid(a) then
            local k = OK.keyOf(a)
            if not fc.texts[k] then
                local okH, h = pcall(function() return a.bHidden end)
                fc.texts[k] = { a = a, was = okH and h or false }
            end
            pcall(function() a:SetActorHiddenInGame(true) end)
        end
    end
end
local function showAll()
    for _, e in pairs(fc.hidden) do
        if e and valid(e.w) then pcall(function() e.w:SetVisibility(e.vis) end) end
    end
    for _, e in pairs(fc.texts) do
        if valid(e.a) then pcall(function() e.a:SetActorHiddenInGame(e.was == true) end) end
    end
    fc.hidden, fc.texts = {}, {}
end

-- a widget to hold the picture: an empty copy of one of the game's own HUD widgets
local function makeScreen(rt)
    local pc = OK.player1Controller()
    local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    local template = nil
    for _, hud in ipairs(OK.hudWidgetsOf(pc)) do
        local note = OK.subObj(hud, "BPW_HUD_TextNotification")
        if note then template = note break end
        template = template or hud
    end
    if not (valid(wbl) and template) then return nil end
    local ok, w = pcall(function() return wbl:Create(OK.getWorld(), template:GetClass(), pc) end)
    if not (ok and valid(w)) then return nil end
    local tree = OK.subObj(w, "WidgetTree")
    local img = tree and StaticConstructObject(StaticFindObject("/Script/UMG.Image"), tree, FName("OK_FreecamImage"))
    if not valid(img) then return nil end
    -- a black sheet under the picture: the picture goes through the game's additive UI
    -- material (the way the gun pictures show), and over black that's exactly the picture,
    -- with nothing of the game's own view showing through
    local ov = StaticConstructObject(StaticFindObject("/Script/UMG.Overlay"), tree, FName("OK_FreecamSheet"))
    local black = StaticConstructObject(StaticFindObject("/Script/UMG.Image"), tree, FName("OK_FreecamBlack"))
    -- (the UI material showed the picture in black and white: the picture goes in plain now,
    -- in full colour; the trainer row "Free camera picture" switches back to the material)
    local mid = ((fc.colourWay == "UI material (black and white)" or CFG.FREECAM_UI_MATERIAL == true) and state.gunUiBrush) and state.gunUiBrush(rt) or nil
    if mid then pcall(function() img:SetBrushFromMaterial(mid) end) else pcall(function() img:SetBrushResourceObject(rt) end) end
    if valid(ov) and valid(black) then
        pcall(function() black:SetColorAndOpacity({ R = 0, G = 0, B = 0, A = 1 }) end)
        for _, c in ipairs({ black, img }) do
            pcall(function()
                local sl = ov:AddChildToOverlay(c)
                sl:SetHorizontalAlignment(0); sl:SetVerticalAlignment(0)
            end)
        end
    end
    log("Free camera picture: through the %s", mid and "UI material, black sheet under it" or "plain picture")
    -- (if that didn't take, the picture showed as a plain white screen: put it in the brush
    -- directly, then have the image pick the change up)
    local how = "brush call"
    local okR, res = pcall(function() return img.Brush.ResourceObject end)
    if not (okR and valid(res)) then
        how = "brush field"
        pcall(function() img.Brush.ResourceObject = rt end)
        pcall(function() img.Brush.DrawAs = 3 end)          -- as an image
        pcall(function() img:SynchronizeProperties() end)
        okR, res = pcall(function() return img.Brush.ResourceObject end)
    end
    pcall(function() img:SetBrushSize({ X = rt.SizeX or 1920, Y = rt.SizeY or 1080 }) end)
    pcall(function() img:SetColorAndOpacity({ R = 1, G = 1, B = 1, A = 1 }) end)
    log("Free camera picture: camera image %s (%s)", (okR and valid(res)) and "attached" or "NOT attached", how)
    pcall(function() tree.RootWidget = (valid(ov) and valid(black)) and ov or img end)
    -- on the viewport itself (not a player's part of it): the whole screen, above every HUD
    -- but under the trainer menu (200), so the menu can still switch it off
    pcall(function() w:AddToViewport(150) end)
    return w
end

-- The free camera: split screen goes off for the moment (the engine's own "use split
-- screen" setting) and Player 1's view is handed to a flying camera, so it fills the whole
-- screen while both players keep their characters and keep playing. Everything comes back
-- when it's switched off. (It used to film into a picture over the screen: that showed white,
-- and the split stayed underneath.)
local function splitSettings() return StaticFindObject("/Script/EngineSettings.Default__GameMapsSettings") end
local function hideWorldBars(on)
    if on then
        fc.bars = fc.bars or {}
        for _, wc in ipairs(FindAllOf("WidgetComponent") or {}) do
            local k = valid(wc) and OK.keyOf(wc)
            if k and not fc.bars[k] then
                local okV, vis = pcall(function() return wc:IsVisible() end)
                if okV and vis then fc.bars[k] = wc; pcall(function() wc:SetVisibility(false, true) end) end
            end
        end
    else
        for _, wc in pairs(fc.bars or {}) do if valid(wc) then pcall(function() wc:SetVisibility(true, true) end) end end
        fc.bars = {}
    end
end
-- while the keyboard or mouse is flying the camera, Player 1's character doesn't take that
-- movement / look too (the engine keeps a count, so it's only ever switched once each way)
local function blockP1(on)
    if (fc.blocked or false) == on then return end
    local pc = fc.blockPc or OK.player1Controller()
    if on then fc.blockPc = OK.player1Controller(); pc = fc.blockPc end
    if valid(pc) then
        pcall(function() pc:SetIgnoreMoveInput(on) end)
        pcall(function() pc:SetIgnoreLookInput(on) end)
    end
    fc.blocked = on
    if not on then fc.blockPc = nil end
    if not fc.blockLogged then fc.blockLogged = true; log("Free camera: Player 1's own movement held while the keyboard / mouse flies the camera") end
end
-- Picture mode (the default): the free camera is a scene capture filming into a picture that
-- covers the screen, and Player 1's real view never moves off Crypto. The game aims every
-- shot from the player's own camera, so handing the view to a flying camera made Crypto
-- fire wherever the free camera looked; now he fires where his body / crosshair points.
fc.picture = CFG.FREECAM_PICTURE ~= false
local function setFov(v)
    if not valid(cam) then return end
    if fc.isCapture then pcall(function() cam.CaptureComponent2D.FOVAngle = v end)
    else pcall(function() cam.CameraComponent:SetFieldOfView(v) end) end
end
local function startPicture(pc, loc, rot)
    local world = OK.getWorld()
    local ok, a = pcall(function() return world:SpawnActor(StaticFindObject("/Script/Engine.SceneCapture2D"), loc, rot) end)
    if not (ok and valid(a)) then log("Free camera (picture): the camera couldn't be made") return false end
    local cc = a.CaptureComponent2D
    local w, h = 1920, 1080
    pcall(function()
        local vs = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary"):GetViewportSize(world)
        if vs and vs.X and vs.X > 100 then w, h = vs.X, vs.Y end
    end)
    local sc = CFG.FREECAM_RES or 1.0
    w, h = math.floor(w * sc), math.floor(h * sc)
    local rt = nil
    pcall(function() rt = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary"):CreateRenderTarget2D(world, w, h, 2, { R = 0, G = 0, B = 0, A = 1 }) end)
    if not valid(rt) then log("Free camera (picture): no picture %dx%d could be made", w, h); pcall(function() a:K2_DestroyActor() end) return false end
    if state.keepObj then pcall(state.keepObj, rt) end
    pcall(function() cc.TextureTarget = rt end)
    pcall(function() cc.CaptureSource = CFG.FREECAM_SOURCE or 2 end)   -- the finished picture (lighting, effects, colour grading)
    pcall(function() cc.FOVAngle = fc.fov end)
    pcall(function() cc.bCaptureOnMovement = true end)
    -- no motion blur in the picture (it smeared everything while the camera turned)
    pcall(function()
        local pp = cc.PostProcessSettings
        pp.bOverride_MotionBlurAmount = true
        pp.MotionBlurAmount = 0
        cc.PostProcessSettings = pp
    end)
    pcall(function() cc.PostProcessSettings.bOverride_MotionBlurAmount = true; cc.PostProcessSettings.MotionBlurAmount = 0 end)
    pcall(function() cc.ShowFlagSettings = { { ShowFlagName = "MotionBlur", Enabled = false } } end)
    -- the same look as the game's own camera: its eye adaptation (brightness) carries over
    -- frame to frame like the real view's, and Crypto's camera's own picture settings are used
    pcall(function() cc.bAlwaysPersistRenderingState = true end)
    -- (Crypto's camera's own picture settings came out too saturated: only used when picked)
    if fc.lookWay == "Crypto's camera settings" then
        pcall(function()
            local fcam = OK.getPawn(pc).m_pFollowCamera
            cc.PostProcessSettings = fcam.PostProcessSettings
            cc.PostProcessBlendWeight = fcam.PostProcessBlendWeight
        end)
    end
    -- smoothing over frames (the game's anti-aliasing): without it the picture looked grainy
    pcall(function() cc.ShowFlagSettings = { { ShowFlagName = "MotionBlur", Enabled = false }, { ShowFlagName = "TemporalAA", Enabled = true }, { ShowFlagName = "AntiAliasing", Enabled = true }, { ShowFlagName = "Grain", Enabled = false } } end)
    pcall(function() cc.PostProcessSettings.bOverride_MotionBlurAmount = true; cc.PostProcessSettings.MotionBlurAmount = 0 end)
    pcall(function() cc.bCaptureEveryFrame = true end)
    -- (a filmed picture came out about a third of a stop darker than the game's own view, with
    -- the same light: it's brightened by that much, adjustable on the trainer)
    pcall(function()
        local pp = cc.PostProcessSettings
        local base = 0
        if pp.bOverride_AutoExposureBias then base = pp.AutoExposureBias or 0 end
        pp.bOverride_AutoExposureBias = true
        pp.AutoExposureBias = base + (fc.ev or 0.35)
        cc.PostProcessSettings = pp
    end)
    cam, fc.isCapture, fc.rt = a, true, rt
    -- the world's health bars / tags are left out of the picture only
    for _, wc in ipairs(FindAllOf("WidgetComponent") or {}) do
        if valid(wc) then pcall(function() cc:HideComponent(wc) end) end
    end
    screen = makeScreen(rt)
    if not valid(screen) then
        log("Free camera (picture): no screen widget; falling back to handing the view over")
        pcall(function() a:K2_DestroyActor() end)
        cam, fc.isCapture, fc.rt = nil, false, nil
        return false
    end
    -- split screen goes off underneath (one player's view drawn instead of two: cheaper, and
    -- nothing of it shows); each player's camera and aim stay exactly as they were
    local gms = splitSettings()
    fc.splitWas = nil
    pcall(function() fc.splitWas = gms.bUseSplitscreen end)
    if fc.splitWas and CFG.FREECAM_PICTURE_SPLIT_OFF ~= false then pcall(function() gms.bUseSplitscreen = false end) else fc.splitWas = nil end
    log("Free camera on (picture %dx%d; Player 1's view and aim stay on Crypto)", w, h)
    return true
end
local function quietToasts()
    -- (no pop-up messages in the film either, like "Bug marked in the log")
    if state.toast and not state.toastQuietWrapped then
        local orig = state.toast
        state.toastQuietWrapped = true
        state.toast = function(...) if state.hudAllHidden then return end return orig(...) end
    end
end
local function start()
    quietToasts()
    local pc = OK.player1Controller()
    if not valid(pc) then return end
    local loc, rot = nil, nil
    pcall(function()
        local cm = pc.PlayerCameraManager
        loc, rot = cm:GetCameraLocation(), cm:GetCameraRotation()
    end)
    if not loc then return end
    fc.isCapture = false
    if fc.picture and startPicture(pc, loc, rot) then
        fc.on, fc.yaw, fc.pitch = true, rot.Yaw, rot.Pitch
        state.hudAllHidden = true
        hideAll()
        hideWorldBars(true)
        state.freecamOn = true
        return
    end
    local ok, a = pcall(function() return OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.CameraActor"), loc, rot) end)
    if not (ok and valid(a)) then log("Free camera: couldn't be made") return end
    cam = a
    pcall(function() cam.CameraComponent:SetFieldOfView(fc.fov) end)
    pcall(function() cam.CameraComponent.bConstrainAspectRatio = false end)
    -- one view for the whole screen
    local gms = splitSettings()
    fc.splitWas = nil
    pcall(function() fc.splitWas = gms.bUseSplitscreen end)
    if fc.splitWas then pcall(function() gms.bUseSplitscreen = false end) end
    local okV = pcall(function() pc:SetViewTargetWithBlend(cam, 0, 0, 0, false) end)
    fc.on, fc.yaw, fc.pitch = true, rot.Yaw, rot.Pitch
    state.hudAllHidden = true
    hideAll()
    hideWorldBars(true)
    state.freecamOn = true
    log("Free camera on (split screen %s, view %s). arrows or NumPad 8/5/4/6 move, PgUp/PgDn up/down, mouse or NumPad 7/9/1/3 look, +/- speed, * / zoom",
        fc.splitWas and "off for now" or "wasn't on", okV and "handed over" or "NOT handed over")
end

local function stop()
    blockP1(false)
    state.hudAllHidden = fc.hudOff
    fc.on = false
    state.freecamOn = false
    local pc = OK.player1Controller()
    if fc.splitWas then pcall(function() splitSettings().bUseSplitscreen = true end) end
    fc.splitWas = nil
    if valid(pc) and not fc.isCapture then pcall(function() pc:SetViewTargetWithBlend(OK.getPawn(pc), 0, 0, 0, false) end) end
    if valid(cam) and fc.isCapture then pcall(function() cam.CaptureComponent2D.bCaptureEveryFrame = false end) end
    fc.isCapture, fc.rt = false, nil
    if valid(screen) then pcall(function() screen:RemoveFromParent() end) end
    screen = nil
    if valid(cam) then pcall(function() cam:K2_DestroyActor() end) end
    cam = nil
    if not fc.hudOff then hideWorldBars(false); showAll() end
    log("Free camera off")
end

-- Trainer: every HUD off (the game's and the mod's), without the free camera
fc.hudOff = false
state.trainerExtras = state.trainerExtras or {}
-- The second camera mode: no free camera, every player keeps their own view, and every HUD
-- goes (the game's widgets, the mod's bars / markers / words / radar / meters, the world's
-- health bars and tags). Things are only made invisible (hidden, still there and still
-- running underneath), and everything comes back as it was. Ctrl+Shift+F11 or the trainer.
local function setHudOff(on)
    on = on == true
    if fc.hudOff == on then return end
    fc.hudOff = on
    if on then
        quietToasts()
        state.hudAllHidden = true
        hideAll()
        hideWorldBars(true)
    elseif not fc.on then
        state.hudAllHidden = false
        hideWorldBars(false)
        showAll()
    end
    state.hudOffAll = on
    log("HUD off for every player: %s", on and "on (filming)" or "off")
end
state.hudOffToggle = function() OK.runGame("hudOff", function() setHudOff(not fc.hudOff) end) end
RegisterKeyBind(Key.F11, { ModifierKey.CONTROL, ModifierKey.SHIFT }, function() state.hudOffToggle() end)
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_hudoffall", page = 3,
    label = "Filming: every HUD off for every player (game's and mod's) - Ctrl+Shift+F11",
    options = { "Off", "On" },
    get = function() return fc.hudOff and "On" or "Off" end,
    set = function(v) setHudOff(v == "On") end,
    reset = function() setHudOff(false) end }
fc.colourWay = "Full colour"
fc.ev = CFG.FREECAM_EV or 0.35
fc.lookWay = "Plain"
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_freecamlook", page = 3,
    label = "Free camera picture settings",
    options = { "Plain", "Crypto's camera settings" },
    get = function() return fc.lookWay end,
    set = function(v) fc.lookWay = v; log("Trainer: free camera picture settings %s (next time it's turned on)", v) end }
local EVS = { "-0.5", "-0.25", "0", "+0.2", "+0.35", "+0.5", "+0.75", "+1" }
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_freecamev", page = 3,
    label = "Free camera picture brightness (to match the normal view)",
    options = EVS,
    get = function()
        local best, bd = "+0.35", 99
        for _, o in ipairs(EVS) do
            local d = math.abs((tonumber(o) or 0) - fc.ev)
            if d < bd then best, bd = o, d end
        end
        return best
    end,
    set = function(v)
        fc.ev = tonumber(v) or 0.35
        log("Trainer: free camera brightness %s", v)
        if fc.isCapture and valid(cam) then
            pcall(function()
                local pp = cam.CaptureComponent2D.PostProcessSettings
                pp.bOverride_AutoExposureBias = true
                pp.AutoExposureBias = fc.ev
                cam.CaptureComponent2D.PostProcessSettings = pp
            end)
        end
    end }
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_freecamcolour", page = 3,
    label = "Free camera picture (if it shows black, try the other)",
    options = { "Full colour", "UI material (black and white)" },
    get = function() return fc.colourWay end,
    set = function(v) fc.colourWay = v; log("Trainer: free camera picture %s (next time it's turned on)", v) end }
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_freecammode", page = 3,
    label = "Free camera (NumPad . / Ctrl+Shift+F12) works as",
    options = { "Picture (Crypto aims as normal)", "Hands Player 1's view over (old)" },
    get = function() return fc.picture and "Picture (Crypto aims as normal)" or "Hands Player 1's view over (old)" end,
    set = function(v) fc.picture = v:find("Picture", 1, true) ~= nil; log("Trainer: free camera mode %s", v) end }

-- Reticle viewer: NumPad - steps through the game's unused placeholder crosshairs, shown in
-- the middle of Player 1's screen with their name (to pick ones for powers and auras)
local RETICLES = {
    "Crosshair_GRD_Abducto_Beam", "Crosshair_GRD_Anal_Probe", "Crosshair_GRD_Disintegrator", "Crosshair_GRD_Ion_Detonator",
    "Crosshair_GRD_Quantum_Deconstructor", "Crosshair_GRD_Sonic_Boom", "Crosshair_GRD_Zap_o_Matic", "Crosshair_PSI_Action",
    "Crosshair_PSI_Lock", "Crosshair_UFO_Death_Ray", "PLACEHOLDER_Crosshair_AnalProbe", "PLACEHOLDER_Crosshair_DeathRay",
    "PLACEHOLDER_Crosshair_Disintegrator", "PLACEHOLDER_Crosshair_IonDetonator", "PLACEHOLDER_Crosshair_ZapOMatic",
    "PLACEHOLDER_TargetMarkerAnalProbe", "PSI_Marker", "SHOOT_Marker", "Tex2D_sucess_flare_DUMMY",
}
-- the prototype crosshairs are loaded in the main menu (nothing loads from disk in a map)
if state.bankAdd then
    for _, n in ipairs(RETICLES) do
        state.bankAdd("/Game/UI/PLACEHOLDERS/" .. n .. "." .. n)
    end
end
local retIdx = 0
local retImg, retText = nil, nil
local SPRITE_DIR = "/Game/UI/Textures/basic/Frames/"
-- In a live map a load from disk can lock the game up, so pictures are only looked up among
-- what the game already has in memory; each name that isn't there is only looked for once a
-- second at most (this used to try loading the drone's mark picture every frame)
local texMissAt = {}
local function reticleTexture(name)
    if texMissAt[name] and os.clock() - texMissAt[name] < 1 then return nil end
    local inMenu = false
    pcall(function() inMenu = OK.nameOf(OK.getWorld()):find("/Menus/", 1, true) ~= nil end)
    -- the game's HUD pictures (paper sprites, like the "!" and "?" over people's heads) by
    -- their name; the placeholder textures otherwise
    if name:find("^Tex2D_") then
        local sp = SPRITE_DIR .. name .. "." .. name
        local t = StaticFindObject(sp)
        if not valid(t) and inMenu then pcall(function() t = LoadAsset(sp) end) end
        if valid(t) then return t, true end
    end
    local path = "/Game/UI/PLACEHOLDERS/" .. name .. "." .. name
    local t = StaticFindObject(path)
    if not valid(t) and inMenu then pcall(function() t = LoadAsset(path) end) end
    if not valid(t) then texMissAt[name] = os.clock(); return nil end
    return t
end
local function showReticle()
    -- the next one that exists (some names may be cut short in the list)
    local tex, name = nil, nil
    for _ = 1, #RETICLES do
        retIdx = retIdx + 1
        if retIdx > #RETICLES then retIdx = 0; break end
        tex = reticleTexture(RETICLES[retIdx])
        if tex then name = RETICLES[retIdx] break end
    end
    if not tex then
        if valid(reticle) then pcall(function() reticle:RemoveFromParent() end) end
        reticle, retImg, retText = nil, nil, nil
        log("Reticle viewer: off")
        return
    end
    if not valid(reticle) then
        local pc = OK.player1Controller()
        local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
        local template = nil
        for _, hud in ipairs(OK.hudWidgetsOf(pc)) do
            local note = OK.subObj(hud, "BPW_HUD_TextNotification")
            if note then template = note break end
        end
        if not (valid(wbl) and template) then return end
        local okW, w = pcall(function() return wbl:Create(OK.getWorld(), template:GetClass(), pc) end)
        if not (okW and valid(w)) then return end
        local tree = OK.subObj(w, "WidgetTree")
        local box = tree and StaticConstructObject(StaticFindObject("/Script/UMG.VerticalBox"), tree, FName("OK_RetBox"))
        local sb = tree and StaticConstructObject(StaticFindObject("/Script/UMG.SizeBox"), tree, FName("OK_RetSize"))
        retImg = tree and StaticConstructObject(StaticFindObject("/Script/UMG.Image"), tree, FName("OK_RetImg"))
        retText = tree and StaticConstructObject(StaticFindObject("/Script/UMG.TextBlock"), tree, FName("OK_RetText"))
        if not (valid(box) and valid(sb) and valid(retImg) and valid(retText)) then return end
        pcall(function() sb:SetWidthOverride(CFG.RETICLE_VIEW_SIZE or 72); sb:SetHeightOverride(CFG.RETICLE_VIEW_SIZE or 72) end)
        pcall(function() sb:AddChild(retImg) end)
        pcall(function() local sl = box:AddChildToVerticalBox(sb); sl:SetHorizontalAlignment(2) end)
        pcall(function() local f = retText.Font; f.Size = 11; retText:SetFont(f) end)
        pcall(function() local sl = box:AddChildToVerticalBox(retText); sl:SetHorizontalAlignment(2) end)
        pcall(function() retText:SetColorAndOpacity({ SpecifiedColor = { R = 1, G = 0.85, B = 0.3, A = 1 }, ColorUseRule = 0 }) end)
        pcall(function() tree.RootWidget = box end)
        -- the borrowed widget hides itself by default (the trainer had the same): show it
        pcall(function() box:SetVisibility(4) end)
        pcall(function() w:SetVisibility(4) end)
        pcall(function() w:SetRenderOpacity(1.0) end)
        pcall(function() w:AddToPlayerScreen(500) end)
        pcall(function() w:SetAnchorsInViewport({ Minimum = { X = 0, Y = 0 }, Maximum = { X = 0, Y = 0 } }) end)
        -- the picture's middle (not the label's) goes on the crosshair
        pcall(function() w:SetAlignmentInViewport({ X = 0.5, Y = 0.5 * (CFG.RETICLE_VIEW_SIZE or 72) / ((CFG.RETICLE_VIEW_SIZE or 72) + 18) }) end)
        reticle = w
    end
    pcall(function() reticle:SetVisibility(4) end)
    pcall(function() reticle:SetRenderOpacity(1.0) end)
    pcall(function() retImg:SetBrushFromTexture(tex, false) end)
    pcall(function() retImg:SetBrushSize({ X = CFG.RETICLE_VIEW_SIZE or 72, Y = CFG.RETICLE_VIEW_SIZE or 72 }) end)
    pcall(function() retText:SetText(FText(string.format("%d/%d  %s   (NumPad - : next)", retIdx, #RETICLES, name))) end)
    log("Reticle viewer: %s", name)
end
if Key.SUBTRACT ~= nil then
    RegisterKeyBind(Key.SUBTRACT, function()
        -- the free camera uses NumPad - for its speed, and Player 2's keyboard mode for weapons
        if fc.on or state.kbOn then return end
        OK.runGame("reticleViewer", showReticle)
    end)
end

-- where Player 1's real crosshair is on screen (pixels), from the game's own crosshair widget
local SBL = nil
local function crosshairPixel()
    local pc = OK.player1Controller()
    if not valid(pc) then return nil end
    SBL = SBL or StaticFindObject("/Script/UMG.Default__SlateBlueprintLibrary")
    if not valid(SBL) then return nil end
    local list = {}
    if valid(state.retCross) and state.retCross:IsVisible() then list = { state.retCross }
    elseif os.clock() >= (state.retScanAt or 0) then
        state.retScanAt = os.clock() + 3.0
        list = FindAllOf("UserWidget") or {}
    end
    for _, w in ipairs(list) do
        local okN, nm = pcall(function() return w:GetClass():GetFName():ToString() end)
        if okN and nm:find("Crosshair") and valid(w) then
            local okO, own = pcall(function() return w:GetOwningPlayer() end)
            local okV, vis = pcall(function() return w:IsVisible() end)
            if okV and vis and (not okO or not valid(own) or OK.keyOf(own) == OK.keyOf(pc)) then
                local img = nil
                pcall(function()
                    w:GetClass():ForEachProperty(function(pp)
                        if img then return end
                        local n = pp:GetFName():ToString()
                        local okI, v = pcall(function() return w[n] end)
                        if okI and valid(v) and OK.nameOf(v):find("^Image") then img = v end
                    end)
                end)
                local target = img or w
                local out = nil
                pcall(function()
                    local geo = target:GetCachedGeometry()
                    local size = SBL:GetLocalSize(geo)
                    if not (size and size.X > 0) then return end
                    local pix, vp = {}, {}
                    SBL:LocalToViewport(OK.getWorld(), geo, { X = size.X / 2, Y = size.Y / 2 }, pix, vp)
                    if type(pix.X) == "number" and pix.X > 0 then out = { X = pix.X, Y = pix.Y } end
                end)
                if out then state.retCross = w; return out end
            end
        end
    end
    return nil
end
local placeAt = 0

local last = os.clock()
local rehideAt = 0
OK.addTickJob("freecam", 0.0, function()
    local now = os.clock()
    local dt = math.min(0.1, now - last)
    last = now
    -- the borrowed widget class keeps hiding itself: keep the reticle viewer showing
    if valid(reticle) then pcall(function() if not reticle:IsVisible() then reticle:SetVisibility(4) end; reticle:SetRenderOpacity(1.0) end) end
    if valid(reticle) and now >= placeAt then
        placeAt = now + 0.5
        local px = crosshairPixel()
        if px then
            pcall(function() reticle:SetPositionInViewport(px, true) end)
            if not state.retPlacedLogged then state.retPlacedLogged = true; log("Reticle viewer: on the game's crosshair at %.0f, %.0f", px.X, px.Y) end
        else
            -- no crosshair showing: the middle of Player 1's view
            pcall(function()
                local vs = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary"):GetViewportSize(OK.getWorld())
                local half = (state.p2 and 0.25 or 0.5)
                reticle:SetPositionInViewport({ X = vs.X * 0.5, Y = vs.Y * half }, true)
            end)
        end
    end
    -- (the borrowed widget class can hide itself: the camera's picture stays up)
    if fc.on and valid(screen) then pcall(function() if not screen:IsVisible() then screen:SetVisibility(4) end end) end
    if fc.hudOff and not fc.on and now >= rehideAt then rehideAt = now + 0.5; hideAll(); hideWorldBars(true) end
    if not fc.on then return end
    local pc = OK.player1Controller()
    if not (valid(pc) and valid(cam)) then stop() return end
    -- new HUD pieces (alerts, tags, health bars) stay hidden too, and the view stays ours
    -- (the game hands it back to Crypto after a respawn or a cutscene)
    if now >= rehideAt then
        rehideAt = now + 1.5
        hideAll()
        hideWorldBars(true)
        local okT, vt = pcall(function() return pc:GetViewTarget() end)
        if not fc.isCapture and okT and valid(vt) and OK.keyOf(vt) ~= OK.keyOf(cam) then pcall(function() pc:SetViewTargetWithBlend(cam, 0, 0, 0, false) end) end
    end
    -- look
    local mx, my = axis(pc, "MouseX"), axis(pc, "MouseY")
    local turn = mx * (CFG.FREECAM_MOUSE or 0.15) + ((key(pc, "NumPadNine") and 1 or 0) - (key(pc, "NumPadSeven") and 1 or 0)) * 90 * dt
    local tilt = my * (CFG.FREECAM_MOUSE or 0.15) + ((key(pc, "NumPadThree") and 1 or 0) - (key(pc, "NumPadOne") and 1 or 0)) * 60 * dt
    fc.yaw = fc.yaw + turn
    fc.pitch = math.max(-89, math.min(89, fc.pitch + tilt))
    -- speed and zoom
    if key(pc, "Add") then fc.speed = math.min(8000, fc.speed * (1 + dt)) end
    if key(pc, "Subtract") then fc.speed = math.max(50, fc.speed / (1 + dt)) end
    if key(pc, "Multiply") then fc.fov = math.max(10, fc.fov - 30 * dt); setFov(fc.fov) end
    if key(pc, "Divide") then fc.fov = math.min(140, fc.fov + 30 * dt); setFov(fc.fov) end
    -- move (through anything)
    -- (arrow keys or NumPad 8/5/4/6)
    local f = ((key(pc, "NumPadEight") or key(pc, "Up")) and 1 or 0) - ((key(pc, "NumPadFive") or key(pc, "Down")) and 1 or 0)
    local r = ((key(pc, "NumPadSix") or key(pc, "Right")) and 1 or 0) - ((key(pc, "NumPadFour") or key(pc, "Left")) and 1 or 0)
    local u = (key(pc, "PageUp") and 1 or 0) - (key(pc, "PageDown") and 1 or 0)
    if f ~= 0 or r ~= 0 or u ~= 0 or turn ~= 0 or tilt ~= 0 or math.abs(mx) > 0 or math.abs(my) > 0 then fc.flyAt = now end
    blockP1(CFG.FREECAM_HOLD_P1 ~= false and now - (fc.flyAt or -10) < 0.3)
    -- Crypto fires where his body faces, not where his (unseen) camera looks: the moment a
    -- fire button goes down, his camera is turned to face the way his body does
    if fc.isCapture and CFG.FREECAM_FIRE_BODY ~= false then
        local fireDown = key(pc, "Gamepad_RightTrigger") or key(pc, "LeftMouseButton") or key(pc, "Gamepad_LeftTrigger") or key(pc, "RightMouseButton")
        if fireDown and not fc.fireWas then
            pcall(function()
                local pw = OK.getPawn(pc)
                local r = pw:K2_GetActorRotation()
                local cr = pc:GetControlRotation()
                pc:SetControlRotation({ Pitch = cr.Pitch, Yaw = r.Yaw, Roll = 0 })
            end)
            if not fc.fireLogged then fc.fireLogged = true; log("Free camera: Crypto's aim turned to his body's facing as he fires") end
        end
        fc.fireWas = fireDown
    end
    local sp = fc.speed * (key(pc, "LeftShift") and 4 or 1) * dt
    local y, p = math.rad(fc.yaw), math.rad(fc.pitch)
    local fx, fy, fz = math.cos(p) * math.cos(y), math.cos(p) * math.sin(y), math.sin(p)
    local rx, ry = -math.sin(y), math.cos(y)
    pcall(function()
        local l = cam:K2_GetActorLocation()
        cam:K2_SetActorLocation({ X = l.X + (fx * f + rx * r) * sp, Y = l.Y + (fy * f + ry * r) * sp, Z = l.Z + (fz * f + u) * sp }, false, {}, true)
        cam:K2_SetActorRotation({ Pitch = fc.pitch, Yaw = fc.yaw, Roll = 0 }, false)
    end)
end)

OK.onWorldChange(function()
    -- (a map change mid-flight: split screen comes back)
    if fc.splitWas then pcall(function() splitSettings().bUseSplitscreen = true end); fc.splitWas = nil end
    blockP1(false)
    fc.bars = {}
    fc.on, fc.hudOff = false, false
    state.hudAllHidden = false
    state.freecamOn = false
    cam, screen, reticle = nil, nil, nil
    fc.isCapture, fc.rt = false, nil
    fc.hidden, fc.texts = {}, {}
end)

state.freecamToggle = function() OK.runGame("freecam", function() if fc.on then stop() else start() end end) end
RegisterKeyBind(Key.F12, { ModifierKey.CONTROL, ModifierKey.SHIFT }, function() state.freecamToggle() end)
-- NumPad . also turns it on and off (except while Player 2 plays on the keyboard: it's their dash)
RegisterKeyBind(Key.DECIMAL, function()
    if state.kbOn then return end
    OK.runGame("freecam", function() if fc.on then stop() else start() end end)
end)

-- A small picture from /Game/UI/PLACEHOLDERS that follows a spot in the world on one
-- player's screen (the sentry drone marks its target with the Zap-O-Matic crosshair).
-- state.texMarkerAt(id, pc, texName, worldLoc, size) shows / moves it; state.texMarkerHide(id).
local texMarkers = {}
local texMarkN = 0
OK.onWorldChange(function() texMarkers = {} end)
local function markFail(why)
    if not state["markFail" .. why] then state["markFail" .. why] = true; log("Target marker: couldn't be made (%s)", why) end
    return nil
end
local function buildTexMarker(pc, texName, size, tint)
    -- (a picture can come ready-made: the power icons)
    local tex, isSprite
    if type(texName) == "userdata" then tex = texName else tex, isSprite = reticleTexture(texName) end
    if not tex then return markFail("no picture " .. tostring(texName)) end
    local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    local template = nil
    for _, hud in ipairs(OK.hudWidgetsOf(pc)) do
        local note = OK.subObj(hud, "BPW_HUD_TextNotification")
        if note then template = note break end
    end
    if not (valid(wbl) and template) then return markFail("no HUD to borrow from") end
    local okW, w = pcall(function() return wbl:Create(OK.getWorld(), template:GetClass(), pc) end)
    if not (okW and valid(w)) then return markFail("widget: " .. tostring(w)) end
    local tree = OK.subObj(w, "WidgetTree")
    texMarkN = (texMarkN or 0) + 1
    local sb = tree and StaticConstructObject(StaticFindObject("/Script/UMG.SizeBox"), tree, FName("OK_TexMarkSize" .. texMarkN))
    local img = tree and StaticConstructObject(StaticFindObject("/Script/UMG.Image"), tree, FName("OK_TexMarkImg" .. texMarkN))
    if not (valid(sb) and valid(img)) then return markFail("parts") end
    -- (a size can be { X, Y }: the word pictures are wide)
    local sx, sy = size, size
    if type(size) == "table" then sx, sy = size.X or 64, size.Y or 64 end
    pcall(function() sb:SetWidthOverride(sx); sb:SetHeightOverride(sy) end)
    pcall(function() sb:AddChild(img) end)
    local isTex = OK.nameOf(tex):find("^Texture2D ") ~= nil
    if isSprite and not isTex then pcall(function() img:SetBrushResourceObject(tex) end)
    else pcall(function() img:SetBrushFromTexture(tex, false) end) end
    if tint then pcall(function() img:SetColorAndOpacity(tint) end) end
    if not state.texKindLogged then state.texKindLogged = true; log("Target marker picture %s is a %s", texName, (OK.nameOf(tex):match("^(%S+)") or "?")) end
    pcall(function() img:SetBrushSize({ X = sx, Y = sy }) end)
    pcall(function() tree.RootWidget = sb end)
    pcall(function() sb:SetVisibility(4) end)
    pcall(function() w:SetVisibility(4) end)
    pcall(function() w:SetRenderOpacity(1.0) end)
    pcall(function() w:AddToPlayerScreen(400) end)
    if not state.texMarkLogged then state.texMarkLogged = true; log("Target marker %s: made", texName) end
    pcall(function() w:SetAnchorsInViewport({ Minimum = { X = 0, Y = 0 }, Maximum = { X = 0, Y = 0 } }) end)
    pcall(function() w:SetAlignmentInViewport({ X = 0.5, Y = 0.5 }) end)
    return w
end
state.texMarkerAt = function(id, pc, texName, loc, size, tint)
    -- (on again in split screen: the drone / Overload "crashes" in 2 players were the
    -- pictures being loaded from disk mid-map, which no longer happens)
    if valid(state.p2) and CFG.TEX_MARKERS_SPLIT == false then return false end
    local m = texMarkers[id]
    if not (m and valid(m.w)) then
        local w = buildTexMarker(pc, texName, size or 64, tint)
        if not w then return false end
        m = { w = w }
        texMarkers[id] = m
    end
    local out = {}
    local okP, on = pcall(function() return pc:ProjectWorldLocationToScreen(loc, out, true) end)
    local x, y = nil, nil
    pcall(function() x, y = out.X, out.Y end)
    local show = okP and on and type(x) == "number"
    if show then pcall(function() m.w:SetPositionInViewport({ X = x, Y = y }, true) end) end
    pcall(function()
        if show then
            -- the borrowed widget class hides itself: keep it showing (as the reticle viewer does)
            if not m.w:IsVisible() then m.w:SetVisibility(4) end
            m.w:SetRenderOpacity(1.0)
        else m.w:SetVisibility(2) end
    end)
    return true
end
state.texMarkerHide = function(id)
    local m = texMarkers[id]
    if m and valid(m.w) then pcall(function() m.w:RemoveFromParent() end) end
    texMarkers[id] = nil
end

-- A line of text at the top of Player 1's screen for a few seconds (effect catalog names)
local toastW, toastText, toastUntil = nil, nil, 0
state.toast = function(msg, seconds, colour)
    local pc = OK.player1Controller()
    if not valid(toastW) then
        local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
        local template = nil
        for _, hud in ipairs(OK.hudWidgetsOf(pc)) do
            local note = OK.subObj(hud, "BPW_HUD_TextNotification")
            if note then template = note break end
        end
        -- (in the main menu there's no HUD to borrow from: then the menu's own widget class)
        if not template and state.toastTemplate and valid(state.toastTemplate) then template = state.toastTemplate end
        if not (valid(wbl) and template) then return end
        local okW, w = pcall(function() return wbl:Create(OK.getWorld(), template:GetClass(), pc) end)
        if not (okW and valid(w)) then return end
        local tree = OK.subObj(w, "WidgetTree")
        local tb = tree and StaticConstructObject(StaticFindObject("/Script/UMG.TextBlock"), tree, FName("OK_ToastText"))
        if not valid(tb) then return end
        pcall(function() local f = tb.Font; f.Size = 22; tb:SetFont(f) end)
        pcall(function() tb:SetColorAndOpacity({ SpecifiedColor = { R = 1, G = 0.85, B = 0.3, A = 1 }, ColorUseRule = 0 }) end)
        pcall(function() tb:SetShadowOffset({ X = 2, Y = 2 }) end)
        pcall(function() tree.RootWidget = tb end)
        pcall(function() w:AddToViewport(600) end)
        pcall(function() w:SetAnchorsInViewport({ Minimum = { X = 0.5, Y = 0.08 }, Maximum = { X = 0.5, Y = 0.08 } }) end)
        pcall(function() w:SetAlignmentInViewport({ X = 0.5, Y = 0.5 }) end)
        toastW, toastText = w, tb
    end
    pcall(function() toastText:SetText(FText(msg)) end)
    pcall(function() toastText:SetColorAndOpacity({ SpecifiedColor = colour or { R = 1, G = 0.85, B = 0.3, A = 1 }, ColorUseRule = 0 }) end)
    pcall(function() toastW:SetVisibility(4); toastW:SetRenderOpacity(1.0) end)
    toastUntil = os.clock() + (seconds or 3)
end
-- The loading screen: the first time the main menu comes up, the mod's logo covers the screen
-- with a progress line while the mod loads what it needs (bosses, guns, effects), and goes the
-- moment that's done. (No sitting in the menu waiting for the jingle any more.)
local loadW, loadText, loadGone = nil, nil, false
local function logoPath()
    local here = (debug.getinfo(1, "S").source or ""):gsub("^@", ""):gsub("/", "\\")
    return (here:match("^(.*\\)Scripts\\[^\\]*$") or "") .. "logo.png"
end
-- The loading screen's words in the Dusk Demon font (the IN!/OUT! words' font): one picture
-- per letter (Mods/OverkillCoop/Glyphs, made by tools/make_glyph_pictures.py), cyan for the
-- loading lines and pink for the Free Love line, set in rows. Without the pictures: plain text.
-- the menu's own button sounds (its sound groups' volume) off while the loading screen is up
do
    local saved = nil
    state.loadUiMute = function(on)
        if on and not saved then
            saved = {}
            for _, p in ipairs({ "/Game/Audio/Classes/SC_UI.SC_UI", "/Game/Audio/Classes/Internal_UI.Internal_UI", "/Game/Audio/Classes/Internal_UI_MutedInCutscenes.Internal_UI_MutedInCutscenes" }) do
                local c = StaticFindObject(p)
                if valid(c) then pcall(function() saved[#saved + 1] = { c = c, v = c.Properties.Volume }; c.Properties.Volume = 0.0 end) end
            end
            log("Loading screen: menu sounds muted (%d sound group(s))", #saved)
        elseif not on and saved then
            for _, e in ipairs(saved) do if valid(e.c) then pcall(function() e.c.Properties.Volume = e.v end) end end
            saved = nil
        end
    end
end
local function glyphDir()
    -- (Glyphs for Dusk Demon, GlyphsGodzilla for Godzilla: the trainer's word font; missing -> Dusk Demon's)
    local base = logoPath():gsub("logo%.png$", "")
    local sub = state.wordStyleDir and state.wordStyleDir("Glyphs") or "Glyphs\\"
    if sub ~= "Glyphs\\" then
        local f = io.open(base .. sub .. "glyphs.txt", "r")
        if f then f:close() else sub = "Glyphs\\" end
    end
    return base .. sub
end
local function glyphsLoad()
    local G = { size = {}, tex = {}, rows = {} }
    local f = io.open(glyphDir() .. "glyphs.txt", "r")
    if not f then return nil end
    for line in f:lines() do
        local c, w, h, a = line:match("^(%d+) (%d+) (%d+) (%d+)")
        if c then G.size[tonumber(c)] = { w = tonumber(w), h = tonumber(h), a = tonumber(a) } end
    end
    f:close()
    if next(G.size) == nil then return nil end
    return G
end
local function glyphTex(G, col, code)
    local key = col .. code
    if G.tex[key] == nil then
        G.tex[key] = false
        pcall(function()
            local t = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary"):ImportFileAsTexture2D(OK.getWorld(), glyphDir() .. key .. ".png")
            if valid(t) then G.tex[key] = t end
        end)
    end
    return G.tex[key] or nil
end
local function glyphRow(G, r, txt, col)
    local row = G.rows[r]
    if not row then return end
    if row.text == txt and row.col == col then return end
    row.text, row.col = txt, col
    local k = 0
    for ch in txt:gmatch(".") do
        -- (the font has capitals only: small letters are drawn as capitals)
        local code = ch:upper():byte()
        local sz = G.size[code] or G.size[63]
        if sz then
            k = k + 1
            local img = row.imgs[k]
            if not img then
                pcall(function()
                    img = StaticConstructObject(StaticFindObject("/Script/UMG.Image"), G.tree, FName("OK_LoadG" .. r .. "_" .. k))
                    local slot = row.hb:AddChildToHorizontalBox(img)
                    row.slots[k] = slot
                end)
                row.imgs[k] = img
            end
            if img and valid(img) then
                local tex = glyphTex(G, col, G.size[code] and code or 63)
                pcall(function() if tex then img:SetBrushFromTexture(tex, true) end end)
                -- (the next letter starts at its advance: the slanted letters overlap a little)
                pcall(function() row.slots[k]:SetPadding({ Left = 0, Top = 0, Right = (sz.a - sz.w) * (G.scale or 1), Bottom = 0 }) end)
                pcall(function() img:SetBrushSize({ X = sz.w * (G.scale or 1), Y = sz.h * (G.scale or 1) }) end)
                pcall(function() img:SetVisibility(4) end)
            end
        end
    end
    for j = k + 1, #row.imgs do if row.imgs[j] and valid(row.imgs[j]) then pcall(function() row.imgs[j]:SetVisibility(1) end) end end
end
local function buildLoadScreen()
    local pc = OK.player1Controller()
    local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    local template = state.toastTemplate
    if not valid(wbl) then return false end
    -- (the main menu has no HUD to borrow from, and the borrowed text widget wasn't always
    -- found: then a blank widget of the plain UserWidget class, given a widget tree of its own)
    local w, tree = nil, nil
    if template and valid(template) then
        local okW, w0 = pcall(function() return wbl:Create(OK.getWorld(), template:GetClass(), pc) end)
        if okW and valid(w0) then w = w0; tree = OK.subObj(w, "WidgetTree") end
    end
    if not (w and tree) then
        local okW, w0 = pcall(function() return wbl:Create(OK.getWorld(), StaticFindObject("/Script/UMG.UserWidget"), pc) end)
        if okW and valid(w0) then
            w = w0
            tree = OK.subObj(w, "WidgetTree")
            if not tree then
                pcall(function()
                    tree = StaticConstructObject(StaticFindObject("/Script/UMG.WidgetTree"), w, FName("WidgetTree"))
                    w.WidgetTree = tree
                end)
            end
        end
    end
    if not (w and tree and valid(tree)) then
        if not state.loadScreenFailLogged then state.loadScreenFailLogged = true; log("Loading screen: no widget could be made (%s)", tostring(template)) end
        return false
    end
    local function make(cls, name) return StaticConstructObject(StaticFindObject("/Script/UMG." .. cls), tree, FName(name)) end
    local border = make("Border", "OK_LoadBack")
    local box = make("VerticalBox", "OK_LoadBox")
    local img = make("Image", "OK_LoadLogo")
    local tb = make("TextBlock", "OK_LoadText")
    if not (valid(border) and valid(box) and valid(tb)) then return false end
    pcall(function() border:SetBrushColor({ R = 0, G = 0, B = 0, A = 1 }) end)
    pcall(function() border:SetHorizontalAlignment(2); border:SetVerticalAlignment(2) end)
    -- (an overlay inside: the logo and lines in the middle, the build top left, the time
    -- left bottom left)
    local ov = make("Overlay", "OK_LoadOverlay")
    if valid(ov) then
        pcall(function() border:SetHorizontalAlignment(0); border:SetVerticalAlignment(0) end)
        pcall(function() border:SetContent(ov) end)
        pcall(function() local sl = ov:AddChildToOverlay(box); sl:SetHorizontalAlignment(2); sl:SetVerticalAlignment(2) end)
    else
        pcall(function() border:SetContent(box) end)
    end
    if valid(img) then
        local okT, tex = pcall(function() return StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary"):ImportFileAsTexture2D(OK.getWorld(), logoPath()) end)
        if okT and valid(tex) then
            pcall(function() img:SetBrushFromTexture(tex, true) end)
            pcall(function()
                local slot = box:AddChildToVerticalBox(img)
                slot:SetHorizontalAlignment(2)
            end)
        end
    end
    -- (cyan and smaller; only the Free Love line is pink)
    local G = (CFG.LOAD_SCREEN_GLYPHS ~= false) and glyphsLoad() or nil
    if G then
        G.tree, G.scale = tree, CFG.LOAD_SCREEN_GLYPH_SCALE or 1.0
        -- three lines under the logo (the Free Love line, the one counting line, the song),
        -- the build top left and the time left bottom left
        for r = 1, 3 do
            pcall(function()
                local hb = StaticConstructObject(StaticFindObject("/Script/UMG.HorizontalBox"), tree, FName("OK_LoadRow" .. r))
                local slot = box:AddChildToVerticalBox(hb)
                slot:SetHorizontalAlignment(2)
                slot:SetPadding({ Left = 0, Top = (r == 1) and 24 or 4, Right = 0, Bottom = 0 })
                G.rows[r] = { hb = hb, imgs = {}, slots = {}, text = nil }
            end)
        end
        for _, corner in ipairs({ "tl", "bl" }) do
            pcall(function()
                local hb = StaticConstructObject(StaticFindObject("/Script/UMG.HorizontalBox"), tree, FName("OK_LoadRow" .. corner))
                local sl = ov:AddChildToOverlay(hb)
                -- (1 = left / top; 0 is "fill", which stretched the build number down the
                -- whole screen)
                sl:SetHorizontalAlignment(1)
                sl:SetVerticalAlignment(corner == "tl" and 1 or 3)
                sl:SetPadding({ Left = 40, Top = 30, Right = 40, Bottom = 30 })
                G.rows[corner] = { hb = hb, imgs = {}, slots = {}, text = nil }
            end)
        end
        if not (G.rows[3] and G.rows.tl and G.rows.bl) then G = nil end
    end
    state.loadG = G
    pcall(function() local f = tb.Font; f.Size = CFG.LOAD_SCREEN_TEXT_SIZE or 18; tb:SetFont(f) end)
    pcall(function() tb:SetColorAndOpacity({ SpecifiedColor = { R = 1, G = 1, B = 1, A = 1 }, ColorUseRule = 0 }) end)
    pcall(function() tb:SetJustification(1) end)
    pcall(function() local slot = box:AddChildToVerticalBox(tb); slot:SetHorizontalAlignment(2); slot:SetPadding({ Left = 0, Top = 24, Right = 0, Bottom = 0 }) end)
    if G then pcall(function() tb:SetVisibility(1) end) end
    -- (the plain-text way: the Free Love line on its own, pink, between the others)
    state.loadLoveTb, state.loadTb2 = nil, nil
    if not G then pcall(function()
        local lt = make("TextBlock", "OK_LoadLove")
        local t2 = make("TextBlock", "OK_LoadText2")
        for _, x in ipairs({ lt, t2 }) do
            local f = x.Font; f.Size = CFG.LOAD_SCREEN_TEXT_SIZE or 18; x:SetFont(f)
            x:SetJustification(1)
            local slot = box:AddChildToVerticalBox(x); slot:SetHorizontalAlignment(2)
        end
        lt:SetColorAndOpacity({ SpecifiedColor = { R = 1, G = 0.45, B = 0.75, A = 1 }, ColorUseRule = 0 })
        t2:SetColorAndOpacity({ SpecifiedColor = { R = 1, G = 1, B = 1, A = 1 }, ColorUseRule = 0 })
        state.loadLoveTb, state.loadTb2 = lt, t2
    end) end
    log("Loading screen: words %s", G and ("in the letters from " .. glyphDir():match("([^\\]+)\\$")) or "as plain text")
    -- the credit, small, in the bottom-right corner (over the black: an overlay holds both)
    local rooted = false
    pcall(function()
        local ov = make("Overlay", "OK_LoadRoot")
        local credit = make("TextBlock", "OK_LoadCredit")
        if not (valid(ov) and valid(credit)) then return end
        local bs = ov:AddChildToOverlay(border)
        bs:SetHorizontalAlignment(0); bs:SetVerticalAlignment(0)
        credit:SetText(FText(CFG.LOAD_SCREEN_CREDIT or "Mod created by Keaton"))
        pcall(function() local f = credit.Font; f.Size = 14; credit:SetFont(f) end)
        pcall(function() credit:SetColorAndOpacity({ SpecifiedColor = { R = 0.7, G = 0.7, B = 0.7, A = 0.8 }, ColorUseRule = 0 }) end)
        local cs = ov:AddChildToOverlay(credit)
        cs:SetHorizontalAlignment(3); cs:SetVerticalAlignment(3)
        pcall(function() cs:SetPadding({ Left = 0, Top = 0, Right = 28, Bottom = 20 }) end)
        tree.RootWidget = ov
        rooted = true
    end)
    if not rooted then pcall(function() tree.RootWidget = border end) end
    -- (Visible: it takes the mouse, so the menu underneath can't be clicked through)
    pcall(function() w:AddToViewport(2000) end)
    pcall(function() w:SetVisibility(0) end)
    loadW, loadText = w, tb
    -- (the joke - you've been hit with Free Love before you even start - is its own pink line)
    -- the menu can't be used until the mod has loaded: the loading screen takes the keyboard
    -- and pad as well as the mouse (nobody can start a game too early and miss the mod)
    pcall(function() w:SetIsFocusable(true) end)
    pcall(function() StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary"):SetInputMode_UIOnlyEx(OK.player1Controller(), w, 0) end)
    pcall(function() w:SetKeyboardFocus() end)
    state.loadScreenUp = true
    state.loadScreenAt = os.clock()
    log("Loading screen: up")
    return true
end
-- The lock: from the moment the main menu shows (the intro videos and the press-start screen
-- before it can still be skipped), every menu widget is switched off (SetIsEnabled false: it
-- takes no mouse, keyboard or pad) and Player 1's controller takes no input, until the mod
-- has loaded. Then everything is switched back on.
local locked = {}          -- widget key -> widget switched off by the lock
local lockScanAt, pcLocked = 0, false
-- (the menu map is up: from its very first screen, "press any key to start the invasion",
-- not only once the main menu shows; the intro videos before it can still be skipped)
local function menuUp()
    local okW, wn = pcall(function() return OK.nameOf(OK.getWorld()) end)
    if okW and wn and wn:find("/Menus/", 1, true) then return true end
    for _, uw in ipairs(FindAllOf("UserWidget") or {}) do
        if valid(uw) and OK.nameOf(uw):find("MainMenu", 1, true) then
            local okV, vis = pcall(function() return uw:IsVisible() end)
            if okV and vis then return true end
        end
    end
    return false
end
-- the player controller's own input component blocks everything under it (the menus'
-- "any key" and their button actions) while the mod loads
local blockedIC = nil
local lockVis = {}         -- widget key -> its visibility before the lock hid it
-- how long loading took last time (bank and warm-up), for the time-left estimate
local LOAD_TIMES = "ue4ss/Mods/OverkillCoop/load_times.txt"
local lt = { bank = 12, warm = 30 }
pcall(function()
    local f = io.open(LOAD_TIMES, "r")
    if not f then return end
    local t = f:read("*a") or ""
    f:close()
    lt.bank = tonumber(t:match("bank=([%d%.]+)")) or lt.bank
    lt.warm = tonumber(t:match("warm=([%d%.]+)")) or lt.warm
end)
local function etaText()
    local now = os.clock()
    local pr, wp = state.bankProgress, state.warmProgress
    local left
    if state.bankWarming and wp and wp.done > 0 and state.loadWarmAt then
        local per = (now - state.loadWarmAt) / wp.done
        left = per * math.max(0, wp.total - wp.done) + 1
    elseif state.bankWarming then
        left = lt.warm - (now - (state.loadWarmAt or now))
    elseif pr and pr.total > 0 and pr.done > 0 and state.loadBankAt then
        local per = (now - state.loadBankAt) / pr.done
        left = per * math.max(0, pr.total - pr.done) + lt.warm
    else
        left = lt.bank + lt.warm - (now - (state.loadScreenAt or now))
    end
    left = math.max(1, math.floor(left + 0.5))
    if left >= 60 then return string.format("about %d:%02d left", left // 60, left % 60) end
    return string.format("about %d s left", left)
end
local function lockMenu()
    local now = os.clock()
    -- (every 50 ms: spamming A got through in the quarter second between a new menu screen
    -- showing and the lock reaching it)
    if now < lockScanAt then return end
    lockScanAt = now + 0.05
    local mine = loadW and OK.keyOf(loadW)
    local newOnes = {}
    for _, uw in ipairs(FindAllOf("UserWidget") or {}) do
        if valid(uw) then
            local k = OK.keyOf(uw)
            if k and k ~= mine then
                local okV, vis = pcall(function() return uw:GetVisibility() end)
                -- a menu screen: switched off and collapsed (a collapsed widget can't hold the
                -- keyboard / pad focus, so A can't press anything on it); kept that way if the
                -- game turns it back on
                if okV and vis ~= nil and vis ~= 1 and vis ~= 2 then
                    if not locked[k] then
                        locked[k] = uw
                        lockVis[k] = vis
                        newOnes[#newOnes + 1] = OK.shortName(uw:GetClass())
                    end
                    pcall(function() uw:SetIsEnabled(false) end)
                    pcall(function() uw:SetVisibility(1) end)
                end
            end
        end
    end
    if #newOnes > 0 then log("Loading screen: locked %s", table.concat(newOnes, ", ")) end
    local pc = OK.player1Controller()
    if not pcLocked then
        if valid(pc) then pcall(function() pc:DisableInput(pc) end); pcLocked = true end
    end
    if valid(pc) then pcall(function()
        local ic = pc.InputComponent
        if valid(ic) and ic.bBlockInput ~= true then ic.bBlockInput = true; blockedIC = ic end
    end) end
    -- (keyboard and pad go to the loading screen, not the menu)
    pcall(function() if loadW and not loadW:HasKeyboardFocus() then
        StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary"):SetInputMode_UIOnlyEx(pc, loadW, 0)
        loadW:SetKeyboardFocus()
    end end)
end
local function unlockMenu()
    local n = 0
    for k, uw in pairs(locked) do
        if valid(uw) then
            pcall(function() uw:SetIsEnabled(true) end)
            pcall(function() uw:SetVisibility(lockVis[k] or 0) end)
            n = n + 1
        end
    end
    locked, lockVis = {}, {}
    if blockedIC and valid(blockedIC) then pcall(function() blockedIC.bBlockInput = false end) end
    blockedIC = nil
    if pcLocked then
        local pc = OK.player1Controller()
        if valid(pc) then pcall(function() pc:EnableInput(pc) end) end
        pcLocked = false
    end
    log("Loading screen: %d menu widgets switched back on", n)
end
-- (runs every frame, and also in the few seconds after a map appears, when the mod's other
-- jobs wait: the lock was 3 s late, the time it took to press a key and pick Continue)
if state.QUIET_OK then state.QUIET_OK.loadScreen = true end
OK.addTickJob("loadSongLinger", 0.05, function()
    if not state.loadSongLinger then return end
    local pressed = state.inLiveMap or os.clock() - state.loadSongLinger > (CFG.LOAD_SONG_LINGER_MAX or 900)
    if not pressed then
        local pc = OK.player1Controller()
        if valid(pc) then
            for _, k in ipairs({ "AnyKey", "Gamepad_FaceButton_Bottom", "Gamepad_FaceButton_Right", "Gamepad_Special_Right", "Enter", "SpaceBar", "LeftMouseButton", "Escape" }) do
                local okK, dn = pcall(function() return pc:IsInputKeyDown({ KeyName = FName(k) }) end)
                if okK and dn then pressed = true break end
            end
        end
    end
    if pressed then
        state.loadSongLinger = nil
        if state.loadingSong then pcall(state.loadingSong, false) end
        log("Loading screen song: stopped (%s)", state.inLiveMap and "a map started" or "a button was pressed")
    end
end)
OK.addTickJob("loadScreen", 0.0, function()
    if loadGone or CFG.LOAD_SCREEN == false then return end
    local pr0 = state.bankProgress
    local finished = (state.bankDoneAt or (pr0 and pr0.done >= pr0.total)) and not state.bankWarming
    -- (never stuck: 120 s at most, and a map started means it's over)
    if loadW and (os.clock() - (state.loadScreenAt or os.clock()) > (CFG.LOAD_SCREEN_MAX or 120) or state.inLiveMap) then finished = true end
    if finished and (loadW or state.bankFilled) then
        loadGone = true
        if valid(loadW) then pcall(function() loadW:RemoveFromParent() end) end
        loadW, loadText, state.loadScreenUp = nil, nil, false
        state.loadG, state.loadLoveTb, state.loadTb2 = nil, nil, nil
        if state.loadUiMute then pcall(state.loadUiMute, false) end
        unlockMenu()
        -- (the loading screen's song plays on until a button is pressed at the start screen -
        -- that's when the game's own menu music would start - or a map starts)
        if state.loadingSong then
            if CFG.LOAD_SONG_LINGER ~= false then state.loadSongLinger = os.clock() else pcall(state.loadingSong, false) end
        end
        pcall(function()
            local now = os.clock()
            local bank = (state.loadWarmAt or now) - (state.loadBankAt or state.loadScreenAt or now)
            local warm = state.loadWarmAt and (now - state.loadWarmAt) or lt.warm
            if bank > 0 and bank < 300 and warm >= 0 and warm < 300 and not state.inLiveMap then
                local f = io.open(LOAD_TIMES, "w")
                if f then f:write(string.format("bank=%.1f\nwarm=%.1f\n", bank, warm)); f:close() end
                log("Loading screen: took %.0f s (mod files %.0f s, warm-up %.0f s)", now - (state.loadScreenAt or now), bank, warm)
            end
        end)
        -- the menu gets the keyboard and pad back
        pcall(function()
            local pc = OK.player1Controller()
            local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
            local menuW = nil
            for _, uw in ipairs(FindAllOf("UserWidget") or {}) do
                local nm = valid(uw) and OK.nameOf(uw) or ""
                if nm:find("MainMenu", 1, true) and uw:IsVisible() then menuW = uw break end
            end
            if menuW then
                wbl:SetInputMode_UIOnlyEx(pc, menuW, 0)
                pcall(function() menuW:SetKeyboardFocus() end)
                log("Loading screen: the menu (%s) has the controls again", OK.shortName(menuW:GetClass()))
            else
                wbl:SetInputMode_GameAndUIEx(pc, nil, 0, false)
                log("Loading screen: controls handed back (no menu widget found)")
            end
        end)
        -- the joke lands at the end: a few seconds of Free Love's song as the mod finishes
        if CFG.LOAD_SCREEN_LOVE ~= false and not state.loadSongName then
            pcall(function()
                local snd = StaticFindObject("/Game/Audio/Waves/Music/m_mm04_poolparty_loop.m_mm04_poolparty_loop")
                if valid(snd) then
                    local song = OK.getStatics():SpawnSound2D(OK.getWorld(), snd, CFG.LOAD_SCREEN_LOVE_VOLUME or 0.6, 1, 0, nil, false, true)
                    if valid(song) then OK.later(CFG.LOAD_SCREEN_LOVE_SECONDS or 6, "loveSongEnd", function() if valid(song) then pcall(function() song:FadeOut(2.0, 0) end) end end) end
                end
            end)
        end
        log("Loading screen: done")
        return
    end
    if state.inLiveMap then return end
    -- up as soon as the main menu shows (not only once loading has begun: there was a gap
    -- of a couple of seconds where the menu could be used), or once loading has begun
    if not valid(loadW) then
        if not (state.bankFilled or menuUp()) then return end
        if not state.loadLockAt then state.loadLockAt = os.clock() end
        if not buildLoadScreen() then return end
        log("Loading screen: menu locked until the mod has loaded")
    end
    lockMenu()
    if state.bankFilled and not state.loadBankAt then state.loadBankAt = os.clock() end
    if state.bankWarming and not state.loadWarmAt then state.loadWarmAt = os.clock() end
    -- a random mod song while it loads
    if not state.loadSongTried and state.loadingSong and CFG.LOAD_SCREEN_SONG ~= false then
        state.loadSongTried = true
        local okS, name = pcall(state.loadingSong, true)
        state.loadSongName = okS and type(name) == "string" and name or nil
    end
    local pr = state.bankProgress
    local love = CFG.LOAD_SCREEN_LOVE ~= false
    local hearts = love and string.rep("<3 ", (math.floor(os.clock() * 3) % 4) + 1) or ""
    state.loadShownAt = state.loadShownAt or os.clock()
    local waited = os.clock() - state.loadShownAt
    -- (the estimate from how long it really took last time: load_times.txt; the warm-up's
    -- share only while it's on)
    if not state.loadEst then
        state.loadEst = CFG.LOAD_SCREEN_EST or 40
        pcall(function()
            local f = io.open("ue4ss/Mods/OverkillCoop/load_times.txt", "r")
            if not f then return end
            local t = f:read("*a") or ""
            f:close()
            local bank = tonumber(t:match("bank=([%d%.]+)")) or 0
            local warm = tonumber(t:match("warm=([%d%.]+)")) or 0
            if CFG.WARM_SPAWN == false or state.warmDone then warm = 0 end
            if bank + warm > 0 then state.loadEst = math.max(3, math.floor(bank + warm + 2 + 0.5)) end
        end)
    end
    local estTotal = state.loadEst
    local left = math.max(0, math.floor(estTotal - waited + 0.5))
    local buildLine = "build " .. tostring(state.build or "?")
    local timeLine = (left > 0 and string.format("about %d s to go", left) or "almost there...")
    local loveLine = love and (hearts .. "you've been hit with FREE LOVE " .. hearts) or ""
    -- (one counting line: the mod's files, then - once they're all in - the warm-up in its place)
    local countLine
    if pr and pr.done < pr.total then countLine = string.format("loading the mod  %d / %d", pr.done, pr.total)
    elseif state.bankWarming and state.warmProgress then countLine = string.format("warming up the people and bosses  %d / %d", state.warmProgress.done, state.warmProgress.total)
    elseif state.bankWarming then countLine = "warming up the people and bosses..."
    elseif pr then countLine = string.format("loading the mod  %d / %d", pr.done, pr.total)
    else countLine = "loading the mod..." end
    local songLine = ""
    if state.loadSongName then
        local okN, n = pcall(state.loadingSong, "name")
        songLine = "~ " .. ((okN and type(n) == "string" and n) or state.loadSongName) .. " ~"
    end
    local G = state.loadG
    if G then
        pcall(glyphRow, G, 1, loveLine, "p")
        pcall(glyphRow, G, 2, countLine, "c")
        pcall(glyphRow, G, 3, songLine, "c")
        pcall(glyphRow, G, "tl", buildLine, "c")
        pcall(glyphRow, G, "bl", timeLine, "c")
    elseif state.loadLoveTb then
        pcall(function() loadText:SetText(FText(buildLine .. "   " .. timeLine)) end)
        pcall(function() state.loadLoveTb:SetText(FText(loveLine)) end)
        pcall(function() state.loadTb2:SetText(FText(countLine .. (songLine ~= "" and ("\n" .. songLine) or ""))) end)
    else
        pcall(function() loadText:SetText(FText(buildLine .. "\n" .. (loveLine ~= "" and (loveLine .. "\n") or "") .. countLine .. "\n" .. songLine)) end)
    end
    -- (the menu's button sounds muted while the screen is up: buttons made the menu's click)
    if state.loadUiMute then pcall(state.loadUiMute, true) end
    -- (the menu may try to take the controls back: the loading screen keeps them till done)
    pcall(function() if not loadW:HasKeyboardFocus() then loadW:SetKeyboardFocus() end end)
end)
OK.addTickJob("toast", 0.1, function()
    if not valid(toastW) then return end
    if os.clock() > toastUntil then pcall(function() toastW:SetVisibility(2) end)
    else pcall(function() if not toastW:IsVisible() then toastW:SetVisibility(4) end; toastW:SetRenderOpacity(1.0) end) end
end)

-- a game started before the mod had finished loading (the loading screen should prevent it):
-- written down so it can be told apart from other trouble
for _, fn in ipairs({ "/Script/BFGCore.BFGGameFlowState_LoadGame:StartLoadGame", "/Script/BFGCore.BFGGameFlowState_LoadMap:StartMapLoad" }) do
    pcall(RegisterHook, fn, function()
        local pr = state.bankProgress
        local early = state.loadScreenUp or not state.bankDoneAt
        log("Game start (%s)%s", fn:match(":(.+)$"),
            early and string.format(": the mod hadn't finished loading (%s)", pr and (pr.done .. " / " .. pr.total) or "not begun") or ": the mod was ready")
        if early then state.startedEarly = true end
    end)
end

-- a game started before the mod was ready (should no longer happen): said on screen once the
-- map is up, and the lock comes back next time the menu shows
OK.onWorldChange(function()
    if not state.bankDoneAt then loadGone = false end
end)
OK.addTickJob("startedEarly", 3.0, function()
    if not (state.startedEarly and state.inLiveMap and state.toast) then return end
    if state.mapQuietUntil and os.clock() < state.mapQuietUntil + 3 then return end
    state.startedEarly = nil
    pcall(state.toast, "Third Eye hadn't finished loading: quit to the main menu and let it finish", 10, { R = 1, G = 0.4, B = 0.3, A = 1 })
end)

-- The keyboard's arrow keys don't move or turn Player 1's Crypto (they fly the free camera
-- and work the trainer). The game's own bindings on them are taken off at start (Trainer row
-- puts them back). WASD and the mouse still move and turn him as normal.
;(function()
    local ARROWS = { Up = true, Down = true, Left = true, Right = true }
    local removedAxis, removedAct = nil, nil
    local function settings() return StaticFindObject("/Script/Engine.Default__InputSettings") end
    local function unbind()
        if removedAxis then return end
        local s = settings()
        if not valid(s) then return end
        local ax, ac = {}, {}
        pcall(function() s.AxisMappings:ForEach(function(_, e) local m = e:get(); if ARROWS[m.Key.KeyName:ToString()] then ax[#ax + 1] = m end end) end)
        pcall(function() s.ActionMappings:ForEach(function(_, e) local m = e:get(); if ARROWS[m.Key.KeyName:ToString()] then ac[#ac + 1] = m end end) end)
        local names = {}
        for i, m in ipairs(ax) do
            pcall(function() names[#names + 1] = m.AxisName:ToString() .. "/" .. m.Key.KeyName:ToString() end)
            pcall(function() s:RemoveAxisMapping(m, i == #ax and #ac == 0) end)
        end
        for i, m in ipairs(ac) do
            pcall(function() names[#names + 1] = m.ActionName:ToString() .. "/" .. m.Key.KeyName:ToString() end)
            pcall(function() s:RemoveActionMapping(m, i == #ac) end)
        end
        removedAxis, removedAct = ax, ac
        -- (the players' own copies of the key map are rebuilt from the settings)
        pcall(function() for _, pc in ipairs(FindAllOf("PlayerController") or {}) do pcall(function() pc.PlayerInput:ForceRebuildingKeyMaps(true) end) end end)
        log("Arrow keys: taken off Crypto (%d binding(s): %s)", #ax + #ac, #names > 0 and table.concat(names, ", ") or "none found")
    end
    local function rebind()
        local s = settings()
        if not (valid(s) and removedAxis) then return end
        for i, m in ipairs(removedAxis) do pcall(function() s:AddAxisMapping(m, i == #removedAxis and #removedAct == 0) end) end
        for i, m in ipairs(removedAct) do pcall(function() s:AddActionMapping(m, i == #removedAct) end) end
        removedAxis, removedAct = nil, nil
        pcall(function() for _, pc in ipairs(FindAllOf("PlayerController") or {}) do pcall(function() pc.PlayerInput:ForceRebuildingKeyMaps(true) end) end end)
        log("Arrow keys: given back to Crypto")
    end
    local on = CFG.ARROWS_OFF_CRYPTO ~= false
    OK.onWorldChange(function() if on then OK.later(3, "arrowsOff", function() removedAxis = nil; unbind() end) end end)
    state.trainerExtras[#state.trainerExtras + 1] = { key = "x_arrows", page = 3,
        label = "Keyboard arrow keys move / turn Crypto",
        options = { "No (camera and trainer only)", "Yes (game's own)" },
        get = function() return on and "No (camera and trainer only)" or "Yes (game's own)" end,
        set = function(v) on = v:find("No", 1, true) ~= nil; if on then unbind() else rebind() end end }
end)()

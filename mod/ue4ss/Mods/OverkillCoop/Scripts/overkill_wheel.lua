--[[
    Third Eye Decalcified Co-op - the mind & weapons wheel (loaded by main.lua)

    Hold LB (each player on their own controller):
      * that player's half of the screen gets a see-through overlay; the game keeps running
        at full speed (the game's own wheel is still opened underneath, hidden, so the face
        buttons don't make Crypto jump or dash while choosing)
      * A / B / X / Y pick a weapon by its direction (Y up = Disintegrator, B right = Ion
        Detonator, A down = Zap-O-Matic, X left = Anal Probe); it's switched to on letting go
      * the D-pad moves through the 4x4 grid of mind powers; slot 1 (Lock-on) is the game's
        normal LT. The rest are shown as "coming soon" until they're built.
    A small panel above the weapon icon shows the chosen power and the concentration meter;
    "LT" appears on it when a power other than Lock-on is chosen.
]]

local OK = OverkillCoop
if not OK then
    print("[OverkillCoop wheel] the split-screen part didn't load; the wheel is off\n")
    return
end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local subObj, getPawn, kbDown = OK.subObj, OK.getPawn, OK.kbDown

local function wlog(fmt, ...) log("Wheel: " .. fmt, ...) end
-- beta power tuning (defaults if the main file doesn't set them)
local function default(k, v) if CFG[k] == nil then CFG[k] = v end end
default("BLACK_HOLE_RANGE", 1600)     -- how far Black Hole PK reaches (cm)
default("BLACK_HOLE_PULL", 2200)      -- pull speed
default("FREE_LOVE_PER_LEVEL", 3)     -- dancers needed per wanted level to clear it
default("FROZEN_OUTLINE", 2)          -- outline colour index on frozen people
default("BLACK_HOLE_SECONDS", 3.5)   -- how long Black Hole PK pulls before it blows
default("PYRO_SECONDS", 11)           -- how long a person burns (they turn to ash at 10 s)
default("PYRO_DPS", 14)               -- fire damage per second
default("PYRO_SPREAD", 230)           -- how close someone has to be to catch fire (touching)
default("PYRO_MAX", 6)                -- most people on fire at once
default("BALL_SIZE", 2.2)             -- bowling ball size (1 = 1 metre)
default("BALL_SPEED", 1500)           -- how fast it rolls (cm/s)
default("BALL_SECONDS", 12.0)         -- how long it rolls (about 200 m; 6 s was asked to go further)
default("BALL_DAMAGE", 45)            -- damage to each person it hits
default("PYRO_KILLS", true)
default("HYSTERIA_MAX", 8)            -- most people berserk at once
default("SNATCH_DOT_SECONDS", 4)      -- Body Snatch: one dot every this many seconds
default("OVERLOAD_SECONDS", 90)       -- Overload Mutation: how long the green glow lasts (they blow up if they die in that time)
default("OVERLOAD_RADIUS", 700)        -- Overload Mutation: blast radius (cm) when they die
default("OVERLOAD_GLOW", 6000)         -- Overload Mutation: brightness of the green glow
default("CLOAK_SECONDS", 10)          -- Cloak: seconds invisible
default("CLOAK_MATERIAL", "/Game/VFX/Materials/Meshes/M_Hologram_01.M_Hologram_01") -- Cloak look (the game's hologram); "" = only you see yourself
default("CLOAK_OPACITY", 0.6)          -- Cloak: how see-through (0 = gone, 0.48 = the game's hologram)
default("CLOAK_LINES", 0.8)            -- Cloak: brightness of the moving scan lines
default("CLOAK_GLOW", 6.0)             -- Cloak: glow (the game's hologram uses 100)
default("CLOAK_TINT", { R = 0.2, G = 0.85, B = 1.0, A = 1 })
default("CLOAK_FULL_SECONDS", 30)      -- Cloak: a full concentration bar lasts this long (tap LT again to stop)
default("DEFLECT_SLICE", 0.35)         -- Deflector: share of the shooter's health a bounced shot takes
default("DEFLECT_DAMAGE", 30)         -- Deflector: damage a bounced-back shot does to whoever fired it
default("TETHER_RANGE", 6000)         -- Psychic Tether (grapple): how far it reaches (cm)
default("TETHER_SPEED", 4500)         -- Psychic Tether (grapple): top swing speed
default("TETHER_REEL", 1100)          -- Psychic Tether: how fast the rope shortens (cm/s)
default("TETHER_SECONDS", 8)          -- Psychic Tether: longest swing before it lets go
default("SENTRY_SCALE", 0.8)           -- Sentry Probe: size of the Orthopox drone model
default("SENTRY_YAW", 0)              -- Sentry Probe: turn the model if it faces sideways (90, 180, -90)
default("SENTRY_SECONDS", 50)         -- Sentry Probe: seconds it stays
default("SENTRY_RANGE", 1500)
default("SENTRY_DAMAGE", 15)
default("SENTRY_ZAP_SLICE", 0.12)     -- Sentry Probe: share of a person's health each zap takes (every 0.5 s)
default("MARK_TEXT_SIZE", 26)         -- size of the word over affected people
default("POWER_ARCS", false)          -- lightning from Crypto to whoever a power hits
default("MARK_HEIGHT", 120)           -- how far above their middle it floats (cm)
default("MARK_RANGE", 4000)           -- shown within this distance
default("MARK_MAX", 10)               -- most icons at once per screen
default("WHEEL_PROTECT", true)         -- invincible and unseen while the LB menu is open
default("FREE_LOVE_SPLIT", true)      -- Free Love with Player 2 in too (its party / hearts extras stay single player)
default("FREE_RANGE", 2600)           -- how far Free Love / Free Fear reach (cm)
default("FEAR_SECONDS", 10)           -- how long Free Fear lasts
default("WAVE_ORBS", 9)               -- orbs in the cone wave
default("WAVE_SECONDS", 0.6)
default("HYSTERIA_HIDES_PLAYERS", true) -- berserk people don't see the players (so they fight each other)
default("SCAN_REFILL_DOTS", 3)        -- reading a mind gives back this many of the 6 dots (2005 style)
default("SCAN_SECONDS", 0.5)          -- how long Y has to stay on a person to count as a read
default("SCAN_SAME_PERSON", 30)       -- seconds before the same person can be read again
default("SCAN_REPORT", true)          -- (testing) write down what the game's scan ability does

------------------------------------------------------------------------------------------
-- Content
------------------------------------------------------------------------------------------
-- Weapon directions: face button, label, words that appear in the weapon's class name
local WEAPONS = {
    { key = "Gamepad_FaceButton_Top",    btn = "Y", label = "Disintegrator Ray", match = { "Disinteg" },
      icon = { { "icon_weapon", "desinteg" }, { "icon_weapon", "disinteg" }, { "icon", "disinteg" } } },
    { key = "Gamepad_FaceButton_Right",  btn = "B", label = "Ion Detonator",     match = { "Ion" },
      icon = { { "icon", "ion" , "deto" }, { "weapon", "ion" }, { "iondeto" }, { "ion_deto" } } },
    { key = "Gamepad_FaceButton_Bottom", btn = "A", label = "Zap-O-Matic",       match = { "Zap" },
      icon = { { "icon", "zap" }, { "weapon", "zap" }, { "zap" } } },
    { key = "Gamepad_FaceButton_Left",   btn = "X", label = "Anal Probe",        match = { "Probe" },
      icon = { { "icon", "probe" }, { "weapon", "probe" }, { "analprobe" }, { "anal" } } },
}

-- The game's own mind abilities, shown down the sides like the vanilla wheel (icon and
-- its controller button)
local SIDE_ABILITIES = {
    { icon = "icon_holobob01", btn = "durango_dpad_up_png", left = true },
    { icon = "icon_psy_follow01", btn = "durango_dpad_down_png", left = true },
    { icon = "icon_psy_distract01", btn = "durango_dpad_left_png", left = true },
    { icon = "icon_psy_forget01", btn = "durango_dpad_right_png", left = true },
    { icon = "icon_psy_pk01", btn = "durango_rb_png" },
    { icon = "icon_psy_scan01", btn = "durango_y_png" },
    { icon = "icon_psy_extract01", btn = "durango_x_png" },
}

-- The mind powers (4 x 4 grid). ready = usable now; the rest say "coming soon".
local POWERS = {
    { name = "Lock-on",            cost = "free",      ready = true,  desc = "The game's normal LT lock-on." },
    { name = "Free Love",          cost = "free",         ready = true, beta = true, cast = "freelove",
      desc = "Hold LT: a love beam like the second game's. Keep people in it and they fall for you, then dance. Enough dancers clear the wanted level." },
    { name = "Free Fear",          cost = "1 per skeleton", ready = true, beta = true, cast = "freefear",
      desc = "LT: instant terror. Everyone in front of you drops the fight and runs. Anyone close is scared to the bone: they freeze, turn into a skeleton for good (a dot each), drop their guns and flee, and their panic spreads to anyone who sees them. Before long the skeleton collapses and its brain pops out - pick it up for concentration. Robots and bosses only get scared. Raises the alert fast." },
    { name = "Riot Hysteria",     cost = "2",         ready = true, beta = true, cast = "hysteria",
      desc = "LT: drive someone berserk. They lash out at whoever is nearest, and anyone they hurt catches it too." },
    { name = "Body Snatch",        cost = "1",         ready = true, beta = true, cast = "bodysnatch",
      desc = "LT on someone: take their body and look. Full heal, faster run. Your disguise wears down over time, faster when you're wanted or hit. LT again to jump out." },
    { name = "Cryokinesis",        cost = "1 per second", ready = true, beta = true, cast = "cryo",
      desc = "Hold LT: a freezing cone slows people, then freezes them solid. Shoot a frozen one to shatter it." },
    { name = "Pyrokinesis",        cost = "2",         ready = true, beta = true, cast = "pyro",
      desc = "LT: set the person in front of you ablaze. They run screaming, and anyone they touch catches fire too." },
    { name = "Mutant Shockwave",   cost = "2-3",       ready = true, beta = true, cast = "shockwave",
      desc = "Hold LT to charge (3 stages), let go: a ground wave rolls out and launches everyone skyward. (To become the psi mutants' own shockwave.)" },
    { name = "Psi-Barrage",        cost = "2",         ready = true, beta = true, cast = "psibarrage",
      desc = "LT: a psychic burst goes off right on up to 3 enemies in front of you (or where you aim), knocking everyone near it off their feet." },
    { name = "Super Baller Disc",  cost = "2",         ready = true, beta = true, cast = "baller", hidden = true,
      desc = "LT: a purple disc like the second game's Dislocator. It skims to your target, latches on and drags them, bowling over anyone in the way, then bounces to the next one." },
    { name = "Black Hole PK",      cost = "3",         ready = true, beta = true, cast = "blackhole",
      desc = "Hold something with PK: it becomes a gravity pit, slowly drawing in people and cars from far around into a ball that follows it wherever you move it - nobody hurt. LT: the ball is crushed and blows, killing what's in it (2). LT with nothing gathered: the old black hole (3). L3 / R3 while holding: whirlwind." },
    { name = "Cloak & Deflector",  cost = "drain",     ready = true, beta = true, cast = "cloak",
      desc = "Tap LT: cloak on (uses the bar up as it goes), tap again: off. Hold LT: Crypto's shield as a dome." },
    { name = "Overload Mutation",  cost = "3/4 bar",         ready = true, beta = true, cast = "overload",
      desc = "LT: someone glows radioactive green like the mutant cows, and blows up like one when they die." },
    { name = "Furon Sentry Probe", cost = "drain",         ready = true, beta = true, cast = "sentry",
      desc = "LT: a drone hovers over your shoulder and shoots enemies near you, like the second game's Gastro. Tap LT at someone: it flies over and goes after them. Tap LT at nobody: send it home." },
}

-- Colours in the game's HUD palette
local COL = {
    cyan    = { R = 0.36, G = 0.92, B = 1.0, A = 1 },
    cyanDim = { R = 0.25, G = 0.55, B = 0.62, A = 1 },
    yellow  = { R = 1.0, G = 0.82, B = 0.22, A = 1 },
    white   = { R = 0.92, G = 0.96, B = 1.0, A = 1 },
    grey    = { R = 0.55, G = 0.62, B = 0.66, A = 1 },
    bg      = { R = 0.0, G = 0.05, B = 0.07, A = 0.45 },
    card    = { R = 0.02, G = 0.12, B = 0.15, A = 0.82 },
    cardOn  = { R = 0.06, G = 0.3, B = 0.36, A = 0.92 },
    cardSel = { R = 0.42, G = 0.32, B = 0.04, A = 0.95 },
    cell    = { R = 0.0, G = 0.1, B = 0.12, A = 0.4 },
    cellOn  = { R = 0.08, G = 0.42, B = 0.5, A = 0.6 },
}

------------------------------------------------------------------------------------------
-- Little UMG helpers
------------------------------------------------------------------------------------------
local function U(cn, tree, name) return StaticConstructObject(StaticFindObject("/Script/UMG." .. cn), tree, FName(name)) end
local uid = 0
local function nm(base) uid = uid + 1; return string.format("OKW_%s_%d", base, uid) end

local function textBlock(tree, str, size, col)
    local t = U("TextBlock", tree, nm("T"))
    pcall(function() t:SetText(FText(str)) end)
    -- (the wheel keeps the game's HUD font: the Menu look font is for the words in the world)
    if not (state.applyGameFont and state.applyGameFont(t, size)) then
        pcall(function() local f = t.Font; f.Size = size; t:SetFont(f) end)
    end
    pcall(function() t:SetColorAndOpacity({ SpecifiedColor = col or COL.white, ColorUseRule = 0 }) end)
    pcall(function() t:SetJustification(1) end)   -- centred
    return t
end
local function setText(t, str) pcall(function() t:SetText(FText(str)) end) end
local function setColor(t, col) pcall(function() t:SetColorAndOpacity({ SpecifiedColor = col, ColorUseRule = 0 }) end) end
local function border(tree, col, pad)
    local b = U("Border", tree, nm("B"))
    pcall(function() b:SetBrushColor(col) end)
    pad = pad or 8
    pcall(function() b:SetPadding({ Left = pad, Top = pad, Right = pad, Bottom = pad }) end)
    return b
end
local function sized(tree, child, w, h)
    local sb = U("SizeBox", tree, nm("S"))
    if w then pcall(function() sb:SetWidthOverride(w) end) end
    if h then pcall(function() sb:SetHeightOverride(h) end) end
    pcall(function() sb:SetContent(child) end)
    return sb
end

-- Add to a UniformGridPanel at a row / column (this engine version sets them on the slot)
local gridLogged = false
local function gridAdd(grid, child, r, c)
    local ok, slot = pcall(function() return grid:AddChildToUniformGrid(child) end)
    if not (ok and slot) then ok, slot = pcall(function() return grid:AddChild(child) end) end
    if ok and slot then
        pcall(function() slot:SetRow(r) end)
        pcall(function() slot:SetColumn(c) end)
        pcall(function() slot:SetHorizontalAlignment(2) end)
        pcall(function() slot:SetVerticalAlignment(2) end)
    elseif not gridLogged then
        gridLogged = true
        wlog("couldn't add to a grid: %s", tostring(slot))
    end
end

-- A widget to build in: one of the game's own small HUD widget classes, emptied out
local function newHost(pc)
    local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
    local template = nil
    for _, w in ipairs(OK.hudWidgetsOf(OK.player1Controller())) do
        local note = subObj(w, "BPW_HUD_TextNotification")
        if note then template = note break end
    end
    -- (the saucer's HUD has no text notification to borrow: the kind seen on foot is kept)
    local cls = nil
    if template then cls = template:GetClass(); state.hostWidgetClass = cls
    elseif state.hostWidgetClass and valid(state.hostWidgetClass) then cls = state.hostWidgetClass end
    -- (nothing to borrow, e.g. started in the saucer: a blank widget of the plain UserWidget
    -- class, given a widget tree of its own)
    local function blank()
        local okW, w0 = pcall(function() return wbl:Create(OK.getWorld(), StaticFindObject("/Script/UMG.UserWidget"), pc) end)
        if not (okW and valid(w0)) then return nil end
        local tr = subObj(w0, "WidgetTree")
        if not tr then
            pcall(function()
                tr = StaticConstructObject(StaticFindObject("/Script/UMG.WidgetTree"), w0, FName("WidgetTree"))
                w0.WidgetTree = tr
            end)
        end
        if tr and valid(tr) then return w0, tr end
        return nil
    end
    if not valid(wbl) then return nil end
    if not cls then
        local w0, tr = blank()
        if w0 then return w0, tr end
        if not state.hostMissLogged then state.hostMissLogged = true; wlog("Wheel: no widget to build on yet (seen on foot first)") end
        return nil
    end
    local okC, w = pcall(function() return wbl:Create(OK.getWorld(), cls, pc) end)
    if not (okC and valid(w)) then return blank() end
    local tree = subObj(w, "WidgetTree")
    if not tree then return blank() end
    return w, tree
end

------------------------------------------------------------------------------------------
-- The game's own UI images (PaperSprites), found by name while the game runs
------------------------------------------------------------------------------------------
local sprites = nil   -- { {obj, name(lower), full} }
local function spriteList()
    if sprites then return sprites end
    sprites = {}
    local lines = {}
    pcall(function()
        for _, sp in ipairs(FindAllOf("PaperSprite") or {}) do
            if valid(sp) then
                local full = OK.nameOf(sp)
                local short = full:match("%.([^%.]+)$") or full
                sprites[#sprites + 1] = { obj = sp, name = short:lower(), full = full }
                if full:find("/Game/UI/", 1, true) then lines[#lines + 1] = full end
            end
        end
    end)
    table.sort(lines)
    if CFG.WHEEL_REPORT then
        local f = io.open("dump_ui_sprites.txt", "w")
        if f then f:write(table.concat(lines, "\n")); f:close() end
    end
    wlog("found %d game UI images (%d under /Game/UI)", #sprites, #lines)
    return sprites
end
-- first sprite whose name has every word of one of the patterns (patterns tried in order)
local spriteCache = {}
local function findSprite(key, patterns)
    if spriteCache[key] ~= nil then return spriteCache[key] or nil end
    local found = false
    for _, pat in ipairs(patterns) do
        for _, e in ipairs(spriteList()) do
            local ok = true
            for _, word in ipairs(pat) do if not e.name:find(word, 1, true) then ok = false break end end
            if ok and valid(e.obj) then found = e.obj break end
        end
        if found then break end
    end
    spriteCache[key] = found
    wlog("image for %s: %s", key, found and OK.shortName(found) or "none found")
    return found or nil
end
local function setSprite(img, sprite)
    if not (img and sprite) then return false end
    local ok = pcall(function() img:SetBrushFromAtlasInterface(sprite, false) end)
    if not ok then ok = pcall(function() img:SetBrushResourceObject(sprite) end) end
    return ok
end
OK.onWorldChange(function() sprites = nil; spriteCache = {} end)

------------------------------------------------------------------------------------------
-- Per player
------------------------------------------------------------------------------------------
local P = { {}, {}, {}, {} }   -- [1] Player 1, [2] Player 2, [3] / [4] Players 3 and 4
OK.onWorldChange(function()
    for _, p in ipairs(P) do
        p.overlay, p.panel, p.cards, p.cells = nil, nil, nil, nil
        p.open, p.pending, p.inputOff = false, nil, nil
    end
end)

-- Power icons: PNG files in the mod's Icons folder, loaded with the engine's own image import
local ICON_FILE = {
    ["Lock-on"] = "lockon", ["Psychic Ragdoll"] = "ragdoll", ["Free Love"] = "freelove", ["Free Fear"] = "freefear",
    ["Cryokinesis"] = "cryo", ["Zero-G Cone"] = "zerog", ["Abducto-Beam"] = "zerog", ["Mutant Shockwave"] = "shockwave", ["Pyrokinesis"] = "pyro",
    ["Riot Hysteria"] = "hysteria", ["Body Snatch"] = "bodysnatch", ["Puppet"] = "bodysnatch", ["Overload Mutation"] = "overload",
    ["Cloak & Deflector"] = "cloak", ["Psychic Tether"] = "tether", ["Kinetic Overload"] = "kinetic",
    ["Black Hole PK"] = "blackhole", ["Furon Sentry Probe"] = "sentry",
    ["Call Saucer"] = "callsaucer", ["Swap Places"] = "swap", ["Blink"] = "blink",
    ["Ball Lightning"] = "balllightning", ["Mass Pyro"] = "masspyro",
    ["Psi-Barrage"] = "psibarrage", ["Super Baller Disc"] = "baller",
}
local iconDir = nil
local function findIconDir()
    if iconDir then return iconDir end
    local src = debug.getinfo(1, "S").source or ""
    src = src:gsub("^@", ""):gsub("/", "\\")
    local base = src:match("^(.*\\)Scripts\\[^\\]+$")
    -- try the script's own folder first, then the usual places (relative to the game's folder)
    local tries = {}
    if base then tries[#tries + 1] = base; tries[#tries + 1] = "ue4ss\\" .. base end
    tries[#tries + 1] = "ue4ss\\Mods\\OverkillCoop\\"
    tries[#tries + 1] = "Mods\\OverkillCoop\\"
    for _, t in ipairs(tries) do
        local f = io.open(t .. "Icons\\power_lockon.png", "rb")
        if f then
            f:close()
            iconDir = t .. "Icons\\"
            wlog("power icons found in %s", iconDir)
            return iconDir
        end
    end
    iconDir = tries[1] .. "Icons\\"
    wlog("power icons folder not found (looked from %s)", src)
    return iconDir
end
local iconTex = {}
local function powerTexture(name)
    local key = ICON_FILE[name]
    if not key then return nil end
    local t = iconTex[key]
    if t and valid(t) then return t end
    local path = findIconDir() .. "power_" .. key .. ".png"
    local ok, tex = pcall(function()
        local lib = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
        return lib:ImportFileAsTexture2D(OK.getWorld(), path)
    end)
    if ok and valid(tex) then
        iconTex[key] = tex
        return tex
    end
    if not state.iconFailLogged then
        state.iconFailLogged = true
        wlog("couldn't load power icon %s (%s)", path, tostring(tex))
    end
    iconTex[key] = false
    return nil
end
OK.onWorldChange(function() for k, v in pairs(iconTex) do if v == false then iconTex[k] = nil end end end)
local function setPowerIcon(img, name)
    local tex = powerTexture(name)
    if not tex then return false end
    local ok = pcall(function() img:SetBrushFromTexture(tex, false) end)
    if not ok then ok = pcall(function() img:SetBrushResourceObject(tex) end) end
    return ok
end

local function controllers()
    local list = { OK.player1Controller() }
    if valid(state.p2) then
        list[2] = state.p2
        -- Players 3 and 4 (only ever in the game after Player 2)
        for slot = 3, 4 do
            local xp = state.extraPlayers and state.extraPlayers[slot]
            if valid(xp) and #list == slot - 1 then list[slot] = xp end
        end
    end
    return list
end
-- each player's part of the screen (UMG units): 1-2 players halves, 3 players (P1 on top),
-- 4 players quarters
local function areaOf(i, size)
    local n = #controllers()
    local w, h = size.X, size.Y
    if n == 2 then
        if state.splitVertical ~= false then w = w / 2 else h = h / 2 end
    elseif n == 3 then
        h = h / 2
        if i ~= 1 then w = w / 2 end
    elseif n >= 4 then
        w, h = w / 2, h / 2
    end
    return w, h
end
state.wheelAreaOf = areaOf
-- (whether a player's game HUD is up, as the meter last saw it: others can skip their own look)
state.wheelGameHudShown = function(i) return P[i] and P[i].gameHudShown end

local function onFoot(pawn)
    return valid(pawn) and OK.nameOf(pawn):find("CharacterPlayer") ~= nil
end

local function weaponsOf(pawn)
    local eq = subObj(pawn, "m_pEquipmentManagerComponent")
    if not eq then return {}, nil, nil end
    local list = {}
    pcall(function() list = OK.arrayToList(eq.m_aWeaponList) end)
    local cur = nil
    pcall(function() cur = eq:GetCurrentWeapon() end)
    if not valid(cur) then pcall(function() cur = OK.arrayToList(eq:GetCurrentWeapons())[1] end) end
    return list, cur, eq
end

local function findWeapon(list, entry)
    for _, w in ipairs(list) do
        if valid(w) then
            local n = OK.nameOf(w)
            for _, m in ipairs(entry.match) do
                if n:find(m, 1, true) and not n:find("/UFO/", 1, true) then return w end
            end
        end
    end
    return nil
end

local function ammoText(w)
    local a, m = nil, nil
    pcall(function() a = w:GetAmmo() end)
    pcall(function() m = w:GetMaxAmmo() end)
    if type(a) == "number" and type(m) == "number" and m > 0 then return string.format("%d / %d", a, m) end
    return ""
end

-- The game's own wheel keeps a hint widget per mind ability (icon + controller button). Read
-- them: left wing = the first 4 (Holobob and the hypnosis commands), right = the rest.
state.abilityHints = function()
    if state.hintCache then return state.hintCache end
    local by = {}
    local order = {}
    local function inst(path)
        return path:match("(BPW_WeaponSelectorAbilityHint_C_%d+)%.")
    end
    pcall(function()
        for _, img in ipairs(FindAllOf("Image") or {}) do
            local okP, path = pcall(function() return img:GetFullName() end)
            local id = okP and path and path:find("/Engine/Transient", 1, true) and inst(path)
            if id then
                if not by[id] then by[id] = {}; order[#order + 1] = id end
                local okB, res = pcall(function() return img.Brush.ResourceObject end)
                local rn = (okB and valid(res)) and OK.nameOf(res) or ""
                if path:find("IMG_Ability", 1, true) and valid(res) then by[id].icon = res
                elseif rn:find("Durango", 1, true) or rn:find("Buttons", 1, true) then by[id].prompt = res end
            end
        end
        for _, cls in ipairs({ "TextBlock", "RichTextBlock" }) do
            for _, t in ipairs(FindAllOf(cls) or {}) do
                local okP, path = pcall(function() return t:GetFullName() end)
                local id = okP and path and path:find("/Engine/Transient", 1, true) and inst(path)
                if id and by[id] then
                    local okT, txt = pcall(function() return t:GetText():ToString() end)
                    if okT and txt and #txt > 0 and #txt < 40 then by[id].promptText = by[id].promptText or txt end
                end
            end
        end
    end)
    table.sort(order, function(a, b) return tonumber(a:match("_(%d+)$")) < tonumber(b:match("_(%d+)$")) end)
    -- the vanilla controller buttons for each ability (the game keeps these in its input
    -- setup files, out of reach): D-pad for Holobob and the hypnosis commands, RB / X / Y
    local BUTTONS = {
        { "holobob", "durango_dpad_up_png" }, { "psy_distract", "durango_dpad_left_png" },
        { "psy_forget", "durango_dpad_right_png" }, { "psy_follow", "durango_dpad_down_png" },
        { "psy_pk", "durango_rb_png" }, { "psy_extract", "durango_x_png" }, { "psy_scan", "durango_y_png" },
    }
    local res = { left = {}, right = {} }
    for k, id in ipairs(order) do
        local h = by[id]
        if h.icon and not h.prompt then
            local iname = OK.nameOf(h.icon):lower()
            for _, b in ipairs(BUTTONS) do
                if iname:find(b[1], 1, true) then h.prompt = findSprite("button " .. b[2], { { b[2] } }) end
            end
        end
        if h.icon then
            local side = (k <= 4) and res.left or res.right
            side[#side + 1] = h
            wlog("ability hint %s: %s, button %s %s", id, OK.shortName(h.icon), h.prompt and OK.shortName(h.prompt) or "-", h.promptText or "")
        end
    end
    if #res.left + #res.right > 0 then state.hintCache = res end
    return res
end
OK.onWorldChange(function() state.hintCache = nil end)

------------------------------------------------------------------------------------------
-- The overlay (one per player, on that player's half of the screen)
------------------------------------------------------------------------------------------
local function buildOverlay(i, pc)
    local w, tree = newHost(pc)
    if not w then return nil end
    local root = U("Overlay", tree, nm("Root"))
    local bg = border(tree, COL.bg, 0)
    pcall(function()
        local s = root:AddChildToOverlay(bg)
        s:SetHorizontalAlignment(0); s:SetVerticalAlignment(0)   -- fill
    end)
    local col = U("VerticalBox", tree, nm("Col"))
    pcall(function()
        local s = root:AddChildToOverlay(col)
        s:SetHorizontalAlignment(2); s:SetVerticalAlignment(2)   -- centre
    end)
    local function addV(parent, child, pad)
        local ok, s = pcall(function() return parent:AddChildToVerticalBox(child) end)
        if ok and s then
            pcall(function() s:SetHorizontalAlignment(2) end)
            if pad then pcall(function() s:SetPadding({ Left = 0, Top = pad, Right = 0, Bottom = pad }) end) end
        end
    end
    addV(col, textBlock(tree, "MIND  &  WEAPONS", 26, COL.cyan), 6)
    -- (the shortcuts that aren't on the wheel itself)
    addV(col, textBlock(tree, "LB + L3 + R3: call your saucer     Select + D-pad: skins and colours", 13, COL.cyanDim), 2)
    local stripSlot = U("VerticalBox", tree, nm("StripSlot"))
    addV(col, stripSlot, 4)

    local row = U("HorizontalBox", tree, nm("Row"))
    addV(col, row, 8)

    -- weapons: a plus shape (Y up, X left, B right, A down)
    local cross = U("UniformGridPanel", tree, nm("Cross"))
    pcall(function() cross:SetSlotPadding({ Left = 4, Top = 4, Right = 4, Bottom = 4 }) end)
    local cards = {}
    local spots = { Y = { 0, 1 }, X = { 1, 0 }, B = { 1, 2 }, A = { 2, 1 } }
    for wi, e in ipairs(WEAPONS) do
        local b = border(tree, { R = 0, G = 0, B = 0, A = 0 }, 4)   -- no box, just the icon
        local v = U("VerticalBox", tree, nm("CardV"))
        local label = textBlock(tree, e.label, 12, COL.white)
        local ammo = textBlock(tree, "", 12, COL.cyanDim)
        local sp = findSprite(e.label, e.icon)
        local btnSp = findSprite("button " .. e.btn, { { "durango_" .. e.btn:lower() .. "_png" } })
        if btnSp then
            local bi = U("Image", tree, nm("Btn"))
            setSprite(bi, btnSp)
            addV(v, sized(tree, bi, 30, 30))
        else
            addV(v, textBlock(tree, e.btn, 18, COL.yellow))
        end
        local icon = nil
        if sp then
            icon = U("Image", tree, nm("Icon"))
            setSprite(icon, sp)
            addV(v, sized(tree, icon, 72, 72))
        end
        addV(v, label); addV(v, ammo)
        pcall(function() b:SetContent(v) end)
        local sb = sized(tree, b, 150, 138)
        gridAdd(cross, sb, spots[e.btn][1], spots[e.btn][2])
        cards[wi] = { border = b, label = label, ammo = ammo, icon = icon }
    end
    gridAdd(cross, sized(tree, U("SizeBox", tree, nm("Mid")), 40, 40), 1, 1)
    -- the game's own mind-ability hints (yellow icons) on the left of the weapons, the rest on
    -- the right of the powers grid, with their controller buttons
    local hints = { left = {}, right = {} }
    for _, e in ipairs(SIDE_ABILITIES) do
        local ic = findSprite("ability " .. e.icon, { { e.icon } })
        if ic then
            local side = e.left and hints.left or hints.right
            side[#side + 1] = { icon = ic, prompt = findSprite("button " .. e.btn, { { e.btn } }) }
        end
    end
    local function hintColumn(list)
        local hv = U("VerticalBox", tree, nm("Hints"))
        for _, h in ipairs(list) do
            local hb = U("HorizontalBox", tree, nm("Hint"))
            if h.prompt then
                local pi2 = U("Image", tree, nm("HintBtn"))
                setSprite(pi2, h.prompt)
                pcall(function() local sl = hb:AddChildToHorizontalBox(sized(tree, pi2, 30, 30)); sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 0, Top = 0, Right = 6, Bottom = 0 }) end)
            elseif h.promptText then
                pcall(function() local sl = hb:AddChildToHorizontalBox(textBlock(tree, h.promptText, 12, COL.cyan)); sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 0, Top = 0, Right = 6, Bottom = 0 }) end)
            end
            local ii = U("Image", tree, nm("HintIcon"))
            setSprite(ii, h.icon)
            pcall(function() local sl = hb:AddChildToHorizontalBox(sized(tree, ii, 56, 56)); sl:SetVerticalAlignment(2) end)
            pcall(function() local sl = hv:AddChildToVerticalBox(hb); sl:SetPadding({ Left = 0, Top = 6, Right = 0, Bottom = 6 }) end)
        end
        return hv
    end
    if #hints.left > 0 then
        pcall(function()
            local sl = row:AddChildToHorizontalBox(hintColumn(hints.left))
            sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 0, Top = 0, Right = 26, Bottom = 0 })
        end)
    end
    pcall(function()
        local s = row:AddChildToHorizontalBox(cross)
        s:SetVerticalAlignment(2)
        s:SetPadding({ Left = 0, Top = 0, Right = 28, Bottom = 0 })
    end)
    -- the enemy gun slot (RB): a picture of the gun picked and its name
    local gunCard = nil
    if #(state.gunSlot or {}) > 0 then pcall(function()
        local gv = U("VerticalBox", tree, nm("GunSlot"))
        local head = U("HorizontalBox", tree, nm("GunHead"))
        local rbSp = findSprite("button rb", { { "durango_rb_png" }, { "durango_rb" } })
        if rbSp then
            local bi = U("Image", tree, nm("RbImg"))
            setSprite(bi, rbSp)
            pcall(function() local sl = head:AddChildToHorizontalBox(sized(tree, bi, 30, 30)); sl:SetVerticalAlignment(2) end)
        else
            pcall(function() local sl = head:AddChildToHorizontalBox(textBlock(tree, "RB", 18, COL.yellow)); sl:SetVerticalAlignment(2) end)
        end
        pcall(function() local sl = head:AddChildToHorizontalBox(textBlock(tree, "  HUMAN GUN", 12, COL.cyan)); sl:SetVerticalAlignment(2) end)
        addV(gv, head)
        local frame = border(tree, { R = 0.02, G = 0.12, B = 0.15, A = 0.6 }, 2)
        local img = U("Image", tree, nm("GunImg"))
        pcall(function() frame:SetContent(img) end)
        addV(gv, sized(tree, frame, 192, 96), 3)
        local name = textBlock(tree, "Crypto's own", 13, COL.white)
        addV(gv, name)
        addV(gv, textBlock(tree, "HOLD LB + RB, D-pad to select", 10, COL.cyanDim))
        local s = row:AddChildToHorizontalBox(gv)
        s:SetVerticalAlignment(2)
        s:SetPadding({ Left = 0, Top = 0, Right = 28, Bottom = 0 })
        gunCard = { img = img, name = name, frame = frame }
    end) end

    -- mind powers: 4 x 4
    local grid = U("UniformGridPanel", tree, nm("Grid"))
    pcall(function() grid:SetSlotPadding({ Left = 3, Top = 3, Right = 3, Bottom = 3 }) end)
    local cells = {}
    for pi, pw in ipairs(POWERS) do
        local b = border(tree, COL.cell, 4)
        local t = textBlock(tree, pw.name .. ((pw.beta and CFG.SHOW_BETA == true) and "  BETA" or ""), 9, pw.ready and COL.white or COL.grey)
        pcall(function() t:SetAutoWrapText(true) end)
        pcall(function() t:SetJustification(1) end)
        local img = U("Image", tree, nm("PowIcon"))
        local hasIcon = setPowerIcon(img, pw.name)
        if hasIcon then
            local cv = U("VerticalBox", tree, nm("PowCell"))
            pcall(function() local sl = cv:AddChildToVerticalBox(sized(tree, img, 58, 58)); sl:SetHorizontalAlignment(2) end)
            pcall(function() local sl = cv:AddChildToVerticalBox(t); sl:SetHorizontalAlignment(2); sl:SetPadding({ Left = 0, Top = 2, Right = 0, Bottom = 0 }) end)
            pcall(function() b:SetContent(cv) end)
        else
            pcall(function() b:SetContent(t) end)
        end
        local sb = sized(tree, b, 104, hasIcon and 92 or 52)
        gridAdd(grid, sb, (pi - 1) // 4, (pi - 1) % 4)
        cells[pi] = { border = b, text = t, icon = hasIcon and img or nil }
    end
    local gv = U("VerticalBox", tree, nm("GridV"))
    do
        local gh = U("HorizontalBox", tree, nm("GridHead"))
        local dp = findSprite("button dpad", { { "durango_dpad_all" } })
        if dp then
            local di = U("Image", tree, nm("DpadImg"))
            setSprite(di, dp)
            pcall(function() local sl = gh:AddChildToHorizontalBox(sized(tree, di, 24, 24)); sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 0, Top = 0, Right = 6, Bottom = 0 }) end)
        end
        pcall(function() local sl = gh:AddChildToHorizontalBox(textBlock(tree, "choose     ", 12, COL.cyanDim)); sl:SetVerticalAlignment(2) end)
        local ltSp = findSprite("button lt", { { "durango_lt_png" } })
        if ltSp then
            local ti = U("Image", tree, nm("LTImg"))
            setSprite(ti, ltSp)
            pcall(function() local sl = gh:AddChildToHorizontalBox(sized(tree, ti, 24, 24)); sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 0, Top = 0, Right = 6, Bottom = 0 }) end)
        end
        pcall(function() local sl = gh:AddChildToHorizontalBox(textBlock(tree, "use     MIND POWERS", 12, COL.cyanDim)); sl:SetVerticalAlignment(2) end)
        addV(gv, gh, 2)
    end
    addV(gv, grid)
    pcall(function()
        local s = row:AddChildToHorizontalBox(gv)
        s:SetVerticalAlignment(2)
    end)
    if #hints.right > 0 then
        pcall(function()
            local sl = row:AddChildToHorizontalBox(hintColumn(hints.right))
            sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 26, Top = 0, Right = 0, Bottom = 0 })
        end)
    end

    -- the banner: chosen power's name, cost and what it does
    -- the info strip, like the mothership's: thin cyan rules above and below a dark glass
    -- band of a fixed size (long descriptions wrap inside it, the strip never resizes)
    local strip = U("VerticalBox", tree, nm("Strip"))
    local function rule()
        local l = border(tree, { R = 0.36, G = 0.92, B = 1.0, A = 0.7 }, 0)
        return sized(tree, l, 860, 1)
    end
    local banner = border(tree, { R = 0.0, G = 0.06, B = 0.08, A = 0.55 }, 0)
    pcall(function() banner:SetPadding({ Left = 24, Top = 8, Right = 24, Bottom = 8 }) end)
    local bv = U("VerticalBox", tree, nm("BannerV"))
    local bName = textBlock(tree, "", 18, COL.yellow)
    local bCost = textBlock(tree, "", 11, COL.cyan)
    local bDesc = textBlock(tree, "", 13, COL.white)
    -- wrap at the strip's width (less its padding), so text always fits inside it
    pcall(function() bDesc:SetAutoWrapText(false) end)
    pcall(function() bDesc.WrapTextAt = 800 end)
    pcall(function() bDesc:SetWrapTextAt(800) end)
    addV(bv, bName); addV(bv, bCost, 1); addV(bv, bDesc, 2)
    pcall(function() banner:SetContent(bv) end)
    addV(strip, rule())
    addV(strip, sized(tree, banner, 860, 100))
    addV(strip, rule())
    addV(stripSlot, strip)
    addV(col, textBlock(tree, "Let go of LB to switch", 12, COL.cyanDim), 2)

    pcall(function() tree.RootWidget = root end)
    pcall(function() w:SetVisibility(4) end)   -- visible, clicks go through
    pcall(function() w:SetRenderOpacity(1.0) end)
    -- smaller on the smaller screens of 3-4 player split screen
    -- full size, unless it wouldn't fit the player's part of the screen (3-4 players)
    pcall(function()
        local wll = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
        local vs = wll:GetViewportSize(OK.getWorld())
        local dpi = wll:GetViewportScale(OK.getWorld())
        dpi = (type(dpi) == "number" and dpi > 0) and dpi or 1
        local aw, ah = areaOf(i, { X = vs.X / dpi, Y = vs.Y / dpi })
        local dw, dh = CFG.WHEEL_DESIGN_W or 1000, CFG.WHEEL_DESIGN_H or 900
        -- (its measured size, when bigger: before it's on screen its text measures too small,
        -- and with three players the powers ran off the bottom of the screen)
        pcall(function()
            root:ForceLayoutPrepass()
            local ds = root:GetDesiredSize()
            if ds and ds.X > 100 and ds.Y > 100 then dw, dh = math.max(dw, ds.X), math.max(dh, ds.Y) end
        end)
        local k = math.min(1.0, aw * 0.94 / dw, ah * 0.94 / dh)
        if k < 0.999 then
            pcall(function() root:SetRenderTransformPivot({ X = 0.5, Y = 0.5 }) end)
            pcall(function() root:SetRenderScale({ X = k, Y = k }) end)
            if not state.wheelScaleLogged then state.wheelScaleLogged = true; wlog(string.format("Wheel scaled to %.0f%% to fit a %dx%d screen part (menu %dx%d)", k * 100, aw, ah, dw, dh)) end
        end
    end)
    local okA = pcall(function() w:AddToPlayerScreen(150) end)
    if not okA then return nil end
    return { widget = w, cards = cards, cells = cells, bName = bName, bCost = bCost, bDesc = bDesc, gunCard = gunCard }
end

local function refreshOverlay(p, pawn)
    local o = p.overlay
    if not o then return end
    local list, cur = weaponsOf(pawn)
    for wi, e in ipairs(WEAPONS) do
        local c = o.cards[wi]
        local w = findWeapon(list, e)
        local isCur = w and valid(cur) and OK.keyOf(w) == OK.keyOf(cur)
        local picked = p.pending == wi
        setColor(c.label, not w and COL.grey or (picked and COL.yellow or (isCur and COL.cyan or COL.white)))
        if c.icon then
            local tint = picked and COL.yellow or (isCur and COL.cyan or { R = 0.85, G = 0.9, B = 0.95, A = 0.85 })
            pcall(function() c.icon:SetColorAndOpacity(tint) end)
            local sc = picked and 1.15 or 1.0
            pcall(function() c.icon:SetRenderScale({ X = sc, Y = sc }) end)
        end
        setText(c.ammo, w and ammoText(w) or "not found")
    end
    local sel = p.sel or 1
    for pi, cell in ipairs(o.cells) do
        local on = pi == sel
        pcall(function() cell.border:SetBrushColor(on and COL.cellOn or COL.cell) end)
        setColor(cell.text, on and COL.yellow or (POWERS[pi].ready and COL.white or COL.grey))
        if cell.icon then
            local a = POWERS[pi].ready and 1.0 or 0.4
            pcall(function() cell.icon:SetColorAndOpacity({ R = a, G = a, B = a, A = on and 1.0 or (POWERS[pi].ready and 0.9 or 0.55) }) end)
            local sc = on and 1.12 or 1.0
            pcall(function() cell.icon:SetRenderScale({ X = sc, Y = sc }) end)
        end
    end
    local pw = POWERS[sel]
    setText(o.bName, pw.name)
    setText(o.bCost, "Concentration: " .. pw.cost .. ((pw.beta and CFG.SHOW_BETA == true) and "     |     BETA" or (pw.ready and "" or "     |     coming soon")))
    setText(o.bDesc, pw.desc)
end

local function closeOverlay(p)
    if p.overlay and valid(p.overlay.widget) then pcall(function() p.overlay.widget:RemoveFromParent() end) end
    p.overlay = nil
end

------------------------------------------------------------------------------------------
-- The power panel above the weapon icon (bottom right of each player's screen)
------------------------------------------------------------------------------------------
-- The concentration meter in the 2005 game's style: a row of glowing pills in a frame,
-- cyan filling into yellow at the top end.
local PILLS = 24
local function buildPanel(i, pc)
    local w, tree = newHost(pc)
    if not w then return nil end
    local v = U("VerticalBox", tree, nm("PanelV"))
    local top = U("HorizontalBox", tree, nm("PanelTop"))
    local ltChip = border(tree, COL.cyan, 0)
    pcall(function() ltChip:SetPadding({ Left = 6, Top = 0, Right = 6, Bottom = 0 }) end)
    local lt = textBlock(tree, "LT", 13, { R = 0.0, G = 0.1, B = 0.12, A = 1 })
    pcall(function() ltChip:SetContent(lt) end)
    local name = textBlock(tree, "Lock-on", 14, COL.yellow)
    pcall(function() local sl = top:AddChildToHorizontalBox(ltChip); sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 0, Top = 0, Right = 8, Bottom = 0 }) end)
    local picon = U("Image", tree, nm("PanelIcon"))
    pcall(function() local sl = top:AddChildToHorizontalBox(sized(tree, picon, 30, 30)); sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 0, Top = 0, Right = 6, Bottom = 0 }) end)
    pcall(function() picon:SetVisibility(2) end)
    pcall(function() local sl = top:AddChildToHorizontalBox(name); sl:SetVerticalAlignment(2) end)
    -- frame: a light violet-blue rim around a dark glass strip, like the old HUD
    -- slanted like the 2005 bar: a pale lavender rim round a dark navy strip
    -- the outline is four thin strips (a filled rim showed through a see-through inside)
    local rim = border(tree, { R = 0, G = 0, B = 0, A = 0 }, 0)
    local glass = border(tree, { R = 0.04, G = 0.05, B = 0.16, A = 0.88 }, 0)
    pcall(function() glass:SetPadding({ Left = 16, Top = 5, Right = 14, Bottom = 5 }) end)
    pcall(function() rim:SetRenderShear({ X = -CFG.WHEEL_BAR_SLANT, Y = 0 }) end)
    local strips = {}
    local function strip(wd, ht)
        local im = U("Image", tree, nm("MStrip"))
        strips[#strips + 1] = im
        return sized(tree, im, wd, ht)
    end
    local frameV = U("VerticalBox", tree, nm("MFrameV"))
    local frameH = U("HorizontalBox", tree, nm("MFrameH"))
    pcall(function() local sl = frameV:AddChildToVerticalBox(strip(nil, 2)); sl:SetHorizontalAlignment(0) end)
    pcall(function() local sl = frameV:AddChildToVerticalBox(frameH); sl:SetHorizontalAlignment(0) end)
    pcall(function() local sl = frameV:AddChildToVerticalBox(strip(nil, 2)); sl:SetHorizontalAlignment(0) end)
    pcall(function() local sl = frameH:AddChildToHorizontalBox(strip(2, nil)); sl:SetVerticalAlignment(0) end)
    pcall(function() local sl = frameH:AddChildToHorizontalBox(glass); sl:SetVerticalAlignment(0) end)
    pcall(function() local sl = frameH:AddChildToHorizontalBox(strip(2, nil)); sl:SetVerticalAlignment(0) end)
    local row = U("HorizontalBox", tree, nm("Pills"))
    local pills = {}
    for k = 1, PILLS do
        local pb = border(tree, COL.cyan, 0)
        pills[k] = pb
        pcall(function()
            local sl = row:AddChildToHorizontalBox(sized(tree, pb, 6, 15))
            sl:SetPadding({ Left = 2, Top = 0, Right = 2, Bottom = 0 })
        end)
    end
    pcall(function() row:SetRenderShear({ X = CFG.WHEEL_BAR_SLANT, Y = 0 }) end)   -- pills stay upright
    pcall(function() glass:SetContent(row) end)
    pcall(function() rim:SetContent(frameV) end)
    local function addV(child, pad)
        local ok, sl = pcall(function() return v:AddChildToVerticalBox(child) end)
        if ok and sl then
            pcall(function() sl:SetHorizontalAlignment(3) end)
            if pad then pcall(function() sl:SetPadding({ Left = 0, Top = pad, Right = 0, Bottom = 0 }) end) end
        end
    end
    addV(top); addV(rim, 3)
    pcall(function() tree.RootWidget = v end)
    pcall(function() w:SetVisibility(4) end)
    if not pcall(function() w:AddToPlayerScreen(5) end) then return nil end
    pcall(function() w:SetAlignmentInViewport({ X = 1, Y = 1 }) end)
    return { widget = w, lt = ltChip, name = name, icon = picon, pills = pills, lastFill = -1, glass = glass, rim = rim, strips = strips }
end
-- Like the 2005 bar: yellow pills = concentration you have; a spent pill flashes white and
-- fades away (from the right); a refilled pill comes in pale and warms to yellow.
local PILL_FULL = { R = 1.0, G = 0.86, B = 0.12, A = 1 }
local PILL_CYAN = { R = 0.40, G = 1.0, B = 1.0, A = 1 }       -- default look: the HUD's pale cyan (170,255,255)
local PALE_CYAN = { R = 0.9, G = 1.0, B = 1.0, A = 1 }
local SPEND_TIME, FRESH_TIME = 0.55, 0.8
local function mix(a, b, t)
    return { R = a.R + (b.R - a.R) * t, G = a.G + (b.G - a.G) * t, B = a.B + (b.B - a.B) * t, A = a.A + (b.A - a.A) * t }
end
local WHITE, GONE, PALE = { R = 1, G = 1, B = 1, A = 1 }, { R = 1, G = 1, B = 1, A = 0 }, { R = 1, G = 1, B = 0.85, A = 1 }
local function setMeter(panel, pct)
    local fill = math.floor(math.max(0, math.min(1, pct)) * PILLS + 0.5)
    local now = os.clock()
    panel.burnAt = panel.burnAt or {}
    panel.freshAt = panel.freshAt or {}
    panel.shown = panel.shown or {}
    local last = panel.lastFill
    if last and last >= 0 then
        for k = fill + 1, last do panel.burnAt[k] = now end
        for k = last + 1, fill do panel.freshAt[k] = now end
    end
    panel.lastFill = fill
    -- the default look uses the game HUD's own colours only: its cyan rim, see-through inside
    -- (no navy glass); "Classic yellow" keeps the 2005-style dark strip
    local style = state.meterStyle or "Cyan & white"
    if panel.styleShown ~= style then
        panel.styleShown = style
        local classicS = style == "Classic yellow"
        -- (from the game's radar: rim 102,251,255; inside a see-through dark teal)
        pcall(function() panel.glass:SetBrushColor(classicS and { R = 0.04, G = 0.05, B = 0.16, A = 0.88 } or { R = 0, G = 0, B = 0, A = 0 }) end)
        local edge = classicS and { R = 0.36, G = 0.92, B = 1.0, A = 0.95 } or { R = 0.133, G = 0.965, B = 1.0, A = 1 }
        for _, im in ipairs(panel.strips or {}) do pcall(function() im:SetColorAndOpacity(edge) end) end
    end
    for k, pb in ipairs(panel.pills) do
        local col, key
        local classic = state.meterStyle == "Classic yellow"
        local full = classic and PILL_FULL or PILL_CYAN
        local pale = classic and PALE or PALE_CYAN
        if k <= fill then
            panel.burnAt[k] = nil
            local t = panel.freshAt[k] and (now - panel.freshAt[k]) / FRESH_TIME or 1
            if t < 1 then col, key = mix(pale, full, t), "f" .. math.floor(t * 10) else col, key = full, classic and "full" or "fullc" end
        else
            local t = panel.burnAt[k] and (now - panel.burnAt[k]) / SPEND_TIME or 1
            if t < 1 then col, key = mix(WHITE, GONE, t), "b" .. math.floor(t * 10) else col, key = GONE, "gone" end
        end
        if panel.shown[k] ~= key then
            panel.shown[k] = key
            pcall(function() pb:SetBrushColor(col) end)
        end
    end
end

-- Concentration: the game's own meter (it's kept by the Holobob ability). While Holobob is
-- on, the panel shows the game's value; otherwise it shows the mod's own pool for the new
-- powers, which works with the same numbers (full = the game's maximum).
local function concentration(pawn, p)
    local mental = subObj(pawn, "m_pMentalAbilityComponent")
    if mental then
        local holo = nil
        for _, ab in ipairs(state.p2Abilities and state.p2Abilities(mental) or {}) do
            if valid(ab) and OK.nameOf(ab):find("Holobob") then holo = ab break end
        end
        if not holo and not p.holoMissLogged then p.holoMissLogged = true; wlog("Holobob ability not found for the meter") end
        if holo then
            local okP, pct = pcall(function() return holo:GetCurrentConcentrationPercent(false) end)
            if okP and type(pct) == "number" then
                if pct > 1.5 then pct = pct / 100 end      -- in case it comes as 0..100
                if not p.concLogged then p.concLogged = true; wlog("concentration from the game: %.2f", pct) end
                if pct > 0.001 and pct < 0.999 then return math.min(pct, p.pool or 1.0) end
            end
        end
    end
    return p.pool or 1.0
end

local function placePanel(i, p)
    local wbl = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
    local okS, size = pcall(function() return wbl:GetViewportSize(OK.getWorld()) end)
    local okD, dpi = pcall(function() return wbl:GetViewportScale(OK.getWorld()) end)
    if not (okS and size and size.X and size.X > 0) then return end
    local scale = (okD and type(dpi) == "number" and dpi > 0) and dpi or 1
    local areaW, areaH = areaOf(i, size)
    -- just above the big weapon icon in the bottom-right corner
    local x = areaW - CFG.WHEEL_PANEL_RIGHT * scale
    local y = areaH - CFG.WHEEL_PANEL_BOTTOM * scale
    pcall(function() p.panel.widget:SetPositionInViewport({ X = x, Y = y }, true) end)
    pcall(function()
        local w = p.panel.widget
        local rs = w.RenderTransform and w.RenderTransform.Scale
        if rs and type(rs.X) == "number" and math.abs(rs.X - 1) > 0.01 then
            if not p.panelScaleLogged then p.panelScaleLogged = true; wlog("Meter: something scaled it to %.2f; put back", rs.X) end
            w:SetRenderScale({ X = 1, Y = 1 })
        end
        local ok2, dsz = pcall(function() return w:GetDesiredSize() end)
        if ok2 and dsz and type(dsz.X) == "number" then
            p.panelW0 = p.panelW0 or dsz.X
            if dsz.X > p.panelW0 * 1.4 and not p.panelGrowLogged then p.panelGrowLogged = true; wlog("Meter: its size grew from %.0f to %.0f wide", p.panelW0, dsz.X) end
        end
    end)
end

------------------------------------------------------------------------------------------
-- The game's own wheel underneath: kept open (so the face buttons are free) but hidden,
-- and the slow motion it brings is undone.
------------------------------------------------------------------------------------------
local SPEEDS = { ["Normal"] = 1.0, ["Slow motion 25%"] = 0.25, ["Half speed"] = 0.5, ["Fast 150%"] = 1.5, ["Double speed"] = 2.0 }
local function wantedSpeed() return SPEEDS[state.trSpeed or "Normal"] or 1.0 end

-- The game's own wheel is never used on foot: if it opens anyway it's closed at once (the
-- old split-screen way), and the button that opens it is taken away while the mod's wheel
-- is on. While LB is held, the game's other button actions (jump, dash, fire, PK...) are
-- swapped for a harmless one, so A / B / X / Y only pick weapons; the sticks still move.
local function closeGameWheel(pawn)
    local sel = subObj(pawn, "m_pWeaponAndAbilitySelection")
    local menu = sel and subObj(sel, "m_pMenu")
    if menu then
        local okV, inVp = pcall(function() return menu:IsInViewport() end)
        local okS, vis = pcall(function() return menu:IsVisible() end)
        if okV and inVp and okS and vis then
            pcall(function() sel:OnSelectionMenuClosed(menu) end)
            pcall(function() menu:RemoveFromParent() end)
            return true
        end
    end
    return false
end

-- Closing the game's wheel after it opened still showed it for a frame or two, every time.
-- Now it's made see-through before it can show: its widget is kept fully transparent (and
-- pushed off screen) while you're on foot and the mod's wheel is on, and the moment the
-- game opens it (its HUD event, on the game thread) it's hidden again before it draws.
-- The tick still closes it straight after so its slow motion and buttons don't stay.
local function setGameMenuHidden(menu, hide)
    if not valid(menu) then return end
    local a = hide and 0 or 1
    pcall(function() menu:SetColorAndOpacity({ R = 1, G = 1, B = 1, A = a }) end)
    pcall(function() menu:SetRenderOpacity(a) end)
    pcall(function() menu:SetRenderTranslation({ X = hide and -30000 or 0, Y = 0 }) end)
end
local function hideGameMenuOf(pawn)
    local sel = subObj(pawn, "m_pWeaponAndAbilitySelection")
    local menu = sel and subObj(sel, "m_pMenu")
    local want = CFG.MIND_WHEEL and CFG.HIDE_GAME_WHEEL == true and onFoot(pawn) or false
    if menu and (want or (state.gameMenuHidden and state.gameMenuHidden[OK.keyOf(menu)])) then
        local k = OK.keyOf(menu)
        state.gameMenuHidden = state.gameMenuHidden or {}
        -- set again each time it's in the viewport (the game may reset it when it opens)
        local okV, inVp = pcall(function() return menu:IsInViewport() end)
        if state.gameMenuHidden[k] ~= want or (want and okV and inVp) then
            setGameMenuHidden(menu, want)
            state.gameMenuHidden[k] = want
        end
    end
    return menu
end
state.hideGameMenuOf = hideGameMenuOf
OK.onWorldChange(function() state.gameMenuHidden = {} end)
if not state.gameMenuHook then
    state.gameMenuHook = true
    local okH = pcall(function()
        RegisterHook("/Game/Blueprints/UI/HUD/BPW_HUD_Base.BPW_HUD_Base_C:Event_OnSelectionMenuStateChanged", function(Context)
            if not (CFG.MIND_WHEEL and CFG.HIDE_GAME_WHEEL == true) then return end
            pcall(function()
                local hud = Context:get()
                local pawn = hud:GetOwningPlayerPawn()
                if valid(pawn) and onFoot(pawn) then
                    local sel = subObj(pawn, "m_pWeaponAndAbilitySelection")
                    local menu = sel and subObj(sel, "m_pMenu")
                    if menu then setGameMenuHidden(menu, true) end
                end
            end)
        end)
    end)
    wlog("Game wheel: hidden the moment it opens (%s)", okH and "hooked" or "hook not available, closing it instead")
end

-- while the LB menu is open the player can't be seen (the game's own "invisible" state)
local function wheelProtect(pawn, on)
    local inv = OK.stat(pawn, "m_pIsInvisibleStat")
    if inv then
        pcall(function() inv:SetValue(on, true, true, false) end)
        pcall(function() inv:SetValue(on) end)
        pcall(function() inv.m_bValue = on end)
    end
    local ai = subObj(pawn, "m_pAITargetComponent")
    if ai then if on then pcall(function() ai:Deactivate() end) else pcall(function() ai:Activate(true) end) end end
end
local loggedDilation = false
local function keepFullSpeed()
    local st = OK.getStatics()
    local okG, d = pcall(function() return st:GetGlobalTimeDilation(OK.getWorld()) end)
    local want = wantedSpeed()
    if okG and type(d) == "number" and math.abs(d - want) > 0.01 then
        if not loggedDilation then loggedDilation = true; wlog("the game slowed time to %.2f for its wheel; set back to %.2f", d, want) end
        pcall(function() st:SetGlobalTimeDilation(OK.getWorld(), want) end)
    end
end


------------------------------------------------------------------------------------------
-- Mind powers (BETA): cast with LT when chosen on the wheel. Concentration: 6 dots in the
-- meter (each dot = 4 pills); one dot comes back every 6 seconds.
------------------------------------------------------------------------------------------
local DOT = 1 / 6
local npcCache, npcAt = {}, -10
local function npcList()
    if os.clock() - npcAt < 0.5 then return npcCache end
    npcAt = os.clock()
    local list, pk = {}, {}
    for _, pc in ipairs(controllers()) do local pw = getPawn(pc); if valid(pw) then pk[OK.keyOf(pw)] = true end end
    pcall(function()
        local out = {}
        OK.getStatics():GetAllActorsOfClass(OK.getWorld(), StaticFindObject("/Script/Engine.Character"), out)
        for _, v in ipairs(state.unwrapActors(out)) do
            -- (never a saucer: a parked one got zapped to pieces by the drone)
            -- (nor the explosive barrels and crates: they're characters too, and powers picked them)
            local nm = OK.nameOf(v)   -- ("<invalid>" when it's gone)
            if nm ~= "<invalid>" and not pk[OK.keyOf(v)] and not nm:find("UFO", 1, true) and not nm:find("BP_Item_", 1, true)
               and not nm:find("Explosive", 1, true) and not nm:find("DESTROYED_", 1, true) then list[#list + 1] = v end
        end
    end)
    npcCache = list
    return list
end
-- people in front of a player: within range, inside a cone (cosine of its half-angle)
local function cone(pc, pawn, range, cosMin)
    local res = {}
    local okL, me = pcall(function() return pawn:K2_GetActorLocation() end)
    local okR, rot = pcall(function() return pc.PlayerCameraManager:GetCameraRotation() end)
    if not (okL and okR and me and rot) then return res end
    local yaw = math.rad(rot.Yaw)
    local fx, fy = math.cos(yaw), math.sin(yaw)
    for _, n in ipairs(npcList()) do
        if valid(n) then
            local okN, l = pcall(function() return n:K2_GetActorLocation() end)
            if okN and l then
                local dx, dy, dz = l.X - me.X, l.Y - me.Y, l.Z - me.Z
                local d = math.sqrt(dx * dx + dy * dy)
                -- (the dead check last: it's the slow one)
                if d < range and math.abs(dz) < 400 and d > 1 and (dx * fx + dy * fy) / d >= cosMin
                   and not (state.deadChar and state.deadChar(n)) then
                    res[#res + 1] = { n = n, fx = dx / d, fy = dy / d, d = d }
                end
            end
        end
    end
    return res, fx, fy
end

local timers = {}   -- things to put back later: { at, fn }
local function after(sec, fn) timers[#timers + 1] = { at = os.clock() + sec, fn = fn } end
OK.onWorldChange(function() timers = {}; npcCache = {} end)

local frozen = {}   -- key -> { n, untilT }
local floating = {} -- key -> true
local function spend(p, dots)
    if (p.pool or 1) + 1e-6 < dots * DOT then return false end
    p.pool = (p.pool or 1) - dots * DOT
    return true
end

-- Visible power: the game's own Zap-O-Matic lightning, from Crypto to each person hit
local arcClass = nil
local liveArcs = {}   -- { actor, untilT, target, fromPawn }
local function getArcClass(pawn)
    if arcClass then return arcClass end
    -- (in the saucer there's no Zap-O-Matic in hand to take its lightning from: the game's own
    -- Zap-O-Matic lightning by name)
    if (valid(pawn) and (OK.nameOf(pawn) or ""):find("UFO", 1, true)) or CFG.ARC_CLASS_BY_NAME == true then
        pcall(function()
            local p = "/Game/Blueprints/Weapon/Crypto/BP_Zapomatic_BeamEffectActor.BP_Zapomatic_BeamEffectActor_C"
            local c = StaticFindObject(p)
            if not valid(c) then pcall(function() LoadAsset(p) end); c = StaticFindObject(p) end
            if valid(c) then arcClass = c end
        end)
        if arcClass then return arcClass end
    end
    pcall(function()
        local eq = subObj(pawn, "m_pEquipmentManagerComponent")
        for _, w in ipairs(OK.arrayToList(eq.m_aWeaponList)) do
            local nm = valid(w) and OK.nameOf(w):lower() or ""
            if nm:find("zap") then
                -- the gun's own lightning actor (its beam), under whichever name this build uses
                for _, f in ipairs({ "m_pBeam", "m_pBeamActor", "Beam" }) do
                    local okB, b = pcall(function() return w[f] end)
                    if okB and valid(b) then
                        local okF, fx = pcall(function() return b.BeamEffect end)
                        if okF and valid(fx) then
                            arcClass = fx:GetClass()
                            pcall(function() state.arcBlackboard = fx.m_pBlackboard end)
                        elseif not arcClass then arcClass = b:GetClass() end
                    end
                    if arcClass then break end
                end
                if not arcClass then
                    pcall(function() w:GetClass():ForEachProperty(function(pp)
                        if arcClass then return end
                        local n = pp:GetFName():ToString()
                        if n:lower():find("beam") then
                            local okV, v = pcall(function() return w[n] end)
                            if okV and valid(v) and OK.nameOf(v):lower():find("beam") then
                                local okF, fx = pcall(function() return v.BeamEffect end)
                                arcClass = (okF and valid(fx)) and fx:GetClass() or v:GetClass()
                            end
                        end
                    end) end)
                end
                if not state.arcClassLogged then state.arcClassLogged = true; wlog("Zap beam: %s (from %s)", arcClass and OK.shortName(arcClass) or "not found", OK.shortName(w)) end
            end
        end
    end)
    return arcClass
end
local MAX_ARCS = 28
-- arcTo(from, target, seconds [, opts]): lightning from an actor (or opts.fromFn() point) to an
-- actor (or opts.toFn() point; an invisible anchor carries the end of the beam)
local function arcTo(from, target, seconds, opts)
    -- no Zap-O-Matic lightning from the mod's powers at all (the powers still do their damage)
    opts = opts or {}
    if not CFG.POWER_ARCS and not opts.force then return nil end
    if #liveArcs >= MAX_ARCS then return nil end
    local cls = getArcClass(from)
    if not cls then
        for _, pc in ipairs(controllers()) do
            local pw = getPawn(pc)
            if valid(pw) then cls = getArcClass(pw) end
            if cls then break end
        end
    end
    if not cls then return nil end
    opts = opts or {}
    local start = opts.fromFn and opts.fromFn() or nil
    if not start then
        local okL, l = pcall(function() return from:K2_GetActorLocation() end)
        if not (okL and l) then return nil end
        start = { X = l.X, Y = l.Y, Z = l.Z + 40 }
    end
    local ok, a = pcall(function() return OK.getWorld():SpawnActor(cls, start, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
    if not (ok and valid(a)) then return nil end
    pcall(function() a.audio_weaponloop:Stop() end)
    -- the game normally switches the beam on through its effect system (as the co-op zap does)
    if state.arcBlackboard then pcall(function() a:SetBlackboard(state.arcBlackboard) end) end
    pcall(function() a:TriggerEffect() end)
    pcall(function() a:SetActorHiddenInGame(false) end)
    for _, part in ipairs({ "Lightning_Beam", "Lightning_Beam_2" }) do
        pcall(function() a[part]:SetHiddenInGame(false, true) end)
        pcall(function() a[part]:SetVisibility(true, true) end)
    end
    for _, part in ipairs({ "PFX_Zap-o-Matic_permanent_01", "PFX_hit_loop_01" }) do pcall(function() a[part]:Activate(true) end) end
    if valid(target) then pcall(function() a:SetTargetActor(target) end) end
    pcall(function() a:StartBeam() end)
    liveArcs[#liveArcs + 1] = { actor = a, untilT = os.clock() + seconds, target = target, fromPawn = from,
                                fromFn = opts.fromFn, toFn = opts.toFn }
    return a
end
local function updateArcs()
    local now = os.clock()
    for k = #liveArcs, 1, -1 do
        local e = liveArcs[k]
        local dead = now >= e.untilT or not valid(e.actor)
            or (not e.toFn and not valid(e.target)) or (not e.fromFn and not valid(e.fromPawn))
        local from, to = nil, nil
        if not dead then
            if e.fromFn then from = e.fromFn() else
                local okF, f = pcall(function() return e.fromPawn:K2_GetActorLocation() end)
                if okF and f then from = { X = f.X, Y = f.Y, Z = f.Z + 40 } end
            end
            if e.toFn then to = e.toFn() else
                local okT, t = pcall(function() return state.targetPoint and state.targetPoint(e.target) or e.target:K2_GetActorLocation() end)
                if okT then to = t end
            end
            dead = not (from and to)
        end
        if dead then
            if valid(e.actor) then pcall(function() e.actor:StopBeam() end); pcall(function() e.actor:K2_DestroyActor() end) end
            table.remove(liveArcs, k)
        else
            pcall(function()
                local dx, dy, dz = to.X - from.X, to.Y - from.Y, to.Z - from.Z
                e.actor:K2_SetActorLocation(from, false, {}, false)
                e.actor:K2_SetActorRotation({ Pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy))), Yaw = math.deg(math.atan(dy, dx)), Roll = 0 }, false)
                e.actor:SetTargetLocation(to)
                if valid(e.target) then e.actor:SetTargetActor(e.target) end
                e.actor:UpdateBeam()
            end)
            if CFG.ARC_FORCE_UPDATE then
                pcall(function() e.actor:ForceBeamUpdate() end)
                pcall(function() e.actor:UpdateBeamFVX() end)
            end
        end
    end
end
OK.onWorldChange(function() liveArcs = {}; arcClass = nil end)
-- show where a power reaches: a short arc to a few of the people it hit
local function showHits(pawn, hit, seconds, maxArcs)
    if not CFG.POWER_ARCS then return end
    for k, e in ipairs(hit) do
        if k > (maxArcs or 5) then break end
        arcTo(pawn, e.n or e, seconds or 0.35)
    end
end

local function mentalClass(path)
    local c = StaticFindObject(path)
    if valid(c) then return c end
    local ok, l = pcall(function() return LoadAsset(path) end)
    if ok and valid(l) then return l end
    return nil
end

local mark, unmark   -- (set further down) labels over affected people
local coneWave   -- (set further down) a wave of glowing orbs showing where a cone power reaches
local CAST = {}
local psiClass, fireProjectile   -- (set further down) the psi mutants' borrowed attacks
-- Psychic Ragdoll: the game's own PK grab-and-let-go (that's what makes people go limp),
-- with a push away from Crypto
CAST.ragdoll = function(i, p, pc, pawn, pressed)
    if not pressed then return end
    if not spend(p, 1) then wlog("P%d: not enough concentration", i) return end
    local hit = cone(pc, pawn, 1100, 0.6)
    showHits(pawn, hit, 0.3)
    for _, e in ipairs(hit) do
        local n = e.n
        local okU = pcall(function() n:OnPKPickUp() end)
        after(0.05, function()
            if not valid(n) then return end
            local okD = pcall(function() n:OnPKDrop() end)
            pcall(function() n.Mesh:AddImpulse({ X = e.fx * 900, Y = e.fy * 900, Z = 450 }, FName("None"), true) end)
            pcall(function() n:LaunchCharacter({ X = e.fx * 900, Y = e.fy * 900, Z = 450 }, true, true) end)
            if not state.ragLogged then state.ragLogged = true; wlog("ragdoll by PK pick-up/drop: %s / %s", tostring(okU), tostring(okD)) end
        end)
    end
    wlog("P%d Psychic Ragdoll: %d", i, #hit)
end
CAST.zerog = function(i, p, pc, pawn, pressed)
    if not pressed then return end
    if not spend(p, 3) then wlog("P%d: not enough concentration", i) return end
    -- (now an Abducto-Beam where you aim: overkill_powers2.lua; the old cone if that's off)
    if CFG.ZEROG_BEAM ~= false and state.abductoBeam then
        local ok, r = pcall(state.abductoBeam, i, pc, pawn)
        if ok and r then return end
        if not ok then wlog("P%d Abducto-Beam failed: %s - the cone instead", i, tostring(r)) end
    end
    local hit = cone(pc, pawn, 1500, 0.45)
    showHits(pawn, hit, 0.4)
    -- (they drift slowly together toward the middle of the cone, and when it ends they all
    -- drop at once)
    local zc = nil
    pcall(function()
        local me = state.wheelLoc(pawn)
        local f = pc.PlayerCameraManager:GetActorForwardVector()
        local fl = math.max(0.001, math.sqrt(f.X * f.X + f.Y * f.Y))
        zc = { X = me.X + f.X / fl * 800, Y = me.Y + f.Y / fl * 800, Z = me.Z + 300 }
    end)
    for _, e in ipairs(hit) do
        local n = e.n
        local k = OK.keyOf(n)
        if not floating[k] then
            local cm = subObj(n, "CharacterMovement")
            local okG, g = pcall(function() return cm.GravityScale end)
            if cm and okG then
                floating[k] = true
                mark(n, "Zero-G Cone", 7)
                pcall(function() cm.GravityScale = 0.03 end)
                pcall(function() n:LaunchCharacter({ X = e.fx * 80, Y = e.fy * 80, Z = 380 }, false, true) end)
                if zc and CFG.ZEROG_DRIFT ~= false then
                    local t0z = os.clock()
                    local function drift()
                        if not valid(n) or os.clock() - t0z > 6.8 or (state.deadChar and state.deadChar(n)) then return end
                        local l = state.wheelLoc(n)
                        if l then
                            local dx, dy, dz = zc.X - l.X, zc.Y - l.Y, zc.Z - l.Z
                            local d = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
                            local sp = math.min(CFG.ZEROG_DRIFT_SPEED or 140, d)
                            pcall(function() cm.Velocity = { X = dx / d * sp, Y = dy / d * sp, Z = dz / d * sp * 0.5 } end)
                        end
                        after(0.1, drift)
                    end
                    after(0.5, drift)
                end
                after(7.0, function()
                    floating[k] = nil
                    if valid(cm) then pcall(function() cm.GravityScale = g end) end
                    -- (dropped, all at once)
                    if valid(n) and CFG.ZEROG_DROP ~= false then pcall(function() n:LaunchCharacter({ X = 0, Y = 0, Z = -(CFG.ZEROG_DROP_SPEED or 1400) }, true, true) end) end
                end)
            end
        end
    end
    wlog("P%d Zero-G Cone: %d floating", i, #hit)
end
-- Cryokinesis: hold LT. Lightning shows the cone; people slow down, then freeze: their AI
-- and guns stop, an outline marks them, and a frozen person shatters (dies) when hit.
local iceSaved = {}
local function setFrozen(n, on)
    pcall(function() n.CustomTimeDilation = on and 0.0 or 1.0 end)
    -- an ice look: icy see-through blue over the whole body while frozen, their own look after
    pcall(function()
        local mesh = n.Mesh
        local k = OK.keyOf(n)
        if on and not iceSaved[k] then
            local holo = StaticFindObject(CFG.CLOAK_MATERIAL ~= "" and CFG.CLOAK_MATERIAL or "/Game/VFX/Materials/Meshes/M_Hologram_01.M_Hologram_01")
            if not valid(holo) then return end
            local saved = {}
            local okN, cnt = pcall(function() return mesh:GetNumMaterials() end)
            for slot = 0, (okN and cnt or 1) - 1 do
                local okM, m = pcall(function() return mesh:GetMaterial(slot) end)
                saved[slot] = okM and m or nil
                -- (the ice itself first, so they look frozen even if a coloured copy can't be made)
                pcall(function() mesh:SetMaterial(slot, holo) end)
                local okD, mid = pcall(function() return mesh:CreateDynamicMaterialInstance(slot, holo, FName("None")) end)
                if not (okD and valid(mid)) then okD, mid = pcall(function() return mesh:CreateDynamicMaterialInstance(slot, holo) end) end
                if okD and valid(mid) then
                    -- white with a pale icy blue: solid-looking frost, no hologram scan lines,
                    -- only a soft glow
                    local ice = CFG.ICE_COLOR or { R = 0.85, G = 0.95, B = 1.0, A = 1 }
                    for _, vn in ipairs(state.holoParamNames and state.holoParamNames().vec or {}) do
                        pcall(function() mid:SetVectorParameterValue(FName(vn), ice) end)
                    end
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_Opacity"), CFG.ICE_OPACITY or 1.0) end)
                    pcall(function() mid:SetScalarParameterValue(FName("HoloLine_Opacity"), 0.0) end)
                    pcall(function() mid:SetScalarParameterValue(FName("HoloLine_GapOpacity"), CFG.ICE_OPACITY or 1.0) end)
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_Emissive"), CFG.ICE_GLOW or 0.5) end)
                    pcall(function() mid:SetVectorParameterValue(FName("Holo_TintColor"), ice) end)
                    -- (glassy ice, not a hologram: full tint, a bright frosty rim, a little
                    -- refraction, no scan lines moving)
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_TintAmount"), 1.0) end)
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_BaseColorDesaturation"), 1.0) end)
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_Fresnel_Exponent"), CFG.ICE_RIM or 2.0) end)
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_BaseReflectFraction"), 0.35) end)
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_Refraction_Index"), 1.31) end)
                    pcall(function() mid:SetScalarParameterValue(FName("HoloLine_Speed"), 0.0) end)
                end
            end
            iceSaved[k] = { mesh = mesh, mats = saved, n = n }
            -- and the game's stun stars over them, so frozen is plain to see
            -- (off: the stars sat at their feet and weren't wanted; CFG.FROZEN_FX = a path brings
            -- an effect back)
            if state.playFx and CFG.FROZEN_FX then iceSaved[k].fx = state.playFx(CFG.FROZEN_FX or "/Game/VFX/PFX/Gameplay/MentalAbilities/Hypno/Distract/PFX_Loop_Stun.PFX_Loop_Stun", nil, 1.0, mesh) end
        elseif not on and iceSaved[k] then
            local e = iceSaved[k]
            iceSaved[k] = nil
            for slot, m in pairs(e.mats) do if valid(m) then pcall(function() e.mesh:SetMaterial(slot, m) end) end end
            if e.fx and valid(e.fx) then pcall(function() e.fx:DeactivateSystem() end); pcall(function() e.fx:K2_DestroyComponent(e.fx) end) end
        end
    end)
    pcall(function()
        local out = {}
        n:GetAttachedActors(out)
        for _, a in ipairs(out) do
            local v = a
            if type(a) == "userdata" and not valid(a) then pcall(function() v = a:get() end) end
            if valid(v) then pcall(function() v.CustomTimeDilation = on and 0.0 or 1.0 end) end
        end
    end)
    pcall(function()
        local ctl = n:GetController()
        local brain = ctl.BrainComponent
        if on then brain:StopLogic("Frozen") else brain:RestartLogic() end
    end)
    pcall(function()
        n.Mesh:SetRenderCustomDepth(on)
        if on then n.Mesh:SetCustomDepthStencilValue(CFG.FROZEN_OUTLINE) end
    end)
end
-- (a frozen person who dies is thawed: they stayed stood there, frozen in time, looking normal)
OK.addTickJob("frozenDead", 0.25, function()
    for _, e in pairs(iceSaved) do
        if e.n and valid(e.n) and state.deadChar and state.deadChar(e.n) then pcall(setFrozen, e.n, false) end
    end
end)
CAST.cryo = function(i, p, pc, pawn, pressed, held, dt)
    if not held then return end
    if not spend(p, dt * (CFG.CRYO_COST or 0.4)) then return end   -- 0.4 of a dot per second while held
    p.cryoTick = (p.cryoTick or 0) + dt
    if p.cryoTick < 0.2 then return end
    local step = p.cryoTick
    p.cryoTick = 0
    p.cryoAcc = p.cryoAcc or {}
    local hit = cone(pc, pawn, 1000, 0.75)
    showHits(pawn, hit, 0.25, 4)
    for _, e in ipairs(hit) do
        local k = OK.keyOf(e.n)
        if not frozen[k] then
            local acc = (p.cryoAcc[k] or 0) + step
            p.cryoAcc[k] = acc
            local dil = math.max(0.0, 1.0 - acc / 1.6)
            pcall(function() e.n.CustomTimeDilation = math.max(dil, 0.05) end)
            if dil <= 0 then
                setFrozen(e.n, true)
                mark(e.n, "Cryokinesis", CFG.CRYO_SECONDS or 99999)
                wlog("P%d Cryokinesis froze %s", i, OK.nameOf(e.n))
                local realHp = OK.healthRatio(e.n)
                pcall(function() OK.setRatio(OK.stat(e.n, "m_pHealthStat"), CFG.CRYO_SLIDE ~= false and (CFG.CRYO_SLIDE_HP or 0.3) or 0.02) end)
                -- frozen for good: a death sentence, until a hit shatters them (CRYO_SECONDS to thaw)
                frozen[k] = { n = e.n, untilT = CFG.CRYO_SECONDS and (os.clock() + CFG.CRYO_SECONDS) or math.huge, hp = OK.healthRatio(e.n) or 0.02, realHp = realHp, by = pawn }
            end
        end
    end
    -- cars in the cone: they ice over, skid to a stop and stall for a while
    if CFG.CRYO_CARS ~= false then
        p.cryoCar = p.cryoCar or {}
        local me = state.wheelLoc(pawn)
        local f = nil
        pcall(function() f = pc.PlayerCameraManager:GetActorForwardVector() end)
        if me and f then
            local fl = math.max(0.001, math.sqrt(f.X * f.X + f.Y * f.Y))
            for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
                local vl = valid(v) and state.wheelLoc(v)
                if vl then
                    local dx, dy = vl.X - me.X, vl.Y - me.Y
                    local d = math.sqrt(dx * dx + dy * dy)
                    local k = OK.keyOf(v)
                    if d < 1300 and d > 1 and (dx * f.X + dy * f.Y) / (d * fl) > 0.7 and not (state.cryoCars and state.cryoCars[k]) then
                        p.cryoCar[k] = (p.cryoCar[k] or 0) + step
                        if p.cryoCar[k] >= (CFG.CRYO_CAR_TIME or 1.2) and state.cryoCarFreeze then pcall(state.cryoCarFreeze, v, pawn) end
                    end
                end
            end
        end
    end
end
-- The game's own effects, by path (from the effect banks Keaton found in FModel)
local GAME_FX = {
    mutantWave   = "/Game/VFX/PFX/Gameplay/PSY_Mutan/PFX_MutanWave.PFX_MutanWave",
    mutantCharge = "/Game/VFX/PFX/Gameplay/PSY_Mutan/PFX_MutanChanelingTarget_Anticipation.PFX_MutanChanelingTarget_Anticipation",
    cowBlast     = "/Game/VFX/PFX/Gameplay/Misc/Cows/PFX_CowExplosion.PFX_CowExplosion",
    loveHearts   = "/Game/VFX/PFX/Gameplay/MentalAbilities/Hypno/Follow/PFX_Loop_Follow.PFX_Loop_Follow",
    psiShield    = "/Game/VFX/Blueprints/PSY/BP_PSY_Shield.BP_PSY_Shield_C",
    boomSound    = "/Game/Audio/Cues/Weapon/NPC/s_weap_explosion_cue.s_weap_explosion_cue",
    pulseSound   = "/Game/Audio/Cues/Weapon/NPC/s_weap_mutant_pulse_cue.s_weap_mutant_pulse_cue",
    loveMusic    = "/Game/Audio/Waves/Music/m_mm04_poolparty_loop.m_mm04_poolparty_loop",
}
state.GAME_FX = GAME_FX
local function gameAsset(path)
    local a = StaticFindObject(path)
    if not valid(a) then pcall(function() LoadAsset(path:gsub("_C$", "")) end); a = StaticFindObject(path) end
    if not valid(a) then pcall(function() LoadAsset(path) end); a = StaticFindObject(path) end
    return valid(a) and a or nil
end
-- play a particle effect once at a spot (or attached to a component when attachTo is given)
local function playFx(key, at, scale, attachTo)
    local tpl = (type(key) == "userdata") and key or gameAsset(GAME_FX[key] or key)
    if type(key) == "userdata" then key = "template" end
    if not tpl then
        if not state["fxMiss" .. key] then state["fxMiss" .. key] = true; wlog("Effect %s: not found", key) end
        return nil
    end
    local gs = OK.getStatics()
    local sc = { X = scale or 1, Y = scale or 1, Z = scale or 1 }
    local rot = { Pitch = 0, Yaw = 0, Roll = 0 }
    local ok, c = false, nil
    -- this engine's calls: SpawnEmitterAtLocation takes 7 values, SpawnEmitterAttached 9
    -- (the other counts are tried after, for other builds)
    local zero = { X = 0, Y = 0, Z = 0 }
    if attachTo then
        for _, call in ipairs({
            function() return gs:SpawnEmitterAttached(tpl, attachTo, FName("None"), zero, rot, sc, 0, true, 0) end,
            function() return gs:SpawnEmitterAttached(tpl, attachTo, FName("None"), zero, rot, sc, 0, true, 0, true) end,
            function() return gs:SpawnEmitterAttached(tpl, attachTo, FName("None"), zero, rot, sc, 0, true) end,
        }) do
            ok, c = pcall(call)
            if ok and valid(c) then break end
        end
    else
        for _, call in ipairs({
            function() return gs:SpawnEmitterAtLocation(OK.getWorld(), tpl, at, rot, sc, true, 0) end,
            function() return gs:SpawnEmitterAtLocation(OK.getWorld(), tpl, at, rot, sc, true, 0, true) end,
            function() return gs:SpawnEmitterAtLocation(OK.getWorld(), tpl, at, rot, sc, true) end,
        }) do
            ok, c = pcall(call)
            if ok and valid(c) then break end
        end
    end
    if not state["fxLog" .. key] then state["fxLog" .. key] = true; wlog("Effect %s: %s", key, (ok and valid(c)) and "playing" or ("failed: " .. tostring(c))) end
    -- (THE BLUE ORBS: the charge-up ripple loops for ever, so every power that played it left
    -- a blue orb hanging in the air for good. Wherever it's played from, it's put out after a
    -- moment)
    if ok and valid(c) and CFG.RIPPLE_AUTO_OFF ~= false and (OK.nameOf(tpl) or ""):find("ripple_chargeUp", 1, true) then
        local cc = c
        OK.later(CFG.RIPPLE_SECONDS or 1.2, "rippleOff" .. tostring(OK.keyOf(cc)), function()
            pcall(function() cc:DeactivateSystem() end)
            OK.later(1.0, "rippleGone" .. tostring(OK.keyOf(cc)), function() pcall(function() cc:K2_DestroyComponent(cc) end) end)
        end)
    end
    return (ok and valid(c)) and c or nil
end
local function playSound(key, at, volume)
    local snd = gameAsset(GAME_FX[key] or key)
    if not snd then return nil end
    local gs = OK.getStatics()
    if at then
        local ok, c = pcall(function() return gs:SpawnSoundAtLocation(OK.getWorld(), snd, at, { Pitch = 0, Yaw = 0, Roll = 0 }, volume or 1, 1, 0, nil, nil, true) end)
        if ok and valid(c) then return c end
        pcall(function() gs:PlaySoundAtLocation(OK.getWorld(), snd, at, { Pitch = 0, Yaw = 0, Roll = 0 }, volume or 1, 1, 0, nil, nil, nil) end)
        return nil
    end
    local ok, c = pcall(function() return gs:SpawnSound2D(OK.getWorld(), snd, volume or 1, 1, 0, nil, false, true) end)
    if not (ok and valid(c)) then ok, c = pcall(function() return gs:SpawnSound2D(OK.getWorld(), snd, volume or 1) end) end
    return (ok and valid(c)) and c or nil
end
state.playFx, state.playSound = playFx, playSound
-- Human guns' reload sounds (the game plays them from the soldiers' reload animations, which
-- Crypto doesn't have): the soldiers' own reload sounds, played at Crypto. A shotgun loads
-- shell by shell; the rest open, load and close.
;(function()
    local CUE = "/Game/Audio/Cues/Character/NPC/s_char_npc_reload_%s_cue.s_char_npc_reload_%s_cue"
    for _, k in ipairs({ "pistol", "rifle", "singlebullet", "open", "close" }) do
        if state.bankAdd then state.bankAdd(string.format(CUE, k, k)) end
    end
    state.gunReloadSound = function(gunName, pawn, reloadTime)
        if CFG.GUN_RELOAD_SOUND == false or not valid(pawn) then return end
        local n = (gunName or ""):lower()
        if n:find("psi") or n:find("boss") or n:find("atomizer") or n:find("shockomator") or n:find("mutant") then return end
        local kind = (n:find("pistol") or n:find("revolver")) and "pistol"
            or ((n:find("shotgun") or n:find("double")) and "singlebullet") or "rifle"
        local function at() local l = nil; pcall(function() l = pawn:K2_GetActorLocation() end); return l end
        local function play(k) local l = at(); if l then playSound(string.format(CUE, k, k), l, CFG.GUN_RELOAD_VOLUME or 1) end end
        local t = math.max(0.4, reloadTime or 1)
        if kind == "singlebullet" then
            play("open")
            for s = 1, 3 do OK.later(t * s / 4, "reloadShell", function() play("singlebullet") end) end
        else
            play("open")
            OK.later(t * 0.4, "reloadMid", function() play(kind) end)
            OK.later(t * 0.85, "reloadClose", function() play("close") end)
        end
        if not state.reloadSoundLogged then state.reloadSoundLogged = true; wlog("Human guns: reload sounds (%s) for %s", kind, gunName or "?") end
    end
    -- (the soldiers' own reload / shooting animations on Crypto were tried: the game refuses
    -- every one of them on Crypto's skeleton, so that test is gone)
end)()

-- Free Love: the game's own "distract" hypnosis on everyone in front of you; enough
-- dancers clear the wanted level (more needed the higher it is)
local DISTRACT = "/Game/Blueprints/MentalAbilities/BP_MentalAbility_Hypnotize_Distract.BP_MentalAbility_Hypnotize_Distract_C"
local function loveBurst(i, p, pc, pawn, hit)
    local cls = mentalClass(DISTRACT)
    local mental = subObj(pawn, "m_pMentalAbilityComponent")
    local n = 0
    for _, e in ipairs(hit) do
        local ok = cls and mental and pcall(function() mental:ActivateAbilityEffectOnTarget(cls, e.n) end)
        if ok then
            n = n + 1
            mark(e.n, "Free Love", 10)
            local mesh = subObj(e.n, "Mesh")
            local hearts = mesh and (CFG.FREE_LOVE_HEARTS_SPLIT or not valid(state.p2)) and playFx("loveHearts", nil, 1.0, mesh)
            -- (up over their head: on the body's own spot they sat at their feet)
            if hearts then pcall(function() hearts:K2_SetRelativeLocation({ X = 0, Y = 0, Z = CFG.FREE_LOVE_HEARTS_UP or 185 }, false, {}, true) end) end
            if hearts then after(10, function() if valid(hearts) then pcall(function() hearts:DeactivateSystem() end); pcall(function() hearts:K2_DestroyComponent(hearts) end) end end) end
            state.dancers = state.dancers or {}
            state.dancers[OK.keyOf(e.n)] = os.clock()
            -- (their dance, learned once for the drone's dancing woman)
            if not state.holoDance then
                local dn = e.n
                after(2.0, function()
                    if state.holoDance or not valid(dn) then return end
                    pcall(function()
                        local m = dn.Mesh:GetAnimInstance():GetCurrentActiveMontage()
                        if valid(m) then
                            state.holoDance = m
                            local f = io.open("ue4ss/Mods/OverkillCoop/holo_dance.txt", "w")
                            if f then f:write(OK.nameOf(m):match("%S+$") or "", "\n"); f:close() end
                            wlog("Drone hologram: a dance learned from Free Love (%s)", OK.shortName(m) or "?")
                        end
                    end)
                end)
            end
        end
    end
    -- the pool party song while people dance (starts once, stops 12 s after the last Free Love)
    if n > 0 and CFG.FREE_LOVE_MUSIC ~= false then
        if not (state.loveMusic and valid(state.loveMusic)) then
            state.loveMusic = playSound("loveMusic", nil, CFG.FREE_LOVE_MUSIC_VOLUME or 0.8)
            if state.loveMusic then wlog("Free Love: pool party music on") end
        end
        state.loveMusicUntil = os.clock() + 12
        if not state.loveMusicJob then
            state.loveMusicJob = true
            state.wheelAddJob("loveMusic", function()
                if os.clock() < (state.loveMusicUntil or 0) and state.loveMusic and valid(state.loveMusic) then return true end
                return false
            end, function()
                state.loveMusicJob = nil
                if state.loveMusic and valid(state.loveMusic) then pcall(function() state.loveMusic:FadeOut(1.5, 0, 0) end); pcall(function() state.loveMusic:Stop() end) end
                state.loveMusic = nil
            end)
        end
    end
    -- dancers in the last 30 seconds count towards clearing the wanted level
    local count, now = 0, os.clock()
    for k, t in pairs(state.dancers or {}) do if now - t < 30 then count = count + 1 else state.dancers[k] = nil end end
    -- 5 or more dancing: it catches on. For 30 s everyone around starts dancing too
    -- (the party spread is new and a 2-player game crashed during Free Love: 1 player only for now)
    if (CFG.FREE_LOVE_PARTY_SPLIT or not valid(state.p2)) and count >= (CFG.FREE_LOVE_SPREAD_AT or 5) and (state.lovePartyUntil or 0) < os.clock() and cls and mental then
        state.lovePartyUntil = os.clock() + (CFG.FREE_LOVE_SPREAD_SECONDS or 30)
        state.loveMusicUntil = state.lovePartyUntil
        wlog("P%d Free Love: it's a party! everyone near joins in for %d s", i, CFG.FREE_LOVE_SPREAD_SECONDS or 30)
        local nextAt = 0
        state.wheelAddJob("loveParty", function()
            if os.clock() > state.lovePartyUntil or not valid(pawn) or not state.wLocOf then return false end
            if os.clock() < nextAt then return true end
            nextAt = os.clock() + 2.0
            local me = state.wLocOf(pawn)
            if not me then return true end
            local done = 0
            for _, n2 in ipairs(npcList()) do
                if done >= 25 then break end
                local l = valid(n2) and state.wLocOf(n2)
                local k2 = l and OK.keyOf(n2)
                if l and state.wDist(l, me) < (CFG.FREE_LOVE_SPREAD_RANGE or 3500) and not (state.deadChar and state.deadChar(n2))
                    and (state.dancers[k2] or 0) < os.clock() - 9 then
                    if pcall(function() mental:ActivateAbilityEffectOnTarget(cls, n2) end) then
                        state.dancers[k2] = os.clock()
                        done = done + 1
                    end
                end
            end
            return true
        end)
    end
    local level = 0
    local mgr = nil
    pcall(function() mgr = FindFirstOf("GameStateBase"):GetAlertSystemManager() end)
    pcall(function() level = mgr:GetCurrentResponseLevelIndex() end)
    local needed = (level or 0) * CFG.FREE_LOVE_PER_LEVEL
    if level and level > 0 and count >= needed then
        pcall(function() mgr:SetResponseLevelIndex(0, true) end)
        state.dancers = {}
        wlog("P%d Free Love: %d dancing, wanted level cleared", i, count)
    else
        wlog("P%d Free Love: %d dancing now (%d of %d to clear wanted level %d)%s", i, n, count, needed, level or 0,
            cls and "" or " - the dance ability wasn't found")
    end
end
-- Shared helpers for the bigger powers ------------------------------------------------------
-- (for code above this point: locOf through the shared table)
state.wheelLoc = function(a) local ok, l = pcall(function() return a:K2_GetActorLocation() end); return ok and l or nil end
local function locOf(a)
    local ok, l = pcall(function() return a:K2_GetActorLocation() end)
    if ok and l then return { X = l.X, Y = l.Y, Z = l.Z } end
    return nil
end
local function isNPC(a) return valid(a) and OK.nameOf(a):find("NPC") ~= nil end
local function kill(n, pawn)
    if state.cantHurt and state.cantHurt(n) then return end
    if state.bossGuard and state.bossGuard(n, 100000, pawn) then return end
    if state.gameDamage then pcall(state.gameDamage, n, 100000, pawn) return end
    pcall(function() OK.getStatics():ApplyDamage(n, 100000, pawn:GetController(), pawn, StaticFindObject("/Script/Engine.DamageType")) end)
end
local function hurt(n, amount, pawn)
    if state.cantHurt and state.cantHurt(n) then return end
    if state.bossGuard and state.bossGuard(n, amount, pawn) then return end
    local before = (amount < 10000) and OK.healthRatio(n) or nil
    if state.gameDamage then pcall(state.gameDamage, n, amount, pawn) end
    -- when the game's damage didn't take (most powers' hits did nothing to people), take it
    -- off their health directly: about 120 damage = a whole person
    if type(before) == "number" and amount > 1 then
        local after = OK.healthRatio(n)
        if type(after) == "number" and after >= before - 0.001 then
            local left = before - math.min(0.9, amount / (CFG.HURT_FULL_HEALTH or 120))
            if left > 0.02 then pcall(function() OK.setRatio(OK.stat(n, "m_pHealthStat"), left) end)
            elseif state.gameDamage then pcall(state.gameDamage, n, 99999, pawn) end
        end
    end
end
-- damage that always shows: take a share of their health; the last share kills through the game
local function sliceHurt(n, frac, pawn)
    if state.cantHurt and state.cantHurt(n) then return end
    if state.bossGuard and state.bossGuard(n, frac * (CFG.HURT_FULL_HEALTH or 120), pawn) then return end
    local hp = OK.healthRatio(n)
    if type(hp) == "number" and hp - frac > 0.02 then
        pcall(function() OK.setRatio(OK.stat(n, "m_pHealthStat"), hp - frac) end)
        hurt(n, 1, pawn)   -- so they react and know who did it
    else
        hurt(n, 99999, pawn)
    end
end

-- the trick that makes people go limp: the game's own PK grab and instant let-go
local limpAt = {}
local function goLimp(n)
    local k = OK.keyOf(n)
    if limpAt[k] and os.clock() - limpAt[k] < 2.5 then return end
    limpAt[k] = os.clock()
    pcall(function() n:OnPKPickUp() end)
    after(0.05, function() if valid(n) then pcall(function() n:OnPKDrop() end) end end)
end
local isLimp
isLimp = function(n)
    local ok, sim = pcall(function() return n.Mesh:IsSimulatingPhysics(FName("None")) end)
    if ok and sim then return true end
    ok, sim = pcall(function() return n.Mesh:IsSimulatingPhysics() end)
    return ok and sim or false
end
state.wIsLimp = isLimp
-- throw a person or a car with a speed (cm/s); people go limp so they really fly
local function fling(a, v, car)
    if car then
        pcall(function()
            local root = a:K2_GetRootComponent()
            root:SetSimulatePhysics(true)
            -- (traffic cars drive with gravity off: shoved without it they floated away)
            pcall(function() root:SetEnableGravity(true) end)
            pcall(function() root:SetLinearDamping(0.05) end)
            root:SetPhysicsLinearVelocity(v, false, FName("None"))
        end)
        return
    end
    if isLimp(a) then
        pcall(function() a.Mesh:SetAllPhysicsLinearVelocity(v, false) end)
    else
        goLimp(a)
        pcall(function() a:LaunchCharacter(v, true, true) end)
    end
end
local carCache, carAt = {}, -10
local function carList()
    if os.clock() - carAt > 1.0 then
        carAt = os.clock()
        carCache = {}
        pcall(function() for _, v in ipairs(FindAllOf("BFGBasicVehicle") or {}) do if valid(v) then carCache[#carCache + 1] = v end end end)
        return carCache
    end
    -- (build 363: the list is up to a second old, and a car blown up in that second was still
    -- in it - the 362 crash was a helicopter job asking such a car where it was. Every caller
    -- now gets only the ones still there)
    local live = {}
    for _, v in ipairs(carCache) do if valid(v) then live[#live + 1] = v end end
    return live
end
-- Everything the bigger powers keep running: each job is a function(dt) that returns true to
-- keep going. Cleanups run when a job ends or the map changes.
local fx = { jobs = {}, fires = {} }
local function addJob(name, fn, cleanup) fx.jobs[#fx.jobs + 1] = { name = name, fn = fn, cleanup = cleanup } end
state.wheelAddJob = addJob
OK.onWorldChange(function() fx = { jobs = {}, fires = {} }; limpAt = {}; carCache = {}; state.cloakDecoys = {} end)

-- the engine's plain sphere, used for the black hole, the bowling ball, the sentry drone and
-- the invisible "anchors" that carry the end of a lightning arc
local SPHERE = "/Engine/BasicShapes/Sphere.Sphere"
local SHAPE_MAT = "/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"
-- in a cutscene: the controller is in cinematic mode, or its view was handed to a cinematic
-- camera (not the mod's own free camera or Puppet camera)
state.inCutscene = function(pc)
    if not valid(pc) then return false end
    local cine = false
    pcall(function() if pc.bCinematicMode == true then cine = true end end)
    if not cine then
        pcall(function()
            local vt = pc:GetViewTarget()
            local nm = valid(vt) and OK.nameOf(vt) or ""
            if nm:find("CineCamera", 1, true) or nm:find("LevelSequence", 1, true) or nm:find("Sequence", 1, true) then cine = true end
        end)
    end
    -- (and any of the game's cutscene sequences playing, looked up twice a second: the music
    -- uses the same test; some cutscenes keep the normal camera and HUD flags, and the meter
    -- showed in one)
    if not cine and CFG.CUTSCENE_BY_SEQUENCE ~= false then
        local now = os.clock()
        if now >= (state.seqCheckAt or 0) then
            state.seqCheckAt = now + 0.5
            local playing = false
            for _, sp in ipairs(FindAllOf("LevelSequencePlayer") or {}) do
                local okP, on = pcall(function() return sp:IsPlaying() end)
                if okP and on then playing = true break end
            end
            state.seqPlaying = playing
        end
        if state.seqPlaying then cine = true end
    end
    if cine and (state.freecamOn or (state.puppetBusy and state.puppetBusy(1))) then cine = false end
    return cine
end
-- (loaded in the main menu: nothing is loaded from disk inside a map)
if state.bankAdd then
    state.bankAdd(SPHERE)
    state.bankAdd("/Game/VFX/Materials/Meshes/M_Hologram_01.M_Hologram_01")
    state.bankAdd("/Game/VFX/Meshes/Misc/SM_ShockWave.SM_ShockWave")
    state.bankAdd("/Game/VFX/Meshes/Crypto_ForceField_01/SM_Saucer_ForceField_01.SM_Saucer_ForceField_01")
    state.bankAdd("/Game/VFX/PFX/Gameplay/Jetpack/PFX_Dash_ShockWave_LVL1.PFX_Dash_ShockWave_LVL1")
    state.bankAdd("/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtract_ripple_chargeUp.PFX_BrainExtract_ripple_chargeUp")
    state.bankAdd("/Game/VFX/PFX/Gameplay/MentalAbilities/Holobob/PFX_HolobobSwirl_start.PFX_HolobobSwirl_start")
    state.bankAdd("/Game/VFX/PFX/Gameplay/MentalAbilities/Holobob/PFX_HolobobSwirl_end.PFX_HolobobSwirl_end")
end
local function spawnMeshActor(at, mesh)
    local ok, a = pcall(function()
        return OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), at, { Pitch = 0, Yaw = 0, Roll = 0 })
    end)
    if not (ok and valid(a)) then return nil end
    pcall(function()
        local smc = a.StaticMeshComponent
        smc:SetMobility(2)
        if mesh then smc:SetStaticMesh(mesh) end
        smc:SetCollisionEnabled(0)
    end)
    return a
end
local function sphereMesh()
    local m = StaticFindObject(SPHERE)
    if not valid(m) then pcall(function() m = LoadAsset(SPHERE) end) end
    return valid(m) and m or nil
end
-- the hologram material's real parameter names (read once from the material itself: its
-- colour is a single vector parameter whose name was only guessed before, so spheres stayed
-- the material's own colour)
state.holoParamNames = (function()
local holoNames = nil
return function()
    if holoNames then return holoNames end
    holoNames = { vec = {}, scal = {}, tex = {} }
    local base = "/Game/VFX/Materials/Meshes/M_Hologram_01.M_Hologram_01:MaterialExpression"
    local function nameOfExpr(path)
        local e = StaticFindObject(path)
        if not valid(e) then return nil end
        local okN, nmv = pcall(function() return e.ParameterName:ToString() end)
        return okN and nmv and nmv ~= "" and nmv ~= "None" and nmv or nil
    end
    for k = 0, 3 do local v = nameOfExpr(base .. "VectorParameter_" .. k); if v then holoNames.vec[#holoNames.vec + 1] = v end end
    for k = 0, 20 do local v = nameOfExpr(base .. "ScalarParameter_" .. k); if v then holoNames.scal[#holoNames.scal + 1] = v end end
    for k = 0, 3 do local v = nameOfExpr(base .. "TextureSampleParameter2D_" .. k); if v then holoNames.tex[#holoNames.tex + 1] = v end end
    wlog("Hologram look: colour %s | numbers %s | pictures %s", table.concat(holoNames.vec, ", "), table.concat(holoNames.scal, ", "), table.concat(holoNames.tex, ", "))
    return holoNames
end
end)()
local function spawnSphere(at, scale, color, show)
    local mesh = sphereMesh()
    if not mesh then return nil end
    local a = spawnMeshActor(at, mesh)
    if not a then return nil end
    pcall(function() a:SetActorScale3D({ X = scale, Y = scale, Z = scale }) end)
    pcall(function() a.StaticMeshComponent:SetCollisionEnabled(0) end)
    -- the plain shapes only ever showed up black or grey: kept for the powers' workings but
    -- not drawn, unless SHOW_SPHERES is switched on
    -- (show: a sphere meant to be seen, the deflector's dome and the kinetic ball, with the
    -- hologram look below)
    if not CFG.SHOW_SPHERES and not show then pcall(function() a:SetActorHiddenInGame(true) end) end
    -- (an empty or missing CLOAK_MATERIAL means the game's hologram; before, a missing one
    -- looked up nothing and every sphere came out the plain grey shape)
    local holoPath = (type(CFG.CLOAK_MATERIAL) == "string" and CFG.CLOAK_MATERIAL ~= "") and CFG.CLOAK_MATERIAL or "/Game/VFX/Materials/Meshes/M_Hologram_01.M_Hologram_01"
    local holo = color and StaticFindObject(holoPath)
    if color and not valid(holo) then holo = StaticFindObject("/Game/VFX/Materials/Meshes/Instances/MI_Hologram_01_Chicken.MI_Hologram_01_Chicken") end
    if color and not valid(holo) then
        if not state.holoMissLogged then state.holoMissLogged = true; wlog("Spheres: the hologram material %s isn't loaded: spheres stay hidden", holoPath) end
        -- (never the plain grey shape: hidden instead)
        if not CFG.SHOW_SPHERES then pcall(function() a:SetActorHiddenInGame(true) end) end
        return a
    end
    if color and valid(holo) and CFG.GLOW_SPHERES ~= false then
        -- (the dynamic copy failed silently before, leaving the checkered default: the
        -- hologram itself goes on first, so the sphere is never the grey checker)
        pcall(function() a.StaticMeshComponent:SetMaterial(0, holo) end)
        pcall(function()
            local mid = nil
            pcall(function() mid = a.StaticMeshComponent:CreateDynamicMaterialInstance(0, holo, FName("None")) end)
            if not valid(mid) then pcall(function() mid = a.StaticMeshComponent:CreateDynamicMaterialInstance(0, holo) end) end
            if not valid(mid) then
                pcall(function() mid = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary"):CreateDynamicMaterialInstance(OK.getWorld(), holo, FName("None")) end)
                if valid(mid) then pcall(function() a.StaticMeshComponent:SetMaterial(0, mid) end) end
            end
            if not valid(mid) then
                if not state.midMissLogged then state.midMissLogged = true; wlog("Spheres: no colour copy of the hologram could be made (plain hologram)") end
                return
            end
            -- (a colour can carry its own see-through amount and glow: op, glow)
            local op, gl = color.op or CFG.SPHERE_OPACITY or 0.55, color.glow or CFG.SPHERE_GLOW or 15
            local glowC = (color.R + color.G + color.B < 0.1) and { R = 0.5, G = 0.1, B = 1.0, A = 1 } or { R = color.R, G = color.G, B = color.B, A = color.A or 1 }   -- "black" = deep purple
            pcall(function() mid:SetScalarParameterValue(FName("Hologram_Opacity"), op) end)
            pcall(function() mid:SetScalarParameterValue(FName("HoloLine_Opacity"), color.lines or 1.0) end)
            pcall(function() mid:SetScalarParameterValue(FName("HoloLine_GapOpacity"), op) end)
            pcall(function() mid:SetScalarParameterValue(FName("Hologram_Emissive"), gl) end)
            pcall(function() mid:SetVectorParameterValue(FName("Holo_TintColor"), glowC) end)
            pcall(function() mid:SetVectorParameterValue(FName("Holo_BaseColor"), glowC) end)
            for _, vn in ipairs(state.holoParamNames().vec) do pcall(function() mid:SetVectorParameterValue(FName(vn), glowC) end) end
            local plain = StaticFindObject("/Engine/EngineResources/WhiteSquareTexture.WhiteSquareTexture")
            if valid(plain) then pcall(function() mid:SetTextureParameterValue(FName("Holo_BaseColor"), plain) end) end
        end)
    elseif color then
        pcall(function()
            local smc = a.StaticMeshComponent
            local parent = StaticFindObject(SHAPE_MAT)
            if not valid(parent) then pcall(function() parent = LoadAsset(SHAPE_MAT) end) end
            if not valid(parent) then parent = smc:GetMaterial(0) end
            local mid = smc:CreateDynamicMaterialInstance(0, parent)
            mid:SetVectorParameterValue(FName("Color"), color)
        end)
    end
    return a
end
-- (the hologram look fades out with distance - "invisible radius" / "fully_visible radius":
-- the Kinetic ball vanished far down the road while it was still rolling and hitting.
-- Pushed far out for the spheres that must stay seen. Only when it fades going away: if
-- it's the near fade (invisible close up), it's left alone)
state.holoFar = function(a)
    if not valid(a) then return end
    local mid = nil
    pcall(function() mid = a.StaticMeshComponent:GetMaterial(0) end)
    if not valid(mid) then return end
    local inv, full = nil, nil
    pcall(function() inv = mid:K2_GetScalarParameterValue(FName("invisible radius")) end)
    pcall(function() full = mid:K2_GetScalarParameterValue(FName("fully_visible radius")) end)
    if not state.holoFarLogged then state.holoFarLogged = true; wlog("Hologram look: invisible radius %s, fully visible radius %s", tostring(inv), tostring(full)) end
    if type(inv) == "number" and type(full) == "number" and inv > full then
        local k = CFG.HOLO_FAR_MULT or 50
        pcall(function() mid:SetScalarParameterValue(FName("fully_visible radius"), full * k) end)
        pcall(function() mid:SetScalarParameterValue(FName("invisible radius"), inv * k) end)
    end
end
-- a shown sphere's see-through amount (0 clear .. 1 solid), on its hologram material
state.sphereOpacity = function(a, op)
    if not valid(a) then return end
    local mid = nil
    pcall(function() mid = a.StaticMeshComponent:GetMaterial(0) end)
    if not valid(mid) then return end
    pcall(function() mid:SetScalarParameterValue(FName("Hologram_Opacity"), op) end)
    pcall(function() mid:SetScalarParameterValue(FName("HoloLine_GapOpacity"), op) end)
    pcall(function() mid:SetScalarParameterValue(FName("HoloLine_Opacity"), math.min(1, op + 0.3)) end)
end
local function scaleTo(a, s) if valid(a) then pcall(function() a:SetActorScale3D({ X = s, Y = s, Z = s }) end) end end
local function moveTo(a, l) if valid(a) and l then pcall(function() a:K2_SetActorLocation(l, false, {}, true) end) end end
local function destroy(a) if valid(a) then pcall(function() a:K2_DestroyActor() end) end end
local function anchor(at) return spawnMeshActor(at, nil) end
local PURPLE = { R = 0.55, G = 0.1, B = 1.0, A = 1 }
local CYANC = { R = 0.1, G = 0.9, B = 1.0, A = 1 }
local BLACK = { R = 0.0, G = 0.0, B = 0.0, A = 1 }

local function dist(a, b)
    local dx, dy, dz = a.X - b.X, a.Y - b.Y, a.Z - b.Z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end
state.wLocOf, state.wDist = locOf, dist   -- for the powers written above these helpers
local function camDir(pc)
    local okR, rot = pcall(function() return pc.PlayerCameraManager:GetCameraRotation() end)
    if not okR then return 1, 0 end
    return math.cos(math.rad(rot.Yaw)), math.sin(math.rad(rot.Yaw))
end
-- a fan of glowing orbs flying out from Crypto: where a cone power reaches
coneWave = function(pc, pawn, range, cosMin, color)
    local me = locOf(pawn)
    if not me then return end
    local fx0, fy0 = camDir(pc)
    local half = math.acos(math.max(-1, math.min(1, cosMin)))
    local base = math.atan(fy0, fx0)
    local orbs = {}
    for k = 1, CFG.WAVE_ORBS do
        local ang = base - half + (k - 1) / math.max(1, CFG.WAVE_ORBS - 1) * 2 * half
        local o = spawnSphere({ X = me.X, Y = me.Y, Z = me.Z + 20 }, 0.22, color)
        if o then orbs[#orbs + 1] = { a = o, dx = math.cos(ang), dy = math.sin(ang) } end
    end
    local t0 = os.clock()
    addJob("wave", function()
        local f = (os.clock() - t0) / CFG.WAVE_SECONDS
        if f >= 1 then return false end
        for _, o in ipairs(orbs) do
            moveTo(o.a, { X = me.X + o.dx * range * f, Y = me.Y + o.dy * range * f, Z = me.Z + 20 + math.sin(f * 3.14) * 60 })
            scaleTo(o.a, 0.22 + f * 0.25)
        end
        return true
    end, function() for _, o in ipairs(orbs) do destroy(o.a) end end)
end

-- the person nearest the middle of the screen, in front of you
local function aimedNPC(pc, pawn, range)
    -- (the powers' reach, all of them at once: they had to be close to work - trainer row)
    local hit = cone(pc, pawn, (range or 1600) * (CFG.POWER_RANGE_MULT or 2.0), 0.94)
    if #hit == 0 then return nil end
    local fx0, fy0 = camDir(pc)
    table.sort(hit, function(a, b) return a.fx * fx0 + a.fy * fy0 > b.fx * fx0 + b.fy * fy0 end)
    return hit[1].n
end
local function nearestNPC(at, range, skip)
    local best, bd = nil, range
    for _, n in ipairs(npcList()) do
        if valid(n) and not (skip and skip[OK.keyOf(n)]) and not (state.deadChar and state.deadChar(n)) then
            local l = locOf(n)
            if l then
                local d = dist(l, at)
                if d < bd then best, bd = n, d end
            end
        end
    end
    return best, bd
end
local ENEMY_WORDS = { "Enemy", "Police", "Soldier", "Military", "Agent", "Majestic", "Army", "Cop", "Guard" }
local function isEnemy(n)
    local nmn = OK.nameOf(n)
    for _, w in ipairs(ENEMY_WORDS) do if nmn:find(w) then return true end end
    return false
end
local function playerKeys()
    local t = {}
    for _, pc in ipairs(controllers()) do local pw = getPawn(pc); if valid(pw) then t[OK.keyOf(pw)] = true end end
    return t
end
-- make someone actually run off (the AI's own move order left them running on the spot):
-- push them along the ground away from a point, facing where they run
-- an animation may only play on a body with the same skeleton (a male animation on a female
-- body crashed the game)
local function animFits(n, anim)
    local ok, same = pcall(function()
        local sk1 = n.Mesh.SkeletalMesh.Skeleton
        local sk2 = anim:GetSkeleton()
        if not (valid(sk1) and valid(sk2)) then return false end
        return OK.keyOf(sk1) == OK.keyOf(sk2)
    end)
    if not ok then
        ok, same = pcall(function() return OK.keyOf(n.Mesh.SkeletalMesh.Skeleton) == OK.keyOf(anim.Skeleton) end)
    end
    return ok and same or false
end
state.wAnimFits = animFits
-- A MAN'S MOVE ON A WOMAN: her body can't play a man's animation (played straight on her, it
-- crashed the game), so a hidden man's body stands inside her and plays it, and her body
-- copies his pose bone by bone (by bone names, the way the game's own extra body parts follow
-- the main body). Let go after. CFG.BORROW_MOVES = false: women keep their own moves only.
do
local maleBody = nil
local function findMaleBody(anim)
    if valid(maleBody) then return maleBody end
    local okL, list = pcall(function() return npcList() end)
    for _, m in ipairs(okL and list or {}) do
        if valid(m) and OK.nameOf(m:GetClass()):find("Male", 1, true) and not OK.nameOf(m:GetClass()):find("Female", 1, true) and animFits(m, anim) then
            pcall(function() maleBody = m.Mesh.SkeletalMesh end)
            if valid(maleBody) then return maleBody end
        end
    end
    return nil
end
local borrowing = {}
local function borrowAnim(n, anim, secs, loop)
    if not (valid(n) and valid(anim)) then return false end
    if animFits(n, anim) then
        pcall(function() n.Mesh:PlayAnimation(anim, loop == true) end)
        after(secs, function() if valid(n) and not isLimp(n) and not (state.deadChar and state.deadChar(n)) then pcall(function() n.Mesh:SetAnimationMode(0) end) end end)
        return true
    end
    if CFG.BORROW_MOVES == false then return false end
    local key = OK.keyOf(n)
    local b = borrowing[key]
    local body = findMaleBody(anim)
    if not valid(body) then
        if not state.borrowMissLogged then state.borrowMissLogged = true; wlog("Borrowed moves: no man's body nearby to borrow from") end
        return false
    end
    if not (b and valid(b.a)) then
        local at = locOf(n)
        local okS, a = pcall(function() return OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.SkeletalMeshActor"), at, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
        if not (okS and valid(a)) then return false end
        local sk = a.SkeletalMeshComponent
        pcall(function() sk:SetMobility(2) end)
        pcall(function() sk:SetSkeletalMesh(body, true) end)
        pcall(function() sk:SetCollisionEnabled(0) end)
        pcall(function() sk.VisibilityBasedAnimTickOption = 0 end)   -- (posed even unseen)
        pcall(function() sk:SetRenderInMainPass(false) end)
        pcall(function() sk:SetCastShadow(false) end)
        pcall(function() a:K2_AttachToComponent(n.Mesh, FName("None"), 2, 2, 2, false) end)
        b = { a = a, sk = sk }
        borrowing[key] = b
    end
    b.untilT = os.clock() + secs
    pcall(function() b.sk:PlayAnimation(anim, loop == true) end)
    local okM = pcall(function() n.Mesh:SetMasterPoseComponent(b.sk, true) end)
    if not okM then okM = pcall(function() n.Mesh:SetLeaderPoseComponent(b.sk, true) end) end
    if not state.borrowLogged then state.borrowLogged = true; wlog("Borrowed moves: %s plays %s from a man's body (%s)", OK.shortName(n:GetClass()) or "?", OK.shortName(anim) or "?", okM and "her body follows" or "couldn't follow") end
    after(secs + 0.05, function()
        local e = borrowing[key]
        if not e or os.clock() < (e.untilT or 0) - 0.02 then return end
        borrowing[key] = nil
        if valid(n) then
            if not pcall(function() n.Mesh:SetMasterPoseComponent(nil, true) end) then pcall(function() n.Mesh:SetLeaderPoseComponent(nil, true) end) end
        end
        after(0.1, function() if valid(e.a) then pcall(function() e.a:K2_DestroyActor() end) end end)
    end)
    return okM
end
state.borrowAnim = borrowAnim
OK.onWorldChange(function() borrowing = {}; maleBody = nil end)
end
local function runAway(n, from, seconds)
    if state.guards and state.guards[OK.keyOf(n)] then return end
    local t0 = os.clock()
    addJob("runAway", function()
        if not valid(n) or os.clock() - t0 > seconds or (state.deadChar and state.deadChar(n)) then return false end
        if state.wIsLimp and state.wIsLimp(n) then return false end
        -- (someone sitting in a car: moving them dragged the car along and into the road)
        -- (in a car: left alone, moving them dragged the car. Sat on a bench or in a scripted
        -- spot: taken off it so they can run)
        local par = nil
        pcall(function() par = n:GetAttachParentActor() end)
        if valid(par) then
            local pn = OK.nameOf(par)
            if pn:find("Vehicle", 1, true) or pn:find("Car", 1, true) or pn:find("Truck", 1, true) then return false end
            pcall(function() n:K2_DetachFromActor(1, 1, 1) end)
            pcall(function() n.CharacterMovement:SetMovementMode(1, 0) end)
        end
        local l = locOf(n)
        if not (l and from) then return false end
        local dx, dy = l.X - from.X, l.Y - from.Y
        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
        local dir = { X = dx / d, Y = dy / d, Z = 0 }
        pcall(function() n:AddMovementInput(dir, 1.0, true) end)
        pcall(function() n:K2_SetActorRotation({ Pitch = 0, Yaw = math.deg(math.atan(dir.Y, dir.X)), Roll = 0 }, false) end)
        pcall(function()
            local cm = n.CharacterMovement
            local v = cm.Velocity
            if (v.X * v.X + v.Y * v.Y) < 200 * 200 then
                local sp = CFG.RUN_AWAY_SPEED or 550
                cm.Velocity = { X = dir.X * sp, Y = dir.Y * sp, Z = v.Z }
            end
        end)
        return true
    end)
end
state.runAway = runAway
local function makeCoward(n)
    if state.guards and state.guards[OK.keyOf(n)] then return false end
    local ok = pcall(function() n:ForceCoward() end)
    if not ok then ok = pcall(function() n:ForceCoward(true) end) end
    if not state.cowardLogged then state.cowardLogged = true; wlog("make someone flee (ForceCoward): %s", tostring(ok)) end
    return ok
end
local function setOutline(n, on)
    pcall(function()
        n.Mesh:SetRenderCustomDepth(on)
        if on then n.Mesh:SetCustomDepthStencilValue(CFG.FROZEN_OUTLINE) end
    end)
end
-- a blast: everything near goes flying outward; people close in die
local function blast(c, by, radius, skipKey)
    local skip = playerKeys()
    if skipKey then skip[skipKey] = true end
    local n = 0
    local function one(a, car)
        local l = locOf(a)
        if not l then return end
        local d = math.max(1, dist(l, c))
        if d > radius then return end
        local sp = 2600 * (1.2 - d / radius)
        local dx, dy, dz = l.X - c.X, l.Y - c.Y, l.Z - c.Z
        fling(a, { X = dx / d * sp, Y = dy / d * sp, Z = 900 }, car)
        if car then hurt(a, d < radius * 0.5 and 100000 or 200, by)
        elseif d < radius * 0.5 then kill(a, by) else hurt(a, 60, by) end
        n = n + 1
    end
    for _, a in ipairs(npcList()) do if valid(a) and not skip[OK.keyOf(a)] then one(a, false) end end
    for _, v in ipairs(carList()) do if valid(v) and not skip[OK.keyOf(v)] then one(v, true) end end
    return n
end
-- a ring of lightning: arcs from a centre to anchors spinning round it
local function lightningRing(centerFn, count, radiusFn, seconds, height, stopFn)
    local anchors = {}
    local c = centerFn()
    if not c then return end
    for k = 1, count do
        local a = anchor(c)
        if a then
            anchors[#anchors + 1] = a
            arcTo(nil, a, seconds, { fromFn = centerFn, attack = true })   -- the effect itself (shockwave, black hole)
        end
    end
    local t0 = os.clock()
    addJob("ring", function(dt)
        local now = os.clock() - t0
        local cc = centerFn()
        if not cc or now > seconds or (stopFn and stopFn()) then return false end
        local r = radiusFn(now / seconds)
        for k, a in ipairs(anchors) do
            local ang = (k / #anchors) * 2 * math.pi + now * 4
            moveTo(a, { X = cc.X + math.cos(ang) * r, Y = cc.Y + math.sin(ang) * r, Z = cc.Z + (height or 0) + math.sin(now * 6 + k) * 40 })
        end
        return true
    end, function() for _, a in ipairs(anchors) do destroy(a) end end)
end

------------------------------------------------------------------------------------------
-- Who's under a power: the power's icon floats over their head on both players' screens,
-- and a coloured lightning link runs from Crypto to them while it lasts.
------------------------------------------------------------------------------------------
local POWER_COLOR = {
    ["Riot Hysteria"] = { R = 1.0, G = 0.15, B = 0.1 },  ["Overload Mutation"] = { R = 0.3, G = 1.0, B = 0.2 },
    ["Kinetic Overload"] = { R = 1.0, G = 0.72, B = 0.08 }, ["Cryokinesis"] = { R = 0.3, G = 0.9, B = 1.0 },
    ["Pyrokinesis"] = { R = 1.0, G = 0.5, B = 0.05 },     ["Free Love"] = { R = 1.0, G = 0.4, B = 0.8 },
    ["Free Fear"] = { R = 1.0, G = 0.9, B = 0.1 },        ["Zero-G Cone"] = { R = 0.9, G = 0.9, B = 1.0 }, ["Abducto-Beam"] = { R = 0.6, G = 1.0, B = 0.7 },
    ["Psychic Tether"] = { R = 1.0, G = 0.75, B = 0.2 },  ["Body Snatch"] = { R = 0.2, G = 1.0, B = 0.6 },
    ["Smitten"] = { R = 1.0, G = 0.6, B = 0.85 },         ["Mind Flash"] = { R = 1.0, G = 1.0, B = 0.6 }, ["Psychic Shove"] = { R = 0.7, G = 0.6, B = 1.0 }, ["Puppet"] = { R = 1.0, G = 0.45, B = 0.9 },
    ["Super Baller Disc"] = { R = 1.0, G = 0.72, B = 0.08 }, ["Furon Sentry Probe"] = { R = 0.3, G = 0.9, B = 1.0 },
}
local function tintArc(a, c)
    if not (valid(a) and c) then return end
    local lc = { R = c.R, G = c.G, B = c.B, A = 1.0 }
    for _, part in ipairs({ "Lightning_Beam", "Lightning_Beam_2", "PFX_Zap-o-Matic_permanent_01", "PFX_hit_loop_01" }) do
        local comp = nil
        pcall(function() comp = a[part] end)
        if comp and valid(comp) then
            for _, pn in ipairs({ "Color", "BeamColor", "Colour", "Tint", "LightningColor", "ColorParam" }) do
                pcall(function() comp:SetColorParameter(FName(pn), lc) end)
                pcall(function() comp:SetVectorParameter(FName(pn), { X = c.R, Y = c.G, Z = c.B }) end)
            end
        end
    end
end
local function isPlayerPawn(a)
    for _, pc in ipairs(controllers()) do if valid(a) and OK.keyOf(getPawn(pc)) == OK.keyOf(a) then return true end end
    return false
end
-- Lightning from Crypto to whoever a power hit is off (it got confusing); the labels over
-- heads say who's affected. Lightning between two NPCs (Hysteria spreading) stays.
local function link(from, n, seconds, power)
    if not CFG.POWER_ARCS and isPlayerPawn(from) then return nil end
    local a = arcTo(from, n, seconds)
    tintArc(a, POWER_COLOR[power])
    return a
end
-- Labels over affected people: a word in the world (the engine's text actor), one per
-- player, each seen only by that player and turned to face their camera.
local MARK_TEXT = {
    ["Riot Hysteria"] = "BERSERK", ["Overload Mutation"] = "OVERLOAD", ["Kinetic Overload"] = "BOUNCY",
    ["Pyrokinesis"] = "BURNING", ["Free Fear"] = "SCARED", ["Free Love"] = "GROOVY", ["Cryokinesis"] = "FROZEN",
    ["Zero-G Cone"] = "FLOATING", ["Psychic Tether"] = "TETHERED", ["Psychic Ragdoll"] = "LIMP",
    ["Smitten"] = "SMITTEN", ["Mind Flash"] = "STUNNED", ["Psychic Shove"] = "SHOVED", ["Puppet"] = "PUPPET", ["Super Baller Disc"] = "DISLOCATED", ["Furon Sentry Probe"] = "MARKED",
}
local marks = {}       -- npc key -> { n, power, untilT, labels = { [slot] = textActor } }
-- the words as pictures (Mods/OverkillCoop/Words/<WORD>.png, drawn in the Dusk Demon font, or WordsGodzilla, in
-- the Destroy All Humans! logo's colours): when the trainer's font is "Dusk Demon (logo
-- style)", the words over people's heads are these instead of plain text
-- (all in one table: this file's main part is at its limit of named values)
local WORDS = { style = "Dusk Demon (logo style)", texs = {} }
WORDS.root = ((debug.getinfo(1, "S").source or ""):gsub("^@", ""):gsub("/", "\\"):match("^(.*\\)Scripts\\[^\\]*$") or "")
WORDS.dir = WORDS.root .. "Words\\"
-- (Dusk Demon: Words; Godzilla: WordsGodzilla - state.WORD_STYLES; each style its own sizes and pictures)
function WORDS.picture(word)
    local styles = state.WORD_STYLES or { [WORDS.style] = "" }
    local sfx = state.modFont and styles[state.modFont]
    if not sfx then return nil end
    local wordDir = WORDS.root .. "Words" .. sfx .. "\\"
    if WORDS.dirNow ~= wordDir then WORDS.dirNow, WORDS.size, WORDS.texs, WORDS.world = wordDir, nil, {}, nil end
    if not WORDS.size then
        WORDS.size = {}
        local f = io.open(wordDir .. "words.txt", "r")
        if f then
            for line in f:lines() do
                local w, x, y = line:match("^(%S+) (%d+) (%d+)")
                if w then WORDS.size[w] = { X = tonumber(x), Y = tonumber(y) } end
            end
            f:close()
        end
    end
    local sz = WORDS.size[word]
    if not sz then return nil end
    local wk = nil
    pcall(function() wk = tostring(OK.getWorld():GetAddress()) end)
    if wk ~= WORDS.world then WORDS.texs, WORDS.world = {}, wk end
    local t = WORDS.texs[word]
    if t == nil then
        t = false
        pcall(function()
            local x = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary"):ImportFileAsTexture2D(OK.getWorld(), wordDir .. word .. ".png")
            if valid(x) then t = x; if state.keepObj then pcall(state.keepObj, x) end end
        end)
        WORDS.texs[word] = t
        if not state.wordPicLogged then state.wordPicLogged = true; wlog("Word pictures: %s %s", word, t and "loaded" or "couldn't be loaded") end
    end
    if not t then return nil end
    local h = CFG.WORD_HEIGHT or 46
    return t, { X = math.floor(sz.X * h / sz.Y), Y = h }
end
local textClass = nil
-- (for the PK labels too: one word picture at a spot on one player's screen)
state.wordLabelAt = function(id, pc, word, loc)
    local pic, psize = WORDS.picture(word)
    if not (pic and state.texMarkerAt) then return false end
    WORDS.shownIds = WORDS.shownIds or {}
    if WORDS.shownIds[id] ~= word and state.texMarkerHide then pcall(state.texMarkerHide, id) end
    WORDS.shownIds[id] = word
    return state.texMarkerAt(id, pc, pic, loc, psize, nil) and true or false
end
state.wordLabelHide = function(id)
    if WORDS.shownIds then WORDS.shownIds[id] = nil end
    if state.texMarkerHide then pcall(state.texMarkerHide, id) end
end
local function destroyLabels(m)
    for _, a in pairs(m.labels or {}) do if valid(a) then pcall(function() a:K2_DestroyActor() end) end end
    m.labels = {}
    for id in pairs(m.words or {}) do if state.texMarkerHide then pcall(state.texMarkerHide, id) end end
    m.words = {}
end
OK.onWorldChange(function() marks = {}; textClass = nil end)
-- Player 2 leaves: take down Player 2's menu pieces and labels so a rejoin starts clean
if OK.state.onP2Leave then
    OK.state.onP2Leave(function()
        local p = P[2]
        for _, w in ipairs({ p.overlay, p.panel }) do
            if w and valid(w) then pcall(function() w:RemoveFromParent() end) end
        end
        p.overlay, p.panel, p.cards, p.cells = nil, nil, nil, nil
        p.open, p.pending, p.inputOff = false, nil, nil
        -- and everything that pointed at Player 2's old body
        p.lockSaved, p.sentry, p.dome, p.cloakT, p.cloakOn = nil, nil, nil, nil, nil
        p.cloakStop = true
        p.tetherFirst, p.powerLabel, p.ltWas, p.down = nil, nil, nil, nil
        for k, v in pairs(p) do
            if type(v) == "userdata" then p[k] = nil end
        end
        for _, m in pairs(marks) do
            local a = m.labels and m.labels[2]
            if a and valid(a) then pcall(function() a:K2_DestroyActor() end) end
            if m.labels then m.labels[2] = nil end
        end
    end)
end
local function newLabel(owner, text, color)
    textClass = textClass or StaticFindObject("/Script/Engine.TextRenderActor")
    if not valid(textClass) then return nil end
    local ok, a = pcall(function() return OK.getWorld():SpawnActor(textClass, { X = 0, Y = 0, Z = -100000 }, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
    if not (ok and valid(a)) then return nil end
    pcall(function() a:SetActorEnableCollision(false) end)
    pcall(function() a:SetOwner(owner) end)
    local tr = subObj(a, "TextRender")
    if tr then
        pcall(function() tr:SetOnlyOwnerSee(true) end)
        pcall(function() tr:SetWorldSize(CFG.MARK_TEXT_SIZE) end)
        pcall(function() tr:SetHorizontalAlignment(1) end)
        pcall(function() tr:SetTextRenderColor({ R = math.floor(color.R * 255), G = math.floor(color.G * 255), B = math.floor(color.B * 255), A = 255 }) end)
        pcall(function() tr:K2_SetText(FText(text)) end)
        if state.applyWorldFont then pcall(state.applyWorldFont, tr) end
    end
    return a
end
mark = function(n, power, seconds)
    if not valid(n) then return end
    local k = OK.keyOf(n)
    local m = marks[k]
    local untilT = os.clock() + seconds
    if m and m.power == power then m.untilT = math.max(m.untilT, untilT) return end
    if m then destroyLabels(m) end
    local count = 0
    for _ in pairs(marks) do count = count + 1 end
    if count >= CFG.MARK_MAX then return end
    marks[k] = { n = n, power = power, untilT = untilT, labels = {} }
end
unmark = function(n)
    if not valid(n) then return end
    local k = OK.keyOf(n)
    if marks[k] then destroyLabels(marks[k]); marks[k] = nil end
end
local function marksTick()
    local now = os.clock()
    local views = {}
    for slot, pc in ipairs(controllers()) do
        local okR, rot = pcall(function() return pc.PlayerCameraManager:GetCameraRotation() end)
        views[slot] = { pc = pc, pawn = getPawn(pc), yaw = okR and rot.Yaw or 0 }
    end
    for k, m in pairs(marks) do
        if now >= m.untilT or not valid(m.n) or (state.deadChar and state.deadChar(m.n)) then
            destroyLabels(m)
            marks[k] = nil
        elseif state.noWords then
            -- (trainer: no words over people's heads; the marks still count for the powers)
            if next(m.labels or {}) or next(m.words or {}) then destroyLabels(m) end
        else
            local l = locOf(m.n)
            if l then
                local pos = { X = l.X, Y = l.Y, Z = l.Z + CFG.MARK_HEIGHT }
                local word = MARK_TEXT[m.power] or m.power
                local pic, psize = WORDS.picture(word)
                for slot, v in ipairs(views) do
                    if pic and state.texMarkerAt then
                        -- (the picture word, on each player's own screen)
                        local id = "word" .. k .. "_" .. slot
                        m.words = m.words or {}
                        m.words[id] = true
                        pcall(state.texMarkerAt, id, v.pc, pic, pos, psize, nil)
                        if valid(m.labels[slot]) then pcall(function() m.labels[slot]:K2_DestroyActor() end); m.labels[slot] = nil end
                    else
                    local a = m.labels[slot]
                    if not valid(a) and valid(v.pawn) then
                        a = newLabel(v.pawn, MARK_TEXT[m.power] or m.power, POWER_COLOR[m.power] or { R = 1, G = 1, B = 1 })
                        m.labels[slot] = a
                    end
                    if valid(a) then
                        pcall(function()
                            a:K2_SetActorLocation(pos, false, {}, true)
                            a:K2_SetActorRotation({ Pitch = 0, Yaw = v.yaw + 180, Roll = 0 }, false)
                        end)
                    end
                    end
                end
            end
        end
    end
end

------------------------------------------------------------------------------------------
-- Black Hole PK: whatever you hold with PK becomes the black hole. It's let go and pinned
-- where it is; a black sphere and a whirl of lightning mark it; people, cars and junk slam
-- into it; then it blows.
local function pkAbility(pawn)
    local mental = subObj(pawn, "m_pMentalAbilityComponent")
    if not mental then return nil end
    for _, ab in ipairs(state.p2Abilities(mental)) do
        if valid(ab) and OK.nameOf(ab):find("kinesis") then return ab end
    end
    return nil
end
local function letGo(ab, target)
    if not pcall(function() ab:ForceStop() end) then pcall(function() ab:OnObjectReleased() end) end
    if isNPC(target) then pcall(function() target:OnPKDrop() end) end
end
local function pin(t, c)
    pcall(function()
        local root = t:K2_GetRootComponent()
        root:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false, FName("None"))
        root:SetPhysicsAngularVelocity({ X = 0, Y = 0, Z = 0 }, false, FName("None"))
    end)
    pcall(function() t.Mesh:SetAllPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false) end)
    pcall(function() t:K2_SetActorLocation(c, false, {}, true) end)
    pcall(function() t.Mesh:K2_SetWorldLocation(c, false, {}, true) end)
end
CAST.blackhole = function(i, p, pc, pawn, pressed)
    if not pressed then return end
    -- (a gravity ball already gathered round what you hold: LT crushes and blows it - below)
    if state.gravPitDetonate then
        local okG, took = pcall(state.gravPitDetonate, i, p, pc, pawn)
        if okG and took then return end
        if not okG then wlog("P%d gravity ball failed: %s", i, tostring(took)) end
    end
    local ab = pkAbility(pawn)
    local t = nil
    if ab then pcall(function() local h = ab.m_pActiveTarget; if valid(h) then t = h end end) end
    if not t then wlog("P%d Black Hole PK: hold something with PK first", i) return end
    if not spend(p, 3) then wlog("P%d: not enough concentration", i) return end
    local c = locOf(t)
    if not c then return end
    letGo(ab, t)
    pcall(function() subObj(t, "CharacterMovement"):DisableMovement() end)
    -- (its physics off while it's the black hole: moving it each frame lost to the physics
    -- and the game's own throw, so it flew off instead of hanging there)
    local frozenParts = {}
    pcall(function()
        for _, cpt in ipairs(t:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.PrimitiveComponent")) or {}) do
            local cc = cpt
            if type(cpt) == "userdata" and not valid(cpt) then pcall(function() cc = cpt:get() end) end
            if valid(cc) and not isNPC(t) then
                local sim = false
                pcall(function() sim = cc:IsSimulatingPhysics(FName("None")) end)
                if sim then
                    pcall(function() cc:SetAllPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false) end)
                    pcall(function() cc:SetSimulatePhysics(false) end)
                    frozenParts[#frozenParts + 1] = cc
                end
            end
        end
    end)
    local hk = OK.keyOf(t)
    local core = spawnSphere(c, 0.4, BLACK)
    -- the Quantum Deconstructor's purple swirl on the core
    -- the look (Keaton's picks from the effect catalog): the Ion Detonator's trail (145) big,
    -- with the brain-extract ripple (32) pulsing round it; it blows with the PSI brain blast (37) x10
    if core then
        local comp = core.StaticMeshComponent
        local trail = playFx("/Game/VFX/PFX/Gameplay/Weapons/PFX_IonDetoProjectileTrail.PFX_IonDetoProjectileTrail", nil, CFG.BLACK_HOLE_TRAIL_SCALE or 4.0, comp)
        -- the long trail must never outlive the black hole: gone after 7 s whatever happens
        after(CFG.BLACK_HOLE_FX_MAX or 7.0, function()
            if trail and valid(trail) then
                pcall(function() trail:DeactivateSystem() end)
                pcall(function() trail:SetVisibility(false, true) end)
                pcall(function() trail:SetHiddenInGame(true, true) end)
                pcall(function() trail:Deactivate() end)
                pcall(function() trail:SetTemplate(nil) end)
                pcall(function() trail:K2_DestroyComponent(trail) end)
            end
        end)
        local pulseAt, bh0 = 0, os.clock()
        addJob("blackholeLook", function()
            if not valid(core) or os.clock() - bh0 > CFG.BLACK_HOLE_SECONDS + 1.5 then
                if trail and valid(trail) then
                    pcall(function() trail:DeactivateSystem() end); pcall(function() trail:Deactivate() end)
                    pcall(function() trail:SetTemplate(nil) end); pcall(function() trail:K2_DestroyComponent(trail) end)
                end
                return false
            end

            return true
        end)
    end
    local t0, hits, arcsAt = os.clock(), 0, 0
    local function centerFn() return c end
    lightningRing(centerFn, 6, function(f) return 420 * (1 - f) + 90 end, CFG.BLACK_HOLE_SECONDS, 0)
    wlog("P%d Black Hole PK on %s%s", i, OK.nameOf(t), core and "" or " (no sphere model)")
    -- the pull waits a moment for the black hole's look to show (it lagged behind the pull)
    local pullDelay = CFG.BLACK_HOLE_PULL_DELAY or 0.5
    addJob("blackhole", function(dt)
        local now = os.clock()
        local age = now - t0
        if valid(t) then pin(t, c) end
        -- (a part that was simulating came loose from the object: held on the spot too)
        for _, cc in ipairs(frozenParts) do if valid(cc) then pcall(function() cc:K2_SetWorldLocation(c, false, {}, true) end) end end
        if age < pullDelay then scaleTo(core, 0.3 + age * 1.2) return true end
        scaleTo(core, 0.9 + 0.25 * math.sin(age * 14) + age * 0.25)
        if valid(core) then pcall(function() core:K2_SetActorRotation({ Pitch = age * 300, Yaw = age * 520, Roll = 0 }, false) end) end
        local R = CFG.BLACK_HOLE_RANGE
        local pulled = {}
        local skip = playerKeys()
        local function pull(a, car)
            local l = locOf(a)
            if not l then return end
            local d = dist(l, c)
            if d > R then return end
            if d < (car and 320 or 170) then hits = hits + (car and 3 or 1); if not car then hurt(a, 30, pawn) end; return end
            local speed = CFG.BLACK_HOLE_PULL * (0.6 + 0.8 * (1 - d / R))
            local dx, dy, dz = c.X - l.X, c.Y - l.Y, c.Z - l.Z
            fling(a, { X = dx / d * speed, Y = dy / d * speed, Z = dz / d * speed + (d > 400 and 200 or 0) }, car)
            pulled[#pulled + 1] = a
        end
        for _, n in ipairs(npcList()) do if valid(n) and OK.keyOf(n) ~= hk and not skip[OK.keyOf(n)] then pull(n, false) end end
        for _, v in ipairs(carList()) do if valid(v) and OK.keyOf(v) ~= hk then pull(v, true) end end
        if valid(t) and hits > 0 then hurt(t, hits * 25, pawn); hits = 0 end
        if now >= arcsAt then
            arcsAt = now + 0.4
            for k, a in ipairs(pulled) do if k <= 4 then arcTo(nil, a, 0.35, { fromFn = centerFn }) end end
        end
        -- (it blows once everything has been pulled in, not seconds later: things hit it and
        -- blew, and the burst came long after)
        local allIn = age > pullDelay + (CFG.BLACK_HOLE_MIN or 1.0) and #pulled == 0
        if age < CFG.BLACK_HOLE_SECONDS and not allIn then return true end
        -- it blows: the core swells and bursts, everything near goes flying
        local n = blast(c, pawn, 1000, hk)
        -- (what it swallowed comes back out: everything close thrown outward and up, hard)
        if CFG.BLACK_HOLE_SPIT ~= false then
            local sp = CFG.BLACK_HOLE_SPIT_SPEED or 2600
            local skip2 = playerKeys()
            local function spit(a, car)
                local l = locOf(a)
                if not l then return end
                local dx, dy = l.X - c.X, l.Y - c.Y
                local d = math.sqrt(dx * dx + dy * dy)
                if d > (CFG.BLACK_HOLE_SPIT_RANGE or 700) then return end
                if d < 1 then local an = math.random() * math.pi * 2; dx, dy, d = math.cos(an), math.sin(an), 1 end
                fling(a, { X = dx / d * sp, Y = dy / d * sp, Z = sp * 0.55 }, car)
            end
            for _, a in ipairs(npcList()) do if valid(a) and OK.keyOf(a) ~= hk and not skip2[OK.keyOf(a)] then pcall(spit, a, false) end end
            for _, v in ipairs(carList()) do if valid(v) and OK.keyOf(v) ~= hk then pcall(spit, v, true) end end
        end
        if valid(t) then
            pcall(function() subObj(t, "CharacterMovement"):SetMovementMode(3, 0) end)
            kill(t, pawn)
            pcall(function() t:K2_GetRootComponent():SetSimulatePhysics(true) end)
        end
        for _, cc in ipairs(frozenParts) do if valid(cc) then pcall(function() cc:SetSimulatePhysics(true) end) end end
        local burst = 0
        addJob("blackholeBurst", function(dt2)
            burst = burst + dt2
            scaleTo(core, 1.5 + burst * 30)
            return burst < 0.25
        end, function() destroy(core) end)
        lightningRing(centerFn, 8, function(f) return 100 + f * 900 end, 0.5, 0)
        pcall(function() local bc = centerFn(); if bc then playFx("/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtractPSI_Explode.PFX_BrainExtractPSI_Explode", bc, CFG.BLACK_HOLE_BLAST_SCALE or 10.0) end end)
        wlog("Black Hole PK blew: %d thrown", n)
        return false
    end, function() end)
end

------------------------------------------------------------------------------------------
-- THE GRAVITY BALL (Black Hole picked + holding something with PK): what you hold becomes a
-- gravity pit. It slowly draws in people and cars from as far as it can reach and packs them
-- into a ball that hangs round it - and goes wherever you move it with PK. Nobody's hurt by
-- the pull. LT then crushes the ball in on itself and it blows, killing what's in it and
-- throwing the rest. Let go of the PK and everything drops.
------------------------------------------------------------------------------------------
;(function()
    local PIT = {}
    local GOLD = math.pi * (3 - math.sqrt(5))
    local function slotDir(j, n)
        local y = 1 - (j - 0.5) / math.max(1, n) * 2
        local r = math.sqrt(math.max(0, 1 - y * y))
        local th = GOLD * j
        return math.cos(th) * r, math.sin(th) * r, y
    end
    local function gravity(m, on)
        if m.car then pcall(function() m.a:K2_GetRootComponent():SetEnableGravity(on) end)
        else pcall(function() m.a.Mesh:SetEnableGravity(on) end) end
    end
    local function release(i, why)
        local pit = PIT[i]
        if not pit then return end
        PIT[i] = nil
        for _, m in pairs(pit.members) do if valid(m.a) then gravity(m, true) end end
        destroy(pit.core)
        wlog("P%d gravity ball let go (%s): %d dropped", i, why or "?", pit.n or 0)
    end
    local function seatedIn(n)
        local s = false
        pcall(function() local par = n:GetAttachParentActor(); if valid(par) then s = true end end)
        return s
    end
    OK.addTickJob("gravPit", 0.05, function()
        if CFG.GRAV_BALL == false then return end
        local now = os.clock()
        for i, pc in ipairs(controllers()) do
            local p = P[i]
            local pawn = valid(pc) and getPawn(pc)
            local held = nil
            local picked = p and (POWERS[p.power or 1] or {}).cast == "blackhole"
            if picked and valid(pawn) and not (state.wheelInSaucer and state.wheelInSaucer(pawn)) then
                local ab = pkAbility(pawn)
                if ab then pcall(function() local h = ab.m_pActiveTarget; if valid(h) then held = h end end) end
            end
            local pit = PIT[i]
            if held and (not pit or pit.hk ~= OK.keyOf(held)) then
                if pit then release(i, "new hold") end
                pit = { held = held, hk = OK.keyOf(held), members = {}, n = 0, scanAt = 0, t0 = now, arcsAt = 0 }
                local c0 = locOf(held)
                if c0 then pit.core = spawnSphere(c0, 0.25, BLACK) end
                PIT[i] = pit
                wlog("P%d gravity ball started on %s", i, OK.shortName(held) or "?")
            elseif not held and pit then
                release(i, "PK let go")
                pit = nil
            end
            if pit and held then
                local c = locOf(held)
                if c then
                    -- reach out for more, a few at a time
                    if now >= pit.scanAt and pit.n < (CFG.GRAV_BALL_MAX or 40) then
                        pit.scanAt = now + (CFG.GRAV_BALL_SCAN or 0.5)
                        local R2 = (CFG.GRAV_BALL_RANGE or 9000) ^ 2
                        local skip = playerKeys()
                        local added = 0
                        local function take(a, car)
                            if added >= (CFG.GRAV_BALL_ADD or 4) or pit.n >= (CFG.GRAV_BALL_MAX or 40) then return end
                            local k = OK.keyOf(a)
                            if pit.members[k] or k == pit.hk or skip[k] then return end
                            local l = locOf(a)
                            if not l or (l.X - c.X) ^ 2 + (l.Y - c.Y) ^ 2 + (l.Z - c.Z) ^ 2 > R2 then return end
                            if not car and (seatedIn(a) or (state.deadChar and state.deadChar(a) and not CFG.GRAV_BALL_BODIES)) then return end
                            pit.n = pit.n + 1
                            pit.members[k] = { a = a, car = car, j = pit.n }
                            if not car then goLimp(a) else pcall(function() local r = a:K2_GetRootComponent(); r:SetSimulatePhysics(true); r:SetLinearDamping(0.5) end) end
                            gravity(pit.members[k], false)
                            added = added + 1
                        end
                        for _, n in ipairs(npcList()) do if valid(n) then take(n, false) end end
                        for _, v in ipairs(carList()) do if valid(v) then take(v, true) end end
                    end
                    -- draw them in gently and pack them round the core
                    local radius = (CFG.GRAV_BALL_CORE or 160) + (CFG.GRAV_BALL_GROW or 45) * math.sqrt(pit.n)
                    local maxSp = CFG.GRAV_BALL_SPEED or 900
                    local age = now - pit.t0
                    for k, m in pairs(pit.members) do
                        if not valid(m.a) then pit.members[k] = nil
                        else
                            local l = locOf(m.a)
                            if l then
                                local dx, dy, dz = slotDir(m.j, math.max(pit.n, 8))
                                local spin = age * 0.6
                                local rx, ry = dx * math.cos(spin) - dy * math.sin(spin), dx * math.sin(spin) + dy * math.cos(spin)
                                local rr = radius * (m.car and 1.25 or 1)
                                local tx, ty, tz = c.X + rx * rr, c.Y + ry * rr, c.Z + dz * rr
                                local vx, vy, vz = (tx - l.X) * 1.8, (ty - l.Y) * 1.8, (tz - l.Z) * 1.8
                                local sp = math.sqrt(vx * vx + vy * vy + vz * vz)
                                if sp > maxSp then vx, vy, vz = vx / sp * maxSp, vy / sp * maxSp, vz / sp * maxSp end
                                if m.car then pcall(function() m.a:K2_GetRootComponent():SetPhysicsLinearVelocity({ X = vx, Y = vy, Z = vz }, false, FName("None")) end)
                                else
                                    if not isLimp(m.a) then goLimp(m.a); gravity(m, false) end
                                    pcall(function() m.a.Mesh:SetAllPhysicsLinearVelocity({ X = vx, Y = vy, Z = vz }, false) end)
                                end
                            end
                        end
                    end
                    -- the core: a small dark heart, swelling with what it holds
                    if valid(pit.core) then
                        pcall(function() pit.core:K2_SetActorLocationAndRotation(c, { Pitch = age * 200, Yaw = age * 340, Roll = 0 }, false, {}, true) end)
                        scaleTo(pit.core, 0.25 + 0.04 * math.sqrt(pit.n) + 0.04 * math.sin(age * 9))
                    end
                    if now >= pit.arcsAt and pit.n > 0 then
                        pit.arcsAt = now + 0.6
                        local cnt = 0
                        for _, m in pairs(pit.members) do cnt = cnt + 1; if cnt > 3 then break end; arcTo(nil, m.a, 0.3, { fromFn = function() return locOf(held) end }) end
                    end
                end
            end
        end
    end)
    -- LT with a ball gathered: crush it, then blow it
    state.gravPitDetonate = function(i, p, pc, pawn)
        local pit = PIT[i]
        if not pit or pit.n == 0 or not valid(pit.held) then return false end
        if not spend(p, CFG.GRAV_BALL_COST or 2) then wlog("P%d: not enough concentration to blow the ball", i); return true end
        local held = pit.held
        local c = locOf(held)
        if not c then return false end
        PIT[i] = nil
        local ab = pkAbility(pawn)
        if ab then pcall(letGo, ab, held) end
        local members = {}
        for _, m in pairs(pit.members) do if valid(m.a) then members[#members + 1] = m end end
        local core = pit.core
        local t0 = os.clock()
        local hk = pit.hk
        wlog("P%d gravity ball crushed: %d in it", i, #members)
        -- the crush: everything slammed into the middle
        addJob("gravCrush", function()
            local age = os.clock() - t0
            for _, m in ipairs(members) do
                local l = valid(m.a) and locOf(m.a)
                if l then
                    local dx, dy, dz = c.X - l.X, c.Y - l.Y, c.Z - l.Z
                    local d = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
                    local sp = CFG.GRAV_BALL_CRUSH or 2600
                    if m.car then pcall(function() m.a:K2_GetRootComponent():SetPhysicsLinearVelocity({ X = dx / d * sp, Y = dy / d * sp, Z = dz / d * sp }, false, FName("None")) end)
                    else pcall(function() m.a.Mesh:SetAllPhysicsLinearVelocity({ X = dx / d * sp, Y = dy / d * sp, Z = dz / d * sp }, false) end) end
                end
            end
            scaleTo(core, math.max(0.08, 0.5 - age))
            return age < (CFG.GRAV_BALL_CRUSH_TIME or 0.45)
        end, function()
            -- the blow: everything in it killed or wrecked, flung out hard
            for _, m in ipairs(members) do
                if valid(m.a) then
                    gravity(m, true)
                    if m.car then
                        if state.gameDamage then pcall(state.gameDamage, m.a, CFG.GRAV_BALL_CAR_DAMAGE or 5000, pawn) end
                    else
                        pcall(kill, m.a, pawn)
                    end
                    local l = locOf(m.a) or c
                    local dx, dy = l.X - c.X, l.Y - c.Y
                    local d = math.sqrt(dx * dx + dy * dy)
                    if d < 1 then local an = math.random() * math.pi * 2; dx, dy, d = math.cos(an), math.sin(an), 1 end
                    local sp = CFG.GRAV_BALL_THROW or 3200
                    fling(m.a, { X = dx / d * sp, Y = dy / d * sp, Z = sp * (0.4 + math.random() * 0.5) }, m.car)
                end
            end
            if valid(held) then pcall(kill, held, pawn) end
            pcall(blast, c, pawn, CFG.GRAV_BALL_BLAST or 1400, hk)
            pcall(function() if state.wx and state.wx.gameExplosion then state.wx.gameExplosion(c, pawn) end end)
            pcall(function() playFx("/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtractPSI_Explode.PFX_BrainExtractPSI_Explode", c, CFG.GRAV_BALL_FX or 12.0) end)
            lightningRing(function() return c end, 10, function(f) return 100 + f * 1200 end, 0.5, 0)
            destroy(core)
        end)
        return true
    end
    OK.onWorldChange(function() PIT = {} end)
end)()

------------------------------------------------------------------------------------------
-- Pyrokinesis: set the person in front of you on fire; they panic and run, burn down, and
-- the fire spreads to anyone close to them
-- Uses the game's own fire on people (it does the damage and the flames). They panic and
-- run screaming; anyone who comes close catches it; after a while the fire goes out.
local function ignite(n, by)
    local k = OK.keyOf(n)
    if fx.fires[k] then return false end
    pcall(function() n.m_fFireDamagePerSecond = CFG.PYRO_DPS end)   -- gentler than the game's own
    pcall(function() n:OnSetOnFire() end)   -- the game's own burning (they run and flail)
    -- flames left on the ground where it started (catalog 27, the Armquist mech's flames), at most
    -- one every 2 s so crowds stay smooth
    if CFG.PYRO_GROUND_FLAMES and os.clock() >= (state.pyroGroundAt or 0) then
        state.pyroGroundAt = os.clock() + 2.0
        local l = state.wLocOf and state.wLocOf(n)
        if l then pcall(playFx, "/Game/VFX/PFX/Gameplay/Weapons/Mech/PFX_ArmquistRemainingFlames.PFX_ArmquistRemainingFlames", { X = l.X, Y = l.Y, Z = l.Z - 80 }, CFG.PYRO_GROUND_SCALE or 1.0) end
    end
    mark(n, "Pyrokinesis", CFG.PYRO_SECONDS)
    fx.fires[k] = { n = n, by = by, untilT = os.clock() + CFG.PYRO_SECONDS, spreadAt = os.clock() + 0.3 }
    return true
end
CAST.pyro = function(i, p, pc, pawn, pressed)
    if not pressed then return end
    local n = aimedNPC(pc, pawn, 1600)
    if not n then
        -- a car: it starts smoking and burning, and blows a few seconds later
        local at = state.aimHit and state.aimHit(pc, pawn, 2000)
        local car = nil
        if at then for _, v in ipairs(carList()) do local vl = valid(v) and locOf(v); if vl and dist(vl, at) < 500 then car = v break end end end
        if car and spend(p, 2) then
            link(pawn, car, 0.8, "Pyrokinesis")
            pcall(function() OK.setRatio(OK.stat(car, "m_pHealthStat"), CFG.PYRO_CAR_HP or 0.12) end)
            local cl = locOf(car)
            local carFire = nil
            if cl then local okF, c = pcall(playFx, "/Game/VFX/PFX/Gameplay/Weapons/Mech/PFX_ArmquistRemainingFlames.PFX_ArmquistRemainingFlames", nil, 0.8, car.RootComponent or nil); if okF then carFire = c end end
            after((CFG.PYRO_CAR_FUSE or 4) + 3, function() if carFire and valid(carFire) then pcall(function() carFire:DeactivateSystem() end) end end)
            after(CFG.PYRO_CAR_FUSE or 4, function() if valid(car) then pcall(hurt, car, 100000, pawn) end end)
            wlog("P%d Pyrokinesis: a car set burning (blows in %ds)", i, CFG.PYRO_CAR_FUSE or 4)
            return
        end
        wlog("P%d Pyrokinesis: nobody in front of you", i) return
    end
    if not spend(p, 2) then wlog("P%d: not enough concentration", i) return end
    link(pawn, n, 0.8, "Pyrokinesis")
    -- what one Disintegrator shot does to them (they burn, flail and run): a real shot of it,
    -- flown into them from just in front; the mod's own fire stands in if it doesn't go off
    local path = CFG.PYRO_SHOT or "/Game/Blueprints/Projectiles/BP_ProjectileDisintegrationRay.BP_ProjectileDisintegrationRay_C"
    local cls = StaticFindObject(path)
    local c, me = locOf(n), locOf(pawn)
    if valid(cls) and c and me and state.flyShot then
        local dx, dy = c.X - me.X, c.Y - me.Y
        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
        local from = { X = c.X - dx / d * 160, Y = c.Y - dy / d * 160, Z = c.Z + 40 }
        local to = { X = c.X + dx / d * 60, Y = c.Y + dy / d * 60, Z = c.Z + 20 }
        -- two shots (what two hits of the Disintegrator do: the burning, flailing run), and
        -- the mod's own fire on top (the flames you saw before)
        -- one light Disintegrator hit: they catch fire, flail and run (most of the hit's damage
        -- is given back, so it doesn't fry them on the spot); if they're still burning after
        -- PYRO_ASH_SECONDS, two more hits turn them to ash
        -- the gun's burning and its "hit by the Disintegrator" reaction come from the weapon,
        -- not the shot (its set-on-fire chance and the on-fire effect): the shot is given
        -- Crypto's own Disintegrator, with its set-on-fire made certain for this hit
        local dis = nil
        for _, w in ipairs((weaponsOf(pawn))) do
            if valid(w) and OK.nameOf(w):find("Disintegrat", 1, true) and not OK.nameOf(w):find("/UFO/", 1, true) then dis = w break end
        end
        if not state.pyroWeaponLogged then state.pyroWeaponLogged = true; wlog("Pyrokinesis: Crypto's Disintegrator %s", dis and "found (its burning is used)" or "not found (not unlocked yet?)") end
        local function shot()
            local c2 = valid(n) and locOf(n)
            if not c2 then return end
            local f2 = { X = c2.X - dx / d * 160, Y = c2.Y - dy / d * 160, Z = c2.Z + 40 }
            local t2 = { X = c2.X + dx / d * 60, Y = c2.Y + dy / d * 60, Z = c2.Z + 20 }
            if dis and valid(dis) then
                local ch, th = nil, nil
                pcall(function() ch = dis.m_fSetOnFireChance; th = dis.m_fSetOnFireHealthThreshhold end)
                pcall(function() dis.m_fSetOnFireChance = 1.0; dis.m_fSetOnFireHealthThreshhold = 1.0 end)
                after(1.0, function() if valid(dis) then pcall(function()
                    if type(ch) == "number" then dis.m_fSetOnFireChance = ch end
                    if type(th) == "number" then dis.m_fSetOnFireHealthThreshhold = th end
                end) end end)
            end
            local okF, pr = pcall(fireProjectile, cls, f2, t2, pawn, 3000, 0, { weapon = dis })
            -- (the shot itself unseen: it showed flying out of the body; its hit still burns)
            if okF and pr and CFG.PYRO_SHOT_SEEN ~= true then pcall(function() pr:SetActorHiddenInGame(true) end) end
            if okF and pr then state.flyShot(pr, f2, t2, 3000, pawn, nil, 1, function() end) end
        end
        -- 1:1 with the gun: a real Disintegrator hit and nothing else of the mod's (the
        -- health given back and the mod's own fire changed how they ran); still alive after
        -- PYRO_ASH_SECONDS (6), two more hits finish them to ash
        local hp0 = OK.healthRatio(n)
        shot()
        if type(hp0) == "number" and CFG.PYRO_GENTLE == true then
            for _, t in ipairs({ 0.25, 0.6 }) do
                after(t, function()
                    if not valid(n) or (state.deadChar and state.deadChar(n)) then return end
                    local hp = OK.healthRatio(n)
                    local keep = hp0 * (CFG.PYRO_KEEP or 0.8)
                    if type(hp) == "number" and hp < keep then pcall(function() OK.setRatio(OK.stat(n, "m_pHealthStat"), keep) end) end
                end)
            end
        end
        -- the flames you can see on them while they run (a slow burn: the ash comes later)
        if CFG.PYRO_FLAMES == true or not dis then ignite(n, pawn) end   -- (no Disintegrator yet: the game's on-fire instead)
        -- (and it spreads: anyone they run into catches it too)
        if CFG.PYRO_SPREAD_ON ~= false and not fx.fires[OK.keyOf(n)] then
            fx.fires[OK.keyOf(n)] = { n = n, by = pawn, untilT = os.clock() + (CFG.PYRO_ASH_SECONDS or 6), spreadAt = os.clock() + 0.3 }
        end
        -- what the gun's hit was seen doing to a person (the effect check): the game's burn
        -- effect 76 (BP_Disintegrator_Burn) on their body, and them told they're on fire and
        -- taking fire damage, a pulse a second while it burns
        if CFG.PYRO_BURN_FX ~= false then
            local ec = subObj(n, "m_pEffectComponent") or subObj(n, "m_pEffectsComponent")
            local mesh = nil
            pcall(function() mesh = n.Mesh end)
            if ec and valid(mesh) then
                pcall(function() ec:GetBlackboard():SetBool(FName("NPCIsVertical"), true, -1) end)
                local okE = pcall(function()
                    ec:ActivateEffectAttachToComponent(CFG.PYRO_BURN_ID or 76, mesh, FName("None"), 2, 2, 2, pc, { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, false, false)
                end)
                if not state.pyroFxLogged then state.pyroFxLogged = true; wlog("Pyrokinesis: the gun's burn effect %s", okE and "on" or "couldn't be started") end
                -- the game's own "on fire" flames (effect 12, PFX_Fire_ConstantCharacterShoulder:
                -- the burning person seen running at bug marker 3), on them till they're ash
                local okF = pcall(function()
                    ec:ActivateEffectAttachToComponent(CFG.PYRO_ONFIRE_ID or 12, mesh, FName("None"), 2, 2, 2, pc, { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, false, false)
                end)
                if not state.pyroOnFireLogged then state.pyroOnFireLogged = true; wlog("Pyrokinesis: the on-fire flames %s", okF and "on" or "couldn't be started") end
            end
            -- and they run, burning, away from whoever set them alight, till the ash
            -- (someone in a scripted pose or animation only yelled where they stood: out of it
            -- first, walking again, then they run)
            pcall(function() n:StopAnimMontage(nil) end)
            pcall(function() n.Mesh:SetAnimationMode(0) end)
            pcall(function() if n.CharacterMovement.MovementMode == 0 then n.CharacterMovement:SetMovementMode(1, 0) end end)
            if CFG.PYRO_RUN ~= false then pcall(runAway, n, locOf(pawn), CFG.PYRO_ASH_SECONDS or 6) end
            pcall(function() n:OnSetOnFire() end)
            local tB = os.clock()
            addJob("pyroBurn", function()
                if not valid(n) or (state.deadChar and state.deadChar(n)) or os.clock() - tB > (CFG.PYRO_ASH_SECONDS or 6) then return false end
                if os.clock() >= (tB + 0.0) then
                    tB = tB  -- (kept for the time limit)
                end
                local k = OK.keyOf(n)
                state.pyroPulse = state.pyroPulse or {}
                if os.clock() >= (state.pyroPulse[k] or 0) then
                    state.pyroPulse[k] = os.clock() + 1.0
                    pcall(function() n:OnTakesFireDamage() end)
                end
                return true
            end)
        end
        after(CFG.PYRO_ASH_SECONDS or 6, function()
            if valid(n) and not (state.deadChar and state.deadChar(n)) then shot(); after(0.15, shot) end
        end)
        wlog("P%d Pyrokinesis on %s (a Disintegrator hit; ash in %ds)", i, OK.nameOf(n), CFG.PYRO_ASH_SECONDS or 6)
        do return end
    end
    ignite(n, pawn)
    wlog("P%d Pyrokinesis on %s", i, OK.nameOf(n))
end
local function fireTick(f, dt)
    local now = os.clock()
    if not valid(f.n) then return false end
    if state.deadChar and state.deadChar(f.n) then return false end
    -- the burn itself: a share of health every second (the game's fire alone barely hurt them)
    if now >= (f.burnAt or 0) then
        f.burnAt = now + 1.0
        sliceHurt(f.n, CFG.PYRO_BURN_SLICE or 0.04, f.by)
    end
    if now >= f.spreadAt then
        f.spreadAt = now + 1.0   -- once a second (every 0.3 s per burning person was too heavy in crowds)
        local c = locOf(f.n)
        local count = 0
        for _ in pairs(fx.fires) do count = count + 1 end
        if c and count < CFG.PYRO_MAX then
            -- catching it by touch: anyone right next to a burning person
            for _, n2 in ipairs(npcList()) do
                if valid(n2) and not fx.fires[OK.keyOf(n2)] and not isPlayerPawn(n2) and not (state.deadChar and state.deadChar(n2)) then
                    local l = locOf(n2)
                    if l and dist(l, c) < CFG.PYRO_SPREAD then ignite(n2, f.by) end
                end
            end
        end
    end
    if now >= f.untilT then
        -- burnt out: the flames go out (the game's own "extinguished")
        pcall(function() f.n:OnFireExinguished() end)
        return false
    end
    return true
end

------------------------------------------------------------------------------------------
-- Kinetic Overload. Tap LT: bouncy curse (the person you aim at can't stop bouncing).
-- Hold LT: a purple psychic bowling ball grows in front of you; let go to roll it. People
-- in its way fall like pins.
CAST.kinetic = function(i, p, pc, pawn, pressed, held, dt)
    local me = locOf(pawn)
    if not me then return end
    local fx0, fy0 = camDir(pc)
    if pressed then p.kin = { t = 0 } end
    local k = p.kin
    if not k then return end
    if held then
        k.t = k.t + dt
        if k.t > 0.3 then
            local size = math.min(CFG.BALL_SIZE * (CFG.KINETIC_BIG or 1.6), 0.8 + (k.t - 0.3) * (CFG.KINETIC_GROW or 3.4))
            k.size = size
            local at = { X = me.X + fx0 * (120 + 50 * size), Y = me.Y + fy0 * (120 + 50 * size), Z = me.Z - 40 + 50 * size }
            if not valid(k.ball) then
                if not k.paid then
                    if not spend(p, 3) then
                        p.powerLabel = "Kinetic Overload  not enough concentration"
                        if not k.poorLogged then k.poorLogged = true; wlog("P%d: not enough concentration", i) end
                        return
                    end
                    k.paid = true
                end
                k.ball = spawnSphere(at, size, CFG.KINETIC_COLOR or PURPLE, true)
                if valid(k.ball) then pcall(function() local c = k.ball.StaticMeshComponent; c:SetCullDistance(0); c.bNeverDistanceCull = true end) end
                -- charging: the brain-extract charge-up ripple around the ball
                -- (the blue orb around the ball: off - only the yellow ball; CFG.KINETIC_CHARGE_FX puts it back)
                if valid(k.ball) and CFG.KINETIC_CHARGE_FX then k.ballFx = playFx(CFG.KINETIC_CHARGE_FX, nil, 1, k.ball:K2_GetRootComponent()) end
            end
            moveTo(k.ball, at); scaleTo(k.ball, size)
            -- see-through while it grows, solid once it's full size (ready to roll)
            local full = CFG.BALL_SIZE * (CFG.KINETIC_BIG or 1.6)
            local op = size >= full - 0.01 and (CFG.KINETIC_FULL_OPACITY or 0.9) or (0.12 + 0.3 * size / full)
            if k.opLast ~= op then k.opLast = op; pcall(state.sphereOpacity, k.ball, op) end
            p.powerLabel = string.format("Kinetic Overload  %s%s", string.rep("|", math.floor(size / CFG.BALL_SIZE * 6 + 0.5)), size >= full - 0.01 and "  READY" or "")
        end
        return
    end
    -- let go
    p.kin, p.powerLabel = nil, nil
    if k.t <= 0.3 and CFG.KINETIC_TAP_CURSE ~= true then
        -- (charge only now: hold LT to grow the ball, let go to roll it)
        if valid(k.ball) then destroy(k.ball) end
        return
    end
    if k.t <= 0.3 then
        -- tap: bouncy curse
        local n = aimedNPC(pc, pawn, 1800)
        if not n then wlog("P%d bouncy curse: nobody in front of you", i) return end
        if not spend(p, 2) then wlog("P%d: not enough concentration", i) return end
        link(pawn, n, 1.0, "Kinetic Overload")
        mark(n, "Kinetic Overload", 6)
        setOutline(n, true)
        local t0, nextB, bounces = os.clock(), 0, 0
        addJob("bouncy", function()
            local now = os.clock()
            if not valid(n) then return false end
            if now >= t0 + nextB then
                nextB = nextB + 0.75
                bounces = bounces + 1
                local a = math.random() * 2 * math.pi
                pcall(function() n:LaunchCharacter({ X = math.cos(a) * 250, Y = math.sin(a) * 250, Z = 950 }, true, true) end)
                -- (each bounce: the jetpack dash's shockwave under them)
                local fl = locOf(n)
                if fl then pcall(playFx, CFG.KINETIC_BOUNCE_FX or "/Game/VFX/PFX/Gameplay/Jetpack/PFX_Dash_ShockWave_LVL1.PFX_Dash_ShockWave_LVL1", { X = fl.X, Y = fl.Y, Z = fl.Z - 80 }, 0.7) end
                if bounces > 1 then hurt(n, 12, pawn) end
            end
            return now - t0 < 6
        end, function() if valid(n) then setOutline(n, false) end end)
        wlog("P%d bouncy curse on %s", i, OK.nameOf(n))
        return
    end
    if not k.paid and not spend(p, 3) then destroy(k.ball); wlog("P%d: not enough concentration", i) return end
    if not valid(k.ball) and not k.size then return end
    local size = k.size or 1
    local pos = { X = me.X + fx0 * (120 + 50 * size), Y = me.Y + fy0 * (120 + 50 * size), Z = me.Z - 40 + 50 * size }
    local ball = valid(k.ball) and k.ball or spawnSphere(pos, size, CFG.KINETIC_COLOR or PURPLE, true)
    -- (the ball itself stays, fully solid and never culled, for as long as it rolls and hits)
    if k.ballFx and valid(k.ballFx) then pcall(function() k.ballFx:DeactivateSystem() end) end
    if valid(ball) then
        pcall(function() local c = ball.StaticMeshComponent; c:SetCullDistance(0); c.bNeverDistanceCull = true end)
        pcall(state.sphereOpacity, ball, CFG.KINETIC_ROLL_OPACITY or 1.0)
        pcall(state.holoFar, ball)
    end
    -- (the psi mutants' purple charge glow rode on it: left off now the ball is yellow,
    -- CFG.KINETIC_BALL_FX = "mutantCharge" puts it back)
    if valid(ball) and CFG.KINETIC_BALL_FX then pcall(playFx, CFG.KINETIC_BALL_FX or "mutantCharge", nil, size * (CFG.KINETIC_FX_SCALE or 1.2), ball:K2_GetRootComponent()) end
    local hitAt, spin, t0, n, arcsAt = {}, 0, os.clock(), 0, 0
    local skip = playerKeys()
    local speed = CFG.BALL_SPEED * (0.8 + size / CFG.BALL_SIZE * 0.5)
    wlog("P%d Kinetic Overload: ball rolling (size %.1f)", i, size)
    local groundAt, strikeAt = 0, 0
    local groundZ, vz, landed = nil, 0, false
    addJob("ball", function(dt2)
        local now = os.clock()
        -- (cast in the air: it drops to the ground first, then rolls on)
        local falling = groundZ and pos.Z > groundZ + 8
        local roll = falling and (CFG.KINETIC_AIR_DRIFT or 0.25) or 1
        pos.X = pos.X + fx0 * speed * dt2 * roll
        pos.Y = pos.Y + fy0 * speed * dt2 * roll
        if falling then
            vz = vz - (CFG.KINETIC_FALL_GRAVITY or 2600) * dt2
            pos.Z = math.max(groundZ, pos.Z + vz * dt2)
            if pos.Z <= groundZ + 8 then
                vz = 0
                if not landed then
                    landed = true
                    t0 = now
                    pcall(playFx, CFG.KINETIC_BOUNCE_FX or "/Game/VFX/PFX/Gameplay/Jetpack/PFX_Dash_ShockWave_LVL1.PFX_Dash_ShockWave_LVL1", { X = pos.X, Y = pos.Y, Z = pos.Z - 50 * size }, 1.0)
                end
            end
        end
        -- (it follows the ground, up hills and down: at a fixed height it went into slopes
        -- and out of sight)
        if now >= groundAt then
            groundAt = now + 0.1
            pcall(function()
                local hit = {}
                local from, to = { X = pos.X, Y = pos.Y, Z = pos.Z + 120 }, { X = pos.X, Y = pos.Y, Z = pos.Z - (CFG.KINETIC_GROUND_REACH or 6000) }
                local skipA = {}
                if valid(ball) then skipA[1] = ball end
                local okT = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):LineTraceSingle(OK.getWorld(), from, to, 0, false, skipA, 0, hit, true,
                    { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
                local hp = hit.ImpactPoint or hit.Location
                -- (only real ground near its own height: a roof, a tree or a car under the trace
                -- had it jump up out of sight)
                if okT and hp and type(hp.Z) == "number" then
                    local want = hp.Z + 50 * size
                    if want < pos.Z - (CFG.BALL_GROUND_STEP or 180) then groundZ = want   -- (well above the ground: it falls)
                    elseif math.abs(want - pos.Z) < (CFG.BALL_GROUND_STEP or 180) then groundZ = want; pos.Z = pos.Z + (want - pos.Z) * 0.5 end
                end
            end)
        end
        spin = spin - speed * dt2 / (50 * size) * 57.3
        moveTo(ball, pos)
        if valid(ball) then pcall(function() ball:K2_SetActorRotation({ Pitch = spin, Yaw = math.deg(math.atan(fy0, fx0)), Roll = 0 }, false) end) end
        local reach = 50 * size + 70
        local function strike(a, car)
            local key = OK.keyOf(a)
            if hitAt[key] or skip[key] then return end
            local l = locOf(a)
            if not l then return end
            local dx, dy = l.X - pos.X, l.Y - pos.Y
            local r = car and reach + 200 or reach
            if dx * dx + dy * dy > r * r or math.abs(l.Z - pos.Z) > 250 + 50 * size then return end
            hitAt[key] = true
            n = n + 1
            local side = (dx * -fy0 + dy * fx0) >= 0 and 1 or -1
            -- everything in its path dies: people are thrown dead, cars wrecked and flung
            if car then
                fling(a, { X = fx0 * 1300 - fy0 * side * 600, Y = fy0 * 1300 + fx0 * side * 600, Z = 600 }, true)
                pcall(function() hurt(a, CFG.BALL_CAR_DAMAGE or 5000, pawn) end)
                pcall(gameExplosion, l, pawn)
            else
                pcall(function() OK.setRatio(OK.stat(a, "m_pHealthStat"), 0.0) end)
                hurt(a, CFG.BALL_DAMAGE_KILL or 9999, pawn)
                goLimp(a)
                after(0.08, function()
                    if valid(a) then fling(a, { X = fx0 * 900 - fy0 * side * 500, Y = fy0 * 900 + fx0 * side * 500, Z = 450 }, false) end
                end)
            end
            if valid(ball) and now >= arcsAt then arcsAt = now + 0.15; arcTo(ball, a, 0.25) end
        end
        -- (who's in its path, 20 times a second: every frame cost 160 ms a second)
        if now >= (strikeAt or 0) then
            strikeAt = now + 0.05
            for _, a in ipairs(npcList()) do if valid(a) then strike(a, false) end end
            for _, v in ipairs(carList()) do if valid(v) then strike(v, true) end end
        end
        if now - t0 < CFG.BALL_SECONDS or (falling and now - t0 < 8) then return true end
        wlog("Kinetic Overload: %d in its path", n)
        return false
    end, function() destroy(ball) end)
end

-- Free Love, the second game's way: hold LT for a love beam. Everyone in it fills up with
-- love (closer = faster); full, they fall for you and dance. Let go and the unfinished
-- ones slowly lose interest.
local LOVE_PINK = { R = 1.0, G = 0.35, B = 0.8, A = 1 }
default("FREE_LOVE_BEAM", true)          -- false = the old tap-for-a-cone Free Love
default("FREE_LOVE_FILL_SECONDS", 1.2)   -- how long in the beam (up close) until someone's in love
default("FREE_LOVE_CONE", 0.8)           -- how wide the beam is (cosine of the half-angle)
CAST.freelove = function(i, p, pc, pawn, pressed, held, dt)
    -- 1 player only when switched off for split screen (it crashed 2-player games once)
    if valid(state.p2) and not CFG.FREE_LOVE_SPLIT then
        if pressed and (p.loveNoteAt or 0) < os.clock() then p.loveNoteAt = os.clock() + 5; wlog("P%d Free Love: single player only for now", i) end
        return
    end
    if CFG.FREE_LOVE_BEAM == false then
        if not pressed or (p.loveAt or 0) > os.clock() then return end
        p.loveAt = os.clock() + 1.0
        pcall(coneWave, pc, pawn, CFG.FREE_RANGE, 0.55, LOVE_PINK)
        loveBurst(i, p, pc, pawn, (cone(pc, pawn, CFG.FREE_RANGE, 0.55)))
        return
    end
    local L = p.love
    if not held then
        if L then
            p.love, p.powerLabel = nil, nil
            -- what's left wears off over a few seconds
            local left = L.meter
            addJob("loveFade", function(dt2)
                local any = false
                for k, m in pairs(left) do
                    m = m - (dt2 or 0.1) * 0.4
                    left[k] = (m > 0) and m or nil
                    any = any or m > 0
                end
                return any and (p.love == nil)
            end)
            state.loveLeft = left
        end
        return
    end
    if not L then
        L = { meter = state.loveLeft or {}, waveAt = 0, labelAt = 0, fell = 0 }
        state.loveLeft = nil
        p.love = L
    end
    local now = os.clock()
    local cosMin = CFG.FREE_LOVE_CONE or 0.8
    if now >= L.waveAt then L.waveAt = now + (valid(state.p2) and 0.6 or 0.3); pcall(coneWave, pc, pawn, CFG.FREE_RANGE, cosMin, LOVE_PINK) end
    -- (the beam looks for people 8 times a second, not every frame: with two players it was
    -- the costliest thing running; the time in between still counts toward the love meter)
    L.acc = (L.acc or 0) + (dt or 0.03)
    if now < (L.scanAt or 0) then return end
    L.scanAt = now + 0.12
    dt = math.min(L.acc, 0.3)
    L.acc = 0
    local me = locOf(pawn)
    local hit = cone(pc, pawn, CFG.FREE_RANGE, cosMin)
    local fell, filling = {}, 0
    state.dancers = state.dancers or {}
    for _, e in ipairs(hit) do
        local k = OK.keyOf(e.n)
        if (state.dancers[k] or -100) < now - 9 then     -- not dancing already
            local l = me and locOf(e.n)
            local d = (l and me) and math.sqrt((l.X - me.X) ^ 2 + (l.Y - me.Y) ^ 2) or CFG.FREE_RANGE
            local speed = 1.6 - math.min(1, d / CFG.FREE_RANGE)        -- 1.6x up close, 0.6x at the edge
            local m = (L.meter[k] or 0) + (dt or 0.03) * speed / (CFG.FREE_LOVE_FILL_SECONDS or 1.2)
            if m >= 1 then
                L.meter[k] = nil
                fell[#fell + 1] = e
            else
                L.meter[k] = m
                filling = filling + 1
                if m > 0.15 then mark(e.n, "Smitten", 0.5) end
            end
        end
    end
    if #fell > 0 then
        L.fell = L.fell + #fell
        for _, e in ipairs(fell) do unmark(e.n) end
        loveBurst(i, p, pc, pawn, fell)
    end
    if now >= L.labelAt then
        L.labelAt = now + 0.25
        p.powerLabel = string.format("Free Love beam  %d falling for you, %d in love", filling, L.fell)
    end
end
-- Mind Flash (the second game's): a burst around you. People near are knocked back and
-- stunned, then run; cars near are knocked off their way and the people inside jump out.
default("MIND_FLASH", true)
default("MIND_FLASH_COST", 1)            -- dots
default("MIND_FLASH_RADIUS", 900)        -- cm
default("MIND_FLASH_STUN", 3)            -- seconds stunned
default("MIND_FLASH_PUSH", 750)          -- knockback speed
default("MIND_FLASH_COOLDOWN", 3)
local function attachedTo(n)
    local ok, par = pcall(function() return n:GetAttachParentActor() end)
    return (ok and valid(par)) and par or nil
end
local function mindFlash(i, p, pawn)
    if CFG.MIND_FLASH == false or (p.flashAt or 0) > os.clock() then return nil end
    local c = locOf(pawn)
    if not c then return nil end
    if not spend(p, CFG.MIND_FLASH_COST or 1) then return nil end
    p.flashAt = os.clock() + (CFG.MIND_FLASH_COOLDOWN or 3)
    local R = CFG.MIND_FLASH_RADIUS or 900
    pcall(lightningRing, function() local l = locOf(pawn); return l and { X = l.X, Y = l.Y, Z = l.Z - 40 } end, 6,
        function() return R * 0.5 end, 0.45, 0)
    local skip = playerKeys()
    local cars, stunned, out = {}, 0, 0
    for _, v in ipairs(carList()) do
        local l = valid(v) and not skip[OK.keyOf(v)] and locOf(v)
        if l and dist(l, c) < R + 200 then cars[OK.keyOf(v)] = { v = v, l = l } end
    end
    local stunFor = CFG.MIND_FLASH_STUN or 3
    for _, n in ipairs(npcList()) do
        if valid(n) and not skip[OK.keyOf(n)] and not (state.deadChar and state.deadChar(n)) then
            local par = attachedTo(n)
            local car = par and cars[OK.keyOf(par)]
            local l = locOf(n)
            if car then
                -- out of the car: beside it, on their feet, and off running
                local side = { X = car.l.X + (l and (l.X - car.l.X) or 0) * 0.2 + math.random(-1, 1) * 60, Y = car.l.Y + 220, Z = car.l.Z + 60 }
                pcall(function() n:K2_DetachFromActor(1, 1, 1) end)
                pcall(function() n:SetActorHiddenInGame(false) end)
                pcall(function() n:SetActorEnableCollision(true) end)
                moveTo(n, side)
                pcall(function() subObj(n, "CharacterMovement"):SetMovementMode(1, 0) end)
                makeCoward(n)
                runAway(n, c, CFG.FEAR_SECONDS or 8)
                mark(n, "Free Fear", CFG.FEAR_SECONDS or 8)
                out = out + 1
            elseif l and dist(l, c) < R and not par then   -- (sitting in a car it doesn't know: left alone, launching them dragged the car)
                local dx, dy = l.X - c.X, l.Y - c.Y
                local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                local sp = (CFG.MIND_FLASH_PUSH or 750) * (1.3 - d / R)
                pcall(function() n:LaunchCharacter({ X = dx / d * sp, Y = dy / d * sp, Z = 280 }, true, true) end)
                mark(n, "Mind Flash", stunFor)
                stunned = stunned + 1
                after(0.5, function()
                    if not valid(n) then return end
                    pcall(function() subObj(n, "CharacterMovement"):DisableMovement() end)
                    pcall(function() n:GetController().BrainComponent:StopLogic("Mind Flash") end)
                end)
                after(0.5 + stunFor, function()
                    if not valid(n) or (state.deadChar and state.deadChar(n)) or isLimp(n) then return end
                    pcall(function() subObj(n, "CharacterMovement"):SetMovementMode(1, 0) end)
                    pcall(function() n:GetController().BrainComponent:RestartLogic() end)
                    makeCoward(n)
                    local me = locOf(pawn)
                    if me then runAway(n, me, CFG.FEAR_SECONDS or 8) end
                end)
            end
        end
    end
    -- the cars themselves: knocked off their way (they stop driving)
    local nc = 0
    for _, car in pairs(cars) do
        local dx, dy = car.l.X - c.X, car.l.Y - c.Y
        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
        fling(car.v, { X = dx / d * 400, Y = dy / d * 400, Z = 150 }, true)
        nc = nc + 1
    end
    wlog("P%d Mind Flash: %d stunned, %d cars hit, %d jumped out", i, stunned, nc, out)
    return stunned + out
end
state.mindFlash = mindFlash

------------------------------------------------------------------------------------------
-- Super Baller Disc: the second game's Dislocator. A purple disc skims along the ground to
-- the person you aim at, latches on and drags them along, bowling over anyone it passes,
-- then flings them and bounces to the next one nearby (harder with each bounce).
default("DISC_SPEED", 1500)          -- cm/s skimming
default("DISC_RANGE", 3000)          -- first target
default("DISC_SWITCH_RADIUS", 1500)  -- how far it looks for the next target
default("DISC_BOUNCES", 5)
default("DISC_DRAG_SECONDS", 1.0)
default("DISC_BOWL_RADIUS", 260)
default("DISC_DAMAGE", 35)           -- per bounce, +25% every bounce
default("DISC_SIZE", 0.9)
default("DISC_BALL", false)          -- (the disc as a yellow ball: off, the yellow went to Kinetic Overload)
default("KINETIC_COLOR", { R = 1.0, G = 0.72, B = 0.08, A = 1 })   -- the bowling ball: yellow, like its icon
default("DISC_BALL_SIZE", 0.6)
default("DISC_COLOR", { R = 1.0, G = 0.72, B = 0.08, A = 1 })
local CYLINDER = "/Engine/BasicShapes/Cylinder.Cylinder"
local function spawnDisc(at)
    local m = StaticFindObject(CYLINDER)
    if not valid(m) then pcall(function() m = LoadAsset(CYLINDER) end) end
    if CFG.DISC_BALL then m = sphereMesh() end
    local a = spawnMeshActor(at, valid(m) and m or sphereMesh())
    if not a then return nil end
    local sz = CFG.DISC_SIZE or 0.9
    if CFG.DISC_BALL then
        local b = CFG.DISC_BALL_SIZE or 0.6
        pcall(function() a:SetActorScale3D({ X = b, Y = b, Z = b }) end)
    else
        pcall(function() a:SetActorScale3D({ X = sz, Y = sz, Z = 0.08 }) end)
    end
    local PURPLE = CFG.DISC_BALL and CFG.DISC_COLOR or PURPLE
    -- purple: the hologram look (loaded if the game hasn't yet), or the plain shape tinted
    local HOLO = "/Game/VFX/Materials/Meshes/M_Hologram_01.M_Hologram_01"
    local holo = StaticFindObject(HOLO)
    if not valid(holo) then pcall(function() holo = LoadAsset(HOLO) end) end
    local done = false
    if valid(holo) then
        done = pcall(function()
            local mid = a.StaticMeshComponent:CreateDynamicMaterialInstance(0, holo)
            mid:SetScalarParameterValue(FName("Hologram_Opacity"), 0.9)
            mid:SetScalarParameterValue(FName("HoloLine_Opacity"), 1.0)
            mid:SetScalarParameterValue(FName("HoloLine_GapOpacity"), 0.9)
            mid:SetScalarParameterValue(FName("Hologram_Emissive"), CFG.DISC_GLOW or 30)
            mid:SetVectorParameterValue(FName("Holo_TintColor"), PURPLE)
            pcall(function() mid:SetVectorParameterValue(FName("Holo_BaseColor"), PURPLE) end)
            local plain = StaticFindObject("/Engine/EngineResources/WhiteSquareTexture.WhiteSquareTexture")
            if valid(plain) then pcall(function() mid:SetTextureParameterValue(FName("Holo_BaseColor"), plain) end) end
        end)
    end
    if not done then
        pcall(function()
            local smc = a.StaticMeshComponent
            local parent = StaticFindObject(SHAPE_MAT)
            if not valid(parent) then pcall(function() parent = LoadAsset(SHAPE_MAT) end) end
            local mid = smc:CreateDynamicMaterialInstance(0, parent)
            mid:SetVectorParameterValue(FName("Color"), PURPLE)
        end)
    end
    -- and a soft purple light riding on it
    pcall(function()
        local light = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.PointLight"), at, { Pitch = 0, Yaw = 0, Roll = 0 })
        local lc = light.PointLightComponent or light.LightComponent
        lc:SetMobility(2)
        lc:SetLightColor(PURPLE, true)
        lc:SetIntensity(CFG.DISC_LIGHT or 2500)
        pcall(function() lc:SetAttenuationRadius(420) end)
        light:K2_AttachToActor(a, FName("None"), 2, 1, 1, false)
    end)
    return a
end
CAST.baller = function(i, p, pc, pawn, pressed)
    if not pressed or (p.discAt or 0) > os.clock() then return end
    local me = locOf(pawn)
    if not me then return end
    if not spend(p, 2) then wlog("P%d: not enough concentration", i) return end
    p.discAt = os.clock() + 0.8
    local fx0, fy0 = camDir(pc)
    local target = aimedNPC(pc, pawn, CFG.DISC_RANGE or 3000)
    local pos = { X = me.X + fx0 * 140, Y = me.Y + fy0 * 140, Z = me.Z - 50 }
    local disc = spawnDisc(pos)
    if not disc then wlog("P%d Super Baller Disc: couldn't make the disc", i) return end
    pcall(arcTo, pawn, disc, 0.35)
    local skip = playerKeys()
    local done = {}                      -- people it already latched on to
    local bowled = {}                    -- key -> time last bowled
    local hx, hy = fx0, fy0
    local carry, bounces, spin, t0, arcAt = nil, 0, 0, os.clock(), 0
    local speed = CFG.DISC_SPEED or 1500
    local function nextTarget(from)
        local best, bd = nil, CFG.DISC_SWITCH_RADIUS or 1500
        for _, n in ipairs(npcList()) do
            local k = valid(n) and OK.keyOf(n)
            if k and not skip[k] and not done[k] and not (state.deadChar and state.deadChar(n)) then
                local l = locOf(n)
                local d = l and dist(l, from)
                if d and d < bd and math.abs(l.Z - from.Z) < 500 then best, bd = n, d end
            end
        end
        return best
    end
    wlog("P%d Super Baller Disc: off%s", i, target and (" at " .. OK.nameOf(target)) or "")
    addJob("disc", function(dt2)
        dt2 = dt2 or 0.03
        local now = os.clock()
        if now - t0 > 12 or not valid(disc) then return false end
        spin = (spin + dt2 * 900) % 360
        if CFG.DISC_BALL then   -- rolls along the way it's going
            pcall(function() disc:K2_SetActorRotation({ Pitch = 0, Yaw = math.deg(math.atan(hy, hx)) + 90, Roll = -spin * 0.5 }, false) end)
        else
            pcall(function() disc:K2_SetActorRotation({ Pitch = 0, Yaw = spin, Roll = 0 }, false) end)
        end
        if carry then
            -- dragging: keep going the same way, the person stuck to the disc
            carry.t = carry.t + dt2
            pos.X, pos.Y = pos.X + hx * speed * 0.55 * dt2, pos.Y + hy * speed * 0.55 * dt2
            moveTo(disc, pos)
            if valid(carry.n) then moveTo(carry.n, { X = pos.X, Y = pos.Y, Z = pos.Z + 100 }) end
            if now >= arcAt and valid(carry.n) then arcAt = now + 0.3; pcall(link, disc, carry.n, 0.3, "Super Baller Disc") end
            -- bowling: everyone it passes gets knocked flying
            for _, n in ipairs(npcList()) do
                local k = valid(n) and OK.keyOf(n)
                if k and not skip[k] and k ~= carry.k and (bowled[k] or 0) < now - 1.0 then
                    local l = locOf(n)
                    if l and dist(l, pos) < (CFG.DISC_BOWL_RADIUS or 260) then
                        bowled[k] = now
                        local dx, dy = l.X - pos.X, l.Y - pos.Y
                        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                        fling(n, { X = (dx / d + hx) * 700, Y = (dy / d + hy) * 700, Z = 650 }, false)
                        hurt(n, (CFG.DISC_DAMAGE or 35) * 0.5, pawn)
                    end
                end
            end
            if carry.t >= (CFG.DISC_DRAG_SECONDS or 1.0) or not valid(carry.n) then
                -- let go: fling them on, then bounce to the next one
                if valid(carry.n) then
                    pcall(function() subObj(carry.n, "CharacterMovement"):SetMovementMode(1, 0) end)
                    fling(carry.n, { X = hx * 1200, Y = hy * 1200, Z = 900 }, false)
                    hurt(carry.n, (CFG.DISC_DAMAGE or 35) * (1 + 0.25 * bounces), pawn)
                end
                carry = nil
                bounces = bounces + 1
                if bounces >= (CFG.DISC_BOUNCES or 5) then return false end
                target = nextTarget(pos)
                if not target then return false end
            end
            return true
        end
        -- skimming to the target (or straight on, picking up anyone it reaches)
        if target and (not valid(target) or (state.deadChar and state.deadChar(target))) then target = nextTarget(pos) end
        local tl = target and locOf(target)
        if tl then
            local dx, dy = tl.X - pos.X, tl.Y - pos.Y
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            hx, hy = dx / d, dy / d
            pos.Z = pos.Z + ((tl.Z - 70) - pos.Z) * math.min(1, dt2 * 6)
            if d < 110 then
                local k = OK.keyOf(target)
                done[k] = true
                carry = { n = target, k = k, t = 0 }
                pcall(function() subObj(target, "CharacterMovement"):DisableMovement() end)
                mark(target, "Super Baller Disc", 2)
                return true
            end
        else
            target = nextTarget(pos)
            if target and dist(locOf(target) or pos, pos) > 500 and now - t0 > 0.3 then target = nil end
        end
        pos.X, pos.Y = pos.X + hx * speed * dt2, pos.Y + hy * speed * dt2
        moveTo(disc, pos)
        return now - t0 < (target and 12 or 3)
    end, function() destroy(disc) end)
end

------------------------------------------------------------------------------------------
-- SCARED TO THE BONE (Free Fear, close up): a person freezes in terror for a beat, then is a
-- skeleton for good - the game's own skeleton model - drops their gun and runs. Anyone who sees
-- a skeleton run by panics too. A dot of concentration each, and the alert jumps. Before long
-- the skeleton falls apart, and its brain (the game's brain pickup) pops out: walk into it for
-- concentration. Robots and bosses are never turned or killed - they're only scared.
------------------------------------------------------------------------------------------
;(function()
    local MACH = { "Turret", "Robot", "PowerSuit", "Powersuit", "Mech", "Sentry", "Drone", "Tank", "Armquist", "Roboprez", "RoboPrez", "Boss", "Silhouette" }
    local function machineOrBoss(n)
        local nm = ""
        pcall(function() nm = OK.nameOf(n:GetClass()) or "" end)
        if nm == "" then nm = OK.nameOf(n) or "" end
        for _, w in ipairs(MACH) do if nm:find(w, 1, true) then return true end end
        return false
    end
    state.fearIsMachine = machineOrBoss
    local bones, brains, panicked = {}, {}, {}
    local BRAIN = "/Game/Meshes/Items/PickupBrain_skeletal_mesh.PickupBrain_skeletal_mesh"
    if state.bankAdd then pcall(state.bankAdd, BRAIN) end
    local GUNWORDS = { "Weapon", "Gun", "Rifle", "Pistol", "Shotgun", "Bazooka", "Tommy", "Launcher", "Revolver" }
    local function dropGuns(n)
        pcall(function()
            local out = {}
            n:GetAttachedActors(out)
            for _, a in ipairs(out) do
                local v = a
                if type(a) == "userdata" and not valid(a) then pcall(function() v = a:get() end) end
                if valid(v) then
                    local an = OK.nameOf(v) or ""
                    for _, w in ipairs(GUNWORDS) do if an:find(w, 1, true) then pcall(function() v:K2_DestroyActor() end); break end end
                end
            end
        end)
    end
    local function alertJump(by)
        if CFG.FEAR_BONE_ALERT == false then return end
        pcall(function()
            local m = FindFirstOf("GameStateBase"):GetAlertSystemManager()
            local v = m.m_fResponseValue
            if type(v) ~= "number" then return end
            local nv = v + (CFG.FEAR_BONE_ALERT or 60)
            m.m_fResponseValue = nv
            pcall(function() local pv = m.m_fPotentialResponseValue; if type(pv) == "number" then m.m_fPotentialResponseValue = math.max(pv, nv) end end)
            pcall(function() m:ResetDecay() end)
        end)
    end
    local function scare(n, from, seconds)
        if not valid(n) or (state.deadChar and state.deadChar(n)) or isLimp(n) then return end
        makeCoward(n)
        mark(n, "Free Fear", seconds)
        if from then pcall(runAway, n, from, seconds) end
    end
    -- the person turns: frozen in terror for a beat, then bones
    state.fearBone = function(n, i, p, pawn)
        if not valid(n) or machineOrBoss(n) then return false end
        local k = OK.keyOf(n)
        if bones[k] then return true end
        if not spend(p, CFG.FEAR_BONE_COST or 1) then
            if not p.boneBrokeLogged then p.boneBrokeLogged = true; wlog("P%d Free Fear: no concentration left for skeletons - they just run", i) end
            return false
        end
        local now = os.clock()
        bones[k] = { n = n, by = pawn, t0 = now, dieAt = now + (CFG.FEAR_BONE_LIFE or 20) + math.random() * (CFG.FEAR_BONE_LIFE_EXTRA or 10), spreadAt = now + 1.5 }
        pcall(function() n.CharacterMovement:StopMovementImmediately() end)
        pcall(function() n.CharacterMovement:DisableMovement() end)
        pcall(function() n:GetController().BrainComponent:StopLogic("Scared stiff") end)
        if state.playFx then pcall(state.playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtract_ripple_chargeUp.PFX_BrainExtract_ripple_chargeUp", locOf(n), 0.8) end
        alertJump(pawn)
        after(CFG.FEAR_BONE_FREEZE or 0.9, function()
            if not valid(n) or (state.deadChar and state.deadChar(n)) then bones[k] = nil; return end
            local okS = state.glowSkeleton and state.glowSkeleton(n, CFG.FEAR_BONE_COLOR or { R = 0.95, G = 0.9, B = 0.75 }, nil)
            if not okS then bones[k] = nil end
            dropGuns(n)
            pcall(function() n.CharacterMovement:SetMovementMode(1, 0) end)
            pcall(function() n:GetController().BrainComponent:RestartLogic() end)
            scare(n, valid(pawn) and locOf(pawn) or nil, 60)
        end)
        if not state.boneLogged then state.boneLogged = true; wlog("Free Fear: %s scared to the bone", OK.shortName(n) or "?") end
        return true
    end
    -- the brain: the game's pickup model, popped up out of the bones; walk into it
    local function popBrain(at, by)
        local sk = StaticFindObject(BRAIN)
        if not valid(sk) then pcall(function() LoadAsset(BRAIN) end); sk = StaticFindObject(BRAIN) end
        if not valid(sk) then return end
        local a = nil
        pcall(function() a = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.SkeletalMeshActor"), at, { Pitch = 0, Yaw = math.random(0, 359), Roll = 0 }) end)
        if not valid(a) then return end
        pcall(function()
            local c = a.SkeletalMeshComponent
            c:SetMobility(2)
            c:SetSkeletalMesh(sk, true)
            c:SetCollisionEnabled(0)
            a:SetActorEnableCollision(false)
            a:SetActorScale3D({ X = CFG.FEAR_BRAIN_SIZE or 1.6, Y = CFG.FEAR_BRAIN_SIZE or 1.6, Z = CFG.FEAR_BRAIN_SIZE or 1.6 })
        end)
        brains[#brains + 1] = { a = a, base = { X = at.X, Y = at.Y, Z = at.Z }, t0 = os.clock() }
    end
    OK.addTickJob("fearBones", 0.05, function()
        local now = os.clock()
        -- the skeletons: panic spreads; in time they fall apart
        for k, b in pairs(bones) do
            if not valid(b.n) then bones[k] = nil
            elseif now >= b.dieAt or (state.deadChar and state.deadChar(b.n)) then
                bones[k] = nil
                local l = locOf(b.n)
                pcall(kill, b.n, b.by)
                pcall(goLimp, b.n)
                if l and state.playFx then pcall(state.playFx, "/Game/VFX/CutScenes/Generic/Car/PFX_WheelFrontDust.PFX_WheelFrontDust", l, 2.5) end
                if l then popBrain({ X = l.X, Y = l.Y, Z = l.Z + 40 }, b.by) end
                local nn = b.n
                after(CFG.FEAR_BONE_LINGER or 15, function() if valid(nn) then pcall(function() nn:SetActorHiddenInGame(true) end); pcall(function() nn:SetActorEnableCollision(false) end) end end)
            elseif now >= b.spreadAt and CFG.FEAR_BONE_SPREAD ~= false then
                b.spreadAt = now + 0.5
                local l = locOf(b.n)
                if l then
                    local reach = (CFG.FEAR_BONE_SPREAD_REACH or 1200) ^ 2
                    for _, o in ipairs(npcList()) do
                        local ok2 = OK.keyOf(o)
                        if valid(o) and not bones[ok2] and now >= (panicked[ok2] or 0) then
                            local ol = locOf(o)
                            if ol and (ol.X - l.X) ^ 2 + (ol.Y - l.Y) ^ 2 < reach and math.abs(ol.Z - l.Z) < 400 then
                                panicked[ok2] = now + (CFG.FEAR_SECONDS or 10)
                                local seated = false
                                pcall(function() local par = o:GetAttachParentActor(); if valid(par) then local pn = OK.nameOf(par); seated = pn:find("Vehicle", 1, true) or pn:find("Car", 1, true) or pn:find("Truck", 1, true) end end)
                                if not seated then scare(o, l, CFG.FEAR_SECONDS or 10) end
                            end
                        end
                    end
                end
            end
        end
        -- the brains: rise, bob, and go to whoever walks into them
        for bi = #brains, 1, -1 do
            local br = brains[bi]
            local t = now - br.t0
            if not valid(br.a) or t > (CFG.FEAR_BRAIN_SECONDS or 25) then
                if valid(br.a) then pcall(function() br.a:K2_DestroyActor() end) end
                table.remove(brains, bi)
            else
                local z = br.base.Z + math.min(1, t / 0.6) * 90 + math.sin(t * 3) * 12
                pcall(function() br.a:K2_SetActorLocationAndRotation({ X = br.base.X, Y = br.base.Y, Z = z }, { Pitch = 0, Yaw = (t * 90) % 360, Roll = 0 }, false, {}, true) end)
                if t > 0.6 then
                    for pi, pc in ipairs(controllers()) do
                        local pw = nil
                        pcall(function() pw = pc.Pawn end)
                        local pl = valid(pw) and locOf(pw)
                        if pl and (pl.X - br.base.X) ^ 2 + (pl.Y - br.base.Y) ^ 2 < (CFG.FEAR_BRAIN_REACH or 220) ^ 2 and math.abs(pl.Z - z) < 300 then
                            local pp = P[pi]
                            pp.pool = math.min(1, (pp.pool or 1) + (CFG.FEAR_BRAIN_GIVE or 1) * DOT)
                            if state.playFx then pcall(state.playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtractPSI_Explode.PFX_BrainExtractPSI_Explode", { X = br.base.X, Y = br.base.Y, Z = z }, 0.5) end
                            pcall(function() br.a:K2_DestroyActor() end)
                            table.remove(brains, bi)
                            wlog("P%d picked up a brain", pi)
                            break
                        end
                    end
                end
            end
        end
    end)
    OK.onWorldChange(function() bones, brains, panicked = {}, {}, {} end)
end)()

------------------------------------------------------------------------------------------
-- Free Fear: everyone in front of you panics and runs, soldiers and agents included
CAST.freefear = function(i, p, pc, pawn, pressed)
    if not pressed then return end
    if (p.fearAt or 0) > os.clock() then return end
    p.fearAt = os.clock() + 1.0                        -- free, but not every frame
    pcall(coneWave, pc, pawn, CFG.FREE_RANGE, 0.5, { R = 0.6, G = 0.05, B = 0.1, A = 1 })
    local hit = cone(pc, pawn, CFG.FREE_RANGE, 0.5)
    local flashed = mindFlash(i, p, pawn)
    if #hit == 0 then if not flashed then wlog("P%d Free Fear: nobody in front of you", i) end return end
    for _, e in ipairs(hit) do
        local n = e.n
        -- (drivers and passengers stay put: Mind Flash throws them out)
        local seated = false
        pcall(function()
            local par = n:GetAttachParentActor()
            if valid(par) then local pn = OK.nameOf(par); seated = pn:find("Vehicle", 1, true) or pn:find("Car", 1, true) or pn:find("Truck", 1, true) end
        end)
        -- (close enough and a dot to spare: scared to the bone - see below)
        local boned = false
        if not seated and state.fearBone and e.d and e.d <= (CFG.FEAR_BONE_RANGE or 800) then
            local okB, r = pcall(state.fearBone, n, i, p, pawn)
            boned = okB and r == true
        end
        if not seated and not boned then
        makeCoward(n)
        mark(n, "Free Fear", CFG.FEAR_SECONDS)
        -- really run: away from Crypto, with the game's own scared run (not the crouch)
        local me, nl = state.wLocOf and state.wLocOf(pawn), state.wLocOf and state.wLocOf(n)
        if me and nl then
            local dx, dy = nl.X - me.X, nl.Y - me.Y
            local d = math.max(1, math.sqrt(dx * dx + dy * dy))
            local goal = { X = nl.X + dx / d * 2500, Y = nl.Y + dy / d * 2500, Z = nl.Z }
            pcall(function() StaticFindObject("/Script/AIModule.Default__AIBlueprintHelperLibrary"):SimpleMoveToLocation(n:GetController(), goal) end)
            runAway(n, me, CFG.FEAR_SECONDS or 8)
        end
        local female = OK.nameOf(n):find("Female") ~= nil
        local runPath = female and "/Game/Animation/Characters/_human_animations/female/Alert/F_alert_run_0" .. math.random(1, 4) .. ".F_alert_run_0"
            or "/Game/Animation/Characters/_human_animations/male/alert/M_alert_run_0" .. math.random(1, 4) .. ".M_alert_run_0"
        local num = runPath:match("_0(%d)%.")
        runPath = runPath .. num
        local anim = StaticFindObject(runPath)
        if not valid(anim) then pcall(function() LoadAsset(runPath) end); anim = StaticFindObject(runPath) end
        if valid(anim) and CFG.FEAR_RUN_ANIM ~= false and state.wAnimFits and state.wAnimFits(n, anim) then pcall(function() n.Mesh:PlayAnimation(anim, true) end) end
        if not state.fearAnimLogged then state.fearAnimLogged = true; wlog("Free Fear: run animation %s", valid(anim) and OK.shortName(anim) or ("not found: " .. runPath)) end
        -- the fear wears off: their AI starts over, their own animations back (back to normal)
        after(CFG.FEAR_SECONDS, function()
            if valid(n) and not (state.deadChar and state.deadChar(n)) and not isLimp(n) then
                pcall(function() n.Mesh:SetAnimationMode(0) end)
                pcall(function() n:GetController().BrainComponent:RestartLogic() end)
            end
        end)
        end
    end
    wlog("P%d Free Fear: %d running scared", i, #hit)
end

------------------------------------------------------------------------------------------
-- Mutant Shockwave. Hold LT to charge (3 stages); let go: a ground wave rolls out from you
-- and throws everyone it reaches into the sky.
CAST.shockwave = function(i, p, pc, pawn, pressed, held, dt)
    if pressed then p.shock = { t = 0 } end
    local s = p.shock
    if not s then return end
    if held then
        s.t = math.min(1.5, s.t + dt)
        local stage = s.t < 0.5 and 1 or (s.t < 1.0 and 2 or 3)
        if stage ~= s.stage then
            s.stage = stage
            local me = locOf(pawn)
            if me then lightningRing(function() local l = locOf(pawn); return l and { X = l.X, Y = l.Y, Z = l.Z - 60 } end, 2 + stage, function() return 80 + stage * 40 end, 0.5, 0) end
        end
        p.powerLabel = "Mutant Shockwave  " .. string.rep("|", stage * 2) .. string.rep(".", 6 - stage * 2)
        return
    end
    p.shock, p.powerLabel = nil, nil
    local stage = s.stage or 1
    if not spend(p, stage == 3 and 3 or 2) then wlog("P%d: not enough concentration", i) return end
    local c = locOf(pawn)
    if not c then return end
    c = { X = c.X, Y = c.Y, Z = c.Z - 60 }
    local maxR = 500 + stage * 350
    local up = 700 + stage * 400
    local t0, done = os.clock(), {}
    local skip = playerKeys()
    lightningRing(function() return c end, 10, function(f) return 100 + f * maxR end, 0.6, 0)
    -- something you can see: a glowing psychic dome that swells out to the blast's edge,
    -- bigger and brighter with each charge stage
    -- the psi mutants' own wave, bigger each stage; the glowing dome only if it's missing
    local wave = playFx("mutantWave", { X = c.X, Y = c.Y, Z = c.Z + 40 }, (CFG.SHOCK_WAVE_SCALE or 1.0) * (0.7 + stage * 0.6))
    playSound("pulseSound", c, 1.0)
    -- the psi mutants' ground ring is an effect actor (BP_PSYPulse_Link, their pulse's "telegraph"),
    -- not a particle file: spawn it on the spot for a moment
    pcall(function()
        local cls = gameAsset("/Game/Blueprints/Weapon/PSI/BP_PSYPulse_Link.BP_PSYPulse_Link_C")
        if not cls then if not state.ringLogged then state.ringLogged = true; wlog("Shockwave ring: BP_PSYPulse_Link not found") end return end
        local ring = OK.getWorld():SpawnActor(cls, c, { Pitch = 0, Yaw = 0, Roll = 0 })
        if not valid(ring) then return end
        local k = (CFG.SHOCK_RING_SCALE or 1.0) * (0.8 + stage * 0.5)
        pcall(function() ring:SetActorScale3D({ X = k, Y = k, Z = k }) end)
        for _, f in ipairs({ "TriggerEffect", "StartEffect", "ActivateEffect", "Activate" }) do pcall(function() ring[f](ring) end) end
        pcall(function() ring:SetTargetLocation(c) end)
        if not state.ringLogged then state.ringLogged = true; wlog("Shockwave ring: BP_PSYPulse_Link spawned") end
        after(2.5, function() if valid(ring) then pcall(function() ring:K2_DestroyActor() end) end end)
    end)
    local dome = (not wave or CFG.SHOCK_DOME) and spawnSphere(c, 1.0, { R = 0.6, G = 0.15, B = 1.0, A = 1 }) or nil
    if dome then
        pcall(function()
            local holo = StaticFindObject(CFG.CLOAK_MATERIAL ~= "" and CFG.CLOAK_MATERIAL or "/Game/VFX/Materials/Meshes/M_Hologram_01.M_Hologram_01")
            if not valid(holo) then return end
            local smc = dome.StaticMeshComponent
            smc:SetCollisionEnabled(0)
            local mid = smc:CreateDynamicMaterialInstance(0, holo)
            local tint = stage == 3 and { R = 1.0, G = 0.2, B = 0.9, A = 1 } or (stage == 2 and { R = 0.7, G = 0.2, B = 1.0, A = 1 } or { R = 0.45, G = 0.3, B = 1.0, A = 1 })
            mid:SetScalarParameterValue(FName("Hologram_Opacity"), 0.35 + stage * 0.15)
            mid:SetScalarParameterValue(FName("HoloLine_Opacity"), 1.0)
            mid:SetScalarParameterValue(FName("Hologram_Emissive"), 10 + stage * 15)
            mid:SetVectorParameterValue(FName("Holo_TintColor"), tint)
            pcall(function() mid:SetVectorParameterValue(FName("Holo_BaseColor"), tint) end)
        end)
        local d0 = os.clock()
        addJob("shockDome", function()
            local f = (os.clock() - d0) / 0.6
            if f >= 1.15 or not valid(dome) then return false end
            scaleTo(dome, math.max(0.2, math.min(1, f)) * maxR / 50)
            return true
        end, function() destroy(dome) end)
    end
    addJob("shockwave", function()
        local r = math.min(maxR, (os.clock() - t0) / 0.6 * maxR)
        local function hitIt(a, car)
            local key = OK.keyOf(a)
            if done[key] or skip[key] then return end
            local l = locOf(a)
            if not l then return end
            local dx, dy = l.X - c.X, l.Y - c.Y
            local d = math.sqrt(dx * dx + dy * dy)
            if d > r or math.abs(l.Z - c.Z) > 400 then return end
            done[key] = true
            d = math.max(d, 1)
            fling(a, { X = dx / d * 300, Y = dy / d * 300, Z = car and up * 0.7 or up }, car)
            if not car then hurt(a, 15 + stage * 15, pawn) end
        end
        for _, a in ipairs(npcList()) do if valid(a) then hitIt(a, false) end end
        for _, v in ipairs(carList()) do if valid(v) then hitIt(v, true) end end
        return r < maxR
    end)
    local pf = psiClass("pulsefield")
    if pf then pcall(fireProjectile, pf, { X = c.X, Y = c.Y, Z = c.Z + 60 }, { X = c.X, Y = c.Y, Z = c.Z - 200 }, pawn) end
    -- what comes out of the psi mutants' grenade when it blows (not the grenade or its red
    -- warning circle): a psi grenade made right on the ground and set off at once
    pcall(function()
        local gcls = state.projClassFor and state.projClassFor("BP_ProjectilePsiGrenade_C", {}) or psiClass("psigrenade")
        if not valid(gcls) then return end
        for k = 1, stage do
            local at = { X = c.X, Y = c.Y, Z = c.Z + 20 }
            local g = OK.getWorld():SpawnActor(gcls, at, { Pitch = -90, Yaw = 0, Roll = 0 })
            if valid(g) then
                pcall(function() g:SetOwner(pawn) end)
                pcall(function() g.Instigator = pawn end)
                -- only the grenade's own body is hidden (its blast effects stay)
                pcall(function()
                    for _, m in ipairs(OK.arrayToList(g:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.MeshComponent")))) do
                        pcall(function() m:SetVisibility(false, false) end)
                    end
                end)
                local okE = pcall(function() g:OnProjectileExplosion(at, maxR) end)
                if not okE then pcall(function() g:FireProjectile(40, nil, { X = 0, Y = 0, Z = -1 }) end) end
                after(3.0, function() if valid(g) then pcall(function() g:K2_DestroyActor() end) end end)
                if not state.shockBlastLogged then state.shockBlastLogged = true; wlog("Shockwave: psi grenade blast %s", okE and "set off" or "dropped") end
            end
        end
    end)
    wlog("P%d Mutant Shockwave, stage %d%s", i, stage, pf and " (with the psi mutants' pulse field)" or "")
end

------------------------------------------------------------------------------------------
-- Chain Hysteria: the person you aim at goes berserk (switches sides and lashes out at
-- whoever is nearest); anyone they hurt goes berserk too
local berserk = {}
-- while anyone is berserk, the players are out of sight (the game's "invisible" state), so the
-- berserk ones go for each other instead of Crypto
local playersHidden = false
local function hidePlayersForHysteria(on)
    if not CFG.HYSTERIA_HIDES_PLAYERS or on == playersHidden then return end
    playersHidden = on
    if not on and state.trIgnore == "On" then return end
    for _, pc in ipairs(controllers()) do
        local pw = getPawn(pc)
        if valid(pw) then
            local inv = OK.stat(pw, "m_pIsInvisibleStat")
            if inv then
                pcall(function() inv:SetValue(on, true, true, false) end)
                pcall(function() inv:SetValue(on) end)
                pcall(function() inv.m_bValue = on end)
            end
            local ai = subObj(pw, "m_pAITargetComponent")
            if ai then if on then pcall(function() ai:Deactivate() end) else pcall(function() ai:Activate(true) end) end end
        end
    end
end
OK.onWorldChange(function() berserk = {}; playersHidden = false end)
if state.bankAdd then
    state.bankAdd(CFG.HYSTERIA_SWING or "/Game/Animation/Characters/_human_animations/male/pistol_01/M_pistol_aim_melee_close.M_pistol_aim_melee_close")
    -- (the women's skeleton can't play the men's swing: their closest move, a shove forward)
    state.bankAdd(CFG.HYSTERIA_SWING_F or "/Game/Animation/Characters/_human_animations/female/generic_actions/F_bump_F_01.F_bump_F_01")
    state.bankAdd("/Game/Blueprints/Behaviour/BehaviorTrees/Civilian/BT_Civilian_SimpleAttack.BT_Civilian_SimpleAttack")
    for _, k in ipairs({ "cop", "farmer", "farmerswife", "majestic", "psimutant", "ruralfemale", "scientist", "soldier" }) do
        state.bankAdd("/Game/Audio/Cues/VO/v_behav_zapped_" .. k .. "_cue.v_behav_zapped_" .. k .. "_cue")
    end
    for _, k in ipairs({ "cop", "farmer", "female", "majestic", "psimutant", "scientist", "soldier" }) do
        state.bankAdd("/Game/Audio/Cues/VO/v_behav_zappedend_" .. k .. "_cue.v_behav_zappedend_" .. k .. "_cue")
    end
end
local function goBerserk(n, by, depth)
    local key = OK.keyOf(n)
    if berserk[key] then return end
    -- never on the dead or on a limp (ragdoll) body: animating those crashed the game
    if not valid(n) or (state.deadChar and state.deadChar(n)) or isLimp(n) then return end
    local hp0 = OK.healthRatio(n)
    if type(hp0) == "number" and hp0 <= 0.01 then return end
    local count = 0
    for _ in pairs(berserk) do count = count + 1 end
    if count >= CFG.HYSTERIA_MAX then return end
    local okF, f = pcall(function() return n.m_faction end)
    local vals = {}
    pcall(function() vals = state.factionValues() or {} end)
    if okF and f ~= nil and #vals > 1 then
        -- a random side other than their own, so berserk people turn on each other too
        local pick = f
        for _ = 1, 8 do pick = vals[math.random(#vals)]; if pick ~= f then break end end
        pcall(function() n.m_faction = pick end)
    end
    -- (TEST) a real gun handed out first, when the Test tab asks for it
    if state.hystGunHook then pcall(state.hystGunHook, n) end
    -- unarmed people brawl (run at someone and swing); armed ones fight with their guns
    local armed = false
    pcall(function()
        local em = n.m_pEquipmentManagerComponent
        if em and (em.m_aWeaponList:GetArrayNum() > 0 or em.m_apCurrentlyEquipWeapons:GetArrayNum() > 0) then armed = true end
    end)
    local brawl = CFG.HYSTERIA_BRAWL or (not armed and CFG.HYSTERIA_BRAWL_UNARMED ~= false)
    -- (TEST) unarmed people pull a pistol: they still brawl up close, and shoot the cop pistol's
    -- own shot at whoever they're after from further away (once the cop pistol is collected)
    local pistol = nil
    local person = false
    pcall(function() local cn = OK.nameOf(n:GetClass()); person = cn:find("/Humanoids/", 1, true) ~= nil or cn:find("BP_Character_", 1, true) ~= nil end)
    if OK.nameOf(n):find("Animal", 1, true) then person = false end
    -- (off unless asked for: they shot with no pistol in their hand)
    if not armed and person and CFG.HYSTERIA_PISTOL == true and state.npcGuns then
        for _, nm in ipairs(CFG.HYSTERIA_PISTOL_GUNS or { "BP_Weapon_CopPistol", "BP_Weapon_EnemyCopPistol", "BP_Weapon_EnemyMajesticRevolver" }) do
            if state.npcGuns[nm] and state.npcGuns[nm].proj then pistol = state.npcGuns[nm]; break end
        end
        if not pistol then for nm, g in pairs(state.npcGuns) do
            if g.proj and nm:lower():find("pistol", 1, true) and not nm:find("AlienTech", 1, true) then pistol = g; break end
        end end
        if not state.hystPistolLogged then state.hystPistolLogged = true; wlog("Riot Hysteria: unarmed people's pistol %s", pistol and "found" or "not collected yet") end
    end
    hidePlayersForHysteria(true)
    setOutline(n, true)
    mark(n, "Riot Hysteria", 8)
    -- their own AI off while berserk (unarmed people only ran away), back on afterwards
    if brawl then pcall(function() n:GetController().BrainComponent:StopLogic("Berserk") end) end
    berserk[key] = { n = n, f = okF and f or nil }
    local t0, nextHit = os.clock(), 0.4
    local lastV = nil
    addJob("berserk", function()
        local now = os.clock() - t0
        if not valid(n) or (state.deadChar and state.deadChar(n)) then return false end
        if now >= nextHit then
            nextHit = now + 0.9
            local c = locOf(n)
            local skip = playerKeys()
            skip[key] = true
            local v = c and nearestNPC(c, 900, skip)
            if v then
                link(n, v, 0.3, "Riot Hysteria")
                -- close the gap first; the swing only when they're within reach (they swung at
                -- the air from metres away)
                local vl, nl2 = locOf(v), locOf(n)
                local gap = (vl and nl2) and dist(vl, nl2) or 9999
                local reach = CFG.HYSTERIA_REACH or 170
                if pistol and gap > reach and gap < 1500 and math.random() < 0.7 then pcall(function()
                    local cls = StaticFindObject(pistol.proj)
                    local nl3, vl3 = locOf(n), locOf(v)
                    if valid(cls) and nl3 and vl3 then
                        -- (from a step in front of them, toward whoever they shoot: from inside their
                        -- own body the shot hit themselves)
                        local ddx, ddy = vl3.X - nl3.X, vl3.Y - nl3.Y
                        local dd = math.max(1, math.sqrt(ddx * ddx + ddy * ddy))
                        local from = { X = nl3.X + ddx / dd * 90, Y = nl3.Y + ddy / dd * 90, Z = nl3.Z + 60 }
                        local to = { X = vl3.X + math.random(-40, 40), Y = vl3.Y + math.random(-40, 40), Z = vl3.Z + 40 }
                        fireProjectile(cls, from, to, n, state.gunProjSpeed and state.gunProjSpeed(cls, pistol.proj) or 4000, 0)
                        if pistol.sound then playSound(pistol.sound, from, 0.6) end
                    end
                end) end
                if brawl and gap > reach and not (pistol and gap < 900) then pcall(function()
                    runAway(n, { X = nl2.X - (vl.X - nl2.X), Y = nl2.Y - (vl.Y - nl2.Y), Z = nl2.Z }, 0.6)
                end) end
                local mp = CFG.HYSTERIA_SWING or "/Game/Animation/Characters/_human_animations/male/pistol_01/M_pistol_aim_melee_close.M_pistol_aim_melee_close"
                local swing = brawl and StaticFindObject(mp) or nil
                if brawl and not (valid(swing) and animFits(n, swing)) then
                    local f2 = StaticFindObject(CFG.HYSTERIA_SWING_F or "/Game/Animation/Characters/_human_animations/female/generic_actions/F_bump_F_01.F_bump_F_01")
                    if valid(f2) and animFits(n, f2) then swing = f2 end
                end
                -- (no loading in a map: the swing is loaded in the main menu)
                local alive = function(a) return valid(a) and not (state.deadChar and state.deadChar(a)) and not isLimp(a) end
                state.swinging = state.swinging or {}
                local inReach = gap <= reach
                local male = StaticFindObject(mp)
                if brawl and CFG.BORROW_MOVES ~= false and valid(male) then swing = male end
                -- (the brawl move: the civilians' own attack routine (default), the pistol swing,
                -- or none; the punch lands either way)
                local style = CFG.HYSTERIA_STYLE or "own"
                if style ~= "swing" then swing = nil end
                if brawl and style == "own" and valid(n) and not isLimp(n) and not (state.deadChar and state.deadChar(n)) and v ~= lastV then
                    lastV = v
                    pcall(function()
                        local tree = StaticFindObject("/Game/Blueprints/Behaviour/BehaviorTrees/Civilian/BT_Civilian_SimpleAttack.BT_Civilian_SimpleAttack")
                        local c = n:GetController()
                        if valid(tree) and valid(c) then
                            c:RunBehaviorTree(tree)
                            local bb = state.bbOf(c)
                            for _, k2 in ipairs({ "AttackTarget", "Target", "TargetActor", "EnemyActor" }) do pcall(function() bb:SetValueAsObject(FName(k2), v) end) end
                            pcall(function() bb:SetValueAsObject(FName("SelfActor"), n) end)
                            if not state.hystOwnLogged then state.hystOwnLogged = true; wlog("Riot Hysteria: the civilians' own attack routine on %s", OK.shortName(n:GetClass()) or "?") end
                        elseif not state.hystOwnMiss then state.hystOwnMiss = true; wlog("Riot Hysteria: the civilians' attack routine isn't loaded") end
                    end)
                end
                if brawl and inReach and valid(swing) and alive(n) and not state.swinging[key] and (animFits(n, swing) or CFG.BORROW_MOVES ~= false) then
                    state.swinging[key] = true
                    pcall(state.borrowAnim, n, swing, 0.6, false)
                    after(0.6, function()
                        state.swinging[key] = nil
                        if valid(n) then
                            if alive(n) then pcall(function() n.Mesh:SetAnimationMode(0) end) end
                        end
                    end)
                end
                if not state.swingLogged then state.swingLogged = true; wlog("Riot Hysteria: melee swing %s", valid(swing) and "on" or "not found") end
                -- a punch when it lands (in reach), never a killing blow: nobody drops below a
                -- third of their health from the brawling
                if inReach or not brawl then
                    local hv = OK.healthRatio(v)
                    if type(hv) == "number" and hv > (CFG.HYSTERIA_FLOOR or 0.35) then
                        pcall(function() OK.setRatio(OK.stat(v, "m_pHealthStat"), math.max(CFG.HYSTERIA_FLOOR or 0.35, hv - (CFG.HYSTERIA_HIT_SHARE or 0.06))) end)
                    end
                end
                if depth < 4 and valid(v) and not (state.deadChar and state.deadChar(v)) then goBerserk(v, by, depth + 1) end
            end
        end
        return now < 8
    end, function()
        if valid(n) then
            setOutline(n, false)
            if brawl then pcall(function() n:GetController().BrainComponent:RestartLogic() end) end
            if berserk[key] and berserk[key].f ~= nil then pcall(function() n.m_faction = berserk[key].f end) end
        end
        berserk[key] = nil
        if next(berserk) == nil then hidePlayersForHysteria(false) end
    end)
end
CAST.hysteria = function(i, p, pc, pawn, pressed)
    if not pressed then return end
    local n = aimedNPC(pc, pawn, 1600)
    if not n then wlog("P%d Chain Hysteria: nobody in front of you", i) return end
    if not spend(p, 2) then wlog("P%d: not enough concentration", i) return end
    link(pawn, n, 2.0, "Riot Hysteria")
    goBerserk(n, pawn, 0)
    wlog("P%d Chain Hysteria on %s", i, OK.nameOf(n))
end

------------------------------------------------------------------------------------------
-- Body Snatch: LT on someone: you take their body (the game's own Holobob disguise of
-- them) and they vanish. It drains concentration; LT again (or running dry) jumps out, and
-- they drop out next to you.
local HOLOBOB = "/Game/Blueprints/MentalAbilities/BP_MentalAbility_Holobob.BP_MentalAbility_Holobob_C"
local function hideBody(n, hide)
    pcall(function() n:SetActorHiddenInGame(hide) end)
    pcall(function() n:SetActorEnableCollision(not hide) end)
    pcall(function() local ctl = n:GetController(); if hide then ctl.BrainComponent:StopLogic("Snatched") else ctl.BrainComponent:RestartLogic() end end)
end
local function unsnatch(i, p, pawn)
    local s = p.snatch
    p.snatch = nil
    if not s then return end
    if valid(s.n) then
        local me = pawn and locOf(pawn)
        if me then moveTo(s.n, { X = me.X + 120, Y = me.Y, Z = me.Z + 40 }) end
        hideBody(s.n, false)
        goLimp(s.n)
    end
    -- the snatched body's sprint off again
    if s.walk then pcall(function() local cm = subObj(pawn, "CharacterMovement"); if cm then cm.MaxWalkSpeed = cm.MaxWalkSpeed / s.walk end end) end
    p.powerLabel = nil
    pcall(function()
        local mental = subObj(pawn, "m_pMentalAbilityComponent")
        for _, ab in ipairs(state.p2Abilities(mental)) do
            if valid(ab) and OK.nameOf(ab):find("Holo") then pcall(function() ab:ForceStop() end) end
        end
    end)
    wlog("P%d Body Snatch: jumped out", i)
end
-- Body Snatch, the second game's way: you take their look, get healed up and run faster.
-- The disguise has its own health: it wears down over time, faster while you're wanted,
-- and hits you take come off it instead of you. When it's gone, you're out.
default("SNATCH_DISGUISE_SECONDS", 75)   -- how long a disguise lasts when nobody's after you
default("SNATCH_SEEN_SECONDS", 15)       -- ...and while you're wanted
default("SNATCH_HIT_COST", 2.0)          -- disguise lost per bit of health a hit would take
default("SNATCH_SPRINT", 1.5)            -- run speed while snatched
default("SNATCH_FULL_HEAL", true)
local function wantedLevel()
    local level = 0
    pcall(function() level = FindFirstOf("GameStateBase"):GetAlertSystemManager():GetCurrentResponseLevelIndex() end)
    return level or 0
end
CAST.bodysnatch = function(i, p, pc, pawn, pressed, held, dt)
    if p.snatch then
        if pressed then unsnatch(i, p, pawn) end
        return
    end
    if not pressed then return end
    local n = aimedNPC(pc, pawn, 1200)
    if not n then wlog("P%d Body Snatch: nobody in front of you", i) return end
    if not spend(p, 1) then wlog("P%d: not enough concentration", i) return end
    local cls = mentalClass(HOLOBOB)
    local mental = subObj(pawn, "m_pMentalAbilityComponent")
    local ok = cls and mental and pcall(function() mental:ActivateAbilityEffectOnTarget(cls, n) end)
    arcTo(pawn, n, 0.6)
    after(0.4, function() if valid(n) then hideBody(n, true) end end)
    local sn = { n = n, disguise = 1.0 }
    p.snatch = sn
    local hs = OK.stat(pawn, "m_pHealthStat")
    if CFG.SNATCH_FULL_HEAL ~= false and hs then pcall(function() OK.setRatio(hs, 1.0) end) end
    local cm = subObj(pawn, "CharacterMovement")
    if cm and (CFG.SNATCH_SPRINT or 1) ~= 1 then
        local f = CFG.SNATCH_SPRINT
        if pcall(function() cm.MaxWalkSpeed = cm.MaxWalkSpeed * f end) then sn.walk = f end
    end
    local lastHP = OK.healthRatio(pawn)
    local labelAt, checkAt, wanted = 0, 0, 0
    addJob("snatch", function(dt2)
        dt2 = dt2 or 0.03
        if p.snatch ~= sn then return false end
        if not (valid(pawn) and valid(n)) then unsnatch(i, p, pawn) return false end
        local now = os.clock()
        if now >= checkAt then checkAt = now + 0.5; wanted = wantedLevel() end
        local life = (wanted > 0) and (CFG.SNATCH_SEEN_SECONDS or 15) or (CFG.SNATCH_DISGUISE_SECONDS or 75)
        sn.disguise = sn.disguise - dt2 / life
        -- hits land on the disguise, not on you
        local hp = OK.healthRatio(pawn)
        if type(hp) == "number" and type(lastHP) == "number" and hp < lastHP - 0.001 then
            sn.disguise = sn.disguise - (lastHP - hp) * (CFG.SNATCH_HIT_COST or 2.0)
            if hs then pcall(function() OK.setRatio(hs, lastHP) end) end
            hp = lastHP
        end
        lastHP = hp
        if sn.disguise <= 0 then
            wlog("P%d Body Snatch: disguise worn out", i)
            unsnatch(i, p, pawn)
            return false
        end
        if now >= labelAt then
            labelAt = now + 0.2
            local bars = math.max(0, math.floor(sn.disguise * 10 + 0.5))
            p.powerLabel = "Disguise  " .. string.rep("|", bars) .. string.rep(".", 10 - bars) .. (wanted > 0 and "  (wanted!)" or "")
        end
        return true
    end)
    wlog("P%d Body Snatch on %s (look: %s, sprint x%.1f)", i, OK.nameOf(n), tostring(ok), sn.walk or 1)
end

------------------------------------------------------------------------------------------
-- Overload Mutation: the person you aim at glows, grows, sprints off in a panic... and
-- blows up a few seconds later
-- Overload Mutation: the target glows radioactive green like Rockwell's mutant cows, and when
-- they die (however that happens) they blow up like one.
local OVERLOAD_BOOMS = {   -- the game's own explosives, tried in order; the first loaded one is used
    -- the radioactive cow: its death is the green gas blast that hurts everyone near
    "/Game/Blueprints/Character/Animals/BP_Animal_Cow_Radioactive.BP_Animal_Cow_Radioactive_C",
    "/Game/Blueprints/Items/Destructibles_Explosives/BP_Item_Explosive_RadioactiveHaybale.BP_Item_Explosive_RadioactiveHaybale_C",
    "/Game/Blueprints/Items/Destructibles_Explosives/BP_Item_Explosive_RadioactiveHaystack.BP_Item_Explosive_RadioactiveHaystack_C",
    "/Game/Blueprints/Items/Destructibles_Explosives/BP_Item_Explosive_GasBottle.BP_Item_Explosive_GasBottle_C",
    "/Game/Blueprints/Items/Destructibles_Explosives/BP_Item_Explosive_OilBarrel.BP_Item_Explosive_OilBarrel_C",
}
-- load a blueprint class by its path (tries the asset, then the class)
local function loadClass(path)
    local cls = StaticFindObject(path)
    if valid(cls) then return cls end
    pcall(function() LoadAsset(path:gsub("_C$", "")) end)
    cls = StaticFindObject(path)
    if not valid(cls) then pcall(function() LoadAsset(path) end); cls = StaticFindObject(path) end
    return valid(cls) and cls or nil
end
state.loadClass = loadClass
local function gameExplosion(at, by, plain)
    -- (build 385: plain = an ordinary blast, no green cow or radioactive bale - Keaton: jets and
    -- the Duster "had cow explosion not normal human stuff")
    for k, path in ipairs(OVERLOAD_BOOMS) do
        if plain and k <= 3 then goto nextBoom end
        local cls = (k <= 3) and loadClass(path) or StaticFindObject(path)   -- the green ones are worth loading
        if valid(cls) then
            local ok, item = pcall(function() return OK.getWorld():SpawnActor(cls, at, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
            if ok and valid(item) then
                local hit = false
                pcall(function()
                    local dc = subObj(item, "m_pDamageComponent")
                    dc:ApplyAndReportDamage(item, 100000, by, by, StaticFindObject("/Script/Engine.DamageType"), true)
                    hit = true
                end)
                pcall(function() OK.getStatics():ApplyDamage(item, 100000, nil, by, StaticFindObject("/Script/Engine.DamageType")) end)
                if state.gameDamage then pcall(state.gameDamage, item, 100000, by) end
                -- set off its explosive part directly too (the bale only sat there before)
                pcall(function()
                    item:GetClass():ForEachProperty(function(pp)
                        local n = pp:GetFName():ToString()
                        local okV, v = pcall(function() return item[n] end)
                        if okV and valid(v) and OK.nameOf(v):find("Explosive") then
                            pcall(function() v:OnEventExplosion(false) end)
                            pcall(function() v:Explode() end)
                        end
                    end)
                end)
                if k == 1 then pcall(function() item:SetActorHiddenInGame(true) end) end   -- just the blast, not a cow
                -- whatever is left of it a moment later goes
                after(4.0, function() if valid(item) then pcall(function() item:K2_DestroyActor() end) end end)
                return path:match("([%w_]+)_C$")
            end
        end
        ::nextBoom::
    end
    return nil
end
local function radioactiveGlow(n)
    local light = nil
    pcall(function()
        local cls = StaticFindObject("/Script/Engine.PointLight")
        light = OK.getWorld():SpawnActor(cls, locOf(n), { Pitch = 0, Yaw = 0, Roll = 0 })
        local lc = light.PointLightComponent or light.LightComponent
        lc:SetMobility(2)
        lc:SetLightColor({ R = 0.35, G = 1.0, B = 0.2, A = 1 }, true)
        lc:SetIntensity(CFG.OVERLOAD_GLOW)
        pcall(function() lc:SetAttenuationRadius(350) end)
        light:K2_AttachToActor(n, FName("None"), 2, 1, 1, false)
    end)
    -- the cows' own green look, when a radioactive cow is around to borrow it from
    pcall(function()
        local cow = FindFirstOf("BP_Animal_Cow_Radioactive_C")
        if not valid(cow) then return end
        local cm = subObj(cow, "Mesh") or subObj(cow, "m_pSkeletonMesh")
        local mat = cm and cm:GetMaterial(0)
        if valid(mat) then
            local okN, cnt = pcall(function() return n.Mesh:GetNumMaterials() end)
            -- (their own materials are kept, to go back on when the glow ends)
            local own = {}
            for k = 0, (okN and cnt or 1) - 1 do
                pcall(function() own[k] = n.Mesh:GetMaterial(k) end)
                pcall(function() n.Mesh:SetMaterial(k, mat) end)
            end
            state.glowOwnMats = state.glowOwnMats or {}
            state.glowOwnMats[OK.keyOf(n)] = own
            if not state.cowLookLogged then state.cowLookLogged = true; wlog("Overload: borrowed the radioactive cow's look (%s)", OK.shortName(mat)) end
        end
    end)
    return light
end
-- The game's own skeleton models (the zap's and the Ion Detonator's deaths use them): loaded
-- in the main menu, so a body can turn into a glowing skeleton (Overload's green one)
CFG.SKELETON_MESHES = CFG.SKELETON_MESHES or {
    male = "/Game/Meshes/Characters/Skeleton_Models/Skeleton_male_skeletal_mesh.Skeleton_male_skeletal_mesh",
    female = "/Game/Meshes/Characters/Skeleton_Models/Skeleton_female_skeletal_mesh.Skeleton_female_skeletal_mesh",
}
if state.bankAdd then for _, sp in pairs(CFG.SKELETON_MESHES) do pcall(state.bankAdd, sp) end end
-- a body becomes a glowing skeleton of that colour; false if the model isn't loaded
state.glowSkeleton = function(n, col, seconds)
    if not valid(n) then return false end
    local female = OK.nameOf(n):find("Female", 1, true) ~= nil
    local sk = StaticFindObject(female and CFG.SKELETON_MESHES.female or CFG.SKELETON_MESHES.male)
    if not valid(sk) then
        if not state.skelMissLogged then state.skelMissLogged = true; wlog("Skeleton look: the skeleton model isn't loaded") end
        return false
    end
    local mesh = n.Mesh
    local ok = pcall(function() mesh:SetSkeletalMesh(sk, false) end)
    if not ok then return false end
    local holo = StaticFindObject("/Game/VFX/Materials/Meshes/M_Hologram_01.M_Hologram_01")
    if valid(holo) then
        local okN, cnt = pcall(function() return mesh:GetNumMaterials() end)
        for slot = 0, (okN and cnt or 1) - 1 do
            pcall(function() mesh:SetMaterial(slot, holo) end)
            local okD, mid = pcall(function() return mesh:CreateDynamicMaterialInstance(slot, holo, FName("None")) end)
            if okD and valid(mid) then
                local c = { R = col.R, G = col.G, B = col.B, A = 1 }
                pcall(function() mid:SetVectorParameterValue(FName("Holo_TintColor"), c) end)
                pcall(function() mid:SetScalarParameterValue(FName("Hologram_TintAmount"), 1.0) end)
                pcall(function() mid:SetScalarParameterValue(FName("Hologram_Opacity"), 0.9) end)
                pcall(function() mid:SetScalarParameterValue(FName("HoloLine_Opacity"), 0.3) end)
                pcall(function() mid:SetScalarParameterValue(FName("Hologram_Emissive"), CFG.SKELETON_GLOW or 6) end)
            end
        end
    end
    if not state.skelLogged then state.skelLogged = true; wlog("Skeleton look: %s turned into a glowing skeleton", OK.nameOf(n)) end
    -- gone after a while, like the bodies the game clears
    if seconds then after(seconds, function()
        if valid(n) then pcall(function() n:SetActorHiddenInGame(true) end); pcall(function() n:SetActorEnableCollision(false) end) end
    end) end
    return true
end
-- Overload on one person (from the power, or caught in another overload's blast: gen counts
-- the links of the chain)
state.overloaded = {}
OK.onWorldChange(function() state.overloaded = {} end)
state.overloadOn = function(i, pawn, n, gen)
    local overloaded, overloadOn = state.overloaded, state.overloadOn
    if not state.texMarkerAt then mark(n, "Overload Mutation", CFG.OVERLOAD_SECONDS) end   -- the crosshair picture replaces the words
    setOutline(n, true)
    local light = radioactiveGlow(n)
    -- they cower where they stand (no running off: the push made them slide), then go off
    -- after OVERLOAD_FUSE seconds
    local key = OK.keyOf(n)
    if CFG.OVERLOAD_RUN_TO_GROUP ~= false then
        -- (they run for the nearest group of people before they go off)
        local me = locOf(n)
        local best, bestN = nil, 1
        for _, m in ipairs(me and npcList() or {}) do
            local ml = valid(m) and OK.keyOf(m) ~= key and not isPlayerPawn(m) and locOf(m)
            if ml and dist(ml, me) < 3500 then
                local cnt = 0
                for _, o in ipairs(npcList()) do local ol = valid(o) and locOf(o); if ol and dist(ol, ml) < 600 then cnt = cnt + 1 end end
                if cnt > bestN then best, bestN = ml, cnt end
            end
        end
        if best then
            pcall(function() n:GetController().BrainComponent:StopLogic("Overload") end)
            pcall(function() n.CharacterMovement.MaxWalkSpeed = CFG.OVERLOAD_RUN_SPEED or 650 end)
            local goal = best
            local t0r = os.clock()
            local nextMove = 0
            addJob("overloadRun", function()
                if not valid(n) or (state.deadChar and state.deadChar(n)) or os.clock() - t0r > (CFG.OVERLOAD_SECONDS or 8) then return false end
                if os.clock() >= nextMove then
                    nextMove = os.clock() + 0.6
                    pcall(function() n:GetController():MoveToLocation(goal, 120, true, true, false, true, nil, true) end)
                end
                return true
            end)
            wlog("Overload Mutation: %s runs for a group of %d", OK.nameOf(n), bestN)
        else
            pcall(function() makeCoward(n) end)
            pcall(function() subObj(n, "CharacterMovement"):StopMovementImmediately() end)
            pcall(function() n:GetController():StopMovement() end)
        end
    else
        pcall(function() makeCoward(n) end)
        pcall(function() subObj(n, "CharacterMovement"):StopMovementImmediately() end)
        pcall(function() n:GetController():StopMovement() end)
    end
    if overloaded[key] then return end
    overloaded[key] = true
    local t0, lastAt, lateShown = os.clock(), nil, false
    addJob("overload", function()
        if not valid(n) then return false end
        local c = locOf(n)
        if c then lastAt = c end
        -- glowing until they die; then they go off like a mutant cow
        if state.deadChar and state.deadChar(n) then
            local at = lastAt or c
            if at then
                local fx = playFx("cowBlast", at, CFG.OVERLOAD_FX_SCALE or 1.6)
                playSound("boomSound", at, 1.0)
                local how = fx and "the radioactive cow's green blast" or gameExplosion(at, pawn)
                -- contagious: people the blast catches are overloaded too (a few, a few links deep)
                local caught = {}
                if CFG.OVERLOAD_CONTAGIOUS ~= false and (gen or 0) < (CFG.OVERLOAD_CHAIN_DEPTH or 3) then
                    local skip = playerKeys()
                    for _, m in ipairs(npcList()) do
                        local mk = valid(m) and OK.keyOf(m)
                        if mk and mk ~= key and not skip[mk] and not overloaded[mk] and #caught < (CFG.OVERLOAD_CHAIN_PER_BLAST or 4) then
                            local ml = locOf(m)
                            if ml and dist(ml, at) < CFG.OVERLOAD_RADIUS and math.random() < (CFG.OVERLOAD_CHAIN_CHANCE or 0.6) then caught[#caught + 1] = m end
                        end
                    end
                end
                local cnt = blast(at, pawn, CFG.OVERLOAD_RADIUS, key)
                for _, m in ipairs(caught) do
                    after(0.35 + math.random() * 0.4, function() if valid(m) then overloadOn(i, pawn, m, (gen or 0) + 1) end end)
                end
                wlog("Overload Mutation went off (%s): %d caught in it, %d overloaded by it (link %d)", how or "mod blast", cnt, #caught, gen or 0)
                -- blown up: a glowing green skeleton is left (as the Ion Detonator leaves a
                -- purple one), or, without the skeleton model, the body is gone
                local skel = false
                if CFG.OVERLOAD_SKELETON ~= false then
                    if valid(light) then pcall(function() light:K2_DestroyActor() end) end
                    pcall(function() setOutline(n, false) end)
                    if state.glowOwnMats then state.glowOwnMats[key] = nil end   -- (not put back on a skeleton)
                    skel = state.glowSkeleton(n, { R = 0.25, G = 1.0, B = 0.15 }, CFG.OVERLOAD_SKELETON_SECONDS or 12)
                end
                if not skel and CFG.OVERLOAD_BODY_GONE ~= false then
                    if valid(light) then pcall(function() light:K2_DestroyActor() end) end
                    pcall(function() setOutline(n, false) end)
                    after(0.12, function()
                        if not valid(n) then return end
                        pcall(function() n:SetActorHiddenInGame(true) end)
                        pcall(function() n:SetActorEnableCollision(false) end)
                        pcall(function() n.Mesh:SetSimulatePhysics(false) end)
                    end)
                end
            end
            return false
        end
        if os.clock() - t0 > (CFG.OVERLOAD_FUSE or 5) and not (state.deadChar and state.deadChar(n)) then
            -- the fuse runs out: they die, which sets off the blast (next frame)
            if state.gameDamage then pcall(state.gameDamage, n, 99999, pawn) end
            pcall(function() OK.setRatio(OK.stat(n, "m_pHealthStat"), 0) end)
        end
        if os.clock() - t0 > CFG.OVERLOAD_SECONDS then return false end   -- the glow fades after a while
        -- the game's own overhead "?" (the one people get when they're curious) above their
        -- head, turning into the "!" for the last moments before they blow, on every player's
        -- screen, instead of the word label
        local shown = false
        if c and state.texMarkerAt then
            local late = os.clock() - t0 > (CFG.OVERLOAD_FUSE or 5) - (CFG.OVERLOAD_BANG_SECONDS or 1.5)
            -- (the game's "?" / "!" are sprites whose sheet isn't loaded: they drew as white boxes;
            -- the prototype crosshairs are plain pictures, tinted the overload's green)
            -- (the last moments: the same green marker, bigger and brighter, not a second picture)
            -- the power's own icon (from the wheel) over their head; the prototype marker only
            -- if that can't be had
            -- (prototype crosshair 11 in the NumPad - viewer, in its own colours, the whole time)
            local icon = CFG.OVERLOAD_ICON_MARKER and powerTexture("Overload Mutation") or nil
            local pic = icon or (CFG.OVERLOAD_MARKER or "PLACEHOLDER_Crosshair_AnalProbe")
            local tag = late and "!" or "?"
            local tintM = nil
            for vi, vpc in ipairs(controllers()) do
                local id = "overload" .. key .. "_" .. vi
                if late and not lateShown then pcall(state.texMarkerHide, id .. "?") end
                local okM, made = pcall(state.texMarkerAt, id .. tag, vpc, pic,
                    { X = c.X, Y = c.Y, Z = c.Z + 120 }, (CFG.OVERLOAD_MARKER_SIZE or 56) * (late and 1.4 or 1),
                    tintM)
                if okM and made then shown = true end
            end
            if late then lateShown = true end
        end
        if not shown then mark(n, "Overload Mutation", 2) end
        return true
    end, function()
        if state.texMarkerHide then for vi = 1, 4 do for _, tg in ipairs({ "", "?", "!" }) do pcall(state.texMarkerHide, "overload" .. key .. "_" .. vi .. tg) end end end
        if valid(light) then pcall(function() light:K2_DestroyActor() end) end
        if valid(n) then setOutline(n, false) end
        -- their own look back (the green stayed on people after the glow)
        local own = state.glowOwnMats and state.glowOwnMats[key]
        if own and valid(n) then
            for k, m in pairs(own) do if valid(m) then pcall(function() n.Mesh:SetMaterial(k, m) end) end end
        end
        if state.glowOwnMats then state.glowOwnMats[key] = nil end
        overloaded[key] = nil
    end)
    wlog("P%d Overload Mutation on %s (glowing; blows up when they die)%s", i, OK.nameOf(n), (gen or 0) > 0 and (" [caught, link " .. gen .. "]") or "")
    -- (its picture marker replaces the word mark, so the mind-link look is asked for here)
    if (gen or 0) == 0 and state.mindLinkFor then pcall(state.mindLinkFor, n, "Overload Mutation") end
end
CAST.overload = function(i, p, pc, pawn, pressed)
    if not pressed then return end
    local n = aimedNPC(pc, pawn, 1600)
    if not n then wlog("P%d Overload Mutation: nobody in front of you", i) return end
    -- (never on a boss: it's a sure death for whoever has it)
    if state.isBossActor and state.isBossActor(n) and CFG.BOSS_POWER_CAP ~= false then wlog("P%d Overload Mutation: bosses can't be overloaded", i) return end
    -- (three quarters of the bar)
    if not spend(p, CFG.OVERLOAD_COST or 4.5) then wlog("P%d: not enough concentration", i) return end
    state.overloadOn(i, pawn, n, 0)
end

------------------------------------------------------------------------------------------
-- Cloak / Deflector. Tap LT: invisible for a while (enemies lose you). Hold LT: a lightning
-- dome: you take no damage and enemies shooting nearby get it reflected back. Drains while held.
local function setInvisible(pawn, on)
    local inv = OK.stat(pawn, "m_pIsInvisibleStat")
    if inv then
        pcall(function() inv:SetValue(on, true, true, false) end)
        pcall(function() inv:SetValue(on) end)
        pcall(function() inv.m_bValue = on end)
    end
    local ai = subObj(pawn, "m_pAITargetComponent")
    if ai then if on then pcall(function() ai:Deactivate() end) else pcall(function() ai:Activate(true) end) end end
    if not on then pcall(function() pawn.Mesh:SetVisibility(true, true) end) end
end
-- cloaked look, no blinking. With CFG.CLOAK_MATERIAL set (a see-through material from the
-- game, like the hologram one), Crypto wears it. Otherwise Crypto's body is drawn only in
-- your own view: you still see yourself, your partner and the people around you don't.
local cloakSaved = {}
local function cloakLook(pawn, on)
    local mesh = valid(pawn) and subObj(pawn, "Mesh")
    if not mesh then return end
    local key = OK.keyOf(pawn)
    -- (switched on twice without an off between, it took its own see-through copies for his
    -- real look, and coming back only his head showed: on again while on does nothing)
    if on and cloakSaved[key] then return end
    if on then
        local mat = nil
        if CFG.CLOAK_MATERIAL ~= "" then
            mat = StaticFindObject(CFG.CLOAK_MATERIAL)
            if not valid(mat) then mat = nil end
        end
        if mat then
            local saved = {}
            local okN, n = pcall(function() return mesh:GetNumMaterials() end)
            -- a plain texture, so the hologram doesn't show the texture it was made with (a chicken)
            local plain = StaticFindObject("/Engine/EngineResources/WhiteSquareTexture.WhiteSquareTexture")
            for k = 0, (okN and n or 1) - 1 do
                local okM, m = pcall(function() return mesh:GetMaterial(k) end)
                saved[k] = okM and m or nil
                -- Crypto's own colour texture, when his material says which it is
                local own = nil
                pcall(function()
                    local vals = m.TextureParameterValues
                    for j = 1, #vals do
                        local e = vals[j]
                        local nm = e.ParameterInfo.Name:ToString():lower()
                        if (nm:find("base") or nm:find("diff") or nm:find("albedo") or nm:find("color")) and not nm:find("normal") and not nm:find("mask") then
                            own = e.ParameterValue
                            break
                        end
                    end
                end)
                local okD, mid = pcall(function() return mesh:CreateDynamicMaterialInstance(k, mat) end)
                if not (okD and valid(mid)) then
                    -- second route: make the copy first, then put it on
                    okD, mid = pcall(function()
                        local m2 = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary"):CreateDynamicMaterialInstance(OK.getWorld(), mat, FName("None"))
                        mesh:SetMaterial(k, m2)
                        return m2
                    end)
                end
                if okD and valid(mid) then
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_Opacity"), CFG.CLOAK_OPACITY) end)
                    pcall(function() mid:SetScalarParameterValue(FName("HoloLine_Opacity"), CFG.CLOAK_LINES) end)
                    pcall(function() mid:SetScalarParameterValue(FName("HoloLine_GapOpacity"), CFG.CLOAK_OPACITY) end)
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_Emissive"), CFG.CLOAK_GLOW) end)
                    pcall(function() mid:SetVectorParameterValue(FName("Holo_TintColor"), CFG.CLOAK_TINT) end)
                    -- no shine: no reflection, a very thin edge, no bending of what's behind
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_BaseReflectFraction"), 0.0) end)
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_Fresnel_Exponent"), 20.0) end)
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_Refraction_Index"), 1.0) end)
                    if k == 0 and not state.cloakReadLogged then
                        state.cloakReadLogged = true
                        local okR, v = pcall(function() return mid:K2_GetScalarParameterValue(FName("Hologram_Opacity")) end)
                        local okE, e = pcall(function() return mid:K2_GetScalarParameterValue(FName("Hologram_Emissive")) end)
                        wlog("Cloak: hologram opacity now %s, glow %s (asked for %s, %s)", okR and tostring(v) or "?", okE and tostring(e) or "?",
                            tostring(CFG.CLOAK_OPACITY), tostring(CFG.CLOAK_GLOW))
                    end
                    local tex = (own and valid(own)) and own or plain
                    if tex and valid(tex) then pcall(function() mid:SetTextureParameterValue(FName("Holo_BaseColor"), tex) end) end
                    if k == 0 and not state.cloakTexLogged then
                        state.cloakTexLogged = true
                        wlog("Cloak: hologram colour from %s", (own and valid(own)) and OK.shortName(own) or "a plain texture")
                    end
                else
                    saved.failed = true
                end
            end
            -- the see-through copy couldn't be made: never put the bright original on, hide instead
            if saved.failed then
                for kk, m in pairs(saved) do if kk ~= "failed" and valid(m) then pcall(function() mesh:SetMaterial(kk, m) end) end end
                saved = {}
                pcall(function() mesh:SetOnlyOwnerSee(true) end)
                if not state.cloakFailLogged then state.cloakFailLogged = true; wlog("Cloak: couldn't dim the hologram; only you can see yourself instead") end
            end
            cloakSaved[key] = saved
            -- the weapon in hand gets the same see-through look
            local wsaved = {}
            pcall(function()
                local eq = subObj(pawn, "m_pEquipmentManagerComponent")
                for _, w in ipairs(OK.arrayToList(eq:GetCurrentWeapons())) do
                    for _, nm in ipairs({ "Mesh", "m_pMesh", "WeaponMesh", "m_pWeaponMesh", "SkeletalMesh" }) do
                        local wm = valid(w) and subObj(w, nm)
                        if wm then
                            local okN2, n2 = pcall(function() return wm:GetNumMaterials() end)
                            for k = 0, (okN2 and n2 or 1) - 1 do
                                local okM2, m2 = pcall(function() return wm:GetMaterial(k) end)
                                local okD2, mid2 = pcall(function() return wm:CreateDynamicMaterialInstance(k, mat) end)
                                if okD2 and valid(mid2) then
                                    wsaved[#wsaved + 1] = { mesh = wm, k = k, m = okM2 and m2 or nil }
                                    pcall(function() mid2:SetScalarParameterValue(FName("Hologram_Opacity"), CFG.CLOAK_OPACITY) end)
                                    pcall(function() mid2:SetScalarParameterValue(FName("HoloLine_Opacity"), CFG.CLOAK_LINES) end)
                                    pcall(function() mid2:SetScalarParameterValue(FName("HoloLine_GapOpacity"), CFG.CLOAK_OPACITY) end)
                                    pcall(function() mid2:SetScalarParameterValue(FName("Hologram_Emissive"), CFG.CLOAK_GLOW) end)
                                    pcall(function() mid2:SetVectorParameterValue(FName("Holo_TintColor"), CFG.CLOAK_TINT) end)
                                    pcall(function() mid2:SetScalarParameterValue(FName("Hologram_BaseReflectFraction"), 0.0) end)
                                    pcall(function() mid2:SetScalarParameterValue(FName("Hologram_Refraction_Index"), 1.0) end)
                                    if plain and valid(plain) then pcall(function() mid2:SetTextureParameterValue(FName("Holo_BaseColor"), plain) end) end
                                end
                            end
                            break
                        end
                    end
                end
            end)
            cloakSaved[key .. "w"] = wsaved
            if not state.cloakWeaponLogged then state.cloakWeaponLogged = true; wlog("Cloak: weapon in hand see-through too (%d material(s))", #wsaved) end
            if not state.cloakLogged then state.cloakLogged = true; wlog("Cloak: see-through material on (%s)", CFG.CLOAK_MATERIAL) end
        else
            pcall(function() mesh:SetOnlyOwnerSee(true) end)
            if not state.cloakLogged then state.cloakLogged = true; wlog("Cloak: drawn only in your own view (set CLOAK_MATERIAL for a see-through look)") end
        end
    else
        local saved = cloakSaved[key]
        if saved then
            for k, m in pairs(saved) do if k ~= "failed" and valid(m) then pcall(function() mesh:SetMaterial(k, m) end) end end
            cloakSaved[key] = nil
        end
        for _, e in ipairs(cloakSaved[key .. "w"] or {}) do
            if valid(e.mesh) and valid(e.m) then pcall(function() e.mesh:SetMaterial(e.k, e.m) end) end
        end
        cloakSaved[key .. "w"] = nil
        pcall(function() mesh:SetOnlyOwnerSee(false) end)
        pcall(function() mesh:SetVisibility(true, true) end)
    end
end
-- Decoys: L3 on the Cloak power (cloaked or not) leaves a copy of Crypto where you aim, one
-- per press, three at most; the people nearby go after them instead. They go after a while.
state.cloakDecoys = {}
state.cloakDecoy = function(i, p, pc, pawn)
    local D = state.cloakDecoys[i] or { list = {} }
    state.cloakDecoys[i] = D
    for k = #D.list, 1, -1 do if not valid(D.list[k]) then table.remove(D.list, k) end end
    if #D.list >= (CFG.CLOAK_DECOY_COUNT or 3) then return end
    local me = locOf(pawn)
    local at, dir, from = nil, nil, nil
    if state.aimHit then at, dir, from = state.aimHit(pc, pawn, CFG.CLOAK_DECOY_RANGE or 6000) end
    local raw = at and me and dist(at, me) or -1
    -- (nothing hit: out along the aim, put down on the ground there - it always fell back to
    -- 4.5 m in front before)
    if not at and dir and from then
        local p0 = { X = from.X + dir.X * 2500, Y = from.Y + dir.Y * 2500, Z = from.Z + dir.Z * 2500 }
        local g = state.groundBelow and state.groundBelow({ X = p0.X, Y = p0.Y, Z = p0.Z + 300 }, { pawn })
        at = g or p0
    end
    if not state.decoyAimLogged then state.decoyAimLogged = true; wlog("P%d Cloak: decoy aim hit %.0f cm out (%s)", i, raw, at and "placed there" or "nothing") end
    -- (only the ground at his feet: a few metres out where he looks)
    if me and (not at or dist(at, me) < 250) then
        local yaw = 0
        pcall(function() yaw = math.rad(pc.PlayerCameraManager:GetCameraRotation().Yaw) end)
        at = { X = me.X + math.cos(yaw) * 450, Y = me.Y + math.sin(yaw) * 450, Z = me.Z - 90 }
    end
    if not at then return end
    local okD, errD = pcall(function()
        local cls = StaticFindObject("/Script/Engine.SkeletalMeshActor")
        local mesh, anim = pawn.Mesh.SkeletalMesh, nil
        pcall(function() anim = pawn.Mesh.AnimClass end)
        local yaw0 = pawn:K2_GetActorRotation().Yaw
        local a = OK.getWorld():SpawnActor(cls, at, { Pitch = 0, Yaw = yaw0 + math.random(-60, 60), Roll = 0 })
        if valid(a) then
            local c = a.SkeletalMeshComponent
            pcall(function() c:SetMobility(2) end)
            pcall(function() c:SetSkeletalMesh(mesh, true) end)
            if anim then pcall(function() c:SetAnimInstanceClass(anim) end) end
            pcall(function() c:SetCollisionEnabled(0) end)
            pcall(function() a:K2_SetActorLocation(at, false, {}, true) end)
            pcall(playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/Holobob/PFX_HolobobSwirl_start.PFX_HolobobSwirl_start", { X = at.X, Y = at.Y, Z = at.Z + 90 }, 0.8)
            D.list[#D.list + 1] = a
        end
    end)
    D.untilT = os.clock() + (CFG.CLOAK_DECOY_SECONDS or 12)
    wlog("P%d Cloak: decoy %d of %d, %.0f cm from him%s", i, #D.list, CFG.CLOAK_DECOY_COUNT or 3, me and dist(at, me) or -1, okD and "" or (" (" .. tostring(errD) .. ")"))
    if D.job then return end
    D.job = true
    local lureAt = 0
    addJob("decoys" .. i, function()
        local now = os.clock()
        for k = #D.list, 1, -1 do if not valid(D.list[k]) then table.remove(D.list, k) end end
        if now > (D.untilT or 0) or #D.list == 0 then return false end
        if now >= lureAt then
            -- people close by turn to a decoy and go to it
            lureAt = now + 2
            local skipD = playerKeys()
            for _, m in ipairs(npcList()) do
                local mk = valid(m) and OK.keyOf(m)
                local ml = mk and not skipD[mk] and locOf(m)
                if ml then
                    local best, bd = nil, CFG.CLOAK_DECOY_PULL or 3500
                    for _, a in ipairs(D.list) do local al = valid(a) and locOf(a); if al and dist(al, ml) < bd then best, bd = a, dist(al, ml) end end
                    if best then
                        pcall(function()
                            local ctl = m:GetController()
                            ctl:K2_SetFocus(best)
                            if bd > 500 then ctl:MoveToActor(best, 350, true, true, true, nil, true) end
                        end)
                    end
                end
            end
        end
        return true
    end, function()
        for _, a in ipairs(D.list) do
            if valid(a) then
                local l = locOf(a)
                if l then pcall(playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/Holobob/PFX_HolobobSwirl_start.PFX_HolobobSwirl_start", { X = l.X, Y = l.Y, Z = l.Z + 90 }, 0.8) end
                pcall(function() a:K2_DestroyActor() end)
            end
        end
        D.list, D.job = {}, nil
    end)
end
CAST.cloak = function(i, p, pc, pawn, pressed, held, dt)
    -- L3 on this power, cloaked or not: a decoy where you aim (a clean tap only, on letting go)
    local l3tap = false
    if state.stickTap then l3tap = state.stickTap(i, pc, pawn, "L3")
    else local l3 = kbDown(pc, "Gamepad_LeftThumbstick"); l3tap = l3 and not p.decoyL3; p.decoyL3 = l3 end
    if l3tap and CFG.CLOAK_DECOYS ~= false and state.cloakDecoy then pcall(state.cloakDecoy, i, p, pc, pawn) end
    if pressed then p.cloakT = 0 end
    if p.cloakT == nil then return end
    if held then
        p.cloakT = p.cloakT + dt
        if p.cloakT > 0.3 then
            -- deflector dome
            if not p.dome then
                if not spend(p, 1) then p.cloakT = nil; wlog("P%d: not enough concentration", i) return end
                p.dome = { drain = 0, zapAt = 0 }
                local dome = p.dome
                if p.cloakOn then p.cloakStop = true end   -- the dome takes over from the cloak
                -- the dome: Crypto's own shield bubble (the effect the game plays when the shield
                -- takes a hit), kept switched on while the dome is up
                local fxList = {}
                pcall(function()
                    local arr = pawn.Array_AllFX_Shield
                    for k = 1, #arr do local c = arr[k]; if valid(c) then fxList[#fxList + 1] = c end end
                end)
                if not state.domeFxLogged then
                    state.domeFxLogged = true
                    local names = {}
                    for _, c in ipairs(fxList) do
                        local tn = ""
                        pcall(function() tn = " (" .. OK.shortName(c.Template) .. ")" end)
                        names[#names + 1] = OK.shortName(c) .. tn
                    end
                    wlog("Deflector: Crypto's shield effects: %s", #names > 0 and table.concat(names, ", ") or "none found")
                end
                local function shieldOn()
                    for _, c in ipairs(fxList) do
                        pcall(function() c:SetVisibility(true, true) end)
                        pcall(function() c:SetHiddenInGame(false, true) end)
                        pcall(function() c:Activate(true) end)
                    end
                end
                shieldOn()
                -- the shield bubble the game shows when Crypto is shot (BP_ForceField_Crypto), a
                -- copy of his own kept up the whole time: its sphere shown and held on, not the
                -- hit flashes (playing its effect over and over only flashed)
                if CFG.DEFLECT_FF_ACTOR ~= false then local okFF, errFF = pcall(function()
                    local cls = StaticFindObject("/Game/VFX/Blueprints/Weapons/Crypto_ForceField/BP_ForceField_Crypto.BP_ForceField_Crypto_C")
                    if not valid(cls) then wlog("Deflector: the shield bubble isn't loaded") return end
                    local a = OK.getWorld():SpawnActor(cls, locOf(pawn), { Pitch = 0, Yaw = 0, Roll = 0 })
                    if not valid(a) then wlog("Deflector: the shield bubble couldn't be made") return end
                    -- (kept at once: a step failing later left it in the world, lights on, a red
                    -- glow at his feet that never went)
                    dome.ff = a
                    pcall(function() a:SetActorEnableCollision(false) end)
                    pcall(function() a:K2_AttachToActor(pawn, FName("None"), 2, 2, 1, false) end)
                    pcall(function() a:K2_SetActorRelativeLocation({ X = 0, Y = 0, Z = CFG.DEFLECT_FF_Z or 0 }, false, {}, true) end)
                    pcall(function() a:SetActorScale3D({ X = CFG.DEFLECT_FF_SCALE or 1, Y = CFG.DEFLECT_FF_SCALE or 1, Z = CFG.DEFLECT_FF_SCALE or 1 }) end)
                    local show = {}
                    -- (its parts by their names: listing them failed on a freshly made one)
                    local prims = {}
                    for _, pn in ipairs({ "SM_Crypto_ForceField_02_static_sphere", "SM_rippleMesh_01", "SM_Crypto_ForceField_water_occlusion",
                        "prototyping_impact_point_A", "prototyping_impact_point_B", "prototyping_impact_point_C" }) do
                        pcall(function() local cc = a[pn]; if valid(cc) then prims[#prims + 1] = cc end end)
                    end
                    for _, c in ipairs(prims) do
                        local cc = c
                        if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end
                        if valid(cc) then
                            local n = OK.nameOf(cc)
                            local want = n:find("static_sphere", 1, true) or n:find("rippleMesh", 1, true)
                            if want then show[#show + 1] = cc end
                            pcall(function() cc:SetHiddenInGame(not want, false) end)
                            pcall(function() cc:SetVisibility(want and true or false, false) end)
                            pcall(function() cc:SetCollisionEnabled(0) end)
                        end
                    end
                    -- (its lights off: they stayed on as a red glow at Crypto's feet, and didn't go
                    -- with it)
                    local lights = {}
                    for _, ln in ipairs({ "Impact_Light_1", "Impact_Light_2", "Impact_Light_3", "water_light" }) do
                        pcall(function() local cc = a[ln]; if valid(cc) then lights[#lights + 1] = cc end end)
                    end
                    for _, c in ipairs(lights) do
                        local cc = c
                        if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end
                        if valid(cc) then
                            pcall(function() cc:SetVisibility(false, false) end)
                            pcall(function() cc:SetIntensity(0) end)
                        end
                    end
                    -- (what its material can be told, logged once for tuning)
                    if not state.ffParamsLogged and show[1] then
                        state.ffParamsLogged = true
                        pcall(function()
                            local mat = show[1]:GetMaterial(0)
                            local base = mat:GetBaseMaterial()
                            local path = OK.nameOf(base):gsub("^%S+%s+", "")
                            local names = {}
                            for k = 0, 20 do
                                local e = StaticFindObject(path .. ":MaterialExpressionScalarParameter_" .. k)
                                if valid(e) then pcall(function() names[#names + 1] = e.ParameterName:ToString() .. "=" .. tostring(e.DefaultValue) end) end
                            end
                            wlog("Deflector: shield bubble material %s: %s", OK.nameOf(mat), table.concat(names, ", "))
                        end)
                    end
                    dome.ffShow = show
                    -- (1) the bubble faintly visible the whole time: its own material's resting
                    -- see-through level and rim glow raised. (2) a ripple where each shot hits it,
                    -- with its own impact numbers (three at once, each spreading out then gone)
                    pcall(function()
                        local mat = show[1]:GetMaterial(0)
                        if not (valid(mat) and mat.SetScalarParameterValue) then return end
                        dome.ffMat = mat
                        local function sp(n, v) pcall(function() mat:SetScalarParameterValue(FName(n), v) end) end
                        sp("gracePeriod_opacity", CFG.DEFLECT_BUBBLE_OPACITY or 0.35)
                        sp("Emissive_Fresnel_Fraction", CFG.DEFLECT_BUBBLE_RIM or 0.35)
                        -- (its impact point's name: a colour/vector number of the material)
                        local vecs = {}
                        local base = mat:GetBaseMaterial()
                        local path = OK.nameOf(base):gsub("^%S+%s+", "")
                        for k = 0, 12 do
                            local e = StaticFindObject(path .. ":MaterialExpressionVectorParameter_" .. k)
                            if valid(e) then pcall(function() vecs[#vecs + 1] = e.ParameterName:ToString() end) end
                        end
                        dome.ffVecs = vecs
                        if not state.ffVecLogged then state.ffVecLogged = true; wlog("Deflector: bubble's vector numbers: %s", table.concat(vecs, ", ")) end
                    end)
                    dome.ripple = function(at)
                        local mat = dome.ffMat
                        if not valid(mat) then return end
                        dome.rk = (dome.rk or 0) % 3 + 1
                        local k = dome.rk
                        local function sp(n, v) pcall(function() mat:SetScalarParameterValue(FName(n), v) end) end
                        for _, vn in ipairs(dome.ffVecs or {}) do
                            if vn:find("Impact_" .. k, 1, true) or (k == 1 and vn:lower():find("impact", 1, true) and not vn:find("_2", 1, true) and not vn:find("_3", 1, true)) then
                                pcall(function() mat:SetVectorParameterValue(FName(vn), { R = at.X, G = at.Y, B = at.Z, A = 1 }) end)
                            end
                        end
                        sp("Impact_" .. k .. "_isActive", 1.0)
                        sp("Impact_" .. k .. "_Radius", CFG.DEFLECT_RIPPLE_RADIUS or 140)
                        local t0 = os.clock()
                        local d1 = dome
                        addJob("deflectRipple" .. k, function()
                            local t = (os.clock() - t0) / (CFG.DEFLECT_RIPPLE_SECONDS or 0.6)
                            if t >= 1 or p.dome ~= d1 then sp("Impact_" .. k .. "_isActive", 0.0); sp("Impact_" .. k .. "_RipplePos", 0.0) return false end
                            sp("Impact_" .. k .. "_RipplePos", t)
                            return true
                        end)
                        -- (and a small spark where it struck, always seen)
                        if CFG.DEFLECT_HIT_SPARK ~= false then pcall(playFx, "/Game/VFX/PFX/Gameplay/Weapons/PFX_Zap-o-Matic_hit_impact_01.PFX_Zap-o-Matic_hit_impact_01", at, 0.7) end
                    end
                    local d0 = dome
                    -- held showing: its own animation hides it again after a hit
                    addJob("deflectFF", function()
                        if p.dome ~= d0 or not valid(a) then return false end
                        for _, cc in ipairs(show) do
                            if valid(cc) then
                                pcall(function() if not cc:IsVisible() then cc:SetVisibility(true, false) end end)
                                pcall(function() cc:SetHiddenInGame(false, false) end)
                            end
                        end
                        return true
                    end, function() if valid(a) then pcall(function() a:K2_DestroyActor() end) end end)
                    wlog("Deflector: shield bubble up (%d part(s) shown)", #show)
                end)
                if not okFF then wlog("Deflector: shield bubble step failed: %s", tostring(errFF)) end
                end
                -- a dome you can see: a see-through blue sphere around Crypto (only when the
                -- game's shield bubble couldn't be had)
                -- (the blue dome only if the game's own rippling bubble couldn't be had: the ripple
                -- is the look wanted, the blue dome isn't)
                if CFG.DEFLECT_SPHERE ~= false and (CFG.DEFLECT_SPHERE_ALWAYS == true or not (dome.ff and valid(dome.ff))) then
                    -- (a soft, steady see-through dome while the shield is up: faint, not a flash)
                    -- (the kinetic ball's look, in clear blue, around Crypto)
                    local sph = spawnSphere(locOf(pawn), CFG.DEFLECT_SPHERE_SIZE or 2.6,
                        { R = 0.2, G = 0.55, B = 1.0, A = 1, op = CFG.DEFLECT_OPACITY or 0.22, glow = CFG.DEFLECT_GLOW or 6, lines = 0.6 },
                        CFG.DEFLECT_SHOW_SPHERE ~= false)
                    if sph then
                        pcall(function() sph:SetActorEnableCollision(false) end)
                        pcall(function() sph:K2_AttachToActor(pawn, FName("None"), 2, 2, 1, false) end)
                        dome.sphere = sph
                    end
                end
                -- the saucer's own force-field shell, shrunk down around Crypto (its look, as when
                -- the saucer's shield is up) - off: it came out a solid grey ball; the rippling
                -- bubble is the look wanted (CFG.DEFLECT_SAUCER_SHELL = true puts it back)
                if CFG.DEFLECT_SAUCER_SHELL == true then pcall(function()
                    local mesh = StaticFindObject("/Game/VFX/Meshes/Crypto_ForceField_01/SM_Saucer_ForceField_01.SM_Saucer_ForceField_01")
                    if not valid(mesh) then if state.bankAdd then state.bankAdd("/Game/VFX/Meshes/Crypto_ForceField_01/SM_Saucer_ForceField_01.SM_Saucer_ForceField_01") end; wlog("Deflector: the saucer's shield model isn't loaded (next time)") return end
                    local a = spawnMeshActor(locOf(pawn), mesh)
                    if not valid(a) then return end
                    local r = 100
                    pcall(function() r = mesh:GetBounds().SphereRadius end)
                    local k = (CFG.DEFLECT_SHELL_RADIUS or 150) / math.max(1, r)
                    pcall(function() a:SetActorScale3D({ X = k, Y = k, Z = k }) end)
                    pcall(function() a.StaticMeshComponent:SetCastShadow(false) end)
                    pcall(function() a:K2_AttachToActor(pawn, FName("None"), 2, 2, 1, false) end)
                    pcall(function() a:K2_SetActorRelativeLocation({ X = 0, Y = 0, Z = CFG.DEFLECT_SHELL_Z or 0 }, false, {}, true) end)
                    dome.shell = a
                    if not state.shellLogged then state.shellLogged = true; wlog("Deflector: the saucer's shield shell on Crypto (model radius %.0f, scaled x%.2f)", r, k) end
                end) end
                -- Crypto's own force field (the game's effect 41, BP_ForceField_Crypto: the
                -- bubble seen when his shield takes a hit), kept up the whole time
                local ffComp = subObj(pawn, "m_pEffectComponent") or subObj(pawn, "m_pEffectsComponent")
                local FF_ID = CFG.DEFLECT_FORCEFIELD_ID or 41
                local function ffUp()
                    if not ffComp then return end
                    local on = false
                    pcall(function()
                        ffComp.m_apPersistentContainers:ForEach(function(_, e)
                            local c = e:get()
                            if valid(c) and c.m_eIdentifier == FF_ID and not c.m_bIsDead then on = true end
                        end)
                    end)
                    if not on then pcall(function()
                        ffComp:ActivateEffectAttachToActor(FF_ID, pawn, FName("None"), 2, 2, 2, pc, { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, false, false)
                    end) end
                end
                if CFG.DEFLECT_FORCEFIELD == true then ffUp(); dome.ffUp = ffUp; dome.ffComp = ffComp end
                -- the Holobob look on Crypto while the dome is up (the game's own effect 61,
                -- MentalAbility_Holobob), with its swirl when it goes up (off: it read as a flash)
                if CFG.DEFLECT_HOLOBOB == true then
                    pcall(function()
                        local ec = subObj(pawn, "m_pEffectComponent") or subObj(pawn, "m_pEffectsComponent")
                        if ec then
                            ec:ActivateEffectAttachToActor(CFG.DEFLECT_EFFECT_ID or 61, pawn, FName("None"), 2, 2, 2, pc, { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, false, false)
                            dome.holobobFx = ec
                        end
                    end)
                    pcall(playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/Holobob/PFX_HolobobSwirl_start.PFX_HolobobSwirl_start", locOf(pawn), 1.5)
                end
                -- the psi mutant boss's protective bubble, worn by Crypto while the dome is up
                local bubble = nil
                pcall(function()
                    if CFG.DEFLECT_BUBBLE ~= true then return end   -- (the grey sphere people saw)
                    local cls = gameAsset(GAME_FX.psiShield)
                    if not cls then return end
                    bubble = OK.getWorld():SpawnActor(cls, locOf(pawn), { Pitch = 0, Yaw = 0, Roll = 0 })
                    if valid(bubble) then
                        bubble:K2_AttachToActor(pawn, FName("None"), 2, 2, 1, false)
                        pcall(function() bubble:SetActorEnableCollision(false) end)
                        local k = CFG.DEFLECT_BUBBLE_SCALE or 1.0
                        pcall(function() bubble:SetActorScale3D({ X = k, Y = k, Z = k }) end)
                        for _, f in ipairs({ "TriggerEffect", "StartEffect", "Activate", "ReceiveBeginPlay" }) do pcall(function() bubble[f](bubble) end) end
                    end
                end)
                if not state.bubbleLogged then state.bubbleLogged = true; wlog("Deflector: psi shield bubble %s", valid(bubble) and "on" or "not available") end
                -- and a glowing cyan dome you can always see, riding on Crypto
                local glow = spawnSphere(locOf(pawn) or { X = 0, Y = 0, Z = 0 }, CFG.DEFLECT_DOME_SCALE or 3.4, { R = 0.2, G = 0.85, B = 1.0, A = 1 })
                if glow then pcall(function() glow:K2_AttachToActor(pawn, FName("None"), 2, 1, 1, false) end) end
                local again = os.clock() + 1.0
                addJob("dome", function()
                    if p.dome ~= dome or not valid(pawn) then return false end
                    if os.clock() >= again then
                        again = os.clock() + (dome.ffUp and 0.3 or 1.0)
                        shieldOn()   -- the effect is short: play it again
                        if dome.ffUp then pcall(dome.ffUp) end
                        -- something you can see: the psi mutants' charge-up glow around Crypto
                        -- (the big ripple effect crashed 2-player games: only with DEFLECT_FX set)
                        if CFG.DEFLECT_FX then pcall(function()
                            local e = playFx(CFG.DEFLECT_FX, nil, CFG.DEFLECT_FX_SCALE or 4.0, pawn.Mesh)
                            if e then dome.fx = dome.fx or {}; dome.fx[#dome.fx + 1] = e end
                        end) end
                    end
                    return true
                end, function()
                    for _, c in ipairs(fxList) do pcall(function() c:Deactivate() end) end
                    if valid(bubble) then pcall(function() bubble:K2_DestroyActor() end) end
                    if dome.sphere and valid(dome.sphere) then pcall(function() dome.sphere:K2_DestroyActor() end) end
                    if dome.shell and valid(dome.shell) then pcall(function() dome.shell:K2_DestroyActor() end) end
                    if dome.ff and valid(dome.ff) then pcall(function() dome.ff:K2_DestroyActor() end) end
                    if dome.ffComp and valid(dome.ffComp) then
                        pcall(function() dome.ffComp:DeactivateEffect(CFG.DEFLECT_FORCEFIELD_ID or 41, true) end)
                    end
                    if dome.holobobFx and valid(dome.holobobFx) then
                        pcall(function() dome.holobobFx:DeactivateEffect(CFG.DEFLECT_EFFECT_ID or 61, true) end)
                        pcall(playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/Holobob/PFX_HolobobSwirl_end.PFX_HolobobSwirl_end", locOf(pawn), 1.5)
                    end
                    if valid(glow) then pcall(function() glow:K2_DestroyActor() end) end
                    for _, e in ipairs(dome.fx or {}) do
                        if valid(e) then pcall(function() e:DeactivateSystem() end); pcall(function() e:K2_DestroyComponent(e) end) end
                    end
                    dome.fx = nil
                end)
                wlog("P%d Deflector dome up", i)
            end
            local d = p.dome
            d.drain = d.drain + dt
            if d.drain >= 1.0 then d.drain = 0; if not spend(p, 1) then held = false end end
            -- bullets (no projectile to turn round): any hit since last frame goes back to the
            -- nearest enemy who could have fired it
            local shNow = nil
            pcall(function() shNow = OK.stat(pawn, "m_pShieldStat"):GetRatio() end)
            if type(shNow) == "number" and shNow < 0.999 and os.clock() >= (d.bulletAt or 0) then
                d.bulletAt = os.clock() + 0.2
                local me0 = locOf(pawn)
                local foe, fd = nil, CFG.DEFLECT_BULLET_RANGE or 10000
                for _, n in ipairs(me0 and npcList() or {}) do
                    if valid(n) and isEnemy(n) and not (state.deadChar and state.deadChar(n)) then
                        local nl = locOf(n)
                        if nl then local dd = dist(nl, me0); if dd < fd then foe, fd = n, dd end end
                    end
                end
                if foe then
                    if d.ripple then pcall(function()
                        local fl = locOf(foe)
                        local dx, dy, dz = fl.X - me0.X, fl.Y - me0.Y, fl.Z - me0.Z
                        local dl = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
                        local R = CFG.DEFLECT_BUBBLE_R or 130
                        d.ripple({ X = me0.X + dx / dl * R, Y = me0.Y + dy / dl * R, Z = me0.Z + dz / dl * R })
                    end) end
                    sliceHurt(foe, CFG.DEFLECT_BULLET_SLICE or 0.2, pawn)
                    d.returned = (d.returned or 0) + 1
                    if not state.bulletBackLogged then state.bulletBackLogged = true; wlog("Deflector: bullets go back to %s", OK.shortName(foe)) end
                end
            end
            pcall(function() OK.setRatio(OK.stat(pawn, "m_pShieldStat"), 1.0) end)
            pcall(function() OK.setRatio(OK.stat(pawn, "m_pHealthStat"), 1.0) end)
            if os.clock() >= d.zapAt then
                d.zapAt = os.clock() + 0.1
                -- return fire: shots coming at Crypto bounce back the way they came
                local me = locOf(pawn)
                if me then
                    for _, pm in ipairs(FindAllOf("ProjectileMovementComponent") or {}) do
                        if valid(pm) then
                            pcall(function()
                                local owner = pm:GetOwner()
                                local l = owner:K2_GetActorLocation()
                                local dx, dy, dz = l.X - me.X, l.Y - me.Y, l.Z - me.Z
                                local cr = CFG.DEFLECT_CATCH_RADIUS or 650
                                -- (fast missiles crossed the catch zone between checks: a wider one for them)
                                if OK.nameOf(owner):find("Missile", 1, true) or OK.nameOf(owner):find("Rocket", 1, true) then cr = CFG.DEFLECT_CATCH_RADIUS_MISSILE or 1400 end
                                if dx * dx + dy * dy + dz * dz < cr * cr then
                                    local v = pm.Velocity
                                    -- only ones heading in (not ours going out)
                                    if v.X * dx + v.Y * dy + v.Z * dz < 0 then
                                        -- whoever fired it gets it back: hurt them when it would arrive
                                        local shooter = nil
                                        pcall(function() shooter = owner.Instigator end)
                                        if not (valid(shooter) and shooter.m_pStatsComponent) then shooter = nil end
                                        if not shooter then
                                            -- no owner on the bolt: the nearest enemy back along the line it came in on
                                            local sp0 = math.max(1, math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z))
                                            local bx, by, bz = -v.X / sp0, -v.Y / sp0, -v.Z / sp0
                                            local bestD = 6000
                                            for _, n in ipairs(npcList()) do
                                                if valid(n) and isEnemy(n) and not (state.deadChar and state.deadChar(n)) then
                                                    local nl = locOf(n)
                                                    if nl then
                                                        local ex, ey, ez = nl.X - me.X, nl.Y - me.Y, nl.Z - me.Z
                                                        local el = math.sqrt(ex * ex + ey * ey + ez * ez)
                                                        if el > 1 and el < bestD and (ex * bx + ey * by + ez * bz) / el > 0.85 then shooter, bestD = n, el end
                                                    end
                                                end
                                            end
                                        end
                                        if valid(shooter) and OK.keyOf(shooter) ~= OK.keyOf(pawn) then
                                            local sl = locOf(shooter)
                                            local spd = math.max(500, math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z))
                                            local tt = sl and math.min(2.0, dist(sl, me) / spd) or 0.3
                                            local who = shooter
                                            after(tt, function() if valid(who) then sliceHurt(who, CFG.DEFLECT_SLICE or 0.35, pawn) end end)
                                        end
                                        pm.Velocity = { X = -v.X, Y = -v.Y, Z = -v.Z }
                                        if d.ripple then pcall(function()
                                            local dl = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
                                            local R = CFG.DEFLECT_BUBBLE_R or 130
                                            d.ripple({ X = me.X + dx / dl * R, Y = me.Y + dy / dl * R, Z = me.Z + dz / dl * R })
                                        end) end
                                        -- (a homing missile turned straight back round onto Crypto: it homes on
                                        -- whoever fired it now, or not at all)
                                        pcall(function()
                                            if pm.bIsHomingProjectile then
                                                local root = valid(shooter) and shooter.RootComponent or nil
                                                if valid(root) then pm.HomingTargetComponent = root else pm.bIsHomingProjectile = false end
                                            end
                                        end)
                                        if not state.missileBackLogged and OK.nameOf(owner):find("Missile", 1, true) then state.missileBackLogged = true; wlog("Deflector: a missile turned back (%s)", OK.shortName(owner) or "?") end
                                        pcall(function() owner:SetOwner(pawn) end)
                                        pcall(function() owner.Instigator = pawn end)
                                        d.returned = (d.returned or 0) + 1
                                    end
                                end
                            end)
                        end
                    end
                end
            end
            if held then p.powerLabel = "Deflector  (hold)" return end
        else
            return
        end
    end
    -- let go
    local wasDome = p.dome ~= nil
    p.cloakT, p.dome, p.powerLabel = nil, nil, nil
    if wasDome then
        wlog("P%d Deflector dome down", i)
        return
    end
    -- tap while cloaked: switch it off
    if p.cloakOn then
        p.cloakStop = true
        return
    end
    if (p.pool or 0) < DOT then wlog("P%d: not enough concentration", i) return end
    setInvisible(pawn, true)
    local myPawn = pawn
    cloakLook(pawn, true)
    p.cloakOn, p.cloakStop = true, nil
    local last = os.clock()
    addJob("cloak", function()
        if not valid(myPawn) or p.cloakStop then return false end
        local now = os.clock()
        local step = math.min(0.1, now - last)
        last = now
        -- uses the bar up as it goes (a full bar lasts CLOAK_FULL_SECONDS), on top of the refill
        p.pool = (p.pool or 0) - step * (1 / CFG.CLOAK_FULL_SECONDS + DOT / CFG.POWER_DOT_SECONDS)
        if p.pool <= 0 then p.pool = 0; wlog("P%d Cloak: out of concentration", i) return false end
        p.powerLabel = "Cloak on  (LT: off, L3: decoy)"
        return true
    end,
        function()
            if valid(myPawn) then setInvisible(myPawn, false); cloakLook(myPawn, false) end
            p.cloakOn, p.cloakStop = nil, nil
            p.powerLabel = nil
            wlog("P%d visible again", i)
        end)
    wlog("P%d Cloak on (tap LT to switch off)", i)
end

------------------------------------------------------------------------------------------
-- Psychic Tether. LT on someone: yank them to you. LT on a second person within a few
-- seconds: the two are tied together and slam into each other. (Swinging comes later.)
-- Psi-Barrage / the psi mutants' attacks. The mutants' weapons say which projectile they fire;
-- the mod notes those classes whenever a psi mutant is around and keeps the list in
-- overkill_power_classes.txt, so the power works on other maps too.
local PSI_FILE = "overkill_power_classes.txt"
local psiClasses = {     -- name -> class path (the pulse field's is known from the Rockwell scan)
    pulsefield = "/Game/Blueprints/Projectiles/BP_ProjectileMindLinkPulseField.BP_ProjectileMindLinkPulseField_C",
}
do
    local f = io.open(PSI_FILE, "r")
    if f then
        for line in f:lines() do
            local k, v = line:match("^([%w_]+)=(.+)$")
            if k then psiClasses[k] = v end
        end
        f:close()
    end
end
local function savePsiClasses()
    local f = io.open(PSI_FILE, "w")
    if not f then return end
    f:write("# projectile classes borrowed from enemy weapons (found in-game)\n")
    for k, v in pairs(psiClasses) do f:write(k, "=", v, "\n") end
    f:close()
end
OK.addTickJob("psiClassWatch", 5.0, function()
    for key, wcls in pairs({ psigrenade = "BP_Weapon_PsiGrenade_C", pulsefield = "BP_WeaponEnemyMindLinkPulseField_C" }) do
        if not psiClasses[key] then
            local w = FindFirstOf(wcls)
            local ok, c = pcall(function() return w.m_pCachedProjectileClass end)
            if valid(w) and ok and valid(c) then
                local path = OK.nameOf(c):match("^%S+%s+(.+)$") or OK.nameOf(c)
                psiClasses[key] = path
                savePsiClasses()
                wlog("Psi powers: found the psi mutants' %s: %s", key, path)
            end
        end
    end
end)
psiClass = function(key)
    local path = psiClasses[key]
    if not path then return nil end
    local c = StaticFindObject(path)
    return valid(c) and c or nil
end
fireProjectile = function(cls, from, to, pawn, speed, lob, opts)
    local dx, dy, dz = to.X - from.X, to.Y - from.Y, to.Z - from.Z
    local yaw = math.deg(math.atan(dy, dx))
    local pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy)))
    local ok, pr = pcall(function() return OK.getWorld():SpawnActor(cls, from, { Pitch = pitch, Yaw = yaw, Roll = 0 }) end)
    if not (ok and valid(pr)) then return nil end
    pcall(function() pr:SetOwner(pawn) end)
    pcall(function() pr.Instigator = pawn end)
    -- the game's own launch (from the header dump: ABFGProjectile_Object:FireProjectile):
    -- whose shot it is, which side, who it can't hit, then off it goes the way its gun sends it
    pcall(function() pr.m_pHolder = pawn end)
    pcall(function() pr.m_eFaction = pawn.m_faction end)
    if opts and valid(opts.weapon) then pcall(function() pr:SetWeapon(opts.weapon) end) end
    pcall(function()
        local arr = pr.m_aIgnoreHitActors
        arr[arr:GetArrayNum() + 1] = pawn
        if opts and valid(opts.ignore) then arr[arr:GetArrayNum() + 1] = opts.ignore end
    end)
    do
        local dd = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
        local dirU = { X = dx / dd, Y = dy / dd, Z = dz / dd }
        local homing = nil
        if opts and valid(opts.homingTarget) then pcall(function() homing = opts.homingTarget:K2_GetRootComponent() end) end
        local okF, errF = pcall(function() pr:FireProjectile((opts and opts.maxDist) or CFG.GUN_MAX_DISTANCE or 30000, homing, dirU) end)
        -- (it homed in on whatever the game had locked on to, often the ground in front)
        if not homing then
            pcall(function() pr.m_bIsHoming = false end)
            pcall(function() pr.m_pHomingTarget = nil end)
            pcall(function() local pm = pr.m_pMovementComponent; pm.bIsHomingProjectile = false; pm.HomingTargetComponent = nil end)
        end
        if not state.fireProjLogged then
            state.fireProjLogged = true
            wlog("Projectiles: the game's own launch %s", okF and "called" or ("failed: " .. tostring(errF)))
        end
        if okF then
            pcall(function() pr:Activate() end)
            -- the game sends it the way its holder aims (Crypto, hidden inside a Puppet, faced
            -- anywhere: shots went in random directions): the aim's direction is put back, at
            -- the projectile's own speed (and a grenade's lob)
            if CFG.GUN_FORCE_AIM ~= false then
                pcall(function()
                    local pm = pr.m_pMovementComponent
                    if not (pm and valid(pm)) then return end
                    local sp = pm.InitialSpeed
                    if type(sp) ~= "number" or sp <= 0 then sp = speed or 6000 end
                    local lz = (type(lob) == "number" and lob > 0) and lob or 0
                    pm.Velocity = { X = dirU.X * sp, Y = dirU.Y * sp, Z = dirU.Z * sp + lz }
                    pr:K2_SetActorRotation({ Pitch = math.deg(math.asin(math.max(-1, math.min(1, dirU.Z)))), Yaw = math.deg(math.atan(dirU.Y, dirU.X)), Roll = 0 }, false)
                end)
            end
            return pr
        end
    end
    -- give it its flight (it hung in the air): the projectile part's speed toward the target
    local d = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
    local spd = speed or CFG.PSI_SHOT_SPEED or 2200
    local v = { X = dx / d * spd, Y = dy / d * spd, Z = dz / d * spd + (lob or CFG.PSI_SHOT_LOB or 250) }
    local pm = nil
    for _, nm in ipairs({ "m_pMovementComponent", "ProjectileMovement", "m_pProjectileMovement", "ProjectileMovementComponent", "MovementComponent" }) do
        pm = subObj(pr, nm)
        if pm then break end
    end
    if not pm then
        pcall(function() pr:GetClass():ForEachProperty(function(pp)
            if pm then return end
            local n = pp:GetFName():ToString()
            local okV, val = pcall(function() return pr[n] end)
            if okV and valid(val) and OK.nameOf(val):find("ProjectileMovement") then pm = val end
        end) end)
    end
    if pm then
        pcall(function() pm:SetUpdatedComponent(pr:K2_GetRootComponent()) end)
        pcall(function() pm.Velocity = v end)
        pcall(function() pm:SetVelocityInLocalSpace({ X = spd, Y = 0, Z = 0 }) end)
        pcall(function() pm.Velocity = v end)
        pcall(function() pm:Activate(true) end)
    end
    pcall(function() pr:Activate() end)
    if not state.psiFlightLogged then state.psiFlightLogged = true; wlog("Psi shot: flight %s", pm and "set" or "no projectile part found") end
    return pr
end
state.fireProjectile = fireProjectile
CAST.psibarrage = function(i, p, pc, pawn, pressed)
    if not pressed then return end
    local cls = psiClass("psigrenade")
    if not cls and (CFG.PSI_BARRAGE_GRENADE ~= false or CFG.PSI_BARRAGE_SEEN_GRENADE) then wlog("P%d Psi-Barrage: meet a psi mutant first (the mod borrows their grenades)", i) return end
    local hit = cone(pc, pawn, 2500, 0.6)
    local targets = {}
    for _, e in ipairs(hit) do if isEnemy(e.n) and #targets < 3 then targets[#targets + 1] = e.n end end
    if #targets == 0 then for _, e in ipairs(hit) do if #targets < 3 then targets[#targets + 1] = e.n end end end
    -- (nobody in front: one grenade where you aim, instead of nothing at all)
    local aimSpot = nil
    if #targets == 0 then
        aimSpot = state.aimHit and state.aimHit(pc, pawn, 4000)
        if not aimSpot then wlog("P%d Psi-Barrage: nothing in front of you to aim at", i) return end
        targets[1] = { spot = aimSpot }
    end
    if not spend(p, 2) then wlog("P%d: not enough concentration", i) return end
    for k, n in ipairs(targets) do
        after(0.2 * (k - 1), function()
            local me, l = locOf(pawn), nil
            if type(n) == "table" and n.spot then l = n.spot; n = nil
            else l = valid(n) and locOf(n) end
            if not (me and l) then return end
            local fx0, fy0 = camDir(pc)
            local from = { X = me.X + fx0 * 80, Y = me.Y + fy0 * 80, Z = me.Z + 110 }
            local pr
            if CFG.PSI_BARRAGE_SEEN_GRENADE then
                pr = fireProjectile(cls, from, { X = l.X, Y = l.Y, Z = l.Z + 40 }, pawn)
            else
                -- the grenade lands right on them and does its own thing (its red field and what
                -- follows); only the grenade itself isn't seen
                local at = { X = l.X, Y = l.Y, Z = l.Z + 30 }
                if CFG.PSI_BARRAGE_GRENADE == false then
                    -- just the effect, right away: a psi burst on the spot and the knock-back -
                    -- no grenade sitting there and nothing thrown later (CFG.PSI_BARRAGE_GRENADE
                    -- = true brings the hidden grenade back)
                    pcall(playFx, CFG.PSI_BARRAGE_FX or "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtractPSI_Explode.PFX_BrainExtractPSI_Explode", at, CFG.PSI_BARRAGE_FX_SCALE or 1.6)
                    if CFG.PSI_BARRAGE_SHOCK ~= false then
                        local R, up = CFG.PSI_BARRAGE_SHOCK_RADIUS or 450, CFG.PSI_BARRAGE_SHOCK_UP or 1000
                        local skip = playerKeys()
                        local function hitIt(a, car)
                            local key = OK.keyOf(a)
                            if skip[key] then return end
                            local al = locOf(a)
                            if not al then return end
                            local dx, dy = al.X - at.X, al.Y - at.Y
                            local d = math.sqrt(dx * dx + dy * dy)
                            if d > R or math.abs(al.Z - at.Z) > 350 then return end
                            d = math.max(d, 1)
                            fling(a, { X = dx / d * 300, Y = dy / d * 300, Z = car and up * 0.7 or up }, car)
                            if not car then hurt(a, CFG.PSI_BARRAGE_SHOCK_DAMAGE or 30, pawn) end
                        end
                        for _, a in ipairs(npcList()) do if valid(a) then hitIt(a, false) end end
                        for _, v in ipairs(carList()) do if valid(v) then hitIt(v, true) end end
                    end
                    pr = true
                else
                local cdo, tel0 = nil, nil
                pcall(function() cdo = cls:GetCDO(); tel0 = cdo.m_pEffectTelegraphClass; cdo.m_pEffectTelegraphClass = nil end)
                pr = fireProjectile(cls, { X = at.X, Y = at.Y, Z = at.Z + 80 }, at, pawn, 300, 0)
                if cdo and tel0 then pcall(function() cdo.m_pEffectTelegraphClass = tel0 end) end   -- the mutants' own grenades keep it
                if pr then
                    local function hideBody()
                        pcall(function()
                            for _, cn in ipairs({ "StaticMeshComponent", "SkeletalMeshComponent" }) do
                                for _, c in ipairs(pr:K2_GetComponentsByClass(StaticFindObject("/Script/Engine." .. cn)) or {}) do
                                    local cc = c
                                    if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end
                                    if valid(cc) then pcall(function() cc:SetVisibility(false, false) end) end
                                end
                            end
                        end)
                    end
                    -- the red ring is the grenade's "telegraph" warning (its own part, made
                    -- from m_pEffectTelegraphClass): none for this one, and hidden if it was
                    -- already made; the explosion and what follows stay
                    local function noRing()
                        if not valid(pr) then return end
                        pcall(function() pr.m_pEffectTelegraphClass = nil end)
                        pcall(function()
                            local tc = pr.m_pEffectTelegraphComp
                            if tc and valid(tc) then
                                -- (it's an actor of its own, BP_R1000_GrenadePowerSuit_Indicator)
                                pcall(function() tc:SetActorHiddenInGame(true) end)
                                pcall(function() tc:SetVisibility(false, true) end)
                                pcall(function() tc:SetHiddenInGame(true, true) end)
                                pcall(function()
                                    for _, c in ipairs(tc:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.SceneComponent")) or {}) do
                                        local cc = c
                                        if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end
                                        if valid(cc) then pcall(function() cc:SetVisibility(false, false) end) end
                                    end
                                end)
                                if not state.psiRingLogged then state.psiRingLogged = true; wlog("Psi-Barrage: the grenade's red ring (%s) hidden", OK.nameOf(tc)) end
                            end
                        end)
                    end
                    hideBody(); noRing()
                    after(0.05, function() hideBody() end)
                    -- (set off at once, where it is: before, it sat there for its fuse and went off
                    -- later - only its going off is wanted)
                    if CFG.PSI_BARRAGE_INSTANT ~= false then
                        local okI, errI = pcall(function() pr:OnImpact(at, { X = 0, Y = 0, Z = -1 }, { X = 0, Y = 0, Z = 1 }, nil) end)
                        if not state.psiInstantLogged then state.psiInstantLogged = true; wlog("Psi-Barrage: grenade set off at once (%s)", okI and "ok" or tostring(errI)) end
                    end
                    -- every frame while the grenade lives (the ring is made when the fuse starts)
                    -- (it waited up to 6 s for the grenade to disappear, long after it had
                    -- gone off: now when it goes off, hides, or after its fuse at most)
                    local t0b = os.clock()
                    local tEnd = t0b + (CFG.PSI_BARRAGE_FUSE or 2.0)
                    local lastAt = { X = l.X, Y = l.Y, Z = l.Z }
                    -- when it goes off: what Mutant Shockwave did, on the spot (people and cars
                    -- around it thrown up and out, people hurt)
                    local function blast()
                        if CFG.PSI_BARRAGE_SHOCK == false then return end
                        local c = lastAt or (valid(n) and locOf(n))
                        if not c then return end
                        if not state.psiBlastLogged then state.psiBlastLogged = true; wlog("Psi-Barrage: went off %.1f s after landing", os.clock() - t0b) end
                        local R, up = CFG.PSI_BARRAGE_SHOCK_RADIUS or 450, CFG.PSI_BARRAGE_SHOCK_UP or 1000
                        local skip = playerKeys()
                        local function hitIt(a, car)
                            local key = OK.keyOf(a)
                            if skip[key] then return end
                            local l = locOf(a)
                            if not l then return end
                            local dx, dy = l.X - c.X, l.Y - c.Y
                            local d = math.sqrt(dx * dx + dy * dy)
                            if d > R or math.abs(l.Z - c.Z) > 350 then return end
                            d = math.max(d, 1)
                            fling(a, { X = dx / d * 300, Y = dy / d * 300, Z = car and up * 0.7 or up }, car)
                            if not car then hurt(a, CFG.PSI_BARRAGE_SHOCK_DAMAGE or 30, pawn) end
                        end
                        for _, a in ipairs(npcList()) do if valid(a) then hitIt(a, false) end end
                        for _, v in ipairs(carList()) do if valid(v) then hitIt(v, true) end end
                    end
                    -- (hidden for its whole life; the knock-back once, at its fuse or when it's gone:
                    -- a "has it gone off" check read it as gone at once and stopped the hiding)
                    local blasted = false
                    local function blastOnce() if not blasted then blasted = true; blast() end end
                    addJob("psiNoRing", function()
                        if not valid(pr) then blastOnce() return false end
                        if os.clock() > tEnd then blastOnce() end
                        if os.clock() > t0b + 6 then return false end
                        -- (held where it was sent: it bounced and rolled off, so its blast, its ring and
                        -- the knock-back were all in different places, not where you aimed)
                        if os.clock() - t0b > 0.08 and CFG.PSI_BARRAGE_PIN ~= false then
                            pcall(function()
                                local pm = pr.ProjectileMovement or pr.ProjectileMovementComponent or pr.m_pProjectileMovementComponent
                                if pm then pm.Velocity = { X = 0, Y = 0, Z = 0 }; pm.bShouldBounce = false end
                            end)
                            pcall(function() pr:K2_SetActorLocation({ X = at.X, Y = at.Y, Z = at.Z + 10 }, false, {}, true) end)
                        end
                        pcall(function() local l = pr:K2_GetActorLocation(); if type(l.X) == "number" then lastAt = { X = l.X, Y = l.Y, Z = l.Z } end end)
                        noRing(); hideBody()
                        return true
                    end)
                end
                end
            end
            local tt = CFG.PSI_BARRAGE_SEEN_GRENADE and math.min(2.0, dist(me, l) / (CFG.PSI_SHOT_SPEED or 2200)) or 0.05
            -- (the seen-grenade version: a share of health on landing; the hidden one hurts
            -- when it goes off, the Mutant Shockwave way)
            if CFG.PSI_BARRAGE_SEEN_GRENADE or CFG.PSI_BARRAGE_SHOCK == false then
                after(tt, function() if n and valid(n) then sliceHurt(n, CFG.PSI_BARRAGE_SLICE or 0.4, pawn) end end)
            end
            if not state.psiLogged then state.psiLogged = true; wlog("Psi-Barrage: grenade %s", pr and "thrown" or "couldn't be made") end
        end)
    end
    wlog("P%d Psi-Barrage at %d", i, #targets)
end

-- Psychic Tether. LT on someone: they're pulled to you. LT on a second person or a car within
-- a few seconds: the first one is snapped onto it (two people slam together; on a car they
-- stick to it and ride along).
local function aimedCar(pc, pawn, range)
    local me = locOf(pawn)
    if not me then return nil end
    local fx0, fy0 = camDir(pc)
    local best, bestDot = nil, 0.94
    range = (range or 1600) * (CFG.POWER_RANGE_MULT or 2.0)
    for _, v in ipairs(carList()) do
        local l = valid(v) and locOf(v)
        if l then
            local dx, dy = l.X - me.X, l.Y - me.Y
            local d = math.sqrt(dx * dx + dy * dy)
            if d > 50 and d < range then
                local dot = (dx * fx0 + dy * fy0) / d
                if dot > bestDot then best, bestDot = v, dot end
            end
        end
    end
    return best
end
-- drive a limp body toward a moving point until it gets there (or time runs out)
local function pullTo(n, pointFn, seconds, onArrive, maxSpeed)
    goLimp(n)
    local t0 = os.clock()
    -- (a limp person's body flies, their capsule stays put: the body is what's followed, and
    -- the time allowed grows with how far they are)
    local function bodyAt()
        local okM, ml = pcall(function() return n.Mesh:GetSocketLocation(FName("pelvis")) end)
        if okM and ml and type(ml.X) == "number" and (ml.X ~= 0 or ml.Y ~= 0) then return { X = ml.X, Y = ml.Y, Z = ml.Z } end
        local okC, cl = pcall(function() return n.Mesh:K2_GetComponentLocation() end)
        if okC and cl and type(cl.X) == "number" then return { X = cl.X, Y = cl.Y, Z = cl.Z } end
        return locOf(n)
    end
    do
        local l0, a0 = bodyAt(), pointFn()
        if l0 and a0 and maxSpeed then seconds = math.max(seconds or 2.0, dist(l0, a0) / maxSpeed * 2.5 + 1.0) end
    end
    addJob("pull", function()
        if not valid(n) then return false end
        local l, at = bodyAt(), pointFn()
        if not (l and at) then return false end
        local d = dist(l, at)
        if d < 130 then
            pcall(function() n.Mesh:SetAllPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false) end)
            if onArrive then pcall(onArrive) end
            return false
        end
        local sp = math.min(maxSpeed or 2200, 300 + d * (maxSpeed and 10 or 4))
        local v = { X = (at.X - l.X) / d * sp, Y = (at.Y - l.Y) / d * sp, Z = (at.Z - l.Z) / d * sp + 120 }
        fling(n, v, false)
        return os.clock() - t0 < (seconds or 2.0)
    end)
end
-- Psychic Tether = a psychic grapple: LT fires it straight where you're looking (no lock-on),
-- up to TETHER_RANGE away, and pulls Crypto to whatever it hits. LT again lets go.
CAST.tether = function(i, p, pc, pawn, pressed, lt)
    -- LT: as it always was - a person is pulled to you at once, anything else pulls you to it.
    -- L3 (its second use): on a person, hooks them on the rope; L3 again on another person, a
    -- car or any spot ties them to it. (Telling a tap from a hold on LT was too hard in play.)
    local l3 = kbDown(pc, "Gamepad_LeftThumbstick") or (i == 1 and kbDown(pc, "MiddleMouseButton"))
    -- R3: the spider legs on and off - a clean tap only (state.stickTap: not with L3, PK, a
    -- shoulder button, the wheel...)
    if state.stickTap and state.stickTap(i, pc, pawn, "R3") and state.spiderToggle and CFG.SPIDER_LEGS ~= false then pcall(state.spiderToggle, i, pawn) end
    -- L3: a clean tap, on letting go
    local l3edge = false
    if state.stickTap then l3edge = state.stickTap(i, pc, pawn, "L3") else l3edge = l3 and not p.tetherL3 end
    p.tetherL3 = l3
    local hookMode = false
    if l3edge and CFG.TETHER_CHAIN ~= false then
        local hk = p.tetherHook
        if hk and valid(hk.n) and os.clock() - hk.t < (CFG.TETHER_HOOK_SECONDS or 12) then
            p.tetherHook = nil
            local ok, err = pcall(hk.go, true)
            if not ok then wlog("P%d Psychic Tether failed: %s", i, tostring(err)) end
            return
        end
        p.tetherHook = nil
        hookMode = true
        pressed = true
    end
    if not pressed then return end
    if p.grapple then p.grapple.stop = true return end
    local from, dir = nil, nil
    pcall(function()
        local cm = pc.PlayerCameraManager
        from = cm:GetCameraLocation()
        local r = cm:GetCameraRotation()
        local y, pt = math.rad(r.Yaw), math.rad(r.Pitch)
        dir = { X = math.cos(pt) * math.cos(y), Y = math.cos(pt) * math.sin(y), Z = math.sin(pt) }
    end)
    if not (from and dir) then return end
    -- (the full reach, through the real crosshair, past Crypto's own gun and jetpack)
    local range = math.max(CFG.TETHER_RANGE or 0, CFG.TETHER_MAX_RANGE or 20000)
    local at = nil
    if state.aimHit then
        local a2, d2 = state.aimHit(pc, pawn, range)
        at = a2
        if d2 then dir = d2 end
    end
    if not at then wlog("P%d Psychic Tether: nothing to grab within reach", i) return end
    -- caught a person: they're yanked to you (PK the other way round); whoever is under the
    -- crosshair counts too (the aim point alone missed people)
    -- (a person only when the crosshair is really on them: aiming at a building near people
    -- grabbed one of them instead of pulling Crypto to the building)
    local caught, bestD = nil, CFG.TETHER_CATCH or 220
    do
        local n0 = aimedNPC(pc, pawn, math.min(range, CFG.TETHER_PERSON_RANGE or 6000))
        local l0 = n0 and locOf(n0)
        if l0 and dist(l0, at) < (CFG.TETHER_ON_PERSON or 350) then caught, bestD = n0, 0 end
    end
    for _, n in ipairs(npcList()) do
        local l = valid(n) and locOf(n)
        if l and bestD > 0 then
            local d = dist(l, at)
            if d < bestD then caught, bestD = n, d end
        end
    end
    -- (L3 hooks cars too: car to car, car to a post...)
    local caughtCar = false
    if hookMode and not caught then
        for _, v in ipairs(carList()) do
            local vl = valid(v) and locOf(v)
            if vl and dist(vl, at) < (CFG.TETHER_CAR_REACH or 500) then caught, caughtCar = v, true break end
        end
    end
    if hookMode and not caught then wlog("P%d Psychic Tether (L3): aim at a person or a car to hook it", i) return end
    if not spend(p, 1) then wlog("P%d: not enough concentration", i) return end
    wlog("P%d Psychic Tether: %s", i, caught and ((hookMode and "hooked " or "caught ") .. OK.nameOf(caught)) or "no one caught: grappling to the spot")
    if caught then
        local function go(chained)
            local anchor, anchorAt, anchorName, pin = nil, nil, nil, nil
            if chained then
                -- what the other end is tied to: whoever or whatever is under the crosshair now
                local at2 = state.aimHit and state.aimHit(pc, pawn, range)
                local n2 = aimedNPC(pc, pawn, math.min(range, CFG.TETHER_PERSON_RANGE or 6000))
                local l2 = n2 and locOf(n2)
                if n2 and n2 ~= caught and l2 and (not at2 or dist(l2, at2) < 400) then
                    anchor, anchorName = n2, OK.nameOf(n2)
                elseif at2 then
                    for _, v in ipairs(carList()) do
                        local vl = valid(v) and locOf(v)
                        if vl and dist(vl, at2) < 450 and OK.keyOf(v) ~= OK.keyOf(caught) then anchor, anchorName = v, "a car" break end
                    end
                    if not anchor then
                        pin = spawnSphere(at2, 0.25, { R = 1, G = 1, B = 1, A = 1 })
                        anchor, anchorAt, anchorName = pin, at2, "the spot you aimed at"
                    end
                end
            end
            local function hand()
                if anchorAt then return anchorAt end
                if anchor then return valid(anchor) and locOf(anchor) or nil end
                local l = locOf(pawn)
                if not l then return nil end
                -- just in front of Crypto
                return { X = l.X + dir.X * 160, Y = l.Y + dir.Y * 160, Z = l.Z + 40 }
            end
            if CFG.TETHER_ARC == true then pcall(arcTo, pawn, caught, 0.9) end
            -- the same white lightning rope to the person while they're pulled in
            local tieFor = CFG.TETHER_TIE_SECONDS or 10
            if CFG.TETHER_LINK ~= false and state.linkToPoint then
                local tEnd = os.clock() + (CFG.TETHER_YANK_SECONDS or 4) + ((anchor or anchorAt) and tieFor or 0)
                local savedHand = CFG.TETHER_HAND
                if anchor then CFG.TETHER_HAND = false end   -- (the rope runs from the anchor, not his hand)
                pcall(state.linkToPoint, anchor or pawn, function()
                    local hp = nil
                    pcall(function() hp = caught.Mesh:GetSocketLocation(FName("spine_03")) end)
                    if not (hp and (hp.X ~= 0 or hp.Y ~= 0)) then hp = locOf(caught) end
                    return hp
                end, CFG.TETHER_COLOR or { R = 1, G = 1, B = 1 }, function()
                    if anchor or anchorAt then return os.clock() > tEnd or not valid(caught) or (anchor and not valid(anchor)) end
                    local l0, m0 = locOf(caught), locOf(pawn)
                    return os.clock() > tEnd or not valid(caught) or (l0 and m0 and dist(l0, m0) < 200)
                end)
                CFG.TETHER_HAND = savedHand
            end
            -- (the ragdoll pull only moved them for a moment, then they dropped: now they're flown
            -- on their feet, launched toward Crypto every frame, and go limp when they get there)
            local t0 = os.clock()
            local spd = CFG.TETHER_YANK_SPEED or 4500
            local tiedAt = nil
            local rope = CFG.TETHER_ROPE or 260
            if caughtCar then rope = CFG.TETHER_CAR_ROPE or 450 end
            -- (people pulled go limp - a ragdoll on the end of the rope - and stay where it
            -- leaves them, instead of walking back to where they were)
            if not caughtCar and CFG.TETHER_RAGDOLL ~= false then pcall(goLimp, caught) end
            local lastT = os.clock()
            local caughtCarOff = false
            addJob("tetherYank", function()
                if not valid(caught) or (state.deadChar and state.deadChar(caught)) or (anchor and not anchorAt and not valid(anchor)) then
                    if pin and valid(pin) then pcall(function() pin:K2_DestroyActor() end) end
                    return false
                end
                local l, h = locOf(caught), hand()
                if not (l and h) then return false end
                local dx, dy, dz = h.X - l.X, h.Y - l.Y, h.Z - l.Z
                local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                local nowT = os.clock()
                local dtT = math.min(0.05, nowT - lastT)
                lastT = nowT
                if caughtCar then
                    -- (its driver off while it's on the rope - the traffic's own driving took it
                    -- back to its road - and back on a few seconds after it's let go)
                    if not caughtCarOff and state.vehicleDriverOff and not (state.vehicleDrivenKey and state.vehicleDrivenKey(OK.keyOf(caught))) then
                        caughtCarOff = true
                        pcall(state.vehicleDriverOff, caught, true)
                        local cv = caught
                        after(tieFor + (CFG.TETHER_YANK_SECONDS or 4) + 3, function() if valid(cv) and not (state.vehicleDrivenKey and state.vehicleDrivenKey(OK.keyOf(cv))) then pcall(state.vehicleDriverOff, cv, false) end end)
                    end
                    -- a car on the rope: hauled along behind (or to) whatever it's tied to
                    if (anchor or anchorAt) and not tiedAt and (d < rope or nowT - t0 > (CFG.TETHER_YANK_SECONDS or 4)) then tiedAt = nowT end
                    if tiedAt and nowT - tiedAt > tieFor then
                        if pin and valid(pin) then pcall(function() pin:K2_DestroyActor() end) end
                        return false
                    end
                    if not (anchor or anchorAt) and d < 300 then return false end
                    if d > rope then
                        local st = math.min(d - rope, (CFG.TETHER_CAR_SPEED or 2500) * dtT)
                        -- (swept: a wall or a building stops it - it went straight through them)
                        local moved = true
                        pcall(function() moved = caught:K2_SetActorLocation({ X = l.X + dx / d * st, Y = l.Y + dy / d * st, Z = l.Z + math.max(0, dz / d * st) }, true, {}, false) end)
                        -- (stuck on something: lifted over it a little)
                        if moved == false then pcall(function() caught:K2_SetActorLocation({ X = l.X, Y = l.Y, Z = l.Z + 40 }, true, {}, false) end) end
                        pcall(function() caught.RootComponent:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = 0 }, false, FName("None")) end)
                    end
                    return true
                end
                if anchor or anchorAt then
                    -- tied: kept on a short rope to it (dragged behind a car, hung from a post,
                    -- stuck to another person) until the rope gives out
                    if not tiedAt and (d < rope or os.clock() - t0 > (CFG.TETHER_YANK_SECONDS or 4)) then tiedAt = os.clock() end
                    if tiedAt then
                        if os.clock() - tiedAt > tieFor then
                            if pin and valid(pin) then pcall(function() pin:K2_DestroyActor() end) end
                            return false
                        end
                        if d < rope then return true end
                    end
                    -- a person on the other end comes too (half as fast)
                    if anchor and anchor ~= pin and not anchorAt and anchorName ~= "a car" and d > 1 then
                        pcall(function() anchor:LaunchCharacter({ X = -dx / d * 900, Y = -dy / d * 900, Z = 150 }, true, true) end)
                    end
                elseif d < 170 or os.clock() - t0 > (CFG.TETHER_YANK_SECONDS or 4) then
                    pcall(function() caught:LaunchCharacter({ X = 0, Y = 0, Z = 0 }, true, true) end)
                    pcall(goLimp, caught)
                    return false
                end
                local sp = math.min(spd, 400 + d * 6)
                -- already limp (a ragdoll): launching does nothing to a ragdoll, so its body is
                -- flown instead (and the capsule follows it)
                local limp = false
                pcall(function() limp = caught.Mesh:IsSimulatingPhysics(FName("None")) end)
                if not limp then pcall(function() limp = caught.Mesh:IsAnySimulatingPhysics() end) end
                if limp then
                    local pl = nil
                    pcall(function() pl = caught.Mesh:GetSocketLocation(FName("pelvis")) end)
                    if pl and type(pl.X) == "number" and (pl.X ~= 0 or pl.Y ~= 0) then
                        dx, dy, dz = h.X - pl.X, h.Y - pl.Y, h.Z - pl.Z
                        d = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
                        if d < 170 and not (anchor or anchorAt) then return false end
                        if (anchor or anchorAt) and tiedAt and d < rope then return true end
                        sp = math.min(spd, 400 + d * 6)
                    end
                    pcall(function() caught.Mesh:SetAllPhysicsLinearVelocity({ X = dx / d * sp, Y = dy / d * sp, Z = dz / d * sp + 200 }, false) end)
                else
                    pcall(function() caught:LaunchCharacter({ X = dx / d * sp, Y = dy / d * sp, Z = dz / d * sp + 260 }, true, true) end)
                end
                return true
            end)
            mark(caught, "Psychic Tether", 1.2)
            if anchorName then wlog("P%d Psychic Tether: %s tied to %s", i, OK.nameOf(caught), anchorName)
            else wlog("P%d Psychic Tether: yanked %s from %.0f m", i, OK.nameOf(caught), (locOf(pawn) and dist(locOf(pawn), at) or 0) / 100) end
        end
        if hookMode then
            -- hooked: the white rope holds them while you aim the other end (L3 again)
            p.tetherHook = { n = caught, t = os.clock(), go = go }
            local hk = p.tetherHook
            if state.linkToPoint then
                pcall(state.linkToPoint, pawn, function()
                    local hp = nil
                    pcall(function() hp = caught.Mesh:GetSocketLocation(FName("spine_03")) end)
                    if not (hp and (hp.X ~= 0 or hp.Y ~= 0)) then hp = locOf(caught) end
                    return hp
                end, CFG.TETHER_COLOR or { R = 1, G = 1, B = 1 }, function() return p.tetherHook ~= hk or not valid(caught) or os.clock() - hk.t > (CFG.TETHER_HOOK_SECONDS or 12) end)
            end
            if state.toast then pcall(state.toast, "Hooked - aim at a person, car or spot and press L3 to tie them", 2.5) end
        else
            local ok, err = pcall(go, false)
            if not ok then wlog("P%d Psychic Tether failed: %s", i, tostring(err)) end
        end
        return
    end
    -- a car: the rope hooks its roof and follows it, so you're pulled up on top of it
    local onCar = nil
    if CFG.TETHER_CAR_ROOF ~= false then
        for _, v in ipairs(carList()) do
            local vl = valid(v) and locOf(v)
            if vl and dist(vl, at) < (CFG.TETHER_CAR_REACH or 500) then onCar = v break end
        end
    end
    local function roofOf(v)
        local o, e = { X = 0, Y = 0, Z = 0 }, { X = 0, Y = 0, Z = 0 }
        local ok = pcall(function() v:GetActorBounds(true, o, e) end)
        if ok and type(o.Z) == "number" and type(e.Z) == "number" and e.Z > 1 then return { X = o.X, Y = o.Y, Z = o.Z + e.Z + (CFG.TETHER_ROOF_LIFT or 70) } end
        local l = locOf(v)
        return l and { X = l.X, Y = l.Y, Z = l.Z + 220 } or nil
    end
    if onCar then
        local r = roofOf(onCar)
        if r then at.X, at.Y, at.Z = r.X, r.Y, r.Z; wlog("P%d Psychic Tether: hooked a car's roof", i) else onCar = nil end
    end
    local hook = spawnSphere(at, 0.35, { R = 0.3, G = 0.9, B = 1.0, A = 1 })   -- where it caught
    local g = { stop = false }
    p.grapple = g
    if onCar then
        -- (the hook rides on the car while the rope holds)
        addJob("tetherCarRoof", function()
            if g.stop or p.grapple ~= g or not valid(onCar) then return false end
            local r = roofOf(onCar)
            if r then
                at.X, at.Y, at.Z = r.X, r.Y, r.Z
                if valid(hook) then pcall(function() hook:K2_SetActorLocation(r, false, {}, true) end) end
            end
            return true
        end)
    end
    local t0 = os.clock()
    local function hand()
        local l = locOf(pawn)
        return l and { X = l.X, Y = l.Y, Z = l.Z + 60 } or nil
    end
    -- the rope: the Zap-O-Matic beam held from Crypto to the hook, or a thin cyan cylinder
    -- the rope: the mind-link's lightning, white, from his hand to the hook (the cylinder
    -- only if that can't be made)
    if CFG.TETHER_LINK ~= false and state.linkToPoint then
        local okR, r = pcall(state.linkToPoint, pawn, function() return at end, CFG.TETHER_COLOR or { R = 1, G = 1, B = 1 }, function() return g.stop or p.grapple ~= g end)
        if okR and r then g.beam = r end
    end
    if CFG.TETHER_ZAP_ROPE == true then g.beam = arcTo(pawn, nil, 30, { force = true, fromFn = hand, toFn = function() return at end }) end
    if not g.beam then
        local cyl = StaticFindObject("/Engine/BasicShapes/Cylinder.Cylinder")
        if not valid(cyl) then pcall(function() cyl = LoadAsset("/Engine/BasicShapes/Cylinder.Cylinder") end) end
        if valid(cyl) then
            g.rope = spawnMeshActor(at, cyl)
            pcall(function()
                local smc = g.rope.StaticMeshComponent
                smc:SetCollisionEnabled(0)
                -- glowing psychic cyan: the game's hologram material, bright; plain shape material if that's missing
                local holo = StaticFindObject(CFG.CLOAK_MATERIAL ~= "" and CFG.CLOAK_MATERIAL or "/Game/VFX/Materials/Meshes/M_Hologram_01.M_Hologram_01")
                if valid(holo) then
                    local mid = smc:CreateDynamicMaterialInstance(0, holo)
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_Opacity"), 0.9) end)
                    pcall(function() mid:SetScalarParameterValue(FName("HoloLine_Opacity"), 1.0) end)
                    pcall(function() mid:SetScalarParameterValue(FName("HoloLine_GapOpacity"), 0.9) end)
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_Emissive"), 25.0) end)
                    pcall(function() mid:SetVectorParameterValue(FName("Holo_TintColor"), { R = 0.2, G = 0.9, B = 1.0, A = 1 }) end)
                    pcall(function() mid:SetVectorParameterValue(FName("Holo_BaseColor"), { R = 0.2, G = 0.9, B = 1.0, A = 1 }) end)
                else
                    local parent = StaticFindObject(SHAPE_MAT)
                    if not valid(parent) then parent = smc:GetMaterial(0) end
                    smc:CreateDynamicMaterialInstance(0, parent):SetVectorParameterValue(FName("Color"), { R = 0.3, G = 0.9, B = 1.0, A = 1 })
                end
            end)
        end
    end
    -- swing physics: a rope of fixed length that slowly reels in. Gravity and your own air
    -- control keep working; the rope only stops you flying further away than its length.
    local me0 = locOf(pawn) or from
    local L = dist(me0, at)
    local cm = nil
    pcall(function() cm = pawn.CharacterMovement end)
    pcall(function() cm:SetMovementMode(3, 0) end)   -- falling (so gravity swings you)
    -- a small kick toward the hook to start the swing
    pcall(function()
        local d0 = math.max(1, L)
        local k0 = math.max(CFG.TETHER_KICK or 0, CFG.TETHER_MAX_KICK or 3600)
        pawn:LaunchCharacter({ X = (at.X - me0.X) / d0 * k0, Y = (at.Y - me0.Y) / d0 * k0, Z = math.max(900, (at.Z - me0.Z) / d0 * k0) }, false, false)
    end)
    addJob("grapple", function(dt)
        if g.stop or not valid(pawn) then return false end
        local me = locOf(pawn)
        if not me then return false end
        local elapsed = os.clock() - t0
        -- let go of LT: the rope lets go and you fly on with the swing's speed (a web-swing:
        -- hold to swing, let go at the bottom to fly, grab the next building)
        if CFG.TETHER_HOLD ~= false and elapsed > 0.15 then
            local held = kbDown(pc, "Gamepad_LeftTrigger") or kbDown(pc, "RightMouseButton")
            if not held then
                g.lt0 = g.lt0 or os.clock()
                if os.clock() - g.lt0 > 0.08 then return false end
            else g.lt0 = nil end
        end
        if elapsed > (CFG.TETHER_SECONDS or 8) then return false end
        L = math.max(150, L - math.max(CFG.TETHER_REEL or 0, CFG.TETHER_MAX_REEL or 1100) * dt)
        local dx, dy, dz = me.X - at.X, me.Y - at.Y, me.Z - at.Z
        local d = math.sqrt(dx * dx + dy * dy + dz * dz)
        if d < 170 then return false end
        local nx, ny, nz = dx / d, dy / d, dz / d          -- out from the hook
        -- stay in the air the whole swing (walking friction on landing made it stutter)
        pcall(function() if cm.MovementMode ~= 3 then cm:SetMovementMode(3, 0) end end)
        -- the rope (cylinder) from hand to hook
        if g.rope and valid(g.rope) then
            pcall(function()
                local h = hand() or me
                local rx, ry, rz = at.X - h.X, at.Y - h.Y, at.Z - h.Z
                local rl = math.max(1, math.sqrt(rx * rx + ry * ry + rz * rz))
                g.rope:K2_SetActorLocation({ X = (h.X + at.X) / 2, Y = (h.Y + at.Y) / 2, Z = (h.Z + at.Z) / 2 }, false, {}, true)
                g.rope:K2_SetActorRotation({ Pitch = math.deg(math.atan(rz, math.sqrt(rx * rx + ry * ry))) - 90, Yaw = math.deg(math.atan(ry, rx)), Roll = 0 }, false)
                g.rope:SetActorScale3D({ X = 0.05, Y = 0.05, Z = rl / 100 })
            end)
        end
        if d <= L then
            -- slack: a strong pull toward the hook so you keep flying
            pcall(function()
                local gv = pawn:GetVelocity()
                -- (eased in over the first moments, so the pull builds instead of jerking)
                local ramp = CFG.TETHER_RAMP and math.min(1, 0.35 + elapsed / CFG.TETHER_RAMP) or 1   -- (off: the easing made buildings feel weak)
                local pull = (CFG.TETHER_PULL or 3500) * dt * ramp
                local v2 = { X = gv.X - nx * pull, Y = gv.Y - ny * pull, Z = gv.Z - nz * pull + (CFG.TETHER_LIFT or 900) * dt }
                -- the game's own launch (writing the speed straight into the movement didn't stick)
                pawn:LaunchCharacter(v2, true, true)
            end)
            return true
        end
        local v = nil
        pcall(function() local gv = pawn:GetVelocity(); v = { X = gv.X, Y = gv.Y, Z = gv.Z } end)
        if not v then return true end
        -- take away the part of the speed that pulls the rope longer, then pull back to length
        local out = v.X * nx + v.Y * ny + v.Z * nz
        if out > 0 then v = { X = v.X - out * nx, Y = v.Y - out * ny, Z = v.Z - out * nz } end
        local fix = math.min(900, (d - L) * 3)   -- gentle: a hard snap back made it jerky
        v = { X = v.X - nx * fix, Y = v.Y - ny * fix, Z = v.Z - nz * fix }
        local sp = math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z)
        if sp > CFG.TETHER_SPEED then local k = CFG.TETHER_SPEED / sp; v = { X = v.X * k, Y = v.Y * k, Z = v.Z * k } end
        -- (eased toward the rope's speed rather than set at once: the snap from slack to taut
        -- was the jerk in the pull)
        if (CFG.TETHER_SMOOTH or 0) > 0 then   -- (off: the rope went soft on buildings)
            pcall(function()
                local gv = pawn:GetVelocity()
                local a = math.min(1, (dt or 0.016) * (CFG.TETHER_SMOOTH or 10))
                v = { X = gv.X + (v.X - gv.X) * a, Y = gv.Y + (v.Y - gv.Y) * a, Z = gv.Z + (v.Z - gv.Z) * a }
            end)
        end
        pcall(function() pawn:LaunchCharacter(v, true, true) end)
        return true
    end, function()
        destroy(hook); destroy(g.rope)
        if g.beam and valid(g.beam) then pcall(function() g.beam:StopBeam() end); pcall(function() g.beam:K2_DestroyActor() end) end
        if p.grapple == g then p.grapple = nil end
    end)
    wlog("P%d Psychic Tether: grappling to a point %.0f m away", i, dist(locOf(pawn) or from, at) / 100)
end

------------------------------------------------------------------------------------------
-- Game assets the powers borrow are loaded a while after a map starts, never in the middle of
-- casting (loading while a mission streams in crashed the game when the drone came out).
local DRONE_MESH = "/Game/Meshes/Furon_Tech/Orthopox_Drone.Orthopox_Drone"
local DRONE_FX = "/Game/VFX/CutScenes/Generic/PFX_PoxDroneEngine.PFX_PoxDroneEngine"
local DRONE_SHOT = "/Game/Blueprints/Projectiles/BP_ProjectileDisintegrationRay_Smaller.BP_ProjectileDisintegrationRay_Smaller_C"
-- A loaded asset nothing uses is thrown away by the engine again, so a hidden "keeper"
-- object uses each of them for as long as the map is loaded.
local keeper = nil
local function preloadPowerAssets()
    -- Loading from disk while a map is still streaming in freezes the game for good (picture
    -- stuck, sound going): wait until the map has been up for a while, however this got called
    -- in a live map a load from disk can lock the game up for good, so this only runs in the
    -- main menu (powers load what they need when used; the watchdog names any that hang)
    local wn = OK.getWorld() and OK.nameOf(OK.getWorld()) or ""
    local inMenu = wn:find("/Menus/", 1, true) ~= nil
    -- never inside a live map: the big maps keep streaming in, and a load from disk then can
    -- lock the game up for good (the drone's model did, 15 s into Santa Modesta)
    if not inMenu and not CFG.PRELOAD_IN_MAP then return end
    local q = state.mapQuietUntil or 0
    if q == math.huge or os.clock() < q + (CFG.ASSET_LOAD_WAIT or 15) then
        if not state.powerAssetsWaiting then
            state.powerAssetsWaiting = true
            OK.later(3, "powerAssets", function() state.powerAssetsWaiting = false; preloadPowerAssets() end)
        end
        return
    end
    -- in a live map only plain models, effects and materials are loaded (the game's blueprints
    -- only in the main menu: one of those locked the game up when loaded in a map)
    local list = { DRONE_MESH, DRONE_FX, CFG.CLOAK_MATERIAL, SPHERE, CYLINDER }
    if inMenu or CFG.PRELOAD_IN_MAP then
        list[6], list[7], list[8] = nil, nil, nil
        -- (the psi mutants' attacks too, once the mod has seen them)
        local extra = {}
        for _, v in pairs(psiClasses or {}) do extra[#extra + 1] = v end
        pcall(function() if state.loadClass then wlog("Power assets: green haybale explosion %s", (state.loadClass(OVERLOAD_BOOMS[1]) and state.loadClass(OVERLOAD_BOOMS[2])) and "loaded" or "partly found") end end)
        list[6], list[7], list[8] = DRONE_SHOT, extra[1], extra[2]
    end
    for li = 1, 8 do
        local path = list[li]   -- (some can be missing: a plain loop over the slots)
        if path and path ~= "" and not valid(StaticFindObject(path)) then
            state.curSub = "preload " .. path
            local ok = pcall(function() LoadAsset(path) end)
            state.curSub = nil
            wlog("Power assets: %s %s", path:match("[^/]+$"), ok and valid(StaticFindObject(path)) and "loaded" or "not found")
        end
    end
    if valid(keeper) then return end
    local ok, a = pcall(function()
        return OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), { X = 0, Y = 0, Z = -50000 }, { Pitch = 0, Yaw = 0, Roll = 0 })
    end)
    if not (ok and valid(a)) then wlog("Power assets: keeper not made") return end
    keeper = a
    pcall(function() a:SetActorHiddenInGame(true) end)
    pcall(function() a:SetActorEnableCollision(false) end)
    local smc = a.StaticMeshComponent
    pcall(function() smc:SetMobility(2) end)
    local mesh = StaticFindObject(DRONE_MESH)
    if valid(mesh) then pcall(function() smc:SetStaticMesh(mesh) end) end
    local mat = CFG.CLOAK_MATERIAL ~= "" and StaticFindObject(CFG.CLOAK_MATERIAL) or nil
    if valid(mat) then pcall(function() smc:SetMaterial(0, mat) end) end
    local fx = StaticFindObject(DRONE_FX)
    if valid(fx) then
        pcall(function()
            local c = OK.getStatics():SpawnEmitterAttached(fx, smc, FName("None"), { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, { X = 1, Y = 1, Z = 1 }, 0, false, 0)
            if valid(c) then c:Deactivate() end
        end)
    end
    wlog("Power assets: kept loaded (drone %s, effect %s, cloak %s)", tostring(valid(mesh)), tostring(valid(fx)), tostring(valid(mat)))
end
OK.onWorldChange(function() keeper = nil end)
OK.onWorldChange(function() if OK.later then OK.later(12, "powerAssets", preloadPowerAssets) end end)
if OK.later then OK.later(12, "powerAssets", preloadPowerAssets) end

-- the drone's mark picture: the Zap-O-Matic crosshair if the game has it in memory, else the
-- game's own red "!" over people's heads (never loaded from disk in a live map)
state.sentryMarkName = function()
    local want = CFG.SENTRY_MARKER or "PLACEHOLDER_Crosshair_ZapOMatic"
    if valid(StaticFindObject("/Game/UI/PLACEHOLDERS/" .. want .. "." .. want)) then return want end
    return nil   -- (the "!" sprite drew as a white square)
end
-- every game asset the mod's scripts name, loaded in the main menu (made from the scripts'
-- text: paths that turn up nowhere just log "not found" once)
if state.bankAdd then
    for _, pth in ipairs({
        "/Game/.../X.X_C",
        "/Game/Animation/Characters/_human_animations/male/pistol_01/M_pistol_aim_melee_close.M_pistol_aim_melee_close",
        "/Game/Audio/Cues/Weapon/NPC/s_weap_explosion_cue.s_weap_explosion_cue",
        "/Game/Audio/Cues/Weapon/NPC/s_weap_mutant_pulse_cue.s_weap_mutant_pulse_cue",
        "/Game/Audio/Waves/Music/m_mm04_poolparty_loop.m_mm04_poolparty_loop",
        "/Game/Blueprints/Character/Animals/BP_Animal_Cow_Radioactive.BP_Animal_Cow_Radioactive_C",
        "/Game/Blueprints/Items/Destructibles_Explosives/BP_Item_Explosive_GasBottle.BP_Item_Explosive_GasBottle_C",
        "/Game/Blueprints/Items/Destructibles_Explosives/BP_Item_Explosive_OilBarrel.BP_Item_Explosive_OilBarrel_C",
        "/Game/Blueprints/Items/Destructibles_Explosives/BP_Item_Explosive_RadioactiveHaybale.BP_Item_Explosive_RadioactiveHaybale_C",
        "/Game/Blueprints/Items/Destructibles_Explosives/BP_Item_Explosive_RadioactiveHaystack.BP_Item_Explosive_RadioactiveHaystack_C",
        "/Game/Blueprints/MentalAbilities/BP_MentalAbility_Holobob.BP_MentalAbility_Holobob_C",
        "/Game/Blueprints/MentalAbilities/BP_MentalAbility_Hypnotize_Distract.BP_MentalAbility_Hypnotize_Distract_C",
        "/Game/Blueprints/Projectiles/BP_ProjectileDisintegrationRay_Smaller.BP_ProjectileDisintegrationRay_Smaller_C",
        "/Game/Blueprints/Projectiles/BP_ProjectileMindLinkPulseField.BP_ProjectileMindLinkPulseField_C",
        "/Game/Blueprints/Weapon/Crypto/BP_Zap-O-MaticBeam.BP_Zap-O-MaticBeam_C",
        "/Game/Blueprints/Weapon/PSI/BP_PSYPulse_Link.BP_PSYPulse_Link_C",
        "/Game/Blueprints/Weapon/UFO/BP_DeathRayBeam.BP_DeathRayBeam_C",
        "/Game/Meshes/Characters/Attachments/Crypto_Antenna_Helmet.Crypto_Antenna_Helmet",
        "/Game/Meshes/Characters/Attachments/Crypto_sombrero.Crypto_sombrero",
        "/Game/Meshes/Characters/crypto.Crypto",
        "/Game/Meshes/Characters/crypto_24K_skeletal_mesh.crypto_24K_skeletal_mesh",
        "/Game/Meshes/Characters/crypto_OG137.crypto_OG137",
        "/Game/Meshes/Characters/crypto_camouflage.crypto_camouflage",
        "/Game/Meshes/Characters/crypto_clown.crypto_clown",
        "/Game/Meshes/Characters/crypto_cowboy_skin.crypto_cowboy_skin",
        "/Game/Meshes/Characters/crypto_darksiders_skeletal_mesh.crypto_darksiders_skeletal_mesh",
        "/Game/Meshes/Characters/crypto_elvis_skin.crypto_elvis_skin",
        "/Game/Meshes/Characters/crypto_frost.crypto_frost",
        "/Game/Meshes/Characters/crypto_krampus.crypto_krampus",
        "/Game/Meshes/Characters/crypto_retro_pulp.Crypto_Retro_Pulp",
        "/Game/Meshes/Characters/crypto_xenowolf_skin.crypto_xenowolf_skin",
        "/Game/Meshes/Furon_Tech/Orthopox_Drone.Orthopox_Drone",
        "/Game/UI/PLACEHOLDERS/PLACEHOLDER_Crosshair_ZapOMatic.PLACEHOLDER_Crosshair_ZapOMatic",
        "/Game/UI/Textures/Menu/Frames/icons-skins-%d_png.icons-skins-%d_png",
        "/Game/VFX/Blueprints/PSY/BP_PSY_Shield.BP_PSY_Shield_C",
        "/Game/VFX/CutScenes/Generic/PFX_PoxDroneEngine.PFX_PoxDroneEngine",
        "/Game/VFX/Materials/Meshes/M_Hologram_01.M_Hologram_01",
        "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtractPSI_Explode.PFX_BrainExtractPSI_Explode",
        "/Game/VFX/PFX/Gameplay/MentalAbilities/Hypno/Distract/PFX_Loop_Stun.PFX_Loop_Stun",
        "/Game/VFX/PFX/Gameplay/MentalAbilities/Hypno/Follow/PFX_Loop_Follow.PFX_Loop_Follow",
        "/Game/VFX/PFX/Gameplay/Misc/Cows/PFX_CowExplosion.PFX_CowExplosion",
        "/Game/VFX/PFX/Gameplay/PSY_Mutan/PFX_MutanChanelingTarget_Anticipation.PFX_MutanChanelingTarget_Anticipation",
        "/Game/VFX/PFX/Gameplay/PSY_Mutan/PFX_MutanWave.PFX_MutanWave",
        "/Game/VFX/PFX/Gameplay/Weapons/CharacterDesintegration/PFX_EmbersIonSkeleteonHorizontal.PFX_EmbersIonSkeleteonHorizontal",
        "/Game/VFX/PFX/Gameplay/Weapons/Mech/PFX_ArmquistRemainingFlames.PFX_ArmquistRemainingFlames",
        "/Game/VFX/PFX/Gameplay/Weapons/PFX_IonDetoProjectileTrail.PFX_IonDetoProjectileTrail",
    }) do state.bankAdd(pth) end
end
-- everything the powers borrow goes in the asset bank (loaded in the main menu, kept for the session)
if state.bankAdd then
    for _, pth in ipairs({ DRONE_MESH, DRONE_FX, DRONE_SHOT, SPHERE, SHAPE_MAT, CYLINDER, DISTRACT, HOLOBOB,
        "/Game/VFX/Materials/Meshes/M_Hologram_01.M_Hologram_01",
        "/Game/UI/PLACEHOLDERS/PLACEHOLDER_Crosshair_ZapOMatic.PLACEHOLDER_Crosshair_ZapOMatic" }) do state.bankAdd(pth) end
    for _, pth in ipairs(OVERLOAD_BOOMS or {}) do state.bankAdd(pth) end
    state.bankAdd("/Game/Audio/Waves/Music/m_mm04_poolparty_loop.m_mm04_poolparty_loop")
    if CFG.CLOAK_MATERIAL and CFG.CLOAK_MATERIAL ~= "" then state.bankAdd(CFG.CLOAK_MATERIAL) end
end
-- Furon Sentry Probe: a little drone over your shoulder that zaps enemies near you
default("SENTRY_MARK_SECONDS", 8)      -- Gastro mark: how long the drone goes after who you marked
default("SENTRY_MARK_RANGE", 4000)
default("SENTRY_ORBIT", 380)           -- how far round the marked person it circles (cm)
default("SENTRY_HOVER", 240)           -- ...and how high above them
default("SENTRY_CHARGE_SECONDS", 0.9)  -- hold LT this long for rapid fire
default("SENTRY_RAPID_SECONDS", 3)
default("SENTRY_RAPID_INTERVAL", 0.12)
default("SENTRY_RAPID_SLICE", 0.05)
CAST.sentry = function(i, p, pc, pawn, pressed, held, dt)
    -- with the drone out, LT works like the second game's Gastro launcher
    if p.sentry then
        local s0 = p.sentry
        if s0.skipHold then if not held then s0.skipHold = nil end return end   -- the press that called it
        if held then
            s0.holdT = (s0.holdT or 0) + (dt or 0.03)
            -- (rapid fire taken out: holding does nothing more; picking targets stays)
            if CFG.SENTRY_RAPID == true and s0.holdT >= (CFG.SENTRY_CHARGE_SECONDS or 0.9) and not s0.charged then
                s0.charged = true
                if (p.pool or 0) + 1e-6 >= DOT then
                    p.pool = p.pool - DOT
                    s0.rapidUntil = os.clock() + (CFG.SENTRY_RAPID_SECONDS or 3)
                    s0.zapAt = 0
                    wlog("P%d Sentry Probe: rapid fire!", i)
                else wlog("P%d: not enough concentration for rapid fire", i) end
            end
            return
        end
        local tap = s0.holdT and s0.holdT < 0.35
        s0.holdT, s0.charged = nil, nil
        if not tap then return end
        local n = aimedNPC(pc, pawn, CFG.SENTRY_MARK_RANGE or 4000)
        if n and n ~= s0.mark then
            s0.mark, s0.markUntil = n, os.clock() + (CFG.SENTRY_MARK_SECONDS or 8)
            mark(n, "Furon Sentry Probe", CFG.SENTRY_MARK_SECONDS or 8)
            wlog("P%d Sentry Probe: marked %s", i, OK.nameOf(n))
        elseif n then
            s0.mark = nil
            wlog("P%d Sentry Probe: mark off", i)
        else
            s0.untilT = 0; wlog("P%d Sentry Probe: sent home", i)
        end
        return
    end
    if not pressed then return end
    if (p.pool or 0) < DOT then wlog("P%d: not enough concentration", i) return end
    local me = locOf(pawn)
    if not me then return end
    -- the game's own Orthopox drone model; the cyan ball stays as a fallback
    local drone
    pcall(function()
        local m = StaticFindObject(DRONE_MESH)
        if valid(m) then
            drone = spawnMeshActor(me, m)
            if drone then pcall(function() drone:SetActorScale3D({ X = CFG.SENTRY_SCALE, Y = CFG.SENTRY_SCALE, Z = CFG.SENTRY_SCALE }) end) end
        end
    end)
    if not state.droneMeshLogged then state.droneMeshLogged = true; wlog("Sentry drone: %s", drone and "Orthopox model" or "model not found, using the cyan ball") end
    if not drone then drone = spawnSphere(me, 0.3, CYANC) end
    -- no model in memory (nothing is loaded from disk in a live map): a glowing cyan light
    if not drone then
        pcall(function()
            local light = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.PointLight"), me, { Pitch = 0, Yaw = 0, Roll = 0 })
            local lc = light.PointLightComponent or light.LightComponent
            lc:SetMobility(2)
            lc:SetLightColor({ R = 0.13, G = 0.96, B = 1.0, A = 1 }, true)
            lc:SetIntensity(CFG.SENTRY_LIGHT or 4000)
            pcall(function() lc:SetAttenuationRadius(260) end)
            drone = light
        end)
        if not state.droneLightLogged then state.droneLightLogged = true; wlog("Sentry drone: no model in memory, shown as a cyan light") end
    end
    -- Pox's drone engine glow from the game's own effects, stuck to the drone
    if drone then
        pcall(function()
            local ps = StaticFindObject(DRONE_FX)
            if valid(ps) then
                local comp = OK.getStatics():SpawnEmitterAttached(ps, drone.StaticMeshComponent, FName("None"),
                    { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, { X = 1, Y = 1, Z = 1 }, 0, true, 0)
                if not state.droneFxLogged then state.droneFxLogged = true; wlog("Sentry drone: Pox engine effect %s", valid(comp) and "on" or "didn't start") end
            end
        end)
    end
    local s = { untilT = os.clock() + CFG.SENTRY_SECONDS, zapAt = 0, drone = drone, skipHold = true }
    p.sentry = s
    local myPawn = pawn
    -- ride along on the player (the engine moves it with Crypto every frame, so no stutter);
    -- the mod only adds the little bob
    if drone then
        -- on Crypto's body mesh (it moves smoothly; the collision capsule under it moves in steps)
        s.onMesh = pcall(function() drone:K2_AttachToComponent(myPawn.Mesh, FName("None"), 1, 1, 1, false) end)
        s.attached = s.onMesh or pcall(function() drone:K2_AttachToActor(myPawn, FName("None"), 1, 1, 1, false) end)
        if not state.droneAttachLogged then state.droneAttachLogged = true; wlog("Sentry drone: %s", s.attached and "rides on the player" or "follows by moving (attach failed)") end
    end
    local lastT = os.clock()
    addJob("sentry", function()
        if not valid(myPawn) or os.clock() >= s.untilT then return false end
        -- it runs on the concentration bar (a full bar lasts SENTRY_SECONDS)
        local nowT = os.clock()
        local step = math.min(0.1, nowT - lastT)
        lastT = nowT
        p.pool = (p.pool or 0) - step * (1 / CFG.SENTRY_SECONDS + DOT / CFG.POWER_DOT_SECONDS)
        if p.pool <= 0 then p.pool = 0; wlog("P%d Sentry Probe: out of concentration", i) return false end
        local t = os.clock()
        local rapid = CFG.SENTRY_RAPID == true and (s.rapidUntil or 0) > t
        if s.holdT and s.holdT > 0.2 and not s.charged then
            local f = math.min(1, s.holdT / (CFG.SENTRY_CHARGE_SECONDS or 0.9))
            p.powerLabel = "Sentry Probe  charging " .. string.rep("|", math.floor(f * 6 + 0.5)) .. string.rep(".", 6 - math.floor(f * 6 + 0.5))
        else
            p.powerLabel = rapid and "Sentry Probe  RAPID FIRE" or (s.mark and "Sentry Probe  after your mark" or "Sentry Probe  (tap LT: mark, hold: rapid)")
        end
        local l = locOf(myPawn)
        if not l then return false end
        local fx0, fy0 = camDir(pc)
        local pos
        -- Gastro style: a marked person gets the drone. It leaves your shoulder, circles above
        -- them and keeps on them until the mark runs out, then flies back.
        local markOn = s.mark
        if markOn and (not valid(markOn) or t >= (s.markUntil or 0) or (state.deadChar and state.deadChar(markOn))) then
            s.mark, markOn = nil, nil
        end
        if markOn and valid(drone) then
            if s.attached then
                pcall(function() drone:K2_DetachFromActor(1, 1, 1) end)
                s.attached, s.onMesh, s.flying = false, false, true
                s.pos = locOf(drone)
            end
            s.flying = true
            local ml = locOf(markOn)
            if ml then
                local dtt = math.min(0.1, t - (s.at or t)); s.at = t
                s.orbit = (s.orbit or math.random() * 6.28) + dtt * 0.9
                local r = CFG.SENTRY_ORBIT or 380
                local want2 = { X = ml.X + math.cos(s.orbit) * r, Y = ml.Y + math.sin(s.orbit) * r, Z = ml.Z + (CFG.SENTRY_HOVER or 320) + math.sin(t * 2.3) * 40 }
                s.pos = s.pos or want2
                local k = math.min(1, dtt * 3)
                s.pos = { X = s.pos.X + (want2.X - s.pos.X) * k, Y = s.pos.Y + (want2.Y - s.pos.Y) * k, Z = s.pos.Z + (want2.Z - s.pos.Z) * k }
                pos = s.pos
                moveTo(drone, pos)
                local yaw = math.deg(math.atan(ml.Y - pos.Y, ml.X - pos.X)) + CFG.SENTRY_YAW
                pcall(function() drone:K2_SetActorRotation({ Pitch = 0, Yaw = yaw, Roll = 0 }, false) end)
            end
        end
        if s.attached and valid(drone) then
            -- over the right shoulder, in the player's own space
            pcall(function()
                local root = drone.StaticMeshComponent
                local bob = math.sin(t * 3) * 12
                if s.onMesh then
                    -- the body mesh is turned a quarter round and sits at the feet: its X is
                    -- Crypto's right, its Y his forward
                    root:K2_SetRelativeLocation({ X = 70, Y = -40, Z = (CFG.SENTRY_RIDE_Z or 140) + bob }, false, {}, true)
                    root:K2_SetRelativeRotation({ Pitch = 0, Yaw = 90 + CFG.SENTRY_YAW, Roll = 0 }, false, {}, true)
                else
                    root:K2_SetRelativeLocation({ X = -40, Y = 70, Z = 110 + bob }, false, {}, true)
                    root:K2_SetRelativeRotation({ Pitch = 0, Yaw = CFG.SENTRY_YAW, Roll = 0 }, false, {}, true)
                end
            end)
            pos = locOf(drone) or l
        end
        local want = { X = l.X - fx0 * 40 + fy0 * 70, Y = l.Y - fy0 * 40 - fx0 * 70, Z = l.Z + 110 + math.sin(t * 3) * 12 }
        if not pos then
        -- glide after the shoulder spot instead of snapping to it every frame
        s.pos = s.pos or want
        local dtt = math.min(0.1, t - (s.at or t)); s.at = t
        local k = math.min(1, dtt * 7)
        s.pos = { X = s.pos.X + (want.X - s.pos.X) * k, Y = s.pos.Y + (want.Y - s.pos.Y) * k, Z = s.pos.Z + (want.Z - s.pos.Z) * k }
        pos = s.pos
        moveTo(drone, pos)
        -- back from a mark: on the shoulder again once it's there
        if s.flying and valid(drone) and dist(pos, want) < 120 then
            s.onMesh = pcall(function() drone:K2_AttachToComponent(myPawn.Mesh, FName("None"), 1, 1, 1, false) end)
            s.attached = s.onMesh or pcall(function() drone:K2_AttachToActor(myPawn, FName("None"), 1, 1, 1, false) end)
            s.flying = false
        end
        -- face where the player is looking
        if valid(drone) then
            local yaw = math.deg(math.atan(fy0, fx0)) + CFG.SENTRY_YAW
            pcall(function() drone:K2_SetActorRotation({ Pitch = 0, Yaw = yaw, Roll = 0 }, false) end)
        end
        end
        -- the Zap-O-Matic crosshair over whoever the drone is zapping (on its owner's screen)
        if state.texMarkerAt then
            local tl = valid(s.markOn) and locOf(s.markOn)
            local mkName = state.sentryMarkName()
            if tl and mkName then pcall(state.texMarkerAt, "drone" .. i, pc, mkName, { X = tl.X, Y = tl.Y, Z = tl.Z + 60 }, CFG.SENTRY_MARKER_SIZE or 56)
            elseif state.texMarkerHide then pcall(state.texMarkerHide, "drone" .. i) end
        end
        if t >= s.zapAt then
            local best, bd = nil, CFG.SENTRY_RANGE
            -- a new target is looked for twice a second at most (going through everyone each
            -- rapid-fire shot cost a third of every second); the current one is kept meanwhile
            local keepOld = valid(s.target) and t < (s.scanAt or 0) and not (state.deadChar and state.deadChar(s.target))
            if keepOld then best = s.target end
            if not keepOld then s.scanAt = t + 0.5 end
            for _, n in ipairs(keepOld and {} or npcList()) do
                -- anyone (civilians too), never a player
                -- (distance first: the slower checks only for someone closer than the best so far)
                local nl = valid(n) and locOf(n)
                local d = nl and dist(nl, pos)
                if d and d < bd and (CFG.SENTRY_ENEMIES_ONLY and isEnemy(n) or not CFG.SENTRY_ENEMIES_ONLY) and not isPlayerPawn(n)
                    and not (state.deadChar and state.deadChar(n)) then
                    -- never someone hidden (the game's spare crowd, a snatched or blown-up body):
                    -- the drone kept killing invisible people
                    local okH, hid = pcall(function() return n.bHidden end)
                    if not (okH and hid == true) then best, bd = n, d end
                end
            end
            -- keep zapping the same person while they're alive and in range
            if valid(s.target) and not (state.deadChar and state.deadChar(s.target)) and not (pcall(function() return s.target.bHidden end) and s.target.bHidden == true) then
                local tl = locOf(s.target)
                if tl and dist(tl, pos) < CFG.SENTRY_RANGE * 1.15 then best = s.target end
            end
            if markOn then best = markOn end
            if best then
                s.zapAt = t + (rapid and (CFG.SENTRY_RAPID_INTERVAL or 0.12) or 0.5)
                if best ~= s.target or not (s.arc and valid(s.arc)) then
                    if s.arc and valid(s.arc) then pcall(function() s.arc:StopBeam() end); pcall(function() s.arc:K2_DestroyActor() end) end
                    s.target = best
                    -- one Zap-O-Matic bolt from the drone to them (no chaining), held while it zaps
                    -- the held beam never showed and cost frames: only with SENTRY_BEAM on
                    s.arc = CFG.SENTRY_BEAM and arcTo(myPawn, best, 600, { force = true, fromFn = function()
                        -- from the drone itself (riding on Crypto it has no glide spot, which ended the beam at once)
                        local dl = valid(drone) and locOf(drone)
                        return dl or s.pos or locOf(myPawn)
                    end })
                    if not state.droneShotLogged then state.droneShotLogged = true; wlog("Sentry drone: zapping with the Zap-O-Matic beam (%s)", s.arc and "on" or "no beam") end
                end
                -- real damage: take a slice off their health; the last slice goes through the game's death path
                sliceHurt(best, rapid and (CFG.SENTRY_RAPID_SLICE or 0.05) or (CFG.SENTRY_ZAP_SLICE or 0.12), myPawn)
                s.markOn = best
                -- a bolt you can see, Zap-O-Matic style: a blue streak (the Ion Detonator's trail,
                -- catalog 145) flies from the drone to them on an invisible carrier
                s.boltN = (s.boltN or 0) + 1
                -- (trainer > Combat: the drone can fire one of the collected guns' shots instead)
                local dg = state.droneGunPick and state.npcGuns and state.npcGuns[state.droneGunPick]
                if dg and (not rapid or s.boltN % 2 == 1) then pcall(function()
                    local cls = StaticFindObject(dg.proj)
                    local bl = locOf(best)
                    if valid(cls) and bl and pos then
                        fireProjectile(cls, pos, { X = bl.X, Y = bl.Y, Z = bl.Z + 50 }, myPawn, projSpeed and projSpeed(cls, dg.proj) or 4000, 0)
                        if dg.sound then playSound(dg.sound, pos, 0.6) end
                    end
                end) elseif CFG.SENTRY_BOLT ~= false and (not rapid or s.boltN % 3 == 1) then pcall(function()
                    local bl = locOf(best)
                    if not (bl and pos) then return end
                    local carrier = spawnSphere(pos, 0.1, nil)
                    if not carrier then return end
                    -- its sound: Majestic's alien-tech pistol once that gun is known, the mutants' pulse till then
                    pcall(function()
                        local g = state.npcGuns and state.npcGuns["BP_Weapon_EnemyMajesticAlienTechPistol"]
                        playSound(CFG.SENTRY_BOLT_SOUND or (g and g.sound) or "/Game/Audio/Cues/Weapon/NPC/s_weap_mutant_pulse_cue.s_weap_mutant_pulse_cue", pos, CFG.SENTRY_BOLT_VOLUME or 0.5)
                    end)
                    pcall(function() carrier:SetActorHiddenInGame(false); carrier.StaticMeshComponent:SetVisibility(false, false) end)
                    playFx(CFG.SENTRY_BOLT_FX or "/Game/VFX/PFX/Gameplay/Weapons/PFX_IonDetoProjectileTrail.PFX_IonDetoProjectileTrail", nil, CFG.SENTRY_BOLT_SCALE or 0.6, carrier.StaticMeshComponent)
                    local from0, to0, b0 = { X = pos.X, Y = pos.Y, Z = pos.Z }, { X = bl.X, Y = bl.Y, Z = bl.Z + 50 }, os.clock()
                    addJob("droneBolt", function()
                        local f = (os.clock() - b0) / 0.18
                        if f >= 1.25 or not valid(carrier) then return false end
                        local k = math.min(1, f)
                        moveTo(carrier, { X = from0.X + (to0.X - from0.X) * k, Y = from0.Y + (to0.Y - from0.Y) * k, Z = from0.Z + (to0.Z - from0.Z) * k })
                        return true
                    end, function() destroy(carrier) end)
                end) end
                -- the zap's own hit sparks on them (the Zap-O-Matic beam's hit effect)
                pcall(function()
                    local src = valid(s.arc) and s.arc or nil
                    if not src then pcall(function() local ac = getArcClass(myPawn); if ac then src = ac:GetCDO() end end) end
                    if not s.hitTpl and src then
                        for _, nm in ipairs({ "PFX_hit_loop_01", "PFX_Zap-o-Matic_permanent_01" }) do
                            local okC, comp = pcall(function() return src[nm] end)
                            if okC and valid(comp) then
                                local okT, t = pcall(function() return comp.Template end)
                                if okT and valid(t) then s.hitTpl = t; break end
                            end
                        end
                        if not state.droneHitLogged then state.droneHitLogged = true; wlog("Sentry drone: hit sparks %s", s.hitTpl and OK.shortName(s.hitTpl) or "not found") end
                    end
                    local bl = locOf(best)
                    s.sparkN = (s.sparkN or 0) + 1
                    if s.hitTpl and bl and s.sparkN % 2 == 1 then playFx(s.hitTpl, { X = bl.X, Y = bl.Y, Z = bl.Z + 50 }, 1.0) end   -- every other zap: lighter
                end)
            else
                s.zapAt = t + 0.3
                if s.arc and valid(s.arc) then pcall(function() s.arc:StopBeam() end); pcall(function() s.arc:K2_DestroyActor() end) end
                s.arc, s.target = nil, nil
                s.markOn = nil
            end
        end
        return true
    end, function() destroy(drone); if state.texMarkerHide then pcall(state.texMarkerHide, "drone" .. i) end; if s.arc and valid(s.arc) then pcall(function() s.arc:K2_DestroyActor() end) end; if p.sentry == s then p.sentry = nil; p.powerLabel = nil end; wlog("P%d Sentry Probe gone", i) end)
    wlog("P%d Sentry Probe out (runs on the bar; LT sends it home)%s", i, drone and "" or " (no drone model)")
end

OK.addTickJob("mindPowerFx", 0.0, function()
    local now = os.clock()
    local dt = math.min(0.1, now - (fx.at or now))
    fx.at = now
    if dt <= 0 then return end
    pcall(updateArcs)
    pcall(marksTick)
    local k = 1
    while k <= #fx.jobs do
        local j = fx.jobs[k]
        state.curSub = j.name
        local t0 = os.clock()
        local ok, keep = pcall(j.fn, dt)
        state.fxCost = state.fxCost or {}
        state.fxCost[j.name] = (state.fxCost[j.name] or 0) + (os.clock() - t0)
        state.curSub = nil
        if not ok then wlog("%s failed: %s", j.name, tostring(keep)) end
        if ok and keep then
            k = k + 1
        else
            table.remove(fx.jobs, k)
            if j.cleanup then pcall(j.cleanup) end
        end
    end
    for key, f in pairs(fx.fires) do
        local ok, keep = pcall(fireTick, f, dt)
        if not (ok and keep) then fx.fires[key] = nil end
    end
end)

-- Reading minds refills concentration, like the 2005 game: hold Y (Cortex Scan) on a living
-- person; once the read lands, several dots come back. One read per person every so often.
local readAt = {}   -- npc key -> time it was last read
OK.onWorldChange(function() readAt = {} end)
local function scanTarget(pc, pawn)
    local mental = subObj(pawn, "m_pMentalAbilityComponent")
    local t = nil
    if mental then pcall(function() t = mental:GetCurrentAimTarget() end) end
    if valid(t) and OK.keyOf(t) ~= OK.keyOf(pawn) and t:IsA(StaticFindObject("/Script/Engine.Character")) then
        return t
    end
    -- fall back to whoever is nearest the middle of the screen, close by
    local hit = cone(pc, pawn, 1800, 0.93)
    local best, bd = nil, -1
    local okR, rot = pcall(function() return pc.PlayerCameraManager:GetCameraRotation() end)
    if not okR then return hit[1] and hit[1].n end
    local fx, fy = math.cos(math.rad(rot.Yaw)), math.sin(math.rad(rot.Yaw))
    for _, e in ipairs(hit) do
        local d = e.fx * fx + e.fy * fy
        if d > bd then best, bd = e.n, d end
    end
    return best
end
local scanCache = {}
local function scanAbility(pawn)
    local key = OK.keyOf(pawn)
    local c = scanCache[key]
    if c and os.clock() - c.at < 2.0 and (c.ab == false or valid(c.ab)) then return c.ab or nil end
    local found = nil
    local mental = subObj(pawn, "m_pMentalAbilityComponent")
    if mental then
        for _, ab in ipairs(state.p2Abilities(mental)) do
            if valid(ab) and OK.nameOf(ab):find("CortexScan") then found = ab; break end
        end
    end
    scanCache[key] = { ab = found or false, at = os.clock() }
    return found
end
local function readMinds(i, p, pc, pawn, dt)
    -- the game's own Cortex Scan: the moment it locks onto a new mind, that's a read
    local ab = scanAbility(pawn)
    if ab then
        local t = nil
        pcall(function() local a = ab.m_pActiveTarget; if valid(a) then t = a end end)
        local k = t and OK.keyOf(t) or nil
        if k and k ~= p.scanKey then
            local now = os.clock()
            if not (readAt[k] and now - readAt[k] < CFG.SCAN_SAME_PERSON) then
                readAt[k] = now
                local before = p.pool or 1.0
                p.pool = math.min(1.0, before + CFG.SCAN_REFILL_DOTS * DOT)
                wlog("P%d read a mind: concentration %d -> %d dots", i, math.floor(before / DOT + 0.5), math.floor(p.pool / DOT + 0.5))
            end
        end
        p.scanKey = k
        return
    end
    local y = kbDown(pc, "Gamepad_FaceButton_Top")
    if not y then p.readOn, p.readT = nil, 0 return end
    local t = scanTarget(pc, pawn)
    if not (valid(t) and not (state.deadChar and state.deadChar(t))) then p.readOn, p.readT = nil, 0 return end
    local k = OK.keyOf(t)
    if p.readOn ~= k then p.readOn, p.readT = k, 0 end
    p.readT = (p.readT or 0) + dt
    if p.readT < CFG.SCAN_SECONDS then return end
    local now = os.clock()
    if readAt[k] and now - readAt[k] < CFG.SCAN_SAME_PERSON then return end
    readAt[k] = now
    local before = p.pool or 1.0
    p.pool = math.min(1.0, before + CFG.SCAN_REFILL_DOTS * DOT)
    wlog("P%d read a mind: concentration %d -> %d dots", i, math.floor(before / DOT + 0.5), math.floor(p.pool / DOT + 0.5))
end

-- powers that aim by themselves: while one is picked, the game's LT lock-on finds nothing
-- (its search radius is set to 0, and put back when another power is picked)
local NO_LOCK = { ["Cloak & Deflector"] = true, ["Furon Sentry Probe"] = true, ["Psychic Tether"] = true,
                  ["Free Love"] = true, ["Free Fear"] = true }
local function lockOnFor(p, pawn, pc)
    local pw = POWERS[p.power or 1]
    -- only while LT is down: PK's yellow arcs use the same search, so it stays on otherwise
    -- (every power but Lock-on itself: the lock made Crypto hold his gun fixed, which stiffened
    -- the powers' animations; from the first frame LT is down)
    local ltNow = pc and OK.kbDown(pc, "Gamepad_LeftTrigger") or false
    -- (all the time while another power is picked: it still locked on now and then when it was
    -- only off with LT down; PK's arcs use the same search, so not while RB is held)
    local pkNow = pc and OK.kbDown(pc, "Gamepad_RightShoulder") or false
    local off = pw and pw.name ~= "Lock-on" and not pkNow and true or false
    local fm = subObj(pawn, "m_pFocusComponent")
    if not fm then return end
    if off and not p.lockSaved then
        local okR, r = pcall(function() return fm.m_fAutoLockRadius end)
        local okA, a = pcall(function() return fm.m_fFirstAutoLockMaxAngle end)
        p.lockSaved = { fm = fm, r = okR and r or nil, a = okA and a or nil }
        pcall(function() fm.m_fAutoLockRadius = 0.0 end)
        pcall(function() fm.m_fFirstAutoLockMaxAngle = 0.0 end)
    end
    if off then
        -- drop any lock the game already picked up this press
        pcall(function() if fm.m_pCurrentAutoLockTarget ~= nil and valid(fm.m_pCurrentAutoLockTarget) then fm.m_pCurrentAutoLockTarget = nil end end)
        -- and the game's Focus Mode itself (LT's zoom and snap to a target, the "lock-on" that
        -- stayed): switched off while another power is picked
        if CFG.POWERS_NO_FOCUS ~= false then
            pcall(function() if fm.m_pSnapToTarget ~= nil then fm.m_pSnapToTarget = nil end end)
            if not p.focusOff then
                p.focusOff = fm
                pcall(function() fm:Deactivate() end)
                pcall(function() fm:SetComponentTickEnabled(false) end)
            end
        end
    end
    if not off and p.focusOff then
        local f0 = p.focusOff
        p.focusOff = nil
        if valid(f0) then pcall(function() f0:SetComponentTickEnabled(true) end); pcall(function() f0:Activate(true) end) end
    end
    if off then
    elseif (not off or p.lockSaved and p.lockSaved.fm ~= fm) and p.lockSaved then
        local sv = p.lockSaved
        p.lockSaved = nil
        if valid(sv.fm) then
            if sv.r then pcall(function() sv.fm.m_fAutoLockRadius = sv.r end) end
            if sv.a then pcall(function() sv.fm.m_fFirstAutoLockMaxAngle = sv.a end) end
        end
    end
end

local function powersTick(i, p, pc, pawn)
    pcall(lockOnFor, p, pawn, pc)
    local now = os.clock()
    local dt = math.min(0.1, now - (p.powAt or now))
    p.powAt = now
    p.pool = math.min(1.0, (p.pool or 1.0) + dt * DOT / CFG.POWER_DOT_SECONDS)   -- a dot every few seconds
    if state.endlessConc then p.pool = 1.0 end   -- trainer: endless concentration
    pcall(readMinds, i, p, pc, pawn, dt)
    local pw = POWERS[p.power or 1]
    local lt = kbDown(pc, "Gamepad_LeftTrigger")
    -- (driving a vehicle: LT is its brake, no powers)
    if state.vehiclePilotAt and state.vehiclePilotAt(i) then p.ltWas = lt; return end
    local pressed = lt and not p.ltWas
    p.ltWas = lt
    if not (pw and pw.cast and CAST[pw.cast]) or CFG.MIND_POWERS == false then return end
    if pressed or lt then state.castCtx = { i = i, pawn = pawn, pc = pc, power = pw.name, at = now, links = 0 } end
    local ok, err = pcall(CAST[pw.cast], i, p, pc, pawn, pressed, lt, dt)
    if not ok and not p.castErr then p.castErr = true; wlog("P%d %s failed: %s", i, pw.name, tostring(err)) end
end

OK.addTickJob("mindPowerTimers", 0.1, function()
    local now = os.clock()
    for k = #timers, 1, -1 do
        if now >= timers[k].at then
            local t = table.remove(timers, k)
            pcall(t.fn)
        end
    end
    for k, f in pairs(frozen) do
        local hp = valid(f.n) and OK.healthRatio(f.n) or nil
        local slid = false
        if valid(f.n) and type(hp) == "number" and type(f.hp) == "number" and hp < f.hp - 0.0001
            and CFG.CRYO_SLIDE ~= false and state.cryoSlide and not f.sliding and hp > 0.03 then
            -- hit while frozen: sent sliding like a curling stone (a wall at speed, or a second
            -- hit, shatters them)
            f.sliding, f.hp = true, hp
            local fk, ff = k, f
            local okS = pcall(state.cryoSlide, f.n, f.by, function()
                if frozen[fk] ~= ff then return end
                ff.hp = 2   -- (next pass: shattered)
            end)
            slid = okS
            if not okS then f.sliding = nil end
        end
        if slid then
        elseif valid(f.n) and type(hp) == "number" and type(f.hp) == "number" and (hp < f.hp - 0.0001 or f.hp > 1) then
            -- hit while frozen: shatter
            setFrozen(f.n, false)
            pcall(function()
                local dc = subObj(f.n, "m_pDamageComponent")
                dc:ApplyAndReportDamage(f.n, 100000, f.by, f.by, StaticFindObject("/Script/Engine.DamageType"), true)
            end)
            if state.gameDamage then pcall(state.gameDamage, f.n, 99999, f.by) end   -- make sure they go
            pcall(function() f.n.Mesh:AddImpulse({ X = 0, Y = 0, Z = 300 }, FName("None"), true) end)
            -- (the body can't be broken into pieces: a shattered one is left an icy skeleton -
            -- not robots or bosses)
            if CFG.ICE_BONES ~= false and state.glowSkeleton and not (state.fearIsMachine and state.fearIsMachine(f.n)) then
                local nn = f.n
                after(0.05, function() if valid(nn) then pcall(state.glowSkeleton, nn, CFG.ICE_BONES_COLOR or { R = 0.45, G = 0.85, B = 1.0 }, CFG.ICE_BONES_SECONDS or 30) end end)
            end
            frozen[k] = nil
            wlog("a frozen person shattered")
        elseif now >= f.untilT or not valid(f.n) then
            if valid(f.n) then
                setFrozen(f.n, false)
                -- thawed unhurt: their health back
                if type(f.realHp) == "number" and (OK.healthRatio(f.n) or 0) > 0 then
                    pcall(function() OK.setRatio(OK.stat(f.n, "m_pHealthStat"), f.realHp) end)
                end
            end
            frozen[k] = nil
            for _, pp in ipairs(P) do if pp.cryoAcc then pp.cryoAcc[k] = nil end end
        end
    end
    -- people slowed but not frozen thaw once nobody is freezing them
    for _, pp in ipairs(P) do
        if pp.cryoAcc and not pp.ltWas then
            for k, _ in pairs(pp.cryoAcc) do
                if not frozen[k] then
                    for _, n in ipairs(npcCache) do
                        if valid(n) and OK.keyOf(n) == k then pcall(function() n.CustomTimeDilation = 1.0 end) end
                    end
                    pp.cryoAcc[k] = nil
                end
            end
        end
    end
end)

------------------------------------------------------------------------------------------
-- Every frame
------------------------------------------------------------------------------------------
local function edge(p, pc, key)
    p.down = p.down or {}
    local d = kbDown(pc, key)
    local was = p.down[key]
    p.down[key] = d
    return d and not was
end

local function equip(i, pawn, wi)
    local list, cur, eq = weaponsOf(pawn)
    local w = findWeapon(list, WEAPONS[wi])
    if not (eq and w) then wlog("P%d: %s not found", i, WEAPONS[wi].label) return end
    if valid(cur) and OK.keyOf(cur) == OK.keyOf(w) then return end
    -- remember the one in hand, for the LB quick swap
    for wj, e in ipairs(WEAPONS) do
        local wv = findWeapon(list, e)
        if wv and valid(cur) and OK.keyOf(wv) == OK.keyOf(cur) then P[i].prevWi = wj end
    end
    local ok = pcall(function() eq:RequestWeaponEquipped(w) end)
    if not ok then
        ok = pcall(function() eq:RequestWeaponEquippedByClass(w:GetClass()) end)
    end
    wlog("P%d switches to %s (%s)", i, WEAPONS[wi].label, ok and "ok" or "the game refused")
end

-- Tap LB (shorter than LB_TAP_TIME): swap to the weapon used before, like the game's own
-- quick swap. Hold LB: the wheel.
local function quickSwap(i, pawn)
    -- one switch per tap, whatever happens
    if os.clock() < (P[i].swapAt or 0) then return end
    P[i].swapAt = os.clock() + (CFG.LB_SWAP_COOLDOWN or 0.3)
    local list, cur = weaponsOf(pawn)
    local curWi = nil
    for wi, e in ipairs(WEAPONS) do
        local w = findWeapon(list, e)
        if w and valid(cur) and OK.keyOf(w) == OK.keyOf(cur) then curWi = wi end
    end
    local p = P[i]
    if p.gunPick and CFG.LB_TAP_HUMAN_GUNS ~= false then
        local list = state.gunSlot or {}
        local at = 0
        for k, n in ipairs(list) do if n == p.gunPick then at = k end end
        if #list > 0 then
            p.gunPick = list[at % #list + 1]
            wlog("P%d LB tap: next human gun %s", i, state.gunNice and state.gunNice(p.gunPick) or p.gunPick)
        end
        return
    end
    local want = (CFG.LB_TAP_MODE == "previous") and p.prevWi or nil
    if not (want and want ~= curWi and findWeapon(list, WEAPONS[want])) then
        want = nil
        for step = 1, #WEAPONS do
            local wi = ((curWi or 0) + step - 1) % #WEAPONS + 1
            if wi ~= curWi and findWeapon(list, WEAPONS[wi]) then want = wi break end
        end
    end
    wlog("P%d LB tap: next weapon %s", i, want and WEAPONS[want].label or "nothing (no other weapon found)")
    if want then equip(i, pawn, want) end
end

-- LB belongs to the mod: while the mod's wheel is on and everyone is on foot, every game
-- action on LB (its weapon wheel, its next-weapon) is taken out of the game's button list,
-- so the game's wheel can never open. The mod still reads LB straight from the pad: a quick
-- press cycles weapons, holding opens the mod's wheel. In a saucer, or with the wheel
-- switched off in the trainer, LB is given back to the game. Swaps only happen with LB up
-- on every pad, so the game never sees half a press. Nothing is saved to disk.
;(function()
local lbGate = { removed = nil, noneLogged = false }
local LB_KEY = "Gamepad_LeftShoulder"
local function inputSettings()
    local s0 = StaticFindObject("/Script/Engine.Default__InputSettings")
    return valid(s0) and s0 or nil
end
local function lbCollect(s0)
    local found = {}
    local ok = pcall(function()
        s0.ActionMappings:ForEach(function(_, elem)
            local m = elem:get()
            if m.Key.KeyName:ToString() == LB_KEY then
                found[#found + 1] = { ActionName = FName(m.ActionName:ToString()), bShift = m.bShift, bCtrl = m.bCtrl,
                    bAlt = m.bAlt, bCmd = m.bCmd, Key = { KeyName = FName(LB_KEY) } }
            end
        end)
    end)
    return ok and found or nil
end
local function lbSetTaken(take)
    local s0 = inputSettings()
    if not s0 then return end
    if take then
        local list = lbCollect(s0)
        if not list then return end
        local names = {}
        for k, m in ipairs(list) do
            pcall(function() s0:RemoveActionMapping(m, k == #list) end)
            names[#names + 1] = m.ActionName:ToString()
        end
        lbGate.removed = list
        if #list == 0 and not lbGate.noneLogged then
            lbGate.noneLogged = true
            wlog("LB: the game has no button-list actions on LB (its wheel is read some other way); closing it instead")
        elseif #list > 0 then
            wlog("LB taken from the game (%s): its wheel can't open now", table.concat(names, ", "))
        end
    else
        local list = lbGate.removed or {}
        for k, m in ipairs(list) do pcall(function() s0:AddActionMapping(m, k == #list) end) end
        lbGate.removed = nil
        if #list > 0 then wlog("LB given back to the game") end
    end
end
state.lbGiveBack = function() if lbGate.removed then lbSetTaken(false) end end
local function lbGateTick()
    local pawns, anyDown, allFoot = 0, false, true
    for _, pc in ipairs(controllers()) do
        local pw = getPawn(pc)
        if valid(pw) then
            pawns = pawns + 1
            if not onFoot(pw) then allFoot = false end
        end
        if valid(pc) and kbDown(pc, LB_KEY) then anyDown = true end
    end
    if pawns == 0 then return end                       -- loading: leave it as it is
    local want = CFG.MIND_WHEEL and CFG.LB_TAKE_FROM_GAME ~= false and (allFoot or CFG.SAUCER_WHEEL ~= false) or false
    if want == (lbGate.removed ~= nil) or anyDown then return end
    lbSetTaken(want)
end
-- (ten times a second: it only acts when someone gets in or out of the saucer or the wheel is
-- switched, and reading every pad and body each frame for that was wasted)
OK.addTickJob("lbGate", 0.1, function() pcall(lbGateTick) end)

-- The game's own buttons aren't in the engine's button list: they're in its "input schemes"
-- (Crypto, Holobob, saucer, skating...), each a list of actions with the button patterns that
-- trigger them. The weapon wheel is the action DA_InputAction_Ground_WeaponSelect on LB (found
-- in IS_Focus_Crypto). Its LB pattern is made to need LB held for hours, so it never opens;
-- nothing else on LB is touched (in the skating schemes LB is PK). The button itself is left
-- as it is (changing it to no button crashed the game while a level loaded), and the game's
-- caches aren't forced to rebuild: it picks the change up itself when it next loads its
-- controls. Only in memory, put back when the mod's wheel is switched off.
local WHEEL_ACTIONS = { "WeaponSelect" }
local NEVER = 100000.0
local schemeGate = { moved = {}, logged = {}, at = 0 }
local function schemeName(sc)
    local n = OK.shortName(sc) or ""
    return n
end
-- the schemes whose LB is the mod's: walking (Crypto, Holobob) always, the saucer with the
-- saucer wheel on. Skating keeps its LB (PK there).
local function schemeWanted(sc)
    local n = schemeName(sc)
    if not n:find("Focus", 1, true) then return false end
    if n:find("UFO", 1, true) then return CFG.SAUCER_WHEEL ~= false end
    return true
end
local function isWheelAction(m)
    local n = "(unnamed)"
    pcall(function() local v = OK.shortName(m.m_pInputActionInfo); if v and v ~= "" then n = v end end)
    return true, n
end
local function schemeSet(sc, take)
    local k = OK.keyOf(sc)
    if take then
        if schemeGate.moved[k] then return 0 end
        local moved, info = {}, {}
        pcall(function()
            sc.m_aInputActionMaps:ForEach(function(_, me)
                local m = me:get()
                local yes, n = isWheelAction(m)
                if not yes then return end
                pcall(function()
                    m.m_aInputPatterns:ForEach(function(_, pe)
                        pe:get().m_aInputPatternsElements:ForEach(function(_, ee)
                            local el = ee:get()
                            local k1 = el.m_oKey.KeyName:ToString()
                            local k2 = el.m_oKeySecondary.KeyName:ToString()
                            if k1 == LB_KEY or k2 == LB_KEY then
                                local t0 = el.m_fMinTime
                                moved[#moved + 1] = { el = el, t0 = t0 }
                                info[#info + 1] = string.format("%s state %s min %.2f max %.2f", n, tostring(el.m_oState), t0 or -1, el.m_fMaxTime or -1)
                                el.m_fMinTime = NEVER
                            end
                        end)
                    end)
                end)
            end)
        end)
        schemeGate.moved[k] = { sc = sc, list = moved }
        if #moved > 0 and not schemeGate.logged[k] then
            schemeGate.logged[k] = true
            wlog("LB: the game's own LB actions switched off in %s (%s)", OK.shortName(sc), table.concat(info, "; "))
        end
        return #moved
    else
        local e = schemeGate.moved[k]
        if not e then return 0 end
        for _, mv in ipairs(e.list) do pcall(function() mv.el.m_fMinTime = mv.t0 end) end
        schemeGate.moved[k] = nil
        return #e.list
    end
end
local function schemeTick()
    if os.clock() < schemeGate.at then return end
    schemeGate.at = os.clock() + 1.0
    for _, pc in ipairs(controllers()) do if valid(pc) and kbDown(pc, LB_KEY) then return end end
    pcall(function()
        for _, sc in ipairs(FindAllOf("BFGInputScheme") or {}) do
            if valid(sc) then
                schemeSet(sc, CFG.LB_TAKE_FROM_GAME ~= false and CFG.MIND_WHEEL and schemeWanted(sc) or false)
            end
        end
    end)
    for k, e in pairs(schemeGate.moved) do if not valid(e.sc) then schemeGate.moved[k] = nil end end
end
OK.addTickJob("lbSchemes", 0.25, function() pcall(schemeTick) end)

-- LT's own lock-on / Focus Mode, the same way: while any player has a power other than
-- Lock-on picked, the game's LT actions in the on-foot schemes need LT held for hours, so
-- the game never locks on (the mod reads LT straight from the pad for the powers). Back as
-- they were with Lock-on picked again. Swapped only with LT up on every pad.
local LT_KEYS = { Gamepad_LeftTrigger = true, Gamepad_LeftTriggerAxis = true, RightMouseButton = true }
local ltGate = { moved = {}, logged = {}, at = 0 }
local function ltSet(sc, take)
    local k = OK.keyOf(sc)
    if take then
        if ltGate.moved[k] then return end
        local moved, info = {}, {}
        pcall(function()
            sc.m_aInputActionMaps:ForEach(function(_, me)
                local m = me:get()
                local n = "(unnamed)"
                pcall(function() local v = OK.shortName(m.m_pInputActionInfo); if v and v ~= "" then n = v end end)
                pcall(function()
                    m.m_aInputPatterns:ForEach(function(_, pe)
                        pe:get().m_aInputPatternsElements:ForEach(function(_, ee)
                            local el = ee:get()
                            local k1 = el.m_oKey.KeyName:ToString()
                            local k2 = el.m_oKeySecondary.KeyName:ToString()
                            -- (only the lock-on itself: LT is also part of PK, skating's
                            -- jump and jetpack, and the menus' back)
                            if (LT_KEYS[k1] or LT_KEYS[k2]) and n:find("Focus", 1, true) then
                                moved[#moved + 1] = { el = el, t0 = el.m_fMinTime }
                                info[#info + 1] = n
                                el.m_fMinTime = NEVER
                            end
                        end)
                    end)
                end)
            end)
        end)
        ltGate.moved[k] = { sc = sc, list = moved }
        if #moved > 0 and not ltGate.logged[k] then
            ltGate.logged[k] = true
            wlog("LT: the game's own lock-on switched off in %s (%s)", OK.shortName(sc), table.concat(info, ", "))
        end
    else
        local e = ltGate.moved[k]
        if not e then return end
        for _, mv in ipairs(e.list) do pcall(function() mv.el.m_fMinTime = mv.t0 end) end
        ltGate.moved[k] = nil
    end
end
local function ltWanted()
    if CFG.POWERS_NO_FOCUS == false or not CFG.MIND_WHEEL then return false end
    for i, pc in ipairs(controllers()) do
        local pw = POWERS[(P[i] and P[i].power) or 1]
        if valid(pc) and pw and pw.name ~= "Lock-on" then return true end
    end
    return false
end
OK.addTickJob("ltSchemes", 0.25, function()
    pcall(function()
        for _, pc in ipairs(controllers()) do
            if valid(pc) and (kbDown(pc, "Gamepad_LeftTrigger") or kbDown(pc, "RightMouseButton")) then return end
        end
        local want = ltWanted()
        if want == ltGate.want and os.clock() < ltGate.at then return end
        ltGate.want = want
        ltGate.at = os.clock() + 2.0           -- (new schemes after a map change get it too)
        for _, sc in ipairs(FindAllOf("BFGInputScheme") or {}) do
            if valid(sc) then
                local n = schemeName(sc)
                ltSet(sc, want and not n:find("UFO", 1, true) or false)
            end
        end
        for k, e in pairs(ltGate.moved) do if not valid(e.sc) then ltGate.moved[k] = nil end end
    end)
end)
state.lbSchemesGiveBack = function()
    for _, e in pairs(schemeGate.moved) do if valid(e.sc) then schemeSet(e.sc, false) end end
end
end)()

OK.addTickJob("mindWheel", 0.0, function()
    if not CFG.MIND_WHEEL then
        -- the mod's wheel switched off: the game's own wheel shows again
        local any = false
        for _, v in pairs(state.gameMenuHidden or {}) do any = any or v end
        if any then for _, pc in ipairs(controllers()) do local pw = getPawn(pc); if valid(pw) then pcall(hideGameMenuOf, pw) end end end
        return
    end
    local anyOpen = false
    for i, pc in ipairs(controllers()) do
        local p = P[i]
        local pawn = getPawn(pc)
        local foot = onFoot(pawn)   -- (the same body for the whole pass: asked once, not up to ten times)
        local lbRaw = valid(pc) and kbDown(pc, "Gamepad_LeftShoulder")
        if lbRaw then p.lbRawAt = os.clock() end
        local lb = lbRaw or (p.lbRawAt ~= nil and os.clock() - p.lbRawAt < (CFG.LB_DEBOUNCE or 0.09))
        -- (driving a Puppet: the wheel stays shut, its buttons are the puppet's)
        if state.puppetBusy and state.puppetBusy(i) then lb = false; p.lbRawAt = nil end
        -- (looking after the game's own wheel: every frame while LB is involved, five times a
        -- second otherwise; it cost a lot each frame with two players)
        local idleCheck = lb or (p.lbUpAt and os.clock() - p.lbUpAt < 1.0) or os.clock() - (p.idleAt or 0) > 0.2
        if idleCheck then p.idleAt = os.clock() end
        if valid(pawn) and idleCheck then pcall(hideGameMenuOf, pawn) end
        -- the game's wheel button stays taken away on foot (per body: a new body gets it again)
        if idleCheck and foot and OK.keyOf(pawn) == p.panelPawn and os.clock() >= (p.panelWait or math.huge) then
            local pk = OK.keyOf(pawn)
            if closeGameWheel(pawn) then
                p.gameWheelAt = os.clock()
                if not p.closeLogged then p.closeLogged = true; wlog("P%d: closed the game's own wheel", i) end
            end
        end
        local pkBusy = state.pkHolding and state.pkHolding[i]
        -- the game's own weapon wheel never stays up on foot (it could flash open on LB)
        if foot and (lb or (p.lbUpAt and os.clock() - p.lbUpAt < 1.0)) then pcall(closeGameWheel, pawn) end
        if not lb and p.lbDownAt then p.lbUpAt = os.clock() end
        local tapT = CFG.LB_TAP_TIME or 0.25
        if lb then
            p.lbDownAt = p.lbDownAt or os.clock()
            if not p.lbPressAt then
                p.lbPressAt, p.lbPicked, p.lbWasOpen = os.clock(), false, false
                -- (the weapon in hand when LB went down: opening the wheel must never change it)
                p.lbStartWi = nil
                pcall(function()
                    local list, cur = weaponsOf(pawn)
                    for wi, e in ipairs(WEAPONS) do
                        local w = findWeapon(list, e)
                        if w and valid(cur) and OK.keyOf(w) == OK.keyOf(cur) then p.lbStartWi = wi end
                    end
                end)
            end
            if p.overlay then p.lbWasOpen = true end
            -- Crypto's own buttons pause from the moment LB goes down (the game's own wheel
            -- flashed open during the short wait for a tap)
            if foot and not state.trainerOpen and not pkBusy and not p.inputOff then
                pcall(function() pawn:DisableInput(pc) end)
                p.inputOff = { pawn = pawn, pc = pc }
            end
            if foot then pcall(closeGameWheel, pawn) end
        else
            if p.lbDownAt and not p.overlay and not p.inputOff and os.clock() - p.lbDownAt < tapT
               and foot and not state.trainerOpen and not pkBusy then
                quickSwap(i, pawn)
                p.lbPressAt = nil
            end
            p.lbDownAt = nil
        end
        local lbHeld = lb and (p.overlay or os.clock() - p.lbDownAt >= tapT)
        if lbHeld and foot and not state.trainerOpen and not pkBusy then
            anyOpen = true
            -- while choosing, Crypto's own buttons are paused (the trainer menu does the same);
            -- the mod still reads the pad directly. The game's button list is never edited.
            if not p.inputOff then
                pcall(function() pawn:DisableInput(pc) end)
                p.inputOff = { pawn = pawn, pc = pc }
                if CFG.WHEEL_PROTECT then wheelProtect(pawn, true) end
            end
            -- frozen in place while choosing, also in the air or on the jetpack
            local cm = subObj(pawn, "CharacterMovement")
            if cm then
                if not p.frozenGrav then
                    local okG, g = pcall(function() return cm.GravityScale end)
                    p.frozenGrav = { cm = cm, g = okG and g or 1.0 }
                    pcall(function() cm.GravityScale = 0.0 end)
                end
                pcall(function() cm.Velocity = { X = 0, Y = 0, Z = 0 } end)
            end
            if CFG.WHEEL_PROTECT then
                -- standing still in the menu: nobody can hurt you (or see you)
                pcall(function() OK.setRatio(OK.stat(pawn, "m_pShieldStat"), 1.0) end)
                pcall(function() OK.setRatio(OK.stat(pawn, "m_pHealthStat"), 1.0) end)
            end
            if not (p.overlay and valid(p.overlay.widget)) then
                if state.setHudHidden then pcall(state.setHudHidden, i, true) end
                p.overlay = buildOverlay(i, pc)
                p.pending = nil
                p.down = {}
                for _, e in ipairs(WEAPONS) do p.down[e.key] = kbDown(pc, e.key) end
                if p.overlay and not p.logged then p.logged = true; wlog("P%d's wheel works", i) end
            end
            for wi, e in ipairs(WEAPONS) do
                if edge(p, pc, e.key) then
                    p.pending = wi; p.lbPicked = true
                    if p.gunPick then wlog("P%d gun: Crypto's own (picked %s)", i, e.label); p.gunPick = nil end
                end
            end
            local gunMode = #(state.gunSlot or {}) > 0 and kbDown(pc, "Gamepad_RightShoulder")
            if gunMode then
                -- the enemy guns: RB held with LB, D-pad left / right; "Crypto's own guns" first
                local list = state.gunSlot
                local at = 0
                for k, n in ipairs(list) do if n == p.gunPick then at = k end end
                local moved = false
                if edge(p, pc, "Gamepad_DPad_Right") then at = (at + 1) % (#list + 1); moved = true end
                if edge(p, pc, "Gamepad_DPad_Left") then at = (at + #list) % (#list + 1); moved = true end
                edge(p, pc, "Gamepad_DPad_Up"); edge(p, pc, "Gamepad_DPad_Down")
                if moved then
                    p.lbPicked = true
                    p.gunPick = at > 0 and list[at] or nil
                    wlog("P%d gun: %s", i, p.gunPick and (state.gunNice and state.gunNice(p.gunPick) or p.gunPick) or "Crypto's own")
                end
            else
            local sel = p.sel or 1
            local r, c = (sel - 1) // 4, (sel - 1) % 4
            local rows = math.max(4, (#POWERS + 3) // 4)     -- more powers: more rows
            if edge(p, pc, "Gamepad_DPad_Up") then r = (r + rows - 1) % rows end
            if edge(p, pc, "Gamepad_DPad_Down") then r = (r + 1) % rows end
            if edge(p, pc, "Gamepad_DPad_Left") then c = (c + 3) % 4 end
            if edge(p, pc, "Gamepad_DPad_Right") then c = (c + 1) % 4 end
            local newSel = r * 4 + c + 1
            if newSel > #POWERS then newSel = #POWERS end  -- the grid's last square can be empty
            if newSel ~= sel then
                p.lbPicked = true
                p.sel = newSel
                -- only ready powers become the LT power; the rest are just shown
                if POWERS[newSel].ready then p.power = newSel end
            end
            end
            refreshOverlay(p, pawn)
            -- the gun card: name and picture of the gun picked (the picture made once per gun)
            local gc = p.overlay and p.overlay.gunCard
            if gc then
                local key = p.gunPick or "-"
                if gc.shown ~= key or (p.gunPick and not gc.pic) then
                    gc.shown = key
                    setText(gc.name, p.gunPick and (state.gunNice and state.gunNice(p.gunPick) or p.gunPick) or "Crypto's own")
                    setColor(gc.name, p.gunPick and COL.yellow or COL.white)
                    local rt = p.gunPick and state.gunPreview and state.gunPreview(p.gunPick) or nil
                    gc.pic = rt
                    pcall(function()
                        if rt then state.gunSetImage(gc.img, rt)
                        else gc.img:SetColorAndOpacity({ R = 1, G = 1, B = 1, A = 0 }) end
                    end)
                end
            end
            -- (the gun picked, over the power's own name and text while RB is held)
            if p.overlay and (gunMode or p.gunPick) then
                local o = p.overlay
                if gunMode then
                    setText(o.bName, "Gun: " .. (p.gunPick and (state.gunNice and state.gunNice(p.gunPick) or p.gunPick) or "Crypto's own"))
                    setText(o.bCost, string.format("HOLD LB + RB, D-pad to select   (%d human guns)", #state.gunSlot))
                    setText(o.bDesc, p.gunPick and "RT fires it, in Crypto's hand; his own gun is put away till you pick \"Crypto's own\" again." or "RT fires Crypto's own gun as usual.")
                end
            end
            -- the borrowed widget class hides itself now and then: keep it showing
            pcall(function()
                local w = p.overlay and p.overlay.widget
                if w and not w:IsVisible() then w:SetVisibility(4) end
                if w then w:SetRenderOpacity(1.0) end
            end)
        elseif p.overlay or p.inputOff then
            if p.inputOff then
                local io2 = p.inputOff
                p.inputOff = nil
                if valid(io2.pawn) then pcall(function() io2.pawn:EnableInput(io2.pc) end) end
                if CFG.WHEEL_PROTECT and valid(io2.pawn) and not (p.cloakUntil and os.clock() < p.cloakUntil) and state.trIgnore ~= "On" then
                    wheelProtect(io2.pawn, false)
                end
            end
            if p.frozenGrav then
                local fg = p.frozenGrav
                p.frozenGrav = nil
                if valid(fg.cm) then pcall(function() fg.cm.GravityScale = fg.g end) end
            end
            closeOverlay(p)
            if state.setHudHidden then
                pcall(state.setHudHidden, i, false)
                -- and once more a moment later: the game can redraw parts of the HUD after the menu
                OK.later(0.4, "wheelHudBack", function() pcall(state.setHudHidden, i, false) end)
            end
            local wi = p.pending
            p.pending = nil
            -- a short press that only flashed the wheel open (nothing picked): still a quick swap
            if not wi and not p.lbPicked and not p.lbWasOpen and p.lbPressAt and os.clock() - p.lbPressAt < (CFG.LB_TAP_TIME or 0.25) and foot then
                OK.later(0.15, "wheelQuickSwap", function() quickSwap(i, pawn) end)
            elseif not wi and p.lbWasOpen and p.lbStartWi and foot then
                -- the wheel was open and nothing picked: the weapon from before goes back in
                -- hand if anything switched it meanwhile (the game's own next-weapon on LB)
                local back = p.lbStartWi
                OK.later(0.2, "wheelKeepWeapon", function()
                    local now = nil
                    pcall(function()
                        local list, cur = weaponsOf(pawn)
                        for wj, e in ipairs(WEAPONS) do
                            local w = findWeapon(list, e)
                            if w and valid(cur) and OK.keyOf(w) == OK.keyOf(cur) then now = wj end
                        end
                    end)
                    if now and now ~= back then
                        wlog("P%d: the wheel was only looked at: back to %s", i, WEAPONS[back].label)
                        equip(i, pawn, back)
                    end
                end)
            end
            p.lbWasOpen = nil
            p.lbPressAt = nil
            if wi and foot then
                -- after the game has closed its own (hidden) wheel, so it doesn't undo the switch
                OK.later(0.15, "wheelEquip", function() equip(i, pawn, wi) end)
            end
        end

        -- the power panel
        if foot and not p.overlay and not state.trainerOpen then
            local t0 = os.clock()
            powersTick(i, p, pc, pawn)
            state.fxCost = state.fxCost or {}
            state.fxCost["wheel: powers"] = (state.fxCost["wheel: powers"] or 0) + os.clock() - t0
        end
        local tPanel = os.clock()
        -- the panel waits a few seconds after a new body appears (the game is still busy
        -- setting up its own HUD right after a map loads)
        local pk2 = foot and OK.keyOf(pawn) or nil
        if pk2 ~= p.panelPawn then p.panelPawn, p.panelWait = pk2, os.clock() + (CFG.WHEEL_START_DELAY or 0) end
        if CFG.WHEEL_PANEL and foot and os.clock() >= (p.panelWait or 0) then
            if not (p.panel and valid(p.panel.widget)) then p.panel = buildPanel(i, pc) end
            if p.panel then
                -- (a gun power's name and ammo go when another power is picked)
                if p.powerLabelIdx and p.powerLabelIdx ~= p.power then p.powerLabel, p.powerLabelIdx = nil, nil end
                local pw = POWERS[p.power or 1]
                local txt = p.powerLabel or (((p.power or 1) == 1) and "" or pw.name)
                if p.panel.txtWas ~= txt then p.panel.txtWas = txt; setText(p.panel.name, txt) end
                if p.panel.iconFor ~= pw.name then
                    p.panel.iconFor = pw.name
                    local shown = (p.power or 1) ~= 1 and setPowerIcon(p.panel.icon, pw.name)
                    pcall(function() p.panel.icon:SetVisibility(shown and 4 or 2) end)
                end
                local ltVis = (p.power or 1) ~= 1 and 4 or 2
                if p.panel.ltWas ~= ltVis then p.panel.ltWas = ltVis; pcall(function() p.panel.lt:SetVisibility(ltVis) end) end
                local nowP = os.clock()
                -- (the meter read 10 times a second, not every frame; its place once a second:
                -- it only moves when the screen is split or joined)
                if nowP >= (p.panel.meterAt or 0) then
                    p.panel.meterAt = nowP + (CFG.METER_EVERY or 0.1)
                    local c = concentration(pawn, p)
                    local cq = c and math.floor(c * 200 + 0.5) or -1
                    if p.panel.meterWas ~= cq then p.panel.meterWas = cq; setMeter(p.panel, c) end
                end
                if nowP >= (p.panel.placeAt or 0) then p.panel.placeAt = nowP + (CFG.PANEL_PLACE_EVERY or 1.0); placePanel(i, p) end
                -- the game's own HUD hidden (a cutscene, a menu): the meter goes too
                if nowP >= (p.gameHudAt or 0) then
                    p.gameHudAt = nowP + (CFG.GAME_HUD_CHECK_EVERY or 0.5)
                    local shown, found = true, false
                    pcall(function() local hud = pc.MyHUD; if hud and valid(hud) and hud.bShowHUD == false then shown = false end end)
                    if shown then
                        pcall(function()
                            for _, hw in ipairs(OK.hudWidgetsOf(pc)) do
                                if valid(hw) and OK.nameOf(hw):find("BPW_HUD_Base", 1, true) then
                                    found = true
                                    if not hw:IsVisible() then shown = false end
                                    local okO, op = pcall(function() return hw:GetRenderOpacity() end)
                                    if okO and type(op) == "number" and op < 0.05 then shown = false end
                                    break
                                end
                            end
                        end)
                    end
                    if shown and state.inCutscene and state.inCutscene(pc) then shown = false end
                    p.gameHudShown = shown
                    p.gameHudReady = shown and found   -- (the game's HUD really there and showing)
                end
                -- (shown or hidden only when that changes, and checked again once a second: the
                -- borrowed widget hides itself now and then; every frame was wasted work)
                local hideIt = p.overlay or state.hudAllHidden or (CFG.METER_WITH_GAME_HUD ~= false and p.gameHudShown == false)
                if p.panel.hidWas ~= hideIt or nowP >= (p.panel.visAt or 0) then
                    p.panel.hidWas, p.panel.visAt = hideIt, nowP + 1.0
                    pcall(function()
                        local w = p.panel.widget
                        if hideIt then w:SetVisibility(2)   -- only the wheel shows while it's open; nothing while every HUD is hidden or the game's own HUD is off
                        else
                            if not w:IsVisible() then w:SetVisibility(4) end
                            if w:GetRenderOpacity() < 1 then w:SetRenderOpacity(1.0) end
                        end
                    end)
                end
            end
        elseif p.panel and valid(p.panel.widget) and p.panel.hidWas ~= true then
            p.panel.hidWas = true
            pcall(function() p.panel.widget:SetVisibility(2) end)
        end
        state.fxCost = state.fxCost or {}
        state.fxCost["wheel: panel"] = (state.fxCost["wheel: panel"] or 0) + os.clock() - tPanel
    end
    -- leftovers for a player who left
    local present = #controllers()
    for slot = 2, 4 do
        if slot > present then
            if P[slot].overlay then closeOverlay(P[slot]) end
            if P[slot].panel and valid(P[slot].panel.widget) then pcall(function() P[slot].panel.widget:RemoveFromParent() end) end
            P[slot].panel = nil
        end
    end
    if anyOpen then keepFullSpeed() end
end)

wlog("loaded (hold LB)")

-- Effect catalog: NumPad . plays the next of EVERY particle effect the game has (Shift+NumPad .
-- goes back), in front of Player 1, with its number and name on screen. The whole list, with
-- numbers, is written to overkill_fx_catalog.txt next to the game, so effects can be named by
-- number ("put 214 on the shockwave").
local fxCat, fxCatIdx = nil, 0
local function buildFxCatalog()
    local list, seen = {}, {}
    local function addPath(path)
        if path and path ~= "" and not seen[path] then seen[path] = true; list[#list + 1] = path end
    end
    -- everything on disk in the whole game, from the game's asset registry: by class first,
    -- then by folder (whichever this build answers)
    local reg = nil
    pcall(function() reg = StaticFindObject("/Script/AssetRegistry.Default__AssetRegistryHelpers"):GetAssetRegistry() end)
    local function take(out)
        for _, ad in ipairs(out) do
            pcall(function()
                local cls = ad.AssetClass:ToString()
                if cls == "ParticleSystem" then addPath(ad.ObjectPath:ToString()) end
            end)
        end
    end
    if reg then
        pcall(function() local out = {}; reg:GetAssetsByClass(FName("ParticleSystem"), out, true); take(out) end)
        if #list == 0 then pcall(function() local out = {}; reg:GetAssetsByPath(FName("/Game"), out, true, false); take(out) end) end
        if #list == 0 then pcall(function() local out = {}; reg:GetAssetsByPath(FName("/Game/VFX"), out, true, false); take(out) end) end
    end
    if not reg then wlog("Effect catalog: the game's asset registry isn't available, using loaded effects only") end
    local fromRegistry = #list
    -- plus whatever is loaded right now (in case the registry gave nothing)
    pcall(function()
        for _, ps in ipairs(FindAllOf("ParticleSystem") or {}) do
            pcall(function()
                local full = ps:GetFullName()
                local path = full:match("^%S+%s+(.+)$") or full
                if not path:find(":") then addPath(path) end
            end)
        end
    end)
    table.sort(list, function(a, b) return (a:match("[^/]+$") or a):lower() < (b:match("[^/]+$") or b):lower() end)
    pcall(function()
        local f = io.open("overkill_fx_catalog.txt", "w")
        if f then
            f:write("# Every particle effect the mod could find (number, name, path). NumPad . plays them in order,\n# Shift+NumPad . goes back. Tell Claude a number or a name to put an effect on a power.\n")
            for k, path in ipairs(list) do f:write(string.format("%4d  %s  %s\n", k, path:match("([^%.]+)$") or path, path)) end
            f:close()
        end
    end)
    wlog("Effect catalog: %d effects (%d from the asset registry), written to overkill_fx_catalog.txt", #list, fromRegistry)
    return list
end
local function playCatalog(step)
    fxCat = fxCat or buildFxCatalog()
    if #fxCat == 0 then return end
    fxCatIdx = ((fxCatIdx - 1 + step) % #fxCat) + 1
    local pawn = getPawn(OK.player1Controller())
    local l = valid(pawn) and locOf(pawn)
    if not l then return end
    local fx0, fy0 = camDir(OK.player1Controller())
    local at = { X = l.X + fx0 * 450, Y = l.Y + fy0 * 450, Z = l.Z - 40 }
    local path = fxCat[fxCatIdx]
    local name = path:match("([^%.]+)$") or path
    local folder = path:match("/([^/]+)/[^/]+$") or ""   -- e.g. PSY_Mutan, so the name says where it's from
    if folder ~= "" then name = folder .. " / " .. name end
    local c = state.playFx(path, at, 1.0)
    local msg = string.format("Effect %d / %d:  %s%s", fxCatIdx, #fxCat, name, c and "" or "  (didn't play)")
    if state.toast then pcall(state.toast, msg, 4.0) end
    wlog("%s  (%s)", msg, path)
end
if Key.DECIMAL ~= nil then
    -- (plain NumPad . is the free camera now; the catalog's "next" is Alt+NumPad .)
    RegisterKeyBind(Key.DECIMAL, { ModifierKey.ALT }, function()
        if state.freecamOn or state.kbOn then return end
        OK.runGame("fxCatalog", function() playCatalog(1) end)
    end)
    pcall(function()
        RegisterKeyBind(Key.DECIMAL, { ModifierKey.SHIFT }, function()
            if state.freecamOn or state.kbOn then return end
            OK.runGame("fxCatalogBack", function() playCatalog(-1) end)
        end)
    end)
    -- Ctrl+NumPad . skips ahead 10 (the list is long)
    pcall(function()
        RegisterKeyBind(Key.DECIMAL, { ModifierKey.CONTROL }, function()
            if state.freecamOn or state.kbOn then return end
            OK.runGame("fxCatalogSkip", function() playCatalog(10) end)
        end)
    end)
end

------------------------------------------------------------------------------------------
-- The saucer's weapon wheel: the same idea as on foot, for each player in their own saucer,
-- on their own part of the screen and only as big as it needs to be. Quick press of LB:
-- next saucer weapon. Hold LB: the wheel (Y / X / B / A pick, let go to switch). Works with
-- two saucers, or one player in a saucer and the other on foot. (A two-seater saucer will
-- come later: the wheel follows whoever's pad is pressing LB, whatever body they drive.)
------------------------------------------------------------------------------------------
;(function()
    if CFG.SAUCER_WHEEL == nil then CFG.SAUCER_WHEEL = true end
    local UFO_WEAPONS = {
        { key = "Gamepad_FaceButton_Top",    btn = "Y", label = "Death Ray",             match = { "DeathRay", "Death_Ray" },
          icon = { { "icon", "deathray" }, { "icon", "death", "ray" }, { "ufo", "death" } } },
        { key = "Gamepad_FaceButton_Right",  btn = "B", label = "Sonic Boom",            match = { "SonicBoom", "Sonic" },
          icon = { { "icon", "sonic" }, { "ufo", "sonic" } } },
        { key = "Gamepad_FaceButton_Bottom", btn = "A", label = "Quantum Deconstructor", match = { "Quantum", "Deconstruct", "Decontruct" },
          icon = { { "icon", "quantum" }, { "ufo", "quantum" }, { "decon" } } },
        -- the mod's EMP beam: a saucer weapon of its own - picked, the saucer's guns are locked
        -- and RT fires the EMP (the wheel locks the saucer's own X / Y / B / A while it's open)
        -- (the EMP Beam barely did anything: the Zap-O-Matic Storm in its place - a chain of
        -- lightning through a crowd. CFG.SAUCER_X_WEAPON = "emp" brings the EMP back)
        { key = "Gamepad_FaceButton_Left",   btn = "X", label = (CFG.SAUCER_X_WEAPON == "emp") and "EMP Beam" or "Zap-O-Matic Storm", emp = true,
          modWeapon = (CFG.SAUCER_X_WEAPON == "emp") and "emp" or "zap", match = {},
          icon = (CFG.SAUCER_X_WEAPON == "emp") and { { "icon", "emp" }, { "ufo", "emp" } } or { { "icon", "weapon", "zap" }, { "zapomatic" }, { "zap" } } },
        -- not a weapon: out of the saucer, back on foot
        { key = "Gamepad_DPad_Down", btn = "DPad_Down", label = "Get out and walk", exit = true, match = {}, icon = {} },
    }
    local function inSaucer(pawn) return valid(pawn) and OK.nameOf(pawn):find("UFO") ~= nil end
    state.wheelInSaucer = inSaucer
    local function ufoFind(list, e)
        for _, w in ipairs(list) do
            if valid(w) then
                local n = OK.nameOf(w)
                for _, m in ipairs(e.match) do if n:find(m, 1, true) then return w end end
            end
        end
        return nil
    end
    local function currentIndex(list, cur)
        for k, e in ipairs(UFO_WEAPONS) do
            local w = ufoFind(list, e)
            if w and valid(cur) and OK.keyOf(w) == OK.keyOf(cur) then return k end
        end
        return nil
    end
    local function ufoEquip(i, pawn, k)
        local list, cur, eq = weaponsOf(pawn)
        local w = ufoFind(list, UFO_WEAPONS[k])
        if not (eq and w) then wlog("P%d saucer: %s not found (not unlocked yet?)", i, UFO_WEAPONS[k].label) return end
        if valid(cur) and OK.keyOf(cur) == OK.keyOf(w) then return end
        local ok = pcall(function() eq:RequestWeaponEquipped(w) end)
        if not ok then ok = pcall(function() eq:RequestWeaponEquippedByClass(w:GetClass()) end) end
        wlog("P%d saucer switches to %s (%s)", i, UFO_WEAPONS[k].label, ok and "ok" or "the game refused")
    end
    local function ufoCycle(i, pawn)
        local list, cur = weaponsOf(pawn)
        local at = currentIndex(list, cur) or 0
        for step = 1, #UFO_WEAPONS do
            local k = (at + step - 1) % #UFO_WEAPONS + 1
            if k ~= at and not UFO_WEAPONS[k].exit and ufoFind(list, UFO_WEAPONS[k]) then
                wlog("P%d saucer LB tap: next weapon %s", i, UFO_WEAPONS[k].label)
                ufoEquip(i, pawn, k)
                return
            end
        end
        if not state.ufoListLogged then
            state.ufoListLogged = true
            local names = {}
            for _, w in ipairs(list) do if valid(w) then names[#names + 1] = OK.shortName(w) end end
            wlog("P%d saucer: no other weapon found (the saucer has: %s)", i, table.concat(names, ", "))
        end
    end

    local function buildUfoOverlay(i, pc)
        local w, tree = newHost(pc)
        if not w then return nil end
        local root = U("Overlay", tree, nm("URoot"))
        -- a panel just big enough for the weapons (not the whole screen)
        local panel = border(tree, { R = 0.0, G = 0.06, B = 0.08, A = 0.72 }, 14)
        pcall(function() local sl = root:AddChildToOverlay(panel); sl:SetHorizontalAlignment(2); sl:SetVerticalAlignment(2) end)
        local col = U("VerticalBox", tree, nm("UCol"))
        pcall(function() panel:SetContent(col) end)
        local function addV(parent, child, pad)
            local ok, sl = pcall(function() return parent:AddChildToVerticalBox(child) end)
            if ok and sl then
                pcall(function() sl:SetHorizontalAlignment(2) end)
                if pad then pcall(function() sl:SetPadding({ Left = 0, Top = pad, Right = 0, Bottom = pad }) end) end
            end
        end
        addV(col, textBlock(tree, "SAUCER  WEAPONS", 22, COL.cyan), 4)
        addV(col, textBlock(tree, "L3 + R3: back on foot     L3 (tap): free look", 13, COL.cyanDim), 2)
        local cross = U("UniformGridPanel", tree, nm("UCross"))
        pcall(function() cross:SetSlotPadding({ Left = 4, Top = 4, Right = 4, Bottom = 4 }) end)
        local spots = { Y = { 0, 1 }, X = { 1, 0 }, DPad_Left = { 1, 0 }, B = { 1, 2 }, A = { 2, 1 }, DPad_Down = { 3, 1 }, DPad_Right = { 3, 2 } }
        local cards = {}
        for k, e in ipairs(UFO_WEAPONS) do
            local b = border(tree, { R = 0, G = 0, B = 0, A = 0 }, 4)
            local v = U("VerticalBox", tree, nm("UCardV"))
            local btnSp = findSprite("button " .. e.btn, { { "durango_" .. e.btn:lower() .. "_png" } })
            if btnSp then
                local bi = U("Image", tree, nm("UBtn"))
                setSprite(bi, btnSp)
                addV(v, sized(tree, bi, 28, 28))
            else
                addV(v, textBlock(tree, e.btn, 16, COL.yellow))
            end
            local icon = nil
            local sp = findSprite("saucer " .. e.label, e.icon)
            if sp then
                icon = U("Image", tree, nm("UIcon"))
                setSprite(icon, sp)
                addV(v, sized(tree, icon, 60, 60))
            end
            local label = textBlock(tree, e.label, 12, COL.white)
            pcall(function() label:SetAutoWrapText(true) end)
            pcall(function() label:SetJustification(1) end)
            addV(v, label)
            pcall(function() b:SetContent(v) end)
            gridAdd(cross, sized(tree, b, 132, icon and 124 or 70), (spots[e.btn] or { 3, 1 })[1], (spots[e.btn] or { 3, 1 })[2])
            cards[k] = { label = label, icon = icon }
        end
        gridAdd(cross, sized(tree, U("SizeBox", tree, nm("UMid")), 30, 30), 1, 1)
        addV(col, cross, 4)
        addV(col, textBlock(tree, "Let go of LB to switch   -   RT fires the picked weapon", 11, COL.cyanDim), 2)
        addV(col, textBlock(tree, "D-pad up: boost (hold: gravity drive)   -   D-pad down: get out and walk", 11, COL.cyanDim), 2)
        pcall(function() tree.RootWidget = root end)
        pcall(function() w:SetVisibility(4) end)
        pcall(function() w:SetRenderOpacity(1.0) end)
        -- never more than half the player's part of the screen in either direction
        pcall(function()
            local wll = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
            local vs = wll:GetViewportSize(OK.getWorld())
            local dpi = wll:GetViewportScale(OK.getWorld())
            dpi = (type(dpi) == "number" and dpi > 0) and dpi or 1
            local aw, ah = areaOf(i, { X = vs.X / dpi, Y = vs.Y / dpi })
            local dw, dh = 460, 460
            pcall(function()
                root:ForceLayoutPrepass()
                local ds = root:GetDesiredSize()
                if ds and ds.X > 100 and ds.Y > 100 then dw, dh = ds.X, ds.Y end
            end)
            local share = CFG.SAUCER_WHEEL_SHARE or 0.6
            local kk = math.min(1.0, aw * share / dw, ah * share / dh)
            if kk < 0.999 then
                pcall(function() root:SetRenderTransformPivot({ X = 0.5, Y = 0.5 }) end)
                pcall(function() root:SetRenderScale({ X = kk, Y = kk }) end)
            end
        end)
        if not pcall(function() w:AddToPlayerScreen(150) end) then return nil end
        return { widget = w, cards = cards }
    end
    local function refreshUfo(p, pawn)
        local o = p.ufoOverlay
        if not o then return end
        local list, cur = weaponsOf(pawn)
        local at = currentIndex(list, cur)
        local modW = p.ufoLocked and state.saucerEmpOn and state.saucerEmpOn(p.ufoLocked)
        if modW then
            for k, e in ipairs(UFO_WEAPONS) do if e.modWeapon == modW then at = k end end
        end
        for k, e in ipairs(UFO_WEAPONS) do
            local c = o.cards[k]
            local have = e.exit or e.emp or ufoFind(list, e) ~= nil
            local picked = p.ufoPending == k
            local col = not have and COL.grey or (picked and COL.yellow or (k == at and COL.cyan or COL.white))
            setColor(c.label, col)
            if c.icon then
                pcall(function() c.icon:SetColorAndOpacity(not have and { R = 0.4, G = 0.4, B = 0.4, A = 0.5 } or (picked and COL.yellow or (k == at and COL.cyan or { R = 0.85, G = 0.9, B = 0.95, A = 0.85 }))) end)
                local sc = picked and 1.15 or 1.0
                pcall(function() c.icon:SetRenderScale({ X = sc, Y = sc }) end)
            end
        end
    end
    local function closeUfo(p)
        if p.ufoOverlay and valid(p.ufoOverlay.widget) then pcall(function() p.ufoOverlay.widget:RemoveFromParent() end) end
        p.ufoOverlay = nil
        if p.ufoLocked and state.saucerLock then pcall(state.saucerLock, p.ufoLocked, nil, nil, "wheel", nil) end
        p.ufoLocked = nil
        if p.ufoInputOff then
            local io2 = p.ufoInputOff
            p.ufoInputOff = nil
            if valid(io2.pawn) then pcall(function() io2.pawn:EnableInput(io2.pc) end) end
        end
    end
    OK.onWorldChange(function() for k = 1, 4 do P[k].ufoOverlay, P[k].ufoInputOff, P[k].ufoLbAt = nil, nil, nil end end)

    OK.addTickJob("saucerWheel", 0.0, function()
        if not (CFG.MIND_WHEEL and CFG.SAUCER_WHEEL ~= false) then
            for k = 1, 4 do if P[k].ufoOverlay or P[k].ufoInputOff then closeUfo(P[k]) end end
            return
        end
        for i, pc in ipairs(controllers()) do
            local p = P[i]
            local pawn = getPawn(pc)
            if not inSaucer(pawn) or state.trainerOpen then
                if p.ufoOverlay and (p.ufoWhyAt or 0) < os.clock() then
                    p.ufoWhyAt = os.clock() + 5
                    wlog("P%d saucer wheel shut: %s", i, state.trainerOpen and "the trainer is open" or ("not in a saucer now (" .. (valid(pawn) and OK.shortName(pawn:GetClass()) or "no body") .. ")"))
                end
                if p.ufoOverlay or p.ufoInputOff then closeUfo(p) end
                p.ufoLbAt = nil
            else
                local lbRaw = valid(pc) and kbDown(pc, "Gamepad_LeftShoulder")
                if lbRaw then p.ufoLbRawAt = os.clock() end
                -- (while it's open a longer grace: a short drop in the reading shut it)
                local grace = p.ufoOverlay and (CFG.UFO_LB_GRACE or 0.3) or (CFG.LB_DEBOUNCE or 0.09)
                local lb = lbRaw or (p.ufoLbRawAt ~= nil and os.clock() - p.ufoLbRawAt < grace)
                -- (a longer tap window in the saucer: quick-cycling was hard to hit)
                local tapT = CFG.UFO_LB_TAP_TIME or 0.35
                pcall(closeGameWheel, pawn)          -- in case the game's own wheel still opens
                if lb then
                    p.ufoLbAt = p.ufoLbAt or os.clock()
                    -- (the saucer's own guns and abilities locked through the game's own input
                    -- locks while LB is down: the face buttons only pick on the wheel. Pausing all
                    -- its input dropped LB too)
                    if not p.ufoLocked and state.saucerLock and CFG.UFO_WHEEL_LOCK ~= false then
                        p.ufoLocked = i
                        pcall(state.saucerLock, i, pawn, pc, "wheel", { 1, 2 })
                    end
                    -- the saucer's own buttons pause the moment LB goes down, as on foot: waiting
                    -- till the wheel opened let the game's own saucer wheel open first, and
                    -- shutting that cleared every held button, LB too (it closed after 0.7 s)
                    -- (pausing the saucer's input makes the game drop every held button, LB too: the
                    -- wheel closed right away. Off: the saucer's buttons are never paused)
                    if not p.ufoInputOff and CFG.UFO_PAUSE_ON_LB == true then
                        pcall(function() pawn:DisableInput(pc) end)
                        p.ufoInputOff = { pawn = pawn, pc = pc }
                    end
                    if not p.ufoOverlay and os.clock() - p.ufoLbAt >= tapT then
                        local okB, ov = pcall(buildUfoOverlay, i, pc)
                        p.ufoOverlay = okB and ov or nil
                        if not p.ufoOverlay and not p.ufoFailLogged then
                            p.ufoFailLogged = true
                            wlog("P%d saucer wheel: couldn't be built (%s)", i, okB and "no widget" or tostring(ov))
                        end
                        p.ufoPending = nil
                        p.down = p.down or {}
                        for _, e in ipairs(UFO_WEAPONS) do p.down[e.key] = kbDown(pc, e.key) end
                        -- the face buttons only pick weapons while it's open
                        if not p.ufoInputOff and CFG.UFO_PAUSE_ON_LB == true then
                            pcall(function() pawn:DisableInput(pc) end)
                            p.ufoInputOff = { pawn = pawn, pc = pc }
                        end
                        if p.ufoOverlay and not p.ufoLogged then p.ufoLogged = true; wlog("P%d's saucer wheel works", i) end
                    end
                    if p.ufoOverlay then
                        for k, e in ipairs(UFO_WEAPONS) do if edge(p, pc, e.key) then p.ufoPending = k end end
                        refreshUfo(p, pawn)
                        -- the borrowed widget class hides itself now and then: keep it showing
                        pcall(function()
                            local w = p.ufoOverlay.widget
                            if not w:IsVisible() then w:SetVisibility(4) end
                            w:SetRenderOpacity(1.0)
                            if not w:IsInViewport() then w:AddToPlayerScreen(150) end
                        end)
                    end
                elseif p.ufoLbAt then
                    local short = os.clock() - p.ufoLbAt < tapT
                    if p.ufoOverlay and (p.ufoWhyAt or 0) < os.clock() then
                        p.ufoWhyAt = os.clock() + 5
                        wlog("P%d saucer wheel shut: LB read as let go after %.1f s", i, os.clock() - p.ufoLbAt)
                    end
                    p.ufoLbAt = nil
                    local pick = p.ufoPending
                    p.ufoPending = nil
                    local wasOpen = p.ufoOverlay ~= nil
                    closeUfo(p)
                    if pick and UFO_WEAPONS[pick].exit then
                        OK.later(0.1, "ufoExit" .. i, function()
                            local fn = state.saucerFor and state.saucerFor(i) or ((i == 1) and state.trP1Saucer or state.trP2Saucer)
                            local ok, err = false, "not available here"
                            if fn then ok, err = pcall(fn, "On foot") end
                            wlog("P%d saucer wheel: get out and walk (%s)", i, ok and "ok" or tostring(err))
                        end)
                    elseif pick and UFO_WEAPONS[pick].emp then
                        local kind = UFO_WEAPONS[pick].modWeapon or "emp"
                        OK.later(0.15, "ufoEmp" .. i, function()
                            if state.saucerEmpMode then pcall(state.saucerEmpMode, i, pc, pawn, true, kind) end
                        end)
                    elseif pick then
                        if state.saucerEmpMode then pcall(state.saucerEmpMode, i, pc, pawn, false) end
                        OK.later(0.1, "ufoEquip" .. i, function() ufoEquip(i, pawn, pick) end)
                    elseif short and not wasOpen then
                        if state.saucerEmpMode then pcall(state.saucerEmpMode, i, pc, pawn, false) end
                        ufoCycle(i, pawn)
                    end
                end
            end
        end
    end)
    wlog("Saucer weapon wheel ready (LB in a saucer)")
end)()

------------------------------------------------------------------------------------------
-- Update 3: new powers (Blink, Swap Places, Weapon Shots, Call Saucer), PK costing
-- concentration, Pox's hologram riding the drone, the game's own mind-link look and
-- Crypto's hand pose on every power, Holobob with weapons. Helpers shared with the
-- trainer's fun options (overkill_fun.lua) through state.wx.
------------------------------------------------------------------------------------------
;(function()
    state.wx = {
        fling = fling, hurt = hurt, kill = kill, goLimp = goLimp, playFx = playFx, gameExplosion = gameExplosion,
        npcList = npcList, carList = carList, locOf = locOf, spawnSphere = spawnSphere, after = after,
        moveTo = moveTo, destroy = destroy, aimedNPC = aimedNPC, isNPC = isNPC, controllers = controllers,
        getPawn = getPawn, P = P, DOT = DOT, pkAbility = pkAbility, letGo = letGo, playerKeys = playerKeys,
        arcTo = arcTo, tintArc = tintArc,
    }
    state.pkHeldOf = function(pawn)
        local ab = pkAbility(pawn)
        local t = nil
        if ab then pcall(function() local h = ab.m_pActiveTarget; if valid(h) then t = h end end) end
        return t, ab
    end

    -- where the crosshair lands (a line from the camera)
    local function aimHit(pc, pawn, range)
        local from, dir = nil, nil
        pcall(function()
            local cm = pc.PlayerCameraManager
            from = cm:GetCameraLocation()
            local r = cm:GetCameraRotation()
            local y, pt = math.rad(r.Yaw), math.rad(r.Pitch)
            dir = { X = math.cos(pt) * math.cos(y), Y = math.cos(pt) * math.sin(y), Z = math.sin(pt) }
        end)
        if not (from and dir) then return nil end
        -- the game's crosshair sits above the middle of the view: aim through it, not the
        -- middle (the middle looks at the ground a few metres ahead: shots went down, Blink
        -- went nowhere). The crosshair's real spot on screen first (the controller's
        -- GameplayToHud), its offset second, a fixed tilt up if neither can be read.
        local how, err1 = nil, nil
        local function deproj(sx, sy)
            local wl, wd = {}, {}
            local okD, r = pcall(function() return pc:DeprojectScreenPositionToWorld(sx, sy, wl, wd) end)
            if not (okD and r and type(wd.X) == "number") then
                local okG, r2 = pcall(function()
                    return StaticFindObject("/Script/Engine.Default__GameplayStatics"):DeprojectScreenToWorld(pc, { X = sx, Y = sy }, wl, wd)
                end)
                if not (okG and r2 and type(wd.X) == "number") then err1 = tostring(okD and "no result" or r) .. " / " .. tostring(okG and "no result" or r2) return nil end
            end
            local len = math.sqrt(wd.X * wd.X + wd.Y * wd.Y + wd.Z * wd.Z)
            if len < 0.5 then return nil end
            return { X = wd.X / len, Y = wd.Y / len, Z = wd.Z / len }
        end
        local W, H = nil, nil
        pcall(function()
            local vx, vy = 0, 0
            pc:GetViewportSize(vx, vy)
        end)
        pcall(function()
            local vs = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary"):GetViewportSize(OK.getWorld())
            W, H = vs.X, vs.Y
        end)
        local sx0 = W and W * 0.5 or nil
        if W and valid(state.p2) and state.splitVertical ~= false then
            sx0 = (OK.keyOf(pc) == OK.keyOf(state.p2)) and W * 0.75 or W * 0.25
        end
        -- 1) the crosshair's spot on screen
        if W and W > 0 then
            pcall(function()
                local g2h = pc.m_pGameplayToHud
                local v = g2h and g2h.m_vCrosshairScreenLocation
                if not (v and type(v.X) == "number" and type(v.Y) == "number" and (v.X ~= 0 or v.Y ~= 0)) then return end
                local x, y = v.X, v.Y
                -- (0..1 of the view, or pixels)
                if x <= 1.5 and y <= 1.5 then x, y = x * W, y * H end
                local d = deproj(x, y)
                if d and d.X * dir.X + d.Y * dir.Y + d.Z * dir.Z > 0.8 then dir = d; how = string.format("the crosshair's spot (%.0f, %.0f of %.0fx%.0f)", x, y, W, H) end
            end)
        end
        -- 2) its offset above the middle
        if not how and W and W > 0 then
            pcall(function()
                local tc = subObj(pawn, "m_pTargetComponent")
                local o = tc and tc.m_fCrosshairOffsetY
                if type(o) ~= "number" or o == 0 then return end
                local d = deproj(sx0, H * (0.5 - o))
                if d and d.X * dir.X + d.Y * dir.Y + d.Z * dir.Z > 0.8 then dir = d; how = string.format("the crosshair offset %.3f", o) end
            end)
        end
        -- 3) a fixed tilt up
        if not how and CFG.AIM_FALLBACK_UP ~= 0 then
            local up = math.rad(CFG.AIM_FALLBACK_UP or 5)
            local hl = math.sqrt(dir.X * dir.X + dir.Y * dir.Y)
            local pitch = math.atan(dir.Z, hl) + up
            local hx, hy = dir.X / math.max(1e-6, hl), dir.Y / math.max(1e-6, hl)
            dir = { X = math.cos(pitch) * hx, Y = math.cos(pitch) * hy, Z = math.sin(pitch) }
            how = string.format("a fixed %.0f degree tilt up (couldn't read the crosshair: %s)", CFG.AIM_FALLBACK_UP or 5, tostring(err1))
        end
        if how and state.aimHowLogged ~= how:sub(1, 20) then
            state.aimHowLogged = how:sub(1, 20)
            wlog("Aim: through %s", how)
        end
        local to = { X = from.X + dir.X * range, Y = from.Y + dir.Y * range, Z = from.Z + dir.Z * range }
        -- the trace starts just past Crypto, not at the camera behind him: his gun and jetpack
        -- are separate actors and stopped it a metre away (Blink went nowhere)
        local tFrom = from
        pcall(function()
            local me = pawn:K2_GetActorLocation()
            local along = (me.X - from.X) * dir.X + (me.Y - from.Y) * dir.Y + (me.Z - from.Z) * dir.Z
            if along > 0 then
                local k = along + (CFG.AIM_PAST_PAWN or 90)
                tFrom = { X = from.X + dir.X * k, Y = from.Y + dir.Y * k, Z = from.Z + dir.Z * k }
            end
        end)
        local ignore = { pawn }
        -- what's attached to them, and what's attached to that (a Puppet carries the hidden
        -- Crypto, and Crypto his gun and jetpack: the trace stopped on them, on the puppet's body)
        local function addAttached(a0, depth)
            pcall(function()
                local att = {}
                a0:GetAttachedActors(att)
                for _, a in ipairs(att) do
                    local v = a
                    if type(a) == "userdata" and not valid(a) then pcall(function() v = a:get() end) end
                    if valid(v) then
                        ignore[#ignore + 1] = v
                        if depth < 2 then addAttached(v, depth + 1) end
                    end
                end
            end)
        end
        addAttached(pawn, 1)
        local hit = {}
        local okT, got = pcall(function()
            return StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):LineTraceSingle(OK.getWorld(), tFrom, to, 0, false, ignore, 0, hit, true,
                { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        end)
        local at = nil
        if okT and got then
            pcall(function() at = hit.ImpactPoint or hit.Location end)
            if at and type(at.X) ~= "number" then at = nil end
        end
        return at, dir, from, to
    end
    state.aimHit = aimHit

    -- the new powers, at the end of the grid (a fifth row)
    local NEW = {
        { name = "Blink", cost = "1", ready = true, beta = true, cast = "blink",
          desc = "LT: teleport to wherever you aim (a wall stops you just short of it)." },
        { name = "Swap Places", cost = "1", ready = true, beta = true, cast = "swap",
          desc = "LT on someone: you swap places with them." },
        { name = "Call Saucer", cost = "free", ready = true, beta = true, cast = "callsaucer", hidden = true,
          desc = "LT: your saucer comes to you, anywhere (LT again in the saucer: back on foot). Experimental." },
    }
    -- made from two enemy weapons (their own shots, a separate power: the bosses' and turrets'
    -- weapons are left as they are)
    NEW[#NEW + 1] = { name = "Mass Pyro", cost = "3", ready = true, beta = true, cast = "masspyro",
        desc = "LT: the Navy's shelling, called down where you aim. Everyone caught in the blast catches fire and runs." }
    NEW[#NEW + 1] = { name = "Ball Lightning", cost = "2", ready = true, beta = true, cast = "balllightning",
        desc = "LT: a gold and blue ball of lightning (the Tesla coil's) at who you aim at; it jumps to a few more, people first, then cars." }
    -- back on the wheel (they were taken off earlier; the code was kept)
    NEW[#NEW + 1] = { name = "Abducto-Beam", cost = "3", ready = true, beta = true, cast = "zerog",
        desc = "LT: a saucer's abducto-beam comes down where you aim for a few seconds, pulling people and cars in and up it - then drops them all." }
    NEW[#NEW + 1] = { name = "Kinetic Overload", cost = "1-2", ready = true, beta = true, cast = "kinetic",
        desc = "Tap LT: the person you aim at can't stop bouncing. Hold LT: a yellow bowling ball grows; let go to roll it." }
    NEW[#NEW + 1] = { name = "Psychic Tether", cost = "1", ready = true, beta = true, cast = "tether",
        desc = "LT: a psychic grapple where you look; it pulls you to what it hits. LT again lets go. L3: hook someone, L3 again ties them to what you aim at. R3: spider legs on/off." }
    NEW[#NEW + 1] = { name = "Silhouette Spin", cost = "3", ready = true, beta = true, cast = "tornado",
        desc = "LT: Silhouette's spin attack. Crypto spins like a tornado for a few seconds, whipping Zap-O-Matic lightning out in every direction." }
    for _, e in ipairs(NEW) do POWERS[#POWERS + 1] = e end
    -- (taken off the wheel: Super Baller Disc, and Call Saucer, which is L3 + R3 now)
    for k = #POWERS, 1, -1 do if POWERS[k].hidden then table.remove(POWERS, k) end end
    POWER_COLOR["Blink"] = { R = 0.4, G = 0.8, B = 1.0, A = 1 }
    POWER_COLOR["Mass Pyro"] = { R = 1.0, G = 0.45, B = 0.05, A = 1 }
    POWER_COLOR["Ball Lightning"] = { R = 1.0, G = 0.8, B = 0.2, A = 1 }
    POWER_COLOR["Swap Places"] = { R = 0.9, G = 0.5, B = 1.0, A = 1 }

    local function flash(at)
        pcall(lightningRing, function() return at end, 5, function(f) return 60 + f * 160 end, 0.35, 0)
    end

    CAST.blink = function(i, p, pc, pawn, pressed)
        if not pressed then return end
        local at, dir = aimHit(pc, pawn, CFG.BLINK_RANGE or 10000)
        local me = locOf(pawn)
        wlog("P%d Blink: aim %s", i, at and string.format("hit %.0f m away", me and dist(me, at) / 100 or -1) or "hit nothing (full range)")
        if not (me and dir) then return end
        if not at then
            local r = CFG.BLINK_RANGE or 10000
            at = { X = me.X + dir.X * r, Y = me.Y + dir.Y * r, Z = me.Z + dir.Z * r }
        end
        if not spend(p, 1) then wlog("P%d: not enough concentration", i) return end
        -- just short of what was hit, a little above it
        -- (his middle is about 90 cm above his feet: 60 left him half in the ground)
        local dest = { X = at.X - dir.X * 90, Y = at.Y - dir.Y * 90, Z = at.Z - dir.Z * 90 + (CFG.BLINK_LIFT or 115) }
        flash({ X = me.X, Y = me.Y, Z = me.Z })
        local okT = pcall(function() return pawn:K2_TeleportTo(dest, pawn:K2_GetActorRotation()) end)
        local now = locOf(pawn)
        -- (held back: tried a little higher, then a swept move that stops at the ground)
        if not (now and dist(now, dest) < 150) then
            local up = { X = dest.X, Y = dest.Y, Z = dest.Z + 100 }
            pcall(function() pawn:K2_TeleportTo(up, pawn:K2_GetActorRotation()) end)
            now = locOf(pawn)
            if not (now and dist(now, up) < 150) then pcall(function() pawn:K2_SetActorLocation(up, true, {}, true) end) end
        end
        pcall(function() subObj(pawn, "CharacterMovement").Velocity = { X = 0, Y = 0, Z = 0 } end)
        flash(dest)
        -- an after-image left where he stood (the disguise swirl), and anyone in the way bowled over
        if CFG.BLINK_AFTERIMAGE ~= false then pcall(playFx, CFG.BLINK_AFTERIMAGE_FX or "/Game/VFX/PFX/Gameplay/MentalAbilities/Holobob/PFX_HolobobSwirl_start.PFX_HolobobSwirl_start", me, 1.0) end
        if CFG.BLINK_KNOCKDOWN ~= false then
            local sx, sy, sz = dest.X - me.X, dest.Y - me.Y, dest.Z - me.Z
            local len2 = sx * sx + sy * sy + sz * sz
            local skipB, hitB = playerKeys(), 0
            for _, m in ipairs(len2 > 1 and npcList() or {}) do
                local ml = valid(m) and not skipB[OK.keyOf(m)] and locOf(m)
                if ml then
                    local t = math.max(0, math.min(1, ((ml.X - me.X) * sx + (ml.Y - me.Y) * sy + (ml.Z - me.Z) * sz) / len2))
                    local cx, cy, cz = me.X + sx * t - ml.X, me.Y + sy * t - ml.Y, me.Z + sz * t - ml.Z
                    if cx * cx + cy * cy + cz * cz < (CFG.BLINK_KNOCK_WIDTH or 180) ^ 2 then
                        hitB = hitB + 1
                        local l = math.max(1, math.sqrt(sx * sx + sy * sy))
                        -- (thrown off to the side the path passed them, and a little forward)
                        local side = ((ml.X - me.X) * -sy + (ml.Y - me.Y) * sx) >= 0 and 1 or -1
                        pcall(fling, m, { X = (sx / l * 300) + (-sy / l) * side * 700, Y = (sy / l * 300) + (sx / l) * side * 700, Z = 350 }, false)
                    end
                end
            end
            if hitB > 0 then wlog("P%d Blink: bowled over %d on the way", i, hitB) end
        end
        now = locOf(pawn)
        wlog("P%d Blink: %.0f m (%s)", i, dist(me, dest) / 100, (now and dist(now, dest) < 150) and "arrived" or "the game held you back")
    end

    -- Psychic Shove: the knock-down the jetpack boost gives people when it starts, sent to
    -- wherever you aim. Everyone near that spot is thrown flat, away from it, unhurt; cars
    -- near it are shoved too.
    CAST.shove = function(i, p, pc, pawn, pressed)
        if not pressed then return end
        local at, dir = aimHit(pc, pawn, CFG.SHOVE_RANGE or 4000)
        local me = locOf(pawn)
        if not (me and dir) then return end
        if not at then local r = CFG.SHOVE_RANGE or 4000; at = { X = me.X + dir.X * r, Y = me.Y + dir.Y * r, Z = me.Z + dir.Z * r } end
        if not spend(p, CFG.SHOVE_COST or 1) then wlog("P%d: not enough concentration", i) return end
        local R = CFG.SHOVE_RADIUS or 650
        pcall(lightningRing, function() return { X = at.X, Y = at.Y, Z = at.Z + 20 } end, 6, function() return R * 0.5 end, 0.4, 0)
        local skip = playerKeys()
        local n0, nc = 0, 0
        for _, n in ipairs(npcList()) do
            local l = valid(n) and not skip[OK.keyOf(n)] and not (state.deadChar and state.deadChar(n)) and locOf(n)
            if l then
                local d = dist(l, at)
                if d < R then
                    -- away from the spot (and a little away from you, so a shove at your feet still clears room)
                    local dx, dy = l.X - at.X + dir.X * 60, l.Y - at.Y + dir.Y * 60
                    local dd = math.max(1, math.sqrt(dx * dx + dy * dy))
                    local sp = (CFG.SHOVE_PUSH or 1400) * (1.25 - d / R)
                    fling(n, { X = dx / dd * sp, Y = dy / dd * sp, Z = CFG.SHOVE_LIFT or 420 }, false)
                    mark(n, "Psychic Shove", 1.5)
                    n0 = n0 + 1
                end
            end
        end
        for _, v in ipairs(carList()) do
            local l = valid(v) and not skip[OK.keyOf(v)] and locOf(v)
            if l and dist(l, at) < R + 200 then
                local dx, dy = l.X - at.X, l.Y - at.Y
                local dd = math.max(1, math.sqrt(dx * dx + dy * dy))
                fling(v, { X = dx / dd * 600, Y = dy / dd * 600, Z = 250 }, true)
                nc = nc + 1
            end
        end
        wlog("P%d Psychic Shove %.0f m away: %d knocked down, %d cars shoved", i, dist(me, at) / 100, n0, nc)
    end

    CAST.swap = function(i, p, pc, pawn, pressed)
        if not pressed then return end
        local n = aimedNPC(pc, pawn, CFG.SWAP_RANGE or 3000)
        if not n and CFG.SWAP_CARS ~= false and state.vehicleEnter then
            -- a car: straight into its driver's seat
            local at = aimHit(pc, pawn, CFG.SWAP_RANGE or 3000)
            local car = nil
            -- (a tank is big: aimed at its side, the middle is further off - it was missed)
            if at then for _, v in ipairs(carList()) do local vl = valid(v) and locOf(v); if vl and dist(vl, at) < (OK.nameOf(v):find("Tank", 1, true) and 800 or 500) then car = v break end end end
            local cl, me = car and locOf(car), locOf(pawn)
            if cl and me and spend(p, 1) then
                flash(me)
                pcall(function() pawn:K2_SetActorLocation({ X = cl.X, Y = cl.Y, Z = cl.Z + 250 }, false, {}, true) end)
                flash(cl)
                local ok = false
                pcall(function() ok = state.vehicleEnter(i, pc, pawn) end)
                wlog("P%d Swap Places: into a car's driver's seat (%s)", i, ok and "in" or "the car wouldn't take you")
                return
            end
        end
        if not n then wlog("P%d Swap Places: nobody in front of you", i) return end
        local a, b = locOf(pawn), locOf(n)
        if not (a and b) then return end
        if not spend(p, 1) then wlog("P%d: not enough concentration", i) return end
        -- (the mind link first - the rings or chain between you - and a moment later you
        -- swap; before, it was instant)
        mark(n, "Swap Places", 1.5)
        pcall(function() subObj(n, "CharacterMovement"):StopMovementImmediately() end)
        local delay = CFG.SWAP_DELAY or 1.0
        local t0 = os.clock()
        local swapped, na = false, nil
        addJob("swapHold", function()
            local now = os.clock()
            if not (valid(n) and valid(pawn)) then return false end
            if not swapped then
                pcall(function() subObj(n, "CharacterMovement"):StopMovementImmediately() end)
                if now - t0 < delay then return true end
                swapped = true
                local a2, b2 = locOf(pawn), locOf(n)
                if not (a2 and b2) then return false end
                na = { X = a2.X, Y = a2.Y, Z = a2.Z + 20 }
                local pb = { X = b2.X, Y = b2.Y, Z = b2.Z + 20 }
                pcall(function() n:K2_TeleportTo(na, n:K2_GetActorRotation()) end)
                pcall(function() n:K2_SetActorLocation(na, false, {}, true) end)
                pcall(function() pawn:K2_SetActorLocation(pb, false, {}, true) end)
                flash(a2); flash(b2)
                t0 = now
                return true
            end
            -- held there a while (the crowd system pulled people back next to you after a third
            -- of a second); only moved back when it drifts, so it isn't dragged every frame
            if now - t0 > (CFG.SWAP_HOLD or 1.5) then return false end
            local cur = locOf(n)
            if cur and dist(cur, na) > 60 then pcall(function() n:K2_SetActorLocation(na, false, {}, true) end) end
            return true
        end)
        wlog("P%d swapped places with %s", i, OK.nameOf(n))
    end

    -- every projectile the mod knows (projectiles.txt): one per press, or the one picked
    local shotAt = 0
    CAST.weaponshot = function(i, p, pc, pawn, pressed)
        if not pressed or os.clock() < shotAt then return end
        shotAt = os.clock() + 0.25
        local names = state.projNames and state.projNames() or {}
        if #names == 0 then wlog("Weapon Shots: no projectiles known yet") return end
        local pick = state.weaponShotPick
        local name
        if pick and pick ~= "Cycle through all" then name = pick
        else
            p.wsIndex = (p.wsIndex or 0) % #names + 1
            name = names[p.wsIndex]
        end
        local cls = state.projClassFor and state.projClassFor(name, {})
        if not valid(cls) then wlog("Weapon Shots: %s couldn't be loaded", name) return end
        local at, dir, from = aimHit(pc, pawn, 20000)
        local me = locOf(pawn)
        if not (me and dir) then return end
        local start = { X = me.X + dir.X * 120, Y = me.Y + dir.Y * 120, Z = me.Z + 60 }
        local to = at or { X = start.X + dir.X * 8000, Y = start.Y + dir.Y * 8000, Z = start.Z + dir.Z * 8000 }
        local ok = pcall(fireProjectile, cls, start, to, pawn, CFG.WEAPON_SHOT_SPEED or 6000, false)
        p.powerLabel = "Weapon Shots: " .. name
        wlog("P%d Weapon Shots: %s (%s)", i, name, ok and "fired" or "failed")
    end

    CAST.callsaucer = function(i, p, pc, pawn, pressed)
        if not pressed then return end
        local fn = state.saucerFor and state.saucerFor(i) or ((i == 1) and state.trP1Saucer or state.trP2Saucer)
        if not fn then wlog("P%d Call Saucer: not available here", i) return end
        local inSaucer = state.wheelInSaucer and state.wheelInSaucer(pawn)
        local ok, err = pcall(fn, inSaucer and "On foot" or "Fly a saucer")
        wlog("P%d Call Saucer: %s (%s)", i, inSaucer and "back on foot" or "saucer called", ok and "ok" or tostring(err))
    end
    -- the shot of one of the enemy weapons the mod knows (npc_guns.txt), by part of its name
    local function enemyShot(part)
        for nm, g in pairs(state.npcGuns or {}) do
            if nm:find(part, 1, true) and g.proj then
                local c = StaticFindObject(g.proj)
                if valid(c) then return c end
            end
        end
        return nil
    end

    -- Silhouette Spin (her spin attack, seen when she fights): Crypto whirls on the spot like a
    -- tornado and sprays her atomizer shots out all around, a ring of them every moment, with a
    -- swirl of lightning around him. Her shots are borrowed from her weapon (meet her once);
    -- until then the Tesla coil's or the soldiers' shots stand in.
    CAST.tornado = function(i, p, pc, pawn, pressed)
        if not pressed then return end
        if (p.tornadoUntil or 0) > os.clock() then return end
        if not spend(p, CFG.TORNADO_COST or 3) then wlog("P%d: not enough concentration", i) return end
        local cls = enemyShot("AtomizerBeam") or enemyShot("Tesla") or enemyShot("SemiAutoRifle")
        local dur = CFG.TORNADO_SECONDS or 3.5
        local t0 = os.clock()
        p.tornadoUntil = t0 + dur
        local yaw0 = 0
        pcall(function() yaw0 = pawn:K2_GetActorRotation().Yaw end)
        local nextShot, ringN = 0, 0
        wlog("P%d Silhouette Spin (%s)", i, cls and OK.shortName(cls) or "no shot known: swirl only")
        -- her own tornado look (seen in her fight): the ground swirl and the outward spin, on
        -- him for the whole spin, with her tornado sound
        local looks = {}
        local root = nil
        pcall(function() root = pawn.RootComponent end)
        for _, fx in ipairs(CFG.TORNADO_FX or {
            "/Game/VFX/PFX/Gameplay/Silhouette/PFX_Silhouette_Spin_Ground.PFX_Silhouette_Spin_Ground",
            "/Game/VFX/PFX/Gameplay/Silhouette/PFX_Silhouette_Spin_Outwards.PFX_Silhouette_Spin_Outwards" }) do
            local c = valid(root) and playFx(fx, nil, CFG.TORNADO_FX_SCALE or 1.0, root) or nil
            if c then looks[#looks + 1] = c end
        end
        local me0 = locOf(pawn)
        local loop = me0 and playSound(CFG.TORNADO_SOUND or "/Game/Audio/Cues/Character/NPC/Silhouette/Tornado/s_silhouette_Tornado_Loop_cue.s_silhouette_Tornado_Loop_cue", me0, 1) or nil
        if not state.tornadoLookLogged then state.tornadoLookLogged = true; wlog("Silhouette Spin look: %d of her tornado effects on, her sound %s", #looks, loop and "on" or "not found") end
        local function lookOff()
            for _, c in ipairs(looks) do
                pcall(function() c:DeactivateSystem() end)
                pcall(function() c:K2_DestroyComponent(c) end)
            end
            looks = {}
            if loop then pcall(function() loop:Stop() end); loop = nil end
            local me1 = valid(pawn) and locOf(pawn)
            if me1 then pcall(playSound, CFG.TORNADO_END_SOUND or "/Game/Audio/Cues/Character/NPC/Silhouette/Tornado/s_silhouette_Tornado_End_cue.s_silhouette_Tornado_End_cue", me1, 1) end
        end
        local sucked = {}
        addJob("tornado" .. i, function()
            local now = os.clock()
            if now > p.tornadoUntil or not valid(pawn) then return false end
            local f = (now - t0) / dur
            -- (people nearby dragged in toward him, round and round)
            if CFG.TORNADO_SUCK ~= false then
                local me = locOf(pawn)
                local skipT = playerKeys()
                for _, t in ipairs(me and npcList() or {}) do
                    local tk = valid(t) and OK.keyOf(t)
                    local tl = tk and not skipT[tk] and locOf(t)
                    if tl and not (state.deadChar and state.deadChar(t)) then
                        local dx, dy = me.X - tl.X, me.Y - tl.Y
                        local d = math.sqrt(dx * dx + dy * dy)
                        if d < (CFG.TORNADO_SUCK_RANGE or 1400) and d > 1 then
                            sucked[tk] = t
                            local inS = d > 220 and (CFG.TORNADO_SUCK_SPEED or 700) or 0
                            local sw = CFG.TORNADO_SWIRL_SPEED or 600
                            pcall(function() t:LaunchCharacter({ X = dx / d * inS - dy / d * sw, Y = dy / d * inS + dx / d * sw, Z = 120 }, true, true) end)
                        end
                    end
                end
            end
            -- the spin: fast, slowing a touch at the end
            local yaw = yaw0 + (now - t0) * (CFG.TORNADO_DEG_PER_SEC or 900) * (1 - 0.3 * f)
            pcall(function() pawn:K2_SetActorRotation({ Pitch = 0, Yaw = yaw % 360, Roll = 0 }, false) end)
            local me = locOf(pawn)
            if me and now >= nextShot then
                nextShot = now + (CFG.TORNADO_SHOT_EVERY or 0.12)
                ringN = ringN + 1
                local n = CFG.TORNADO_SHOTS_PER_RING or 3
                if CFG.TORNADO_SHOTS ~= "atomizer" then
                    -- Zap-O-Matic lightning whipping out all around as he spins: at the people
                    -- near him (they're hurt), and out into the air between them
                    local hitN = 0
                    for _, t in ipairs(npcList()) do
                        local tl = valid(t) and locOf(t)
                        if tl and hitN < (CFG.TORNADO_ZAPS or 3) and (tl.X - me.X) ^ 2 + (tl.Y - me.Y) ^ 2 < (CFG.TORNADO_ZAP_REACH or 2200) ^ 2
                            and math.random() < 0.5 and not (state.deadChar and state.deadChar(t)) then
                            hitN = hitN + 1
                            if CFG.TORNADO_ARCS == true then pcall(arcTo, pawn, t, 0.3, { force = true }) end
                            pcall(playFx, CFG.TORNADO_SPARK or "/Game/VFX/PFX/Gameplay/Weapons/PFX_Zap-o-Matic_hit_impact_01.PFX_Zap-o-Matic_hit_impact_01", { X = tl.X, Y = tl.Y, Z = tl.Z + 60 }, 1.0)
                            pcall(hurt, t, CFG.TORNADO_ZAP_DAMAGE or 25, pawn)
                        end
                    end
                    for k = hitN, n - 1 do
                        local a = math.rad(yaw + k * 360 / n + ringN * 17)
                        local far = math.random(600, 1600)
                        local pt = { X = me.X + math.cos(a) * far, Y = me.Y + math.sin(a) * far, Z = me.Z + math.random(-40, 160) }
                        -- (no lightning actor here: aimed at nothing, one kind of Zap-O-Matic beam
                        -- crashed the game; the sparks show where each bolt lands)
                        if CFG.TORNADO_ARCS == true then pcall(arcTo, pawn, nil, 0.25, { force = true, toFn = function() return pt end }) end
                        -- (sparks where each bolt ends: the lightning alone didn't show)
                        pcall(playFx, CFG.TORNADO_SPARK or "/Game/VFX/PFX/Gameplay/Weapons/PFX_Zap-o-Matic_hit_impact_01.PFX_Zap-o-Matic_hit_impact_01", pt, 0.8)
                    end
                else
                for k = 0, n - 1 do
                    local a = math.rad(yaw + k * 360 / n + ringN * 17)
                    local from = { X = me.X + math.cos(a) * 80, Y = me.Y + math.sin(a) * 80, Z = me.Z + 40 }
                    local to = { X = me.X + math.cos(a) * 3000, Y = me.Y + math.sin(a) * 3000, Z = me.Z + 20 + math.random(-60, 60) }
                    if cls then pcall(fireProjectile, cls, from, to, pawn, CFG.TORNADO_SHOT_SPEED or 4000, 0) end
                end
                end
                -- the tornado: a lightning swirl climbing around him
                pcall(lightningRing, function() local l = locOf(pawn); return l and { X = l.X, Y = l.Y, Z = l.Z - 80 + (ringN % 6) * 40 } end, 1, function(g) return 90 + 40 * g end, 0.15, 0)
            end
            return true
        end, function()
            pcall(lookOff)
            if valid(pawn) then pcall(function() pawn:K2_SetActorRotation({ Pitch = 0, Yaw = yaw0, Roll = 0 }, false) end) end
            -- and when it stops, everyone it gathered is flung out
            local me = valid(pawn) and locOf(pawn)
            local nF = 0
            for _, t in pairs(sucked) do
                local tl = me and valid(t) and locOf(t)
                if tl then
                    local dx, dy = tl.X - me.X, tl.Y - me.Y
                    local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                    local sp = CFG.TORNADO_FLING or 2200
                    pcall(fling, t, { X = dx / d * sp, Y = dy / d * sp, Z = sp * 0.45 }, false)
                    nF = nF + 1
                end
            end
            if nF > 0 then wlog("P%d Silhouette Spin: flung %d out", i, nF) end
        end)
    end
    -- (her tornado look loaded in the main menu: nothing is loaded from disk inside a map)
    if state.bankAdd then
        for _, pth in ipairs({ "/Game/VFX/PFX/Gameplay/Silhouette/PFX_Silhouette_Spin_Ground.PFX_Silhouette_Spin_Ground",
            "/Game/VFX/PFX/Gameplay/Silhouette/PFX_Silhouette_Spin_Outwards.PFX_Silhouette_Spin_Outwards",
            "/Game/Audio/Cues/Character/NPC/Silhouette/Tornado/s_silhouette_Tornado_Loop_cue.s_silhouette_Tornado_Loop_cue",
            "/Game/Audio/Cues/Character/NPC/Silhouette/Tornado/s_silhouette_Tornado_End_cue.s_silhouette_Tornado_End_cue",
            "/Game/VFX/PFX/Gameplay/Weapons/PFX_Zap-o-Matic_hit_impact_01.PFX_Zap-o-Matic_hit_impact_01" }) do
            pcall(state.bankAdd, pth)
        end
    end
    POWER_COLOR["Silhouette Spin"] = { R = 0.7, G = 0.3, B = 1.0, A = 1 }

    -- Mass Pyro: the Navy support shelling (the boss's), brought down where you aim; whoever is
    -- in the blast catches fire (the game's own burning: they flail and run)
    CAST.masspyro = function(i, p, pc, pawn, pressed)
        if not pressed then return end
        local me = locOf(pawn)
        local at, dir = aimHit(pc, pawn, CFG.MASS_PYRO_RANGE or 5000)
        if not (me and dir) then return end
        if not at then local r = 2500; at = { X = me.X + dir.X * r, Y = me.Y + dir.Y * r, Z = me.Z } end
        if not spend(p, CFG.MASS_PYRO_COST or 3) then wlog("P%d: not enough concentration", i) return end
        local cls = enemyShot("NavySupport")
        local shot = nil
        if cls then
            local okF, pr = pcall(fireProjectile, cls, { X = at.X, Y = at.Y, Z = at.Z + 1200 }, at, pawn, 3500, 0)
            shot = okF and pr or nil
        end
        local R = CFG.MASS_PYRO_RADIUS or 900
        pcall(lightningRing, function() return { X = at.X, Y = at.Y, Z = at.Z + 20 } end, 6, function(f) return R * (0.3 + 0.7 * f) end, 0.6, 0)
        after(CFG.MASS_PYRO_DELAY or 0.6, function()
            local skip = playerKeys()
            local n = 0
            for _, m in ipairs(npcList()) do
                local mk = valid(m) and OK.keyOf(m)
                local ml = mk and not skip[mk] and locOf(m)
                if ml and dist(ml, at) < R and math.abs(ml.Z - at.Z) < 400 and not (state.deadChar and state.deadChar(m)) then
                    -- (out of any scripted pose first, so they can run)
                    pcall(function() m:StopAnimMontage(nil) end)
                    pcall(function() m.Mesh:SetAnimationMode(0) end)
                    if ignite(m, pawn) then
                        n = n + 1
                        pcall(runAway, m, at, CFG.PYRO_ASH_SECONDS or 6)
                    end
                end
            end
            if not cls then pcall(gameExplosion, at, pawn) end
            -- a ring of fire left burning on the ground for a few seconds: walk in, catch fire
            if CFG.MASS_PYRO_RING ~= false then
                local rr = R * (CFG.MASS_PYRO_RING_AT or 0.55)
                local cnt = CFG.MASS_PYRO_RING_FLAMES or 10
                local flames = {}
                for f = 1, cnt do
                    local an = f / cnt * math.pi * 2
                    local okF, c = pcall(playFx, "/Game/VFX/PFX/Gameplay/Weapons/Mech/PFX_ArmquistRemainingFlames.PFX_ArmquistRemainingFlames", { X = at.X + math.cos(an) * rr, Y = at.Y + math.sin(an) * rr, Z = at.Z - 60 }, CFG.MASS_PYRO_RING_SCALE or 0.55)
                    if okF and c then flames[#flames + 1] = c end
                end
                -- (those flames loop forever by themselves: put out when the ring's time is up)
                after((CFG.MASS_PYRO_RING_SECONDS or 6) + 0.2, function()
                    for _, c in ipairs(flames) do
                        if valid(c) then
                            pcall(function() c:DeactivateSystem() end)
                            local cc = c
                            after(2.0, function() if valid(cc) then pcall(function() cc:K2_DestroyComponent(cc) end) end end)
                        end
                    end
                end)
                local tR, nextR = os.clock(), 0
                addJob("massPyroRing", function()
                    local now = os.clock()
                    if now - tR > (CFG.MASS_PYRO_RING_SECONDS or 6) then return false end
                    if now < nextR then return true end
                    nextR = now + 0.4
                    local skip2 = playerKeys()
                    for _, m in ipairs(npcList()) do
                        local mk = valid(m) and OK.keyOf(m)
                        local ml = mk and not skip2[mk] and locOf(m)
                        if ml and math.abs(dist(ml, at) - rr) < 160 and math.abs(ml.Z - at.Z) < 300 and not (state.deadChar and state.deadChar(m)) then
                            if ignite(m, pawn) then pcall(runAway, m, at, 4) end
                        end
                    end
                    return true
                end)
            end
            wlog("P%d Mass Pyro: %d set alight (%s)", i, n, cls and "the Navy's shelling" or "no Navy shot known yet: a plain blast")
        end)
    end

    -- Ball Lightning: the Tesla coil's shot, gold and blue, jumping from one to the next
    -- (people first, then cars); a person it kills is left a glowing yellow skeleton, and
    -- everyone it hits flashes one for a moment, the Zap-O-Matic's way
    local function flashSkeleton(n, col, secs)
        if not (valid(n) and state.glowSkeleton) then return end
        local mesh = n.Mesh
        local oldMesh, mats = nil, {}
        pcall(function() oldMesh = mesh.SkeletalMesh end)
        pcall(function()
            local cnt = mesh:GetNumMaterials()
            for k = 0, cnt - 1 do mats[k] = mesh:GetMaterial(k) end
        end)
        if not state.glowSkeleton(n, col, nil) then return end
        after(secs or CFG.BALL_FLASH_SECONDS or 0.35, function()
            if not valid(n) then return end
            if state.deadChar and state.deadChar(n) then
                -- dead: stays a skeleton, cleared after a while
                after(CFG.BALL_SKELETON_SECONDS or 10, function()
                    if valid(n) then pcall(function() n:SetActorHiddenInGame(true) end); pcall(function() n:SetActorEnableCollision(false) end) end
                end)
                return
            end
            if valid(oldMesh) then pcall(function() mesh:SetSkeletalMesh(oldMesh, false) end) end
            for k, m in pairs(mats) do if valid(m) then pcall(function() mesh:SetMaterial(k, m) end) end end
        end)
    end
    CAST.balllightning = function(i, p, pc, pawn, pressed)
        if not pressed then return end
        local first = aimedNPC(pc, pawn, CFG.BALL_LIGHTNING_RANGE or 3000) or aimedCar(pc, pawn, CFG.BALL_LIGHTNING_RANGE or 3000)
        if not first then wlog("P%d Ball Lightning: nobody in front of you", i) return end
        if not spend(p, CFG.BALL_LIGHTNING_COST or 2) then wlog("P%d: not enough concentration", i) return end
        local cls = enemyShot("TeslaCoil")
        -- a bright yellow core that crackles (it flickers in size), in a thin blue shell
        local GOLD = { R = 1.0, G = 0.85, B = 0.1, A = 1, op = 1.0, glow = CFG.BALL_LIGHTNING_GLOW or 80, lines = 0.6 }
        local BLUE = { R = 0.25, G = 0.6, B = 1.0, A = 1, op = 0.3, glow = 20 }
        local hit, chain = {}, { first }
        hit[OK.keyOf(first)] = true
        local skip = playerKeys()
        -- the jumps: nearest next one, people first, then cars
        local jumps, reach = CFG.BALL_LIGHTNING_JUMPS or 4, CFG.BALL_LIGHTNING_REACH or 1300
        for _ = 1, jumps do
            local from = locOf(chain[#chain])
            if not from then break end
            local best, bd = nil, reach
            for _, m in ipairs(npcList()) do
                local mk = valid(m) and OK.keyOf(m)
                if mk and not hit[mk] and not skip[mk] and not (state.deadChar and state.deadChar(m)) then
                    local ml = locOf(m)
                    if ml and dist(ml, from) < bd then best, bd = m, dist(ml, from) end
                end
            end
            if not best then
                bd = reach
                for _, v in ipairs(carList()) do
                    local vk = valid(v) and OK.keyOf(v)
                    if vk and not hit[vk] then
                        local vl = locOf(v)
                        if vl and dist(vl, from) < bd then best, bd = v, dist(vl, from) end
                    end
                end
            end
            if not best then break end
            hit[OK.keyOf(best)] = true
            chain[#chain + 1] = best
        end
        local prev = pawn
        for k, t in ipairs(chain) do
            local src = prev
            after((CFG.BALL_LIGHTNING_HOP or 0.45) * (k - 1), function()
                if not valid(t) then return end
                local a0, b0 = locOf(src), locOf(t)
                if not (a0 and b0) then return end
                -- the Tesla coil's own shot along the jump
                -- (the Tesla coil's shot on the first jump only: it splits by itself, and one on
                -- every jump looked like many)
                -- (the Tesla shot off unless asked: its blue shot flew its own way, apart from the gold ball)
                if cls and k == 1 and CFG.BALL_LIGHTNING_TESLA == true then pcall(fireProjectile, cls, { X = a0.X, Y = a0.Y, Z = a0.Z + 60 }, { X = b0.X, Y = b0.Y, Z = b0.Z + 40 }, pawn, 4000, 0) end
                -- the ball itself: gold, with a blue shell, flying the jump
                local ball = spawnSphere(a0, 0.5, GOLD, true)
                local shell = spawnSphere(a0, 0.75, BLUE, true)
                local t0 = os.clock()
                addJob("ballLightning", function()
                    local f = math.min(1, (os.clock() - t0) / (CFG.BALL_LIGHTNING_FLY or 0.4))
                    local bl = valid(t) and locOf(t) or b0
                    local at = { X = a0.X + (bl.X - a0.X) * f, Y = a0.Y + (bl.Y - a0.Y) * f, Z = a0.Z + 60 + (bl.Z - a0.Z - 20) * f }
                    moveTo(ball, at); moveTo(shell, at)
                    scaleTo(ball, 0.4 + math.random() * 0.25)   -- (the crackle)
                    return f < 1
                end, function() destroy(ball); destroy(shell) end)
                pcall(arcTo, src, t, 0.3, { force = true })
                after(CFG.BALL_LIGHTNING_FLY or 0.4, function()
                    if not valid(t) then return end
                    pcall(lightningRing, function() return locOf(t) end, 4, function() return 90 end, 0.3, 0)
                    local person = false
                    pcall(function() person = valid(t.CharacterMovement) end)
                    if person then
                        hurt(t, CFG.BALL_LIGHTNING_DAMAGE or 45, pawn)
                        local fsecs = CFG.BALL_FLOAT_SECONDS or 4.5
                        -- (robots, power suits, turrets and bosses just take the damage: no skeleton,
                        -- no floating, no scream)
                        local cn = OK.nameOf(t:GetClass()) or ""
                        local machine = false
                        for _, w in ipairs({ "Boss", "Robot", "PowerSuit", "Powersuit", "Mech", "Turret", "Sentry", "Drone", "Tesla" }) do if cn:find(w, 1, true) then machine = true break end end
                        local floats = CFG.BALL_LIGHTNING_FLOAT ~= false and not machine
                        if not machine then pcall(flashSkeleton, t, { R = 1.0, G = 0.85, B = 0.1 }, floats and fsecs or nil) end
                        -- (no gravity for a while: limp, they float up and drift away from
                        -- Crypto, turning over, the electric skeleton on them the whole time,
                        -- sparks crackling on them; then they drop)
                        if floats then
                            local from = locOf(pawn) or a0
                            local tl = locOf(t) or b0
                            local ax, ay = tl.X - from.X, tl.Y - from.Y
                            local al = math.max(1, math.sqrt(ax * ax + ay * ay))
                            ax, ay = ax / al, ay / al
                            -- (on their own body, not a ragdoll: a ragdoll with the skeleton swapped in
                            -- never lifted)
                            local cm = t.CharacterMovement
                            local g0 = 1
                            pcall(function() g0 = cm.GravityScale end)
                            pcall(function() local c = t:GetController(); c.BrainComponent:StopLogic("Ball Lightning") end)
                            pcall(function() cm.GravityScale = 0 end)
                            pcall(function() cm:SetMovementMode(5, 0) end)   -- (flying)
                            local rel0 = nil
                            pcall(function() rel0 = t.Mesh:GetRelativeRotation() end)
                            local spin = { P = (math.random() - 0.5) * 260, Y = (math.random() - 0.5) * 220, R = 120 + math.random() * 160 }
                            local f0, sparkAt2, ang = os.clock(), 0, { P = 0, Y = 0, R = 0 }
                            local last = os.clock()
                            addJob("ballFloat", function()
                                if not valid(t) then return false end
                                local nowF = os.clock()
                                local tt, dtF = nowF - f0, math.min(0.1, nowF - last)
                                last = nowF
                                local up = tt < 1.4 and (CFG.BALL_FLOAT_UP or 170) or 20
                                local drift = CFG.BALL_FLOAT_DRIFT or 160
                                -- (moved up and away directly: their own movement never lifted them)
                                local tl2 = locOf(t)
                                if tl2 then pcall(function() t:K2_SetActorLocation({ X = tl2.X + ax * drift * dtF, Y = tl2.Y + ay * drift * dtF, Z = tl2.Z + up * dtF }, true, {}, true) end) end
                                pcall(function() cm.Velocity = { X = 0, Y = 0, Z = 0 } end)
                                ang.P, ang.Y, ang.R = ang.P + spin.P * dtF, ang.Y + spin.Y * dtF, ang.R + spin.R * dtF
                                pcall(function() t.Mesh:K2_SetRelativeRotation({ Pitch = ang.P, Yaw = (rel0 and rel0.Yaw or -90) + ang.Y, Roll = ang.R }, false, {}, true) end)
                                if nowF >= sparkAt2 then
                                    sparkAt2 = nowF + 0.35
                                    local sl = locOf(t)
                                    if sl then pcall(playFx, "/Game/VFX/PFX/Gameplay/Weapons/PFX_Zap-o-Matic_hit_impact_01.PFX_Zap-o-Matic_hit_impact_01", sl, 0.8) end
                                end
                                return tt < fsecs
                            end, function()
                                if not valid(t) then return end
                                pcall(function() cm.GravityScale = (type(g0) == "number" and g0 > 0) and g0 or 1 end)
                                -- (dropped, landing on their feet, and back to themselves: left limp they
                                -- never got up)
                                pcall(function() cm:SetMovementMode(3, 0) end)
                                if rel0 then pcall(function() t.Mesh:K2_SetRelativeRotation(rel0, false, {}, true) end) end
                                after(1.5, function() if valid(t) then pcall(function() local c = t:GetController(); c.BrainComponent:RestartLogic() end) end end)
                            end)
                            if not state.ballFloatLogged then state.ballFloatLogged = true; wlog("Ball Lightning: %s floats away (limp when hit: %s)", OK.shortName(t:GetClass()) or "?", tostring(isLimp(t))) end
                            -- (their zapped cry, as the Zap-O-Matic gets out of them, while they float;
                            -- its end cry when they drop)
                            local cn = OK.nameOf(t:GetClass())
                            local kind = (cn:find("Cop", 1, true) and "cop") or (cn:find("Soldier", 1, true) and "soldier") or (cn:find("Majestic", 1, true) and "majestic")
                                or (cn:find("Scientist", 1, true) and "scientist") or (cn:find("Mutant", 1, true) and "psimutant")
                                or (cn:find("Female", 1, true) and (cn:find("Rural", 1, true) and "farmerswife" or "ruralfemale")) or "farmer"
                            local VO = "/Game/Audio/Cues/VO/v_behav_zapped_" .. kind .. "_cue.v_behav_zapped_" .. kind .. "_cue"
                            local endKind = (kind == "ruralfemale" or kind == "farmerswife") and "female" or kind
                            local VOEND = "/Game/Audio/Cues/VO/v_behav_zappedend_" .. endKind .. "_cue.v_behav_zappedend_" .. endKind .. "_cue"
                            -- (one cry per person: not again for a while if they're hit again, and no
                            -- second cry when they drop unless asked for)
                            state.ballCried = state.ballCried or {}
                            local ck = OK.keyOf(t)
                            -- (and one cry at a time across everyone: a chain of four made a wall of screams)
                            if os.clock() - (state.ballCried[ck] or -100) > (CFG.BALL_LIGHTNING_CRY_GAP or 1e9) and os.clock() - (state.ballCryAny or -100) > (CFG.BALL_LIGHTNING_CRY_EVERY or 4) and CFG.BALL_LIGHTNING_CRY ~= false then
                                state.ballCryAny = os.clock()
                                state.ballCried[ck] = os.clock()
                                pcall(playSound, VO, locOf(t), 1.0)
                                if CFG.BALL_LIGHTNING_END_CRY == true then
                                    after(math.max(0.5, fsecs - 0.3), function() if valid(t) then pcall(playSound, VOEND, locOf(t), 0.9) end end)
                                end
                            end
                        end
                    else
                        hurt(t, CFG.BALL_LIGHTNING_CAR_DAMAGE or 120, pawn)
                        pcall(fling, t, { X = 0, Y = 0, Z = 250 }, true)
                    end
                end)
            end)
            prev = t
        end
        wlog("P%d Ball Lightning: %d hit", i, #chain)
    end

    -- L3 + R3 held 2 s: stuck (in the ground, in a wall)? To the nearest saucer landing pad,
    -- on its ground. In a saucer: out first.
    state.unstuck = function(i, pc, pawn)
        local inUfo = state.wheelInSaucer and state.wheelInSaucer(pawn)
        if inUfo then
            local fn = state.saucerFor and state.saucerFor(i) or ((i == 1) and state.trP1Saucer or state.trP2Saucer)
            if fn then pcall(fn, "On foot") end
            pawn = getPawn(pc)
        end
        local me = locOf(pawn)
        if not me then return end
        local best, bd = nil, math.huge
        for _, s0 in ipairs(FindAllOf("BP_UFOLandingSite_C") or {}) do
            local l = valid(s0) and locOf(s0)
            if l then local d = dist(l, me); if d < bd then best, bd = l, d end end
        end
        local to = best or { X = me.X, Y = me.Y, Z = me.Z + 300 }
        local g = state.groundBelow and state.groundBelow({ X = to.X, Y = to.Y, Z = to.Z + 500 }, { pawn })
        if g then to = { X = g.X, Y = g.Y, Z = g.Z + 120 } end
        local ok = pcall(function() pawn:K2_TeleportTo(to, pawn:K2_GetActorRotation()) end)
        pcall(function() pawn.CharacterMovement.Velocity = { X = 0, Y = 0, Z = 0 } end)
        wlog("P%d unstuck: to %s %.0f m away (%s)", i, best and "the nearest landing pad" or "3 m up", best and bd / 100 or 3, ok and "ok" or "failed")
        if state.toast then pcall(state.toast, best and "Unstuck: to the nearest landing pad" or "Unstuck", 3) end
    end
    -- L3 + R3 together (on foot, in the saucer, wheel open or not): call the saucer / back
    -- on foot. It was a power on the grid.
    -- tap L3 + R3: call the saucer (or back on foot); hold them 2 s: unstuck
    local callHeld, callDone = {}, {}
    OK.addTickJob("callSaucerPad", 0.05, function()
        if CFG.CALL_SAUCER_PAD == false then return end
        for i, pc in ipairs(controllers()) do
            -- (only with LB held - the wheel up - too: L3 + R3 alone went off while using the sticks)
            local both = kbDown(pc, "Gamepad_LeftThumbstick") and kbDown(pc, "Gamepad_RightThumbstick") and not kbDown(pc, "Gamepad_Special_Left")
                and (CFG.CALL_SAUCER_NEEDS_LB == false or kbDown(pc, "Gamepad_LeftShoulder") or callHeld[i] ~= nil)
            local pawn = getPawn(pc)
            if both then
                callHeld[i] = callHeld[i] or os.clock()
                -- (holding them no longer moves you to a landing pad - it got you stuck underground;
                -- CFG.UNSTUCK_PAD = true brings it back)
                if CFG.UNSTUCK_PAD == true and not callDone[i] and os.clock() - callHeld[i] >= (CFG.UNSTUCK_HOLD or 2.0) and valid(pawn) and state.unstuck then
                    callDone[i] = true
                    pcall(state.unstuck, i, pc, pawn)
                end
            elseif callHeld[i] then
                -- let go: a tap calls the saucer (not after an unstuck)
                if not callDone[i] and os.clock() - callHeld[i] < (CFG.UNSTUCK_HOLD or 2.0) and valid(pawn) and P[i] then
                    pcall(CAST.callsaucer, i, P[i], pc, pawn, true)
                end
                callHeld[i], callDone[i] = nil, nil
            end
        end
    end)

    ------------------------------------------------------------------------------------------
    -- PK costs concentration (trainer): the bar drains while you hold something; when it's
    -- empty, it's let go
    ------------------------------------------------------------------------------------------
    local PK_COST = { ["Off"] = 0, ["Light"] = 0.9, ["Heavy"] = 2.0 }     -- dots a second (on top of what fills back)
    OK.addTickJob("pkConcentration", 0.1, function()
        local rate = PK_COST[state.pkCost or "Off"] or 0
        if rate <= 0 or state.endlessConc then return end
        for i, pc in ipairs(controllers()) do
            local pawn = getPawn(pc)
            local t, ab = nil, nil
            if valid(pawn) then t, ab = state.pkHeldOf(pawn) end
            local p = P[i]
            if t then
                -- the bar doesn't fill back while you hold, and drains on top
                p.pool = math.max(0, (p.pool or 1) - (rate * DOT + DOT / CFG.POWER_DOT_SECONDS) * 0.1)
            end
            local empty = (p.pool or 1) < DOT * 0.5
            if ab and empty then
                -- empty: PK lets go, and can't start again until a dot comes back
                pcall(function() ab.m_fCurrentCooldown = 0.5 end)
                if t then
                    pcall(function() ab:ForceStop() end)
                    pcall(function() ab:OnObjectReleased() end)
                    if isNPC(t) then pcall(function() t:OnPKDrop() end) end
                    if not p.pkEmptyLogged then p.pkEmptyLogged = true; wlog("P%d: out of concentration, PK let go", i) end
                end
            elseif not empty then
                p.pkEmptyLogged = nil
            end
        end
    end)

    ------------------------------------------------------------------------------------------
    -- Pox's hologram rides the Sentry drone: a small see-through copy of Crypto standing on
    -- it, moving with Crypto's own animation
    ------------------------------------------------------------------------------------------
    local HOLO_MAT = "/Game/VFX/Materials/Meshes/M_Hologram_01.M_Hologram_01"
    -- Pox's own model: found the first time it's in memory (the mothership, his cutscenes),
    -- remembered in pox_mesh.txt and loaded in the main menu from then on
    local POX_FILE = "ue4ss/Mods/OverkillCoop/pox_mesh.txt"
    local poxPath = nil
    do
        local f = io.open(POX_FILE, "r")
        if f then poxPath = (f:read("*l") or ""):match("^(/Game/%S+)"); f:close() end
        if poxPath and state.bankAdd then state.bankAdd(poxPath) end
    end
    -- Pox's animation (his antennae bend down to his drone in it; without it the model stands
    -- in its bind pose, antennae straight out): the anim blueprint his live model runs, found
    -- on the mothership, kept in pox_anim.txt and loaded in the main menu
    local POX_ANIM_FILE = "ue4ss/Mods/OverkillCoop/pox_anim.txt"
    local poxAnim = nil
    do
        local f = io.open(POX_ANIM_FILE, "r")
        if f then poxAnim = (f:read("*l") or ""):match("^(/Game/%S+)"); f:close() end
        if poxAnim and state.bankAdd then state.bankAdd(poxAnim) end
    end
    OK.onWorldChange(function()
        if poxAnim then return end
        OK.later(8, "poxAnimScan", function()
            pcall(function()
                for _, c in ipairs(FindAllOf("SkeletalMeshComponent") or {}) do
                    local okM, mn = pcall(function() return OK.nameOf(c.SkeletalMesh) end)
                    local short = okM and (mn:match("([^/%.%s]+)$") or "") or ""
                    if short:lower():find("pox") and not short:lower():find("drone") then
                        local okA, ac = pcall(function() return c.AnimClass end)
                        local ap = okA and valid(ac) and OK.nameOf(ac) or ""
                        ap = ap:match("%s(/Game/%S+)$") or ap
                        if ap:find("^/Game/") then
                            poxAnim = ap
                            local f = io.open(POX_ANIM_FILE, "w")
                            if f then f:write(ap .. "\n"); f:close() end
                            if state.bankAdd then state.bankAdd(ap) end
                            wlog("Pox's animation found: %s (the drone hologram uses it from now on)", ap)
                            return
                        end
                    end
                end
            end)
        end)
    end)
    OK.onWorldChange(function()
        if poxPath then return end
        OK.later(6, "poxMeshScan", function()
            pcall(function()
                for _, m in ipairs(FindAllOf("SkeletalMesh") or {}) do
                    local full = valid(m) and OK.nameOf(m) or ""
                    local path = full:match("%s(/Game/%S+)$") or full
                    local short = path:match("([^/%.]+)$") or ""
                    if short:lower():find("pox") and not short:lower():find("drone") then
                        poxPath = path
                        local f = io.open(POX_FILE, "w")
                        if f then f:write(path .. "\n"); f:close() end
                        if state.bankAdd then state.bankAdd(path) end
                        wlog("Pox's model found: %s (the drone hologram uses it from now on)", path)
                        return
                    end
                end
            end)
        end)
    end)
    -- THE DANCING HOLOGRAM COW (Rockwell's minigame): its model, its dance, its hologram
    -- materials and its size, found the first time it's on a map, kept in holo_cow.txt and
    -- loaded in the main menu from then on; the drone's "Cow" hologram becomes that one
    local HOLO_COW_FILE = "ue4ss/Mods/OverkillCoop/holo_cow.txt"
    local holoCow = nil
    do
        local f = io.open(HOLO_COW_FILE, "r")
        if f then
            holoCow = { mats = {} }
            for line in f:lines() do
                local k, v = line:match("^(%w+)%s+(%S+)")
                if k == "mat" then holoCow.mats[#holoCow.mats + 1] = v elseif k then holoCow[k] = v end
            end
            f:close()
            for _, pth in ipairs({ holoCow.mesh, holoCow.anim, holoCow.animClass }) do if pth and pth:find("^/Game/") and state.bankAdd then state.bankAdd(pth) end end
            for _, m in ipairs(holoCow.mats) do if m:find("^/Game/") and state.bankAdd then state.bankAdd(m) end end
            if not holoCow.mesh then holoCow = nil end
        end
    end
    local function pathOf(o)
        local full = valid(o) and OK.nameOf(o) or ""
        return full:match("%s(/Game/%S+)$") or (full:find("^/Game/") and full) or nil
    end
    OK.onWorldChange(function()
        if holoCow then return end
        for _, t in ipairs({ 10, 30, 60 }) do
            OK.later(t, "holoCowScan" .. t, function()
                if holoCow then return end
                pcall(function()
                    for _, c in ipairs(FindAllOf("SkeletalMeshComponent") or {}) do
                        local mesh = c.SkeletalMesh
                        local mp = pathOf(mesh) or ""
                        if mp:lower():find("cow") then
                            local owner = ""
                            pcall(function() owner = OK.nameOf(c:GetOwner():GetClass()) end)
                            local mats, holo = {}, owner:lower():find("holo") ~= nil
                            local nm = 1
                            pcall(function() nm = c:GetNumMaterials() end)
                            for k = 0, (nm or 1) - 1 do
                                pcall(function()
                                    local m = c:GetMaterial(k)
                                    local pth = pathOf(m)
                                    if not pth then pcall(function() pth = pathOf(m.Parent) end) end
                                    if pth then mats[#mats + 1] = pth; if pth:lower():find("holo") then holo = true end end
                                end)
                            end
                            if holo then
                                local rec = { mesh = mp, mats = mats }
                                pcall(function() rec.anim = pathOf(c.AnimationData.AnimToPlay) end)
                                pcall(function() local ai = c:GetAnimInstance(); if valid(ai) then rec.animClass = pathOf(ai:GetClass()) end end)
                                pcall(function()
                                    local ai = c:GetAnimInstance()
                                    local mt = ai:GetCurrentActiveMontage()
                                    if valid(mt) then rec.montage = pathOf(mt) end
                                end)
                                pcall(function() local sc = c:K2_GetComponentScale(); rec.scale = string.format("%.3f", sc.Z) end)
                                local f = io.open(HOLO_COW_FILE, "w")
                                if f then
                                    for _, k in ipairs({ "mesh", "anim", "animClass", "montage", "scale" }) do if rec[k] then f:write(k .. " " .. rec[k] .. "\n") end end
                                    for _, m in ipairs(mats) do f:write("mat " .. m .. "\n") end
                                    f:close()
                                end
                                holoCow = rec
                                for _, pth in ipairs({ rec.mesh, rec.anim, rec.animClass, rec.montage }) do if pth and state.bankAdd then state.bankAdd(pth) end end
                                for _, m in ipairs(mats) do if state.bankAdd then state.bankAdd(m) end end
                                wlog("Hologram cow found (%s): mesh %s, dance %s, anim class %s, montage %s, size %s, materials %s", owner,
                                    mp, tostring(rec.anim), tostring(rec.animClass), tostring(rec.montage), tostring(rec.scale), table.concat(mats, ", "))
                                return
                            end
                        end
                    end
                end)
            end)
        end
    end)
    -- what rides the drone (trainer > Combat: Drone hologram): Pox, or one of the game's own
    -- models in hologram, the way the Rockwell minigame puts a cow on it
    local HOLO_MODELS = {
        ["Cow"] = { "/Game/Meshes/Characters/Animals/cow.cow", 0.175 },   -- (half size)
        ["Chicken"] = { "/Game/Meshes/Characters/Animals/chicken_skeletal_mesh.chicken_skeletal_mesh", 0.9 },
        ["Crypto"] = { "/Game/Meshes/Characters/crypto.Crypto", 0.45 },
        ["Psi mutant"] = { "/Game/Meshes/Characters/Psi_Mutant_skeletal_mesh.Psi_Mutant_skeletal_mesh", 0.3 },
        -- Pox's own hologram model (the one from the cutscenes), with its own hologram materials
        ["Pox hologram"] = { "/Game/Meshes/Characters/POX_holo_skeletal_mesh.POX_holo_skeletal_mesh", 0.6, own = true },
    }
    for _, mp in ipairs({ "/Game/VFX/Materials/Meshes/Instances/MI_Hologram_Pox_Head.MI_Hologram_Pox_Head",
        "/Game/VFX/Materials/Meshes/Instances/MI_Hologram_Pox_Head_MetalParts.MI_Hologram_Pox_Head_MetalParts",
        "/Game/VFX/Materials/Meshes/Instances/MI_Hologram_Pox_Head_Misc.MI_Hologram_Pox_Head_Misc" }) do
        if state.bankAdd then state.bankAdd(mp) end
    end
    for _, m in pairs(HOLO_MODELS) do if state.bankAdd then state.bankAdd(m[1]) end end
    state.droneHoloPick = state.droneHoloPick or CFG.DRONE_HOLO_DEFAULT or "Cow"   -- (the dancing cow, once it's been seen in Rockwell)
    local function makeHolo(pawn, drone)
        local pick = state.droneHoloPick
        local mesh, scaleFor, ownLook = nil, nil, false
        if pick == "Pox" then
            mesh = poxPath and StaticFindObject(poxPath) or nil
            if not valid(mesh) then
                if not state.poxMissingLogged then state.poxMissingLogged = true; wlog("Drone hologram: Pox's model isn't known yet (visit the mothership once)") end
                return nil
            end
        elseif pick == "Cow" and holoCow and valid(StaticFindObject(holoCow.mesh)) then
            -- (the minigame's own dancing hologram cow, its own materials and size)
            mesh = StaticFindObject(holoCow.mesh)
            scaleFor = (tonumber(holoCow.scale) or 1) * (CFG.HOLO_COW_SCALE or 0.5)   -- (half size)
            ownLook = #holoCow.mats > 0
        elseif pick == "Woman (random)" then
            -- a woman from the people around: her body, her animation (and her hair / head parts
            -- as extra pieces), all in the hologram look, dancing
            local women = {}
            for _, n in ipairs(npcList()) do
                local cn = valid(n) and OK.shortName(n:GetClass()) or ""
                -- (only the swimsuit and bathrobe women: another one crashed the game as she was made)
                local okKind = false
                for _, w in ipairs(CFG.HOLO_WOMAN_KINDS or { "Swimsuit", "Bathrobe" }) do if cn:find(w, 1, true) then okKind = true end end
                if cn:find("Female", 1, true) and okKind and not (state.deadChar and state.deadChar(n)) and not isLimp(n) then women[#women + 1] = n end
            end
            if #women == 0 then wlog("Drone hologram: no woman in a swimsuit or bathrobe around to copy") return nil end
            state.holoWoman = women[math.random(#women)]
            pcall(function() mesh = state.holoWoman.Mesh.SkeletalMesh end)
            scaleFor = CFG.HOLO_WOMAN_SCALE or 1.0
            if not valid(mesh) then return nil end
        elseif HOLO_MODELS[pick] then
            mesh = StaticFindObject(HOLO_MODELS[pick][1])
            scaleFor = HOLO_MODELS[pick][2]
            if HOLO_MODELS[pick].own then ownLook = true end
            if not valid(mesh) then wlog("Drone hologram: the %s model isn't loaded (start from the main menu)", pick) return nil end
        else
            return nil
        end
        local at = locOf(drone)
        local ok, a = pcall(function() return OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.SkeletalMeshActor"), at, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
        if not (ok and valid(a)) then return nil end
        local sk = a.SkeletalMeshComponent
        pcall(function() sk:SetMobility(2) end)
        pcall(function() sk:SetSkeletalMesh(mesh, true) end)
        pcall(function() sk:SetCollisionEnabled(0) end)
        -- (the cutscenes' look: Pox's bust floating above the drone, a little smaller than Crypto)
        local sc = scaleFor or CFG.DRONE_HOLO_SCALE or 0.6
        pcall(function() a:SetActorScale3D({ X = sc, Y = sc, Z = sc }) end)
        -- (the woman: her other body parts as pieces that follow the main body's pose, her
        -- animation, and a dance)
        local parts = { sk }
        if pick == "Woman (random)" and valid(state.holoWoman) then
            wlog("Drone hologram woman: body made")
            local src = state.holoWoman
            local sk0 = src.Mesh
            local own = {}
            -- (cut down after crashes: her body alone unless CFG.HOLO_WOMAN_PARTS)
            if CFG.HOLO_WOMAN_PARTS == true then
                pcall(function() own = OK.arrayToList(src:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.SkeletalMeshComponent"))) or {} end)
            end
            for _, c in ipairs(own) do
                if valid(c) and OK.keyOf(c) ~= OK.keyOf(sk0) then
                    local m2 = nil
                    pcall(function() m2 = c.SkeletalMesh end)
                    if valid(m2) then
                        local ok2, a2 = pcall(function() return OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.SkeletalMeshActor"), at, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
                        if ok2 and valid(a2) then
                            local sk2 = a2.SkeletalMeshComponent
                            pcall(function() sk2:SetMobility(2) end)
                            pcall(function() sk2:SetSkeletalMesh(m2, true) end)
                            pcall(function() sk2:SetCollisionEnabled(0) end)
                            pcall(function() a2:K2_AttachToActor(a, FName("None"), 2, 2, 2, false) end)
                            if not pcall(function() sk2:SetMasterPoseComponent(sk, false) end) then pcall(function() sk2:SetLeaderPoseComponent(sk, false) end) end
                            parts[#parts + 1] = sk2
                        end
                    end
                end
            end
            -- (her animation class isn't copied any more: a person's animation on a plain model
            -- may be what crashed)
            local okC = false
            if CFG.HOLO_WOMAN_ANIMCLASS == true then okC = pcall(function() sk:SetAnimationMode(1); sk:K2_SetAnimInstanceClass(sk0:GetAnimInstance():GetClass()) end) end
            wlog("Drone hologram woman: %d piece(s), dance next", #parts)
            local dance = state.holoDance
            if not valid(dance) then
                pcall(function()
                    local f = io.open("ue4ss/Mods/OverkillCoop/holo_dance.txt", "r")
                    if f then local pth = (f:read("*l") or ""); f:close(); if pth ~= "" then dance = StaticFindObject(pth) end end
                end)
            end
            local danced = "no dance known yet (use Free Love on someone once)"
            -- (only a dance made for her body: one from another body crashed the game)
            if valid(dance) and not animFits(state.holoWoman, dance) then dance = nil; danced = "the learned dance doesn't fit her body" end
            if valid(dance) then
                local okM = pcall(function() sk:PlayAnimation(dance, true) end)
                danced = okM and ("dancing " .. (OK.shortName(dance) or "")) or "the dance wouldn't play"
            end
            wlog("Drone hologram: %s, %d piece(s), animation %s, %s", OK.shortName(state.holoWoman:GetClass()) or "?", #parts, okC and "on" or "not set", danced)
        end
        local holo = StaticFindObject(HOLO_MAT)
        if not valid(holo) then pcall(function() holo = LoadAsset(HOLO_MAT) end) end
        -- (Pox's hologram model already wears its own hologram look)
        if ownLook then holo = nil end
        -- (the woman wears the dancing cow's own hologram look, when it's been seen)
        if pick == "Woman (random)" and holoCow and holoCow.mats and holoCow.mats[1] and CFG.HOLO_WOMAN_COW_LOOK == true then
            local cm = StaticFindObject(holoCow.mats[1])
            if valid(cm) then holo = cm end
        end
        -- (the woman, "clothes real": her clothes keep their own look, the rest of her is
        -- hologram; which slots are skin / hair / eyes goes by the material's name)
        local SKINLIKE = { "skin", "body", "head", "face", "hair", "eye", "teeth", "mouth", "arm", "leg", "hand", "lash", "brow" }
        local keepClothes = pick == "Woman (random)" and state.holoWomanLook == "Clothes real, the rest hologram"
        local slotsLog = {}
        if valid(holo) then
          for _, sk in ipairs(parts) do
            local nmat = 1
            pcall(function() nmat = sk:GetNumMaterials() end)
            for k = 0, math.max(0, (nmat or 1) - 1) do
                local mname = ""
                pcall(function() mname = (OK.shortName(sk:GetMaterial(k)) or ""):lower() end)
                local skin = false
                for _, w in ipairs(SKINLIKE) do if mname:find(w, 1, true) then skin = true break end end
                if pick == "Woman (random)" then slotsLog[#slotsLog + 1] = mname .. (keepClothes and (skin and "=holo" or "=real") or "") end
                if not keepClothes or skin then
                pcall(function()
                    pcall(function() sk:SetMaterial(k, holo) end)
                    local mid = nil
                    if not pcall(function() mid = sk:CreateDynamicMaterialInstance(k, holo, FName("None")) end) or not valid(mid) then
                        mid = sk:CreateDynamicMaterialInstance(k, holo)
                    end
                    -- (brighter and less see-through than before: it was hard to make out)
                    local tintC = CFG.DRONE_HOLO_TINT or { R = 0.35, G = 0.55, B = 1.0, A = 1 }
                    pcall(function() mid:SetVectorParameterValue(FName("Holo_TintColor"), tintC) end)
                    for _, vn in ipairs(state.holoParamNames and state.holoParamNames().vec or {}) do pcall(function() mid:SetVectorParameterValue(FName(vn), tintC) end) end
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_Opacity"), CFG.DRONE_HOLO_OPACITY or 0.9) end)
                    pcall(function() mid:SetScalarParameterValue(FName("HoloLine_GapOpacity"), CFG.DRONE_HOLO_OPACITY or 0.9) end)
                    pcall(function() mid:SetScalarParameterValue(FName("Hologram_Emissive"), CFG.DRONE_HOLO_GLOW or 22) end)
                end)
                end
            end
          end
        end
        if #slotsLog > 0 then wlog("Drone hologram woman's materials: %s", table.concat(slotsLog, ", ")) end
        -- the dancing cow: its materials and its dance
        if pick == "Cow" and holoCow and ownLook then
            for k, mp in ipairs(holoCow.mats) do
                local m = StaticFindObject(mp)
                if valid(m) then pcall(function() sk:SetMaterial(k - 1, m) end) end
            end
            local danced = "no dance known"
            local ac = holoCow.animClass and StaticFindObject(holoCow.animClass)
            local an = holoCow.anim and StaticFindObject(holoCow.anim)
            local mt = holoCow.montage and StaticFindObject(holoCow.montage)
            if valid(an) then
                pcall(function() sk:PlayAnimation(an, true) end); danced = "its dance played"
            elseif valid(ac) then
                pcall(function() sk:SetAnimationMode(1) end)
                pcall(function() sk:K2_SetAnimInstanceClass(ac) end); danced = "its animation set"
                if valid(mt) then pcall(function() sk:GetAnimInstance():Montage_Play(mt, 1, 0, 0, true) end); danced = danced .. ", dance montage on" end
            end
            wlog("Drone hologram: the dancing cow (%s)", danced)
        end
        -- Pox's models: his own animation (antennae bent to the drone), when it's been seen
        if pick == "Pox" or pick == "Pox hologram" then
            local cls = poxAnim and StaticFindObject(poxAnim) or nil
            if valid(cls) then
                pcall(function() sk:SetAnimationMode(1) end)
                -- (this engine's call is K2_SetAnimInstanceClass)
                local okC = pcall(function() sk:K2_SetAnimInstanceClass(cls) end)
                if not okC then okC = pcall(function() sk:SetAnimInstanceClass(cls) end) end
                wlog("Drone hologram: Pox's animation %s", okC and "on" or "couldn't be set")
            elseif not state.poxAnimMissLogged then
                state.poxAnimMissLogged = true
                wlog("Drone hologram: Pox's animation isn't known yet (visit the mothership once, then start from the main menu)")
            end
        end
        -- everyone on the drone dances when their body has a dance: the dance learned from Free
        -- Love if it fits their skeleton, else any dance animation loaded for that skeleton
        if pick ~= "Cow" and pick ~= "Woman (random)" and CFG.DRONE_HOLO_DANCE ~= false then pcall(function()
            local skel = nil
            pcall(function() skel = mesh.Skeleton end)
            if not valid(skel) then return end
            local sk0 = OK.keyOf(skel)
            local found, how = nil, nil
            local learned = state.holoDance
            if valid(learned) then
                local okS, s2 = pcall(function() return learned:GetSkeleton() end)
                if not (okS and valid(s2)) then okS, s2 = pcall(function() return learned.Skeleton end) end
                if okS and valid(s2) and OK.keyOf(s2) == sk0 then found, how = learned, "montage" end
            end
            if not found then
                for _, an in ipairs(FindAllOf("AnimSequence") or {}) do
                    local nm = (OK.shortName(an) or ""):lower()
                    if nm:find("dance") or nm:find("dancing") or nm:find("disco") or nm:find("celebrat") or nm:find("hypno") then
                        local okS, s2 = pcall(function() return an.Skeleton end)
                        if okS and valid(s2) and OK.keyOf(s2) == sk0 then found, how = an, "sequence" break end
                    end
                end
            end
            if found and how == "sequence" then
                pcall(function() sk:PlayAnimation(found, true) end)
            elseif found then
                pcall(function() sk:GetAnimInstance():Montage_Play(found, 1, 0, 0, true) end)
            end
            wlog("Drone hologram %s: %s", pick, found and ("dancing " .. (OK.shortName(found) or "")) or "no dance for this body")
        end) end
        pcall(function() a:K2_AttachToActor(drone, FName("None"), 1, 1, 0, false) end)
        pcall(function() a:K2_SetActorRelativeLocation({ X = 0, Y = 0, Z = CFG.DRONE_HOLO_HEIGHT or 45 }, false, {}, true) end)
        -- (the dancing cow: centred over the drone, standing right on it; its model's middle
        -- isn't where its origin is)
        if pick == "Cow" and holoCow then pcall(function()
            local o, e, r = {}, {}, {}
            StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetComponentBounds(sk, o, e, r)
            local dl = drone:K2_GetActorLocation()
            if o.X and e.Z then
                local lift = CFG.HOLO_COW_LIFT or 35   -- (sat too low into the drone at half size)
                a:K2_AddActorWorldOffset({ X = dl.X - o.X, Y = dl.Y - o.Y, Z = (dl.Z + lift) - (o.Z - e.Z) }, false, {}, true)
            end
        end) end
        return a
    end
    state.trainerExtras = state.trainerExtras or {}
    state.trainerExtras[#state.trainerExtras + 1] = { key = "x_dronegun", page = 10,
        label = "Sentry drone shoots",
        options = function()
            local o = { "Blue zap bolts" }
            local names = {}
            for n, g in pairs(state.npcGuns or {}) do if g.proj then names[#names + 1] = n end end
            table.sort(names)
            for _, n in ipairs(names) do o[#o + 1] = state.gunNice and state.gunNice(n) or n end
            return o
        end,
        get = function() return state.droneGunPick and (state.gunNice and state.gunNice(state.droneGunPick) or state.droneGunPick) or "Blue zap bolts" end,
        set = function(v)
            state.droneGunPick = nil
            for n in pairs(state.npcGuns or {}) do if (state.gunNice and state.gunNice(n) or n) == v then state.droneGunPick = n end end
            wlog("Trainer: drone shoots %s", state.droneGunPick or "blue zap bolts")
        end }
    state.trainerExtras[#state.trainerExtras + 1] = { key = "x_droneholo", page = 10,
        label = "Sentry drone hologram", options = { "Off", "Pox hologram", "Pox", "Cow", "Woman (random)", "Chicken", "Crypto", "Psi mutant" },
        get = function() return state.droneHoloPick or "Off" end,
        set = function(v) state.droneHoloPick = v; wlog("Trainer: drone hologram %s", v) end }
    state.holoWomanLook = state.holoWomanLook or "All hologram"
    -- TEST: the mind chain dialled in live (Test page); each cast uses what's set
    local function testRow(key, label, opts, getf, setf)
        state.trainerExtras[#state.trainerExtras + 1] = { key = key, page = 15, label = label, options = opts, get = getf,
            set = function(v) setf(v); wlog("Trainer: %s = %s", label, v) end }
    end
    local function numRow(key, label, cfgKey, opts, default)
        testRow(key, label, opts, function()
            local cur = CFG[cfgKey] or default
            for _, o in ipairs(opts) do if math.abs((tonumber(o:match("^[%d%.]+")) or -1) - cur) < 1e-6 then return o end end
            return opts[1]
        end, function(v) CFG[cfgKey] = tonumber(v:match("^[%d%.]+")) end)
    end
    numRow("t_chainthin", "TEST Mind chain: thickness", "MIND_CHAIN_THIN", { "0.1", "0.2", "0.3", "0.4", "0.6", "0.8", "1.0 (game's own)" }, 0.4)
    numRow("t_chainbend", "TEST Mind chain: bend", "MIND_CHAIN_BEND", { "0 (straight)", "0.05", "0.15", "0.3", "0.5", "1.0 (game's own)" }, 0.15)
    numRow("t_chainspeed", "TEST Mind chain: wave speed", "MIND_CHAIN_SPEED", { "0.1", "0.2", "0.35", "0.5", "0.75", "1.0 (game's own)" }, 0.35)
    numRow("t_chainsecs", "TEST Mind chain: how long it stays", "MIND_LINK_SECONDS", { "1.5 s", "3 s", "5 s", "10 s" }, 1.5)
    -- (the rings: thickness, bend and wave speed above work on them too; these are theirs alone)
    numRow("t_ringcount", "TEST Mind rings: how many along the line", "MIND_RING_COUNT", { "3", "4", "6", "8", "12" }, 6)
    numRow("t_ringsmall", "TEST Mind rings: size at his head", "MIND_RING_SMALL", { "0.05", "0.08", "0.12", "0.2", "0.3" }, 0.12)
    numRow("t_ringbig", "TEST Mind rings: size at their end", "MIND_RING_BIG", { "0.2", "0.3", "0.45", "0.7", "1.0" }, 0.45)
    numRow("t_ringlife", "TEST Mind rings: how long each lasts", "MIND_RING_LIFE", { "0.25 s", "0.45 s", "0.7 s", "1.0 s" }, 0.45)
    numRow("t_ringgrow", "TEST Mind rings: how much each grows", "MIND_RING_GROW", { "0 (none)", "1", "2", "4" }, 2)
    testRow("t_chainend", "TEST Mind chain: lands on their", { "Head", "Neck", "Chest", "Pelvis" },
        function() return ({ head = "Head", neck_01 = "Neck", spine_03 = "Chest", pelvis = "Pelvis" })[CFG.MIND_CHAIN_END or "head"] or "Head" end,
        function(v) CFG.MIND_CHAIN_END = ({ Head = "head", Neck = "neck_01", Chest = "spine_03", Pelvis = "pelvis" })[v] or "head" end)
    testRow("t_chainlay", "TEST Mind chain: laid out by", { "The mod (hand to target)", "The game itself" },
        function() return CFG.MIND_CHAIN_STRETCH == false and "The game itself" or "The mod (hand to target)" end,
        function(v) CFG.MIND_CHAIN_STRETCH = (v ~= "The game itself") end)
    testRow("t_chainkind", "TEST Mind chain: which chain", { "Brain Extract", "Transmogrify", "Cortex Scan", "Plain line (the mod's)" },
        function()
            local c = CFG.MIND_CHAIN_CLASS or ""
            if CFG.MIND_REAL_CHAIN == false then return "Plain line (the mod's)" end
            if c:find("Transmog", 1, true) then return "Transmogrify" elseif c:find("CortexScan", 1, true) then return "Cortex Scan" end
            return "Brain Extract"
        end,
        function(v)
            CFG.MIND_REAL_CHAIN = v ~= "Plain line (the mod's)"
            local P = { ["Brain Extract"] = "BrainExtract", ["Transmogrify"] = "Transmog", ["Cortex Scan"] = "CortexScan" }
            local k = P[v]
            if k then CFG.MIND_CHAIN_CLASS = "/Game/Blueprints/Weapon/PSI/BP_" .. k .. "_Link.BP_" .. k .. "_Link_C" end
        end)
    if state.bankAdd then
        state.bankAdd("/Game/Blueprints/Weapon/PSI/BP_Transmog_Link.BP_Transmog_Link_C")
        state.bankAdd("/Game/Blueprints/Weapon/PSI/BP_CortexScan_Link.BP_CortexScan_Link_C")
    end
    state.holoWomanLook = "All hologram"
    ;(function(e) end)({ key = "x_holowoman", page = 10,
        label = "Drone hologram woman's look", options = { "All hologram", "Clothes real, the rest hologram" },
        get = function() return state.holoWomanLook end,
        set = function(v)
            state.holoWomanLook = v
            -- (made again with the new look)
            if state.droneHoloPick == "Woman (random)" then state.droneHoloPick = "Off"; OK.later(0.6, "holoRemake", function() state.droneHoloPick = "Woman (random)" end) end
            wlog("Trainer: drone hologram woman: %s", v)
        end })
    OK.addTickJob("droneHolo", 0.25, function()
        for i, pc in ipairs(controllers()) do
            local p = P[i]
            local s = p.sentry
            -- (a new pick on the trainer: the old one goes and the new one is made)
            if s and s.holoPick ~= state.droneHoloPick then
                -- (its extra pieces too: the woman's hair and head ride along as their own actors)
                if s.holo and valid(s.holo) then pcall(function()
                    local arr = {}
                    s.holo:GetAttachedActors(arr)
                    for _, x in ipairs(arr) do local xa = (type(x) == "userdata" and x.get) and x:get() or x; if valid(xa) then destroy(xa) end end
                end) end
                if s.holo and valid(s.holo) then destroy(s.holo) end
                s.holo, s.holoTried, s.holoPick = nil, false, state.droneHoloPick
            end
            if s and valid(s.drone) and (CFG.DRONE_HOLO == true or state.droneHoloPick ~= "Off") then
                if not (s.holo and valid(s.holo)) and not s.holoTried then
                    s.holoTried = true
                    s.holo = makeHolo(getPawn(pc), s.drone)
                    wlog("P%d drone hologram %s", i, s.holo and "on" or "couldn't be made")
                end
                -- (the cow re-centred over the drone as it goes: centred once, it swung off to
                -- the side when the drone turned and as it danced)
                if state.droneHoloPick == "Cow" and s.holo and valid(s.holo) and CFG.HOLO_COW_RECENTRE ~= false then pcall(function()
                    local sk = s.holo.SkeletalMeshComponent
                    if not valid(sk) then return end
                    local o, e, r = {}, {}, {}
                    StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetComponentBounds(sk, o, e, r)
                    local dl = s.drone:K2_GetActorLocation()
                    if type(o.X) == "number" and type(dl.X) == "number" then
                        local dx, dy = dl.X - o.X, dl.Y - o.Y
                        if dx * dx + dy * dy > 4 then
                            s.holo:K2_AddActorWorldOffset({ X = dx * 0.6, Y = dy * 0.6, Z = 0 }, false, {}, true)
                        end
                    end
                end) end
                -- (Pox's models come with his own drone: the sentry's own is hidden under them,
                -- it was a drone on a drone)
                local ownDrone = (state.droneHoloPick == "Pox" or state.droneHoloPick == "Pox hologram") and s.holo and valid(s.holo)
                -- (the whole sentry hidden, kept so: hiding its parts one by one didn't hold)
                if CFG.DRONE_HIDE_UNDER_POX ~= false and (ownDrone or s.droneHidden) then
                    pcall(function() if s.drone.bHidden ~= (ownDrone and true or false) then s.drone:SetActorHiddenInGame(ownDrone and true or false) end end)
                end
                if s.droneHidden ~= (ownDrone and true or false) and CFG.DRONE_HIDE_UNDER_POX ~= false then
                    s.droneHidden = ownDrone and true or false
                    pcall(function()
                        local cls = StaticFindObject("/Script/Engine.PrimitiveComponent")
                        for _, c in ipairs(s.drone:K2_GetComponentsByClass(cls) or {}) do
                            local cc = c
                            if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end
                            if valid(cc) and not OK.nameOf(cc):find("Particle", 1, true) then pcall(function() cc:SetVisibility(not s.droneHidden, false) end) end
                        end
                    end)
                end
            end
            -- gone with the drone
            if p.holoLeft and valid(p.holoLeft) and not (s and s.holo == p.holoLeft) then destroy(p.holoLeft); p.holoLeft = nil end
            if s and s.holo then p.holoLeft = s.holo end
        end
    end)

    ------------------------------------------------------------------------------------------
    -- The game's own mind-link look (the one Holobob and Distract draw between Crypto and
    -- the person) and Crypto's mental-ability hand pose, on everyone a power touches: every
    -- power marks the people it hits, so the first few marked right after a cast get it.
    ------------------------------------------------------------------------------------------
    -- (from the enum dump: 58 / 59 are HypnotizeForgetLinkSource / Target, the chain Forget
    -- draws; this used 56 / 57, which are Distract's link target and Forget itself)
    local FX_LINK_SOURCE, FX_LINK_TARGET = CFG.MIND_LINK_SOURCE_ID or 58, CFG.MIND_LINK_TARGET_ID or 59
    local CHAIN_SRC = "/Game/VFX/PFX/Gameplay/MentalAbilities/Hypno/Forget/Channeling/PFX_Chaneling_Crypto_Forget.PFX_Chaneling_Crypto_Forget"
    local CHAIN_DST = "/Game/VFX/PFX/Gameplay/MentalAbilities/Hypno/Forget/Channeling/PFX_Chaneling_Target_Forget.PFX_Chaneling_Target_Forget"
    if state.bankAdd then state.bankAdd(CHAIN_SRC); state.bankAdd(CHAIN_DST) end
    local POSTURE_HYPNO = 4
    local poses = {}                                  -- pawn key -> { pawn, untilT, target }
    local effCls = nil
    local function effectComp(a)
        local c = subObj(a, "m_pEffectComponent")
        if not c then c = subObj(a, "m_pEffectsComponent") end
        if not c then
            -- (abilities and other actors: whichever effect part they carry)
            pcall(function()
                effCls = effCls or StaticFindObject("/Script/BFGCore.BFGActorComponent_Effect")
                local list = a:K2_GetComponentsByClass(effCls) or {}
                local x = list[1]
                if x and not valid(x) then x = x:get() end
                if valid(x) then c = x end
            end)
        end
        return c
    end
    -- what names the game itself puts on Crypto's effect blackboard (use the game's own Forget
    -- or Holobob once and the log lists them: that's what the chain needs to be told)
    local bbLast = nil
    OK.addTickJob("effectBlackboardProbe", 1.0, function()
        if CFG.BB_PROBE ~= true then return end   -- (replaced by effectChainProbe)
        local pawn = getPawn(OK.player1Controller())
        local comp = valid(pawn) and effectComp(pawn)
        if not comp then return end
        local parts = {}
        pcall(function()
            local bb = comp.m_pBlackboard
            if not (bb and valid(bb)) then return end
            for _, f in ipairs({ "m_aActorValues", "m_aVectorValues", "m_aObjectValues", "m_aActorComponentValues", "m_aFloatValues", "m_aColorValues" }) do
                local names = {}
                pcall(function()
                    bb[f]:ForEach(function(k, v)
                        local okK, nm = pcall(function() return k:get():ToString() end)
                        if okK and nm then names[#names + 1] = nm end
                    end)
                end)
                if #names > 0 then table.sort(names); parts[#parts + 1] = f:gsub("^m_a", ""):gsub("Values$", "") .. ": " .. table.concat(names, ", ") end
            end
        end)
        local line = table.concat(parts, " | ")
        if line ~= "" and line ~= bbLast then
            bbLast = line
            wlog("Effect blackboard (Crypto): %s", line)
        end
    end)
    -- the chain's own parts: each running effect on Crypto and the people near him (its id,
    -- the actor it made, its particle effects and its own blackboard's names), written down
    -- once per kind. Use the game's own Forget / Distract / Holobob and the log shows what the
    -- chain is made of, on both ends.
    local seenFx = {}
    local function bbNames(bb)
        local parts = {}
        if not (bb and valid(bb)) then return "" end
        for _, f in ipairs({ "m_aActorValues", "m_aVectorValues", "m_aObjectValues", "m_aActorComponentValues", "m_aFloatValues", "m_aColorValues", "m_aNameValues", "m_aIntValues", "m_aBoolValues" }) do
            local names = {}
            pcall(function()
                bb[f]:ForEach(function(k, v)
                    local okK, nm = pcall(function() return k:get():ToString() end)
                    if okK and nm then names[#names + 1] = nm end
                end)
            end)
            if #names > 0 then table.sort(names); parts[#parts + 1] = f:gsub("^m_a", ""):gsub("Values$", "") .. ": " .. table.concat(names, ", ") end
        end
        return table.concat(parts, " | ")
    end
    local function probeActor(a, who)
        local comp = effectComp(a)
        if not comp then return end
        for _, arrName in ipairs({ "m_apPersistentContainers", "m_apNonPersistentContainers" }) do
            pcall(function()
                comp[arrName]:ForEach(function(_, e)
                    local okC, c = pcall(function() return e:get() end)
                    if not (okC and valid(c)) then return end
                    local id = "?"
                    pcall(function() id = tostring(c.m_eIdentifier) end)
                    local bits = {}
                    pcall(function() local sa = c.m_pSpawnedActor; if valid(sa) then bits[#bits + 1] = "actor " .. OK.shortName(sa:GetClass()) end end)
                    for _, pf in ipairs({ "m_pParticleComponent", "m_pSustainParticleComponent", "m_pReleaseParticleComponent" }) do
                        pcall(function() local pc0 = c[pf]; if valid(pc0) and valid(pc0.Template) then bits[#bits + 1] = pf:gsub("^m_p", ""):gsub("Component$", "") .. " " .. OK.shortName(pc0.Template) end end)
                    end
                    pcall(function() local at = c.m_pAttachToComponent; if valid(at) then bits[#bits + 1] = "on " .. OK.shortName(at) end end)
                    local bb = ""
                    pcall(function() bb = bbNames(c.m_pBlackboard) end)
                    local sig = who .. "|" .. id .. "|" .. table.concat(bits, ",") .. "|" .. bb
                    if not seenFx[sig] then
                        seenFx[sig] = true
                        wlog("Effect on %s: id %s %s%s", who, id, table.concat(bits, "; "), bb ~= "" and (" | blackboard " .. bb) or "")
                    end
                end)
            end)
        end
    end
    -- the Disintegrator check: what the game itself calls on a person when the real gun hits
    -- them (set on fire, fire damage, the gun's damage-over-time), each written down with the
    -- time, and the effects running on them right then
    local disHooked = false
    OK.addTickJob("disintegratorProbe", 2.0, function()
        if disHooked or CFG.DIS_PROBE == false then return end
        disHooked = true
        local count = {}
        for _, fn in ipairs({
            "/Script/BFGCore.BFGNPCCharacterGameplay:OnSetOnFire",
            "/Script/BFGCore.BFGNPCCharacterGameplay:OnTakesFireDamage",
            "/Script/BFGCore.BFGNPCCharacterGameplay:OnFireExinguished",
            "/Script/BFGCore.BFGWeapon_DisintegratorRay:OnDotApplied",
        }) do
            local okH, err = pcall(RegisterHook, fn, function(ctx, a1, a2)
                local short = fn:match(":(.+)$")
                count[short] = (count[short] or 0) + 1
                if count[short] > 12 then return end   -- (enough to see the pattern)
                local who = "?"
                pcall(function() who = OK.shortName(ctx:get():GetClass()) end)
                local extra = ""
                pcall(function() if a1 then local t = a1:get(); if valid(t) then extra = " target " .. OK.shortName(t:GetClass()) end end end)
                pcall(function() if a2 then extra = extra .. " stacks " .. tostring(a2:get()) end end)
                wlog("Disintegrator check: %s on %s%s", short, who, extra)
                pcall(function()
                    local self0 = ctx:get()
                    if self0 and self0.Mesh then probeActor(self0, "burning " .. who) end
                end)
            end)
            wlog("Disintegrator check: watching %s %s", fn:match(":(.+)$"), okH and "" or ("(couldn't: " .. tostring(err) .. ")"))
        end
    end)
    OK.addTickJob("effectChainProbe", 1.0, function()
        if CFG.EFFECT_PROBE ~= true then return end   -- (research only: off by default)
        if CFG.CHAIN_PROBE == false then return end
        local pawn = getPawn(OK.player1Controller())
        if not valid(pawn) then return end
        probeActor(pawn, "Crypto")
        -- the chain's start end: the game's own mental abilities are actors with their own effects
        pcall(function()
            local mental = subObj(pawn, "m_pMentalAbilityComponent")
            if mental and state.p2Abilities then
                for _, ab in ipairs(state.p2Abilities(mental)) do
                    if valid(ab) then probeActor(ab, "ability " .. OK.shortName(ab:GetClass()):gsub("^BP_MentalAbility_", ""):gsub("_C$", "")) end
                end
            end
        end)
        local me = locOf(pawn)
        if not me then return end
        local near = {}
        for _, n in ipairs(npcList()) do
            local l = valid(n) and locOf(n)
            if l then
                local d = dist(l, me)
                if d < 2500 then near[#near + 1] = { n = n, d = d } end
            end
        end
        table.sort(near, function(a, b) return a.d < b.d end)
        for k = 1, math.min(4, #near) do probeActor(near[k].n, OK.shortName(near[k].n:GetClass()):gsub("^BP_Character_", "")) end
    end)
    -- THE LINK ITSELF: the game's link is a long thin beam model with the hypno link
    -- material on it (MI_HypnoFollow_Link / Forget / Distract), stretched from Crypto's hand to
    -- the person's head every frame; tinted to the power's colour where the material lets it
    local LINK_MESH = "/Game/VFX/Meshes/Beams/SM_Beam_100cm_1cm_640x6.SM_Beam_100cm_1cm_640x6"
    local LINK_MAT = "/Game/VFX/Materials/Meshes/Instances/MI_HypnoFollow_Link.MI_HypnoFollow_Link"
    if state.bankAdd then
        state.bankAdd(LINK_MESH); state.bankAdd(LINK_MAT)
        state.bankAdd("/Game/VFX/Materials/Meshes/Instances/MI_HypnoForget_Link.MI_HypnoForget_Link")
        state.bankAdd("/Game/VFX/Materials/Meshes/M_Hypnotize_Link.M_Hypnotize_Link")
    end
    local linkParams, linkAxis = nil, nil
    -- The chain as a plain straight beam: a thin glowing cylinder (the hologram look the
    -- spheres use) stretched from Crypto's hand to the person's head every frame. The game's
    -- own link material bends itself out to a point of its own and never landed right (a red
    -- ring, a curl at his feet, a line along the ground), and it was far too bright.
    local function handPoint(pawn)
        local p0 = nil
        -- (his LEFT hand: the one the game's own mind powers lift)
        for _, sn in ipairs({ CFG.MIND_CHAIN_HAND or "l_hand_item_01_01SHJntSocket", "l_hand_item_01_01SHJnt", "hand_l", "LeftHand" }) do
            if not p0 then pcall(function()
                if pawn.Mesh:DoesSocketExist(FName(sn)) then p0 = pawn.Mesh:GetSocketLocation(FName(sn)) end
            end) end
        end
        if not (p0 and (p0.X ~= 0 or p0.Y ~= 0)) then
            local l = locOf(pawn)
            p0 = l and { X = l.X, Y = l.Y, Z = l.Z + 40 } or nil
        end
        return p0
    end
    local function headPoint(n)
        local p1 = nil
        local sock = CFG.MIND_CHAIN_END or "head"
        pcall(function() if sock ~= "head" and n.Mesh:DoesSocketExist(FName(sock)) then p1 = n.Mesh:GetSocketLocation(FName(sock)) end end)
        if not p1 then pcall(function() p1 = n.Mesh:GetSocketLocation(FName("head")) end) end
        if not (p1 and (p1.X ~= 0 or p1.Y ~= 0)) then
            local l = locOf(n)
            p1 = l and { X = l.X, Y = l.Y, Z = l.Z + 60 } or nil
        end
        return p1
    end
    local function beamLink(pawn, n, col, secs)
        local cyl = StaticFindObject(CYLINDER)
        local at = locOf(pawn)
        if not (valid(cyl) and at) then return false end
        local a = spawnSphere(at, 0.05, { R = col.R, G = col.G, B = col.B, A = 1, op = CFG.MIND_CHAIN_OPACITY or 0.6,
            glow = CFG.MIND_CHAIN_GLOW or 3, lines = 0.25 }, true)
        if not valid(a) then return false end
        pcall(function() a.StaticMeshComponent:SetStaticMesh(cyl) end)
        pcall(function() a.StaticMeshComponent:SetCastShadow(false) end)
        local thick = (CFG.MIND_CHAIN_WIDTH or 3) / 100
        local t0 = os.clock()
        addJob("mindLinkMesh", function()
            if not (valid(a) and valid(pawn) and valid(n)) then return false end
            local p0, p1 = handPoint(pawn), headPoint(n)
            if not (p0 and p1) then return false end
            local dx, dy, dz = p1.X - p0.X, p1.Y - p0.Y, p1.Z - p0.Z
            local d = math.sqrt(dx * dx + dy * dy + dz * dz)
            if d < 1 then return os.clock() - t0 < secs end
            local yaw = math.deg(math.atan(dy, dx))
            local pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy)))
            -- (the cylinder stands along Z, 1 m tall, centred: tipped over to point at them,
            -- placed half way)
            local mid3 = { X = (p0.X + p1.X) / 2, Y = (p0.Y + p1.Y) / 2, Z = (p0.Z + p1.Z) / 2 }
            pcall(function()
                a:K2_SetActorLocationAndRotation(mid3, { Pitch = pitch - 90, Yaw = yaw, Roll = 0 }, false, {}, true)
                a:SetActorScale3D({ X = thick, Y = thick, Z = d / 100 })
            end)
            return os.clock() - t0 < secs
        end, function() if valid(a) then pcall(function() a:K2_DestroyActor() end) end end)
        return true
    end
    -- (once: what the game's own mind-link actor, BP_PSI_Link, can be told: to drive the
    -- real chain next)
    local function probePsiLink()
        if state.psiLinkProbed then return end
        state.psiLinkProbed = true
        local cls = StaticFindObject("/Game/Blueprints/Weapon/PSI/BP_PSI_Link.BP_PSI_Link_C")
        if not valid(cls) then wlog("PSI link probe: BP_PSI_Link isn't loaded") return end
        local names = {}
        pcall(function()
            local c = cls
            for _ = 1, 4 do
                if not valid(c) then break end
                local cn = OK.shortName(c)
                pcall(function()
                    c:ForEachProperty(function(pr)
                        local okN, nm = pcall(function() return pr:GetFName():ToString() end)
                        local okT, ty = pcall(function() return pr:GetClass():GetFName():ToString() end)
                        if okN then names[#names + 1] = cn .. "." .. nm .. (okT and (":" .. ty) or "") end
                    end)
                end)
                local okS, sup = pcall(function() return c:GetSuperStruct() end)
                c = okS and sup or nil
            end
        end)
        local fns = {}
        pcall(function()
            cls:ForEachFunction(function(f) pcall(function() fns[#fns + 1] = f:GetFName():ToString() end) end)
        end)
        wlog("PSI link probe: properties %s", table.concat(names, ", "))
        wlog("PSI link probe: functions %s", table.concat(fns, ", "))
    end
    -- The mind-link's lightning look (the game's link beam and its material) from Crypto's
    -- left hand to a point, kept up until stopFn says so: the Psychic Tether's rope
    state.linkToPoint = function(pawn, pointFn, col, stopFn)
        -- (his left hand up for as long as the line holds: a web from his hand)
        if CFG.TETHER_HAND ~= false and state.mindHandOn and valid(pawn) then
            pcall(state.mindHandOn, pawn)
            addJob("tetherHand", function()
                if not valid(pawn) or (stopFn and stopFn()) then return false end
                return true
            end, function() if state.mindHandOff then pcall(state.mindHandOff, pawn) end end)
        end
        -- (the straight glowing line the mind chains use, white: the game's link model curled
        -- and swung about over long distances)
        if CFG.TETHER_STRAIGHT ~= false then
            local cyl = StaticFindObject(CYLINDER)
            local at = locOf(pawn)
            if valid(cyl) and at then
                local a = spawnSphere(at, 0.05, { R = col.R, G = col.G, B = col.B, A = 1, op = CFG.TETHER_OPACITY or 0.75,
                    glow = CFG.TETHER_GLOW or 3, lines = 0.25 }, true)
                if valid(a) then
                    pcall(function() a.StaticMeshComponent:SetStaticMesh(cyl) end)
                    pcall(function() a.StaticMeshComponent:SetCastShadow(false) end)
                    local thick = (CFG.TETHER_WIDTH or 4) / 100
                    addJob("tetherLine", function()
                        if not (valid(a) and valid(pawn)) or (stopFn and stopFn()) then return false end
                        local p0, p1 = handPoint(pawn), pointFn()
                        if not (p0 and p1) then return false end
                        local dx, dy, dz = p1.X - p0.X, p1.Y - p0.Y, p1.Z - p0.Z
                        local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                        if d < 1 then return true end
                        local yaw = math.deg(math.atan(dy, dx))
                        local pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy)))
                        pcall(function()
                            a:K2_SetActorLocationAndRotation({ X = (p0.X + p1.X) / 2, Y = (p0.Y + p1.Y) / 2, Z = (p0.Z + p1.Z) / 2 },
                                { Pitch = pitch - 90, Yaw = yaw, Roll = 0 }, false, {}, true)
                            a:SetActorScale3D({ X = thick, Y = thick, Z = d / 100 })
                        end)
                        return true
                    end, function() if valid(a) then pcall(function() a:K2_DestroyActor() end) end end)
                    return a
                end
            end
        end
        local mesh, mat = StaticFindObject(LINK_MESH), StaticFindObject(CFG.MIND_LINK_MATERIAL or LINK_MAT)
        if not (valid(mesh) and valid(mat)) then return nil end
        local a = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), locOf(pawn), { Pitch = 0, Yaw = 0, Roll = 0 })
        if not valid(a) then return nil end
        local c = a.StaticMeshComponent
        pcall(function() c:SetMobility(2); c:SetStaticMesh(mesh); c:SetCollisionEnabled(0); a:SetActorEnableCollision(false) end)
        pcall(function() c:SetCastShadow(false) end)
        local mid = nil
        pcall(function() mid = c:CreateDynamicMaterialInstance(0, mat, FName("None")) end)
        if valid(mid) then
            for _, pn in ipairs({ "PSI_Link_color_ends", "PSI_Link_color_middle" }) do
                pcall(function() mid:SetVectorParameterValue(FName(pn), { R = col.R, G = col.G, B = col.B, A = 1 }) end)
            end
        end
        local thick = CFG.TETHER_LINK_THICK or 8
        addJob("tetherLink", function()
            if not (valid(a) and valid(pawn)) or (stopFn and stopFn()) then return false end
            local p0, p1 = handPoint(pawn), pointFn()
            if not (p0 and p1) then return false end
            local dx, dy, dz = p1.X - p0.X, p1.Y - p0.Y, p1.Z - p0.Z
            local d = math.sqrt(dx * dx + dy * dy + dz * dz)
            local rot = { Pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy))), Yaw = math.deg(math.atan(dy, dx)), Roll = 0 }
            if (CFG.TETHER_LINK_MODE or "stretch") == "stretch" then
                -- stretched hand to point, the material told the far end in the world
                pcall(function()
                    a:K2_SetActorLocationAndRotation({ X = (p0.X + p1.X) / 2, Y = (p0.Y + p1.Y) / 2, Z = (p0.Z + p1.Z) / 2 }, rot, false, {}, true)
                    a:SetActorScale3D({ X = d / 100, Y = thick, Z = thick })
                end)
                if valid(mid) then pcall(function() mid:SetVectorParameterValue(FName("Target_Position"), { R = p1.X, G = p1.Y, B = p1.Z, A = 1 }) end) end
            else
                -- at the hand, facing the point, the material reaching out to it (the game's way)
                pcall(function() a:K2_SetActorLocationAndRotation(p0, rot, false, {}, true) end)
                pcall(function() a:SetActorScale3D({ X = 1, Y = thick, Z = thick }) end)
                if valid(mid) then pcall(function() mid:SetVectorParameterValue(FName("Target_Position"), { R = d, G = 0, B = 0, A = 1 }) end) end
            end
            return true
        end, function() if valid(a) then pcall(function() a:K2_DestroyActor() end) end end)
        return a
    end
    local function linkMesh(pawn, n, col, secs)
        pcall(probePsiLink)
        if CFG.MIND_CHAIN_BEAM ~= false and beamLink(pawn, n, col, secs) then return end
        local mesh, mat = StaticFindObject(LINK_MESH), StaticFindObject(CFG.MIND_LINK_MATERIAL or LINK_MAT)
        if not (valid(mesh) and valid(mat)) then
            if not state.linkMeshMissLogged then state.linkMeshMissLogged = true; wlog("Mind link: the link model or its material isn't loaded") end
            return
        end
        local a = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), locOf(pawn), { Pitch = 0, Yaw = 0, Roll = 0 })
        if not valid(a) then return end
        local c = a.StaticMeshComponent
        pcall(function() c:SetMobility(2); c:SetStaticMesh(mesh); c:SetCollisionEnabled(0); a:SetActorEnableCollision(false) end)
        pcall(function() c:SetCastShadow(false) end)
        -- its colour: the material's own colour settings (names read once, from the material)
        if not linkParams then
            linkParams = {}
            pcall(function()
                for _, ex in ipairs(FindAllOf("MaterialExpressionVectorParameter") or {}) do
                    if valid(ex) and OK.nameOf(ex):find("M_Hypnotize_Link", 1, true) then
                        pcall(function() linkParams[#linkParams + 1] = ex.ParameterName:ToString() end)
                    end
                end
            end)
            wlog("Mind link: colour settings in its material: %s", #linkParams > 0 and table.concat(linkParams, ", ") or "none found")
        end
        local mid = nil
        pcall(function() mid = c:CreateDynamicMaterialInstance(0, mat, FName("None")) end)
        if not valid(mid) then pcall(function() c:SetMaterial(0, mat) end) end
        if valid(mid) and CFG.MIND_LINK_TINT ~= false then
            for _, pn in ipairs(linkParams) do
                local l = pn:lower()
                if #linkParams == 1 or l:find("col") or l:find("tint") or l:find("emis") then
                    pcall(function() mid:SetVectorParameterValue(FName(pn), { R = col.R, G = col.G, B = col.B, A = 1 }) end)
                end
            end
        end
        -- which way the model runs (its longest side), measured once
        if not linkAxis then
            linkAxis = "X"
            pcall(function()
                local o, e, r = {}, {}, {}
                StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetComponentBounds(c, o, e, r)
                if (e.Z or 0) > (e.X or 0) and (e.Z or 0) > (e.Y or 0) then linkAxis = "Z" elseif (e.Y or 0) > (e.X or 0) then linkAxis = "Y" end
                linkAxis = linkAxis .. string.format(" %.0f", 2 * math.max(e.X or 0, e.Y or 0, e.Z or 0))
            end)
            wlog("Mind link: the model runs along %s cm", linkAxis)
        end
        local ax, len0 = linkAxis:match("^(%a) (%d+)")
        len0 = math.max(1, tonumber(len0) or 100)
        local thick = CFG.MIND_LINK_THICK or 8
        local t0 = os.clock()
        addJob("mindLinkMesh", function()
            if not (valid(a) and valid(pawn) and valid(n)) then return false end
            local p0, p1 = nil, nil
            -- (Crypto's hand: his skeleton has no "hand_r"; the link started at his feet)
            for _, sn in ipairs({ CFG.MIND_CHAIN_HAND or "r_hand_item_01_01SHJntSocket", "r_hand_item_01_01SHJnt", "hand_r", "RightHand" }) do
                if not p0 then pcall(function()
                    if pawn.Mesh:DoesSocketExist(FName(sn)) then p0 = pawn.Mesh:GetSocketLocation(FName(sn)) end
                end) end
            end
            if not (p0 and (p0.X ~= 0 or p0.Y ~= 0)) then p0 = locOf(pawn) end
            pcall(function() p1 = n.Mesh:GetSocketLocation(FName("head")) end)
            if not (p1 and (p1.X ~= 0 or p1.Y ~= 0)) then p1 = locOf(n) end
            local dx, dy, dz = p1.X - p0.X, p1.Y - p0.Y, p1.Z - p0.Z
            local d = math.sqrt(dx * dx + dy * dy + dz * dz)
            local yaw = math.deg(math.atan(dy, dx))
            local pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy)))
            local rot = { Pitch = pitch, Yaw = yaw, Roll = 0 }
            local sc = { X = d / len0, Y = thick, Z = thick }
            if ax == "Z" then rot = { Pitch = pitch - 90, Yaw = yaw, Roll = 0 }; sc = { X = thick, Y = thick, Z = d / len0 }
            elseif ax == "Y" then rot = { Pitch = 0, Yaw = yaw - 90, Roll = -pitch }; sc = { X = thick, Y = d / len0, Z = thick } end
            -- (the model's middle at the middle of the line: it's centred on its origin)
            if CFG.MIND_LINK_STRETCH == true then
                local mid3 = { X = (p0.X + p1.X) / 2, Y = (p0.Y + p1.Y) / 2, Z = (p0.Z + p1.Z) / 2 }
                pcall(function()
                    a:K2_SetActorLocationAndRotation(mid3, rot, false, {}, true)
                    a:SetActorScale3D(sc)
                end)
            else
                -- at the hand, facing the person, its own size; the material reaches the rest
                -- of the way to Target_Position (as the game's own links)
                pcall(function() a:K2_SetActorLocationAndRotation(p0, rot, false, {}, true) end)
                -- (the far end, in the link's own space: told in world space it curled up short
                -- by his feet)
                local tp = { R = p1.X, G = p1.Y, B = p1.Z, A = 1 }
                if CFG.MIND_LINK_TARGET_SPACE ~= "world" then tp = { R = d, G = 0, B = 0, A = 1 } end
                if valid(mid) then pcall(function() mid:SetVectorParameterValue(FName("Target_Position"), tp) end) end
            end
            return os.clock() - t0 < secs
        end, function() if valid(a) then pcall(function() a:K2_DestroyActor() end) end end)
    end
    -- CRYPTO'S LEFT HAND UP: his own mind-power pose (Brain Extract's, by default) played on
    -- his upper body for the length of the link, the way his real mind powers lift his hand.
    -- The upper-body slot is read from one of his own gun montages.
    local HAND_ANIMS = {
        "/Game/Animation/Characters/Crypto/Locomotion_psi/Extract/c_pose_psi_extract_F.c_pose_psi_extract_F",
        "/Game/Animation/Characters/Crypto/Locomotion_psi/CortexScan/c_psi_pose_cortex_scan.c_psi_pose_cortex_scan",
        "/Game/Animation/Characters/Crypto/Locomotion_psi/c_pose_psi_aim_PK.c_pose_psi_aim_PK",
    }
    if state.bankAdd then
        for _, a in ipairs(HAND_ANIMS) do state.bankAdd(a) end
        state.bankAdd("/Game/Animation/Characters/Crypto/Locomotion_gun/c_gun_zap_shoot_start_Montage.c_gun_zap_shoot_start_Montage")
        state.bankAdd("/Game/Blueprints/Weapon/PSI/BP_PSI_Link.BP_PSI_Link_C")
        state.bankAdd("/Game/Blueprints/Weapon/PSI/BP_BrainExtract_Link.BP_BrainExtract_Link_C")
    end
    local handSlot = nil
    local function handAnim(pawn, secs)
        if CFG.MIND_HAND_ANIM == false or not valid(pawn) then return false end
        if handSlot == nil then
            handSlot = CFG.MIND_HAND_SLOT or false
            if not handSlot then pcall(function()
                local m = StaticFindObject("/Game/Animation/Characters/Crypto/Locomotion_gun/c_gun_zap_shoot_start_Montage.c_gun_zap_shoot_start_Montage")
                local tr = m.SlotAnimTracks
                local first = nil
                pcall(function() first = tr[1] end)
                if not first then pcall(function() tr:ForEach(function(_, e) if not first then first = e:get() end end) end) end
                handSlot = first.SlotName:ToString()
            end) end
            if not handSlot or handSlot == "" or handSlot == "None" then handSlot = "UpperBody" end
        end
        local anim = nil
        for _, a in ipairs(CFG.MIND_HAND_ANIM_PATH and { CFG.MIND_HAND_ANIM_PATH } or HAND_ANIMS) do
            if not valid(anim) then anim = StaticFindObject(a) end
        end
        if not valid(anim) then
            if not state.handAnimMiss then state.handAnimMiss = true; wlog("Mind hand: his mind-power pose isn't loaded yet (it loads from the main menu)") end
            return false
        end
        local okP, mont = pcall(function()
            return pawn.Mesh:GetAnimInstance():PlaySlotAnimationAsDynamicMontage(anim, FName(handSlot), 0.15, 0.25, 1.0, 999, -1, 0)
        end)
        local ok = okP and valid(mont)
        if ok then
            local key = OK.keyOf(pawn)
            state.handMont = state.handMont or {}
            state.handMont[key] = { m = mont, untilT = os.clock() + secs }
            OK.later(secs, "mindHand" .. tostring(key), function()
                local e = state.handMont and state.handMont[key]
                if e and os.clock() >= e.untilT - 0.05 and valid(pawn) then
                    pcall(function() pawn.Mesh:GetAnimInstance():Montage_Stop(0.25, e.m) end)
                    state.handMont[key] = nil
                end
            end)
        end
        state.handAnimWorks = ok
        if not state.handAnimLogged then state.handAnimLogged = true; wlog("Mind hand: %s on slot %s: %s", OK.shortName(anim) or "?", handSlot, ok and "playing" or "wouldn't play") end
        return ok
    end
    OK.addTickJob("psiLinkRecorder", 0.5, function()
        state.psiLinkSeen = state.psiLinkSeen or {}
        for _, cn in ipairs({ "BP_PSI_Link_Base_C" }) do
            for _, a in ipairs(FindAllOf(cn) or {}) do
                local cls = valid(a) and OK.nameOf(a:GetClass()) or ""
                if cls ~= "" and not state.psiLinkSeen[cls] and not (state.ourChains and state.ourChains[OK.keyOf(a)]) then
                    state.psiLinkSeen[cls] = true
                    local mats = {}
                    pcall(function()
                        local m = a.Lightning_Beam
                        for k = 0, m:GetNumMaterials() - 1 do mats[#mats + 1] = OK.shortName(m:GetMaterial(k)) or "?" end
                    end)
                    local own = nil
                    pcall(function() own = a:GetAttachParentActor() end)
                    wlog("Mind chain recorder: the game's own power made %s (on %s), its materials: %s", OK.nameOf(a:GetClass()), valid(own) and OK.shortName(own:GetClass()) or "?", table.concat(mats, ", "))
                    return
                end
            end
        end
    end)
    state.mindHandOn = function(pawn) return handAnim(pawn, 600) end
    state.mindHandOff = function(pawn)
        local key = OK.keyOf(pawn)
        local e = state.handMont and state.handMont[key]
        if e then
            pcall(function() pawn.Mesh:GetAnimInstance():Montage_Stop(0.25, e.m) end)
            state.handMont[key] = nil
        end
    end
    -- (once: how many of Crypto's bones share a name with a person's: whether a person's arm
    -- moves could ever be copied onto him)
    OK.later(20, "cryptoBones", function() pcall(function()
        local pawn = getPawn(OK.player1Controller())
        local man = nil
        for _, m in ipairs(npcList()) do
            local cn = valid(m) and OK.nameOf(m:GetClass()) or ""
            if cn:find("Male", 1, true) and not cn:find("Female", 1, true) then man = m break end
        end
        if not (valid(pawn) and valid(man)) then wlog("Crypto's bones: no person near to compare with") return end
        local function bones(mesh)
            local out, list = {}, {}
            local nb = mesh:GetNumBones()
            for b = 0, nb - 1 do local nm = mesh:GetBoneName(b):ToString(); out[nm] = true; list[#list + 1] = nm end
            return out, list
        end
        local cset, clist = bones(pawn.Mesh)
        local hset, hlist = bones(man.Mesh)
        local same, armSame, arm = {}, {}, {}
        for _, nm in ipairs(clist) do if hset[nm] then same[#same + 1] = nm end end
        for _, nm in ipairs(hlist) do
            local l = nm:lower()
            if l:find("arm") or l:find("hand") or l:find("clavicle") or l:find("shoulder") or l:find("elbow") then
                arm[#arm + 1] = nm
                if cset[nm] then armSame[#armSame + 1] = nm end
            end
        end
        wlog("Crypto's bones: %d (a person %d), %d share a name; arm bones shared %d of %d: %s", #clist, #hlist, #same, #armSame, #arm, table.concat(armSame, ", "))
        wlog("Crypto's bone names: %s", table.concat(clist, ", "))
        wlog("A person's bone names: %s", table.concat(hlist, ", "))
    end) end)
    -- THE GAME'S OWN CHAIN: its mind-link actor (BP_PSI_Link, the lightning rope the real
    -- powers draw) made at his left hand and told its target, held for the link's length
    local function realChain(pawn, n, secs, col)
        if CFG.MIND_REAL_CHAIN == false then return false end
        local cls = StaticFindObject(CFG.MIND_CHAIN_CLASS or "/Game/Blueprints/Weapon/PSI/BP_BrainExtract_Link.BP_BrainExtract_Link_C")
        if not valid(cls) then cls = StaticFindObject("/Game/Blueprints/Weapon/PSI/BP_PSI_Link.BP_PSI_Link_C") end
        local at = handPoint(pawn)
        if not (valid(cls) and at) then
            if not state.realChainMiss then state.realChainMiss = true; wlog("Mind chain: the game's link isn't loaded yet") end
            return false
        end
        local okS, a = pcall(function() return OK.getWorld():SpawnActor(cls, at, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
        if not (okS and valid(a)) then return false end
        state.ourChains = state.ourChains or {}
        state.ourChains[OK.keyOf(a)] = true
        local sock = CFG.MIND_CHAIN_HAND or "l_hand_item_01_01SHJntSocket"
        pcall(function() a:K2_AttachToComponent(pawn.Mesh, FName(sock), 2, 2, 2, false) end)
        pcall(function() a.m_pTargetActor = n end)
        pcall(function() a.m_bIsBeamActive = true end)
        local head = headPoint(n)
        -- (its far end is read from an effect blackboard, the way the game's powers drive it:
        -- Crypto's own effect part's blackboard, told the target, handed to the chain)
        local bbOk = false
        pcall(function()
            local comp = effectComp(pawn)
            local bb = comp and comp:GetBlackboard()
            if bb then
                pcall(function() bb:SetActor(FName("BEAM_TARGET_ACTOR"), n, -1) end)
                if head then pcall(function() bb:SetVector(FName("PSY TARGET LOCATION"), head, -1) end) end
                pcall(function() bb:SetFloat(FName("MENTAL ABILITY LINK PROGRESS"), 1.0, -1) end)
                a:SetBlackboard(bb)
                bbOk = true
            end
        end)
        pcall(function() a:HandleObjectChanged(FName("BEAM_TARGET_ACTOR"), n) end)
        if head then pcall(function() a:HandleVectorChanged(FName("PSY TARGET LOCATION"), head) end) end
        local okT = pcall(function() a:TriggerEffect() end)
        local cst = {}   -- (the chain's own numbers, kept on the Lua side)
        -- (in the power's own colour: the chain's material and its two lights; the game's is green)
        local function tint()
            if not col or CFG.MIND_REAL_CHAIN_TINT == false then return end
            local c4 = { R = col.R, G = col.G, B = col.B, A = 1 }
            local mats = {}
            pcall(function() if valid(a.dyn_beam_material) then mats[#mats + 1] = a.dyn_beam_material end end)
            pcall(function() if valid(a.Beam_soureMaterial) then mats[#mats + 1] = a.Beam_soureMaterial end end)
            pcall(function()
                local m = a.Lightning_Beam
                local nm = m:GetNumMaterials()
                for k = 0, nm - 1 do
                    local mi = m:GetMaterial(k)
                    if valid(mi) and not OK.nameOf(mi:GetClass()):find("Dynamic", 1, true) then mi = m:CreateDynamicMaterialInstance(k, mi, FName("None")) end
                    if valid(mi) then mats[#mats + 1] = mi end
                end
            end)
            for _, mi in ipairs(mats) do
                for _, pn in ipairs({ "PSI_Link_color_ends", "PSI_Link_color_middle", "Color", "Colour", "Tint", "BaseColor", "Emissive_Color", "EmissiveColor" }) do
                    pcall(function() mi:SetVectorParameterValue(FName(pn), c4) end)
                end
            end
            pcall(function() a.sourceLight_color = c4 end)
            pcall(function() a.targetLight_color = c4 end)
            pcall(function() a.PointLight_source:SetLightColor(c4, true) end)
            pcall(function() a.PointLight_target:SetLightColor(c4, true) end)
            pcall(function() a.PFX_PSI_Link_source:SetColorParameter(FName("Color"), c4) end)
            return #mats
        end
        local okTn, nTint = pcall(tint)
        OK.later(0.1, "chainTint" .. tostring(OK.keyOf(a)), function() if valid(a) then pcall(tint) end end)
        local t0 = os.clock()
        addJob("realChain", function()
            if not (valid(a) and valid(n) and valid(pawn)) then return false end
            local h = headPoint(n)
            if h then pcall(function() a:HandleVectorChanged(FName("PSY TARGET LOCATION"), h) end) end
            if h then pcall(function() local bb = a.m_pBlackboard; bb:SetVector(FName("PSY TARGET LOCATION"), h, -1) end) end
            if h then
                local hv = { R = h.X, G = h.Y, B = h.Z, A = 1 }
                local mats = {}
                pcall(function() if valid(a.dyn_beam_material) then mats[#mats + 1] = a.dyn_beam_material end end)
                pcall(function() local m = a.Lightning_Beam; for k2 = 0, m:GetNumMaterials() - 1 do local mi = m:GetMaterial(k2); if valid(mi) then mats[#mats + 1] = mi end end end)
                for _, mi in ipairs(mats) do
                    for _, pn in ipairs({ "Target_Position", "TargetPosition", "Target_Location", "TargetLocation", "End_Position", "EndPosition", "Target" }) do
                        pcall(function() mi:SetVectorParameterValue(FName(pn), hv) end)
                    end
                end
                pcall(function() a.local_offset_target = { X = 0, Y = 0, Z = 0 } end)
                -- (the beam model itself laid from his hand to their head, if the game doesn't; the
                -- game's own updates off, or it puts the chain back between his feet and theirs)
                if CFG.MIND_CHAIN_STRETCH ~= false and not cst.tickOff then cst.tickOff = true; pcall(function() a:SetActorTickEnabled(false) end) end
                if CFG.MIND_CHAIN_STRETCH ~= false then pcall(function()
                    local p0 = handPoint(pawn)
                    local beam = a.Lightning_Beam
                    local dx, dy, dz = h.X - p0.X, h.Y - p0.Y, h.Z - p0.Z
                    local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                    local at0 = state.chainBeamCentred and { X = (p0.X + h.X) / 2, Y = (p0.Y + h.Y) / 2, Z = (p0.Z + h.Z) / 2 } or p0
                    beam:K2_SetWorldLocationAndRotation(at0, { Pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy))), Yaw = math.deg(math.atan(dy, dx)), Roll = 0 }, false, {}, true)
                    state.chainBeamLen = state.chainBeamLen or nil
                    if not state.chainBeamLen then
                        local len = 100
                        pcall(function()
                            local b = beam.StaticMesh:GetBounds()
                            if b and b.BoxExtent and type(b.BoxExtent.X) == "number" and b.BoxExtent.X > 1 then
                                len = b.BoxExtent.X * 2
                                state.chainBeamCentred = math.abs(b.Origin and b.Origin.X or 0) < len * 0.25
                            end
                        end)
                        state.chainBeamLen = len
                        wlog("Mind chain: its beam model is %.0f long (%s)", len, OK.shortName(beam.StaticMesh) or "?")
                    end
                    -- (thinner than the game draws it: it looked too big at this length)
                    cst.S0 = cst.S0 or beam:K2_GetComponentScale()
                    local th = CFG.MIND_CHAIN_THIN or 0.4
                    beam:SetWorldScale3D({ X = d / state.chainBeamLen, Y = cst.S0.Y * th, Z = cst.S0.Z * th })
                    -- (its material bends it out in an arc: the bend and width numbers turned down,
                    -- found by name once and logged)
                    if not cst.bendDone then
                        cst.bendDone = true
                        local mi = beam:GetMaterial(0)
                        local base = mi
                        for _ = 1, 6 do
                            local okP, par = pcall(function() return base.Parent end)
                            if okP and valid(par) then base = par else break end
                        end
                        local names = {}
                        local bp = OK.nameOf(base):match("(/%S+)$") or ""
                        for k3 = 0, 30 do
                            local ex = StaticFindObject(bp .. ":MaterialExpressionScalarParameter_" .. k3)
                            if valid(ex) then pcall(function() names[#names + 1] = ex.ParameterName:ToString() end) end
                        end
                        if not state.chainParamsLogged then state.chainParamsLogged = true; wlog("Mind chain: its material %s, numbers: %s", OK.shortName(base) or "?", table.concat(names, ", ")) end
                        cst.params = names
                    end
                    for _, pn in ipairs(cst.params or {}) do
                        local l2 = pn:lower()
                        local k4 = nil
                        -- (the bend is its world-space offset and turbulence; the waves' speed its
                        -- oscillation and wave speed - their speed made it look wild)
                        if l2:find("ws_offset_m") or l2:find("turbulence") then k4 = CFG.MIND_CHAIN_BEND or 0.15
                        elseif l2:find("speed") then k4 = CFG.MIND_CHAIN_SPEED or 0.35 end
                        if k4 then
                            for _, mi2 in ipairs({ beam:GetMaterial(0), a.dyn_beam_material }) do
                                if valid(mi2) then pcall(function()
                                    cst.P0 = cst.P0 or {}
                                    if cst.P0[pn] == nil then cst.P0[pn] = mi2:K2_GetScalarParameterValue(FName(pn)) end
                                    mi2:SetScalarParameterValue(FName(pn), (cst.P0[pn] or 0) * k4)
                                end) end
                            end
                        end
                    end
                end) end
            end
            pcall(function() if not a.m_bIsBeamActive then a.m_bIsBeamActive = true end end)
            return os.clock() - t0 < secs
        end, function()
            if valid(a) then pcall(function() a:StopEffect() end) end
            after(0.6, function() destroy(a) end)
        end)
        if not state.realChainLogged then
            state.realChainLogged = true
            local vis = nil
            pcall(function() vis = a.Lightning_Beam:IsVisible() end)
            local bl = nil
            pcall(function() bl = a.BaseLocation end)
            wlog("Mind chain: " .. (OK.shortName(cls) or "?") .. ": the game's link made (started %s, its beam part visible %s, %s material(s) tinted, blackboard %s, its target %s)", tostring(okT), tostring(vis),
                tostring(okTn and nTint or 0), bbOk and "handed over" or "not found", (function() local t = nil; pcall(function() t = a.m_pTargetActor end); return valid(t) and "set" or "not set" end)())
        end
        return true
    end
    -- RIPPLE RINGS (the box art's look): rings of the jetpack dash's shockwave, one after
    -- another from Crypto's head to the person's, each turned to face along the line and
    -- growing as it goes, for as long as the link shows
    local function ringLink(pawn, n, secs, col)
        -- (the jetpack's shockwave effect always lies flat, whatever way it's turned - the rings
        -- went down round Crypto's feet: the game's shockwave ring mesh instead, which can be
        -- stood up facing along the line, each one growing as it goes)
        local mesh = gameAsset(CFG.MIND_RING_MESH or "/Game/VFX/Meshes/Misc/SM_ShockWave.SM_ShockWave")
        if not mesh then return false end
        col = col or { R = 0.4, G = 0.9, B = 1, A = 1 }
        local N = CFG.MIND_RING_COUNT or 6
        local t0, k = os.clock(), 0
        local nextAt = 0
        local live = {}
        -- (the chain's TEST rows work on the rings too: thickness = how thin, bend = how much
        -- they wobble out of round, wave speed = how fast)
        local thin = CFG.MIND_CHAIN_THIN or 0.4
        local wob = (CFG.MIND_RING_WOBBLE or 0.18) * math.min(2, (CFG.MIND_CHAIN_BEND or 0.15) / 0.15)
        local wsp = (CFG.MIND_RING_WOBBLE_SPEED or 9) * ((CFG.MIND_CHAIN_SPEED or 0.35) / 0.35)
        addJob("mindRings", function()
            local now = os.clock()
            -- each ring grows for a moment, wobbling like a smoke ring, then goes
            for j = #live, 1, -1 do
                local r = live[j]
                local age = now - r.t
                if age > (CFG.MIND_RING_LIFE or 0.45) or not valid(r.a) then
                    if valid(r.a) then pcall(function() r.a:K2_DestroyActor() end) end
                    table.remove(live, j)
                else
                    local g = r.s * (1 + age * (CFG.MIND_RING_GROW or 2.0))
                    local wx = 1 + wob * math.sin(age * wsp + r.ph)
                    local wy = 1 + wob * math.cos(age * wsp * 1.3 + r.ph)
                    pcall(function() r.a:SetActorScale3D({ X = g * wx, Y = g * wy, Z = g * thin }) end)
                    pcall(function()
                        local d = wob * 25 * math.sin(age * wsp * 0.7 + r.ph)
                        r.a:K2_SetActorLocation({ X = r.p.X + r.side.X * d, Y = r.p.Y + r.side.Y * d, Z = r.p.Z + d * 0.6 }, false, {}, true)
                        r.a:K2_SetActorRotation({ Pitch = r.rot.Pitch + wob * 20 * math.sin(age * wsp * 0.9 + r.ph), Yaw = r.rot.Yaw, Roll = r.rot.Roll + wob * 20 * math.cos(age * wsp * 0.8 + r.ph) }, false)
                    end)
                    -- (fading as it goes)
                    if state.sphereOpacity then pcall(state.sphereOpacity, r.a, (CFG.MIND_CHAIN_OPACITY or 0.6) * (1 - age / (CFG.MIND_RING_LIFE or 0.45))) end
                end
            end
            local ending = not (valid(pawn) and valid(n)) or now - t0 > secs
            if ending then return #live > 0 end
            if now < nextAt then return true end
            nextAt = now + (CFG.MIND_RING_GAP or 0.07)
            local a, b = nil, nil
            local how = "head bone"
            for _, bn in ipairs({ "head", "Head", "neck_01" }) do
                if not a then pcall(function()
                    local q = pawn.Mesh:GetSocketLocation(FName(bn))
                    local base = locOf(pawn)
                    -- (only a point up near his head counts: a missing bone gives his feet)
                    if q and type(q.X) == "number" and base and q.Z > base.Z + 20 then a = q; how = bn .. " bone" end
                end) end
            end
            if not a then local l = locOf(pawn); if l then a = { X = l.X, Y = l.Y, Z = l.Z + (CFG.MIND_RING_HEAD_UP or 70) }; how = "a guess above his middle" end end
            if not state.ringFromLogged then state.ringFromLogged = true; local l = locOf(pawn); wlog("Mind rings: from %s (%.0f cm above his middle)", how, (a and l) and (a.Z - l.Z) or -1) end
            pcall(function() b = n.Mesh:GetSocketLocation(FName("head")) end)
            if not (b and type(b.X) == "number" and (b.X ~= 0 or b.Y ~= 0)) then b = locOf(n) end
            if not (a and b) then return true end
            k = k % N + 1
            local f = k / N
            local p0 = { X = a.X + (b.X - a.X) * f, Y = a.Y + (b.Y - a.Y) * f, Z = a.Z + (b.Z - a.Z) * f }
            local dx, dy, dz = b.X - a.X, b.Y - a.Y, b.Z - a.Z
            local hl = math.max(1, math.sqrt(dx * dx + dy * dy))
            -- (its flat face turned to face along the line: its up axis along the line)
            local rot = { Pitch = math.deg(math.atan(dz, hl)) - 90, Yaw = math.deg(math.atan(dy, dx)), Roll = 0 }
            local sc = (CFG.MIND_RING_SMALL or 0.12) + ((CFG.MIND_RING_BIG or 0.45) - (CFG.MIND_RING_SMALL or 0.12)) * f
            -- (in the power's colour: the hologram look the glowing spheres use, on the ring
            -- mesh - its own material was the grey grid)
            local ra = spawnSphere(p0, sc, { R = col.R, G = col.G, B = col.B, A = 1, op = CFG.MIND_CHAIN_OPACITY or 0.6, glow = CFG.MIND_CHAIN_GLOW or 6, lines = 0.3 }, true)
            if valid(ra) then
                pcall(function()
                    local c = ra.StaticMeshComponent
                    local m0 = c:GetMaterial(0)
                    c:SetStaticMesh(mesh)
                    if valid(m0) then c:SetMaterial(0, m0) end
                    c:SetCastShadow(false)
                    ra:K2_SetActorRotation(rot, false)
                    ra:SetActorScale3D({ X = sc, Y = sc, Z = sc * thin })
                end)
                live[#live + 1] = { a = ra, t = now, s = sc, p = p0, rot = rot, ph = math.random() * 6.28, side = { X = -dy / hl, Y = dx / hl } }
            end
            return true
        end, function()
            for _, r in ipairs(live) do if valid(r.a) then pcall(function() r.a:K2_DestroyActor() end) end end
            live = {}
        end)
        if not state.ringLogged then state.ringLogged = true; wlog("Mind link: ripple rings (%d along the line)", N) end
        return true
    end
    local function linkLook(ctx, n, power)
        if CFG.MIND_LINK_LOOK == false then return end
        local pawn, pc = ctx.pawn, ctx.pc
        if not (valid(pawn) and valid(n)) then return end
        local col = POWER_COLOR[power] or { R = 0.4, G = 0.9, B = 1, A = 1 }
        local fc = { R = math.floor(col.R * 255), G = math.floor(col.G * 255), B = math.floor(col.B * 255), A = 255 }
        local src, dst = effectComp(pawn), effectComp(n)
        local okS, okT = false, false
        -- (the symbols over Crypto and the person: off, only the chain itself is wanted)
        if CFG.MIND_LINK_SYMBOLS ~= true then src, dst = nil, nil end
        for _, pair in ipairs({ { src, pawn, FX_LINK_SOURCE, n }, { dst, n, FX_LINK_TARGET, pawn } }) do
            local comp, owner, id, other = pair[1], pair[2], pair[3], pair[4]
            if comp then
                pcall(function()
                    local bb = comp:GetBlackboard()
                    -- (the game's own chain reads BEAM_TARGET_ACTOR, PSY TARGET LOCATION and
                    -- MENTAL ABILITY LINK PROGRESS: seen on its PK ability's effect)
                    for _, key in ipairs({ "BEAM_TARGET_ACTOR", "Target", "LinkTarget", "Source", "Other", "TargetActor" }) do
                        pcall(function() bb:SetActor(FName(key), other, -1) end)
                    end
                    pcall(function() local ol = other:K2_GetActorLocation(); bb:SetVector(FName("PSY TARGET LOCATION"), ol, -1) end)
                    pcall(function() bb:SetFloat(FName("MENTAL ABILITY LINK PROGRESS"), 1.0, -1) end)
                    for _, key in ipairs({ "Color", "Colour", "LinkColor", "Tint" }) do
                        pcall(function() bb:SetColor(FName(key), fc, -1) end)
                    end
                end)
                local ok = pcall(function()
                    comp:ActivateEffectAttachToActor(id, owner, FName("None"), 2, 2, 2, pc, { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, false, false)
                end)
                if id == FX_LINK_SOURCE then okS = ok else okT = ok end
                after(CFG.MIND_LINK_SECONDS or 1.5, function() if valid(comp) then pcall(function() comp:DeactivateEffect(id, true) end) end end)
            end
        end
        -- the chain itself (the one Forget and Holobob draw): the channeling beam on Crypto,
        -- its far end kept on the person every frame, and the person's own channeling glow
        if CFG.MIND_CHAIN == true then
            local secs = CFG.MIND_CHAIN_SECONDS or math.max(1.2, CFG.MIND_LINK_SECONDS or 0.9)
            local beam = playFx(CHAIN_SRC, nil, 1, subObj(pawn, "Mesh") or pawn:K2_GetRootComponent())
            local glow = playFx(CHAIN_DST, nil, 1, subObj(n, "Mesh") or n:K2_GetRootComponent())
            if beam then
                pcall(function() beam:SetActorParameter(FName("Target"), n) end)
                pcall(function() beam:SetActorParameter(FName("BeamTarget"), n) end)
            end
            local t0 = os.clock()
            addJob("mindChain", function()
                if not (valid(pawn) and valid(n)) then return false end
                local a, b = nil, nil
                pcall(function() a = pawn.Mesh:GetSocketLocation(FName(CFG.MIND_CHAIN_HAND or "hand_r")) end)
                if not (a and type(a.X) == "number" and (a.X ~= 0 or a.Y ~= 0)) then a = locOf(pawn) end
                pcall(function() b = n.Mesh:GetSocketLocation(FName("head")) end)
                if not (b and type(b.X) == "number" and (b.X ~= 0 or b.Y ~= 0)) then b = locOf(n) end
                if beam and valid(beam) and a and b then
                    pcall(function() beam:SetBeamSourcePoint(0, a, 0) end)
                    pcall(function() beam:SetBeamTargetPoint(0, b, 0) end)
                    for _, key in ipairs({ "Target", "BeamTarget", "TargetLocation", "BeamEnd", "End" }) do
                        pcall(function() beam:SetVectorParameter(FName(key), b) end)
                    end
                end
                return os.clock() - t0 < secs
            end, function()
                for _, c in ipairs({ beam, glow }) do
                    if c and valid(c) then pcall(function() c:Deactivate() end); pcall(function() c:K2_DestroyComponent(c) end) end
                end
            end)
            if not state.chainLogged then
                state.chainLogged = true
                wlog("Mind chain: beam %s, target glow %s", beam and "on" or "not found", glow and "on" or "not found")
            end
        end
        -- (the first person gets the game's own chain, from the real press below: the beam only
        -- for the others)
        -- (the power's own colour drawn over the borrowed chain too: it was always the game's green)
        local realFirst = CFG.MIND_POSE_REAL ~= false and CFG.MIND_POSE_ABILITY == true and (ctx.links or 1) <= 1 and CFG.MIND_POSE_OWN_COLOUR == false
        -- (his hand up, and the game's own chain from it; the plain line only if that can't be made)
        local lsecs = CFG.MIND_LINK_SECONDS or 1.5
        if (ctx.links or 1) <= 1 then pcall(handAnim, pawn, lsecs) end
        local style = CFG.MIND_LINK_STYLE or "chain"
        if style == "rings" or style == "both" then pcall(ringLink, pawn, n, lsecs, col) end
        if style ~= "rings" then
            local okReal, madeReal = pcall(realChain, pawn, n, lsecs, col)
            if okReal and madeReal then realFirst = true end
            if CFG.MIND_LINK_MESH ~= false and not realFirst then pcall(linkMesh, pawn, n, col, CFG.MIND_LINK_SECONDS or 1.5) end
        end
        -- (the borrowed ability carried over to a new cast, so it's always let go after)
        local oldPose = poses[OK.keyOf(pawn)]
        -- (one press per cast: the first person marked keeps it)
        if oldPose and oldPose.linked and valid(oldPose.target) and os.clock() <= oldPose.untilT then
            oldPose.untilT = os.clock() + (CFG.MIND_LINK_SECONDS or 1.5)
        else
            poses[OK.keyOf(pawn)] = { pawn = pawn, untilT = os.clock() + (CFG.MIND_LINK_SECONDS or 1.5), target = n, ab = oldPose and oldPose.ab or nil,
                mental = oldPose and oldPose.mental or nil }
        end
        if not state.linkLogged then
            state.linkLogged = true
            wlog("Mind-link look: Crypto's effect %s, the target's %s (%s)", okS and "started" or "not started", okT and "started" or "not started", power)
        end
    end
    -- the hand pose: Crypto's animation is told a mental ability is on (Hypnotize's pose)
    -- the hand pose: one of Crypto's own mind abilities (Forget's, by default) is really put
    -- into "linking" the game's way (SetState with the change sent out, StartedMentalLink),
    -- so his animation lifts his LEFT hand as it does for Forget. Its link points at an
    -- invisible stand-in at the person's head, not the person (linking to a person made them
    -- do the distraction dance), and its timer is held at the start, so its own effect never
    -- happens: our power's effect is the real one. Let go after, the same way.
    local function poseDummy(e)
        if e.dummy and valid(e.dummy) then return e.dummy end
        local at = locOf(e.pawn)
        if not at then return nil end
        local okD, d = pcall(function() return OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), at, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
        if not (okD and valid(d)) then return nil end
        pcall(function() d.StaticMeshComponent:SetMobility(2) end)
        pcall(function() d:SetActorEnableCollision(false) end)
        pcall(function() d:SetActorHiddenInGame(true) end)
        e.dummy = d
        return d
    end
    local function poseRelease(e)
        if e.ab and valid(e.ab) and e.linked then
            -- let go of the press (before its link finishes: its own effect never happens)
            if e.real and e.mental and valid(e.mental) then
                pcall(function() e.mental:Input_InteractState(false, e.ab:GetClass(), false) end)
            else
                pcall(function() e.ab:StoppedMentalLink(false) end)
                pcall(function() e.ab:SetState(0, true) end)
            end
            OK.later(0.1, "poseStop", function()
                if valid(e.ab) and (e.ab.m_eAbilityState or 0) ~= 0 then pcall(function() e.ab:ForceStop() end) end
                pcall(function() e.ab.m_pActiveTarget = nil; e.ab.m_fMentalLinkTimer = 0 end)
            end)
        end
        e.linked = false
        if e.dummy and valid(e.dummy) then pcall(function() e.dummy:K2_DestroyActor() end) end
        e.dummy = nil
    end
    OK.addTickJob("mindPose", 0.0, function()
        local now = os.clock()
        for k, e in pairs(poses) do
            -- (off: the real Forget press put Forget's bubble on people's heads and held them
            -- still (no Free Love dancing), and his hand still didn't lift)
            if CFG.MIND_POSE_ABILITY == true and state.handAnimWorks and CFG.MIND_POSE_WITH_HAND ~= true and e.ab == nil then e.ab = false end
            if CFG.MIND_POSE_ABILITY == true and valid(e.pawn) and e.ab == nil then
                e.ab = false
                pcall(function()
                    local mental = subObj(e.pawn, "m_pMentalAbilityComponent")
                    e.mental = mental
                    for _, ab in ipairs(state.p2Abilities(mental)) do
                        if valid(ab) and OK.nameOf(ab):find(CFG.MIND_POSE_FROM or "Forget", 1, true) then e.ab = ab break end
                    end
                end)
                if not state.poseAbLogged then state.poseAbLogged = true; wlog("Mind pose: %s", e.ab and ("from " .. OK.shortName(e.ab:GetClass())) or "no ability to borrow") end
            end
            local over = now > e.untilT or not valid(e.pawn) or not valid(e.target)
            if e.ab and valid(e.ab) then
                if over then poseRelease(e)
                else
                    -- the game's own press of the power on the person (as Player 2's keys do):
                    -- its real chain and his raised left hand; its link timer held at the start
                    if not e.linked and (e.ab.m_eAbilityState or 0) == 0 then
                        e.linked = true
                        e.linkAt = now
                        -- (Brain Extract's real press really pulled brains out and turned heads
                        -- green: it's borrowed for its look only, the press never made)
                        local isExtract = (CFG.MIND_POSE_FROM or ""):find("ExtractBrain", 1, true)
                        e.real = CFG.MIND_POSE_REAL ~= false and not (isExtract and CFG.MIND_POSE_EXTRACT_REAL ~= true) and e.mental and valid(e.mental)
                        if e.real then
                            pcall(function() e.mental.m_pCurrentAimTarget = e.target end)
                            pcall(function() e.ab.m_pCurrentAimTarget = e.target end)
                            pcall(function() e.ab.m_pUser = e.pawn end)
                            pcall(function() e.ab.m_pUserComponent = e.mental end)
                            pcall(function() e.mental:Input_InteractState(true, e.ab:GetClass(), false) end)
                        else
                            -- (Brain Extract aims at a hidden stand-in at the person's head: aimed at
                            -- the person, their head went odd and they complained about it)
                            local aimAt = e.target
                            if isExtract and CFG.MIND_POSE_DUMMY ~= false then
                                local d = poseDummy(e)
                                if d then
                                    e.dummyFollow = true
                                    pcall(function() d:K2_SetActorLocation(e.target.Mesh:GetSocketLocation(FName("head")), false, {}, true) end)
                                    aimAt = d
                                end
                            end
                            pcall(function() e.ab.m_pActiveTarget = aimAt; e.ab:SetState(1, true); e.ab:StartedMentalLink() end)
                        end
                    end
                    pcall(function() e.ab.m_fMentalLinkTimer = 0 end)
                    if e.dummyFollow and e.dummy and valid(e.dummy) and valid(e.target) then
                        pcall(function() e.dummy:K2_SetActorLocation(e.target.Mesh:GetSocketLocation(FName("head")), false, {}, true) end)
                    end
                    if e.linked and not e.logged and now - (e.linkAt or now) > 0.25 then
                        e.logged = true
                        if not state.poseLinkLogged or (state.poseLinkLogged < 3) then
                            state.poseLinkLogged = (state.poseLinkLogged or 0) + 1
                            local st, tg = nil, nil
                            pcall(function() st = e.ab.m_eAbilityState; tg = e.ab.m_pActiveTarget end)
                            wlog("Mind pose: %s pressed on %s: state %s (1 = linking), its target %s", OK.shortName(e.ab:GetClass()),
                                OK.nameOf(e.target), tostring(st), valid(tg) and OK.nameOf(tg) or "none")
                        end
                    end
                end
            end
            if over then poses[k] = nil end
        end
    end)
    state.mindLinkFor = function(n, power)
        local ctx = state.castCtx
        if ctx and os.clock() - ctx.at < 0.5 and ctx.links < (CFG.MIND_LINK_MAX or 3) then
            ctx.links = ctx.links + 1
            pcall(linkLook, ctx, n, ctx.power or power)
        end
    end
    local plainMark = mark
    mark = function(n, power, seconds)
        local r = plainMark(n, power, seconds)
        local ctx = state.castCtx
        if ctx and os.clock() - ctx.at < 0.35 and ctx.links < (CFG.MIND_LINK_MAX or 3) and power ~= "Smitten" and power ~= "Furon Sentry Probe" and (ctx.power or "") ~= "Furon Sentry Probe" then
            ctx.links = ctx.links + 1
            pcall(linkLook, ctx, n, ctx.power or power)
        end
        return r
    end

    ------------------------------------------------------------------------------------------
    -- Holobob with weapons (trainer, experimental): while disguised, the weapons stay usable
    ------------------------------------------------------------------------------------------
    OK.addTickJob("holobobWeapons", 0.2, function()
        if not state.holoWeapons then return end
        for i, pc in ipairs(controllers()) do
            local pawn = getPawn(pc)
            if valid(pawn) then
                local disguised = false
                for _, ab in ipairs(FindAllOf("BP_MentalAbility_Holobob_C") or {}) do
                    pcall(function()
                        local u = ab.m_pUser
                        if u and u.Get then u = u:Get() end
                        local fake = ab.m_pFakeCharacterMesh
                        if valid(fake) and fake:IsVisible() then disguised = true end
                    end)
                end
                if disguised then
                    local ia = subObj(pawn, "m_pInputActionsComponent")
                    local okE = ia and pcall(function() ia.m_aLockedGroups:Empty() end)
                    local list, cur, eq = weaponsOf(pawn)
                    if eq and not valid(cur) and P[i].lastWeapon and valid(P[i].lastWeapon) then
                        pcall(function() eq:RequestWeaponEquipped(P[i].lastWeapon) end)
                    end
                    if not P[i].holoWeapLogged then P[i].holoWeapLogged = true; wlog("P%d Holobob with weapons: locks cleared %s", i, tostring(okE)) end
                else
                    local _, cur = weaponsOf(pawn)
                    if valid(cur) then P[i].lastWeapon = cur end
                end
            end
        end
    end)
    wlog("Update 3 powers ready (%d powers on the wheel)", #POWERS)
end)()

------------------------------------------------------------------------------------------
-- (TEST) Probed people stink: whoever an anal probe connects with gets the flies that buzz
-- over Rockwell's cow pats (PFX_flies_01_cowdung), stuck to them for good. Loaded in the main
-- menu with the asset bank; CFG.PROBE_FLIES = false turns it off.
------------------------------------------------------------------------------------------
;(function()
    local FLIES = CFG.PROBE_FLIES_FX or "/Game/VFX/PFX/Environmental/Misc/PFX_flies_01_cowdung.PFX_flies_01_cowdung"
    if state.bankAdd then pcall(state.bankAdd, FLIES) end
    -- (and they do what the cow does in the first cutscene: the cutscene's own droppings
    -- effect from their backside, then a cow pat on the ground with its flies)
    local POO = CFG.PROBE_POO_FX or "/Game/VFX/CutScenes/MM01/PFX_CowPoo.PFX_CowPoo"
    local PAT = "/Game/Meshes/Environment_objects/Cowdung00%d.Cowdung00%d"
    if state.bankAdd then
        pcall(state.bankAdd, POO)
        for k = 1, 8 do pcall(state.bankAdd, string.format(PAT, k, k)) end
    end
    local pats = {}
    local function poop(t)
        if CFG.PROBE_POO == false then return end
        local mesh = nil
        pcall(function() mesh = t.Mesh end)
        local at = nil
        pcall(function() local v = mesh:GetSocketLocation(FName("pelvis")); if v and (v.X ~= 0 or v.Y ~= 0) then at = { X = v.X, Y = v.Y, Z = v.Z } end end)
        at = at or locOf(t)
        if not at then return end
        local tpl = StaticFindObject(POO)
        local c = valid(tpl) and playFx(tpl, at, CFG.PROBE_POO_SCALE or 0.6) or nil
        -- (the cutscene effect alone showed nothing falling: real droppings drop out of them,
        -- small lumps of the cow-pat model that fall and land, gone after a few seconds)
        local yaw = 0
        pcall(function() yaw = math.rad(t:K2_GetActorRotation().Yaw) end)
        for k = 1, CFG.PROBE_POO_LUMPS or 4 do
            after((k - 1) * 0.18, function()
                local m = StaticFindObject(string.format(PAT, (k % 8) + 1, (k % 8) + 1))
                if not valid(m) then return end
                local p = at
                pcall(function() local v = mesh:GetSocketLocation(FName("pelvis")); if v and (v.X ~= 0 or v.Y ~= 0) then p = { X = v.X, Y = v.Y, Z = v.Z } end end)
                local lump = spawnMeshActor({ X = p.X - math.cos(yaw) * 18, Y = p.Y - math.sin(yaw) * 18, Z = p.Z - 10 }, m)
                if not lump then return end
                -- (dropped by hand, not by physics - the physics ones never showed: a short arc
                -- back and down to the ground under them)
                local sc = CFG.PROBE_POO_LUMP_SIZE or 0.12
                pcall(function() lump.StaticMeshComponent:SetMobility(2); lump.StaticMeshComponent:SetCollisionEnabled(0); lump:SetActorScale3D({ X = sc, Y = sc, Z = sc }) end)
                local s0 = { X = p.X - math.cos(yaw) * 18, Y = p.Y - math.sin(yaw) * 18, Z = p.Z - 10 }
                local floorZ = (locOf(t) or p).Z - 88
                local t0, vz = os.clock(), -20
                addJob("pooLump", function()
                    if not valid(lump) then return false end
                    local tt = os.clock() - t0
                    local z = s0.Z + vz * tt - 490 * tt * tt
                    local done = z <= floorZ
                    if done then z = floorZ end
                    pcall(function() lump:K2_SetActorLocation({ X = s0.X - math.cos(yaw) * 40 * tt, Y = s0.Y - math.sin(yaw) * 40 * tt, Z = z }, false, {}, true) end)
                    return not done
                end)
                after(CFG.PROBE_POO_LUMP_SECONDS or 6, function() if valid(lump) then pcall(function() lump:K2_DestroyActor() end) end end)
            end)
        end
        after(CFG.PROBE_POO_PAT_AFTER or 1.2, function()
            local l = valid(t) and locOf(t) or at
            if not l then return end
            local k = math.random(1, 8)
            local m = StaticFindObject(string.format(PAT, k, k))
            if not valid(m) then return end
            local hit = {}
            local gz = l.Z - 90
            pcall(function()
                local ks = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
                if ks:LineTraceSingle(OK.getWorld(), { X = l.X, Y = l.Y, Z = l.Z }, { X = l.X, Y = l.Y, Z = l.Z - 400 }, 0, false, { t }, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0) then
                    local p = hit.ImpactPoint or hit.Location
                    if p and type(p.Z) == "number" then gz = p.Z end
                end
            end)
            local a = spawnMeshActor({ X = l.X - 25, Y = l.Y, Z = gz + 2 }, m)
            if a then
                pcall(function() a.StaticMeshComponent:SetCollisionEnabled(0) end)
                pcall(function() a:K2_SetActorRotation({ Pitch = 0, Yaw = math.random() * 360, Roll = 0 }, false) end)
                -- (a quarter the size of a cow's)
                local ps = CFG.PROBE_POO_PAT_SIZE or 0.5
                pcall(function() a:SetActorScale3D({ X = ps, Y = ps, Z = ps }) end)
                local fl = StaticFindObject(FLIES)
                if valid(fl) then playFx(fl, { X = l.X - 25, Y = l.Y, Z = gz + 20 }, 1.0) end
                pats[#pats + 1] = a
                -- (only so many lying about: the oldest goes)
                if #pats > (CFG.PROBE_POO_MAX or 12) then local old = table.remove(pats, 1); if valid(old) then pcall(function() old:K2_DestroyActor() end) end end
            end
            wlog("Probe: %s left a cow pat (%s)", OK.shortName(t) or "?", c and "with the droppings effect" or "no droppings effect")
        end)
    end
    OK.onWorldChange(function() pats = {} end)
    local stinky = {}
    OK.onWorldChange(function() stinky = {} end)
    OK.addTickJob("probeFlies", 0.3, function()
        if CFG.PROBE_FLIES == false then return end
        for _, pr in ipairs(FindAllOf("BP_ProjectileAnalProbe_C") or {}) do
            local t = nil
            pcall(function() t = pr.m_pTargetActor end)
            if valid(t) then
                local k = OK.keyOf(t)
                if k and not stinky[k] then
                    stinky[k] = true
                    local tpl = StaticFindObject(FLIES)
                    if valid(tpl) then
                        local mesh = nil
                        pcall(function() mesh = t.Mesh end)
                        local c = playFx(tpl, nil, CFG.PROBE_FLIES_SCALE or 1.5, valid(mesh) and mesh or t:K2_GetRootComponent())
                        wlog("Probe flies on %s: %s", OK.nameOf(t), c and "on" or "failed")
                        pcall(poop, t)
                        -- (an unarmed person carries a hidden pistol the game gives everyone: the probe
                        -- knocked it out of their hand for all to see - old ladies dropping pistols.
                        -- A civilian's weapon is taken away first)
                        if CFG.PROBE_KEEP_CIVILIAN_GUN ~= true and (OK.nameOf(t:GetClass()) or ""):find("Civilian", 1, true) then
                            pcall(function()
                                local out = {}
                                t:GetAttachedActors(out, true)
                                local gone = 0
                                for _, w in ipairs(OK.arrayToList and OK.arrayToList(out) or out) do
                                    if type(w) == "userdata" and not valid(w) then pcall(function() w = w:get() end) end
                                    local wn = valid(w) and (OK.nameOf(w:GetClass()) or "") or ""
                                    if wn:find("Weapon", 1, true) or wn:find("Pistol", 1, true) or wn:find("Gun", 1, true) then pcall(function() w:K2_DestroyActor() end); gone = gone + 1 end
                                end
                                if gone > 0 and not state.probeGunLogged then state.probeGunLogged = true; wlog("Probe: a civilian's hidden gun taken away before it dropped (%d)", gone) end
                            end)
                        end
                    elseif not state.fliesMissLogged then
                        state.fliesMissLogged = true; wlog("Probe flies: effect not loaded (start from the main menu)")
                    end
                end
            end
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- Enemy gun powers: every enemy gun the mod knows is its own power on the wheel. Hold LT and
-- it fires like that enemy does: the gun's own projectile, its bursts, the time between
-- shots, the clip and the reload, and its spread (shotguns a spray of pellets). Majestic's and
-- the mutants' come first. Guns are found two ways: in the main menu (the weapon blueprints the
-- asset bank brought in with the enemies) and in maps (any enemy gun around), and kept in
-- npc_guns.txt. Trainer > Combat & Powers says which are on the wheel.
------------------------------------------------------------------------------------------
;(function()
    local FILE = "ue4ss/Mods/OverkillCoop/npc_guns.txt"
    local guns = {}          -- name -> profile { proj, salvoMin, salvoMax, gap, reload, clip, spread, pellets }
    state.npcGuns = guns
    local function save()
        local f = io.open(FILE, "w")
        if not f then return end
        f:write("# Third Eye Decalcified Co-op: enemy guns seen (name proj salvoMin salvoMax gap reload clip spread pellets fireSound)\n")
        local names = {}
        for n, g in pairs(guns) do if not g.standIn then names[#names + 1] = n end end
        table.sort(names)
        for _, n in ipairs(names) do
            local g = guns[n]
            f:write(string.format("%s %s %d %d %.3f %.3f %d %.3f %d %s\n", n, g.proj, g.salvoMin, g.salvoMax, g.gap, g.reload, g.clip, g.spread, g.pellets or 1, g.sound or "-"))
        end
        f:close()
    end
    do
        local f = io.open(FILE, "r")
        if f then
            for line in f:lines() do
                local n, proj, a, b, gap, rl, clip, sp, pel, snd = line:match("^(%S+)%s+(/%S+)%s+(%d+)%s+(%d+)%s+(%S+)%s+(%S+)%s+(%d+)%s+(%S+)%s*(%d*)%s*(%S*)")
                if n then guns[n] = { proj = proj, salvoMin = tonumber(a), salvoMax = tonumber(b), gap = tonumber(gap), reload = tonumber(rl),
                    clip = tonumber(clip), spread = tonumber(sp), pellets = tonumber(pel), sound = (snd and snd:find("^/")) and snd or nil } end
            end
            f:close()
        end
        -- (Silhouette's atomizer guns fire very fast in her fight: the record had one slow shot)
        local at = guns["BP_Weapon_Boss_AtomizerBeam"]
        if at then at.salvoMin, at.salvoMax, at.gap, at.clip, at.reload = 30, 30, CFG.ATOMIZER_GAP or 0.07, 60, 1.2 end
        -- (Armquist's machine gun: recorded from single scripted shots; it's a minigun)
        local amg = guns["BP_Weapon_BossProjectile"]
        if amg and (amg.proj or ""):find("Armquist", 1, true) then
            amg.salvoMin, amg.salvoMax, amg.gap, amg.clip, amg.reload, amg.spread = 40, 40, CFG.ARMQUIST_GUN_GAP or 0.06, 120, 1.5, 2.5
        end
        -- (Robo-Prez's beam, seen in his fight: a gun to try)
        if not guns["BP_Weapon_BossBeam_Roboprez"] and CFG.ROBOPREZ_BEAM_GUN ~= false then
            guns["BP_Weapon_BossBeam_Roboprez"] = { proj = "/Game/Blueprints/Projectiles/BP_Projectile_Beam_Roboprez.BP_Projectile_Beam_Roboprez_C",
                salvoMin = 1, salvoMax = 1, gap = 0.5, reload = 2.0, clip = 1, spread = 0, pellets = 1, realBeam = true, twin = true, beamCol = { R = 1.0, G = 0.25, B = 0.1 } }
            if state.bankAdd then pcall(state.bankAdd, "/Game/Blueprints/Projectiles/BP_Projectile_Beam_Roboprez.BP_Projectile_Beam_Roboprez_C") end
        end
        -- her real purple beam (its shot recorded in her fight); the atomizer stream only if the
        -- real one isn't loaded
        local SHOCK = CFG.SHOCKOMATOR_SHOT or "/Game/Blueprints/Projectiles/BP_Projectile_Beam_Shockomator.BP_Projectile_Beam_Shockomator_C"
        if state.bankAdd then pcall(state.bankAdd, SHOCK) end
        if CFG.SHOCKOMATOR_REAL ~= false and (not guns["BP_Weapon_BossBeam_Shockomator"] or guns["BP_Weapon_BossBeam_Shockomator"].standIn) then
            guns["BP_Weapon_BossBeam_Shockomator"] = { proj = SHOCK, salvoMin = 1, salvoMax = 1, gap = 0.6, reload = 2.0,
                clip = 1, spread = 0, pellets = 1, realBeam = true, beamCol = { R = 0.75, G = 0.25, B = 1.0 } }
        end
        -- (her Shockomator beam wouldn't fire by itself: a stream of her atomizer shots stands in)
        if at and not guns["BP_Weapon_BossBeam_Shockomator"] and CFG.SHOCKOMATOR_STANDIN ~= false then
            guns["BP_Weapon_BossBeam_Shockomator"] = { proj = at.proj, salvoMin = 40, salvoMax = 40, gap = 0.04, reload = 1.5,
                clip = 80, spread = 0.5, pellets = 1, sound = at.sound, standIn = true }
        end
    end

    -- names and families
    local function famOf(n)
        local l = n:lower()
        if l:find("majestic") or l:find("tommy") or l:find("alientech") or l:find("mib") then return 1 end
        if l:find("psi") or l:find("mutan") or l:find("mindlink") then return 2 end
        return 3
    end
    local NICE = {
        BP_Weapon_EnemyMajesticRevolver = "Majestic Revolver",
        BP_Weapon_PsiGrenade = "Mutant Psi Grenade",
        BP_WeaponEnemyMindLinkPulseField = "Mutant Pulse Field",
        BP_Weapon_EnemyShotgun_Cop = "Cop Shotgun",
        BP_Weapon_EnemyShotgun = "Farmer Shotgun",
        BP_Weapon_BossBeam_Roboprez = "Robo-Prez Beam",
        BP_Weapon_BossBeam_Shockomator = "Silhouette Purple Beam",
        BP_Weapon_EnemySemiAutoRifle = "Army Rifle",
        BP_Weapon_EnemyPistol = "Cop Pistol",
        BP_Weapon_EnemyTank = "Tank Cannon",
        BP_Weapon_GunTurret = "Gun Turret",
        BP_Weapon_SentryGun = "Sentry Gun",
        BP_Weapon_SAM = "SAM Missiles",
        BP_Weapon_Grenade = "Army Grenade",
    }
    local function niceName(n)
        if NICE[n] then return NICE[n] end
        local s = n:gsub("^BP_Weapon_?", ""):gsub("^Enemy_?", ""):gsub("_", " ")
        s = s:gsub("(%l)(%u)", "%1 %2"):gsub("(%u)(%u%l)", "%1 %2")
        s = s:gsub("Alien Tech", "Alien-Tech"):gsub("Semi Auto", "Semi-Auto")
        if famOf(n) == 2 and not s:find("Mutant") then s = "Mutant " .. s end
        return s
    end
    local function isShotgun(n) return n:lower():find("shotgun") ~= nil end

    -- which are on the wheel: "Majestic and mutants first, then the rest" (all), only Majestic
    -- and the mutants, or none
    -- "The good ones" (the default) leaves out the plain ones below; "All collected" has
    -- every gun met so far
    CFG.NPC_GUN_POWERS = CFG.NPC_GUN_POWERS or "All collected"
    local PLAIN = CFG.NPC_GUN_PLAIN or { "majesticrevolver", "tommy", "armygrenade", "armyrifle", "airforce", "coppistol",
        "copshotgun", "gunturret", "homing", "powersuitarmgrenades", "sentrygun", "minelauncher", "bossseeking",
        "bossatomizerbeam", "bossprojectile",
        "farmershotgun", "mutantpsigrenade", "mutantpulsefield", "powersuitarmcannon", "sammissiles" }
    -- (the whole name has to be one of them, so a new boss's guns, say Armquist's, are never
    -- caught by a word they share: only "homing", "airforce" and "tommy" go by a part)
    local LOOSE = { homing = true, airforce = true, tommy = true, minelauncher = true }
    local function plain(n)
        local a = niceName(n):lower():gsub("[%s%-_]", "")
        local b = n:lower():gsub("[%s%-_]", "")
        for _, w in ipairs(PLAIN) do
            if LOOSE[w] then
                if (a:find(w, 1, true) or b:find(w, 1, true)) and not a:find("armquist", 1, true) and not a:find("armquest", 1, true) then return true end
            elseif a == w or a == "boss" .. w or a == "enemy" .. w then return true end
        end
        return false
    end
    local inList = {}        -- gun name -> the POWERS entry
    local function wanted(n)
        local m = CFG.NPC_GUN_POWERS
        if m == "Off" then return false end
        -- (the bosses' two beams, taken off Crypto's wheel; CFG.BOSS_BEAMS_ON_FOOT = true puts them back)
        if CFG.BOSS_BEAMS_ON_FOOT ~= true and (n == "BP_Weapon_BossBeam_Roboprez" or n == "BP_Weapon_BossBeam_Shockomator") then return false end
        if m == "Majestic and mutants" then return famOf(n) <= 2 end
        if m == "All collected" or m == "All enemy guns" then return true end
        return not plain(n)
    end
    local function rebuildGunPowers()
        -- out with the old gun entries, then all the wanted ones in order (family, then name)
        for k = #POWERS, 1, -1 do if POWERS[k].npcGun then table.remove(POWERS, k) end end
        state.gunSlot = {}
        inList = {}
        local names = {}
        for n in pairs(guns) do if wanted(n) then names[#names + 1] = n end end
        table.sort(names, function(a, b)
            local fa, fb = famOf(a), famOf(b)
            if fa ~= fb then return fa < fb end
            return niceName(a) < niceName(b)
        end)
        for _, n in ipairs(names) do
            local g = guns[n]
            local fam = ({ "Majestic", "Mutant", "Enemy" })[famOf(n)]
            local e = { name = niceName(n), cost = "free", ready = true, beta = true, cast = "gun_" .. n, npcGun = n,
                desc = string.format("Hold LT: fires like the %s gun it's from (%s). %d-%d a burst, %.2f s apart, clip %d, reload %.1f s.",
                    fam, niceName(n), g.salvoMin, g.salvoMax, g.gap, g.clip, g.reload) }
            -- (their own slot by default: LB + RB, D-pad left / right; the power grid stays
            -- for the mind powers. CFG.GUNS_IN_POWERS = true puts them back on the grid)
            local hasModel = state.handMeshFor and state.handMeshFor(n)
            -- (the ones with no gun model used to go on the power grid: off it now, only
            -- CFG.GUNS_IN_POWERS = true puts guns there)
            -- (the two boss beams have no gun model: they go on the power grid to try)
            if CFG.GUNS_IN_POWERS == true or (n:find("BossBeam", 1, true) and CFG.BEAMS_IN_POWERS ~= false) then POWERS[#POWERS + 1] = e
            elseif hasModel then state.gunSlot[#state.gunSlot + 1] = n end
            inList[n] = e
        end
        -- (a player on a power that moved keeps a valid square)
        for _, p in pairs(P) do if p.power and p.power > #POWERS then p.power = #POWERS end end
        return #names
    end
    state.rebuildGunPowers = rebuildGunPowers

    -- the shot itself
    local function aimLine(pc, pawn, origin, clear)
        local at, dir = state.aimHit(pc, pawn, 20000)
        local me = locOf(valid(origin) and origin or pawn)
        if not (me and dir) then return nil end
        local c = clear or 120
        local start = { X = me.X + dir.X * c, Y = me.Y + dir.Y * c, Z = me.Z + (valid(origin) and 0 or 60) }
        local to = at or { X = start.X + dir.X * 8000, Y = start.Y + dir.Y * 8000, Z = start.Z + dir.Z * 8000 }
        return start, to
    end
    local function spreadTo(start, to, deg)
        if deg <= 0 then return to end
        local dx, dy, dz = to.X - start.X, to.Y - start.Y, to.Z - start.Z
        local d = math.sqrt(dx * dx + dy * dy + dz * dz)
        local r = math.tan(math.rad(deg)) * d
        return { X = to.X + (math.random() * 2 - 1) * r, Y = to.Y + (math.random() * 2 - 1) * r, Z = to.Z + (math.random() * 2 - 1) * r * 0.6 }
    end
    -- the projectile's own speed (from its class defaults), so bullets fly like bullets
    local speedOf = {}
    local function projSpeed(cls, path)
        if speedOf[path] then return speedOf[path] end
        local spd = nil
        pcall(function()
            local cdo = cls:GetCDO()
            for _, nm in ipairs({ "m_pMovementComponent", "ProjectileMovement", "m_pProjectileMovement", "ProjectileMovementComponent" }) do
                local pm = subObj(cdo, nm)
                if pm then
                    local v = pm.InitialSpeed
                    if type(v) == "number" and v > 0 then spd = v; break end
                end
            end
        end)
        speedOf[path] = spd or CFG.WEAPON_SHOT_SPEED or 6000
        return speedOf[path]
    end
    local function lobFor(n)
        local l = n:lower()
        if l:find("grenade") then return 450 end
        return 0
    end
    -- explosive things (blast on impact) and how hard a bullet hits
    local function isExplosive(n)
        local l = n:lower()
        for _, k in ipairs({ "grenade", "missile", "sam", "tank", "aoe", "mine", "pulsefield", "roboprez", "rocket", "mortar", "airforce", "navy", "exploder" }) do
            if l:find(k) then return true end
        end
        return false
    end
    local function impact(at, pawn, n, target, pellets)
        if isExplosive(n) then
            pcall(blast, at, pawn, CFG.GUN_BLAST_RADIUS or 420)
            -- (the game's own explosion: the radioactive cow's green one made every shot look alike)
            if CFG.GUN_BLAST_FX then pcall(playFx, CFG.GUN_BLAST_FX, at, 0.7) else pcall(gameExplosion, at, pawn) end
            pcall(playSound, "/Game/Audio/Cues/Weapon/NPC/s_weap_explosion_cue.s_weap_explosion_cue", at, 0.8)
            return
        end
        local dmg = (CFG.GUN_POWER_DAMAGE or 40) / math.max(1, (pellets or 1) * 0.5)
        if valid(target) then pcall(hurt, target, dmg, pawn) return end
        for _, a in ipairs(npcList()) do
            local l = valid(a) and locOf(a)
            if l and dist(l, at) < 90 then pcall(hurt, a, dmg, pawn) return end
        end
    end
    -- who stands on the shot's line, nearest first (a flown shot stops at the first)
    local function firstOnLine(start, to, pawn)
        local dx, dy, dz = to.X - start.X, to.Y - start.Y, to.Z - start.Z
        local len = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
        local ux, uy, uz = dx / len, dy / len, dz / len
        local best, bestT = nil, len
        local mine = OK.keyOf(pawn)
        local also = state.gunSkipKey
        for _, a in ipairs(npcList()) do
            if valid(a) and OK.keyOf(a) ~= mine and OK.keyOf(a) ~= also and not (state.gunSkipSet and state.gunSkipSet[OK.keyOf(a)]) then
                local l = locOf(a)
                if l then
                    local t = (l.X - start.X) * ux + (l.Y - start.Y) * uy + (l.Z - start.Z) * uz
                    if t > 0 and t < bestT then
                        local px, py, pz = start.X + ux * t, start.Y + uy * t, start.Z + uz * t
                        local off2 = (l.X - px) ^ 2 + (l.Y - py) ^ 2 + ((l.Z - pz) * 0.5) ^ 2
                        if off2 < (CFG.GUN_HIT_WIDTH or 75) ^ 2 then best, bestT = a, t end
                    end
                end
            end
        end
        return best, bestT, { X = ux, Y = uy, Z = uz }
    end
    -- the game's projectile is spawned; if it doesn't fly by itself (most don't, without the
    -- gun that normally launches them), the mod flies it along the aim at its real speed,
    -- moving it WITH its collision (a sweep), so its own hit happens: the Disintegrator's
    -- burn, a grenade's blast, the Tesla zap. Only if it reaches the end without the game's
    -- hit going off does the mod's own hit stand in. (onLand: a power's own stand-in.)
    local flightLogged = {}
    local function hiddenOrGone(pr)
        if not valid(pr) then return true end
        local okH, h = pcall(function() return pr.bHidden end)
        return okH and h == true
    end
    -- (human guns in Crypto's hands hurt people like real guns: ~120 is a whole person;
    -- a head hit counts 4x. Bosses keep the game's own numbers)
    local REAL_DMG = { { "Shotgun_Cop", 30 }, { "Shotgun", 38 }, { "Tommy", 50 }, { "AlienTechRifle", 120 }, { "AlienTechPistol", 75 },
        { "SemiAutoRifle", 140 }, { "Rifle", 140 }, { "MajesticRevolver", 95 }, { "Revolver", 90 }, { "Pistol", 65 },
        { "HomingMissile", 1000 }, { "Bazooka", 1000 }, { "Atomizer", 45 } }
    local function realDamage(n)
        for _, e in ipairs(REAL_DMG) do if n:find(e[1], 1, true) then return e[2] end end
        return nil
    end
    local function lethalHit(target, at, amount, pawn, label)
        if not valid(target) or OK.nameOf(target):find("Boss", 1, true) then return end
        if state.deadChar and state.deadChar(target) then return end
        local head = false
        pcall(function()
            local l = target:K2_GetActorLocation()
            local hh = target.CapsuleComponent:GetScaledCapsuleHalfHeight()
            head = at.Z > l.Z + hh * (CFG.HEADSHOT_LINE or 0.6)
        end)
        local dmg = amount * (head and (CFG.HEADSHOT_MULT or 4) or 1) * (state.humanGunDmg or 1)
        pcall(hurt, target, dmg, pawn)
        if head and not flightLogged[label .. "head"] then flightLogged[label .. "head"] = true; wlog("%s: head hit (%.0f damage)", label, dmg) end
    end
    local function flyShot(pr, start, to, spd, pawn, n, pellets, onLand, lethal, known)
        local target, tHit, u
        if known ~= nil then
            -- (a shot at someone known: no search along its line through everyone - armed
            -- people firing several shots a second each made that the mod's heaviest job)
            local dx, dy, dz = to.X - start.X, to.Y - start.Y, to.Z - start.Z
            local len = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
            u = { X = dx / len, Y = dy / len, Z = dz / len }
            local kl = known and valid(known) and locOf(known)
            if kl then target, tHit = known, math.max(1, math.sqrt((kl.X - start.X) ^ 2 + (kl.Y - start.Y) ^ 2 + (kl.Z - start.Z) ^ 2)) else tHit = len end
            -- (build 345: "Tommy gun marines are broken" / dying with nothing reaching him: the
            -- shot at someone known hit them wherever they were, through walls and roofs. Now a
            -- wall or roof on the line stops it there: no hit on them, and it lands on the wall)
            if target and CFG.GUN_NEEDS_CLEAR ~= false then pcall(function()
                local hit = {}
                local blocked = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):LineTraceSingle(OK.getWorld(),
                    { X = start.X, Y = start.Y, Z = start.Z }, { X = kl.X, Y = kl.Y, Z = kl.Z + 40 }, 0, false, { known, pawn }, 0, hit, true,
                    { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
                local hp = hit.ImpactPoint or hit.Location
                if blocked and hp and type(hp.X) == "number" then
                    target = nil
                    to = { X = hp.X, Y = hp.Y, Z = hp.Z }
                    tHit = math.max(1, math.sqrt((hp.X - start.X) ^ 2 + (hp.Y - start.Y) ^ 2 + (hp.Z - start.Z) ^ 2))
                    if not flightLogged.wallStop then flightLogged.wallStop = true; wlog("Guns for people: a shot at %s stopped on a wall (no hit through it)", OK.shortName(known) or "?") end
                end
            end) end
        else
            target, tHit, u = firstOnLine(start, to, pawn)
        end
        -- (a lethal human-gun shot: the person on the line takes it when the shot gets there)
        local onBody = false
        if lethal and target and tHit then pcall(function()
            local l = target:K2_GetActorLocation()
            local hh = target.CapsuleComponent:GetScaledCapsuleHalfHeight()
            local rr = target.CapsuleComponent:GetScaledCapsuleRadius()
            local px, py, pz = start.X + u.X * tHit, start.Y + u.Y * tHit, start.Z + u.Z * tHit
            -- (the nearest point of the line to their middle line, then: within their body?)
            onBody = ((l.X - px) ^ 2 + (l.Y - py) ^ 2) <= (rr * (CFG.GUN_BODY_WIDTH or 0.9)) ^ 2 and pz > l.Z - hh and pz < l.Z + hh
        end) end
        if lethal and target and tHit and onBody then
            local at = { X = start.X + u.X * tHit, Y = start.Y + u.Y * tHit, Z = start.Z + u.Z * tHit }
            local who = target
            OK.later(math.min(1.5, tHit / math.max(300, spd)), "lethal" .. tostring(OK.keyOf(pr)), function() lethalHit(who, at, lethal, pawn, n and niceName(n) or "gun") end, true)
        end
        local land = to
        -- (a little past the person on the line, so the sweep goes through them)
        if target then land = { X = start.X + u.X * (tHit + 80), Y = start.Y + u.Y * (tHit + 80), Z = start.Z + u.Z * (tHit + 80) } end
        local d = math.max(1, dist(start, land))
        local dur = d / math.max(300, spd)
        local t0, checked, manual, stuck = os.clock(), false, false, 0
        local label = n and niceName(n) or "shot"
        local function standIn(at)
            -- the projectile's own hit first (native OnImpact: its damage, its blast, its effects)
            if valid(pr) and CFG.GUN_NATIVE_IMPACT ~= false then
                local dx, dy, dz = land.X - start.X, land.Y - start.Y, land.Z - start.Z
                local dl = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
                local okI = pcall(function() pr:OnImpact(at, { X = dx / dl, Y = dy / dl, Z = dz / dl }, { X = -dx / dl, Y = -dy / dl, Z = -dz / dl }, nil) end)
                if okI then
                    if not flightLogged[label .. "imp"] then flightLogged[label .. "imp"] = true; wlog("Gun power %s: its own impact called", label) end
                    -- (its own hit doesn't always reach the person: a little mod damage on top for them)
                    if valid(target) and not onLand then pcall(hurt, target, (CFG.GUN_POWER_DAMAGE or 40) * 0.5 * (state.humanGunDmg or 1), pawn) end
                    return
                end
            end
            if onLand then pcall(onLand, at, target) else impact(at, pawn, n, target, pellets) end
        end
        addJob("gunShot", function()
            local t = os.clock() - t0
            if hiddenOrGone(pr) then
                if manual and not flightLogged[label .. "hit"] then flightLogged[label .. "hit"] = true; wlog("Gun power %s: the game's own hit went off", label) end
                return false
            end
            if not checked and t > 0.05 then
                checked = true
                local l = locOf(pr)
                manual = not (l and dist(l, start) > 8)
                if not flightLogged[label] then
                    flightLogged[label] = true
                    wlog("Gun power %s: the projectile %s", label, manual and "stood still, the mod flies it (sweeping)" or "flies by itself")
                end
            end
            if manual then
                local k = math.min(1, t / dur)
                local want = { X = start.X + (land.X - start.X) * k, Y = start.Y + (land.Y - start.Y) * k, Z = start.Z + (land.Z - start.Z) * k }
                pcall(function() pr:K2_SetActorLocation(want, CFG.GUN_SWEEP ~= false, {}, false) end)
                if hiddenOrGone(pr) then return false end
                -- blocked short of where it should be (it hit something that didn't set it off)
                local l = locOf(pr)
                if l and dist(l, want) > 40 then stuck = stuck + 1 else stuck = 0 end
                if k >= 1 or stuck >= 3 then
                    standIn(l or land)
                    destroy(pr)
                    return false
                end
            end
            return t < dur + 6
        end)
    end
    state.flyShot = flyShot
    -- THE BEAM GUNS (Robo-Prez's beam, Silhouette's purple beam): their projectile is a beam
    -- that the boss's gun normally holds open from its barrel to where it hits. Here it's held
    -- at the barrel and its beam ends are set every frame to the first thing on the aim line
    -- (re-aimed as you turn), for a second and a half; whoever stands in it is hurt, and its
    -- own hit goes off where it lands at the end. A glowing line of the beam's colour is drawn
    -- along it too (CFG.BEAM_OWN_LINE = false: the game's beam only).
    local KSLb = nil
    local function lineHit(a, b, ignore)
        KSLb = KSLb or StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        local out = nil
        pcall(function()
            local hit = {}
            local okT = KSLb:LineTraceSingle(OK.getWorld(), a, b, 0, false, ignore or {}, 0, hit, true,
                { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
            local hp = hit.ImpactPoint or hit.Location
            if okT and hp and type(hp.X) == "number" and (hp.X ~= 0 or hp.Y ~= 0) then out = { X = hp.X, Y = hp.Y, Z = hp.Z } end
        end)
        return out
    end
    local CUBE = "/Engine/BasicShapes/Cube.Cube"
    local function beamPiece(col, mesh, op, glow)
        local m = StaticFindObject(mesh)
        if not valid(m) then return nil end
        local a = spawnSphere({ X = 0, Y = 0, Z = -100000 }, 0.05, { R = col.R, G = col.G, B = col.B, A = 1, op = op or 0.85, glow = glow or CFG.BEAM_GLOW or 40, lines = 0.2 }, true)
        if valid(a) then
            pcall(function() a.StaticMeshComponent:SetStaticMesh(m) end)
            pcall(function() a.StaticMeshComponent:SetCastShadow(false) end)
        end
        return a
    end
    -- (a piece laid along from a to b: Z along the line, its width across)
    local function lay(a, p0, p1, wx, wy)
        if not valid(a) then return end
        local dx, dy, dz = p1.X - p0.X, p1.Y - p0.Y, p1.Z - p0.Z
        local d = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
        pcall(function()
            a:K2_SetActorLocationAndRotation({ X = (p0.X + p1.X) / 2, Y = (p0.Y + p1.Y) / 2, Z = (p0.Z + p1.Z) / 2 },
                { Pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy))) - 90, Yaw = math.deg(math.atan(dy, dx)), Roll = 0 }, false, {}, true)
            a:SetActorScale3D({ X = wx, Y = wy, Z = d / 100 })
        end)
    end
    local function beamShot(pr, start, to, pawn, n, col, reaim, twin, noHurt, endHurt)
        local label = n and niceName(n) or "beam"
        local secs = CFG.BEAM_SECONDS or 1.6
        local comps = {}
        for _, cp in ipairs({ "/Script/Engine.ParticleSystemComponent", "/Script/Niagara.NiagaraComponent" }) do
            local cc = StaticFindObject(cp)
            if valid(cc) then pcall(function()
                for _, c in ipairs(OK.arrayToList(pr:K2_GetComponentsByClass(cc))) do if valid(c) then comps[#comps + 1] = c end end
            end) end
        end
        if not flightLogged[label .. "beam"] then
            flightLogged[label .. "beam"] = true
            local names = {}
            for _, c in ipairs(comps) do
                local t = nil
                pcall(function() t = c.Template end)
                if not valid(t) then pcall(function() t = c:GetAsset() end) end
                names[#names + 1] = (OK.shortName(c) or "?") .. "=" .. (valid(t) and (OK.shortName(t) or "?") or "no effect")
            end
            wlog("Beam %s: %d effect part(s) on its shot: %s", label, #comps, table.concat(names, ", "))
        end
        for _, c in ipairs(comps) do pcall(function() c:Activate(true) end) end
        local line, line2, wave = nil, nil, nil
        col = col or { R = 1, G = 0.3, B = 0.1 }
        if CFG.BEAM_OWN_LINE ~= false then
            line = beamPiece(col, CYLINDER)
            -- (Robo-Prez's: two beams side by side, a red wave rippling between them)
            if twin and CFG.ROBO_TWIN_BEAM ~= false then
                line2 = beamPiece(col, CYLINDER)
                wave = beamPiece({ R = 1.0, G = 0.08, B = 0.05 }, CUBE, 0.45, CFG.ROBO_WAVE_GLOW or 25)
            end
        end
        local t0, hurtAt, sparkAt, last, checkAt, who = os.clock(), 0, 0, nil, 0, nil
        local checkAt2 = 0
        local SPARK = CFG.BEAM_SPARK_FX or "/Game/VFX/PFX/Gameplay/Weapons/PFX_Zap-o-Matic_hit_impact_01.PFX_Zap-o-Matic_hit_impact_01"
        addJob("beamShot", function()
            local now = os.clock()
            if reaim then local s2, t2 = reaim(); if s2 and t2 then start, to = s2, t2 end end
            -- (what it hits, 20 times a second: every frame cost up to 150 ms a second)
            local e = last
            if now >= checkAt or not e then
                checkAt = now + 0.05
                local ign = { pawn }
                if valid(pr) then ign[2] = pr end
                e = lineHit(start, to, ign) or to
                local w2, tHit, u = firstOnLine(start, e, pawn)
                who = w2
                if who and tHit then e = { X = start.X + u.X * tHit, Y = start.Y + u.Y * tHit, Z = start.Z + u.Z * tHit } end
            end
            last = e
            local dx, dy, dz = e.X - start.X, e.Y - start.Y, e.Z - start.Z
            local d = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
            local rot = { Pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy))), Yaw = math.deg(math.atan(dy, dx)), Roll = 0 }
            if valid(pr) then pcall(function() pr:K2_SetActorLocationAndRotation(start, rot, false, {}, true) end) end
            for _, c in ipairs(comps) do
                pcall(function() c:SetBeamSourcePoint(0, start, 0) end)
                pcall(function() c:SetBeamTargetPoint(0, e, 0) end)
                pcall(function() c:SetBeamEndPoint(0, e) end)
                for _, key in ipairs({ "BeamEnd", "Target", "BeamTarget", "TargetLocation", "End", "EndPoint" }) do
                    pcall(function() c:SetVectorParameter(FName(key), e) end)
                    pcall(function() c:SetNiagaraVariableVec3(key, e) end)
                    pcall(function() c:SetNiagaraVariableVec3("User." .. key, e) end)
                end
                pcall(function() c:SetFloatParameter(FName("BeamLength"), d) end)
            end
            local w = (CFG.BEAM_WIDTH or 14) / 100 * (0.85 + math.random() * 0.3)
            if valid(line2) then
                -- side by side, across the beam (level), meeting the ground apart too
                local gap = (CFG.ROBO_BEAM_GAP or 110)
                local sx, sy = -math.sin(math.rad(rot.Yaw)) * gap, math.cos(math.rad(rot.Yaw)) * gap
                lay(line, { X = start.X + sx, Y = start.Y + sy, Z = start.Z }, { X = e.X + sx * 0.6, Y = e.Y + sy * 0.6, Z = e.Z }, w, w)
                lay(line2, { X = start.X - sx, Y = start.Y - sy, Z = start.Z }, { X = e.X - sx * 0.6, Y = e.Y - sy * 0.6, Z = e.Z }, w, w)
                -- the wave: a thin sheet between them, rippling (its width and thickness flicker)
                local ripple = 0.75 + math.sin(now * 28) * 0.2 + math.random() * 0.1
                lay(wave, start, e, 0.02 + math.random() * 0.02, gap * 2 / 100 * 0.8 * ripple)
            else
                lay(line, start, e, w, w)
            end
            if now >= sparkAt then sparkAt = now + 0.2; pcall(playFx, SPARK, e, 1.2) end
            if who and now >= hurtAt and not noHurt then
                hurtAt = now + 0.15
                pcall(hurt, who, (CFG.BEAM_DPS or 220) * 0.15 * (state.humanGunDmg or 1), pawn)
            end
            -- (a beam from the saucer: everything where it lands is burned too - from up
            -- there the line check found nobody)
            if endHurt and now >= (checkAt2 or 0) then
                checkAt2 = now + 0.2
                local R = CFG.SAUCER_BEAM_BURN_RADIUS or 280
                for _, a in ipairs(npcList()) do
                    local al = valid(a) and OK.keyOf(a) ~= OK.keyOf(pawn) and locOf(a)
                    if al and dist(al, e) < R then pcall(hurt, a, (CFG.SAUCER_BEAM_DPS or 400) * 0.2, pawn) end
                end
                for _, v in ipairs(carList()) do
                    local vl = valid(v) and locOf(v)
                    if vl and dist(vl, e) < R + 150 then pcall(hurt, v, (CFG.SAUCER_BEAM_CAR_DPS or 600) * 0.2, pawn) end
                end
            end
            return now - t0 < ((noHurt or endHurt) and (CFG.SAUCER_BEAM_SECONDS or 1.5) or secs)
        end, function()
            destroy(line); destroy(line2); destroy(wave)
            if valid(pr) and last and CFG.GUN_NATIVE_IMPACT ~= false and not noHurt then
                local dx, dy, dz = last.X - start.X, last.Y - start.Y, last.Z - start.Z
                local dl = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
                pcall(function() pr:OnImpact(last, { X = dx / dl, Y = dy / dl, Z = dz / dl }, { X = -dx / dl, Y = -dy / dl, Z = -dz / dl }, nil) end)
            end
            OK.later(0.6, "beamGone" .. tostring(OK.keyOf(pr)), function() destroy(pr) end)
        end)
    end
    -- a person the mod armed fires their gun: its own projectile from their barrel at a point
    -- (Guns for people); false if that gun's shot isn't known
    state.shootAt = function(gunName, from, to, owner, weaponActor, target)
        local g = guns[gunName]
        if not g then return false end
        local cls = StaticFindObject(g.proj)
        if not valid(cls) and state.loadClass then cls = state.loadClass(g.proj) end
        if not valid(cls) then return false end
        local spd, lob = projSpeed(cls, g.proj), lobFor(gunName)
        local pellets = (g.pellets and g.pellets > 1 and g.pellets) or (isShotgun(gunName) and (CFG.NPC_SHOTGUN_PELLETS or 2)) or 1
        local spread = math.max(g.spread or 0, pellets > 1 and (CFG.SHOTGUN_SPREAD or 5) or (CFG.NPC_GUN_SPREAD or 2))
        state.gunSkipKey = OK.keyOf(owner)
        local fired = 0
        for _ = 1, pellets do
            local aimAt = spreadTo(from, to, spread)
            local ok, pr = pcall(fireProjectile, cls, from, aimAt, owner, spd, lob, { weapon = weaponActor, ignore = owner })
            if ok and pr then
                fired = fired + 1
                if state.gunSkipSet then pcall(function()
                    local root = pr:K2_GetRootComponent()
                    for _, a in pairs(state.gunSkipSet) do if valid(a) then root:IgnoreActorWhenMoving(a, true) end end
                end) end
                flyShot(pr, from, aimAt, spd, owner, gunName, pellets, nil, realDamage(gunName), target or false)
            end
        end
        state.gunSkipKey = nil
        local snd = g.sound or (state.gunFireSound and state.gunFireSound(gunName))
        if snd then pcall(playSound, snd, from, 0.8) end
        return fired > 0
    end
    state.gunNice = function(n) return niceName(n) end
    state.gunProjSpeed = function(cls, path) return projSpeed(cls, path) end
    -- opt (another body firing, Puppet): { aimPawn = the body (aim ignores it), origin = the
    -- gun actor or the body, clear = how far out the shot starts, owner = who gets the credit }
    local function fireGun(n, i, p, pc, pawn, pressed, held, opt)
        local g = guns[n]
        if not g then return end
        local now = os.clock()
        p.guns = p.guns or {}
        local W = p.guns[n]
        if not W then W = { shots = 0, burstLeft = 0, nextAt = 0 }; p.guns[n] = W end
        local label = niceName(n)
        p.powerLabel = string.format("%s  %d / %d", label, g.clip - W.shots, g.clip)
        p.powerLabelIdx = p.power
        if W.reloadUntil and now < W.reloadUntil then p.powerLabel = label .. "  reloading" end
        if not held then W.burstLeft = 0 return end
        if now < W.nextAt then return end
        if W.shots >= g.clip then
            W.shots = 0
            W.nextAt = now + g.reload
            W.reloadUntil = W.nextAt
            p.powerLabel = label .. "  reloading"
            if state.gunReloadSound then pcall(state.gunReloadSound, n, pawn, g.reload) end
            if state.handGunAnim then pcall(state.handGunAnim, i, "reload") end
            return
        end
        if W.burstLeft <= 0 then W.burstLeft = math.random(g.salvoMin, g.salvoMax) end
        if not valid(W.cls) then
            -- (loaded in the main menu; no loading inside a map)
            W.cls = StaticFindObject(g.proj)
            if not valid(W.cls) and state.loadClass then W.cls = state.loadClass(g.proj) end
            if not valid(W.cls) then
                wlog("P%d %s: its projectile isn't in memory (%s); it's loaded in the main menu next time", i, label, g.proj)
                if state.bankAdd then state.bankAdd(g.proj) end
                W.nextAt = now + 3
                return
            end
        end
        local start, to = aimLine(pc, opt and opt.aimPawn or pawn, opt and opt.origin, opt and opt.clear)
        if not start then return end
        -- (the gun in Crypto's hand: the shot leaves its barrel)
        if not opt and state.handGunMuzzle then
            local mz = state.handGunMuzzle(i)
            if mz then
                local dx, dy, dz = to.X - mz.X, to.Y - mz.Y, to.Z - mz.Z
                local dl = math.max(1, math.sqrt(dx * dx + dy * dy + dz * dz))
                local push = CFG.GUN_MUZZLE_PUSH or 45
                start = { X = mz.X + dx / dl * push, Y = mz.Y + dy / dl * push, Z = mz.Z + dz / dl * push }
            end
        end
        -- (locked on with LT: the human gun shoots at the locked target, at its middle)
        if not opt and CFG.GUN_SLOT_LOCKON == true then pcall(function()
            local tgt = nil
            for _, w in ipairs((weaponsOf(pawn))) do
                if valid(w) and not valid(tgt) then
                    pcall(function() tgt = w:GetCurrentLocketTarget() end)
                    if not valid(tgt) then pcall(function() tgt = w:GetFirstAutolockedTarget() end) end
                end
            end
            if valid(tgt) then
                local l = tgt:K2_GetActorLocation()
                to = { X = l.X, Y = l.Y, Z = l.Z + (CFG.GUN_LOCK_Z or 20) }
            end
        end) end
        local owner = opt and opt.owner or pawn
        state.gunSkipKey = opt and opt.aimPawn and OK.keyOf(opt.aimPawn) or nil
        -- (a shotgun whose burst is near-instant already fires its pellets that way)
        local burstIsPellets = g.salvoMin >= 3 and g.gap <= 0.05
        local pellets = g.pellets and g.pellets > 1 and g.pellets or ((isShotgun(n) and not burstIsPellets) and (CFG.SHOTGUN_PELLETS or 6) or 1)
        local spread = g.spread
        if (pellets > 1 or (isShotgun(n) and burstIsPellets)) and spread < 3 then spread = CFG.SHOTGUN_SPREAD or 5 end
        local spd, lob = projSpeed(W.cls, g.proj), lobFor(n)
        local fired = 0
        for _ = 1, pellets do
            local aimAt = spreadTo(start, to, spread)
            local ok, pr = pcall(fireProjectile, W.cls, start, aimAt, owner, spd, lob,
                { weapon = opt and opt.weaponActor, ignore = opt and opt.aimPawn or pawn })
            if ok and pr then
                fired = fired + 1
                -- (the trainer's "Damage: human guns" modifier: the shot's own damage numbers scaled)
                local mul = state.humanGunDmg or 1
                if mul ~= 1 then
                    local hit = {}
                    for _, f in ipairs({ "m_fDamage", "Damage", "m_fBaseDamage", "m_fDamageAmount", "m_fImpactDamage", "m_fRadialDamage", "BaseDamage" }) do
                        pcall(function() local v = pr[f]; if type(v) == "number" and v > 0 then pr[f] = v * mul; hit[#hit + 1] = f end end)
                    end
                    if not flightLogged[label .. "dmg"] then flightLogged[label .. "dmg"] = true
                        wlog("Human gun damage x%.2f on %s: %s", mul, label, #hit > 0 and table.concat(hit, ", ") or "no damage number on the shot (extra hits only)") end
                end
                local lethal = (not opt and state.humanGunReal == true) and realDamage(n) or nil
                if g.realBeam and CFG.BEAM_REAL ~= false then
                    local aimP, org, clr = opt and opt.aimPawn or pawn, opt and opt.origin, opt and opt.clear
                    beamShot(pr, start, aimAt, owner, n, (opt and opt.beamCol) or g.beamCol, function() return aimLine(pc, aimP, org, clr) end, g.twin, opt and opt.noHurt, opt and opt.endHurt)
                else
                    flyShot(pr, start, aimAt, spd, owner, n, pellets, nil, lethal)
                end
            end
        end
        state.gunSkipKey = nil
        local snd = g.sound or (state.gunFireSound and state.gunFireSound(n))
        if snd then pcall(playSound, snd, start, 0.9) end
        if not W.logged then W.logged = true; wlog("P%d %s: %d of %d shot(s) out (speed %.0f)", i, label, fired, pellets, spd) end
        -- (the trainer's infinite ammo: a bottomless clip for Crypto's human guns)
        local ia = state.trAmmo or "Off"
        local bottomless = not opt and (ia == "On" or ia == "Both players" or ia == "All players" or ia == ("Player " .. i .. " only"))
        if not bottomless then W.shots = W.shots + 1 end
        if state.handGunAnim then pcall(state.handGunAnim, i, "shoot") end
        W.burstLeft = W.burstLeft - 1
        -- between bursts a short pause, like the enemy's own rhythm
        W.nextAt = now + ((W.burstLeft > 0) and g.gap or math.max(g.gap * 3, 0.35))
    end
    state.gunFire = fireGun

    -- THE GUN IN CRYPTO'S HAND (TEST): while an enemy gun power is picked on the wheel, Crypto
    -- holds that gun's own model (from the enemies' weapon blueprints) in his right hand, his
    -- own gun hidden, and the shots leave its barrel. His own gun stays equipped underneath,
    -- so his arms aim the way they always do. CFG.HAND_GUNS = false turns it off.
    local HAND_MESH = {   -- (name fragment -> /Game/Meshes/Weapons/<mesh>)
        { "AlienTechPistol", "majestic_pistol" }, { "AlienTechRifle", "Majestic_rifle" },
        { "Tommy", "Thompson_M1A1_skeletal_mesh" }, { "MajesticRevolver", "revolver_skeletal_mesh" },
        { "Shotgun_Cop", "Policeman_Shotgun_skeletal_mesh" }, { "ShotgunCop", "Policeman_Shotgun_skeletal_mesh" },
        { "Shotgun", "double_barrel_shotgun" }, { "SemiAutoRifle", "M1_Garand_skeletal_mesh" },
        { "ArmyRifle", "M1_Garand_skeletal_mesh" }, { "Rifle", "M1_Garand_skeletal_mesh" },
        { "HomingMissile", "Bazooka_skeletal_mesh" }, { "Bazooka", "Bazooka_skeletal_mesh" },
        { "Pistol", "revolver_skeletal_mesh" }, { "Revolver", "revolver_skeletal_mesh" },
        { "AtomizerBeam", "SilhouetteGun" },
    }
    local function spawnModel(mesh, at)
        local isStatic = false
        pcall(function() isStatic = mesh:GetClass():GetFName():ToString() == "StaticMesh" end)
        local cls = isStatic and "/Script/Engine.StaticMeshActor" or "/Script/Engine.SkeletalMeshActor"
        local a = OK.getWorld():SpawnActor(StaticFindObject(cls), at, { Pitch = 0, Yaw = 0, Roll = 0 })
        if not valid(a) then return nil end
        local c = isStatic and a.StaticMeshComponent or a.SkeletalMeshComponent
        pcall(function() c:SetMobility(2) end)
        if isStatic then pcall(function() c:SetStaticMesh(mesh) end) else pcall(function() c:SetSkeletalMesh(mesh, true) end) end
        pcall(function() c:SetCollisionEnabled(0) end)
        pcall(function() a:SetActorEnableCollision(false) end)
        return a, c
    end
    local function meshPathFor(n)
        for _, e in ipairs(HAND_MESH) do
            if n:find(e[1], 1, true) then return "/Game/Meshes/Weapons/" .. e[2] .. "." .. e[2] end
        end
        return nil
    end
    for _, e in ipairs(HAND_MESH) do if state.bankAdd then state.bankAdd("/Game/Meshes/Weapons/" .. e[2] .. "." .. e[2]) end end
    state.handMeshFor = meshPathFor
    pcall(function() if state.rebuildGunPowers then state.rebuildGunPowers() end end)
    -- their firing sounds (the enemies' guns play these from their blueprints)
    local FIRE_SOUND = {
        { "AlienTech", "s_weap_majestic_pistol_shoot_cue" }, { "Shotgun", "s_weap_shotgun_cue" },
        { "Tommy", "s_weap_rifle_cue" }, { "Rifle", "s_weap_rifle_cue" }, { "Revolver", "s_weap_pistol_cue" },
        { "Pistol", "s_weap_pistol_cue" }, { "HomingMissile", "s_weap_powersuit_granate_launch_cue" },
    }
    for _, e in ipairs(FIRE_SOUND) do if state.bankAdd then state.bankAdd("/Game/Audio/Cues/Weapon/NPC/" .. e[2] .. "." .. e[2]) end end
    state.gunFireSound = function(n)
        for _, e in ipairs(FIRE_SOUND) do if n:find(e[1], 1, true) then return "/Game/Audio/Cues/Weapon/NPC/" .. e[2] .. "." .. e[2] end end
        return nil
    end
    -- (Crypto's skeleton: r_hand_item_01_01SHJntSocket is the hand's item point, the right way
    -- round for a held thing; ik_gun_r_hand held them backwards)
    local HAND_SOCKETS = { "r_hand_item_01_01SHJntSocket", "r_hand_item_01_01SHJnt", "weapon_r", "Weapon_R", "WeaponSocket_R", "RightHandSocket", "hand_r_weapon" }
    local handSock = nil
    local function namesOf(sk)
        local names = {}
        pcall(function()
            for _, nm in ipairs(sk:GetAllSocketNames() or {}) do
                local str = nm
                pcall(function() str = nm:ToString() end)
                pcall(function() if type(str) ~= "string" then str = nm:get():ToString() end end)
                if type(str) == "string" then names[#names + 1] = str end
            end
        end)
        return names
    end
    local function handSocketOf(mesh)
        if handSock then return handSock end
        for _, sn in ipairs(CFG.HAND_GUN_SOCKETS or HAND_SOCKETS) do
            local ok, has = pcall(function() return mesh:DoesSocketExist(FName(sn)) end)
            if ok and has then handSock = sn; wlog("Hand guns: Crypto's hand socket is %s", sn) return sn end
        end
        -- (none of the usual names: his skeleton's own, a right-hand weapon socket, else the
        -- right hand bone; the gun sat at his feet on a name that doesn't exist)
        local names = namesOf(mesh)
        local best, score = nil, 0
        for _, nm in ipairs(names) do
            local l = nm:lower()
            local right = l:find("_r_", 1, true) or l:find("_r$") or l:find("^r_") or l:find("right", 1, true) or l:find("_rt", 1, true)
            local sc = 0
            if l:find("weapon", 1, true) or l:find("gun", 1, true) then sc = sc + 4 end
            if l:find("hand", 1, true) or l:find("wrist", 1, true) or l:find("palm", 1, true) then sc = sc + 3 end
            if right then sc = sc + 2 end
            if l:find("left", 1, true) or l:find("_l_", 1, true) or l:find("_l$") then sc = sc - 5 end
            if l:find("finger", 1, true) or l:find("thumb", 1, true) or l:find("index", 1, true) then sc = sc - 2 end
            if sc > score then best, score = nm, sc end
        end
        local shown = {}
        for _, nm in ipairs(names) do
            local l = nm:lower()
            if l:find("hand", 1, true) or l:find("weapon", 1, true) or l:find("wrist", 1, true) or l:find("gun", 1, true) then shown[#shown + 1] = nm end
        end
        wlog("Hand guns: Crypto's hand point %s (of %d names; hand / weapon ones: %s)", tostring(best), #names, table.concat(shown, ", "))
        handSock = best or "hand_r"
        return handSock
    end
    local function muzzleSocketOf(sk)
        local names = {}
        pcall(function()
            for _, nm in ipairs(sk:GetAllSocketNames() or {}) do
                local str = nm
                pcall(function() str = nm:ToString() end)
                pcall(function() if type(str) ~= "string" then str = nm:get():ToString() end end)
                if type(str) == "string" then names[#names + 1] = str end
            end
        end)
        for _, str in ipairs(names) do if str:lower():find("muzzle", 1, true) then return str, names end end
        for _, str in ipairs(names) do if str:lower():find("barrel", 1, true) or str:lower():find("fire", 1, true) then return str, names end end
        return nil, names
    end
    local hand = {}   -- [slot] = { actor, sk, gun, muzzle, hidden = { weapon actors } }
    -- The guns' own animations (the Majestic rifle opening up and spinning as it fires, the
    -- shotgun's pump, a reload): the soldiers' guns play them on the gun model when they shoot.
    -- Each gun's animations are found once, the first time the gun's in Crypto's hand and they
    -- are loaded (by its skeleton, among every animation the game has loaded), written to
    -- gun_anims.txt and loaded in the main menu from then on. Played on the gun in his hand.
    local GA_FILE = "ue4ss/Mods/OverkillCoop/gun_anims.txt"
    local gunAnims = {}
    pcall(function()
        local f = io.open(GA_FILE, "r")
        if not f then return end
        for line in f:lines() do
            local g, k, pth = line:match("^(%S+)%s+(%S+)%s+(/%S+)")
            if g then gunAnims[g] = gunAnims[g] or {}; gunAnims[g][k] = pth; if state.bankAdd then state.bankAdd(pth) end end
        end
        f:close()
    end)
    local function saveGunAnims()
        local f = io.open(GA_FILE, "w")
        if not f then return end
        for g, t in pairs(gunAnims) do for k, pth in pairs(t) do f:write(g .. " " .. k .. " " .. pth .. "\n") end end
        f:close()
    end
    local searched = {}
    local function findGunAnims(gunName, sk)
        if gunAnims[gunName] and gunAnims[gunName].shoot then return end
        if searched[gunName] and os.clock() - searched[gunName] < 45 then return end
        searched[gunName] = os.clock()
        local skel = nil
        pcall(function() skel = sk.SkeletalMesh.Skeleton end)
        if not valid(skel) then return end
        local sk0 = OK.keyOf(skel)
        local found = gunAnims[gunName] or {}
        for _, an in ipairs(FindAllOf("AnimSequence") or {}) do
            local okS, s2 = pcall(function() return an.Skeleton end)
            if okS and valid(s2) and OK.keyOf(s2) == sk0 then
                local nm = (OK.shortName(an) or ""):lower()
                local full = nil
                pcall(function() full = tostring(an:GetFullName()):match("^%S+%s+(/%S+)$") end)
                if full then
                    local kind = (nm:find("reload") and "reload") or ((nm:find("shoot") or nm:find("fire") or nm:find("open")) and "shoot") or (nm:find("spin") and "spin") or nil
                    if kind and not found[kind] then found[kind] = full end
                end
            end
        end
        if next(found) then
            gunAnims[gunName] = found
            saveGunAnims()
            local l = {}
            for k, v in pairs(found) do l[#l + 1] = k .. " " .. (v:match("[^/]+$") or v) end
            wlog("Hand guns: %s's own animations: %s", gunName, table.concat(l, ", "))
        elseif not state.gunAnimNone then
            state.gunAnimNone = {}
        end
        if not next(found) and not (state.gunAnimNone or {})[gunName] then
            state.gunAnimNone = state.gunAnimNone or {}
            state.gunAnimNone[gunName] = true
            wlog("Hand guns: %s has no animations loaded yet (they load with the soldiers who carry it)", gunName)
        end
    end
    -- (the spin stops a moment after the last shot; the gun is left as the shot leaves it)
    OK.addTickJob("handGunSpinStop", 0.1, function()
        local now = os.clock()
        for _, h in pairs(hand) do
            if h.animWhat == "spin" and now - (h.lastShot or 0) > (CFG.HAND_GUN_SPIN_STOP or 0.45) then
                h.animWhat = nil
                local t = gunAnims[h.gun]
                local sh = t and t.shoot and StaticFindObject(t.shoot)
                if valid(h.sk) then pcall(function() if valid(sh) then h.sk:PlayAnimation(sh, false) else h.sk:Stop() end end) end
                if valid(h.sk2) then pcall(function() if valid(sh) then h.sk2:PlayAnimation(sh, false) else h.sk2:Stop() end end) end
            end
        end
    end)
    -- What makes a soldier's gun open AND spin at once, and its charge-up glow: the gun on a
    -- soldier is driven by its own animation blueprint (which mixes the pieces) and has its
    -- own effects. Written to the log once per gun kind, from a soldier's gun in the world:
    -- its model's animation blueprint and that blueprint's settings (on / off and numbers), and
    -- every effect on the gun. With that, the gun in Crypto's hand can be driven the same way.
    local gunLooked = {}
    state.gunLookAtSoldiers = function(gunName)
        if gunLooked[gunName] == true then return end
        if gunLooked[gunName] and os.clock() - gunLooked[gunName] < 10 then return end
        gunLooked[gunName] = os.clock()
        local ws = FindAllOf(gunName .. "_C") or {}
        local w = nil
        for _, x in ipairs(ws) do
            local own = nil
            pcall(function() own = x:GetOwner() end)
            if valid(x) and valid(own) and not OK.nameOf(own):find("Player", 1, true) then w = x break end
        end
        if not w then return end
        gunLooked[gunName] = true
        local lines = {}
        -- (the game hands the list back as its own array: read item by item)
        -- (every component of that kind in the world whose owner is this gun: the game's own
        -- component list came back empty twice)
        local wk = OK.keyOf(w)
        local function compsOf(cls)
            local out = {}
            for _, c in ipairs(FindAllOf(cls:match("[^.]+$")) or {}) do
                local o = nil
                pcall(function() o = c:GetOwner() end)
                if valid(c) and valid(o) and OK.keyOf(o) == wk then out[#out + 1] = c end
            end
            return out
        end
        -- the gun's own settings (on / off, numbers, and what it links to: its effects, sounds
        -- and animations for the charge-up live here)
        pcall(function()
            local props = {}
            local cls = w:GetClass()
            local guard = 0
            while cls and valid(cls) and guard < 6 do
                guard = guard + 1
                cls:ForEachProperty(function(prop)
                    local okF, full = pcall(function() return tostring(prop:GetFullName()) end)
                    local kind = okF and full:match("^(%S+)") or ""
                    local nm = prop:GetFName():ToString()
                    if kind == "BoolProperty" or kind == "FloatProperty" or kind == "IntProperty" or kind == "ByteProperty" or kind == "EnumProperty" then
                        local okV, v = pcall(function() return w[nm] end)
                        props[#props + 1] = nm .. "=" .. tostring(okV and v or "?")
                    elseif kind == "ObjectProperty" or kind == "ClassProperty" then
                        local okV, v = pcall(function() return w[nm] end)
                        if okV and valid(v) then props[#props + 1] = nm .. "=" .. (OK.shortName(v) or "?") end
                    end
                end)
                local okS, sup = pcall(function() return cls:GetSuperStruct() end)
                cls = okS and valid(sup) and sup or nil
                if cls and OK.nameOf(cls):find("/Script/Engine.", 1, true) then cls = nil end
            end
            lines[#lines + 1] = "the gun's settings: " .. table.concat(props, ", ")
        end)
        pcall(function()
            for _, c in ipairs(compsOf("/Script/Engine.SkeletalMeshComponent")) do
                local ac, ai = "-", nil
                pcall(function() ac = OK.shortName(c.AnimClass) or "-" end)
                pcall(function() ai = c:GetAnimInstance() end)
                lines[#lines + 1] = string.format("model %s: animation blueprint %s, running %s", OK.shortName(c.SkeletalMesh) or "?", ac, valid(ai) and (OK.shortName(ai) or "?") or "none")
                if valid(ai) then
                    local props = {}
                    pcall(function()
                        local cls = ai:GetClass()
                        cls:ForEachProperty(function(prop)
                            local okF, full = pcall(function() return tostring(prop:GetFullName()) end)
                            local kind = okF and full:match("^(%S+)") or ""
                            if kind == "BoolProperty" or kind == "FloatProperty" or kind == "IntProperty" or kind == "ByteProperty" or kind == "EnumProperty" then
                                local nm = prop:GetFName():ToString()
                                local okV, v = pcall(function() return ai[nm] end)
                                props[#props + 1] = nm .. "=" .. tostring(okV and v or "?")
                            end
                        end)
                    end)
                    lines[#lines + 1] = "  its settings: " .. table.concat(props, ", ")
                end
            end
        end)
        for _, cn in ipairs({ "/Script/Engine.ParticleSystemComponent", "/Script/Niagara.NiagaraComponent", "/Script/Engine.AudioComponent" }) do
            pcall(function()
                for _, c in ipairs(compsOf(cn)) do
                    local tpl = "-"
                    pcall(function() tpl = OK.shortName(c.Template) or OK.shortName(c.Asset) or OK.shortName(c.Sound) or "-" end)
                    local act = false
                    pcall(function() act = c:IsActive() end)
                    lines[#lines + 1] = string.format("effect %s (%s): %s%s", OK.shortName(c) or "?", cn:match("[^.]+$"), tpl, act and " [on]" or "")
                end
            end)
        end
        wlog("Hand guns: how a soldier's %s works: %s", gunName, table.concat(lines, " | "))
    end
    -- what = "shoot" or "reload": played on the gun in that player's hand
    state.handGunAnim = function(i, what)
        if CFG.HAND_GUN_ANIMS == false then return end
        local h = hand[i]
        if not (h and valid(h.sk)) then return end
        findGunAnims(h.gun, h.sk)
        if state.gunLookAtSoldiers then pcall(state.gunLookAtSoldiers, h.gun) end
        local t = gunAnims[h.gun]
        local now = os.clock()
        if what == "shoot" then h.lastShot = now end
        -- (guns with a spin, like the Majestic ones: the shot opens it up, then while the
        -- trigger keeps firing it spins, round and round, until the shooting stops)
        if what == "shoot" and t and t.spin and (h.animWhat == "spin" or (h.animWhat == "shoot" and h.animUntil and now >= h.animUntil)) then
            if h.animWhat ~= "spin" then
                local sp = StaticFindObject(t.spin)
                if valid(sp) and pcall(function() h.sk:PlayAnimation(sp, true) end) then
                    h.animWhat = "spin"
                    if valid(h.sk2) then pcall(function() h.sk2:PlayAnimation(sp, true) end) end
                end
            end
            return
        end
        local pth = t and (t[what] or (what == "shoot" and t.spin))
        if not pth then return end
        local an = StaticFindObject(pth)
        if not valid(an) then return end
        -- (a shot while the last shot's animation still runs: it's let run, not restarted)
        if what == "shoot" and h.animUntil and now < h.animUntil and h.animWhat == "shoot" then return end
        local okP = pcall(function() h.sk:PlayAnimation(an, false) end)
        if okP then
            local len = 0.4
            pcall(function() len = an.SequenceLength or len end)
            h.animUntil, h.animWhat = now + math.max(0.1, len * 0.8), what
            if valid(h.sk2) then pcall(function() h.sk2:PlayAnimation(an, false) end) end
        end
    end
    local function dropHandGun(i)
        local h = hand[i]
        hand[i] = nil
        if not h then return end
        if valid(h.actor) then pcall(function() h.actor:K2_DestroyActor() end) end
        if valid(h.actor2) then pcall(function() h.actor2:K2_DestroyActor() end) end
        -- (only the gun he has in hand comes back: all four came back, all held at once)
        local cur = nil
        if valid(h.pawn) then local _, c = weaponsOf(h.pawn); cur = c end
        for _, w in ipairs(h.hidden or {}) do
            if valid(w) then
                local mine = valid(cur) and OK.keyOf(w) == OK.keyOf(cur)
                if mine or not valid(cur) then pcall(function() w:SetActorHiddenInGame(false) end) end
            end
        end
    end
    -- the human gun held the way Crypto holds his own: fixed onto his own (hidden) gun, so it
    -- goes where his two-handed hold and aim put it; its barrel lined up with his gun's
    local function weaponAxisYaw(w)
        local yaw = 0
        pcall(function()
            local m = w.Mesh or w.SkeletalMesh or w:K2_GetRootComponent()
            local muz = muzzleSocketOf(m)
            if not muz then return end
            local t = m:GetSocketTransform(FName(muz), 2).Translation
            if math.abs(t.Y) > math.abs(t.X) then yaw = t.Y > 0 and 90 or -90 else yaw = t.X >= 0 and 0 or 180 end
        end)
        return yaw
    end
    local function holdOnWeapon(h)
        if CFG.HAND_GUN_ON_WEAPON == false or not valid(h.pawn) then return false end
        -- (attached already: only looked at again twice a second, for a gun change)
        if h.onWeapon and os.clock() < (h.weaponCheckAt or 0) then return true end
        h.weaponCheckAt = os.clock() + 0.5
        local _, cur = weaponsOf(h.pawn)
        if not valid(cur) then return false end
        local k = OK.keyOf(cur)
        if h.onWeapon == k then return true end
        local root = nil
        pcall(function() root = cur.Mesh or cur:K2_GetRootComponent() end)
        if not valid(root) then return false end
        local wy = weaponAxisYaw(cur)
        local rel = { Pitch = 0, Yaw = wy - (h.fwdYaw or 0), Roll = 0 }
        local off = CFG.HAND_GUN_ON_WEAPON_OFFSET or { X = 0, Y = 0, Z = 0 }
        local ok = pcall(function()
            h.actor:K2_AttachToComponent(root, FName("None"), 2, 2, 2, false)
            h.actor:K2_SetActorRelativeLocation(off, false, {}, true)
            h.actor:K2_SetActorRelativeRotation(rel, false, {}, true)
        end)
        if valid(h.actor2) then pcall(function()
            h.actor2:K2_AttachToComponent(root, FName("None"), 2, 2, 2, false)
            h.actor2:K2_SetActorRelativeLocation({ X = off.X, Y = off.Y - 18, Z = off.Z }, false, {}, true)
            h.actor2:K2_SetActorRelativeRotation(rel, false, {}, true)
        end) end
        if ok then
            h.onWeapon = k
            if not state.onWeaponLogged then state.onWeaponLogged = true; wlog("Hand guns: held on Crypto's own %s (its barrel %.0f, the gun's %.0f)", OK.shortName(cur:GetClass()), wy, h.fwdYaw or 0) end
        end
        return ok
    end
    state.handGunMuzzle = function(i)
        local h = hand[i]
        if not (h and valid(h.sk)) then return nil end
        local skUse = h.sk
        if valid(h.sk2) then h.flip = not h.flip; if h.flip then skUse = h.sk2 end end
        local ok, l = pcall(function() return skUse:GetSocketLocation(FName(h.muzzle or "None")) end)
        if ok and l and type(l.X) == "number" and h.muzzle then return { X = l.X, Y = l.Y, Z = l.Z } end
        -- (no muzzle socket: the far end of the model)
        local okB, o, e = pcall(function()
            local oo, ee, rr = {}, {}, {}
            StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetComponentBounds(h.sk, oo, ee, rr)
            return oo, ee
        end)
        if okB and o and o.X then
            local fwd = nil
            pcall(function() fwd = h.sk:GetForwardVector() end)
            local len = math.max(e.X or 0, e.Y or 0, e.Z or 0)
            if fwd then return { X = o.X + fwd.X * len, Y = o.Y + fwd.Y * len, Z = o.Z + fwd.Z * len } end
            return { X = o.X, Y = o.Y, Z = o.Z }
        end
        return nil
    end
    OK.onWorldChange(function() hand = {} end)

    -- THE GUN PICTURES: each gun's model photographed once (a scene capture far above the
    -- map that sees only that model, its plain colours, no lighting needed) into a small
    -- picture the wheel shows. Made the first time the wheel shows that gun on a map.
    local previews = {}
    OK.onWorldChange(function() previews = {} end)
    -- (the game's additive UI material: the black around the gun disappears, the gun glows
    -- like the HUD's own icons; its picture parameter's name read from the material itself)
    local UI_MAT = "/Game/UI/Materials/Basic/M_UI_AdditiveBasic.M_UI_AdditiveBasic"
    if state.bankAdd then state.bankAdd(UI_MAT) end
    local uiParams = nil
    local uiMids = {}
    OK.onWorldChange(function() uiMids = {} end)
    state.gunUiBrush = function(rt)
        if not valid(rt) or CFG.GUN_UI_MATERIAL == false then return nil end
        local k = OK.keyOf(rt)
        if uiMids[k] and valid(uiMids[k]) then return uiMids[k] end
        local mat = StaticFindObject(UI_MAT)
        if not valid(mat) then return nil end
        if not uiParams then
            uiParams = { tex = {}, vec = {} }
            for cls, list in pairs({ MaterialExpressionTextureSampleParameter2D = uiParams.tex, MaterialExpressionTextureObjectParameter = uiParams.tex, MaterialExpressionVectorParameter = uiParams.vec }) do
                pcall(function()
                    for _, ex in ipairs(FindAllOf(cls) or {}) do
                        if valid(ex) and OK.nameOf(ex):find("M_UI_AdditiveBasic", 1, true) then
                            pcall(function() list[#list + 1] = ex.ParameterName:ToString() end)
                            pcall(function()
                                local d = ex.DefaultValue
                                wlog("Gun pictures: UI material %s default %.2f/%.2f/%.2f/%.2f", ex.ParameterName:ToString(), d.R, d.G, d.B, d.A)
                            end)
                        end
                    end
                end)
            end
            wlog("Gun pictures: UI material pictures %s, colours %s", table.concat(uiParams.tex, ","), table.concat(uiParams.vec, ","))
        end
        local mid = nil
        local kml = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary")
        pcall(function() mid = kml:CreateDynamicMaterialInstance(OK.getWorld(), mat) end)
        if not valid(mid) then pcall(function() mid = kml:CreateDynamicMaterialInstance(OK.getWorld(), mat, FName("None")) end) end
        if not valid(mid) then return nil end
        if state.keepObj then pcall(state.keepObj, mid) end
        local names = #uiParams.tex > 0 and uiParams.tex or { "Texture", "Tex", "Icon", "Image" }
        for _, pn in ipairs(names) do pcall(function() mid:SetTextureParameterValue(FName(pn), rt) end) end
        for _, vn in ipairs(uiParams.vec) do pcall(function() mid:SetVectorParameterValue(FName(vn), CFG.GUN_UI_TINT or { R = 1, G = 1, B = 1, A = 1 }) end) end
        uiMids[k] = mid
        state.gunMidKeys = state.gunMidKeys or {}
        state.gunMidKeys[OK.keyOf(mid)] = true
        return mid
    end
    -- put a gun picture in an image: through the material when there is one
    state.gunSetImage = function(img, rt)
        if not (valid(img) and valid(rt)) then return end
        local mid = state.gunUiBrush and state.gunUiBrush(rt)
        local want = mid or rt
        local cur = nil
        pcall(function() cur = img.Brush.ResourceObject end)
        if valid(cur) and OK.keyOf(cur) == OK.keyOf(want) then return end
        if mid then pcall(function() img:SetBrushFromMaterial(mid) end) else pcall(function() img:SetBrushResourceObject(rt) end) end
        pcall(function() img:SetColorAndOpacity({ R = 1, G = 1, B = 1, A = 1 }) end)
    end
    state.gunPreview = function(n)
        if CFG.GUN_PREVIEW == false then return nil end
        local pv = previews[n]
        -- (only once the photo has been taken: before that it showed as a white box)
        if pv then return (pv.ready and pv.rt) or nil end
        local path = meshPathFor(n)
        local mesh = path and StaticFindObject(path)
        if not valid(mesh) then return nil end
        previews[n] = { rt = false }
        local ok, err = pcall(function()
            local world = OK.getWorld()
            local krl = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
            -- (this engine's call takes 5 values: no mipmap flag)
            local rt = krl:CreateRenderTarget2D(world, 384, 192, 2, CFG.GUN_PREVIEW_BG or { R = 0.02, G = 0.05, B = 0.08, A = 1 })
            if not valid(rt) then error("no picture") end
            if state.keepObj then pcall(state.keepObj, rt) end
            -- (the photo is already in display colours: the picture is marked so, or it was read
            -- as plain light values and every colour came out pale and washed, as under a lamp)
            -- (off: marking it so turned the pictures white)
            if CFG.GUN_PREVIEW_SRGB == true then
                pcall(function() rt.bForceLinearGamma = false end)
                pcall(function() rt.SRGB = true end)
                pcall(function() rt.TargetGamma = 2.2 end)
                pcall(function() rt:UpdateResourceImmediate(true) end)
                if not state.gunSrgbLogged then
                    state.gunSrgbLogged = true
                    local a1, a2 = nil, nil
                    pcall(function() a1 = rt.SRGB; a2 = rt.bForceLinearGamma end)
                    wlog("Gun pictures: display colours %s (sRGB %s, linear %s)", a1 == true and "on" or "not taken", tostring(a1), tostring(a2))
                end
            end
            local at = { X = 0, Y = 0, Z = 180000 + math.random(0, 2000) }
            local ma, sk = spawnModel(mesh, at)
            if not ma then error("no model") end
            -- (side on: a gun whose barrel runs along its Y was photographed end-on)
            pcall(function()
                local muz = muzzleSocketOf(sk)
                if not muz then return end
                local t = sk:GetSocketTransform(FName(muz), 2).Translation
                if math.abs(t.Y) > math.abs(t.X) then ma:K2_SetActorRotation({ Pitch = 0, Yaw = t.Y > 0 and -90 or 90, Roll = 0 }, false) end
            end)
            -- (how far back to stand: by the model's size)
            local ext = 40
            pcall(function()
                local o, e, r = {}, {}, {}
                StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetComponentBounds(sk, o, e, r)
                ext = math.max(e.X or 0, e.Y or 0, e.Z or 0, 10)
                at = { X = o.X or at.X, Y = o.Y or at.Y, Z = o.Z or at.Z }
            end)
            local dist = ext * (CFG.GUN_PREVIEW_DIST or 3.4)
            -- (from a little above, looking down: below the horizon nothing is drawn (black, which
            -- is see-through on the HUD); above it the sky is blue, which was the light half.
            -- Looking up filled the whole picture with sky)
            local pit = math.rad(CFG.GUN_PREVIEW_PITCH or 0)
            local ca = world:SpawnActor(StaticFindObject("/Script/Engine.SceneCapture2D"),
                { X = at.X, Y = at.Y - dist * math.cos(pit), Z = at.Z - dist * math.sin(pit) }, { Pitch = math.deg(pit), Yaw = 90, Roll = 0 })
            local cc = ca.CaptureComponent2D
            cc.TextureTarget = rt
            -- (the gun's own surface colours, no lighting and no sky: nothing is drawn behind it,
            -- so the background is black, which is see-through on the HUD)
            cc.CaptureSource = CFG.GUN_PREVIEW_SOURCE or 7
            -- (a fixed brightness: left to adapt, the picture went solid white)
            pcall(function()
                local pp = cc.PostProcessSettings
                pp.bOverride_AutoExposureMinBrightness = true; pp.AutoExposureMinBrightness = CFG.GUN_PREVIEW_EXPOSURE or 1.0
                pp.bOverride_AutoExposureMaxBrightness = true; pp.AutoExposureMaxBrightness = CFG.GUN_PREVIEW_EXPOSURE or 1.0
                cc.PostProcessSettings = pp
                cc.PostProcessBlendWeight = 1
            end)
            -- (less glare, richer colour: they came out pale, as if under a bright lamp)
            pcall(function()
                local pp = cc.PostProcessSettings
                local sat = CFG.GUN_PREVIEW_SATURATION or 1.4
                local con = CFG.GUN_PREVIEW_CONTRAST or 1.15
                pcall(function() pp.bOverride_AutoExposureBias = true; pp.AutoExposureBias = CFG.GUN_PREVIEW_BIAS or 0 end)
                pcall(function() pp.bOverride_ColorSaturation = true; pp.ColorSaturation = { X = sat, Y = sat, Z = sat, W = 1 } end)
                pcall(function() pp.bOverride_ColorContrast = true; pp.ColorContrast = { X = con, Y = con, Z = con, W = 1 } end)
                pcall(function() pp.bOverride_BloomIntensity = true; pp.BloomIntensity = 0 end)
                pcall(function() pp.bOverride_VignetteIntensity = true; pp.VignetteIntensity = 0 end)
                cc.PostProcessSettings = pp
            end)
            -- (no sky, atmosphere or fog behind the gun: the horizon's glow was the light bottom
            -- half of the picture; the picture is added on, so pure black behind is see-through)
            if CFG.GUN_PREVIEW_NO_SKY ~= false then
                local flags = {}
                for _, fl in ipairs(CFG.GUN_PREVIEW_OFF_FLAGS or { "Atmosphere", "AtmosphericFog", "Fog", "VolumetricFog", "Bloom", "LensFlares" }) do
                    flags[#flags + 1] = { ShowFlagName = fl, Enabled = false }
                end
                local okF, errF = pcall(function() cc.ShowFlagSettings = flags end)
                local n2 = -1
                pcall(function() n2 = cc.ShowFlagSettings:GetArrayNum() end)
                if not state.gunFlagsLogged then
                    state.gunFlagsLogged = true
                    wlog("Gun pictures: sky and fog off for the photo: %s (%d settings)", okF and "set" or tostring(errF), n2)
                end
            end
            cc.PrimitiveRenderMode = 2           -- only what's on its list
            cc.bCaptureEveryFrame = false
            cc.bCaptureOnMovement = false
            cc.FOVAngle = CFG.GUN_PREVIEW_FOV or 40
            cc:ShowOnlyActorComponents(ma)   -- (one value in this engine)
            -- (a black wall behind the gun: the light bottom half was the horizon's haze, which
            -- the sky and fog switches didn't take away; black is see-through on the HUD)
            local wall = nil
            if CFG.GUN_PREVIEW_WALL == true then   -- (off: a second actor on the show-only list replaced the gun's)
                pcall(function()
                    local cube = StaticFindObject("/Engine/BasicShapes/Cube.Cube")
                    wall = valid(cube) and spawnMeshActor({ X = at.X, Y = at.Y + ext * 2.5, Z = at.Z }, cube) or nil
                    if not wall then return end
                    wall:SetActorScale3D({ X = ext * 0.6, Y = 0.05, Z = ext * 0.6 })
                    local smc = wall.StaticMeshComponent
                    smc:SetCollisionEnabled(0)
                    smc:SetCastShadow(false)
                    local mid = smc:CreateDynamicMaterialInstance(0, StaticFindObject(SHAPE_MAT))
                    mid:SetVectorParameterValue(FName("Color"), { R = 0, G = 0, B = 0, A = 1 })
                    cc:ShowOnlyActorComponents(wall)
                end)
            end
            -- (what's shown: a second picture, a solid card the photo is added onto, so the
            -- photo's own see-through values can't hide it)
            local card = krl:CreateRenderTarget2D(world, 384, 192, 2, CFG.GUN_PREVIEW_BG or { R = 0.02, G = 0.05, B = 0.08, A = 1 })
            if state.keepObj and valid(card) then pcall(state.keepObj, card) end
            previews[n].rt = (CFG.GUN_PREVIEW_CARD == true and valid(card)) and card or rt
            OK.later(0.3, "gunPreviewShoot", function() pcall(function() cc.bCaptureEveryFrame = true end) end)
            OK.later(0.9, "gunPreviewShoot2", function() pcall(function() cc:CaptureScene(); cc.bCaptureEveryFrame = false end) end)
            OK.later(1.2, "gunPreviewCard", function()
                if previews[n] then previews[n].ready = true end
                -- (a look at the photo: its middle and a corner, colour and see-through)
                local px = {}
                for _, xy in ipairs({ { 192, 96 }, { 4, 4 }, { 192, 180 }, { 192, 8 }, { 380, 100 } }) do
                    pcall(function()
                        local c = krl:ReadRenderTargetPixel(OK.getWorld(), rt, xy[1], xy[2])
                        px[#px + 1] = string.format("(%d,%d)=%d/%d/%d a%d", xy[1], xy[2], c.R, c.G, c.B, c.A)
                    end)
                end
                local how = "not tried"
                if valid(card) and CFG.GUN_PREVIEW_CARD == true then
                    local okC, errC = pcall(function()
                        local cv, sz, ctx = {}, {}, {}
                        krl:BeginDrawCanvasToRenderTarget(OK.getWorld(), card, cv, sz, ctx)
                        local canvas = cv
                        if type(cv) == "table" then for _, v in pairs(cv) do canvas = v end end
                        canvas:K2_DrawTexture(rt, { X = 0, Y = 0 }, { X = 384, Y = 192 }, { X = 0, Y = 0 }, { X = 1, Y = 1 },
                            { R = 1, G = 1, B = 1, A = 1 }, 3, 0, { X = 0.5, Y = 0.5 })   -- (3: added on)
                        krl:EndDrawCanvasToRenderTarget(OK.getWorld(), ctx)
                    end)
                    how = okC and "added onto the card" or ("card failed: " .. tostring(errC))
                    if not okC then previews[n].rt = rt end
                end
                wlog("Gun picture %s: photo %s; %s", n, table.concat(px, " "), how)
            end)
            OK.later(1.8, "gunPreviewTidy", function()
                pcall(function() ca:K2_DestroyActor() end)
                pcall(function() ma:K2_DestroyActor() end)
                if wall then pcall(function() wall:K2_DestroyActor() end) end
            end)
        end)
        if not state.gunPreviewLogged then state.gunPreviewLogged = true; wlog("Gun pictures: %s", ok and "made" or ("couldn't be made: " .. tostring(err))) end
        return nil   -- (ready in a moment: the photo is still being taken)
    end

    -- per player: a player with a human gun picked has their own gun's shots stopped, the
    -- others' guns work as normal (the shared switch-off is only used when every player has
    -- one picked); and their arms come up to aim while they fire it
    state.gunSlotStopOwn = function(i, pawn)
        pcall(function()
            local wc = pawn.m_pWeaponComponent
            if valid(wc) then wc:StopShooting() end
        end)
        pcall(function()
            for _, w in ipairs((weaponsOf(pawn))) do
                if valid(w) then pcall(function() w:StopFire() end); pcall(function() w:OnStopFire() end) end
            end
        end)
    end
    state.gunSlotAim = function(pawn, on)
        pcall(function()
            if on then
                pawn.m_bPlayerIsADS = true
                pawn.m_fStopAimDownSightTimer = 0
            else pawn.m_bPlayerIsADS = false end
        end)
        -- (his own gun, hidden, told it's aiming: his arms come up the way they do with it)
        pcall(function()
            for _, w in ipairs((weaponsOf(pawn))) do
                if valid(w) then pcall(function() w:SetAiming(on and true or false, 0.4) end) end
            end
        end)
    end

    -- Turning guard: after firing a human gun, Crypto could stay "aiming" (his hidden gun, the
    -- ADS flag, and the movement's turn-to-controller switch left off) and kept it after going
    -- back to the alien guns. While nothing is held, all three are put back to normal.
    ;(function()
        local fixed = {}
        OK.addTickJob("turnGuard", 0.25, function()
            if CFG.TURN_GUARD == false or state.turnGuardOff then return end
            for i, pc in ipairs(controllers()) do
                local pawn = getPawn(pc)
                if valid(pawn) and onFoot(pawn) and not (state.puppetBusy and state.puppetBusy(i))
                   and not (state.dsIsDown and state.dsIsDown(i)) and not (P[i] and P[i].grapple) then
                    local held = kbDown(pc, "Gamepad_LeftTrigger") or kbDown(pc, "RightMouseButton")
                        or kbDown(pc, "Gamepad_RightTrigger") or kbDown(pc, "LeftMouseButton")
                    if held then
                        -- (the log line waits its 20 s either way)
                    else
                        local did = {}
                        pcall(function() if pawn.m_bPlayerIsADS then pawn.m_bPlayerIsADS = false; did[#did + 1] = "aim-down-sights" end end)
                        pcall(function()
                            for _, w in ipairs((weaponsOf(pawn))) do
                                local aiming = false
                                pcall(function() aiming = w.m_bIsAiming == true end)
                                if aiming then pcall(function() w:SetAiming(false, 0.2) end); did[#did + 1] = "gun aiming" end
                            end
                        end)
                        -- (the body faces where it walks again, the camera free to swing round it,
                        -- as Player 2's does: the game only turns this back on through its own
                        -- end-of-aiming, which never ran when the aiming was cleared by the mod.
                        -- Its turn-to-controller switch is left alone: forcing that made it worse)
                        if not (state.pkHolding and state.pkHolding[i]) then
                            pcall(function()
                                local cm = pawn.CharacterMovement
                                if cm.bOrientRotationToMovement ~= true then
                                    cm.bOrientRotationToMovement = true
                                    did[#did + 1] = "facing where it walks"
                                end
                            end)
                        end
                        if #did > 0 and os.clock() >= (fixed[i] or 0) then
                            fixed[i] = os.clock() + 20
                            wlog("P%d: turning put back to normal (%s were left on)", i, table.concat(did, ", "))
                        end
                    end
                end
            end
        end)
    end)()

    -- THE GUN SLOT: the picked enemy gun fires on RT (P1 also the left mouse button); the
    -- game's own fire is switched off while any player has one picked (in the on-foot control
    -- schemes, the way LT's lock-on is: its RT patterns need RT held for hours)
    state.gunSlotLabel = function(p)
        local n = p.gunPick
        local g = n and guns[n]
        if not g then return "" end
        local W = p.guns and p.guns[n]
        local label = state.gunNice and state.gunNice(n) or n
        if W and W.reloadUntil and os.clock() < W.reloadUntil then return label .. "  reloading" end
        return string.format("%s  %d / %d", label, g.clip - ((W and W.shots) or 0), g.clip)
    end
    local RT_KEYS = { Gamepad_RightTrigger = true, Gamepad_RightTriggerAxis = true, LeftMouseButton = true }
    local rtGate = { moved = {}, logged = {}, at = 0, want = nil }
    local function rtSet(sc, take)
        local k = OK.keyOf(sc)
        if take then
            if rtGate.moved[k] then return end
            local moved, info = {}, {}
            pcall(function()
                sc.m_aInputActionMaps:ForEach(function(_, me)
                    local m = me:get()
                    local n = "(unnamed)"
                    pcall(function() local v = OK.shortName(m.m_pInputActionInfo); if v and v ~= "" then n = v end end)
                    local ln = n:lower()
                    if not (ln:find("fire", 1, true) or ln:find("shoot", 1, true) or ln:find("attack", 1, true)) then return end
                    pcall(function()
                        m.m_aInputPatterns:ForEach(function(_, pe)
                            pe:get().m_aInputPatternsElements:ForEach(function(_, ee)
                                local el = ee:get()
                                local k1 = el.m_oKey.KeyName:ToString()
                                local k2 = el.m_oKeySecondary.KeyName:ToString()
                                if RT_KEYS[k1] or RT_KEYS[k2] then
                                    moved[#moved + 1] = { el = el, t0 = el.m_fMinTime }
                                    info[#info + 1] = n
                                    el.m_fMinTime = 100000.0
                                end
                            end)
                        end)
                    end)
                end)
            end)
            rtGate.moved[k] = { sc = sc, list = moved }
            if not rtGate.logged[k] then
                rtGate.logged[k] = true
                wlog("Gun slot: the game's own fire %s in %s (%s)", #moved > 0 and "switched off" or "not found", OK.shortName(sc), table.concat(info, ", "))
            end
        else
            local e = rtGate.moved[k]
            if not e then return end
            for _, mv in ipairs(e.list) do pcall(function() mv.el.m_fMinTime = mv.t0 end) end
            rtGate.moved[k] = nil
        end
    end
    OK.addTickJob("gunSlotGate", 0.25, function()
        local want, anyWithout = false, false
        for i, pc in ipairs(controllers()) do
            if valid(pc) then
                if P[i] and P[i].gunPick then want = true else anyWithout = true end
            end
        end
        -- (a player without a human gun keeps RT: the others' own guns are stopped one by one)
        if anyWithout then want = false end
        if want == rtGate.want and os.clock() < rtGate.at then return end
        -- (swapped only with every trigger up)
        for _, pc in ipairs(controllers()) do
            if valid(pc) and (kbDown(pc, "Gamepad_RightTrigger") or kbDown(pc, "LeftMouseButton")) then return end
        end
        rtGate.want, rtGate.at = want, os.clock() + 2.0
        pcall(function()
            for _, sc in ipairs(FindAllOf("BFGInputScheme") or {}) do
                if valid(sc) then
                    local n = OK.shortName(sc) or ""
                    rtSet(sc, want and n:find("Focus", 1, true) ~= nil and not n:find("UFO", 1, true))
                end
            end
        end)
        for k, e in pairs(rtGate.moved) do if not valid(e.sc) then rtGate.moved[k] = nil end end
    end)
    -- (nobody has a human gun picked or is still aiming one: the gun jobs have nothing to do)
    local function gunsAway()
        for _, p in pairs(P) do if p.gunPick or p.gunAiming then return false end end
        return true
    end
    OK.addTickJob("gunSlotFire", 0.0, function()
        for i, pc in ipairs(controllers()) do
            local p = P[i]
            -- (the human gun put away mid-shot: his aim let go)
            if p and p.gunAiming and not p.gunPick then
                if valid(p.gunAiming) and state.gunSlotAim then state.gunSlotAim(p.gunAiming, false) end
                p.gunAiming, p.gunRtWas = nil, nil
            end
            if p and p.gunPick and guns[p.gunPick] then
                local pawn = getPawn(pc)
                if valid(pawn) and onFoot(pawn) and not p.overlay and not state.trainerOpen
                    and not (state.puppetBusy and state.puppetBusy(i)) and not (state.wheelInSaucer and state.wheelInSaucer(pc)) then
                    local held = kbDown(pc, "Gamepad_RightTrigger") or (i == 1 and kbDown(pc, "LeftMouseButton"))
                    local pressed = held and not p.gunRtWas
                    p.gunRtWas = held
                    if held then
                        if not rtGate.want and state.gunSlotStopOwn then state.gunSlotStopOwn(i, pawn) end
                        if state.gunSlotAim then state.gunSlotAim(pawn, true) end
                        p.gunAiming = pawn
                    elseif p.gunAiming then
                        if state.gunSlotAim then state.gunSlotAim(pawn, false) end
                        p.gunAiming = nil
                        p.gunAimOffUntil = os.clock() + 2
                    elseif not kbDown(pc, "Gamepad_LeftTrigger") and not kbDown(pc, "RightMouseButton") then
                        -- (a human gun out, neither trigger held: never left "aiming"; he walked
                        -- backwards, turned to the camera, after the Xbox button mid-shot)
                        pcall(function() if pawn.m_bPlayerIsADS then pawn.m_bPlayerIsADS = false end end)
                        -- (his hidden gun could stay "aiming" too, and he couldn't turn till another
                        -- gun was picked: told it isn't, once a second while nothing's held)
                        if os.clock() >= (p.gunAimClearAt or 0) and state.gunSlotAim then
                            p.gunAimClearAt = os.clock() + 1.0
                            pcall(function()
                                for _, w in ipairs((weaponsOf(pawn))) do
                                    local aiming = false
                                    pcall(function() aiming = w.m_bIsAiming == true end)
                                    if aiming then pcall(function() w:SetAiming(false, 0.2) end) end
                                end
                            end)
                        end
                    end
                    -- (its own label: the power panel's line is the LT power's)
                    local pl, pli = p.powerLabel, p.powerLabelIdx
                    pcall(fireGun, p.gunPick, i, p, pc, pawn, pressed, held)
                    p.powerLabel, p.powerLabelIdx = pl, pli
                end
            end
        end
    end, function() return gunsAway() end)
    -- THE GAME'S OWN WEAPON SLOT shows the human gun: its picture in the big weapon icon
    -- (tinted the HUD's cyan), its rounds left in the ammo number, the percent hidden. Put back
    -- as it was when the gun is put away. The guns are their own thing, not powers.
    local slotHud = {}   -- [slot] = { img, oldRes, oldTint, pct, pctVis, shownKey }
    local function hudSlotOf(pc)
        for _, hud in ipairs(OK.hudWidgetsOf(pc)) do
            local slotW = subObj(hud, "BPW_UI_Slot_Weapon")
            if slotW then return slotW end
        end
        return nil
    end
    local function restoreSlot(i)
        local h = slotHud[i]
        slotHud[i] = nil
        if not h then return end
        if valid(h.img) and h.oldRes then pcall(function() h.img:SetBrushResourceObject(h.oldRes) end) end
        if valid(h.img) and h.oldTint then pcall(function() h.img:SetColorAndOpacity(h.oldTint) end) end
        if valid(h.pct) and h.pctVis then pcall(function() h.pct:SetVisibility(h.pctVis) end) end
        if valid(h.pct) and h.pctText and h.pctName then pcall(function() h.pct:SetText(FText(h.pctText)) end); h.pctName = nil end
        if valid(h.pct) and h.pctSize0 then pcall(function() local f = h.pct.Font; f.Size = h.pctSize0; h.pct:SetFont(f) end) end
        if valid(h.zap) and h.zapVis then pcall(function() h.zap:SetVisibility(h.zapVis) end) end
        -- (every icon that got a gun picture: its own picture back)
        local list = (state.gunTouched or {})[i] or {}
        local function putBack(final)
            for _, e in pairs(list) do
                if valid(e.w) then
                    local cur = nil
                    pcall(function() cur = e.w.Brush.ResourceObject end)
                    local ours = valid(cur) and state.gunMidKeys and state.gunMidKeys[OK.keyOf(cur)]
                    local stale = e.res and state.gunMidKeys and state.gunMidKeys[OK.keyOf(e.res)]
                    if (ours or not final) and e.res and not stale then pcall(function() e.w:SetBrushResourceObject(e.res) end) end
                    if e.tint then pcall(function() e.w:SetColorAndOpacity(e.tint) end) end
                    if final and ours then
                        wlog("Gun slot HUD: an icon still showed a gun picture after putting back (%s)", stale and "its own picture was lost" or "set again")
                    end
                end
            end
        end
        putBack(false)
        -- (looked at again a moment later: on the pad the gun picture stayed till a key was hit)
        for _, t in ipairs({ 0.3, 1.0 }) do OK.later(t, "gunIconBack" .. i .. t, function() putBack(true) end) end
        if state.gunTouched then state.gunTouched[i] = nil end
        for _, b in pairs(h.big or {}) do
            if valid(b.w) then
                if b.res then pcall(function() b.w:SetBrushResourceObject(b.res) end) end
                if b.tint then pcall(function() b.w:SetColorAndOpacity(b.tint) end) end
            end
        end
        -- (the game redraws its own icon and ammo on the next weapon change; nudged now)
        pcall(function()
            local slotW = h.slotW
            if valid(slotW) then
                local live = subObj(slotW, "m_pActiveSlot")
                if live then slotW:SetActiveSlot(live) end
            end
        end)
    end
    OK.onWorldChange(function() slotHud = {} end)
    -- the human guns' reticles (the prototype crosshairs: 3 for most, 17 for Majestic's,
    -- 18 for the rocket launcher), at where the shot will land; Crypto's own crosshair and its
    -- cyan lock-on brackets hidden meanwhile
    local RET = { default = "Crosshair_GRD_Disintegrator", majestic = "PSI_Marker", rocket = "SHOOT_Marker" }
    local function reticleFor(n)
        -- (Silhouette's atomizers: prototype 10; Majestic's revolver and Tommy gun: 3)
        if n:find("Atomizer", 1, true) then return CFG.GUN_RETICLE_ATOMIZER or "Crosshair_UFO_Death_Ray" end
        if n:find("MajesticRevolver", 1, true) or n:find("TommyGun", 1, true) then return CFG.GUN_RETICLE or RET.default end
        if n:find("Majestic", 1, true) then return CFG.GUN_RETICLE_MAJESTIC or RET.majestic end
        if n:find("Homing", 1, true) or n:find("Bazooka", 1, true) or n:find("Rocket", 1, true) then return CFG.GUN_RETICLE_ROCKET or RET.rocket end
        return CFG.GUN_RETICLE or RET.default
    end
    local retShown, xhHidden = {}, {}
    OK.addTickJob("gunSlotReticle", CFG.GUN_RETICLE_EVERY or 0.033, function()
        for i, pc in ipairs(controllers()) do
            local p = P[i]
            local pawn = getPawn(pc)
            local on = CFG.GUN_RETICLES ~= false and p and p.gunPick and valid(pawn) and onFoot(pawn) and not p.overlay
                and not state.freecamOn   -- (none in the free camera)
                and not (state.puppetBusy and state.puppetBusy(i)) and state.texMarkerAt and state.aimHit
                -- (only with the game's HUD: none in cutscenes, or before the HUD has come up)
                and (CFG.GUN_RETICLE_WITH_HUD == false or ((p.gameHudAt == nil or p.gameHudReady == true) and not (state.inCutscene and state.inCutscene(pc))))
            local want = on and reticleFor(p.gunPick) or nil
            if retShown[i] and retShown[i] ~= want then
                if state.texMarkerHide then pcall(state.texMarkerHide, "gunRet" .. i) end
                retShown[i] = nil
            end
            if want then
                local at, d2 = state.aimHit(pc, pawn, 20000)
                if not at and d2 then
                    local cl = nil
                    pcall(function() cl = pc.PlayerCameraManager:GetCameraLocation() end)
                    if cl then at = { X = cl.X + d2.X * 8000, Y = cl.Y + d2.Y * 8000, Z = cl.Z + d2.Z * 8000 } end
                end
                if at then pcall(state.texMarkerAt, "gunRet" .. i, pc, want, at, CFG.GUN_RETICLE_SIZE or 56, nil); retShown[i] = want end
            end
            -- Crypto's own crosshair (and its lock-on brackets) see-through while a human gun is out
            local hide = on and true or false
            if hide or xhHidden[i] then
                for _, w in ipairs(valid(pawn) and (weaponsOf(pawn)) or {}) do
                    pcall(function()
                        local xh = w.m_CrosshairInstance
                        if valid(xh) then
                            if hide then
                                if xh:GetRenderOpacity() > 0 then xh:SetRenderOpacity(0) end
                                if xh:GetVisibility() ~= 2 then xh:SetVisibility(2) end
                            else xh:SetRenderOpacity(1.0); xh:SetVisibility(4) end
                        end
                    end)
                end
                -- (and the HUD's three-star crosshair with its lock-on brackets)
                pcall(function()
                    -- (the list looked up every 2 s: looking every frame cost a lot)
                    if os.clock() >= (state.xh3At or 0) then state.xh3At = os.clock() + 2; state.xh3List = FindAllOf("BPW_UI_3StarCrosshair_C") or {} end
                    for _, cw in ipairs(state.xh3List or {}) do if valid(cw) then
                        local mine = false
                        pcall(function() mine = OK.keyOf(cw:GetOwningPlayer()) == OK.keyOf(pc) end)
                        if mine then
                            if hide then if cw:GetVisibility() ~= 2 then cw:SetVisibility(2) end
                            else if cw:GetVisibility() ~= 4 then cw:SetVisibility(4) end end
                        end
                    end end
                end)
                -- (and every other Crypto crosshair this player owns - the copies the mod makes for
                -- Players 2-4's lock-on brackets too: Player 3 kept the cyan corners with a human gun)
                pcall(function()
                    if os.clock() >= (state.xhAllAt or 0) then
                        state.xhAllAt = os.clock() + 2
                        local l = {}
                        for _, uw in ipairs(FindAllOf("UserWidget") or {}) do
                            local n = valid(uw) and OK.shortName(uw) or ""
                            if n:find("BPW_Crosshair_", 1, true) then l[#l + 1] = uw end
                        end
                        state.xhAllList = l
                    end
                    state.xhDimmed = state.xhDimmed or {}
                    local pk = OK.keyOf(pc)
                    for _, cw in ipairs(state.xhAllList or {}) do if valid(cw) then
                        local ck = OK.keyOf(cw)
                        local mine = false
                        pcall(function() mine = OK.keyOf(cw:GetOwningPlayer()) == pk end)
                        if mine and hide then
                            if state.xhDimmed[ck] == nil then state.xhDimmed[ck] = cw:GetRenderOpacity() end
                            if cw:GetRenderOpacity() > 0 then cw:SetRenderOpacity(0) end
                        elseif mine and state.xhDimmed[ck] ~= nil then
                            cw:SetRenderOpacity(state.xhDimmed[ck])
                            state.xhDimmed[ck] = nil
                        end
                    end end
                end)
                xhHidden[i] = hide or nil
            end
        end
    end, function() return gunsAway() and next(retShown) == nil and next(xhHidden) == nil end)
    OK.onWorldChange(function() retShown, xhHidden = {}, {} end)
    -- (is a human gun out for this controller? the lock-on bracket copies ask, so the cyan
    -- Crypto reticle goes away for Players 2-4 too)
    state.humanGunOutFor = function(pc)
        local k = OK.keyOf(pc)
        for i, c in ipairs(controllers()) do if OK.keyOf(c) == k then return P[i] ~= nil and P[i].gunPick ~= nil end end
        return false
    end
    OK.addTickJob("gunSlotHud", 0.0, function()   -- (every frame: another player's weapon switch rebuilt this HUD's icon and it blinked)
        if CFG.GUN_SLOT_HUD == false then return end
        for i, pc in ipairs(controllers()) do
            local p = P[i]
            local pawn = getPawn(pc)
            local on = p and p.gunPick and guns[p.gunPick] and valid(pawn) and onFoot(pawn) and not (state.puppetBusy and state.puppetBusy(i))
            if not on then
                if slotHud[i] then restoreSlot(i) end
            else
                local slotW = hudSlotOf(pc)
                if slotW then
                    local h = slotHud[i]
                    -- (compared by address: two looks at the same widget aren't equal in Lua, so
                    -- this was redone every tick)
                    if not h or OK.keyOf(h.slotW) ~= OK.keyOf(slotW) then
                        if h then restoreSlot(i) end
                        h = { slotW = slotW }
                        local live = subObj(slotW, "m_pActiveSlot")
                        h.img = live and subObj(live, "Image_Icon")
                        h.zap = live and subObj(live, "Overlay_ZapOMatic")
                        h.ammo = subObj(slotW, "T_Ammo")
                        h.pct = subObj(slotW, "TextBlock_Percent")
                        if h.img then
                            pcall(function() h.oldRes = h.img.Brush.ResourceObject end)
                            pcall(function() local c = h.img.ColorAndOpacity; h.oldTint = { R = c.R, G = c.G, B = c.B, A = c.A } end)
                        end
                        if h.pct then pcall(function() h.pctVis = h.pct:GetVisibility(); h.pctText = h.pct:GetText():ToString() end) end
                        if h.zap then pcall(function() h.zapVis = h.zap:GetVisibility() end) end
                        slotHud[i] = h
                        if not state.gunHudLogged then
                            state.gunHudLogged = true
                            wlog("Gun slot HUD: icon %s, ammo %s, percent %s", h.img and "found" or "not found", h.ammo and "found" or "not found", h.pct and "found" or "not found")
                        end
                    end
                    -- the icon on screen: SB_ActiveSlot's widget (a new one at each weapon switch)
                    pcall(function()
                        local sb = subObj(slotW, "SB_ActiveSlot")
                        local shown = sb and sb:GetChildAt(0)
                        local img = valid(shown) and subObj(shown, "Image_Icon") or nil
                        if img and not (h.img and OK.keyOf(h.img) == OK.keyOf(img)) then
                            if valid(h.img) and h.oldRes then pcall(function() h.img:SetBrushResourceObject(h.oldRes) end) end
                            if valid(h.img) and h.oldTint then pcall(function() h.img:SetColorAndOpacity(h.oldTint) end) end
                            h.img = img
                            h.oldRes, h.oldTint = nil, nil
                            pcall(function() h.oldRes = img.Brush.ResourceObject end)
                            pcall(function() local c = img.ColorAndOpacity; h.oldTint = { R = c.R, G = c.G, B = c.B, A = c.A } end)
                            if not state.gunShownLogged then state.gunShownLogged = true; wlog("Gun slot HUD: the icon on screen is %s", OK.nameOf(shown)) end
                        end
                    end)
                    -- the picture (made once per gun), re-applied whenever the game redraws
                    if h.img then
                        local rt = state.gunPreview and state.gunPreview(p.gunPick)
                        if rt then
                            -- every icon given a gun picture remembered with its own picture, all
                            -- put back when the human gun goes away (one kept the rocket launcher)
                            h.touched = h.touched or {}
                            local ik = OK.keyOf(h.img)
                            if ik and not h.touched[ik] then
                                local e = { w = h.img }
                                pcall(function() e.res = h.img.Brush.ResourceObject end)
                                pcall(function() local c = h.img.ColorAndOpacity; e.tint = { R = c.R, G = c.G, B = c.B, A = c.A } end)
                                state.gunTouched = state.gunTouched or {}
                                state.gunTouched[i] = state.gunTouched[i] or {}
                                if not state.gunTouched[i][ik] then state.gunTouched[i][ik] = e end
                                h.touched[ik] = true
                            end
                            state.gunSetImage(h.img, rt)
                        end
                    end
                    -- the BIG weapon icon (what shows on screen): one panel per weapon, the shown
                    -- one's picture swapped for the gun's
                    if CFG.GUN_BIG_ICON ~= false then pcall(function()
                        local rt = state.gunPreview and state.gunPreview(p.gunPick)
                        if not rt then return end
                        h.big = h.big or {}
                        if not state.gunBigVisLogged then
                            state.gunBigVisLogged = true
                            local vs = {}
                            pcall(function() slotW.BigWeaponIconCanvasPanels:ForEach(function(_, e)
                                local pn = e:get()
                                vs[#vs + 1] = (OK.nameOf(pn):match("([%w_]+)$") or "?") .. "=" .. tostring(pn:GetVisibility())
                            end) end)
                            wlog("Gun slot HUD: big icon panels: %s", #vs > 0 and table.concat(vs, " ") or "none")
                        end
                        slotW.BigWeaponIconCanvasPanels:ForEach(function(_, e)
                            local pan = e:get()
                            if not valid(pan) then return end
                            local v = pan:GetVisibility()
                            if v == 1 or v == 2 then return end
                            -- (every picture inside, however deep; the tree logged once)
                            local pkey = OK.keyOf(pan)
                            h.bigFound = h.bigFound or {}
                            local found, tree = h.bigFound[pkey], {}
                            local function walk(w, depth)
                                if not valid(w) or depth > 5 then return end
                                local cn = OK.nameOf(w:GetClass()):match("([%w_]+)$") or "?"
                                tree[#tree + 1] = string.rep(".", depth) .. (OK.nameOf(w):match("([%w_]+)$") or "?") .. "(" .. cn .. ")"
                                if cn == "Image" then found[#found + 1] = w end
                                pcall(function()
                                    for k = 0, w:GetChildrenCount() - 1 do walk(w:GetChildAt(k), depth + 1) end
                                end)
                                pcall(function() local root = w.WidgetTree.RootWidget; if valid(root) then walk(root, depth + 1) end end)
                            end
                            if not found then found = {}; walk(pan, 0); h.bigFound[pkey] = found end
                            if #tree > 0 and not state.gunBigTreeLogged then state.gunBigTreeLogged = true; wlog("Gun slot HUD: big icon panel: %s", table.concat(tree, " ")) end
                            for _, ch in ipairs(found) do
                                if valid(ch) and not (OK.nameOf(ch):lower():find("scanline") or OK.nameOf(ch):lower():find("glow") or OK.nameOf(ch):lower():find("bg")) then
                                    local key = OK.keyOf(ch)
                                    if not h.big[key] then
                                        local old = nil
                                        pcall(function() old = ch.Brush.ResourceObject end)
                                        local c0 = nil
                                        pcall(function() local c = ch.ColorAndOpacity; c0 = { R = c.R, G = c.G, B = c.B, A = c.A } end)
                                        h.big[key] = { w = ch, res = old, tint = c0 }
                                        if not state.gunBigLogged then state.gunBigLogged = true; wlog("Gun slot HUD: big icon %s in %s", OK.nameOf(ch), OK.nameOf(pan)) end
                                    end
                                    local cur = ch.Brush.ResourceObject
                                    if not (valid(cur) and OK.keyOf(cur) == OK.keyOf(rt)) then
                                        ch:SetBrushResourceObject(rt)
                                        ch:SetColorAndOpacity({ R = 1, G = 1, B = 1, A = 1 })
                                    end
                                    return
                                end
                            end
                        end)
                    end) end
                    -- (the icon may sit inside the Zap-O-Matic's overlay: left showing unless asked)
                    if h.zap and CFG.GUN_HIDE_ZAP_OVERLAY == true then pcall(function() if h.zap:GetVisibility() ~= 1 then h.zap:SetVisibility(1) end end) end
                    -- (once: the icon widget's own tree, each part's visibility, and what the icon
                    -- holds after the gun picture went in: the picture never showed on the HUD)
                    if h.img and not state.gunHudTreeLogged and os.clock() - (h.at or os.clock()) >= 0 then
                        h.treeAt = h.treeAt or (os.clock() + 1.5)
                        if os.clock() >= h.treeAt then
                            state.gunHudTreeLogged = true
                            local tree = {}
                            local function walk(w, d)
                                if not valid(w) or d > 6 then return end
                                local vis, op = "?", "?"
                                pcall(function() vis = tostring(w:GetVisibility()) end)
                                pcall(function() op = string.format("%.2f", w:GetRenderOpacity()) end)
                                tree[#tree + 1] = string.rep(".", d) .. (OK.nameOf(w):match("([%w_]+)$") or "?") .. "(" .. (OK.nameOf(w:GetClass()):match("([%w_]+)$") or "?") .. " v" .. vis .. " o" .. op .. ")"
                                pcall(function() for k = 0, w:GetChildrenCount() - 1 do walk(w:GetChildAt(k), d + 1) end end)
                                pcall(function() local r = w.WidgetTree.RootWidget; if valid(r) then walk(r, d + 1) end end)
                            end
                            pcall(function() walk(subObj(slotW, "SB_ActiveSlot"), 0) end)
                            local res = "?"
                            pcall(function() res = OK.nameOf(h.img.Brush.ResourceObject) end)
                            local bs = "?"
                            pcall(function() local z = h.img.Brush.ImageSize; bs = string.format("%.0fx%.0f", z.X, z.Y) end)
                            wlog("Gun slot HUD tree: %s | icon holds %s, size %s", table.concat(tree, " "), res, bs)
                        end
                    end
                    -- the gun's name where the charge percent goes (in case the picture doesn't show)
                    if h.pct then pcall(function()
                        local nm = (state.gunNice and state.gunNice(p.gunPick)) or p.gunPick
                        if CFG.GUN_HUD_NAME == false then
                            if h.pct:GetVisibility() ~= 1 then h.pct:SetVisibility(1) end
                        else
                            if h.pct:GetVisibility() ~= 4 then h.pct:SetVisibility(4) end
                            if h.pctName ~= nm or h.pct:GetText():ToString() ~= nm then h.pct:SetText(FText(nm)); h.pctName = nm end
                            -- (small: it sits beside the picture now)
                            if not h.pctSized then
                                h.pctSized = true
                                pcall(function()
                                    local f = h.pct.Font
                                    h.pctSize0 = f.Size
                                    f.Size = CFG.GUN_HUD_NAME_SIZE or 16
                                    h.pct:SetFont(f)
                                end)
                            end
                        end
                    end) end
                    -- the rounds left (the game writes its own gun's ammo here every so often)
                    if h.ammo then
                        local g = guns[p.gunPick]
                        local W = p.guns and p.guns[p.gunPick]
                        local txt
                        if W and W.reloadUntil and os.clock() < W.reloadUntil then txt = "--"
                        else txt = tostring(g.clip - ((W and W.shots) or 0)) end
                        pcall(function()
                            local cur = h.ammo:GetText():ToString()
                            if cur ~= txt then h.ammo:SetText(FText(txt)) end
                        end)
                        pcall(function() if h.ammo:GetVisibility() == 1 or h.ammo:GetVisibility() == 2 then h.ammo:SetVisibility(4) end end)
                    end
                end
            end
        end
    end, function() return gunsAway() and next(slotHud) == nil end)
    -- every frame: the held gun points where its player aims (low and forward when not firing)
    OK.addTickJob("handGunAim", 0.0, function()
        for i, h in pairs(hand) do
            if valid(h.actor) and valid(h.pc) and valid(h.pawn) and holdOnWeapon(h) then
                -- (on his own gun: it moves with his hold. Aiming (LT) or firing: turned to where
                -- he aims too, his hold didn't lift it far enough)
                local aiming = (P[i] and P[i].gunRtWas) or kbDown(h.pc, "Gamepad_LeftTrigger") or kbDown(h.pc, "RightMouseButton")
                if aiming and CFG.HAND_GUN_AIM_TURN ~= false then
                    pcall(function()
                        local cr = h.pc.PlayerCameraManager:GetCameraRotation()
                        -- (toward where the shot will land, from the gun itself: the camera's own
                        -- angle looks down on him from above, and the gun pointed at the ground)
                        local yaw, pitch = cr.Yaw, cr.Pitch
                        if state.aimHit then
                            local at = state.aimHit(h.pc, h.pawn, 20000)
                            local gl = h.actor:K2_GetActorLocation()
                            if at and gl then
                                local dx, dy, dz = at.X - gl.X, at.Y - gl.Y, at.Z - gl.Z
                                yaw = math.deg(math.atan(dy, dx))
                                pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy)))
                            end
                        end
                        local r = { Pitch = pitch - (h.fwdPitch or 0), Yaw = yaw - (h.fwdYaw or 0), Roll = 0 }
                        h.actor:K2_SetActorRotation(r, false)
                        if valid(h.actor2) then h.actor2:K2_SetActorRotation(r, false) end
                    end)
                    h.aimTurned = true
                elseif h.aimTurned then
                    h.aimTurned = nil
                    h.onWeapon = nil   -- (back to his hold: fixed onto his gun again next frame)
                end
            elseif valid(h.actor) and valid(h.pc) and valid(h.pawn) then
                pcall(function()
                    local cr = h.pc.PlayerCameraManager:GetCameraRotation()
                    local firing = P[i] and P[i].gunRtWas
                    local ar = h.pawn:K2_GetActorRotation()
                    local yaw = firing and cr.Yaw or ar.Yaw
                    local pitch = firing and cr.Pitch or (CFG.HAND_GUN_REST_PITCH or -20)
                    h.actor:K2_SetActorRotation({ Pitch = pitch - (h.fwdPitch or 0), Yaw = yaw - (h.fwdYaw or 0), Roll = 0 }, false)
                    if valid(h.actor2) then h.actor2:K2_SetActorRotation({ Pitch = pitch - (h.fwdPitch or 0), Yaw = yaw - (h.fwdYaw or 0), Roll = 0 }, false) end
                end)
            end
        end
    end)
    OK.addTickJob("handGuns", 0.15, function()
        for i, pc in ipairs(controllers()) do
            local p = P[i]
            local pawn = getPawn(pc)
            local pw = p and p.power and POWERS[p.power]
            local gunName = (p and p.gunPick) or (pw and pw.npcGun) or nil
            local live = state.inLiveMap and not (state.mapQuietUntil and os.clock() < state.mapQuietUntil + 3)
            local busy = state.puppetBusy and state.puppetBusy(i)
            local want = live and not busy and CFG.HAND_GUNS ~= false and gunName and valid(pawn) and onFoot(pawn) and not (state.wheelInSaucer and state.wheelInSaucer(pc)) and meshPathFor(gunName) or nil
            local h = hand[i]
            -- (a new body after a respawn: the gun went with the old one, held by nobody; and
            -- after being down (ragdoll) the gun is made again in the hand)
            local downNow = state.dsIsDown and state.dsIsDown(i) or false
            state.handGunWasDown = state.handGunWasDown or {}
            local cameUp = state.handGunWasDown[i] and not downNow
            state.handGunWasDown[i] = downNow
            if h and cameUp then dropHandGun(i); h = nil end
            if h and (not want or h.gun ~= gunName or not valid(h.actor) or not valid(h.pawn) or OK.keyOf(h.pawn) ~= OK.keyOf(pawn)) then dropHandGun(i); h = nil end
            if want and not h then
                local mesh = StaticFindObject(want)
                if valid(mesh) then
                    local okA, a, sk = pcall(spawnModel, mesh, locOf(pawn))
                    if okA and valid(a) then
                        local sock = handSocketOf(pawn.Mesh)
                        -- (the model's own forward: from its root to its muzzle, measured while it
                        -- stands unturned; the socket's angle held the guns crooked, so the gun is
                        -- turned to point where he aims each frame instead)
                        local muz, names = muzzleSocketOf(sk)
                        local fwdYaw, fwdPitch = 0, 0
                        local how = "none"
                        pcall(function()
                            if not muz then return end
                            local tr = sk:GetSocketTransform(FName(muz), 2)   -- (2: in the model's own space)
                            local t = tr.Translation
                            local dx, dy, dz = t.X, t.Y, t.Z
                            if math.abs(dx) + math.abs(dy) > 1 then
                                if math.abs(dy) > math.abs(dx) then fwdYaw = dy > 0 and 90 or -90 else fwdYaw = dx > 0 and 0 or 180 end
                                fwdPitch = 0
                                how = "muzzle, along its main axis"
                            end
                        end)
                        -- (no muzzle point: along the model's longest side)
                        if how == "none" then pcall(function()
                            local o, e, r = {}, {}, {}
                            StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetComponentBounds(sk, o, e, r)
                            if (e.Y or 0) > (e.X or 0) then fwdYaw = 90 end
                            how = "longest side"
                        end) end
                        local tw = CFG.HAND_GUN_TWEAK and CFG.HAND_GUN_TWEAK[gunName]
                        if tw then fwdYaw, fwdPitch = fwdYaw + (tw.yaw or 0), fwdPitch + (tw.pitch or 0) end
                        wlog("Hand guns: %s points %.0f yaw, %.0f pitch in its own space (from its %s)", gunName, fwdYaw, fwdPitch, how)
                        pcall(function() a:K2_AttachToComponent(pawn.Mesh, FName(sock), 2, 1, 2, false) end)   -- (snap to the hand, keep our own turn)
                        local off = CFG.HAND_GUN_OFFSET or { X = 0, Y = 0, Z = 0 }
                        pcall(function() a:K2_SetActorRelativeLocation(off, false, {}, true) end)
                        -- Crypto's own gun hidden while he holds theirs
                        local hidden = {}
                        for _, w in ipairs((weaponsOf(pawn))) do
                            if valid(w) then pcall(function() w:SetActorHiddenInGame(true) end); hidden[#hidden + 1] = w end
                        end
                        hand[i] = { actor = a, sk = sk, gun = gunName, muzzle = muz, hidden = hidden, fwdYaw = fwdYaw, fwdPitch = fwdPitch, pc = pc, pawn = pawn }
                        if gunName:find("Atomizer", 1, true) then pcall(function()
                            local a2, sk2 = spawnModel(mesh, locOf(pawn))
                            a2:K2_AttachToComponent(pawn.Mesh, FName(CFG.HAND_GUN_LEFT_SOCKET or "l_hand_item_01_01SHJnt"), 2, 1, 2, false)
                            hand[i].actor2, hand[i].sk2 = a2, sk2
                        end) end
                        if not state.handGunLogged then
                            state.handGunLogged = true
                            wlog("Hand guns: P%d holds %s (muzzle socket %s; its sockets: %s)", i, want:match("[^/]+$"), tostring(muz), table.concat(names, ", "))
                        end
                    end
                elseif not p.handMissLogged then
                    p.handMissLogged = true
                    wlog("Hand guns: %s isn't loaded (start from the main menu)", want)
                end
            end
            -- (the game may show his own gun again on a switch: kept hidden)
            if hand[i] and live then for _, w in ipairs((weaponsOf(pawn))) do if valid(w) then pcall(function() if not w.bHidden then w:SetActorHiddenInGame(true); table.insert(hand[i].hidden, w) end end) end end end
        end
    end)
    setmetatable(CAST, { __index = function(_, k)
        local n = type(k) == "string" and k:match("^gun_(.+)$")
        if n and guns[n] then
            return function(i, p, pc, pawn, pressed, held) return fireGun(n, i, p, pc, pawn, pressed, held) end
        end
        return nil
    end })

    -- reading a gun: from a live weapon or from its class defaults
    local function num(v, d) return (type(v) == "number" and v == v) and v or d end
    local function pathOfCls(c)
        if not valid(c) then return nil end
        local full = OK.nameOf(c)
        return full:match("%s(/%S+)$") or (full:find("^/") and full) or nil
    end
    -- every field of an object's class and the classes it's built on
    local function eachProp(w, fn)
        local c = nil
        pcall(function() c = w:GetClass() end)
        local depth = 0
        while c and valid(c) and depth < 12 do
            pcall(function() c:ForEachProperty(function(pp) fn(pp:GetFName():ToString()) end) end)
            local okS, sup = pcall(function() return c:GetSuperStruct() end)
            c = (okS and sup and valid(sup)) and sup or nil
            depth = depth + 1
        end
    end
    local propLogged = false
    local function profileOf(w, n)
        local g = {}
        pcall(function() g.proj = pathOfCls(w.m_pCachedProjectileClass) end)
        if not g.proj then
            -- the class defaults have no "cached" projectile yet: any projectile class field
            eachProp(w, function(pn)
                if g.proj then return end
                if pn:find("Projectile") and not pn:find("Speed") then
                    local okV, v = pcall(function() return w[pn] end)
                    if okV and v ~= nil then
                        local path = nil
                        pcall(function() path = pathOfCls(v) end)
                        if not path then pcall(function() path = v:ToString() end) end
                        if not path then pcall(function() path = v.ObjectPath and v.ObjectPath:ToString() end) end
                        if type(path) == "string" and path:find("^/Game/") then g.proj = path end
                    end
                end
            end)
        end
        if not propLogged and not g.proj then
            -- once: what a gun's defaults hold, so a missing field can be found
            propLogged = true
            local names = {}
            eachProp(w, function(pn)
                local l = pn:lower()
                if l:find("proj") or l:find("pellet") or l:find("pershot") or l:find("count") then names[#names + 1] = pn end
            end)
            wlog("Enemy guns: %s's defaults have no projectile I can read; fields: %s", n, #names > 0 and table.concat(names, ", ") or "(none listed)")
        end
        if not g.proj then return nil end
        pcall(function() g.salvoMin = w.m_iMinimumShotsPerSalvo end)
        pcall(function() g.salvoMax = w.m_iMaximumShotsPerSalvo end)
        pcall(function() g.gap = w.m_fTimeBetweenSalvoShots end)
        pcall(function() g.reload = w.m_fReloadTime end)
        pcall(function() g.clip = w.m_iShotsPerReloadCount end)
        pcall(function() g.spread = w.m_fBaseInaccuracy end)
        -- the gun's firing sound (any sound field on it)
        eachProp(w, function(pn)
            if g.sound then return end
            local l = pn:lower()
            if (l:find("sound") or l:find("audio") or l:find("cue")) and (l:find("fire") or l:find("shot") or l:find("shoot") or l:find("weapon")) then
                local okV, v = pcall(function() return w[pn] end)
                if okV and v ~= nil and valid(v) then
                    local path = pathOfCls(v)
                    if path and path:find("^/Game/") then g.sound = path end
                end
            end
        end)
        for _, f in ipairs({ "m_iProjectilesPerShot", "m_iNumProjectilesPerShot", "m_iNumberOfProjectiles", "m_iPelletCount", "m_iPellets", "m_iBulletsPerShot" }) do
            local okP, v = pcall(function() return w[f] end)
            if okP and type(v) == "number" and v > 1 then g.pellets = math.floor(v); break end
        end
        g.salvoMin = math.max(1, math.floor(num(g.salvoMin, 1)))
        g.salvoMax = math.max(g.salvoMin, math.floor(num(g.salvoMax, g.salvoMin)))
        g.gap = math.max(0.03, num(g.gap, 0.15))
        g.reload = math.max(0, num(g.reload, 1))
        g.clip = math.max(1, math.floor(num(g.clip, 30)))
        g.spread = math.max(0, num(g.spread, 2))
        return g
    end
    local function isPlayerGun(n)
        if n:find("UFO") then return true end
        for _, k in ipairs({ "DisintegratorRay", "IonDetonator", "AnalProbe", "ZapOMatic", "Zap_O_Matic", "Meteor", "Player" }) do
            if n:find(k) then return true end
        end
        return false
    end
    local function keep(n, g, where)
        if guns[n] and guns[n].proj then return false end
        guns[n] = g
        if state.bankAdd then state.bankAdd(g.proj) end
        wlog("Enemy gun found (%s): %s = %s (%d-%d a burst, %.2f s apart, reload %.1f s, clip %d%s)", where, n, niceName(n),
            g.salvoMin, g.salvoMax, g.gap, g.reload, g.clip, (g.pellets and g.pellets > 1) and (", " .. g.pellets .. " pellets") or "")
        return true
    end

    -- in the main menu, once the asset bank is done: every enemy weapon blueprint in memory
    local catalogued = false
    OK.addTickJob("npcGunCatalog", 2.0, function()
        if catalogued or not state.bankDoneAt or os.clock() < state.bankDoneAt + 1 then return end
        catalogued = true
        local added, seen, beams = 0, 0, {}
        for _, c in ipairs(FindAllOf("BlueprintGeneratedClass") or {}) do
            if valid(c) then
                local n = (OK.shortName(c) or ""):gsub("_C$", "")
                if n:find("^BP_Weapon") and not isPlayerGun(n) then
                    seen = seen + 1
                    local okD, cdo = pcall(function() return c:GetCDO() end)
                    if okD and valid(cdo) then
                        local g = profileOf(cdo, n)
                        if g then
                            if keep(n, g, "menu") then added = added + 1 end
                        elseif not guns[n] then beams[#beams + 1] = n end
                    end
                end
            end
        end
        if added > 0 then save() end
        local nOn = rebuildGunPowers()
        wlog("Enemy guns: %d weapon blueprints in memory, %d new; %d gun powers on the wheel%s", seen, added, nOn,
            #beams > 0 and (" | no projectile (beams or melee?): " .. table.concat(beams, ", ")) or "")
    end)

    local soundTried = {}
    -- in a map: any enemy gun around (live ones have their projectile filled in)
    OK.addTickJob("npcGunScan", 5.0, function()
        if os.clock() < (state.mapQuietUntil or 0) + 10 then return end
        local added = 0
        for _, base in ipairs({ "/Script/BFGCore.BFGWeapon_Enemy", "/Script/BFGCore.BFGWeapon_BaseProjectile" }) do
            local cls = StaticFindObject(base)
            if valid(cls) then
                local raw = {}
                pcall(function() OK.getStatics():GetAllActorsOfClass(OK.getWorld(), cls, raw) end)
                for _, a in ipairs(raw) do
                    local w = a
                    if type(a) == "userdata" and not valid(a) then pcall(function() w = a:get() end) end
                    if valid(w) then
                        local n = (OK.shortName(w:GetClass()) or ""):gsub("_C$", "")
                        if n ~= "" and not guns[n] and not isPlayerGun(n) then
                            local g = profileOf(w, n)
                            if g and keep(n, g, "in the map") then added = added + 1 end
                        elseif guns[n] and not guns[n].sound and not soundTried[n] then
                            -- (kept before sounds were read: just its sound)
                            soundTried[n] = true
                            local g = profileOf(w, n)
                            if g and g.sound then guns[n].sound = g.sound; added = added + 1; wlog("Gun power %s: firing sound %s", niceName(n), g.sound) end
                        end
                    end
                end
            end
        end
        -- the psi mutants' attacks the mod already borrowed (the grenade, the pulse field)
        for key, n in pairs({ psigrenade = "BP_Weapon_PsiGrenade", pulsefield = "BP_WeaponEnemyMindLinkPulseField" }) do
            if not guns[n] and psiClasses[key] then
                if keep(n, { proj = psiClasses[key], salvoMin = 1, salvoMax = 1, gap = 0.8, reload = 2.5, clip = 3, spread = 0 }, "psi mutants") then added = added + 1 end
            end
        end
        if added > 0 then
            save(); rebuildGunPowers()
            -- a new gun usually means someone new (a boss): the NPC list gets them too, so they
            -- load in the main menu and can be spawned (and driven with Puppet) anywhere
            if state.npcTypes then pcall(state.npcTypes) end
        end
    end)
    rebuildGunPowers()
    -- for the other parts of the mod (overkill_puppet.lua adds its power through these)
    state.wheelCAST, state.wheelPOWERS, state.wheelP = CAST, POWERS, P
    -- (the wheel's little UMG kit, for the puppet HUD)
    state.wheelUI = { newHost = newHost, U = U, nm = nm, textBlock = textBlock, setText = setText, setColor = setColor,
        border = border, sized = sized, areaOf = areaOf, COL = COL }
    state.wheelSpend = function(p, dots) return spend(p, dots) end
    state.wheelArc = function(a, b, sec) return arcTo(a, b, sec) end
    state.wheelMark = function(n, power, sec) return mark(n, power, sec) end
    state.wheelNpcs = function() return npcList() end
    state.wheelAimedNPC = function(pc, pawn, range) return aimedNPC(pc, pawn, range) end
    state.wheelGoLimp = function(n) return goLimp(n) end
    state.wheelFling = function(a, v, car) return fling(a, v, car) end
    state.wheelBoom = function(at, by) return gameExplosion(at, by) end
    state.wheelBlast = function(at, by, radius, skipKey) return blast(at, by, radius, skipKey) end
    state.wheelWreck = function(v, by) return hurt(v, 100000, by) end
    state.wheelCars = function() return carList() end

    -- Trainer > Combat & Powers: which gun powers are on the wheel
    -- (the trainer's "which gun powers" row is gone: guns with a model are in the LB + RB
    -- slot, the others stay on the power grid for testing; CFG.NPC_GUN_POWERS still works)
end)()

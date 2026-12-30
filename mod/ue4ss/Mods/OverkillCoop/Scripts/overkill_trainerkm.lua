--[[
    Third Eye Decalcified Co-op - the trainer's keyboard and mouse controls

    Opened with F1, Ctrl+Shift+M or the key picked on the Welcome page:
      / , Ctrl+F or just typing   search every page, choices too ("cow" finds the spawn row's
                         cow). Enter or a click goes to that option on its own page; right arrow
                         changes it right there
      up / down          pick a row          Page Up / Down, Home, End   jump
      Enter (Space)      On / Off rows switch; other rows show their choices as a list
      left / right       step through a row's choices, Enter puts the shown one on
      Tab / Shift+Tab    next / previous page
      Delete             back to default     Ctrl+S   save / forget
      Shift + up / down  move the row        Ctrl+X / Ctrl+M   clean-up marks (delete / move)
      Esc                back: the list, then the search, then the menu closes
      mouse              click = Enter, right-click = Delete, SAVE button, tabs, wheel scrolls

    With the pad: L3 opens the same search. D-pad + A pick letters, X erases, down goes to the
    results: A goes to that option, Y changes it right there, B back, L3 closes the search. A
    keyboard can type into it as well.

    The menu itself (rows, pages, saving, the pad's controls) is in overkill_coop.lua; this
    file gets it through state.trCtx. The menu's rows are plain frames, not buttons: each frame
    is asked whether the mouse is over it, and clicks are read as a key. The keys are read
    every frame while the menu is open and never while it's shut.
    CFG.TRAINER_KM = false goes back to the keys standing in for the pad's buttons.
]]

local OK = OverkillCoop
if not OK or OK.CFG.TRAINER_KM == false then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid

local K = { was = {}, rep = {}, tap = {} }

-- every key the menu listens to: letters and digits type, the rest do things
local TYPED = { SpaceBar = " " }
for c in ("ABCDEFGHIJKLMNOPQRSTUVWXYZ"):gmatch(".") do TYPED[c] = c:lower() end
for i, n in ipairs({ "Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine" }) do TYPED[n] = tostring(i - 1) end
local REPEATS = { Up = true, Down = true, Left = true, Right = true, BackSpace = true, PageUp = true, PageDown = true }
local ALL = { "Up", "Down", "Left", "Right", "BackSpace", "PageUp", "PageDown", "Home", "End", "Enter", "Escape", "Tab", "Delete", "Slash",
    "LeftMouseButton", "RightMouseButton" }
for k in pairs(TYPED) do ALL[#ALL + 1] = k end

-- A second way in for the keys that matter most, in case the game holds a press back: UE4SS's
-- own binds (they see the keyboard whatever has it). They only note the time of the press.
-- (Not for the letters: UE4SS drops presses that overlap another held key, so typing through
-- it would lose letters.)
for bindName, k in pairs({ UP_ARROW = "Up", DOWN_ARROW = "Down", LEFT_ARROW = "Left", RIGHT_ARROW = "Right", RETURN = "Enter",
    ESCAPE = "Escape", BACKSPACE = "BackSpace", TAB = "Tab", OEM_TWO = "Slash", LEFT_MOUSE_BUTTON = "LeftMouseButton" }) do
    if Key[bindName] ~= nil then
        pcall(state.realBind or RegisterKeyBind, Key[bindName], function()
            if state.trainerOpen then K.tap[k] = os.clock() end
        end)
    end
end

local function raw(pc, k) return state.keyDownRaw(pc, k) end
local function isDown(pc, k)
    local t = K.tap[k]
    if t then
        if os.clock() - t < 0.06 then return true end
        K.tap[k] = nil
    end
    return raw(pc, k)
end

local function ctx() return state.trCtx end
local function theMenu() local c = ctx(); return c and c.menu() end

------------------------------------------------------------------------------------------
-- Rows: what they're set to, and changing them (rows of any page, not only the one shown)
------------------------------------------------------------------------------------------
local function isAct(key) return key:sub(1, 4) == "act_" end
local function placeholder(o) return type(o) ~= "string" or o == "" or o == "-" or o:find("^%(") ~= nil end
local function optsOf(m, key) return m.opts[key] or (state.trOpts and state.trOpts[key]) or {} end
local function labelOf(m, key) return (state.trLabel and state.trLabel[key]) or m.titles[key] or key end
local function valueOf(m, key)
    local c = m.combos[key]
    if c then
        local ok, v = pcall(function() return c:GetSelectedOption():ToString() end)
        if ok and v then return v end
    end
    return (state.trNow and state.trNow[key]) or optsOf(m, key)[1] or ""
end

-- put a value on, the way the pad's A does
local function apply(m, key, v)
    if placeholder(v) then return false end
    local action = m.actions[key] or (state.trApply and state.trApply[key])
    if not action then return false end
    if key == "time" then state.trTime = v elseif key == "fog" then state.trFog = v
    elseif key == "speed" then state.trSpeed = v elseif key == "gravity" then state.trGravity = v end
    local c = m.combos[key]
    if c then
        pcall(function() c:SetSelectedOption(v) end)
        m.last[key] = v
    end
    local ok, err = pcall(action, v)
    log("Trainer (keyboard): %s = %s %s", key, v, ok and "" or tostring(err))
    if ok and state.trainerApplied then pcall(state.trainerApplied, key, v) end
    return ok
end

-- the row's default (the pad's Y): its first choice, or the Active page's own default
local function toDefault(m, key)
    if ctx().NO_DEFAULT[key] then return false end
    local def = optsOf(m, key)[1]
    if isAct(key) then def = (state.trDefault and state.trDefault[key:sub(5)]) or def end
    return apply(m, key, def)
end

------------------------------------------------------------------------------------------
-- The list view: a row's choices, or the search results, in place of the page's rows
------------------------------------------------------------------------------------------
-- K.view: nil (the page), or { kind = "find" / "pick", text = typed, items, at, key, back }
local SHOW, HIDE = 0, 1
local FIND_MAX = 60

local function setText(t, s) pcall(function() t:SetText(FText(s)) end) end
local function setCol(t, c) pcall(function() t:SetColorAndOpacity({ SpecifiedColor = c, ColorUseRule = 0 }) end) end
local function setBar(b, c) pcall(function() b:SetBrushColor(c) end) end
local CLEAR = { R = 0, G = 0, B = 0, A = 0 }
local WHITE = { R = 1, G = 1, B = 1, A = 1 }

local function words(text)
    local w = {}
    for x in text:lower():gmatch("%S+") do w[#w + 1] = x end
    return w
end
local function hasAll(hay, w)
    for _, x in ipairs(w) do if not hay:find(x, 1, true) then return false end end
    return true
end

local function findItems(m, text)
    local w = words(text)
    -- (best first: words that start like that, then names with it anywhere, pages, choices)
    local byStart, byName, byPage, byChoice = {}, {}, {}, {}
    if #w == 0 then return byStart end
    local starts = {}
    for i, x in ipairs(w) do starts[i] = " " .. x end
    local C, seen = ctx(), {}
    for _, key in ipairs(m.all) do
        if not isAct(key) and not seen[key] then
            seen[key] = true
            local label = labelOf(m, key)
            local pg = tostring(C.PAGES[C.PAGE_OF[key] or m.page] or "")
            local low = label:lower()
            if hasAll(" " .. low:gsub("%W", " "), starts) then byStart[#byStart + 1] = { key = key, label = label, page = pg }
            elseif hasAll(low, w) then byName[#byName + 1] = { key = key, label = label, page = pg }
            elseif hasAll(low .. " " .. pg:lower(), w) then byPage[#byPage + 1] = { key = key, label = label, page = pg }
            else
                local n = 0
                for _, o in ipairs(optsOf(m, key)) do
                    if n < 6 and not placeholder(o) and hasAll(low .. " " .. o:lower(), w) then
                        n = n + 1
                        byChoice[#byChoice + 1] = { key = key, opt = o, label = label .. ":  " .. o, page = pg }
                    end
                end
            end
        end
    end
    for _, l in ipairs({ byName, byPage, byChoice }) do for _, e in ipairs(l) do byStart[#byStart + 1] = e end end
    return byStart
end

local function pickItems(m, key, text)
    local w, out = words(text), {}
    for _, o in ipairs(optsOf(m, key)) do
        if not placeholder(o) and hasAll(o:lower(), w) then out[#out + 1] = { key = key, opt = o, label = o } end
    end
    return out
end

-- one line of the list, made the first time it's needed and used again after that
local function lineWidget(i)
    local b = K.b
    local e = b.pool[i]
    if e then return e end
    local U, tree, text = b.U, b.tree, b.text
    local bar, hb = U("Border", tree, "OK_KmBar" .. i), U("HorizontalBox", tree, "OK_KmRow" .. i)
    local lt, vt = text("OK_KmL" .. i, "", 14, b.CY), text("OK_KmV" .. i, "", 13, b.YE)
    setBar(bar, CLEAR)
    pcall(function() bar:SetPadding({ Left = 10, Top = 4, Right = 10, Bottom = 4 }) end)
    pcall(function() lt:SetJustification(0) end)
    pcall(function() lt:SetAutoWrapText(true) end)
    pcall(function() vt:SetWrapTextAt(CFG.TRAINER_VALUE_WRAP or 380) end)
    pcall(function() local sl = hb:AddChildToHorizontalBox(lt); sl:SetSize({ SizeRule = 1, Value = 1 }); sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 0, Top = 0, Right = 16, Bottom = 0 }) end)
    pcall(function() local sl = hb:AddChildToHorizontalBox(vt); sl:SetVerticalAlignment(2) end)
    pcall(function() bar:SetContent(hb) end)
    pcall(function() b.list:AddChild(bar) end)
    e = { w = bar, l = lt, v = vt, kind = "item", at = i }
    b.pool[i] = e
    return e
end

local function paintItem(m, i)
    local v = K.view
    local it, e = v and v.items[i], K.b.pool[i]
    if not (it and e) then return end
    local on = i == v.at and (v.row or 0) == 0   -- (the pad on the letters: no result is picked)
    local now = valueOf(m, it.key)
    local isNow = it.opt ~= nil and it.opt == now
    setText(e.l, it.label)
    if v.kind == "pick" then setText(e.v, isNow and "now" or "")
    else setText(e.v, (it.opt and "" or (now .. "     ")) .. "[" .. it.page .. "]") end
    setCol(e.l, on and WHITE or K.b.CY)
    local a = K.b.CY
    setBar(e.w, on and { R = a.R * 0.35, G = a.G * 0.35, B = a.B * 0.35, A = 0.55 } or CLEAR)
end

local HINTS = {
    find = "Up / down: pick   Enter / click: go to that option   Right arrow: change it here   Esc: clear",
    pick = "Type to narrow it down   Enter / click: put it on   Esc: back",
    padfind = "D-pad: letters, down for the results   A: type / go to it   Y: change it here   X: erase   B: back",
    padpick = "D-pad: pick   A: put it on   B: back",
}
local function headLine(m)
    local v, b = K.view, K.b
    if not (b and b.head) then return end
    if not v then
        setText(b.head, m.km and "SEARCH  ( / )     type part of any option's name" or "SEARCH  ( L3 )     find any option by its name")
        setCol(b.head, b.CYD)
    elseif v.kind == "find" then
        local n = v.text == "" and "type part of a name: size, sunset, cow"
            or #v.items == 0 and "nothing found"
            or ((v.found > #v.items and (#v.items .. " of " .. v.found) or tostring(v.found)) .. " found")
        setText(b.head, "SEARCH:  " .. v.text .. "_          " .. n)
        setCol(b.head, b.YE)
    else
        setText(b.head, labelOf(m, v.key) .. (v.text ~= "" and ("     " .. v.text .. "_") or ""))
        setCol(b.head, b.YE)
    end
    if m.hintText then setText(m.hintText, v and HINTS[(m.km and "" or "pad") .. v.kind] or m.hint) end
end

-- the pad's letters: three lines of them between the search line and the results
local LETTERS = { {}, {}, {} }
for c in ("ABCDEFGHIJKLM"):gmatch(".") do table.insert(LETTERS[1], c) end
for c in ("NOPQRSTUVWXYZ"):gmatch(".") do table.insert(LETTERS[2], c) end
for c in ("0123456789"):gmatch(".") do table.insert(LETTERS[3], c) end
table.insert(LETTERS[3], "SPACE")
local function paintLetters()
    local v, b = K.view, K.b
    if not b.cells then return end
    for r, l in ipairs(b.cells) do
        for c, e in ipairs(l) do
            local on = v and v.row == r and v.col == c
            setBar(e.w, on and b.YE or { R = 0, G = 0, B = 0, A = 0.35 })
            setCol(e.t, on and { R = 0.05, G = 0.05, B = 0.02, A = 1 } or b.CY)
        end
    end
end
local function showLetters(on)
    local b = K.b
    if not b.grid then return end
    if on and not b.cells then
        b.cells = {}
        for r, l in ipairs(LETTERS) do
            local hb = b.U("HorizontalBox", b.tree, "OK_KmLetters" .. r)
            b.cells[r] = {}
            for c, s in ipairs(l) do
                local w, t = b.U("Border", b.tree, "OK_KmKey" .. r .. "_" .. c), b.text("OK_KmKeyT" .. r .. "_" .. c, s, 15, b.CY)
                local size = b.U("SizeBox", b.tree, "OK_KmKeyS" .. r .. "_" .. c)
                pcall(function() w:SetPadding({ Left = 4, Top = 3, Right = 4, Bottom = 3 }) end)
                pcall(function() w:SetHorizontalAlignment(2) end)
                pcall(function() w:SetContent(t) end)
                pcall(function() size:SetWidthOverride(s == "SPACE" and 150 or 46) end)
                pcall(function() size:SetContent(w) end)
                pcall(function() local sl = hb:AddChildToHorizontalBox(size); sl:SetPadding({ Left = 2, Top = 2, Right = 2, Bottom = 2 }) end)
                b.cells[r][c] = { w = w, t = t }
            end
            pcall(function() b.grid:AddChildToVerticalBox(hb) end)
        end
    end
    pcall(function() b.grid:SetVisibility(on and 4 or HIDE) end)
    if b.size and b.listH then pcall(function() b.size:SetMaxDesiredHeight(on and math.max(200, b.listH - 120) or b.listH) end) end
    if on then paintLetters() end
end

local function showAt(i)
    local e = K.b.pool[i]
    if not e then return end
    if i == 1 then pcall(function() K.b.list:ScrollToStart() end)
    elseif not pcall(function() K.b.list:ScrollWidgetIntoView(e.w, false, 0, 40) end) then
        pcall(function() K.b.list:ScrollWidgetIntoView(e.w, false, 0) end)
    end
end

-- draw the view (or the page again when there's none). keepAt: stay on the same line
local function draw(m, keepAt)
    local v, b = K.view, K.b
    if not (b and b.list) then K.view = nil return end
    K.hit = nil
    if v then
        local all = v.kind == "find" and findItems(m, v.text) or pickItems(m, v.key, v.text)
        v.found = #all
        if v.kind == "find" then for i = #all, FIND_MAX + 1, -1 do all[i] = nil end end
        v.items = all
        if not keepAt then
            v.at = 1
            if v.kind == "pick" and v.text == "" then
                local now = valueOf(m, v.key)
                for i, it in ipairs(all) do if it.opt == now then v.at = i end end
            end
        end
        v.at = math.max(1, math.min(v.at, #all))
        if not m.km and v.kind == "find" and #all == 0 and v.row == 0 then v.row = 1 end   -- (no results to be on)
        for i = 1, #all do
            local e = lineWidget(i)
            pcall(function() e.w:SetVisibility(SHOW) end)
            paintItem(m, i)
        end
        for i = #all + 1, #b.pool do local e = b.pool[i]; pcall(function() e.w:SetVisibility(HIDE) end) end
    end
    if b.viewOn ~= (v ~= nil) then
        b.viewOn = v ~= nil
        pcall(function() b.size:SetVisibility(v and SHOW or HIDE) end)
        if m.listSb then pcall(function() m.listSb:SetVisibility(v and HIDE or SHOW) end) end
        for _, t in ipairs(m.plain) do pcall(function() t:SetVisibility(v and HIDE or 3) end) end
    end
    showLetters(v ~= nil and v.kind == "find" and not m.km)
    headLine(m)
    if v then showAt(v.at) else ctx().highlight(nil, false) end
end

local function curKey(m)
    if K.view then local it = K.view.items[K.view.at]; return it and it.key, it end
    return m.order[m.cursor]
end

-- after a change: show it (the action may have closed or rebuilt the menu)
local function refresh(m, key)
    if theMenu() ~= m then return end
    if K.view then draw(m, true)
    else ctx().highlight(nil, true); ctx().flash(key) end
end

-- Enter or a click on a row: a two-way row switches, a one-way row goes, others show their choices
local function use(m, key)
    local opts, real = optsOf(m, key), {}
    for _, o in ipairs(opts) do if not placeholder(o) then real[#real + 1] = o end end
    if #real == 0 then return end
    if #real == 1 then apply(m, key, real[1]); refresh(m, key) return end
    if #real == 2 and #opts == 2 then
        apply(m, key, valueOf(m, key) == real[1] and real[2] or real[1])
        refresh(m, key)
        return
    end
    K.view = { kind = "pick", key = key, text = "", items = {}, at = 1, back = K.view }
    draw(m)
end

local function useItem(m, it)
    if not it then return end
    if not it.opt then return use(m, it.key) end
    local v = K.view
    apply(m, it.key, it.opt)
    if theMenu() ~= m then return end
    if v.kind == "pick" then
        K.view = v.back
        draw(m, true)
        if not K.view then ctx().flash(it.key) end
    else refresh(m, it.key) end
end

local function save(m, key)
    if not (state.trainerSaveKey and state.trCanSave and state.trCanSave(key)) then return end
    local v = (state.trPend and state.trPend.key == key and state.trPend.val) or valueOf(m, key)
    if placeholder(v) then return end
    -- (saving a value also puts it on, so what's saved is what you see)
    if not state.trIsSaved(key) and not apply(m, key, v) then return end
    state.trPend = nil
    if theMenu() ~= m then return end
    pcall(state.trainerSaveKey, key, v)
    refresh(m, key)
end

-- pick another row; a value stepped to but not put on is dropped
local function moveTo(m, i, byMouse)
    if K.view then
        local n = #K.view.items
        if n == 0 then return end
        local old = K.view.at
        K.view.at = i
        paintItem(m, old); paintItem(m, i)
        if not byMouse then showAt(i) end
        return
    end
    local old = m.cursor
    state.trPend = nil
    m.cursor = i
    ctx().highlight(old, true)
    ctx().highlight(i, byMouse)
end

------------------------------------------------------------------------------------------
-- The mouse: which frame it's over
------------------------------------------------------------------------------------------
local function over(h) local ok, v = pcall(function() return h.w:IsHovered() end); return ok and v == true end
local function mouseAt()
    local ok, x, y = pcall(function()
        local p = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary"):GetMousePositionOnViewport(OK.getWorld())
        return p.X, p.Y
    end)
    if ok and type(x) == "number" and type(y) == "number" then return x, y end
    return nil
end
local function findHit(m)
    -- (the small SAVE buttons sit on their row's frame, so they're asked first)
    for _, h in ipairs(m.hits) do if h.kind ~= "row" and (h.kind ~= "save" or not K.view) and over(h) then return h end end
    if K.view then
        for i = 1, #K.view.items do local e = K.b.pool[i]; if e and over(e) then return e end end
        return nil
    end
    for _, h in ipairs(m.hits) do if h.kind == "row" and over(h) then return h end end
    return nil
end
local function paintHover(h, on)
    if not h then return end
    if h.kind == "tab" then setCol(h.t, on and WHITE or h.col)
    elseif h.kind == "field" then setBar(h.w, on and { R = 0.05, G = 0.25, B = 0.3, A = 0.8 } or { R = 0, G = 0, B = 0, A = 0.45 })
    elseif h.kind == "save" then setBar(h.w, on and { R = 0.1, G = 0.5, B = 0.2, A = 0.9 } or { R = 0, G = 0, B = 0, A = 0.35 }) end
end

local function mouse(m, clicked)
    local x, y = mouseAt()
    -- (only a mouse that moves picks rows: a list scrolling under a still one would fight the keys)
    local moved = x == nil or K.mx == nil or math.abs(x - K.mx) > 1 or math.abs(y - K.my) > 1
    local first = K.mx == nil
    K.mx, K.my = x, y
    if first and x ~= nil and not clicked then return K.hit end
    -- (no mouse position to be had: right after a key the keys have the say)
    if x == nil and not clicked and os.clock() - (K.keyAt or -10) < 0.6 then return K.hit end
    if not moved and not clicked then return K.hit end
    local h = findHit(m)
    if clicked and not h then h = K.hit end   -- (the press itself can take the mouse off the frame)
    if h ~= K.hit then
        paintHover(K.hit, false); paintHover(h, true)
        K.hit = h
        if h and not K.said then K.said = true; log("Trainer mouse: works (first over %s)", h.key or h.kind) end
    end
    if h and h.at and h.at ~= (K.view and K.view.at or m.cursor) then moveTo(m, h.at, true) end
    return h
end

------------------------------------------------------------------------------------------
-- What overkill_coop.lua calls
------------------------------------------------------------------------------------------
local T = {}

-- the pad's buttons the search uses
local PAD = { "Up", "Down", "Left", "Right" }
local BTN = { A = "Gamepad_FaceButton_Bottom", B = "Gamepad_FaceButton_Right", X = "Gamepad_FaceButton_Left", Y = "Gamepad_FaceButton_Top", L3 = "Gamepad_LeftThumbstick" }
for _, d in ipairs(PAD) do BTN[d] = "Gamepad_DPad_" .. d end

-- while the menu is being made: the search line and the (hidden) list under it
function T.build(b)
    b.pool = {}
    K.b = b
    -- (a box, so it reads as the place to search; a click on it starts one)
    local field = b.U("Border", b.tree, "OK_KmField")
    b.head = b.text("OK_KmHead", "SEARCH", 14, b.CYD)
    pcall(function() b.head:SetJustification(0) end)
    setBar(field, { R = 0, G = 0, B = 0, A = 0.45 })
    pcall(function() field:SetPadding({ Left = 10, Top = 5, Right = 10, Bottom = 5 }) end)
    pcall(function() field:SetContent(b.head) end)
    pcall(function() local sl = b.box:AddChildToVerticalBox(field); sl:SetPadding({ Left = 0, Top = 0, Right = 0, Bottom = 8 }) end)
    table.insert(b.menu.hits, { w = field, kind = "field" })
    b.grid = b.U("VerticalBox", b.tree, "OK_KmGrid")
    pcall(function() local sl = b.box:AddChildToVerticalBox(b.grid); sl:SetPadding({ Left = 0, Top = 0, Right = 0, Bottom = 8 }) end)
    pcall(function() b.grid:SetVisibility(HIDE) end)
    headLine(b.menu)
    local size, list = b.U("SizeBox", b.tree, "OK_KmListSize"), b.U("ScrollBox", b.tree, "OK_KmList")
    if not (valid(size) and valid(list)) then return end
    local h = CFG.TRAINER_LIST_HEIGHT or 640
    pcall(function()
        local lib = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
        local sz, sc = lib:GetViewportSize(b.world), lib:GetViewportScale(b.world)
        local fit = sz.Y / ((type(sc) == "number" and sc > 0) and sc or 1) - (CFG.TRAINER_CHROME or 300) - 48
        if fit > 250 then h = fit end
    end)
    pcall(function() size:SetMaxDesiredHeight(h) end)
    pcall(function() size:SetContent(list) end)
    pcall(function() b.box:AddChildToVerticalBox(size) end)
    pcall(function() size:SetVisibility(HIDE) end)
    b.size, b.list, b.listH = size, list, h
end

-- the menu is up: keys already held (the ones that opened it) don't count as presses
function T.opened(m)
    local pc = m.pc
    K.hit, K.mx, K.my = nil, nil, nil
    K.tap = {}
    K.l3, K.pwas = nil, {}
    for n, k in pairs(BTN) do K.pwas[n] = raw(pc, k) end
    state.trPend = nil
    for _, k in ipairs(ALL) do K.was[k] = raw(pc, k); K.rep[k] = os.clock() + 0.4 end
    local v, c, land = K.view, K.carried, K.land
    K.view, K.carried, K.land = nil, nil, nil
    if c then
        -- (the pad starts on the results when there are any, the keyboard types on)
        K.view = { kind = "find", text = c.text, items = {}, at = c.at, row = 0, col = 1 }
        if not m.km and (c.text == "" or #findItems(m, c.text) == 0) then K.view.row = 1 end
        draw(m, true)
    elseif v and state.trKmKeep and os.clock() - state.trKmKeep < 1 then
        -- (built again in the middle of a search, as the Menu look rows do: still searching)
        while v and v.kind ~= "find" do v = v.back end
        if v then K.view = v; draw(m, true) end
    end
    state.trKmKeep = nil
    -- here from a search: the choice it was found by is shown on its row, not put on yet
    if land and m.order[m.cursor] == land.key and valueOf(m, land.key) ~= land.opt then
        if m.km then state.trPend = { key = land.key, val = land.opt }
        else
            local box = m.combos[land.key]
            pcall(function() box:SetSelectedOption(land.opt) end)
            m.last[land.key] = land.opt
        end
        ctx().highlight(m.cursor, false)
    end
end

-- pad mode: has the keyboard or mouse been touched? (Not while the pad is in use: some pad
-- set-ups send key presses of their own)
function T.wake(pc, padHeld)
    local now, hit = os.clock(), nil
    for k, t in pairs(K.tap) do if now - t > 1 then K.tap[k] = nil elseif now - t > 0.08 then hit = k end end
    if not next(K.tap) then return false end
    if padHeld() then K.padAt = now end
    if now - (K.padAt or -10) < 0.5 then K.tap = {} return false end
    if hit then
        K.tap = {}
        if hit == "Slash" and not K.view then K.carried = { text = "", at = 1 } end
        return true
    end
    return false
end

local function step(m, dir)
    local n = K.view and #K.view.items or #m.order
    if n == 0 then return end
    local at = K.view and K.view.at or m.cursor
    moveTo(m, (at - 1 + dir) % n + 1)
end
local function jump(m, to)
    local n = K.view and #K.view.items or #m.order
    if n > 0 then moveTo(m, math.max(1, math.min(n, to))) end
end

local function goPage(m, page, key)
    K.view = nil
    state.trCursorKey = key
    ctx().switchPage(not m.km, page)
end

-- a search result: to that option on its own page, picked. Found by one of its choices, the
-- row shows that choice, waiting for Enter (the pad's A).
local function goTo(m, it)
    if not it then return end
    K.land = it.opt and { key = it.key, opt = it.opt } or nil
    log("Trainer search: '%s' to %s%s", K.view and K.view.text or "", it.key, it.opt and (" (" .. it.opt .. ")") or "")
    goPage(m, ctx().PAGE_OF[it.key] or m.page, it.key)
end

local function openFind(m, text)
    state.trPend = nil
    K.view = { kind = "find", text = text or "", items = {}, at = 1, row = m.km and 0 or 1, col = 1 }
    draw(m)
end
local function typeIn(m, more)
    local v = K.view
    if #v.text < 40 then v.text = v.text .. more end
    draw(m)
end

-- a search in progress goes along when the pad or the keyboard takes over
function T.carry(more)
    local v = K.view
    while v and v.kind ~= "find" do v = v.back end
    if v then K.carried = { text = v.text .. (more or ""), at = more and 1 or v.at } elseif more then K.carried = { text = more, at = 1 } end
end
function T.finding() return K.view ~= nil end

-- the search with the pad. true = it has the buttons this frame
function T.padTick(pc)
    local m = theMenu()
    if not m or m.km or not (K.b and K.b.list) then return false end
    local now, hit, P = os.clock(), {}, K.pwas
    for n, k in pairs(BTN) do
        if n == "L3" or K.view then
            local d = raw(pc, k)
            if d and P[n] == false then hit[n] = true; P[n .. "_at"] = now + 0.3
            elseif d and (n == "X" or n == "Up" or n == "Down" or n == "Left" or n == "Right") and P[n] and now >= (P[n .. "_at"] or 0) then
                hit[n] = true; P[n .. "_at"] = now + 0.07
            end
            P[n] = d
        end
    end
    -- L3 counts when it's let go, and not with R3 or Select (those pairs are other shortcuts)
    if hit.L3 then K.l3 = true end
    if K.l3 and (raw(pc, "Gamepad_RightThumbstick") or raw(pc, "Gamepad_Special_Left")) then K.l3 = nil end
    if K.l3 and not P.L3 then
        K.l3 = nil
        if K.view then K.view = nil; draw(m)
        else
            for n, k in pairs(BTN) do P[n] = raw(pc, k) end
            for k in pairs(TYPED) do K.was[k] = raw(pc, k) end
            openFind(m)
        end
        return true
    end
    local v = K.view
    if not v then return false end

    -- letters from a keyboard: it takes over, with what's been typed so far
    if v.kind == "find" then
        local typed = ""
        for k, c in pairs(TYPED) do
            local d = raw(pc, k)
            if d and K.was[k] == false then typed = typed .. c end
            K.was[k] = d
        end
        if typed ~= "" then T.carry(typed); K.view = nil; ctx().switchPage(false, m.page) return true end
    end

    local n = #v.items
    if hit.B then K.view = v.back; draw(m, true) return true end
    if hit.X and v.kind == "find" then
        if v.text ~= "" then v.text = v.text:sub(1, -2); draw(m) end
        return true
    end
    if v.kind == "find" and v.row > 0 then
        local line = LETTERS[v.row]
        if hit.A then typeIn(m, line[v.col] == "SPACE" and " " or line[v.col]:lower()) return true end
        if hit.Left then v.col = (v.col - 2) % #line + 1 elseif hit.Right then v.col = v.col % #line + 1
        elseif hit.Up then v.row = math.max(1, v.row - 1)
        elseif hit.Down then
            if v.row < #LETTERS then v.row = v.row + 1
            elseif n > 0 then v.row, v.at = 0, 1; paintItem(m, 1); showAt(1) end
        else return true end
        if v.row > 0 then v.col = math.min(v.col, #LETTERS[v.row]) end
        paintLetters()
        return true
    end
    -- on the results, or a row's choices
    if n == 0 then return true end
    if hit.Up then
        if v.at > 1 then moveTo(m, v.at - 1)
        elseif v.kind == "find" then v.row = #LETTERS; v.col = math.min(v.col, #LETTERS[v.row]); paintItem(m, 1); paintLetters()
        else moveTo(m, n) end
    elseif hit.Down then
        if v.at < n then moveTo(m, v.at + 1) elseif v.kind == "pick" then moveTo(m, 1) end
    elseif hit.A then
        if v.kind == "find" then goTo(m, v.items[v.at]) else useItem(m, v.items[v.at]) end
    elseif hit.Y and v.kind == "find" then useItem(m, v.items[v.at]) end
    return true
end

function T.tick(pc)
    local m = theMenu()
    if not (m and m.km) then return end
    local now = os.clock()
    -- L3: the pad's search, with what's been typed so far
    local l3 = raw(pc, BTN.L3)
    if l3 and K.pwas.L3 == false and not raw(pc, "Gamepad_RightThumbstick") and not raw(pc, "Gamepad_Special_Left") then
        T.carry("")
        state.trCursorKey = m.order[m.cursor]
        ctx().switchPage(true, m.page)
        return
    end
    K.pwas.L3 = l3
    -- every key's press this frame (held ones again and again, for those that repeat)
    local hit = {}
    for _, k in ipairs(ALL) do
        local d = isDown(pc, k)
        if d and not K.was[k] then hit[k] = true; K.rep[k] = now + 0.35
        elseif d and REPEATS[k] and now >= (K.rep[k] or 0) then hit[k] = true; K.rep[k] = now + 0.045 end
        K.was[k] = d
    end
    local click = hit.LeftMouseButton or hit.RightMouseButton
    if next(hit) and not click then K.keyAt = now end
    local h = mouse(m, click)
    if not next(hit) then return end

    local ctrl = raw(pc, "LeftControl") or raw(pc, "RightControl")
    local shift = raw(pc, "LeftShift") or raw(pc, "RightShift")
    if raw(pc, "LeftAlt") or raw(pc, "RightAlt") then return end
    local key, item = curKey(m)

    -- the mouse
    if hit.LeftMouseButton then
        if not h then return end
        if h.kind == "tab" then return goPage(m, h.page) end
        if h.kind == "save" then return save(m, h.key) end
        if h.kind == "field" then if not (K.view and K.view.kind == "find") then openFind(m) end return end
        if h.kind == "item" then
            if K.view and K.view.kind == "find" then return goTo(m, K.view.items[h.at]) end
            return useItem(m, K.view and K.view.items[h.at])
        end
        return use(m, h.key)
    end
    if hit.RightMouseButton then
        if K.view and K.view.kind == "pick" then K.view = K.view.back; draw(m, true) return end
        if h and (h.kind == "row" or h.kind == "item") and key then
            state.trPend = nil
            if toDefault(m, key) then refresh(m, key) end
        end
        return
    end

    -- with Ctrl: save and the clean-up marks (Ctrl+Shift+M is the trainer's own key)
    if ctrl then
        if hit.F and not shift then openFind(m) return end
        if shift or not key then return end
        if hit.S then save(m, key)
        elseif (hit.X or hit.M) and CFG.TRAINER_MARKS ~= false then ctx().markRow(key, hit.X and "delete" or "move") end
        return
    end

    if hit.Escape then
        if K.view then K.view = K.view.back; draw(m, true)
        elseif state.trPend then state.trPend = nil; ctx().highlight(m.cursor, true)
        else ctx().close() end
        return
    end
    if hit.Slash then
        if not (K.view and K.view.kind == "find") then openFind(m) end
        return
    end
    if hit.Tab then return goPage(m, ctx().tabStep(m.page, shift and -1 or 1)) end
    if hit.Up or hit.Down then
        local dir = hit.Down and 1 or -1
        if shift and not K.view and CFG.TRAINER_ROW_ORDER ~= false then ctx().moveRow(dir) else step(m, dir) end
        return
    end
    local at = K.view and K.view.at or m.cursor
    if hit.PageDown then return jump(m, at + 10) end
    if hit.PageUp then return jump(m, at - 10) end
    if hit.Home then return jump(m, 1) end
    if hit.End then return jump(m, 100000) end

    if hit.Left or hit.Right then
        if K.view then
            -- a search result: changed right here
            if hit.Right and K.view.kind == "find" then useItem(m, item) end
            return
        end
        local opts = key and optsOf(m, key) or {}
        if #opts < 2 then return end
        local cur = (state.trPend and state.trPend.key == key and state.trPend.val) or valueOf(m, key)
        local idx = 1
        for i, o in ipairs(opts) do if o == cur then idx = i end end
        local val = opts[(idx - 1 + (hit.Right and 1 or -1)) % #opts + 1]
        state.trPend = val ~= valueOf(m, key) and { key = key, val = val } or nil
        ctx().highlight(m.cursor, true)
        return
    end
    if hit.Delete then
        if key then state.trPend = nil; if toDefault(m, key) then refresh(m, key) end end
        return
    end
    if hit.Enter or (hit.SpaceBar and not K.view) then
        if K.view then if K.view.kind == "find" then return goTo(m, item) end return useItem(m, item) end
        if not key then return end
        local p = state.trPend
        state.trPend = nil
        if p and p.key == key then
            if apply(m, key, p.val) then refresh(m, key) else ctx().highlight(m.cursor, true) end
        else use(m, key) end
        return
    end

    -- typing
    local v = K.view
    if hit.BackSpace then
        if not v then return end
        if v.text == "" then K.view = v.back; draw(m, true) return end
        v.text = v.text:sub(1, -2)
        if v.text == "" and v.kind == "find" then K.view = nil end
        draw(m)
        return
    end
    local typed = ""
    for k in pairs(hit) do typed = typed .. (TYPED[k] or "") end
    if typed == "" then return end
    if not v then openFind(m, typed) else typeIn(m, typed) end
end

state.trKm = T
log("Trainer: keyboard and mouse controls ready (F1 or Ctrl+Shift+M)")

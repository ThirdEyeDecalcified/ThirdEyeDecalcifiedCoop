--[[
    Third Eye Decalcified Co-op - the trainer's keyboard and mouse controls

    Opened with F1, Ctrl+Shift+M or the key picked on the Welcome page:
      typing             search every page, choices too ("cow" finds the spawn row's cow)
      up / down          pick a row          Page Up / Down, Home, End   jump
      Enter (Space)      On / Off rows switch; other rows show their choices as a list
      left / right       step through a row's choices, Enter puts the shown one on
      Tab / Shift+Tab    next / previous page
      Delete             back to default     Ctrl+S   save / forget
      Shift + up / down  move the row        Ctrl+X / Ctrl+M   clean-up marks (delete / move)
      Esc                back: the list, then the search, then the menu closes
      mouse              click = Enter, right-click = Delete, SAVE button, tabs, wheel scrolls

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
local ALL = { "Up", "Down", "Left", "Right", "BackSpace", "PageUp", "PageDown", "Home", "End", "Enter", "Escape", "Tab", "Delete",
    "LeftMouseButton", "RightMouseButton" }
for k in pairs(TYPED) do ALL[#ALL + 1] = k end

-- A second way in for the keys that matter most, in case the game holds a press back: UE4SS's
-- own binds (they see the keyboard whatever has it). They only note the time of the press.
-- (Not for the letters: UE4SS drops presses that overlap another held key, so typing through
-- it would lose letters.)
for bindName, k in pairs({ UP_ARROW = "Up", DOWN_ARROW = "Down", LEFT_ARROW = "Left", RIGHT_ARROW = "Right", RETURN = "Enter",
    ESCAPE = "Escape", BACKSPACE = "BackSpace", TAB = "Tab", LEFT_MOUSE_BUTTON = "LeftMouseButton" }) do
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
    local byName, byPage, byChoice = {}, {}, {}
    if #w == 0 then return byName end
    local C, seen = ctx(), {}
    for _, key in ipairs(m.all) do
        if not isAct(key) and not seen[key] then
            seen[key] = true
            local label = labelOf(m, key)
            local pg = tostring(C.PAGES[C.PAGE_OF[key] or m.page] or "")
            local low = label:lower()
            if hasAll(low, w) then byName[#byName + 1] = { key = key, label = label, page = pg }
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
    for _, l in ipairs({ byPage, byChoice }) do for _, e in ipairs(l) do byName[#byName + 1] = e end end
    return byName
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
    local on = i == v.at
    local now = valueOf(m, it.key)
    local isNow = it.opt ~= nil and it.opt == now
    setText(e.l, it.label)
    if v.kind == "pick" then setText(e.v, isNow and "now" or "")
    else setText(e.v, (it.opt and "" or (now .. "     ")) .. "[" .. it.page .. "]") end
    setCol(e.l, on and WHITE or K.b.CY)
    local a = K.b.CY
    setBar(e.w, on and { R = a.R * 0.35, G = a.G * 0.35, B = a.B * 0.35, A = 0.55 } or CLEAR)
end

local function headLine(m)
    local v, b = K.view, K.b
    if not (b and b.head) then return end
    if not v then
        setText(b.head, "Type to search every page")
        setCol(b.head, b.CYD)
    elseif v.kind == "find" then
        setText(b.head, "SEARCH:  " .. v.text .. "_     " .. (#v.items == 0 and "nothing found (Esc clears)"
            or (v.found > #v.items and (#v.items .. " of " .. v.found) or tostring(v.found)) .. " found     (right arrow: go to its page)"))
        setCol(b.head, b.YE)
    else
        setText(b.head, labelOf(m, v.key) .. (v.text ~= "" and ("     " .. v.text .. "_") or "     (type to narrow it down, Esc: back)"))
        setCol(b.head, b.YE)
    end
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
    for _, h in ipairs(m.hits) do if h.kind ~= "row" and (h.kind == "tab" or not K.view) and over(h) then return h end end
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

-- while the menu is being made: the search line and the (hidden) list under it
function T.build(b)
    b.pool = {}
    K.b = b
    b.head = b.text("OK_KmHead", "Type to search every page", 14, b.CYD)
    pcall(function() b.head:SetJustification(0) end)
    pcall(function() local sl = b.box:AddChildToVerticalBox(b.head); sl:SetPadding({ Left = 10, Top = 0, Right = 0, Bottom = 8 }) end)
    local size, list = b.U("SizeBox", b.tree, "OK_KmListSize"), b.U("ScrollBox", b.tree, "OK_KmList")
    if not (valid(size) and valid(list)) then return end
    local h = CFG.TRAINER_LIST_HEIGHT or 640
    pcall(function()
        local lib = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
        local sz, sc = lib:GetViewportSize(b.world), lib:GetViewportScale(b.world)
        local fit = sz.Y / ((type(sc) == "number" and sc > 0) and sc or 1) - (CFG.TRAINER_CHROME or 300)
        if fit > 250 then h = fit end
    end)
    pcall(function() size:SetMaxDesiredHeight(h) end)
    pcall(function() size:SetContent(list) end)
    pcall(function() b.box:AddChildToVerticalBox(size) end)
    pcall(function() size:SetVisibility(HIDE) end)
    b.size, b.list = size, list
end

-- the menu is up: keys already held (the ones that opened it) don't count as presses
function T.opened(m)
    local pc = m.pc
    K.hit, K.mx, K.my = nil, nil, nil
    K.tap = {}
    state.trPend = nil
    for _, k in ipairs(ALL) do K.was[k] = raw(pc, k); K.rep[k] = os.clock() + 0.4 end
    local v = K.view
    K.view = nil
    -- (built again in the middle of a search, as the Menu look rows do: still searching)
    if v and v.kind == "find" and state.trKmKeep and os.clock() - state.trKmKeep < 1 then K.view = v; draw(m, true) end
    state.trKmKeep = nil
end

-- pad mode: has the keyboard or mouse been touched? (Not while the pad is in use: some pad
-- set-ups send key presses of their own)
function T.wake(pc, padHeld)
    local now, hit = os.clock(), nil
    for k, t in pairs(K.tap) do if now - t > 1 then K.tap[k] = nil elseif now - t > 0.08 then hit = k end end
    if not next(K.tap) then return false end
    if padHeld() then K.padAt = now end
    if now - (K.padAt or -10) < 0.5 then K.tap = {} return false end
    if hit then K.tap = {} return true end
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
    ctx().switchPage(false, page)
end

function T.tick(pc)
    local m = theMenu()
    if not (m and m.km) then return end
    local now = os.clock()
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
        if h.kind == "item" then return useItem(m, K.view and K.view.items[h.at]) end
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
            -- a search result: on to its own page
            if hit.Right and K.view.kind == "find" and key then goPage(m, ctx().PAGE_OF[key] or m.page, key) end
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
        if K.view then return useItem(m, item) end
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
    if not v then
        state.trPend = nil
        v = { kind = "find", text = "", items = {}, at = 1 }
        K.view = v
    end
    if #v.text < 40 then v.text = v.text .. typed end
    draw(m)
end

state.trKm = T
log("Trainer: keyboard and mouse controls ready (F1 or Ctrl+Shift+M)")

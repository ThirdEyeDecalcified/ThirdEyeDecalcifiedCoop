--[[
    Third Eye Decalcified Co-op - test plan settings
    A few seconds into every map (after the saved trainer settings load), the trainer rows the
    current test round depends on are set to what's recommended for it. Anything that was set
    differently is written down, and so is any change made to those rows while playing, in the
    mod log and in test_plan_changes.txt (next to the game exe), so a test run can be matched
    to the settings it really had. Trainer > page 12 "Test plan settings" turns this off.
]]

local OK = OverkillCoop
if not OK then return end
local state, log = OK.state, OK.log
local CFG = OK.CFG or {}

-- key, recommended value, why (shown in the log)
local PLAN = {
    { "f_pk", "On", "PK overhaul on" },
    { "x_freecammode", "Picture (Crypto aims as normal)", "free camera test: Crypto aims from his own camera" },
    { "x_hudoffall", "Off", "start with HUDs showing (Ctrl+Shift+F11 to test)" },
    { "x_p34jobs", "On", "Players 3 / 4 get Player 2's lock-on, PK reach, zap chain" },
    { "w_mainplayer", "Game decides (Player 2 once they join)", "main-player swap was dropped" },
    { "w_realrange", "Everyone real (no stand-ins)", "no stand-ins test" },
    { "w_wake", "On", "sleeping people / cars woken near every player" },
    { "w_npcbars", "On", "people's health bars on every player's screen" },
    { "w_ownradar", "Off", "game radars, re-hooked after jetpack / dash / saucer" },
    { "x_bars", "Game's spot, each player's own (game look)", "shield bars in the vanilla spot" },
    { "x_look_words", "Shown", "words over heads on (DEAD! shows either way)" },
    { "c_tetherpull", "Spider (x2.5)", "the tether you liked" },
    { "x_freecamcolour", "Full colour", "free camera picture in colour" },
    { "w_farresponse", "On", "police / soldiers come for the far player too" },
}
-- rows copied to the Test tab without a plan value (this round's tests you switch yourself)
local EXTRA = { "x_party", "w_radarcentre", "x_p34jobs", "x_wipe", "x_freecamev", "x_freecamlook", "x_freecammode" }

local enabled = CFG.TEST_PLAN ~= false
local seen = {}      -- key -> last value seen
local applyAt = nil

local function row(key)
    for _, e in ipairs(state.trainerExtras or {}) do
        if e.key == key then return e end
    end
    return nil
end
local function note(line)
    log("Test plan: %s", line)
    pcall(function()
        local f = io.open("test_plan_changes.txt", "a")
        if f then f:write(os.date("%Y-%m-%d %H:%M:%S") .. "  " .. line .. "\n"); f:close() end
    end)
end

local function apply()
    local set, missing, already = 0, {}, 0
    for _, p in ipairs(PLAN) do
        local e = row(p[1])
        if not e then
            missing[#missing + 1] = p[1]
        else
            local okG, cur = pcall(e.get)
            cur = okG and cur or "?"
            if cur ~= p[2] then
                local okS, err = pcall(e.set, p[2])
                note(string.format("%s was '%s', set to '%s' (%s)%s", p[1], tostring(cur), p[2], p[3], okS and "" or (" FAILED: " .. tostring(err))))
                set = set + 1
            else
                already = already + 1
            end
            local okG2, now = pcall(e.get)
            seen[p[1]] = okG2 and now or p[2]
        end
    end
    note(string.format("map start: %d setting(s) changed to the plan, %d already right%s", set, already,
        #missing > 0 and (", not found: " .. table.concat(missing, ", ")) or ""))
end

OK.onWorldChange(function()
    seen = {}
    applyAt = os.clock() + (CFG.TEST_PLAN_DELAY or 8)
end)

OK.addTickJob("testPlan", 1.0, function()
    if not enabled or not state.inLiveMap then return end
    local now = os.clock()
    if applyAt and now >= applyAt then applyAt = nil; apply() return end
    if applyAt then return end
    -- changes made while playing: written down (not undone)
    for _, p in ipairs(PLAN) do
        local e = seen[p[1]] ~= nil and row(p[1])
        if e then
            local okG, cur = pcall(e.get)
            if okG and cur ~= seen[p[1]] then
                note(string.format("you changed %s from '%s' to '%s'%s", p[1], tostring(seen[p[1]]), tostring(cur),
                    cur == p[2] and " (back to the plan)" or (" (the plan says '" .. p[2] .. "')")))
                seen[p[1]] = cur
            end
        end
    end
end)

-- The "Test run" trainer page (15): a copy of every row in the plan (plus how many players),
-- working the same as the original on its own page, with the plan's value in the label.
local function shortVal(v) v = tostring(v); return #v > 22 and (v:sub(1, 20) .. "..") or v end
local copied = false
local function buildCopies()
    if copied then return end
    copied = true
    -- (build 333: Test run's copies of other pages' rows are gone - Keaton: "sounds good".
    -- CFG.TEST_RUN_COPIES = true brings them back)
    if CFG.TEST_RUN_COPIES ~= true then return end
    local list = {}
    for _, p in ipairs(PLAN) do list[#list + 1] = { p[1], p[2] } end
    for _, k in ipairs(EXTRA) do list[#list + 1] = { k, nil } end
    local made, missing = 0, {}
    for _, p in ipairs(list) do
        local e = row(p[1])
        if e then
            state.trainerExtras[#state.trainerExtras + 1] = { key = "t_" .. p[1], page = 15,
                label = e.label .. (p[2] and ("  [plan: " .. shortVal(p[2]) .. "]") or ""),
                options = e.options, get = e.get, set = e.set, show = e.show, p2only = e.p2only }
            made = made + 1
        else
            missing[#missing + 1] = p[1]
        end
    end
    log("Test run page: %d row(s) copied%s", made, #missing > 0 and (", not found yet: " .. table.concat(missing, ", ")) or "")
    if #missing > 0 then copied = false; state.testRowsRetry = true end
end
-- (built once every part of the mod has added its rows: the first map start)
OK.onWorldChange(function()
    if copied then return end
    -- (a retry only adds rows that weren't copied before)
    if state.testRowsRetry then
        for i = #state.trainerExtras, 1, -1 do
            local e = state.trainerExtras[i]
            if e and type(e.key) == "string" and e.key:sub(1, 2) == "t_" then table.remove(state.trainerExtras, i) end
        end
    end
    buildCopies()
end)

state.trainerExtras = state.trainerExtras or {}
-- (to compare the 360 spin with and without the mod's turning fix)
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_turnguard", page = 3,
    label = "Turning fix (puts 'face where you walk' back after aiming)",
    options = { "On", "Off" },
    show = function() return CFG.TRAINER_SPLIT_FIXES == true end,   -- (build 333: on the Fixes row now)
    get = function() return state.turnGuardOff and "Off" or "On" end,
    set = function(v) state.turnGuardOff = (v == "Off"); log("Trainer: turning fix %s", v) end }
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_testplan", page = 15,
    label = "Test plan settings (set at each map start, changes written down)",
    options = { "On", "Off" },
    get = function() return enabled and "On" or "Off" end,
    set = function(v)
        enabled = v == "On"
        log("Trainer: test plan settings %s", v)
        if enabled then applyAt = os.clock() + 0.5 end
    end }

-- When everyone is down (co-op): the game's checkpoint reload crashed the game with 2 and 4
-- players, so by default everyone gets back up together instead (no reload)
-- (default now: the others leave first, so the game's own game over and reload run with
-- Player 1 alone, as in a solo game; then they're brought back in)
state.wipeMode = state.wipeMode or "Only Player 1 stays: the others leave, the game's game over"
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_wipe", page = 12,
    label = "When everyone is down (co-op)",
    options = { "Only Player 1 stays: the others leave, the game's game over", "Everyone gets back up (no reload)", "Reload the checkpoint (game)" },
    get = function() return state.wipeMode end,
    set = function(v) state.wipeMode = v; log("Trainer: when everyone is down: %s", v) end }

-- Players 3 / 4 running Player 2's lock-on, PK reach and zap code: off until a 3-player test
-- shows whether it's what broke everyone's aim and Player 2's PK (On / Off on the Test tab)
if state.p34Jobs == nil then state.p34Jobs = false end
-- the Zap-O-Matic watcher: what each player's zap has locked, while they zap (a few lines)
CFG.ZAP_WATCH = true

-- Snapshots also say, for every player, where the game thinks their crosshair is and what
-- their aim is on (3-4 players: nobody fired where they aimed)
local origSnap = state.snapshot
if origSnap then
    state.snapshot = function(why)
        origSnap(why)
        pcall(function()
            local pcs = { OK.player1Controller(), state.p2, state.extraPlayers and state.extraPlayers[3], state.extraPlayers and state.extraPlayers[4] }
            for i = 1, 4 do
                local pc = pcs[i]
                if OK.valid(pc) then
                    local pawn = OK.getPawn(pc)
                    local tc = OK.subObj(pawn, "m_pTargetComponent") or OK.subObj(pawn, "TargetComponent") or OK.subObj(pawn, "m_pTargetSystemComponent")
                    local cx, cy, off, vx, vy, tgt = "?", "?", "?", "?", "?", "-"
                    pcall(function() local v = tc.m_vCrosshairScreenLocation; cx, cy = string.format("%.0f", v.X), string.format("%.0f", v.Y) end)
                    -- (that read gave ?: the HUD's own copy of the spot, which the reticles are drawn at)
                    if cx == "?" and OK.readXY then pcall(function()
                        local x, y = OK.readXY(OK.subObj(pc, "m_pGameplayToHud").m_vCrosshairScreenLocation)
                        if type(x) == "number" then cx, cy = string.format("%.0f", x), string.format("%.0f", y) end
                    end) end
                    pcall(function() off = string.format("%.3f", tc.m_fCrosshairOffsetY) end)
                    pcall(function() local a, b = pc:GetViewportSize(); vx, vy = tostring(a), tostring(b) end)
                    pcall(function() tgt = OK.shortName(tc.m_pCurrentTarget) or "-" end)
                    log("  aim P%d: crosshair (%s, %s), height offset %s, viewport %s x %s, target %s", i, cx, cy, off, vx, vy, tgt)
                end
            end
        end)
    end
end

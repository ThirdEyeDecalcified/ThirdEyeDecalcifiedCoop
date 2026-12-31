--[[
    Third Eye Decalcified Co-op - the game's own crowd around every player
    (Trainer > Co-op > "Living crowd around every player". On unless switched off.)

    The game works its crowd out around one player: only the 20 people, 20 cars and 20 animals
    nearest to that player are real, so the other players had stand-ins ("fake people"),
    sleeping people and parked things switched off. The pad DLL (padrouter/crowd.inl) makes the
    game's own code do the same for each player. This part only:
      - tells the DLL how full each player's crowd is (through padrouter_handshake.txt),
      - reads its answer (padrouter_crowd.txt) and sets state.crowdDll, which rests the older
        workarounds (everyone real, waking sleepers, mod-made crowds). With an older DLL there
        is no answer and those keep working as before,
      - logs a "crowd for all:" line every 30 s in co-op.
    CFG.CROWD_ALL = "Off" (or "Lighter", "Half") sets what it starts with.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log = OK.state, OK.CFG, OK.log
local FILE = "padrouter_crowd.txt"
local PERCENT = { ["Full (as in one player)"] = 100, ["Lighter (three quarters each)"] = 75, ["Half each"] = 50, ["Off (one player's crowd)"] = 0 }
local START = { Off = "Off (one player's crowd)", Lighter = "Lighter (three quarters each)", Half = "Half each" }
local mode = START[CFG.CROWD_ALL or ""] or "Full (as in one player)"

pcall(os.remove, FILE)
state.crowdToken = os.time() % 1000000000
state.crowdPercent = PERCENT[mode]
state.crowdDll = false

state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "w_crowdall", page = 12,
    label = "Living crowd around every player (real people, cars and animals)",
    options = { "Full (as in one player)", "Lighter (three quarters each)", "Half each", "Off (one player's crowd)" },
    get = function() return mode end,
    set = function(v)
        if not PERCENT[v] then return end
        mode = v
        state.crowdPercent = PERCENT[v]
        log("Crowd for every player: %s", v)
    end }

local function readAnswer()
    local f = io.open(FILE, "r")
    if not f then return nil end
    local text = f:read("*a") or ""
    f:close()
    if not text:find("\nend") then return nil end   -- (caught half-written: next time)
    local t = {}
    for k, v in text:gmatch("([%w]+)=([^\r\n]+)") do t[k] = v end
    return t
end

local logAt, said = 0, nil
OK.addTickJob("crowdAll", 5.0, function()
    local t = readAnswer()
    if t then
        -- (with one player in, the DLL is told 0 and only answers that it's there)
        local on = tonumber(t.token) == state.crowdToken and state.crowdPercent > 0
        state.crowdDll = on
        if on ~= said then
            said = on
            log("Crowd for every player: %s", on and "the pad DLL has it, from two players on (the older workarounds rest)" or "off")
        end
    end
    local n = t and tonumber(t.players) or 0
    if not state.crowdDll or n < 2 or os.clock() < logAt then return end
    logAt = os.clock() + 30
    local parts = {}
    for i = 1, n do parts[#parts + 1] = string.format("P%d %s", i, t["p" .. i] or "?") end
    log("crowd for all: real people / all people within 60 m: %s. Allowed now (cars,people,animals) %s, one player's %s; %s us a frame",
        table.concat(parts, ", "), t.limits or "?", t.base or "?", t.us or "?")
end)

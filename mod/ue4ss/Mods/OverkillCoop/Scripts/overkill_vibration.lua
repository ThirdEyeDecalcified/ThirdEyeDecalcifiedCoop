--[[
    Third Eye Decalcified Co-op - each controller only shakes for what happens near its own player

    In co-op, controller vibration meant for one player reached other players' controllers too.
    The game plays most of its vibration as "force feedback parts" placed in the world (its
    effect bank: a gun firing, an explosion, the jetpack). Unreal shakes every player's
    controller for such a part, scaled by how far that player's camera is from it, but only
    when the part has a distance setting. Without one it shakes every controller at full
    strength, wherever they are. That's the shared vibration.

    The fix: every new force feedback part gets a distance setting: full strength within
    CFG.VIBE_NEAR (9 m) of a player's camera, fading to nothing over CFG.VIBE_FADE (6 m) more.
    New parts are noted as they're made (the note only remembers them) and given the setting
    a moment later; a slow sweep catches any made before this file loaded.

    It also logs, a limited number of times, which player's controller had vibration played
    straight on it and what it was ("Vibration:" lines), so if a controller still shakes for
    another player's events, the log shows where it came from.
    Trainer > Test run > "Vibration: each controller only for its own player" turns it off.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local vb = { on = CFG.VIBE_SPLIT ~= false, queue = {}, done = {}, fixed = 0, logs = 0, last = {}, sweepAt = 0 }
local MAXLOG = CFG.VIBE_LOG_LINES or 60
local function vlog(fmt, ...)
    if vb.logs >= MAXLOG then return end
    vb.logs = vb.logs + 1
    log("Vibration: " .. fmt, ...)
end

local function settings()
    local near, fade = CFG.VIBE_NEAR or 900, CFG.VIBE_FADE or 600
    return { DistanceAlgorithm = 0, AttenuationShape = 0, dBAttenuationAtMax = -60,
        AttenuationShapeExtents = { X = near, Y = 0, Z = 0 }, ConeOffset = 0, FalloffDistance = fade }
end

local function fix(c)
    if not valid(c) then return end
    local k = OK.keyOf(c)
    if not k or vb.done[k] then return end
    vb.done[k] = true
    local had = nil
    pcall(function() had = c.AttenuationSettings end)
    local ok, err = pcall(function() c:AdjustAttenuation(settings()) end)
    if ok then
        vb.fixed = vb.fixed + 1
        if vb.fixed <= 5 or vb.fixed % 50 == 0 then
            local owner, fx = "?", "?"
            pcall(function() owner = OK.shortName(c:GetOwner()) or "?" end)
            pcall(function() fx = OK.shortName(c.ForceFeedbackEffect) or "none yet" end)
            vlog("part %d made local to its spot (on %s, effect %s, it had its own distance setting: %s)",
                vb.fixed, owner, fx, valid(had) and "yes" or "no")
        end
    else
        vlog("couldn't give a part a distance setting: %s", tostring(err))
    end
end

-- new parts: only noted here (nothing else done while the game is making them)
local okN = pcall(function()
    NotifyOnNewObject("/Script/Engine.ForceFeedbackComponent", function(c)
        if vb.on then vb.queue[#vb.queue + 1] = c end
    end)
end)
log("Vibration: each controller only for its own player %s (new parts %s)", vb.on and "on" or "off", okN and "watched" or "not watched: sweep only")

OK.addTickJob("vibeSplit", 0.03, function()
    if not vb.on then vb.queue = {} return end
    if #vb.queue > 0 then
        local q = vb.queue
        vb.queue = {}
        for _, c in ipairs(q) do pcall(fix, c) end
    end
    local now = os.clock()
    if now >= vb.sweepAt then
        vb.sweepAt = now + (okN and 10 or 1)
        pcall(function() for _, c in ipairs(FindAllOf("ForceFeedbackComponent") or {}) do fix(c) end end)
    end
end)

-- what's played straight on each controller (logged when it changes)
OK.addTickJob("vibeLog", 0.5, function()
    if vb.logs >= MAXLOG then return end
    local pcs = state.allPCs and state.allPCs() or {}
    if #pcs < 2 then return end
    for i, pc in ipairs(pcs) do
        if valid(pc) then
            local names = {}
            pcall(function()
                local arr = pc.ActiveForceFeedbackEffects
                local n = arr:GetArrayNum()
                for j = 1, math.min(n, 4) do
                    local e = nil
                    pcall(function() e = arr[j].ForceFeedbackEffect end)
                    names[#names + 1] = valid(e) and (OK.shortName(e) or "?") or "?"
                end
            end)
            local s = table.concat(names, ", ")
            if s ~= (vb.last[i] or "") then
                vb.last[i] = s
                if s ~= "" then vlog("played straight on P%d's controller: %s", i, s) end
            end
        end
    end
end)

OK.onWorldChange(function() vb.done, vb.queue, vb.last = {}, {}, {} end)

state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_vibesplit", page = 15,
    label = "Vibration: each controller only for its own player (off = the game's own)",
    options = { "On", "Off" },
    get = function() return vb.on and "On" or "Off" end,
    set = function(v)
        vb.on = (v == "On")
        log("Vibration: each controller only for its own player %s", vb.on and "on" or "off (parts already changed keep their setting until the next level)")
    end }

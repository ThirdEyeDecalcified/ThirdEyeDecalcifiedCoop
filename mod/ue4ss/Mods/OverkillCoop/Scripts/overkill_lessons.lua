--[[
    Third Eye Decalcified Co-op - TEST: lessons from Reprobed (the sequel's mod), each its own
    switch on Trainer > Test run, all off unless picked.

    - "AI attack targets (blackboard)": the mod asks AI controllers for their blackboard with a
      GetBlackboardComponent call this engine doesn't have (only the plain Blackboard field), so
      every one of those 13 places quietly did nothing: a puppet's attacks never got the spot
      you aim at, bodyguards never got who to defend, Riot Hysteria brawlers and armed chasers
      never got a target. On: they use the Blackboard field. People may fight differently.
    - "Clean up memory while time is frozen": the game clears away unused things every 60 s
      of game time. With the trainer open the world runs at 0.0001 speed, so that never comes
      round; in Reprobed, objects piled up and the game crashed at the engine's limit. On: a
      clean-up every 15 s while the world runs below 0.9 speed. (No crash here has shown this:
      a precaution.)
    - "Name every stall": any time the game stands still 0.3 s or more outside the mod's own
      jobs, or a job of ours takes over 80 ms, the log says so and names it ("stall:" and
      "slow job:" lines, up to 150), with the trainer page if it's open.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local L = { gc = false, gcAt = 0, gcs = 0 }

OK.addTickJob("lessonGC", 1.0, function()
    if not L.gc then return end
    local now = os.clock()
    if now < L.gcAt then return end
    local d = 1
    pcall(function() d = OK.getStatics():GetGlobalTimeDilation(OK.getWorld()) end)
    if type(d) ~= "number" or d >= 0.9 then return end
    L.gcAt = now + 15
    local t0 = os.clock()
    local ok, err = pcall(function() StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):CollectGarbage() end)
    L.gcs = L.gcs + 1
    if L.gcs <= 10 or not ok then
        log("Memory clean-up while time is slowed to %.4f: %s (%d ms)", d, ok and "done" or ("failed: " .. tostring(err)), math.floor((os.clock() - t0) * 1000 + 0.5))
    end
end)

state.trainerExtras = state.trainerExtras or {}
local function row(key, label, get, set)
    state.trainerExtras[#state.trainerExtras + 1] = { key = key, page = 15, label = label, options = { "Off", "On" },
        -- (build 333: the blackboard fix is on the Fixes row now)
        show = key == "x_bbfix" and function() return CFG.TRAINER_SPLIT_FIXES == true end or nil,
        get = function() return get() and "On" or "Off" end,
        set = function(v) set(v == "On"); log("Test run: %s %s", label, v) end }
end
row("x_bbfix", "TEST  AI attack targets through the blackboard (puppets, bodyguards, brawlers)",
    function() return state.bbFix == true end, function(on) state.bbFix = on end)
row("x_gcfrozen", "TEST  Clean up memory every 15 s while time is frozen or slowed",
    function() return L.gc end, function(on) L.gc = on; L.gcAt = 0 end)
row("x_stalllog", "TEST  Name every stall in the log",
    function() return state.stallLog == true end, function(on) state.stallLog = on; state.stallSaid = 0 end)

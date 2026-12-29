--[[
    Third Eye Decalcified Co-op - tidying the trainer (build 330)

    Every row on Test run and on the long pages gets a plan, shown at the end of its name in
    the trainer, so Keaton can see it while playing:
      keep           finished, stays where it is (no tag shown)
      always on?     a fix that may not need a switch any more (Keaton decides)
      bundle         one of several related fixes that could go behind one row (Keaton decides)
      move: <page>   belongs on another page (moved in build 331, settings kept)
      still testing  nobody has tried it in play yet, or it's being tuned
      remove?        looks unused or replaced (Keaton decides)
    Rows with no plan here keep their place. CFG.TRAINER_PLAN_TAGS = false hides the tags.
    Plans are from what Keaton has said, his saved settings and the logs: anything not tried
    in play yet is "still testing".
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG = OK.state, OK.CFG

local P = {}
local function plan(tag, keys) for _, k in ipairs(keys) do P[k] = tag end end

-- Test run
-- (build 333, Keaton's answers: quick loading always on, the Fixes row, the 3D spider legs the
-- normal look, the box / leg test models and Test run's copies gone; vibration waits for a test)
plan("always on once tested", { "x_vibesplit" })
plan("still testing: the AI part", { "x_fixes" })
plan("still testing", { "x_keepprimary", "x_crowdfill", "x_dragon", "x_hystgun", "x_gcfrozen", "x_stalllog", "x_model" })
plan("move: Tuning", { "t_chainthin", "t_chainbend", "t_chainspeed", "t_chainsecs", "t_ringcount", "t_ringsmall", "t_ringbig",
    "t_ringlife", "t_ringgrow", "t_chainend", "t_chainlay", "t_chainkind", "x_testkill", "x_stalllog" })
-- Combat & Powers: the wanted level and the enemies the mod adds go to their own page
plan("move: Enemies", { "wanted", "c_alertmore", "c_alert3rockets", "c_alert4robots", "c_alert4bosses", "c_alert3tommy", "c_alert4energy",
    "c_alertlimit", "c_alertpace", "c_mindalert", "c_bosscap", "c_jets", "c_jetsnow", "c_heli", "x_ff", "w_farresponse" })
plan("still testing", { "x_pkbob", "x_pkheldhurt", "x_pkfloat", "x_leash", "c_contagious", "x_pvp", "f_matrix", "x_guardside", "v_traffic",
    "w_boom", "w_build", "w_wake", "w_extracrowd", "x_p34jobs", "x_party" })
-- World: the sky and light rows go with how things look
plan("move: Display & camera", { "v_fog", "v_fogwanted", "v_bloom", "v_sun", "v_shafts", "w_fogcol", "w_suncol", "w_skypic", "w_skypicbright",
    "w_skypicspin", "w_mothership", "w_nightlights" })
-- the people and cars around both players: a co-op matter
plan("move: Co-op", { "w_realrange", "w_mainplayer", "w_extracrowd", "w_wake", "w_npcbars" })
-- three ways to fix the radars: keep the one that works
plan("still testing: one of 3 radar fixes", { "w_radarcentre", "w_ownradar" })
-- (rows that would be both moved and still testing show the move; the list above wins last)
P.w_extracrowd, P.w_wake = "move: Co-op (still testing)", "move: Co-op (still testing)"
-- (build 334, from the 333 test's log: what the data showed)
P.x_stalllog = "move: Tuning (works)"
P.c_heli = "move: Enemies (works: a thrown car brings it down)"
P.c_jets = "move: Enemies (works)"
P.x_ff = "move: Enemies (works: soldiers' shots hit people)"
P.c_alert3tommy = "move: Enemies (works)"
P.c_alert4energy = "move: Enemies (not seen yet: needs wanted level 4)"
P.c_jetsnow = "move: Enemies (still testing: the bombers' blast is new)"
P.w_farresponse = "move: Enemies (needs a co-op test)"
P.w_mainplayer = "move: Co-op (needs a co-op test)"
P.w_wake = "move: Co-op (still testing: nothing in the log yet)"

state.rowPlan = P
function state.rowPlanTag(key)
    if CFG.TRAINER_PLAN_TAGS == false then return "" end
    local p = P[key]
    if not p and type(key) == "string" and key:sub(1, 2) == "t_" and not key:find("^t_chain") and not key:find("^t_ring") then
        p = "a copy: its own row is on its page"
    end
    return p and ("   [plan: " .. p .. "]") or ""
end

-- Build 331: the moves done (no change to what any row does; saved settings are by the row's
-- key, so they carry over). Two new pages: Enemies (the wanted level and every enemy the mod
-- adds) after Combat & Powers, and Tuning (the mind chain's look and test tools) near the end.
-- CFG.TRAINER_MOVES = false puts every row back where it was.
local PAGE_NO = { ["Enemies"] = 18, ["Tuning"] = 19, ["Display & camera"] = 3, ["Co-op"] = 12 }
local MOVE = {}
for k, tag in pairs(P) do
    local to = tag:match("^move: ([^%(]+)")
    to = to and to:gsub("%s+$", "")
    if to and PAGE_NO[to] then MOVE[k] = PAGE_NO[to] end
end
state.rowMove = CFG.TRAINER_MOVES ~= false and MOVE or {}
-- (moved: the tag now says where it came from, not where it's going)
if CFG.TRAINER_MOVES ~= false then
    for k, tag in pairs(P) do
        if MOVE[k] then
            local rest = tag:match("%((.-)%)")
            P[k] = rest and ("moved here; " .. rest) or nil
        end
    end
end

-- THE FIXES ROW (build 333): the turning fix and the AI attack-target (blackboard) fix behind
-- one row on Welcome. "Turning fix only" is how it was (the blackboard fix was off).
state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_fixes", page = 1,
    label = "Fixes: turning (face where you walk after aiming) and AI attack targets (puppets, bodyguards, brawlers)",
    options = { "Turning fix only (as before)", "Both on", "Both off" },
    get = function()
        local t, b = not state.turnGuardOff, state.bbFix == true
        if t and b then return "Both on" elseif not t and not b then return "Both off" end
        return "Turning fix only (as before)"
    end,
    set = function(v)
        state.turnGuardOff = (v == "Both off")
        state.bbFix = (v == "Both on")
        OK.log("Trainer: fixes %s", v)
    end }

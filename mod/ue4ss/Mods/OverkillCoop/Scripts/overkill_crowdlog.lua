--[[
    Third Eye Decalcified Co-op - crowd check (LOGGING ONLY, changes nothing in the game)
    Question: does the game's crowd measure each person's distance from Player 1 only? Far
    from Player 1 the streets are empty. Each person on the crowd manager's list
    (TrafficCrowdManager.m_apAgents) carries the distance the game last measured for them
    (m_pAttachedEntity.m_fLastViewDistance). This compares that number with the real distance
    to every player. Build 316: for EVERY player (Player 1 too), how many people are within
    60 m, how many have a body / are asleep / have none, and whose distance they carry; and
    which player the game treats as "primary" (Keaton: the crowd seems to follow the newest
    player and leave Player 1's streets when Player 1 is no longer primary).

    Only with 2+ players, once every CROWD_LOG_EVERY seconds (default 30), reading the list in
    small chunks (40 people a step) so no single frame pays for it. One "crowd:" line per pass.
    CFG.CROWD_LOG = false turns it off.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
if CFG.CROWD_LOG == nil then CFG.CROWD_LOG = true end
local CHUNK, NEAR, FAR_FROM_P1 = 40, 6000, 15000   -- (near another player: 60 m; far from Player 1: 150 m)

local pass = nil        -- the pass running now
local nextAt = 60       -- (the first one a minute in, once a map has settled)
local shown = 0

local function playersXY()
    local list = {}
    for i, pc in ipairs(state.allPCs and state.allPCs() or {}) do
        local p = valid(pc) and OK.getPawn(pc) or nil
        if valid(p) then
            local ok, l = pcall(function() return p:K2_GetActorLocation() end)
            if ok and l then list[#list + 1] = { i = i, x = l.X, y = l.Y, z = l.Z } end
        end
    end
    return list
end

local function dist(a, x, y, z) local dx, dy, dz = a.x - x, a.y - y, a.z - z; return math.sqrt(dx * dx + dy * dy + dz * dz) end

local function finish(p)
    local parts = {}
    for _, q in ipairs(p.pl) do
        local c = p.per[q.i]
        local match = {}
        for j, n in pairs(c.from) do match[#match + 1] = string.format("P%d %d", j, n) end
        table.sort(match)
        parts[#parts + 1] = string.format("P%d: %d near (%d with a body, %d asleep, %d no body), distance from [%s], unclear %d",
            q.i, c.near, c.body, c.hib, c.none, table.concat(match, ", "), c.unclear)
    end
    log("crowd: %d on the list, primary player P%s. Within 60 m of each: %s%s", p.n, tostring(p.primary or "?"),
        table.concat(parts, " | "), #p.samples > 0 and (". e.g. " .. table.concat(p.samples, "; ")) or "")
end

local function primaryOf(pl)
    local who = nil
    pcall(function()
        local pp = FindFirstOf("GameStateBase").m_pLastKnownPrimaryPlayerPawn
        if not valid(pp) then return end
        local k = OK.keyOf(pp)
        for i, pc in ipairs(state.allPCs()) do
            local pw = valid(pc) and OK.getPawn(pc) or nil
            if valid(pw) and OK.keyOf(pw) == k then who = i end
        end
    end)
    return who
end

OK.addTickJob("crowdViewLog", 0.1, function()
    if CFG.CROWD_LOG == false or state.crowdDll then pass = nil return end   -- (overkill_crowdall logs it then, for free)
    local now = os.clock()
    if not pass then
        if now < nextAt then return end
        nextAt = now + (CFG.CROWD_LOG_EVERY or 30)
        local pl = playersXY()
        if #pl < 2 or pl[1].i ~= 1 then return end
        local gs = FindFirstOf("GameStateBase")
        local okT, tm = pcall(function() return gs:GetTrafficCrowdManager() end)
        if not (okT and valid(tm)) then return end
        local okN, n = pcall(function() return tm.m_apAgents:GetArrayNum() end)
        if not (okN and n and n > 0) then return end
        local per = {}
        for _, q in ipairs(pl) do per[q.i] = { near = 0, body = 0, hib = 0, none = 0, from = {}, unclear = 0 } end
        pass = { tm = tm, n = n, at = 1, pl = pl, per = per, samples = {}, primary = primaryOf(pl) }
        return
    end
    local p = pass
    if not valid(p.tm) then pass = nil return end
    local okN, n = pcall(function() return p.tm.m_apAgents:GetArrayNum() end)
    if not okN or not n then pass = nil return end
    local last = math.min(n, p.at + CHUNK - 1)
    local pl = p.pl
    for k = p.at, last do
        pcall(function()
            local ag = p.tm.m_apAgents[k]
            if not valid(ag) or ag.m_bBeingDestroyed == true then return end
            local l = ag.m_vAgentLocation
            local x, y, z = l.X, l.Y, l.Z
            local d = {}
            local nearest, nd = nil, nil
            for _, q in ipairs(pl) do
                d[q.i] = dist(q, x, y, z)
                if not nd or d[q.i] < nd then nearest, nd = q.i, d[q.i] end
            end
            if nd >= NEAR then return end
            local c = p.per[nearest]
            c.near = c.near + 1
            local ent = ag.m_pAttachedEntity
            local body, hib = false, false
            if valid(ent) then
                pcall(function() body = valid(ent.m_pAttachedActor) end)
                pcall(function() hib = valid(ent.m_pHibernatedActor) end)
            end
            if body then c.body = c.body + 1 elseif hib then c.hib = c.hib + 1 else c.none = c.none + 1 end
            -- whose distance the game measured this person by: the player it matches best
            local okV, v = false, nil
            if valid(ent) then okV, v = pcall(function() return ent.m_fLastViewDistance end) end
            if okV and type(v) == "number" and v > 0 then
                local best, be = nil, nil
                for i, di in pairs(d) do
                    local e = math.abs(v - di)
                    if not be or e < be then best, be = i, e end
                end
                if be < math.max(1000, v * 0.1) then c.from[best] = (c.from[best] or 0) + 1 else c.unclear = c.unclear + 1 end
                if #p.samples < 4 and nearest ~= 1 then
                    p.samples[#p.samples + 1] = string.format("by P%d: game %.0f m, to P1 %.0f m, to P%d %.0f m", nearest, v / 100, d[1] / 100, nearest, nd / 100)
                end
            else
                c.unclear = c.unclear + 1
            end
        end)
    end
    p.at = last + 1
    if p.at > n then
        pass = nil
        if shown < 40 then shown = shown + 1; finish(p) end
    end
end)
OK.onWorldChange(function() pass = nil; nextAt = os.clock() + 60 end)

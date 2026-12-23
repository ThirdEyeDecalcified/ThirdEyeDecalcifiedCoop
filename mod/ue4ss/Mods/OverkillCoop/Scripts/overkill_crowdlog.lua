--[[
    Third Eye Decalcified Co-op - crowd check (LOGGING ONLY, changes nothing in the game)
    Question: does the game's crowd measure each person's distance from Player 1 only? Far
    from Player 1 the streets are empty. Each person on the crowd manager's list
    (TrafficCrowdManager.m_apAgents) carries the distance the game last measured for them
    (m_pAttachedEntity.m_fLastViewDistance). This compares that number with the real distance
    to Player 1 and to the nearest other player, for people near Players 2-4.
    If people standing beside Player 2 carry Player 1's distance, the crowd is worked out
    from Player 1 alone.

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
    local r = p.r
    log("crowd: %d people on the list; %d near Players 2-4 and over 150 m from Player 1: game distance matches Player 1 for %d, the nearer player for %d, neither for %d (no distance: %d). Hibernated near others: %d, near Player 1: %d%s",
        p.n, r.near, r.p1, r.mine, r.neither, r.none, r.hibOther, r.hibP1,
        #r.samples > 0 and (". e.g. " .. table.concat(r.samples, "; ")) or "")
end

OK.addTickJob("crowdViewLog", 0.1, function()
    if CFG.CROWD_LOG == false then pass = nil return end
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
        pass = { tm = tm, n = n, at = 1, pl = pl,
            r = { near = 0, p1 = 0, mine = 0, neither = 0, none = 0, hibOther = 0, hibP1 = 0, samples = {} } }
        return
    end
    local p = pass
    if not valid(p.tm) then pass = nil return end
    local okN, n = pcall(function() return p.tm.m_apAgents:GetArrayNum() end)
    if not okN or not n then pass = nil return end
    local last = math.min(n, p.at + CHUNK - 1)
    local r, pl = p.r, p.pl
    for k = p.at, last do
        pcall(function()
            local ag = p.tm.m_apAgents[k]
            if not valid(ag) or ag.m_bBeingDestroyed == true then return end
            local l = ag.m_vAgentLocation
            local x, y, z = l.X, l.Y, l.Z
            local d1 = dist(pl[1], x, y, z)
            local dO, who = nil, nil
            for j = 2, #pl do
                local d = dist(pl[j], x, y, z)
                if not dO or d < dO then dO, who = d, pl[j].i end
            end
            local ent = ag.m_pAttachedEntity
            local hib = false
            if valid(ent) then
                local okH, h = pcall(function() return ent.m_pHibernatedActor end)
                hib = okH and valid(h) or false
            end
            if dO and dO < NEAR and d1 > FAR_FROM_P1 then
                r.near = r.near + 1
                if hib then r.hibOther = r.hibOther + 1 end
                local okV, v = false, nil
                if valid(ent) then okV, v = pcall(function() return ent.m_fLastViewDistance end) end
                if not (okV and type(v) == "number" and v > 0) then
                    r.none = r.none + 1
                else
                    local e1, eO = math.abs(v - d1), math.abs(v - dO)
                    local tol = math.max(1000, v * 0.1)
                    if e1 < eO and e1 < tol then r.p1 = r.p1 + 1
                    elseif eO <= e1 and eO < tol then r.mine = r.mine + 1
                    else r.neither = r.neither + 1 end
                    if #r.samples < 4 then
                        r.samples[#r.samples + 1] = string.format("game %.0f m, to P1 %.0f m, to P%d %.0f m", v / 100, d1 / 100, who, dO / 100)
                    end
                end
            elseif d1 < NEAR and hib then
                r.hibP1 = r.hibP1 + 1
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

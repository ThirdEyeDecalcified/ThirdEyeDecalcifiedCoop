--[[
    Third Eye Decalcified Co-op - TEST: a real crowd around the players the game's crowd skips
    (Trainer > Test run > "Real crowd for skipped players". Off unless picked.)

    What the Dec 23 co-op run showed (build 316's "crowd:" lines): the game's crowd is worked out
    from its "primary player" only (Player 2 all that run). People beside the other players are
    measured from the primary one, so they're asleep or have no body: the fake people.
    Making Player 1 primary again was tried in earlier builds and the game kept taking it back
    (and crashes came back). The old "Extra real crowd" made people who just stood about.

    This test, every 4 s, for each player who isn't the primary one:
      - makes people of the kinds the crowd is using right now near the primary player (so
        they're loaded), 25-50 m from that player, on the ground, a couple at a time, up to the
        chosen number within 60 m. The game's own civilians carry the crowd's path part, so a
        new one should join the crowd and walk its routes like vanilla people. Each one's
        switch to a far-away stand-in is turned off (the per-person LOD switch the wake-up job
        uses), so the primary player's distance can't make it fake.
      - logs whether each new person joined the crowd (its path part has an agent), how many
        fake people (asleep / no body) are still within 60 m, and what it made.
    People it made are taken away once no player is within 150 m, and when it's switched off.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local PAGE = 15
local cf = { mode = "Off", made = {}, kindsAt = -10, kinds = {}, logs = 0 }
local COUNTS = { ["Off"] = 0, ["6 people"] = 6, ["10 people"] = 10, ["16 people"] = 16 }
local NEAR, KEEP = 6000, 15000

local function locOf(a) local ok, l = pcall(function() return a:K2_GetActorLocation() end); return ok and l or nil end
local function d2(a, b) return (a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2 end

local function players()
    local list = {}
    for i, pc in ipairs(state.allPCs and state.allPCs() or {}) do
        local p = valid(pc) and OK.getPawn(pc) or nil
        local l = valid(p) and locOf(p) or nil
        if l then list[#list + 1] = { i = i, pawn = p, l = l, pc = pc } end
    end
    return list
end

local function primaryIndex(pl)
    local who = nil
    pcall(function()
        local pp = FindFirstOf("GameStateBase").m_pLastKnownPrimaryPlayerPawn
        if not valid(pp) then return end
        local k = OK.keyOf(pp)
        for _, q in ipairs(pl) do if OK.keyOf(q.pawn) == k then who = q.i end end
    end)
    return who
end

local function groundAt(x, y, z)
    local g = nil
    pcall(function()
        local hit = {}
        local okT = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):LineTraceSingle(OK.getWorld(),
            { X = x, Y = y, Z = z + 800 }, { X = x, Y = y, Z = z - 2000 }, 0, false, {}, 0, hit, true,
            { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        local hp = hit.ImpactPoint or hit.Location
        if okT and hp and type(hp.Z) == "number" then g = { X = hp.X, Y = hp.Y, Z = hp.Z } end
    end)
    return g
end

-- the kinds of real people (with a body, civilians) the crowd has around the primary player now
local function kindsNear(tm, at)
    local now = os.clock()
    if now - cf.kindsAt < 20 and #cf.kinds > 0 then return cf.kinds end
    cf.kindsAt = now
    local kinds, seen = {}, {}
    pcall(function()
        local arr = tm.m_apAgents
        local n = math.min(arr:GetArrayNum(), 400)
        for k = 1, n do
            if #kinds >= 10 then break end
            local ag = arr[k]
            if valid(ag) and ag.m_bBeingDestroyed ~= true then
                local l = ag.m_vAgentLocation
                if d2({ X = l.X, Y = l.Y, Z = l.Z }, at) < 12000 ^ 2 then
                    local ent = ag.m_pAttachedEntity
                    local a = valid(ent) and ent.m_pAttachedActor or nil
                    if valid(a) then
                        local c = a:GetClass()
                        local cn = valid(c) and OK.nameOf(c) or ""
                        if cn:find("Civilian", 1, true) and not seen[cn] then seen[cn] = true; kinds[#kinds + 1] = c end
                    end
                end
            end
        end
    end)
    cf.kinds = kinds
    return kinds
end

local function agentPart(a)
    local part = nil
    pcall(function()
        local cls = StaticFindObject("/Script/BFGCore.BFGNetworkPathAgentComponent")
        if valid(cls) then local c = a:GetComponentByClass(cls); if valid(c) then part = c end end
    end)
    return part
end

local function fakesNear(tm, at)
    local fake = 0
    pcall(function()
        local arr = tm.m_apAgents
        local n = math.min(arr:GetArrayNum(), 600)
        for k = 1, n do
            local ag = arr[k]
            if valid(ag) and ag.m_bBeingDestroyed ~= true then
                local l = ag.m_vAgentLocation
                if d2({ X = l.X, Y = l.Y, Z = l.Z }, at) < NEAR ^ 2 then
                    local ent = ag.m_pAttachedEntity
                    local body = false
                    if valid(ent) then pcall(function() body = valid(ent.m_pAttachedActor) end) end
                    if not body then fake = fake + 1 end
                end
            end
        end
    end)
    return fake
end

local function removeAll()
    for _, e in ipairs(cf.made) do
        if valid(e.part) then pcall(function() e.part:SetLODEnabled(true) end) end
        if valid(e.a) then pcall(function() e.a:K2_DestroyActor() end) end
    end
    cf.made = {}
end
OK.onWorldChange(function() cf.made = {}; cf.kinds = {}; cf.kindsAt = -10 end)

state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_crowdfill", page = PAGE,
    label = "TEST  Real crowd for the players the game's crowd skips (co-op)",
    options = { "Off", "6 people", "10 people", "16 people" },
    get = function() return cf.mode end,
    set = function(v) cf.mode = v; log("Crowd fill: %s", v); if v == "Off" then OK.runGame("crowdFillOff", removeAll) end end }

OK.addTickJob("crowdFill", 4.0, function()
    local want = COUNTS[cf.mode] or 0
    if state.crowdDll then want = 0 end   -- (the game's own crowd is around every player: overkill_crowdall)
    if want == 0 then if #cf.made > 0 then removeAll() end return end
    local pl = players()
    if #pl < 2 then removeAll() return end
    local prim = primaryIndex(pl)
    local primary = nil
    for _, q in ipairs(pl) do if q.i == prim then primary = q end end
    if not primary then return end
    -- keep the ones still near a player; say once whether each joined the crowd
    local alive = {}
    for _, e in ipairs(cf.made) do
        local l = valid(e.a) and locOf(e.a) or nil
        local keep = false
        if l then for _, q in ipairs(pl) do if d2(l, q.l) < KEEP ^ 2 then keep = true end end end
        if keep then
            if not e.checked and os.clock() - e.at > 2 then
                e.checked = true
                local joined = false
                pcall(function() joined = valid(e.part) and valid(e.part.m_pAgent) end)
                cf.joined = (cf.joined or 0) + (joined and 1 or 0)
                cf.checkedN = (cf.checkedN or 0) + 1
            end
            alive[#alive + 1] = e
        else
            if valid(e.part) then pcall(function() e.part:SetLODEnabled(true) end) end
            if valid(e.a) then pcall(function() e.a:K2_DestroyActor() end) end
        end
    end
    cf.made = alive
    local gs = FindFirstOf("GameStateBase")
    local okT, tm = pcall(function() return gs:GetTrafficCrowdManager() end)
    if not (okT and valid(tm)) then return end
    local kinds = kindsNear(tm, primary.l)
    if #kinds == 0 then return end
    local report = {}
    for _, q in ipairs(pl) do
        if q.i ~= prim then
            local near = 0
            for _, e in ipairs(cf.made) do local l = locOf(e.a); if l and d2(l, q.l) < NEAR ^ 2 then near = near + 1 end end
            local made = 0
            for _ = 1, math.min(2, want - near) do
                local ang, r = math.random() * 2 * math.pi, 2500 + math.random() * 2500
                local g = groundAt(q.l.X + math.cos(ang) * r, q.l.Y + math.sin(ang) * r, q.l.Z)
                if g then
                    local cls = kinds[math.random(#kinds)]
                    local yaw = math.random() * 2 * math.pi
                    local xf = { Rotation = { X = 0, Y = 0, Z = math.sin(yaw / 2), W = math.cos(yaw / 2) },
                        Translation = { X = g.X, Y = g.Y, Z = g.Z + 100 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
                    local okS, a = pcall(function()
                        local st = OK.getStatics()
                        return st:FinishSpawningActor(st:BeginDeferredActorSpawnFromClass(OK.getWorld(), cls, xf, 1, nil), xf)
                    end)
                    if okS and valid(a) then
                        pcall(function() a:SpawnDefaultController() end)
                        local part = agentPart(a)
                        if part then pcall(function() part:SetLODEnabled(false) end) end
                        cf.made[#cf.made + 1] = { a = a, part = part, at = os.clock() }
                        made = made + 1
                    end
                end
            end
            report[#report + 1] = string.format("P%d: %d made now, %d of ours near, %d fake within 60 m", q.i, made, near + made, fakesNear(tm, q.l))
        end
    end
    if cf.logs < 30 and os.clock() >= (cf.logAt or 0) then
        cf.logs = cf.logs + 1
        cf.logAt = os.clock() + 30
        log("Crowd fill: primary P%d, %d kinds from its crowd; %s; joined the crowd: %d of %d checked",
            prim, #kinds, table.concat(report, " | "), cf.joined or 0, cf.checkedN or 0)
    end
end)

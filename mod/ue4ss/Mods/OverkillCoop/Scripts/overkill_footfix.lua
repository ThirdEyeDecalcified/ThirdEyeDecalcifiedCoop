--[[
    Third Eye Decalcified Co-op - Crypto's own moves back after the saucer

    Bug (Keaton, Dec 29): going from the saucer to on foot and back can leave Crypto with no
    on-screen prompts for his basic moves, and the moves themselves don't work. That's what
    the game's input locks do (groups 0 movement, 1 weapons, 2 abilities, 3 camera, 4 other,
    in m_aLockedGroups on the input actions part): a locked group's moves are off and their
    prompts hidden. The saucer adds locks on the way in, and the mod's own ways in and out
    (possessing a saucer straight away, its wheel locks) don't always line up with the
    game's own taking off and landing, so some can stay behind.

    The fix: whenever a player goes from on foot into a saucer, the locks on his on-foot
    body and on his controller are written down. A moment after he's back on foot (and again
    a little later), any lock that wasn't there before he got in is taken off, and the log
    says which ("Foot fix:" lines). Locks the game had on before (a mission's rules) stay.
    CFG.FOOT_LOCK_FIX = false only logs them.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local F = {}        -- per player slot: { inUfo, walker, pre = { [key] = list }, fixAt = {times} }
local said = 0
local function flog(fmt, ...) if said < 80 then said = said + 1; log("Foot fix: " .. fmt, ...) end end

local function inSaucer(p) return valid(p) and (OK.nameOf(p) or ""):find("UFO") ~= nil end
local function iaOf(o) local ia = valid(o) and OK.subObj(o, "m_pInputActionsComponent") or nil; return valid(ia) and ia or nil end
local function locksOf(ia)
    local l = {}
    pcall(function() ia.m_aLockedGroups:ForEach(function(_, e) l[#l + 1] = e:get() end) end)
    return l
end
-- the locks in now that weren't in then (as many of each as there are extra)
local function extras(now, before)
    local left, out = {}, {}
    for _, g in ipairs(before or {}) do left[g] = (left[g] or 0) + 1 end
    for _, g in ipairs(now) do
        if (left[g] or 0) > 0 then left[g] = left[g] - 1 else out[#out + 1] = g end
    end
    return out
end
local function takeOff(ia, extra)
    local cur = locksOf(ia)
    for _, g in ipairs(extra) do
        for k = #cur, 1, -1 do if cur[k] == g then table.remove(cur, k) break end end
    end
    local ok = pcall(function()
        local arr = ia.m_aLockedGroups
        arr:Empty()
        for k, g in ipairs(cur) do arr[k] = g end
    end)
    pcall(function() ia:RefreshCache() end)
    return ok
end

local function check(i, f, pc, walker, why)
    for _, part in ipairs({ { "his body", walker }, { "his controller", pc } }) do
        local ia = iaOf(part[2])
        if ia then
            local k = OK.keyOf(ia)
            local now = locksOf(ia)
            local extra = extras(now, f.pre[k])
            if #extra > 0 then
                -- (the mod's own saucer locks are its own business, and come off by themselves)
                local fix = CFG.FOOT_LOCK_FIX ~= false
                local ok = fix and takeOff(ia, extra)
                flog("P%d %s: %s on %s still had {%s} from the saucer (before: {%s})%s", i, why,
                    "input locks", part[1], table.concat(extra, ","), table.concat(f.pre[k] or {}, ","),
                    fix and (ok and ": taken off" or ": couldn't take them off") or ": left (CFG.FOOT_LOCK_FIX off)")
            elseif why == "back on foot" and not f.toldClean then
                f.toldClean = true
                flog("P%d back on foot: %s's locks {%s}, as before", i, part[1], table.concat(now, ","))
            end
        end
    end
end

-- (build 337: the moves came back with the lock fix, but the on-foot prompts stayed blank -
-- Keaton: "hud icons still broken on foot but can still do my abilities". The HUD is told he's
-- on the ground the way the game's own landing does (OnSwitchedGroundMode), and its button
-- hints switched to on foot and drawn again. CFG.FOOT_HUD_FIX = false leaves the HUD alone)
local function hudBack(i, pc, pawn)
    if CFG.FOOT_HUD_FIX == false then return end
    local n, said2 = 0, {}
    for _, h in ipairs(FindAllOf("BPW_HUD_Base_C") or {}) do
        local own = nil
        pcall(function() own = h:GetOwningPlayer() end)
        if valid(h) and valid(own) and OK.keyOf(own) == OK.keyOf(pc) then
            n = n + 1
            said2[#said2 + 1] = "ground mode " .. (pcall(function() h:OnSwitchedGroundMode(pawn) end) and "told" or "failed")
            local hints = nil
            pcall(function() hints = h.BPW_UI_HUDGamepadHints end)
            if valid(hints) then
                said2[#said2 + 1] = "hints " .. (pcall(function() hints:SwitchToMode(true) end) and "on foot" or "failed")
                pcall(function() hints:UpdateAll() end)
            end
            pcall(function() local kh = h.BPW_UI_HUDKeyHints; if valid(kh) then kh:SwitchToMode(true); kh:UpdateAll() end end)
        end
    end
    flog("P%d back on foot: HUD %s", i, n > 0 and table.concat(said2, ", ") or "not found")
end

OK.addTickJob("footFix", 0.25, function()
    local now = os.clock()
    for i, pc in ipairs(state.allPCs and state.allPCs() or {}) do
        if valid(pc) then
            local f = F[i] or { pre = {} }
            F[i] = f
            local pawn = OK.getPawn(pc)
            local ufo = inSaucer(pawn)
            if ufo and not f.inUfo then
                -- getting in: what was locked on foot (from the body he just left, if known)
                f.inUfo, f.fixAt = true, nil
                local walker = valid(f.lastWalker) and f.lastWalker or nil
                f.walker = walker
                f.pre = {}
                for _, o in ipairs({ walker, pc }) do
                    local ia = iaOf(o)
                    if ia then f.pre[OK.keyOf(ia)] = f.lastLocks and f.lastLocks[OK.keyOf(ia)] or locksOf(ia) end
                end
            elseif not ufo and valid(pawn) then
                if f.inUfo then
                    f.inUfo, f.toldClean = false, false
                    f.fixAt = { now + 2.0, now + 5.0 }   -- (after the mod's own saucer locks have come off: 1 s)
                    f.hudAt = { now + 1.0, now + 3.0 }
                end
                -- on foot: kept up to date, so getting in uses the locks from just before
                f.lastWalker = pawn
                f.lastLocks = f.lastLocks or {}
                if not f.fixAt then
                    for _, o in ipairs({ pawn, pc }) do
                        local ia = iaOf(o)
                        if ia then f.lastLocks[OK.keyOf(ia)] = locksOf(ia) end
                    end
                end
                if f.hudAt and now >= f.hudAt[1] then
                    table.remove(f.hudAt, 1)
                    if #f.hudAt == 0 then f.hudAt = nil end
                    pcall(hudBack, i, pc, pawn)
                end
                if f.fixAt and now >= f.fixAt[1] then
                    table.remove(f.fixAt, 1)
                    pcall(check, i, f, pc, pawn, #f.fixAt == 1 and "back on foot" or "a few seconds on foot")
                    if #f.fixAt == 0 then f.fixAt = nil end
                end
            end
        end
    end
end)

OK.onWorldChange(function() F = {} end)

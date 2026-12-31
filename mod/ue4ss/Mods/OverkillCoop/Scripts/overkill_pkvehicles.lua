--[[
  PK ON OUR VEHICLES (build 366)

  Keaton: "Want to ensure all these modded vehicles can be PK like any other vehicle." The
  game's own PK only picks up things the game made PK-able; our vehicles are our own drawn
  shapes, so it never sees them (the Area 42 jet and bomber are the game's own planes under our
  paint, and PK already takes those). This is PK for ours, the way the mod's PK on players
  works: hold RB with one of our vehicles in the aim (within 45 m) and it's lifted - it floats
  where you look, at the distance you took it from; L3 pulls it in, R3 pushes it out. Let go of
  RB and it's thrown the way you're looking. The game's own PK stays off while you hold one.

  While held it does nothing of its own: no driving, flying or shooting; the soldiers aboard
  stay aboard. Thrown, it flies and falls until it hits the ground or a wall: the harder the
  hit, the more it's hurt (a hard enough throw wrecks it), with a blast where it lands. Then it
  goes back to fighting if it can.

  Each vehicle offers itself through state.pkReg[name] = function() returning a list of
  { key, name, r (its size), root, get() -> position, set(pos), hurt(dmg, what, at),
    flag (the table its own code checks .pk on), heavy (0..1, slower to lift) }.
  CFG.PK_VEHICLES = false: off.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function plog(fmt, ...) log("PK vehicles: " .. fmt, ...) end

state.pkReg = state.pkReg or {}
local held = {}       -- player slot -> { e, dist, fwd, last }
local thrown = {}     -- key -> { e, vel }
local was = {}
local NONE = { R = 0, G = 0, B = 0, A = 0 }

local function camOf(pc)
    local from, f = nil, nil
    pcall(function()
        local cm = pc.PlayerCameraManager
        from = cm:GetCameraLocation()
        local r = cm:GetCameraRotation()
        local y, p = math.rad(r.Yaw), math.rad(r.Pitch)
        f = { X = math.cos(p) * math.cos(y), Y = math.cos(p) * math.sin(y), Z = math.sin(p) }
    end)
    return from, f
end
local THROW_HURT = { majestic = 0.22, p1794 = 0.2, duster = 0.45, ontos = 0.45, helicopter = 0.55, avrocar = 0.7, airjeep = 0.7 }
local function everyone()
    local out = {}
    for _, reg in pairs(state.pkReg) do
        local ok, list = pcall(reg)
        if ok and type(list) == "table" then for _, e in ipairs(list) do out[#out + 1] = e end end
    end
    return out
end
local function takenBy(key)
    for s, h in pairs(held) do if h.e.key == key then return s end end
    return nil
end
local function trace(a, b, ign)
    local hp = nil
    pcall(function()
        local h = {}
        local ks = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        if ks:LineTraceSingleForObjects(OK.getWorld(), a, b, { 0 }, false, ign or {}, 0, h, true, NONE, NONE, 0) then
            local p = h.ImpactPoint or h.Location
            if p and type(p.X) == "number" then hp = { X = p.X, Y = p.Y, Z = p.Z } end
        end
    end)
    return hp
end
local function place(e, p)
    -- (build 384: a wreck's hidden box and anything else not riding on it go along)
    if e.extra then
        local o = e.get()
        if o then
            for _, a in ipairs(e.extra) do
                if valid(a) then pcall(function() local l = a:K2_GetActorLocation(); a:K2_SetActorLocation({ X = l.X + p.X - o.X, Y = l.Y + p.Y - o.Y, Z = l.Z + p.Z - o.Z }, false, {}, true) end) end
            end
        end
    end
    pcall(function() e.root:K2_SetActorLocation(p, false, {}, true) end)
    pcall(e.set, p)
end
-- (build 384) WRECKS ARE PK'D TOO. Keaton: "pk on dead vehicles is non existent". A vehicle
-- file gives its settled wreck with state.pkWreck(spec): lifted, held and thrown like the
-- living one, its hidden box carried along; landing restarts its clear-away time.
function state.pkWreck(s)
    return { key = s.key .. "_wreck", name = "wrecked " .. s.name, r = s.r, root = s.root, flag = s.flag, ign = s.ign,
        heavy = (s.heavy or 0) * 0.8, wreck = true, extra = s.extra, onLand = s.onLand,
        get = s.get, set = s.set }
end
-- (build 384) SWUNG INTO THINGS. Keaton: "they are not like normal game vehicles where I can smack
-- people with them while I hold them in pk". Held or thrown, a vehicle moving fast knocks down and
-- hurts the people it reaches (by its speed), shoves cars and hits our other vehicles. Never its
-- holder or its own crew, nor anyone already dead. CFG.PK_VEHICLE_SWING = false: off.
local swungAt = {}
OK.onWorldChange(function() swungAt = {} end)
local function swing(e, vel, by, now)
    if CFG.PK_VEHICLE_SWING == false or not vel then return end
    local sp = math.sqrt(vel.X ^ 2 + vel.Y ^ 2 + vel.Z ^ 2)
    if sp < (CFG.PK_SWING_SPEED or 450) then return end
    local p = e.get()
    local W = state.wx
    if not (p and W) then return end
    local r = (e.r or 300) + 80
    local ux, uy, uz = vel.X / sp, vel.Y / sp, vel.Z / sp
    local function hitOk(k) if (swungAt[k] or 0) > now then return false end; swungAt[k] = now + 1.0; return true end
    for _, n in ipairs((W.npcList and W.npcList()) or {}) do
        if valid(n) and not (by and n == by) then
            local okL, l = pcall(function() return n:K2_GetActorLocation() end)
            if okL and l and (l.X - p.X) ^ 2 + (l.Y - p.Y) ^ 2 < r * r and math.abs(l.Z - p.Z) < 260
                and not (state.seatHeld and state.seatHeld(n)) and not (state.deadChar and state.deadChar(n)) and hitOk(OK.keyOf(n)) then
                local amount = math.min(CFG.PK_SWING_DAMAGE_MAX or 150, sp / 25 * (1 + (e.heavy or 0)))
                if W.hurt then pcall(W.hurt, n, amount, by) end
                if valid(n) and W.fling then pcall(W.fling, n, { X = ux * sp * 0.7, Y = uy * sp * 0.7, Z = math.max(350, uz * sp * 0.5 + 350) }) end
            end
        end
    end
    for _, c in ipairs((W.carList and W.carList()) or {}) do
        if valid(c) then
            local okL, l = pcall(function() return c:K2_GetActorLocation() end)
            if okL and l and (l.X - p.X) ^ 2 + (l.Y - p.Y) ^ 2 < (r + 150) ^ 2 and math.abs(l.Z - p.Z) < 300 and hitOk(OK.keyOf(c)) then
                if W.fling then pcall(W.fling, c, { X = ux * sp * 0.6, Y = uy * sp * 0.6, Z = 300 }, true) end
            end
        end
    end
    for _, o in ipairs(everyone()) do
        if o.key ~= e.key and o.hurt and o.hpMax and not (o.flag and o.flag.pk) then
            local q = o.get()
            local rr = r + (o.r or 300)
            if q and (q.X - p.X) ^ 2 + (q.Y - p.Y) ^ 2 < rr * rr and math.abs(q.Z - p.Z) < 400 and hitOk("veh" .. o.key) then
                pcall(o.hurt, o.hpMax() * math.min(0.35, sp / 9000), "a swung " .. e.name, q)
                plog("the %s was hit by the swung %s", o.name, e.name)
            end
        end
    end
end
local function stopGamePK(i)
    pcall(function()
        local ab = state.pkAbility and state.pkAbility[i]
        if valid(ab) and ab.m_eAbilityState ~= 0 then
            pcall(function() ab:OnAbilityEnd() end)
            pcall(function() ab:SetState(0, true) end)
        end
    end)
end
local function release(i, throw)
    local h = held[i]
    held[i] = nil
    if not h then return end
    local e = h.e
    if not (e.flag and valid(e.root)) then return end
    local by = nil
    pcall(function() by = OK.getPawn(state.wx.controllers()[i]) end)
    if throw then
        local k = (CFG.PK_VEHICLE_THROW or 2600) * (1 - 0.5 * (e.heavy or 0))
        local f = h.fwd or { X = 0, Y = 0, Z = 0 }
        local v = h.vel or { X = 0, Y = 0, Z = 0 }
        thrown[e.key] = { e = e, vel = { X = f.X * k + v.X * 0.5, Y = f.Y * k + v.Y * 0.5, Z = f.Z * k + 300 + v.Z * 0.5 }, t0 = os.clock(), by = by }
        e.flag.pk = "thrown"
        plog("Player %d threw the %s", i, e.name)
    else
        thrown[e.key] = { e = e, vel = { X = 0, Y = 0, Z = 0 }, t0 = os.clock(), by = by }
        e.flag.pk = "thrown"
        plog("Player %d dropped the %s", i, e.name)
    end
end
OK.onWorldChange(function() held, thrown, was = {}, {}, {} end)
if state.onPlayersDown then state.onPlayersDown("PK on our vehicles", function() held, thrown = {}, {} end) end

OK.addTickJob("pkVehicles", 0.0, function()
    if CFG.PK_VEHICLES == false then return end
    -- (build 389: one grab takes one thing - riders locked while one of ours is held, and the
    -- game's own PK put down if it took something else in the same press)
    local anyHeld = next(held) ~= nil
    if anyHeld then
        if state.seatLockAll then pcall(state.seatLockAll, true) end
        for i in pairs(held) do
            local okP, other = pcall(function() return state.pkHeldOf(OK.getPawn(state.wx.controllers()[i])) end)
            if okP and valid(other) then
                stopGamePK(i)
                if not state.pkOneGrabSaid then state.pkOneGrabSaid = true; plog("Player %d's PK also took %s - put down (one grab, one thing)", i, OK.shortName(other) or "?") end
            end
        end
    elseif state.pkLockWas then
        if state.seatLockAll then pcall(state.seatLockAll, false) end
    end
    state.pkLockWas = anyHeld
    local now = os.clock()
    local list = nil
    local pcs = (state.wx and state.wx.controllers and state.wx.controllers()) or (state.allPCs and state.allPCs()) or {}
    for i, me in ipairs(pcs) do
        -- (on foot only: in the saucer RB is its own)
        local pw = valid(me) and OK.getPawn(me) or nil
        local onFoot = valid(pw) and not (OK.nameOf(pw) or ""):find("UFO", 1, true)
        local holding = onFoot and ((state.pkRB and state.pkRB[i]) or (state.pkHolding and state.pkHolding[i]))
        local wasH = was[i]
        was[i] = holding
        local h = held[i]
        if h then
            local alive = valid(h.e.root) and h.e.flag and h.e.flag.pk == "held"
            -- (build 367: let go the way the game's PK does - held past its charge-up it's thrown,
            -- a quick let-go or LB's release mode drops it. CFG.PK_VEHICLE_ALWAYS_THROW = true: 366's
            -- always-throw)
            local lb = OK.kbDown(me, "Gamepad_LeftShoulder")
            if lb and not h.lbWas then
                h.drop = not h.drop
                plog("Player %d: %s", i, h.drop and "release mode (let go of RB to drop it)" or "throw mode")
            end
            h.lbWas = lb
            -- (concentration, as the game's PK costs it with the trainer's PK cost on: empty, it's dropped)
            local out = false
            local rate = ({ ["Off"] = 0, ["Light"] = 0.9, ["Heavy"] = 2.0 })[state.pkCost or "Off"] or 0
            local W = state.wx
            if CFG.PK_VEHICLE_CONCENTRATION ~= false and rate > 0 and not state.endlessConc and W and W.P and W.P[i] and W.DOT then
                local p = W.P[i]
                local dtc = math.min(0.1, now - (h.cAt or now))
                h.cAt = now
                p.pool = math.max(0, (p.pool or 1) - (rate * W.DOT + W.DOT / (CFG.POWER_DOT_SECONDS or 10)) * dtc)
                if p.pool < W.DOT * 0.5 then out = true; plog("Player %d: out of concentration, the %s is dropped", i, h.e.name) end
            end
            if not holding or not alive or out then
                local throw = alive and not out and (CFG.PK_VEHICLE_ALWAYS_THROW == true or (not h.drop and now - (h.t0 or now) >= (CFG.PK_VEHICLE_CHARGE or 0.45)))
                release(i, throw)
            else
                stopGamePK(i)
                local cl, fwd = camOf(me)
                local p = cl and h.e.get()
                if cl and p then
                    -- L3 in, R3 out
                    if OK.kbDown(me, "Gamepad_LeftThumbstick") then h.dist = math.max(600, h.dist - 1500 * (now - (h.last or now))) end
                    if OK.kbDown(me, "Gamepad_RightThumbstick") then h.dist = math.min(5000, h.dist + 1500 * (now - (h.last or now))) end
                    local dt = math.max(0.001, now - (h.last or now))
                    h.last = now
                    h.fwd = fwd
                    local to = { X = cl.X + fwd.X * h.dist, Y = cl.Y + fwd.Y * h.dist, Z = cl.Z + fwd.Z * h.dist }
                    local k = math.min(1, dt * (CFG.PK_VEHICLE_PULL or 6) * (1 - 0.6 * (h.e.heavy or 0)))
                    local np = { X = p.X + (to.X - p.X) * k, Y = p.Y + (to.Y - p.Y) * k, Z = p.Z + (to.Z - p.Z) * k }
                    -- (not into the ground)
                    local g = trace({ X = np.X, Y = np.Y, Z = np.Z + 300 }, { X = np.X, Y = np.Y, Z = np.Z - 120 }, h.e.ign)
                    if g and np.Z < g.Z + 120 then np.Z = g.Z + 120 end
                    h.vel = { X = (np.X - p.X) / dt, Y = (np.Y - p.Y) / dt, Z = (np.Z - p.Z) / dt }
                    place(h.e, np)
                    if now >= (h.swingAt or 0) then h.swingAt = now + 0.05; swing(h.e, h.vel, pw, now) end
                end
            end
        elseif holding and not wasH and not (state.pvpGrab and state.pvpGrab[i]) then
            -- RB just pressed: one of ours in the aim?
            local cl, fwd = camOf(me)
            if cl then
                list = list or everyone()
                local best, bd = nil, nil
                for _, e in ipairs(list) do
                    local p = e.get()
                    if p and valid(e.root) and not takenBy(e.key) then
                        local dx, dy, dz = p.X - cl.X, p.Y - cl.Y, p.Z - cl.Z
                        local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                        local along = dx * fwd.X + dy * fwd.Y + dz * fwd.Z
                        -- (the bigger it is, the wider the aim that catches it)
                        local side = math.sqrt(math.max(0, d * d - along * along))
                        if along > 0 and d < (CFG.PK_VEHICLE_RANGE or 4500) and side < (e.r or 300) + d * 0.05 and (not bd or d < bd) then best, bd = e, d end
                    end
                end
                if best then
                    stopGamePK(i)
                    thrown[best.key] = nil
                    best.flag.pk = "held"
                    held[i] = { e = best, dist = math.max(800, bd), last = now, t0 = now, cAt = now }
                    plog("Player %d lifted the %s (%.0f m away)", i, best.name, bd / 100)
                end
            end
        end
    end
    -- thrown or dropped: flies and falls until it hits something
    for key, t in pairs(thrown) do
        local e = t.e
        if not (valid(e.root) and e.flag and e.flag.pk == "thrown") then thrown[key] = nil
        else
            local p = e.get()
            local dt = math.min(0.05, now - (t.last or now))
            t.last = now
            if p and dt > 0 then
                t.vel.Z = t.vel.Z - 980 * dt
                local np = { X = p.X + t.vel.X * dt, Y = p.Y + t.vel.Y * dt, Z = p.Z + t.vel.Z * dt }
                local lead = { X = np.X + t.vel.X * 0.03, Y = np.Y + t.vel.Y * 0.03, Z = np.Z - 100 + math.min(0, t.vel.Z * 0.03) }
                local hit = trace(p, lead, e.ign)
                if hit or now - t.t0 > 8 then
                    local sp = math.sqrt(t.vel.X ^ 2 + t.vel.Y ^ 2 + t.vel.Z ^ 2)
                    if hit then np = { X = hit.X, Y = hit.Y, Z = hit.Z + 100 } end
                    place(e, np)
                    thrown[key] = nil
                    e.flag.pk = nil
                    local full = CFG.PK_VEHICLE_WRECK_SPEED or 3200
                    local f = math.max(0, math.min(1, (sp - 500) / (full - 500)))
                    -- (build 383: by vehicle - Keaton, the Majestic "should take many throws". The share of
                    -- its health one full-speed throw takes; CFG.PK_THROW_HURT_<KEY> to tune)
                    local share = CFG["PK_THROW_HURT_" .. string.upper(e.key or "")] or THROW_HURT[e.key] or 1.05
                    if f > 0 and e.hurt and e.hpMax then pcall(e.hurt, e.hpMax() * f * share, "being thrown with PK", np) end
                    if sp > 1500 and state.wx and state.wx.gameExplosion then pcall(state.wx.gameExplosion, np, nil, true) end
                    if e.onLand then pcall(e.onLand) end
                    if f > 0 and state.wreckAt then pcall(state.wreckAt, np, 300 * f * (1 + (e.heavy or 0)), true, "a thrown " .. e.name) end
                    plog("the %s hit %s at %.0f m/s (%.0f%% of its health)", e.name, hit and "the ground" or "nothing", sp / 100, f * 105)
                else
                    place(e, np)
                    if now >= (t.swingAt or 0) then t.swingAt = now + 0.05; swing(e, t.vel, t.by, now) end
                end
            end
        end
    end
end)
-- (build 384) "YOU CAN PICK THIS UP". Keaton: "all these need pk arcs so that you know you can
-- pick it up". The game marks what its PK can take; ours aren't the game's objects, so for now a
-- player on foot aiming at one of ours (in PK reach) sees it outlined - the game's outline pass,
-- through the parts' custom depth (CFG.PK_MARK_STENCIL, default the frozen outline's). And once
-- per session, what the game itself puts on the thing a player aims PK at is logged, so the
-- game's own arcs can be matched next. CFG.PK_MARKS = false: off.
local marked = {}
local function outline(e, on)
    for _, a in ipairs(e.ign or { e.root }) do
        if valid(a) then
            pcall(function()
                for _, c in ipairs(OK.arrayToList(a:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.PrimitiveComponent"))) or {}) do
                    if valid(c) then
                        pcall(function() c:SetRenderCustomDepth(on) end)
                        if on then pcall(function() c:SetCustomDepthStencilValue(CFG.PK_MARK_STENCIL or CFG.FROZEN_OUTLINE or 2) end) end
                    end
                end
            end)
        end
    end
end
-- (build 393) THE GAME'S OWN YELLOW ARCS on our vehicles. The arcs the game puts on what PK can
-- take are its lock-on marker widget (the mind-ability component's m_pTargetMarker - the same
-- one the mod already copies for Player 2). Each player gets a copy of it, placed on our vehicle
-- they aim at, popped as it lands, smaller further away, in its "PK can grab this" look. The
-- outline stays only where the copy couldn't be made. CFG.PK_VEHICLE_ARCS = false: outline only.
state.pkArcs = state.pkArcs or {}
function state.pkArcShow(i, pc, e)
    local A = state.pkArcs
    local w = A[i] and A[i].w
    if not e then if valid(w) then pcall(function() w:SetVisibility(1) end) end; if A[i] then A[i].key, A[i].e = nil, nil end; return valid(w) end
    if CFG.PK_VEHICLE_ARCS == false then return false end
    if not valid(w) then
        if A[i] and A[i].failed then return false end
        A[i] = { failed = true }
        local mk = nil
        pcall(function() mk = OK.getPawn(pc).m_pMentalAbilityComponent.m_pTargetMarker end)
        if not valid(mk) then pcall(function() mk = OK.getPawn(OK.player1Controller()).m_pMentalAbilityComponent.m_pTargetMarker end) end
        if not valid(mk) then A[i] = nil; return false end   -- (try again later)
        local okW, made = pcall(function() return StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary"):Create(OK.getWorld(), mk:GetClass(), pc) end)
        if not (okW and valid(made)) then plog("the yellow arcs couldn't be copied for player %d - outline instead", i); return false end
        w = made
        pcall(function() w:AddToPlayerScreen(6) end)
        pcall(function() w:SetAlignmentInViewport({ X = 0.5, Y = 0.5 }) end)
        pcall(function()
            local slot = w.Image_146 and w.Image_146.Slot
            if slot then
                pcall(function() slot:SetAnchors({ Minimum = { X = 0.5, Y = 0.5 }, Maximum = { X = 0.5, Y = 0.5 } }) end)
                pcall(function() slot:SetAlignment({ X = 0.5, Y = 0.5 }) end)
                pcall(function() slot:SetPosition({ X = CFG.P2_ARC_NUDGE_X or 0, Y = CFG.P2_ARC_NUDGE_Y or 0 }) end)
            end
        end)
        pcall(function() w:SetDesiredSizeInViewport({ X = 100, Y = 100 }) end)
        A[i] = { w = w }
        plog("the game's yellow arcs copied for player %d's aim at our vehicles", i)
    end
    local p = e.get()
    if not p then return state.pkArcShow(i, pc, nil) end
    local out = {}
    local okP, on = pcall(function() return pc:ProjectWorldLocationToScreen({ X = p.X, Y = p.Y, Z = p.Z + (CFG.PK_ARC_RAISE or 60) }, out, true) end)
    if not (okP and on and out.X and out.X >= 0 and out.Y >= 0) then pcall(function() w:SetVisibility(1) end); A[i].key = nil; return true end
    A[i].e, A[i].pc, A[i].lastX, A[i].lastY = e, pc, out.X, out.Y
    if A[i].key ~= e.key then
        A[i].key = e.key
        A[i].since = A[i].since or os.clock()
        pcall(function() w:WeaponAndAbilitySharedTargetChanged(true) end)
        pcall(function() w:PlayAnimation(w.Blip, 0.0, 1, 0, 1.0, false) end)
    end
    pcall(function() w:SetPositionInViewport({ X = out.X, Y = out.Y }, true) end)
    pcall(function() w:SetRenderOpacity(1.0) end)
    pcall(function() w:SetVisibility(4) end)
    pcall(function()
        local c = pc.PlayerCameraManager:GetCameraLocation()
        local d = math.max(1, math.sqrt((p.X - c.X) ^ 2 + (p.Y - c.Y) ^ 2 + (p.Z - c.Z) ^ 2))
        local sc = math.max(0.5, math.min(1.3, 2000 / d)) * (CFG.PK_ARC_SCALE or 1.4)
        w:SetRenderScale({ X = sc, Y = sc })
    end)
    return true
end
-- (build 394: 393's copy was made - "the game's yellow arcs copied for player 1" - but Keaton saw
-- no arcs. Kept up every frame now, not ten times a second (the marker's own animation may fade
-- it between), and what it's doing is logged once 0.6 s after it first goes on a vehicle)
OK.addTickJob("vehiclePKArcFollow", 0.0, function()
    for i, A in pairs(state.pkArcs) do
        if A.key and A.e and valid(A.w) and valid(A.pc) then
            pcall(state.pkArcShow, i, A.pc, A.e)
            if not A.told and A.since and os.clock() - A.since > 0.6 then
                A.told = true
                local w = A.w
                local vis, op, inv, pos, sz, img = "?", "?", "?", "?", "?", "?"
                pcall(function() vis = tostring(w:GetVisibility()) end)
                pcall(function() op = string.format("%.2f", w:GetRenderOpacity()) end)
                pcall(function() inv = tostring(w:IsInViewport()) end)
                pcall(function() local p = w.Slot and w.Slot:GetPosition(); pos = p and string.format("%.0f, %.0f", p.X, p.Y) or "no slot" end)
                pcall(function() local d = w:GetDesiredSize(); sz = string.format("%.0f x %.0f", d.X, d.Y) end)
                pcall(function() local im = w.Image_146; img = valid(im) and string.format("image vis %s, opacity %.2f", tostring(im:GetVisibility()), im:GetRenderOpacity()) or "no Image_146" end)
                plog("P%d arcs on %s: visibility %s, opacity %s, in viewport %s, placed at %s (asked %.0f, %.0f), size %s, %s",
                    i, tostring(A.e.name), vis, op, inv, pos, A.lastX or -1, A.lastY or -1, sz, img)
            end
        end
    end
end)
OK.onWorldChange(function() marked = {}; state.pkArcs = {} end)
OK.addTickJob("vehiclePKMarks", 0.1, function()
    local want = {}
    local pcs = (state.wx and state.wx.controllers and state.wx.controllers()) or {}
    if CFG.PK_MARKS ~= false and next(state.pkReg) then
        local list = nil
        for i, pc in ipairs(pcs) do
            local pw = OK.getPawn(pc)
            if valid(pw) and not (OK.nameOf(pw) or ""):find("UFO", 1, true) and not held[i] then
                local cl, fwd = camOf(pc)
                if cl then
                    list = list or everyone()
                    local best, bd = nil, nil
                    for _, e in ipairs(list) do
                        local p = e.get()
                        if p and not (e.flag and e.flag.pk) then
                            local dx, dy, dz = p.X - cl.X, p.Y - cl.Y, p.Z - cl.Z
                            local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                            local along = dx * fwd.X + dy * fwd.Y + dz * fwd.Z
                            local side = math.sqrt(math.max(0, d * d - along * along))
                            if along > 0 and d < (CFG.PK_VEHICLE_RANGE or 4500) and side < (e.r or 300) + d * 0.05 and (not bd or d < bd) then best, bd = e, d end
                        end
                    end
                    if best then
                        -- (the arcs first; the outline only where they couldn't be made)
                        local okA, arcs = pcall(state.pkArcShow, i, pc, best)
                        if not (okA and arcs) or CFG.PK_MARK_OUTLINE == true then want[best.key] = best end
                    else pcall(state.pkArcShow, i, pc, nil) end
                elseif state.pkArcs[i] then pcall(state.pkArcShow, i, pc, nil) end
            elseif state.pkArcs[i] then pcall(state.pkArcShow, i, pc, nil)
            end
        end
    end
    for k, e in pairs(marked) do if not want[k] then pcall(outline, e, false); marked[k] = nil end end
    for k, e in pairs(want) do if not marked[k] then pcall(outline, e, true); marked[k] = e; plog("%s marked as liftable", e.name) end end
    -- the probe: what the game shows on its own PK target
    if not state.pkMarkProbed then
        for _, pc in ipairs(pcs) do
            pcall(function()
                local mc = OK.getPawn(pc).m_pMentalAbilityComponent
                local t = mc.m_pCurrentAimTarget
                if not valid(t) then return end
                state.pkMarkProbed = true
                local bits = {}
                for _, c in ipairs(OK.arrayToList(t:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.ActorComponent"))) or {}) do
                    if valid(c) and #bits < 16 then
                        local cd, sv = "?", "?"
                        pcall(function() cd = tostring(c.bRenderCustomDepth) end)
                        pcall(function() sv = tostring(c.CustomDepthStencilValue) end)
                        bits[#bits + 1] = string.format("%s[depth %s, stencil %s]", OK.nameOf(c) or "?", cd, sv)
                    end
                end
                plog("the game's PK target %s carries: %s", OK.shortName(t) or "?", table.concat(bits, ", "))
            end)
        end
    end
end)
-- (build 383) THINGS THROWN WITH THE GAME'S PK AT OUR VEHICLES. Keaton: "throwing a rocket back
-- at helicopter did nothing it went through". What each player let go of is watched for 3 s;
-- reaching one of ours, a missile or rocket blows on it (half its health), a car hits it hard
-- (on the vehicles with no car check of their own), anything else knocks it a little.
local OWN_CAR = { helicopter = true, duster = true, majestic = true, ontos = true }
local lastHeld, flying = {}, {}
OK.onWorldChange(function() lastHeld, flying = {}, {} end)
OK.addTickJob("vehicleThrownAt", 0.05, function()
    if not next(state.pkReg) then return end
    local now = os.clock()
    local pcs = (state.wx and state.wx.controllers and state.wx.controllers()) or {}
    for i, pc in ipairs(pcs) do
        local pw = OK.getPawn(pc)
        local h = nil
        if valid(pw) and state.pkHeldOf then pcall(function() h = state.pkHeldOf(pw) end) end
        if not valid(h) then h = nil end
        local was = lastHeld[i]
        if was and not h and valid(was) then
            local n = OK.nameOf(was) or ""
            flying[#flying + 1] = { a = was, t0 = now, n = n, by = pw,
                kind = (n:find("Missile") or n:find("Rocket") or n:find("Projectile")) and "missile" or ((n:find("Vehicle") or n:find("Car") or n:find("Truck")) and "car" or "thing") }
        end
        lastHeld[i] = h
    end
    if #flying == 0 then return end
    local list = everyone()
    for k = #flying, 1, -1 do
        local f = flying[k]
        local gone = now - f.t0 > 3 or not valid(f.a)
        local l = nil
        if not gone then pcall(function() local v = f.a:K2_GetActorLocation(); l = { X = v.X, Y = v.Y, Z = v.Z } end) end
        if not l then gone = true end
        if not gone then
            local sp = 0
            if f.last then local dt = now - f.lastT; if dt > 0 then sp = math.sqrt((l.X - f.last.X) ^ 2 + (l.Y - f.last.Y) ^ 2 + (l.Z - f.last.Z) ^ 2) / dt end end
            f.last, f.lastT = l, now
            for _, e in ipairs(list) do
                local p = e.get()
                if p and e.hurt and e.hpMax and not (e.flag and e.flag.pk) then
                    local r = (e.r or 300) * 0.9 + 80
                    if (l.X - p.X) ^ 2 + (l.Y - p.Y) ^ 2 < r * r and math.abs(l.Z - p.Z) < 350 and (f.kind == "missile" or sp > 600) then
                        local share = f.kind == "missile" and 0.5 or (f.kind == "car" and (OWN_CAR[e.key] and 0 or 0.4) or 0.08)
                        if share > 0 then pcall(e.hurt, e.hpMax() * share * (CFG.VEHICLE_THROWN_AT_SCALE or 1), "a thrown " .. (f.kind == "thing" and "object" or f.kind), l) end
                        if f.kind == "missile" then
                            if state.wx and state.wx.gameExplosion then pcall(state.wx.gameExplosion, l, nil, true) end
                            -- (the game's projectile itself is left alone: destroying ones the game
                            -- recycles crashed it before)
                        end
                        plog("the %s was hit by a thrown %s (%s)", e.name, f.kind, OK.shortName(f.a) or "?")
                        gone = true
                        break
                    end
                end
            end
        end
        if gone then table.remove(flying, k) end
    end
end)
-- (build 369) GUNFIRE ON OUR VEHICLES. In 365 no player gun ever hurt one: the beam guns
-- aren't shots the shot watcher sees, and the players' own shots were read as an NPC's. The
-- safe way the helicopter already uses for beams, for every vehicle and every gun: a player
-- holding the trigger, aiming through one of ours within reach, hurts it. Only the player's
-- weapon, camera and buttons are read. CFG.VEHICLE_GUNFIRE = false: off.
local GUN_DPS = { Zap = 30, Beam = 30, Disintegrat = 30, Ion = 60, Probe = 15, Electro = 30 }
OK.addTickJob("vehicleGunfire", 0.2, function()
    if CFG.VEHICLE_GUNFIRE == false then return end
    if state.enemyPaused and state.enemyPaused() then return end
    local list = nil
    local pcs = (state.wx and state.wx.controllers and state.wx.controllers()) or (state.allPCs and state.allPCs()) or {}
    for _, pc in ipairs(pcs) do
        pcall(function()
            if not (OK.kbDown(pc, "Gamepad_RightTrigger") or OK.kbDown(pc, "LeftMouseButton")) then return end
            local pw = OK.getPawn(pc)
            if not valid(pw) or (OK.nameOf(pw) or ""):find("UFO", 1, true) then return end
            local w = nil
            -- (build 383: the equipment manager has no GetCurrentWeapon here - the call failed
            -- quietly and no player gun ever hurt a vehicle. The wheel's way: the current list)
            pcall(function()
                local eq = pw.m_pEquipmentManagerComponent
                pcall(function() w = eq:GetCurrentWeapon() end)
                if not valid(w) then w = OK.arrayToList(eq:GetCurrentWeapons())[1] end
            end)
            local wn = valid(w) and (OK.nameOf(w) or "") or ""
            if wn == "" then return end
            local dps, beam = CFG.VEHICLE_GUN_DPS or 20, false
            for k, v in pairs(GUN_DPS) do if wn:find(k, 1, true) then dps = v; beam = (k == "Zap" or k == "Beam" or k == "Disintegrat") end end
            local cl, f = camOf(pc)
            if not cl then return end
            list = list or everyone()
            local best, bt = nil, nil
            for _, e in ipairs(list) do
                -- (the helicopter burns from beams on its own already)
                if not (beam and e.key == "helicopter") and e.flag and not e.flag.pk then
                    local p = e.get()
                    if p then
                        local wx, wy, wz = p.X - cl.X, p.Y - cl.Y, p.Z - cl.Z
                        local t = wx * f.X + wy * f.Y + wz * f.Z
                        local px, py, pz = wx - f.X * t, wy - f.Y * t, wz - f.Z * t
                        if t > 0 and t < (CFG.VEHICLE_GUN_REACH or 9000) and math.sqrt(px * px + py * py + pz * pz) < (e.r or 300) and (not bt or t < bt) then best, bt = e, t end
                    end
                end
            end
            if best and best.hurt then
                local at = { X = cl.X + f.X * bt, Y = cl.Y + f.Y * bt, Z = cl.Z + f.Z * bt }
                pcall(best.hurt, dps * 0.2 * (CFG.VEHICLE_GUN_SCALE or 1), OK.shortName(w) or "gunfire", at)
                if not state.gunfireSaid then state.gunfireSaid = true; plog("gunfire works: %s hit by %s", best.name, OK.shortName(w) or "?") end
            end
        end)
    end
end)
-- (build 373) A BODY THINGS HIT, and (build 374) PEOPLE TOO. Keaton: "it should be solid for
-- people too. it feels fake if you can go through it." Each of our vehicles carries hidden boxes
-- shaped roughly like it (a long box for a tank, two crossed squares - an octagon - for a
-- saucer) that turn with it. They stop thrown things and people, never shots or the camera. The
-- crew aren't caught: seated men have no collision of their own. While one is held with PK its
-- boxes let people through, so it can't shove the player holding it. CFG.VEHICLE_HULLS = false:
-- off; CFG.VEHICLE_HULLS_PEOPLE = false: thrown things only (373).
-- shape per vehicle: { length, width, height, up (box middle above the vehicle's own point), disc }
local SHAPE = {
    duster = { 620, 340, 260, 130 }, ontos = { 430, 330, 220, 110 }, airjeep = { 400, 220, 150, 0 },
    helicopter = { 1000, 320, 300, 150 }, avrocar = { 560, 560, 120, 0, true }, majestic = { 900, 900, 200, 50, true },
    p1794 = { 1100, 1100, 330, 55, true },
}
local function shapeOf(e)
    local sh = SHAPE[e.key]
    if not sh and (e.key or ""):find("^platform") then sh = { 300, 300, 60, 0, true } end
    if not sh then local r = e.r or 300; sh = { r * 1.3, r * 1.3, math.max(200, r * 0.5), 40 } end
    return sh
end
local hulls = {}
local function hullBox(at, lx, wy, hz)
    local h = nil
    pcall(function()
        local CUBE = "/Engine/BasicShapes/Cube.Cube"
        local cube = StaticFindObject(CUBE)
        if not valid(cube) then pcall(function() LoadAsset(CUBE) end); cube = StaticFindObject(CUBE) end
        if not valid(cube) then return end
        h = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), at, { Pitch = 0, Yaw = 0, Roll = 0 })
        local sm = h.StaticMeshComponent
        sm:SetMobility(2)
        sm:SetStaticMesh(cube)
        h:SetActorScale3D({ X = lx / 100, Y = wy / 100, Z = hz / 100 })
        sm:SetCollisionObjectType(1)
        sm:SetCollisionResponseToAllChannels(0)
        sm:SetCollisionResponseToChannel(5, 2)   -- physics bodies
        sm:SetCollisionResponseToChannel(6, 2)   -- vehicles
        sm:SetCollisionEnabled(3)
        sm:SetHiddenInGame(true, false)
        pcall(function() sm:SetVisibility(false, false) end)
        h:SetActorHiddenInGame(true)
        sm:SetCastShadow(false)
    end)
    return valid(h) and h or nil
end
local function peopleBlock(hu, on)
    if hu.people == on then return end
    hu.people = on
    for _, b in ipairs(hu.boxes) do
        if valid(b.a) then pcall(function() b.a.StaticMeshComponent:SetCollisionResponseToChannel(2, on and 2 or 0) end) end
    end
end
local function hullFor(e)
    local sh = shapeOf(e)
    local p = e.get()
    local hu = { boxes = {} }
    local list = sh[5] and { { sh[1] * 0.88, sh[2] * 0.88, 0 }, { sh[1] * 0.88, sh[2] * 0.88, 45 } } or { { sh[1], sh[2], 0 } }
    for _, d in ipairs(list) do
        local a = hullBox(p, d[1], d[2], sh[3])
        if a then hu.boxes[#hu.boxes + 1] = { a = a, yaw = d[3] } end
    end
    hu.up = sh[4]
    if #hu.boxes == 0 then return nil end
    plog("%s: solid (%d box%s)", e.name, #hu.boxes, #hu.boxes == 1 and "" or "es")
    return hu
end
local function hullGone(hu) for _, b in ipairs(hu.boxes) do if valid(b.a) then pcall(function() b.a:K2_DestroyActor() end) end end end
OK.onWorldChange(function() hulls = {} end)
OK.addTickJob("vehicleHulls", 0.0, function()
    local on = CFG.VEHICLE_HULLS ~= false
    local seen = {}
    if on then
        for _, e in ipairs(everyone()) do
            local p = e.get()
            if p and e.key and not e.wreck then   -- (a wreck has its own box)
                seen[e.key] = true
                local hu = hulls[e.key]
                if not hu then hu = hullFor(e); hulls[e.key] = hu or false end
                if hu then
                    peopleBlock(hu, CFG.VEHICLE_HULLS_PEOPLE ~= false and not (e.flag and e.flag.pk))
                    local yaw = (e.flag and tonumber(e.flag.yaw)) or 0
                    for _, b in ipairs(hu.boxes) do
                        if valid(b.a) then pcall(function() b.a:K2_SetActorLocationAndRotation({ X = p.X, Y = p.Y, Z = p.Z + hu.up }, { Pitch = 0, Yaw = yaw + b.yaw, Roll = 0 }, false, {}, true) end) end
                    end
                end
            end
        end
    end
    for k, hu in pairs(hulls) do
        if not seen[k] then
            if hu then hullGone(hu) end
            hulls[k] = nil
        end
    end
end)
plog("ready")

--[[
  SEATS (build 363): the game's own soldiers riding in our vehicles

  Keaton (362): "humans in vehicles are not really in their seats but in sky randomly ...
  humans did not stay in helicopter". They were attached to the vehicle and left to it; the
  soldier's own movement and AI (taking cover, jumping, being shoved) kept pulling them off.
  Now nothing is attached: every frame each rider is put on his seat, worked out from where the
  vehicle is and how it's turned, and his movement is switched off again twice a second.

  state.seatHold(npc, frame, spot, yaw, what)
    frame: the vehicle actor, or a function returning (at, yaw, pitch, roll) - the vehicle's
           own numbers, cheaper than asking the game
    spot:  his feet in the vehicle's own frame (X forward, Y right, Z up); the capsule's half
           height is added here
    yaw:   which way he faces, from the vehicle's forward
  state.seatFree(npc, fall): off the seat (fall = he drops and can walk; else left as he is)
  A rider who can't be held (more than 3 m from his seat three checks in a row) is hidden:
  "if a soldier can't be held in place, don't show them". The log says how far each one was.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid

local held = {}   -- key -> { a, frame, spot, yaw, what, hh, t0, bad }

local function rot(p, y, r, v)
    local cp, sp = math.cos(math.rad(p)), math.sin(math.rad(p))
    local cy, sy = math.cos(math.rad(y)), math.sin(math.rad(y))
    local cr, sr = math.cos(math.rad(r)), math.sin(math.rad(r))
    return {
        X = v.X * cp * cy + v.Y * (sr * sp * cy - cr * sy) + v.Z * -(cr * sp * cy + sr * sy),
        Y = v.X * cp * sy + v.Y * (sr * sp * sy + cr * cy) + v.Z * (cy * sr - cr * sp * sy),
        Z = v.X * sp + v.Y * -sr * cp + v.Z * cr * cp,
    }
end
local function frameOf(e)
    if type(e.frame) == "function" then
        local ok, at, y, p, r = pcall(e.frame)
        if ok and at and type(at.X) == "number" then return at, y or 0, p or 0, r or 0 end
        return nil
    end
    if not valid(e.frame) then return nil end
    local at, rr = nil, nil
    pcall(function() at = e.frame:K2_GetActorLocation(); rr = e.frame:K2_GetActorRotation() end)
    if not (at and rr) then return nil end
    return at, rr.Yaw, rr.Pitch, rr.Roll
end
local function stillOff(a)
    pcall(function()
        local cm = a.CharacterMovement
        cm:DisableMovement()
        cm.GravityScale = 0.0
        cm.Velocity = { X = 0, Y = 0, Z = 0 }
    end)
end

function state.seatHold(a, frame, spot, yaw, what)
    if not valid(a) then return false end
    local key = OK.keyOf(a)
    if not key then return false end
    pcall(function() a:K2_DetachFromActor(1, 1, 1) end)
    pcall(function() a:SetActorEnableCollision(false) end)
    stillOff(a)
    local hh = 92
    pcall(function() hh = a.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
    held[key] = { a = a, frame = frame, spot = { X = spot.X or 0, Y = spot.Y or 0, Z = (spot.Z or 0) + hh }, yaw = yaw or 0, what = what or (OK.shortName(a) or "a rider"), t0 = os.clock(), bad = 0 }
    return true
end
-- (build 389, Keaton: "when grabbing a modded vehicle I picked up other stuff too" / "the one
-- that spins I was able to pk people out of it and lift it at same time". While any player holds
-- one of our vehicles with PK, no seated rider can be the game's PK or mind-power target; put
-- back as each was when it's let go)
local locked = nil
function state.seatLockAll(on)
    if on then
        locked = locked or {}
        for key, h in pairs(held) do
            if not locked[key] and valid(h.a) and not (state.deadChar and state.deadChar(h.a)) then
                local was = true
                pcall(function() was = h.a.m_bCanBeTargetedByMentalAbilities end)
                locked[key] = { a = h.a, was = was }
                pcall(function() h.a.m_bCanBeTargetedByMentalAbilities = false end)
            end
        end
    elseif locked then
        for _, l in pairs(locked) do
            if valid(l.a) and l.was ~= false then pcall(function() l.a.m_bCanBeTargetedByMentalAbilities = true end) end
        end
        locked = nil
    end
end
OK.onWorldChange(function() locked = nil end)
function state.seatFree(a, fall)
    if a == nil then return end
    local key = OK.keyOf(a)
    if not (key and held[key]) then return end
    held[key] = nil
    if fall and valid(a) then
        -- (build 373: riders were left standing on air - with no AI driving him, a man's
        -- movement doesn't run at all, so he never fell. It runs without one now; the dead get
        -- their collision back too, so they land rather than hang)
        pcall(function() a.CharacterMovement.GravityScale = 1.0 end)
        pcall(function() a:SetActorEnableCollision(true) end)
        if not (state.deadChar and state.deadChar(a)) then
            pcall(function() a.CharacterMovement.bRunPhysicsWithNoController = true end)
            pcall(function() a.CharacterMovement:SetMovementMode(3, 0) end)
        end
    end
end
function state.seatHeld(a) local k = a and OK.keyOf(a); return k ~= nil and held[k] ~= nil end
function state.seatCount() local n = 0; for _ in pairs(held) do n = n + 1 end; return n end
OK.onWorldChange(function() held = {} end)

OK.addTickJob("seatsHold", 0.0, function()
    if next(held) == nil then return end
    local now = os.clock()
    for key, e in pairs(held) do
        if not valid(e.a) or (state.deadChar and state.deadChar(e.a)) then
            held[key] = nil
        else
            local at, y, p, r = frameOf(e)
            if not at then
                state.seatFree(e.a, true)
            else
                local o = rot(p, y, r, e.spot)
                local want = { X = at.X + o.X, Y = at.Y + o.Y, Z = at.Z + o.Z }
                pcall(function() e.a:K2_SetActorLocationAndRotation(want, { Pitch = 0, Yaw = y + e.yaw, Roll = 0 }, false, {}, true) end)
                -- twice a second: movement off again, and is he where he was put?
                if now >= (e.checkAt or 0) then
                    e.checkAt = now + 0.5
                    -- (build 366: taken with the game's PK - he's theirs now, off the seat)
                    if state.pkHeldOf then
                        local pcs = (state.wx and state.wx.controllers and state.wx.controllers()) or (state.allPCs and state.allPCs()) or {}
                        for _, pc in ipairs(pcs) do
                            local okH, t = pcall(state.pkHeldOf, OK.getPawn(pc))
                            if okH and valid(t) and OK.keyOf(t) == key then
                                log("Seats: %s taken off his seat with PK", e.what)
                                state.seatFree(e.a, true)
                                goto nextRider
                            end
                        end
                    end
                    stillOff(e.a)
                    local l = nil
                    pcall(function() l = e.a:K2_GetActorLocation() end)
                    if l then
                        local d = math.sqrt((l.X - want.X) ^ 2 + (l.Y - want.Y) ^ 2 + (l.Z - want.Z) ^ 2)
                        if not e.said and now - e.t0 > 1.0 then
                            e.said = true
                            log("Seats: %s %.1f m from his seat", e.what, d / 100)
                        end
                        if d > (CFG.SEAT_LOST or 300) then e.bad = e.bad + 1 else e.bad = 0 end
                        if e.bad >= 3 and not e.hidden then
                            e.hidden = true
                            pcall(function() e.a:SetActorHiddenInGame(true) end)
                            log("Seats: %s couldn't be held in his seat (%.1f m off) - hidden", e.what, d / 100)
                        end
                    end
                end
            end
        end
        ::nextRider::
    end
end)
log("Seats: ready")

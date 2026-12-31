--[[
  ICE SURF (build 353) - Keaton: "curious if cryo can add an L3 that gives an icy surfing power to
  L3 that is like frozone in incredibles."

  With Cryokinesis picked, tap L3: Crypto rides a path of ice that freezes under his feet as he
  goes. He keeps going forward the way the camera faces; the left stick steers. Look up and the
  path climbs, look down and it comes down (never under the ground). Tap L3 again, jump (A), or
  run out of time (CFG.ICE_SURF_SECONDS, 10 s) and he drops off. The ice slabs melt (go away)
  after a few seconds. Concentration: 1 dot to start.

  The slabs are plain cubes painted icy blue, no collision (Crypto is carried by the mod, the
  slab is only the look). A fixed ring of them is reused, so nothing piles up.
  CFG.ICE_SURF = false turns it off.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function slog(fmt, ...) log("Ice surf: " .. fmt, ...) end

local SURF = {}        -- [slot] = { pawn, cm, yaw, z, untilT, saved }
local SLABS = {}       -- the ring of ice slabs
local nextSlab = 1
local mat = nil

local function locOf(a)
    local ok, l = pcall(function() return a:K2_GetActorLocation() end)
    return (ok and l and type(l.X) == "number") and { X = l.X, Y = l.Y, Z = l.Z } or nil
end
local function axis(pc, name)
    local ok, v = pcall(function() return pc:GetInputAnalogKeyState(OK.axisKey(name)) end)
    return (ok and type(v) == "number") and v or 0
end
local KSL = nil
local function groundUnder(x, y, z, skip)
    KSL = KSL or StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
    local g = nil
    pcall(function()
        local hit = {}
        -- (the world's fixed things only: people and cars are not ground to ride on)
        local ok = KSL:LineTraceSingleForObjects(OK.getWorld(), { X = x, Y = y, Z = z + 200 }, { X = x, Y = y, Z = z - 20000 }, { 0 }, false, skip and { skip } or {}, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        if ok then
            local l = hit.Location or hit.ImpactPoint
            if l and type(l.Z) == "number" then g = l.Z end
        end
    end)
    return g
end

local function slab()
    local idx = nextSlab
    nextSlab = nextSlab % (CFG.ICE_SURF_SLABS or 40) + 1
    local s = SLABS[idx]
    if s and valid(s.a) then return s end
    local a = nil
    pcall(function()
        local CUBE = "/Engine/BasicShapes/Cube.Cube"
        local cube = StaticFindObject(CUBE)
        if not valid(cube) then pcall(function() LoadAsset(CUBE) end); cube = StaticFindObject(CUBE) end
        if not valid(cube) then return end
        a = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), { X = 0, Y = 0, Z = -100000 }, { Pitch = 0, Yaw = 0, Roll = 0 })
        local sm = a.StaticMeshComponent
        sm:SetMobility(2)
        sm:SetStaticMesh(cube)
        sm:SetCollisionEnabled(0)
        a:SetActorEnableCollision(false)
        sm:SetCastShadow(false)
        a:SetActorScale3D({ X = 1.8, Y = 1.1, Z = 0.08 })
        if not mat and state.paintMat then mat = state.paintMat({ 0.55, 0.85, 1.0 }, 0.6) end
        if mat then state.setMat(sm, 0, mat) end
    end)
    if not valid(a) then return nil end
    s = { a = a }
    SLABS[idx] = s
    return s
end
local function hideSlab(s)
    if s and valid(s.a) then pcall(function() s.a:K2_SetActorLocation({ X = 0, Y = 0, Z = -100000 }, false, {}, true) end) end
    if s then s.melt = nil end
end
local function clearSlabs()
    for _, s in pairs(SLABS) do hideSlab(s) end
end

local function stop(i, why)
    local s = SURF[i]
    if not s then return end
    SURF[i] = nil
    if valid(s.cm) then
        pcall(function() s.cm.GravityScale = s.g or 1 end)
        pcall(function() s.cm:SetMovementMode(3, 0) end)
    end
    slog("P%d off (%s)", i, why or "?")
end

local function start(i, p, pc, pawn)
    local cm = nil
    pcall(function() cm = pawn.CharacterMovement end)
    if not valid(cm) then return end
    if state.wheelSpend and not state.wheelSpend(p, 1) then
        if state.toast then pcall(state.toast, "Ice surf: not enough concentration", 2) end
        return
    end
    local l = locOf(pawn)
    if not l then return end
    local yaw = 0
    pcall(function() yaw = pc.PlayerCameraManager:GetCameraRotation().Yaw end)
    local s = { pawn = pawn, cm = cm, pc = pc, yaw = yaw, z = l.Z + 60, untilT = os.clock() + (CFG.ICE_SURF_SECONDS or 10), aWas = true }
    pcall(function() s.g = cm.GravityScale; cm.GravityScale = 0; cm:SetMovementMode(5, 0) end)
    SURF[i] = s
    slog("P%d on", i)
end

function state.iceSurfToggle(i, p, pc, pawn)
    if CFG.ICE_SURF == false then return end
    if SURF[i] then stop(i, "L3 again") else start(i, p, pc, pawn) end
end
function state.iceSurfing(i) return SURF[i] ~= nil end

-- Cryokinesis gets L3 (a clean tap) on top of what it does with LT
;(function()
    local CAST = state.wheelCAST
    if not (CAST and CAST.cryo) then slog("Cryokinesis not found: L3 surf not added") return end
    local old = CAST.cryo
    CAST.cryo = function(i, p, pc, pawn, pressed, held, dt)
        if state.stickTap and state.stickTap(i, pc, pawn, "L3") then pcall(state.iceSurfToggle, i, p, pc, pawn) end
        return old(i, p, pc, pawn, pressed, held, dt)
    end
end)()

local lastT = nil
OK.addTickJob("iceSurf", 0.0, function()
    local now = os.clock()
    local dt = math.min(0.1, now - (lastT or now))
    lastT = now
    for _, s in pairs(SLABS) do if s.melt and now > s.melt then hideSlab(s) end end
    for i, s in pairs(SURF) do
        local pawn, pc = s.pawn, s.pc
        local dead = state.deadChar and state.deadChar(pawn)
        if not (valid(pawn) and valid(pc) and valid(s.cm)) or dead or OK.keyOf(OK.getPawn(pc)) ~= OK.keyOf(pawn) then stop(i, "Crypto changed")
        elseif now > s.untilT then stop(i, "time up")
        elseif state.trainerOpen then -- (held still while the trainer is open)
            pcall(function() s.cm.Velocity = { X = 0, Y = 0, Z = 0 } end)
        else
            local aDown = OK.kbDown(pc, "Gamepad_FaceButton_Bottom") or OK.kbDown(pc, "SpaceBar")
            if aDown and not s.aWas then stop(i, "jumped off")
            else
                s.aWas = aDown
                local l = locOf(pawn)
                local cam = nil
                pcall(function() cam = pc.PlayerCameraManager:GetCameraRotation() end)
                if l and cam then
                    -- steer: the camera's way, turned more by the left stick
                    local lx = axis(pc, "Gamepad_LeftX")
                    local want = cam.Yaw + lx * 50
                    local d = ((want - s.yaw + 540) % 360) - 180
                    s.yaw = s.yaw + d * math.min(1, dt * (CFG.ICE_SURF_TURN or 3))
                    -- climb with the camera's tilt (looking down a little is level)
                    local pitch = cam.Pitch > 180 and cam.Pitch - 360 or cam.Pitch
                    local climb = math.max(-1, math.min(1, (pitch + 10) / 35)) * (CFG.ICE_SURF_CLIMB or 700)
                    local sp = CFG.ICE_SURF_SPEED or 1600
                    local y = math.rad(s.yaw)
                    local nx, ny = l.X + math.cos(y) * sp * dt, l.Y + math.sin(y) * sp * dt
                    s.z = s.z + climb * dt
                    local g = groundUnder(nx, ny, s.z, pawn)
                    local floor = g and (g + (CFG.ICE_SURF_ABOVE or 110)) or s.z
                    if s.z < floor then s.z = floor end
                    s.z = math.min(s.z, (g or s.z) + (CFG.ICE_SURF_MAX_UP or 3000))
                    local vz = (s.z - l.Z) / math.max(dt, 0.016)
                    pcall(function() s.cm.Velocity = { X = math.cos(y) * sp, Y = math.sin(y) * sp, Z = math.max(-2500, math.min(2500, vz)) } end)
                    pcall(function() pawn:K2_SetActorRotation({ Pitch = 0, Yaw = s.yaw, Roll = 0 }, false) end)
                    -- ice under his feet
                    if now >= (s.slabAt or 0) then
                        s.slabAt = now + (CFG.ICE_SURF_SLAB_EVERY or 0.07)
                        local sl = slab()
                        if sl then
                            pcall(function() if valid(sl.a) then sl.a:K2_SetActorLocationAndRotation({ X = l.X, Y = l.Y, Z = l.Z - 96 }, { Pitch = math.max(-30, math.min(30, climb / (CFG.ICE_SURF_CLIMB or 700) * 25)), Yaw = s.yaw, Roll = 0 }, false, {}, true) end end)
                            sl.melt = now + (CFG.ICE_SURF_MELT or 3)
                        end
                    end
                end
            end
        end
    end
end)

OK.onWorldChange(function() SURF = {}; SLABS = {}; nextSlab = 1; mat = nil end)
if state.onPlayersDown then state.onPlayersDown("ice surf", function()
    for i in pairs(SURF) do stop(i, "every player is down") end
    clearSlabs()
end) end
slog("ready (Cryokinesis + L3)")

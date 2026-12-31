--[[
  THE MAJESTIC SAUCER (build 342, step 1 of 3) - sent from the Spawn page's modded enemies

  Our own hover saucer (model_majestic_saucer.lua, from its design thread; its look can be
  swapped by replacing that one file). Step 1: it comes in, hovers and circles its target the
  way the helicopter does (slowly following, so a jetpacking player can reach it), and it can
  be shot down - shots, a thrown car, anything rammed into it with PK. Its ring and fan turn.
  At half health it smokes from its two rear jets; at nothing it falls, spinning, and blows up
  on the ground. No weapons yet: the energy ball is step 2, the car throw step 3.
  Paint: the same paint pot as the helicopter, dragon and planes (state.paintMat). The dome's
  glass is left out (solid paint would hide the pilot); glow_ paints are plain colour for now.
  Gone when every player is down, with the map, or when another is sent.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local function mlog(fmt, ...) log("Majestic: " .. fmt, ...) end
local function clk() return state.enemyNow and state.enemyNow() or os.clock() end

local M = nil
local function plainModel()
    if M then return M end
    local ok, m = pcall(dofile, "ue4ss/Mods/OverkillCoop/Scripts/model_majestic_saucer.lua")
    if ok and type(m) == "table" and m.parts then M = m else mlog("the model couldn't be read (%s)", tostring(m)) end
    return M
end
-- (build 387: the design's fitted picture over the whole model, as the Duster's - overkill_matprobe.lua)
local function model()
    local m = plainModel()
    return (m and state.fittedModel and state.fittedModel("majestic", m)) or m
end
-- parts in drawing order; where each sits (a spot from the model file, or the middle)
-- (build 344: "pilot" is the model's stand-in; drawn only if the real driver can't be had)
local PARTS = { "body", "rim_front", "rim_left", "rim_right", "dome", "ring", "gun", "dish", "fan" }
local SPOT = { gun = "gun", dish = "dish", fan = "fan" }
local SKIP = { glass = true }

local SND = {
    hum = "/Game/Audio/Cues/Vehicle/s_vehicle_basic_cue.s_vehicle_basic_cue",
    hit = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_damage_hull_cue.s_vehicle_tank_damage_hull_cue",
    die = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_destroy_cue.s_vehicle_tank_destroy_cue",
}
local FX = {
    hit = "/Game/VFX/PFX/Destructions/Vehicle/PFX_Grenade_Explosion.PFX_Grenade_Explosion",
    smoke = "/Game/VFX/PFX/Destructions/Vehicle/PFX_afterburn_car_01.PFX_afterburn_car_01",
}
-- (build 344) THE DRIVER: one of the game's own Majestic agents in the seat, playing the
-- game's car-driver pose. Keaton: "can it have a real majestic soldier in it that is in driving
-- behavior?" His AI is stopped and his collision off; he rides on the saucer and is thrown out
-- limp when it's shot down. If he can't be made, or the pose doesn't fit him, the model's
-- stand-in pilot is drawn instead. CFG.MAJESTIC_DRIVER = false: the stand-in always.
local DRIVERS = {
    "/Game/Blueprints/Character/Humanoids/Enemies/BP_Character_Enemy_Majestic_Tommy.BP_Character_Enemy_Majestic_Tommy_C",
    "/Game/Blueprints/Character/Humanoids/Enemies/BP_Character_Enemy_Majestic_AlienTechRifle.BP_Character_Enemy_Majestic_AlienTechRifle_C",
    "/Game/Blueprints/Character/Humanoids/Enemies/BP_Character_Enemy_Majestic_AlienTechPistol.BP_Character_Enemy_Majestic_AlienTechPistol_C",
}
local DRIVE_ANIM = "/Game/Animation/Characters/_human_animations/male/drive/M_car_driver_drive.M_car_driver_drive"
if state.bankAdd then pcall(state.bankAdd, DRIVE_ANIM); for _, p in ipairs(DRIVERS) do pcall(state.bankAdd, p) end end
if state.bankAdd then for _, p in pairs(SND) do pcall(state.bankAdd, p) end; for _, p in pairs(FX) do pcall(state.bankAdd, p) end end
local function fx(key, at, scale, attach)
    local tpl = StaticFindObject(FX[key])
    if not (valid(tpl) and state.playFx) then return nil end
    local ok, c = pcall(state.playFx, tpl, at, scale, attach)
    return ok and c or nil
end
local function snd(key, at, vol, pitch) if state.enemySound then pcall(state.enemySound, SND[key], at, vol, pitch) end end

local S = nil   -- the one saucer
local function players()
    local out = {}
    for _, pc in ipairs(state.allPCs and state.allPCs() or {}) do
        local p = valid(pc) and OK.getPawn(pc) or nil
        local ok, l = pcall(function() return p:K2_GetActorLocation() end)
        if valid(p) and ok and l and not (state.deadChar and state.deadChar(p)) then out[#out + 1] = { pc = pc, pawn = p, l = l } end
    end
    return out
end
local function groundUnder(x, y, z, ign)
    local gz = nil
    pcall(function()
        local hit = {}
        local ks = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        local ok = ks:LineTraceSingle(OK.getWorld(), { X = x, Y = y, Z = z }, { X = x, Y = y, Z = z - 50000 }, 0, false, ign or {}, 0, hit, true, { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0)
        local hp = ok and (hit.ImpactPoint or hit.Location)
        if hp and type(hp.Z) == "number" then gz = hp.Z end
    end)
    return gz
end

local function loaded(p)
    local a = StaticFindObject(p)
    if not valid(a) then pcall(function() LoadAsset(p) end); a = StaticFindObject(p) end
    return valid(a) and a or nil
end
local function standIn(why)
    if not S or S.pilotDrawn then return end
    S.pilotDrawn = true
    if valid(S.driver) then pcall(function() S.driver:K2_DestroyActor() end) end
    S.driver = nil
    S.todo[#S.todo + 1] = "pilot"
    mlog("driver: the model's stand-in pilot instead (%s)", why)
end
-- the seat in the world: the root's place and turn applied to the model's seat spot
local function seatWorld()
    local sp = S.M.spots and S.M.spots.seat or { X = -22, Y = 0, Z = 158 }
    local y = math.rad(S.yaw)
    return { X = S.at.X + math.cos(y) * sp.X - math.sin(y) * sp.Y, Y = S.at.Y + math.sin(y) * sp.X + math.cos(y) * sp.Y, Z = S.at.Z + sp.Z }
end
local function makeDriver()
    if CFG.MAJESTIC_DRIVER == false then return standIn("switched off") end
    local anim = loaded(DRIVE_ANIM)
    if not anim then return standIn("the driving pose isn't loaded (loads at the next main menu visit)") end
    local c, which = nil, nil
    for _, p in ipairs(DRIVERS) do c = loaded(p); if c then which = p:match("([^%.]+)_C$"); break end end
    if not c then return standIn("no Majestic agent is loaded (they load once they've been met)") end
    local seat = seatWorld()
    local xf = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = seat, Scale3D = { X = 1, Y = 1, Z = 1 } }
    local a = nil
    pcall(function()
        local gs = OK.getStatics()
        local d = gs:BeginDeferredActorSpawnFromClass(OK.getWorld(), c, xf, 1, nil)
        a = gs:FinishSpawningActor(d, xf)
    end)
    if not valid(a) then return standIn("the agent couldn't be made") end
    S.driver = a
    S.parts[#S.parts + 1] = a
    -- no AI, no collision, no walking: a passenger
    pcall(function() a:GetController().BrainComponent:StopLogic("Majestic driver") end)
    pcall(function() a:GetController():UnPossess() end)
    pcall(function() a.CharacterMovement:DisableMovement() end)
    pcall(function() a:SetActorEnableCollision(false) end)
    pcall(function() a.CapsuleComponent:SetCollisionEnabled(0) end)
    pcall(function() a.Mesh:SetCollisionEnabled(0) end)
    -- (build 368: sealed in the dome - PK and the mind powers can't reach him; PK takes the whole saucer)
    pcall(function() a.m_bCanBeTargetedByMentalAbilities = false end)
    pcall(function() a:K2_AttachToActor(S.root, FName("None"), 2, 2, 1, false) end)
    local sp = S.M.spots and S.M.spots.seat or { X = -22, Y = 0, Z = 158 }
    S.seatRel = { X = sp.X, Y = sp.Y, Z = sp.Z + (CFG.MAJESTIC_SEAT_UP or 0) }
    pcall(function() a:K2_SetActorRelativeLocation(S.seatRel, false, {}, true) end)
    pcall(function() a:K2_SetActorRelativeRotation({ Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true) end)
    -- the pose: the game's own car-driver loop, if it's made for his skeleton
    local fits = false
    pcall(function()
        local s1, s2 = a.Mesh.SkeletalMesh.Skeleton, anim.Skeleton
        fits = valid(s1) and valid(s2) and OK.keyOf(s1) == OK.keyOf(s2)
    end)
    pcall(function() a.Mesh.VisibilityBasedAnimTickOption = 0 end)
    -- (build 348, Keaton: "the agent sits far outside it". The car-driver pose is made for
    -- another skeleton than the agents', and played on his it threw his body far off his
    -- place. Now: the pose only on a skeleton it's made for; otherwise he stands in the
    -- cockpit in his own stance, feet on its floor, and turns with it)
    if not fits and CFG.MAJESTIC_ANY_POSE ~= true then
        local fl = S.M.spots and S.M.spots.floor or { X = 0, Y = 0, Z = 120 }
        local hh = 90
        pcall(function() hh = a.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
        S.seatRel = { X = fl.X, Y = fl.Y, Z = fl.Z + hh + (CFG.MAJESTIC_SEAT_UP or 0) }
        -- (build 386, Keaton: "magestic saucer dude in sky not ship". Attached, he didn't follow
        -- it - as the other crews before 363. Held in place every frame by the seats now)
        if state.seatHold and state.seatHold(a, S.root, { X = fl.X, Y = fl.Y, Z = fl.Z + (CFG.MAJESTIC_SEAT_UP or 0) }, 0, "Majestic driver") then
            S.seated = true
        else
            pcall(function() a:K2_SetActorRelativeLocation(S.seatRel, false, {}, true) end)
        end
        mlog("driver: %s standing in the cockpit (the driving pose is for another skeleton)", which or "?")
        return
    end
    local okP = pcall(function() a.Mesh:PlayAnimation(anim, true) end)
    mlog("driver: %s in the seat, car-driver pose %s (skeleton %s)", which or "?", okP and "playing" or "couldn't play", fits and "the same" or "not the same - may look wrong")
    if not okP then return standIn("the pose wouldn't play") end
    S.fitAt = os.clock() + 0.6
end
-- (0.6 s on: the hips moved onto the seat - where the pose puts them is the pose's own)
local function fitDriver()
    if not (S and valid(S.driver) and S.fitAt and os.clock() >= S.fitAt) then return end
    S.fitAt = nil
    local a = S.driver
    local hip = nil
    for _, b in ipairs({ "pelvis", "Pelvis", "hips", "Hips", "Bip01_Pelvis" }) do
        local ok, l = pcall(function() return a.Mesh:GetSocketLocation(FName(b)) end)
        if ok and l and type(l.X) == "number" and (l.X ~= 0 or l.Y ~= 0 or l.Z ~= 0) then hip = l; break end
    end
    if not hip then mlog("driver: no hip bone found; left at the seat as he is"); return end
    local want = seatWorld()
    local y = math.rad(S.yaw)
    local dx, dy, dz = want.X - hip.X, want.Y - hip.Y, want.Z - hip.Z
    -- (world to the saucer's own axes)
    local rx, ry = math.cos(y) * dx + math.sin(y) * dy, -math.sin(y) * dx + math.cos(y) * dy
    S.seatRel = { X = S.seatRel.X + rx, Y = S.seatRel.Y + ry, Z = S.seatRel.Z + dz }
    pcall(function() a:K2_SetActorRelativeLocation(S.seatRel, false, {}, true) end)
    mlog("driver: hips moved %.0f / %.0f / %.0f cm onto the seat", rx, ry, dz)
end
-- shot down: thrown out, limp
local function throwDriver()
    local a = S and S.driver
    if not valid(a) then return end
    if state.seatFree then state.seatFree(a, false) end
    pcall(function() a:K2_DetachFromActor(1, 1, 1) end)
    local okR = pcall(function()
        local m = a.Mesh
        m:SetCollisionProfileName(FName("Ragdoll"))
        m:SetCollisionEnabled(3)
        m:SetAllBodiesSimulatePhysics(true)
        local y = math.rad(S.yaw + 90 + math.random(-40, 40))
        m:AddImpulse({ X = math.cos(y) * 600, Y = math.sin(y) * 600, Z = 900 }, FName("None"), true)
    end)
    mlog("driver: thrown out (%s)", okR and "limp" or "couldn't go limp")
end

local function clear(why)
    if not S then return end
    for _, a in ipairs(S.parts) do (state.modelRelease or function(x) if valid(x) then pcall(function() x:K2_DestroyActor() end) end end)(a) end
    if state.shotWatch then state.shotWatch.majestic = nil end
    mlog("taken away (%s)", why)
    S = nil
end
OK.onWorldChange(function() S = nil; if state.shotWatch then state.shotWatch.majestic = nil end end)
if state.onPlayersDown then state.onPlayersDown("Majestic saucer", function() if S then clear("every player is down") end end) end

-- on it? 5 m round, 1.6 m up, 0.7 m down; the dome up to 3.3 m (the model's own numbers)
local function onIt(p, c, pad)
    pad = pad or 0
    local dx, dy, dz = p.X - c.X, p.Y - c.Y, p.Z - c.Z
    local r = math.sqrt(dx * dx + dy * dy)
    if r < 500 + pad and dz > -70 - pad and dz < 160 + pad then return true end
    return r < 220 + pad and dz >= 0 and dz < 330 + pad
end
local function damage(dmg, what, at)
    if not (S and S.hp > 0 and S.root) then return end
    S.hp = S.hp - dmg
    S.hits = S.hits + 1
    if S.hits <= 8 or S.hp <= 0 then mlog("hit by %s (-%.1f, %.0f of %.0f left)", tostring(what), dmg, math.max(0, S.hp), S.hpMax) end
    if S.hits % 3 == 1 then fx("hit", at, 0.4) end
    if os.clock() >= (S.hitSndAt or 0) then S.hitSndAt = os.clock() + 0.3; snd("hit", at, 0.8, 1.2) end
    if S.hp < S.hpMax / 2 and not S.smoke and S.M.spots and S.M.spots.smoke then
        S.smoke = true
        for _, sp in ipairs(S.M.spots.smoke) do
            local c = fx("smoke", nil, 0.8, S.root:K2_GetRootComponent())
            if c then pcall(function() c:K2_SetRelativeLocation(sp, false, {}, true) end) end
        end
        mlog("smoking")
    end
    if S.hp <= 0 then
        S.down = { at = clk(), vz = 0, spin = 40 }
        pcall(throwDriver)
        local c = S.at
        snd("die", c, 1.0, 1.0)
        if state.bigBoom then pcall(state.bigBoom, { X = c.X, Y = c.Y, Z = c.Z + 100 }, 1.5) end
        mlog("shot down")
    end
end
state.majesticDamage = damage

-- one part drawn (each paint its own section) and put on the body
local function drawPart(name)
    local surf = S.M.parts[name]
    if not surf then return end
    local list = {}
    for paint, d in pairs(surf) do
        if not SKIP[paint] then list[#list + 1] = { paint, d, S.mats[paint] } end
    end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local ok, a, why = pcall(state.modelParts, list, "majestic " .. name, false)
    if not ok then why = a; a = nil end
    if not valid(a) then mlog("part %s couldn't be drawn (%s)", name, tostring(why)); if name == "body" then clear("no body") end; return end
    S.parts[#S.parts + 1] = a
    if name == "body" then
        S.root = a
        pcall(function() a:K2_SetActorLocationAndRotation(S.at, { Pitch = 0, Yaw = S.yaw, Roll = 0 }, false, {}, true) end)
        if state.enemyLoop then S.hum = state.enemyLoop(SND.hum, a, CFG.MAJESTIC_HUM_VOLUME or 0.7, 1.6) end
        local okD, eD = pcall(makeDriver)
        if not okD then standIn(tostring(eD)) end
        return
    end
    local rel = { X = 0, Y = 0, Z = 0 }
    if SPOT[name] and S.M.spots and S.M.spots[SPOT[name]] then rel = S.M.spots[SPOT[name]] end
    pcall(function() a:K2_AttachToComponent(S.root:K2_GetRootComponent(), FName("None"), 0, 0, 0, false) end)
    pcall(function() a:K2_GetRootComponent():K2_SetRelativeLocationAndRotation(rel, { Pitch = 0, Yaw = 0, Roll = 0 }, false, {}, true) end)
    if name == "ring" or name == "fan" then S.spin[#S.spin + 1] = { a = a, rate = name == "ring" and 60 or 400, rel = rel, yaw = 0 } end
end

function state.spawnMajestic()
    if not state.modelParts then return false end
    local m = model()
    if not m then return false end
    local ps = players()
    if #ps == 0 then return false end
    OK.runGame("majesticMake", function()
        if S then clear("another was sent") end
        local p = ps[1]
        local yaw = 0
        pcall(function() yaw = p.pawn:K2_GetActorRotation().Yaw end)
        local y = math.rad(yaw)
        local at = { X = p.l.X + math.cos(y) * 6000, Y = p.l.Y + math.sin(y) * 6000, Z = p.l.Z + 2500 }
        S = { M = m, at = at, yaw = yaw + 180, parts = {}, spin = {}, todo = {}, hp = CFG.MAJESTIC_HP or 250, hits = 0,
              tgt = p, ang = y + math.pi, anchor = { X = p.l.X, Y = p.l.Y, Z = p.l.Z }, born = clk() }
        S.hpMax = S.hp
        S.mats = {}
        local nm = 0
        for name, c in pairs(m.colours or {}) do
            local mid = state.paintMat and state.paintMat(c)
            if mid then S.mats[name] = mid; nm = nm + 1 end
        end
        if m.fitted and state.fittedMats then state.fittedMats(m.fitted, S.mats) end
        for _, n in ipairs(PARTS) do S.todo[#S.todo + 1] = n end
        mlog("coming in, %.0f m ahead of P1: %d parts to draw, %d paints", 60, #S.todo, nm)
        state.shotWatch = state.shotWatch or {}
        state.shotWatch.majestic = function(e, powerOf)
            if not (S and S.root and S.hp > 0 and e.mine and e.at) then return end
            if onIt(e.at, S.at) then damage((powerOf and powerOf(e.n) or 1) * (CFG.MAJESTIC_DAMAGE or 1.0), e.n, e.at) end
        end
    end)
    return true
end

-- drawing: a part every 0.15 s
OK.addTickJob("majesticDraw", 0.15, function()
    if S and S.fitAt then pcall(fitDriver) end
    if not (S and #S.todo > 0) then return end
    local n = table.remove(S.todo, 1)
    local ok, err = pcall(drawPart, n)
    if not ok then mlog("drawing %s stopped: %s", n, tostring(err)) end
    if S and #S.todo == 0 then mlog("all %d parts drawn", #S.parts) end
end)

-- flying
OK.addTickJob("majesticFly", 0.02, function()
    if not (S and S.root and valid(S.root)) then return end
    local now = clk()
    local dt = math.min(0.05, now - (S.last or now))
    S.last = now
    if dt <= 0 then return end   -- (paused)
    for _, s in ipairs(S.spin) do
        s.yaw = (s.yaw + s.rate * dt) % 360
        if valid(s.a) then pcall(function() s.a:K2_GetRootComponent():K2_SetRelativeLocationAndRotation(s.rel, { Pitch = 0, Yaw = s.yaw, Roll = 0 }, false, {}, true) end) end
    end
    local c = S.at
    if S.pk and not S.down then return end   -- (held or thrown with PK)
    if S.down then
        -- falling, spinning; on the ground: a blast, gone 8 s later
        local d = S.down
        if d.landed then
            if now - d.landed > 8 then clear("wreck gone") end
            return
        end
        d.vz = d.vz - 980 * dt
        d.spin = math.min(300, d.spin + 120 * dt)
        S.yaw = S.yaw + d.spin * dt
        local nxt = { X = c.X, Y = c.Y, Z = c.Z + d.vz * dt }
        if not d.gz or os.clock() >= (d.traceAt or 0) then d.traceAt = os.clock() + 0.1; d.gz = groundUnder(c.X, c.Y, c.Z - 100, S.parts) end
        if (d.gz and nxt.Z - 70 <= d.gz) or now - d.at > 12 then
            if d.gz then nxt.Z = d.gz + 70 end
            d.landed = now
            if state.bigBoom then pcall(state.bigBoom, nxt, 2.5) end
            mlog("crashed")
            -- (build 352: a solid wreck - a hidden box of its size, gone with its parts)
            local blk = state.wreckBlock and state.wreckBlock({ X = nxt.X, Y = nxt.Y, Z = nxt.Z - 70 }, S.yaw, 800, 800, 260)
            if blk then S.parts[#S.parts + 1] = blk; S.block = blk end
        end
        S.at = nxt
        pcall(function() S.root:K2_SetActorLocationAndRotation(nxt, { Pitch = 12, Yaw = S.yaw, Roll = 18 }, false, {}, true) end)
        return
    end
    if state.enemyPaused and state.enemyPaused() then return end
    -- the target: the nearest player, looked at every 6 s
    if now >= (S.pickAt or 0) then
        S.pickAt = now + 6
        local best, bd = nil, nil
        for _, p in ipairs(players()) do
            local dd = (p.l.X - c.X) ^ 2 + (p.l.Y - c.Y) ^ 2
            if not bd or dd < bd then best, bd = p, dd end
        end
        if best then S.tgt = best end
    end
    local T = nil
    pcall(function() if valid(S.tgt.pawn) then T = S.tgt.pawn:K2_GetActorLocation() end end)
    if not T then return end
    -- a spot that follows him slowly (as the helicopter: 7 m/s across, 1.2 m/s up)
    local A = S.anchor
    local ax, ay = T.X - A.X, T.Y - A.Y
    local ad = math.sqrt(ax * ax + ay * ay)
    local mv = (CFG.MAJESTIC_FOLLOW or 700) * dt
    if ad > mv then A.X, A.Y = A.X + ax / ad * mv, A.Y + ay / ad * mv else A.X, A.Y = T.X, T.Y end
    if T.Z > A.Z then A.Z = math.min(T.Z, A.Z + 120 * dt) else A.Z = math.max(T.Z, A.Z - 800 * dt) end
    -- circling it, 22 m out and 9 m up, slowly
    S.ang = S.ang + dt * (CFG.MAJESTIC_CIRCLE or 0.12)
    -- (build 348, Keaton: "it hovers too high, it should act like a hover tank that can go
    -- over buildings": 3 m over the ground under it - its place above is the ground, roofs
    -- included - instead of 9 m over him)
    local R, H = CFG.MAJESTIC_RANGE or 2200, CFG.MAJESTIC_HEIGHT or 300
    local want = { X = A.X + math.cos(S.ang) * R, Y = A.Y + math.sin(S.ang) * R, Z = A.Z + H }
    -- (hover tank: the highest ground under it and 8 m ahead on its way, roofs included, plus H)
    if CFG.MAJESTIC_HOVER_TANK ~= false then
        if not S.gz or now >= (S.gzAt or 0) then
            S.gzAt = now + 0.15
            local hx, hy = want.X - c.X, want.Y - c.Y
            local hl = math.max(1, math.sqrt(hx * hx + hy * hy))
            local g1 = groundUnder(c.X, c.Y, c.Z + 3000, S.parts)
            local g2 = groundUnder(c.X + hx / hl * 800, c.Y + hy / hl * 800, c.Z + 3000, S.parts)
            S.gz = math.max(g1 or -1e9, g2 or -1e9)
            if S.gz < -1e8 then S.gz = nil end
        end
        if S.gz then want.Z = S.gz + H end
    end
    -- (build 352, Keaton: enemies should know how to fight a player in a saucer: against a
    -- flying saucer it leaves the ground and comes up to fight it at its height, 6 m under)
    if (OK.nameOf(S.tgt.pawn) or ""):find("UFO", 1, true) then want.Z = math.max(want.Z, T.Z - (CFG.MAJESTIC_VS_SAUCER_UNDER or 600)) end
    local mx, my, mz = want.X - c.X, want.Y - c.Y, want.Z - c.Z
    local md = math.sqrt(mx * mx + my * my + mz * mz)
    local top = (CFG.MAJESTIC_SPEED or 1300) * dt
    local k = md > top and top / md or 1
    local nxt = { X = c.X + mx * k, Y = c.Y + my * k, Z = c.Z + mz * k }
    local cz = (CFG.MAJESTIC_CLIMB or 900) * dt
    -- (build 363: a building in the way - it slides along it and rises over it)
    if state.wallXY then
        local blocked
        nxt.X, nxt.Y, blocked = state.wallXY("Majestic saucer", c, nxt.X, nxt.Y, 500, S.parts, 0)
        if blocked then nxt.Z = c.Z + cz end
    end
    if nxt.Z - c.Z > cz then nxt.Z = c.Z + cz end
    -- (its front, where the gun is, turned towards him; a gentle bob and a lean into the way it goes)
    local face = math.deg(math.atan(T.Y - c.Y, T.X - c.X))
    local dy = ((face - S.yaw + 540) % 360) - 180
    S.yaw = S.yaw + math.max(-60 * dt, math.min(60 * dt, dy))
    nxt.Z = nxt.Z + math.sin(now * 1.7) * 12 * dt
    local lean = math.max(-8, math.min(8, (md > 50 and 1 or 0) * 8 * (k < 1 and 1 or md / math.max(1, top))))
    S.at = nxt
    pcall(function() S.root:K2_SetActorLocationAndRotation(nxt, { Pitch = -lean * 0.5, Yaw = S.yaw, Roll = 0 }, false, {}, true) end)
    -- (build 343) its gun: the Majestic agents' alien-tech rifle, a burst of 8 every 6 s when
    -- it's within 60 m and facing him (within 30 degrees)
    if #S.todo == 0 and state.bossShot and now - S.born > 6 then
        local dd = math.sqrt((T.X - nxt.X) ^ 2 + (T.Y - nxt.Y) ^ 2 + (T.Z - nxt.Z) ^ 2)
        if not S.burst and now >= (S.gunAt or 0) and dd < (CFG.MAJESTIC_GUN_RANGE or 6000) and math.abs(dy) < 30 then
            S.burst, S.shotAt = 0, now
        end
        if S.burst and now >= S.shotAt then
            S.burst = S.burst + 1
            S.shotAt = now + 0.12
            local g = S.M.spots and S.M.spots.gun or { X = 305, Y = 0, Z = 132 }
            local mz = S.M.spots and S.M.spots.muzzle or { X = 302, Y = 0, Z = 0 }
            local yr = math.rad(S.yaw)
            local fx_, fz = g.X + mz.X, g.Z + mz.Z
            local from = { X = nxt.X + math.cos(yr) * fx_, Y = nxt.Y + math.sin(yr) * fx_, Z = nxt.Z + fz }
            local sp = CFG.MAJESTIC_GUN_SPREAD or 120
            state.bossShot("alienrifle", from, { X = T.X + (math.random() - 0.5) * sp, Y = T.Y + (math.random() - 0.5) * sp, Z = T.Z + (math.random() - 0.3) * sp }, 6000, { ignore = S.root })
            if S.burst >= (CFG.MAJESTIC_GUN_BURST or 8) then S.burst = nil; S.gunAt = now + (CFG.MAJESTIC_GUN_EVERY or 6) end
        end
    end
end, function() return S == nil end)

-- a thrown car, or anything pushed into it with PK
OK.addTickJob("majesticThreats", 0.1, function()
    if not (S and S.root and S.hp > 0 and not S.down) then return end
    if state.enemyPaused and state.enemyPaused() then return end
    local c = S.at
    for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
        local okL, l = pcall(function() return v:K2_GetActorLocation() end)
        if okL and l and onIt(l, c, 250) then
            local sp = 0
            pcall(function() local u = v:GetVelocity(); sp = math.sqrt(u.X * u.X + u.Y * u.Y + u.Z * u.Z) end)
            if sp > (CFG.HELI_CAR_SPEED or 700) or l.Z > c.Z - 100 then
                damage(CFG.MAJESTIC_CAR_DAMAGE or 1000, "a thrown car", l)
                pcall(function() v:K2_GetRootComponent():SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = -500 }, true, FName("None")) end)
                return
            end
        end
    end
    for _, p in ipairs(players()) do
        local okH, h = pcall(state.pkHeldOf or function() return nil end, p.pawn)
        if okH and valid(h) and os.clock() >= (S.pkHitAt or 0) then
            local okL, l = pcall(function() return h:K2_GetActorLocation() end)
            if okL and l and onIt(l, c, 200) then
                S.pkHitAt = os.clock() + 0.5
                local nm = (OK.shortName(h) or ""):lower()
                local car = nm:find("vehicle", 1, true) or nm:find("car", 1, true) or nm:find("truck", 1, true)
                damage(car and (CFG.MAJESTIC_CAR_DAMAGE or 1000) or 25, "PK", l)
            end
        end
    end
end)

-- (build 352) its health for the modded enemies' health bar (overkill_enemybars.lua)
state.ourEnemies = state.ourEnemies or {}
state.ourEnemies.majestic = function()
    if not (S and S.hp and S.hp > 0 and S.at and not S.down) then return nil end
    return { { n = "Majestic saucer", f = S.hp / (CFG.MAJESTIC_HP or 250), l = S.at, x = S } }
end
-- (build 366: PK lifts and throws it - overkill_pkvehicles.lua)
state.pkReg = state.pkReg or {}
state.pkReg.majestic = function()
    if S and S.root and valid(S.root) and S.down and S.down.landed and state.pkWreck then
    -- (build 384: its wreck can be lifted too)
    return { state.pkWreck and state.pkWreck({ key = "majestic", name = "Majestic saucer", r = 500, root = S.root, flag = S, ign = S.parts, heavy = CFG.PK_HEAVY_MAJESTIC or 0.35,
        extra = { S.block }, onLand = function() if S and S.down then S.down.landed = clk() end end,
        get = function() return S and S.at end, set = function(p) if S then S.at = { X = p.X, Y = p.Y, Z = p.Z } end end }) or nil }
    end
    if not (S and S.root and valid(S.root) and S.hp and S.hp > 0 and not S.down) then return nil end
    return { { key = "majestic", name = "Majestic saucer", r = 500, root = S.root, flag = S, ign = S.parts, heavy = CFG.PK_HEAVY_MAJESTIC or 0.35,
        get = function() return S and S.at end,
        set = function(p) if S then S.at = { X = p.X, Y = p.Y, Z = p.Z } end end,
        hurt = function(d, w, at) damage(d, w, at) end,
        hpMax = function() return S.hpMax or CFG.MAJESTIC_HP or 250 end } }
end

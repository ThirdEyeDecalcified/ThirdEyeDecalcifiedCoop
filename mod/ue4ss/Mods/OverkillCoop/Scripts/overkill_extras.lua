--[[
    Third Eye Decalcified Co-op - extra trainer options (loaded by main.lua)
    Each one is marked TEST in the menu until it's been tried in the game.
    Like the rest of the trainer, everything goes back to normal when you leave a map.
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local subObj, getPawn = OK.subObj, OK.getPawn

state.trainerExtras = state.trainerExtras or {}
local function add(e) state.trainerExtras[#state.trainerExtras + 1] = e end

local function players()
    local list = { OK.player1Controller() }
    if valid(state.p2) then list[#list + 1] = state.p2 end
    for slot = 3, 4 do   -- Players 3 and 4 get the same trainer settings
        local xp = state.extraPlayers and state.extraPlayers[slot]
        if valid(xp) then list[#list + 1] = xp end
    end
    return list
end

local function npcs(maxDist)
    local list = {}
    local center = nil
    pcall(function() center = getPawn(OK.player1Controller()):K2_GetActorLocation() end)
    local pk = {}
    for _, pc in ipairs(players()) do local pw = getPawn(pc); if valid(pw) then pk[OK.keyOf(pw)] = true end end
    pcall(function()
        local out = {}
        OK.getStatics():GetAllActorsOfClass(OK.getWorld(), StaticFindObject("/Script/Engine.Character"), out)
        for _, a in ipairs(out) do
            local v = a
            if type(a) == "userdata" and not valid(a) then pcall(function() v = a:get() end) end
            if valid(v) and not pk[OK.keyOf(v)] then
                local near = true
                if maxDist and center then
                    local okL, l = pcall(function() return v:K2_GetActorLocation() end)
                    if okL and l then
                        local dx, dy, dz = l.X - center.X, l.Y - center.Y, l.Z - center.Z
                        near = dx * dx + dy * dy + dz * dz < maxDist * maxDist
                    end
                end
                if near then list[#list + 1] = v end
            end
        end
    end)
    return list
end

------------------------------------------------------------------------------------------
-- TEST Run speed (both players)
------------------------------------------------------------------------------------------
local SPEED_FIELDS = { "MaxWalkSpeed", "MaxWalkSpeedCrouched", "MaxSwimSpeed", "MaxFlySpeed", "MaxAcceleration" }
local runFactor, runBase = 1.0, {}
local RUN = { ["Normal"] = 1.0, ["x1.5"] = 1.5, ["x2"] = 2.0, ["x3"] = 3.0 }
local function applyRun()
    for _, pc in ipairs(players()) do
        local pw = getPawn(pc)
        local cm = subObj(pw, "CharacterMovement")
        if cm then
            local k = OK.keyOf(cm)
            if not runBase[k] then
                runBase[k] = {}
                for _, f in ipairs(SPEED_FIELDS) do pcall(function() runBase[k][f] = cm[f] end) end
            end
            for _, f in ipairs(SPEED_FIELDS) do
                local b = runBase[k][f]
                if type(b) == "number" then pcall(function() cm[f] = b * runFactor end) end
            end
        end
    end
end
add({ key = "x_run", page = 3, label = "Run speed (all players)", options = { "Normal", "x1.5", "x2", "x3" },
    get = function() return state.trRun or "Normal" end,
    set = function(v) state.trRun = v; runFactor = RUN[v] or 1.0; applyRun(); log("Trainer: run speed %s", v) end,
    reset = function() if runFactor ~= 1.0 then runFactor = 1.0; applyRun() end; state.trRun = nil; runBase = {} end })
OK.addTickJob("x_runKeep", 1.0, function() if runFactor ~= 1.0 then applyRun() end end)   -- new bodies too
OK.onWorldChange(function() runBase = {}; runFactor = 1.0; state.trRun = nil end)

------------------------------------------------------------------------------------------
-- TEST Camera field of view on foot (both players)
------------------------------------------------------------------------------------------
local FOVS = { ["Game default"] = nil, ["80"] = 80, ["100"] = 100, ["120"] = 120 }
local fovWanted = nil
local fovBase = {}   -- camera address -> its own field of view
local function applyFov()
    for _, pc in ipairs(players()) do
        local cam = subObj(pc, "PlayerCameraManager")
        if cam then
            if fovWanted then pcall(function() cam:SetFOV(fovWanted) end) else pcall(function() cam:UnlockFOV() end) end
        end
        -- the game draws through Crypto's own follow camera
        local fc = subObj(getPawn(pc), "m_pFollowCamera")
        if fc then
            local k = OK.keyOf(fc)
            if fovBase[k] == nil then
                local okF, f = pcall(function() return fc.FieldOfView end)
                fovBase[k] = (okF and type(f) == "number") and f or 90
                log("Trainer: field of view: Crypto's camera %s (was %.0f)", OK.shortName(fc), fovBase[k])
            end
            local want = fovWanted or fovBase[k]
            pcall(function() fc:SetFieldOfView(want) end)
            pcall(function() fc.FieldOfView = want end)
        end
        -- the game's own camera system (m_pCameraHandle) may set it every frame: find its FOV
        -- numbers once (logged), then push ours into them too
        local ch = subObj(getPawn(pc), "m_pCameraHandle")
        if ch then
            local k = "h" .. OK.keyOf(ch)
            if fovBase[k] == nil then
                fovBase[k] = {}
                pcall(function()
                    local c = ch:GetClass()
                    while c and valid(c) do
                        c:ForEachProperty(function(pp)
                            local n = pp:GetFName():ToString()
                            if n:lower():find("fov") or n:lower():find("fieldofview") then
                                local okV, v = pcall(function() return ch[n] end)
                                fovBase[k][#fovBase[k] + 1] = { n = n, v = okV and v or nil }
                                log("Trainer: field of view: camera handle %s.%s = %s", OK.shortName(ch), n, tostring(okV and v))
                            end
                        end)
                        local okS, sup = pcall(function() return c:GetSuperStruct() end)
                        c = okS and sup or nil
                    end
                end)
                if #fovBase[k] == 0 then log("Trainer: field of view: camera handle %s has no FOV setting", OK.shortName(ch)) end
            end
            for _, e in ipairs(fovBase[k]) do
                if type(e.v) == "number" then
                    local n = e.n
                    pcall(function() ch[n] = fovWanted or e.v end)
                end
            end
        end
        if cam then
            if fovWanted then pcall(function() cam.DefaultFOV = fovWanted end) end
        end
    end
end
OK.onWorldChange(function() fovBase = {} end)
add({ key = "x_fov", page = 4, label = "Camera field of view (all players)", options = { "Game default", "80", "100", "120" },
    get = function() return state.trFov or "Game default" end,
    set = function(v) state.trFov = v; fovWanted = FOVS[v]; applyFov(); log("Trainer: field of view %s", v) end,
    reset = function() if fovWanted then fovWanted = nil; applyFov() end; state.trFov = nil end })
OK.addTickJob("x_fovKeep", 0.0, function() if fovWanted then applyFov() end end)   -- every frame: the game sets it back

------------------------------------------------------------------------------------------
-- TEST NPC size (giant / tiny people)
------------------------------------------------------------------------------------------
local NPC_SIZES = { ["Normal"] = 1.0, ["Giant (x2)"] = 2.0, ["Huge (x3)"] = 3.0, ["Colossal (x10)"] = 10.0,
    ["Tiny (x0.5)"] = 0.5, ["Smallest (x0.1)"] = 0.1 }
local npcScale, npcTouched = 1.0, {}
-- growing lifts them by the extra capsule height first, so their feet don't end up in the
-- ground (the Colossal player sank into it the same way)
local function liftFor(a, from, to)
    if to <= from then return end
    local hh = 90
    pcall(function() hh = a.CapsuleComponent:GetUnscaledCapsuleHalfHeight() end)
    pcall(function()
        local l = a:K2_GetActorLocation()
        a:K2_SetActorLocation({ X = l.X, Y = l.Y, Z = l.Z + hh * (to - from) + 5 }, false, {}, true)
    end)
end
local function applyNpcSize()
    for _, n in ipairs(npcs(npcScale >= 5 and 15000 or 8000)) do
        local k = OK.keyOf(n)
        local was = npcTouched[k] or 1.0
        if was ~= npcScale then
            liftFor(n, was, npcScale)
            pcall(function() n:SetActorScale3D({ X = npcScale, Y = npcScale, Z = npcScale }) end)
            npcTouched[k] = npcScale ~= 1.0 and npcScale or nil
        end
    end
end
add({ key = "x_npcsize", page = 4, label = "People's size (NPCs near you)", options = { "Normal", "Giant (x2)", "Huge (x3)", "Colossal (x10)", "Tiny (x0.5)", "Smallest (x0.1)" },
    get = function() return state.trNpcSize or "Normal" end,
    set = function(v) state.trNpcSize = v; npcScale = NPC_SIZES[v] or 1.0; applyNpcSize(); log("Trainer: NPC size %s", v) end,
    reset = function() if npcScale ~= 1.0 then npcScale = 1.0; applyNpcSize() end; state.trNpcSize = nil; npcTouched = {} end })
OK.addTickJob("x_npcSizeKeep", 2.0, function() if npcScale ~= 1.0 then applyNpcSize() end end)
OK.onWorldChange(function() npcScale, npcTouched = 1.0, {}; state.trNpcSize = nil end)

------------------------------------------------------------------------------------------
-- TEST NPCs can't die
------------------------------------------------------------------------------------------
local noDeath = false
add({ key = "x_nodeath", page = 4, label = "People can't die (they heal back up)", options = { "Off", "On" },
    get = function() return state.trNoDeath or "Off" end,
    set = function(v) state.trNoDeath = v; noDeath = v == "On"; log("Trainer: NPCs can't die %s", v) end,
    reset = function() noDeath = false; state.trNoDeath = nil end })
OK.addTickJob("x_noDeath", 0.25, function()
    if not noDeath then return end
    for _, n in ipairs(npcs(6000)) do
        local r = OK.healthRatio(n)
        if type(r) == "number" and r > 0 and r < 0.35 then
            pcall(function() OK.setRatio(OK.stat(n, "m_pHealthStat"), 1.0) end)
        end
    end
end)
OK.onWorldChange(function() noDeath = false; state.trNoDeath = nil end)

------------------------------------------------------------------------------------------
-- TEST Hide the HUD per player
------------------------------------------------------------------------------------------
local hudHidden = { false, false, false, false }
-- Hiding: each of the player's HUD widgets is set hidden, remembering how it was; showing puts
-- every one back (and full opacity), including widgets the game made while it was hidden.
local hudWas = {}   -- widget key -> visibility before we hid it
local function setHud(i, hidden)
    local pc = players()[i]
    if not valid(pc) then return end
    for _, w in ipairs(OK.hudWidgetsOf(pc)) do
        local k = OK.keyOf(w)
        if hidden then
            if hudWas[k] == nil then
                local okV, v = pcall(function() return w:GetVisibility() end)
                hudWas[k] = (okV and type(v) == "number" and v ~= 1 and v ~= 2) and v or 3
            end
            pcall(function() w:SetVisibility(2) end)
        else
            local v = hudWas[k]
            if v ~= nil then pcall(function() w:SetVisibility(v) end); hudWas[k] = nil end
            pcall(function() w:SetRenderOpacity(1.0) end)
        end
    end
end
OK.onWorldChange(function() hudWas = {} end)
state.setHudHidden = function(i, hidden) setHud(i, hidden or hudHidden[i]) end   -- (the wheel uses this too)
add({ key = "x_hud", page = 3, label = "Hide the HUD (the game's and the mod's)", options = { "Off", "Player 1", "Player 2", "Player 3", "Player 4", "Both", "All players" },
    get = function() return state.trHud or "Off" end,
    set = function(v)
        state.trHud = v
        for i = 1, 4 do
            hudHidden[i] = v == "All players" or (v == "Both" and i <= 2) or v == ("Player " .. i)
            setHud(i, hudHidden[i])
        end
        log("Trainer: hide HUD %s", v)
    end,
    reset = function() for i = 1, 4 do if hudHidden[i] then hudHidden[i] = false; setHud(i, false) end end; state.trHud = nil end })
OK.addTickJob("x_hudKeep", 0.5, function()
    for i = 1, 4 do if hudHidden[i] then setHud(i, true) end end
end)
state.hudHiddenByTrainer = function(i) return hudHidden[i] end
OK.onWorldChange(function() hudHidden = { false, false, false, false }; state.trHud = nil end)

------------------------------------------------------------------------------------------
-- TEST Vehicle size
------------------------------------------------------------------------------------------
local carScale, carTouched = 1.0, {}
local CAR_SIZES = { ["Normal"] = 1.0, ["Giant (x2)"] = 2.0, ["Colossal (x10)"] = 10.0, ["Tiny (x0.5)"] = 0.5,
    ["Toy (x0.25)"] = 0.25, ["Smallest (x0.1)"] = 0.1 }
-- the lowest point of a vehicle (so a grown one can be lifted out of the road)
local function bottomOf(v)
    local z = nil
    pcall(function()
        local o, e = {}, {}
        v:GetActorBounds(true, o, e)
        if o.Z and e.Z then z = o.Z - e.Z end
    end)
    return z
end
local function applyCarSize()
    pcall(function()
        for _, v in ipairs(FindAllOf("BFGBasicVehicle") or {}) do
            if valid(v) then
                local k = OK.keyOf(v)
                -- (its real size, not what the mod last gave it: the traffic hands its cars
                -- out again at their own size further down the road)
                local was = carTouched[k] or 1.0
                pcall(function() local s0 = v:GetActorScale3D().X; if type(s0) == "number" and s0 > 0 then was = s0 end end)
                if math.abs(was - carScale) > 0.001 then
                    local b0 = carScale > was and bottomOf(v)
                    pcall(function() v:SetActorScale3D({ X = carScale, Y = carScale, Z = carScale }) end)
                    local b1 = b0 and bottomOf(v)
                    if b0 and b1 and b1 < b0 then
                        pcall(function()
                            local l = v:K2_GetActorLocation()
                            v:K2_SetActorLocation({ X = l.X, Y = l.Y, Z = l.Z + (b0 - b1) + 10 }, false, {}, true)
                        end)
                    end
                    carTouched[k] = carScale ~= 1.0 and carScale or nil
                end
            end
        end
    end)
end
add({ key = "x_carsize", page = 4, label = "Vehicle size", options = { "Normal", "Giant (x2)", "Colossal (x10)", "Tiny (x0.5)", "Toy (x0.25)", "Smallest (x0.1)" },
    get = function() return state.trCarSize or "Normal" end,
    set = function(v) state.trCarSize = v; carScale = CAR_SIZES[v] or 1.0; applyCarSize(); log("Trainer: vehicle size %s", v) end,
    reset = function() if carScale ~= 1.0 then carScale = 1.0; applyCarSize() end; state.trCarSize = nil; carTouched = {} end })
OK.addTickJob("x_carSizeKeep", 2.0, function() if carScale ~= 1.0 then applyCarSize() end end)
OK.onWorldChange(function() carScale, carTouched = 1.0, {}; state.trCarSize = nil end)

------------------------------------------------------------------------------------------
-- TEST Zap-O-Matic chain length (both players)
------------------------------------------------------------------------------------------
local CHAINS = { ["Game default"] = nil, ["5 jumps"] = 5, ["10 jumps"] = 10, ["20 jumps (chaos)"] = 20 }
local chainWanted, chainBase = nil, {}
local function zapBeams()
    local list = {}
    for _, pc in ipairs(players()) do
        local eq = subObj(getPawn(pc), "m_pEquipmentManagerComponent")
        pcall(function()
            for _, w in ipairs(OK.arrayToList(eq.m_aWeaponList)) do
                if valid(w) and OK.nameOf(w):find("Zap%-O%-Matic") then
                    local b = w.m_pBeam
                    if valid(b) then list[#list + 1] = b end
                end
            end
        end)
    end
    return list
end
local function applyChain()
    for _, b in ipairs(zapBeams()) do
        local k = OK.keyOf(b)
        if not chainBase[k] then
            chainBase[k] = {}
            pcall(function() chainBase[k].n = b.m_iIridiumSpreaderNumberOfJumps end)
            pcall(function() chainBase[k].n2 = b.m_iIRIDIUM_NumberPossibleJumps end)
            pcall(function() chainBase[k].r = b.m_fIRIDIUM_InitialJumpDistance end)
        end
        local base = chainBase[k]
        if chainWanted then
            pcall(function() b.m_iIridiumSpreaderNumberOfJumps = chainWanted end)
            pcall(function() b.m_iIRIDIUM_NumberPossibleJumps = chainWanted end)
            pcall(function() b.m_fIRIDIUM_InitialJumpDistance = math.max(base.r or 500, 900) end)
        else
            if base.n then pcall(function() b.m_iIridiumSpreaderNumberOfJumps = base.n end) end
            if base.n2 then pcall(function() b.m_iIRIDIUM_NumberPossibleJumps = base.n2 end) end
            if base.r then pcall(function() b.m_fIRIDIUM_InitialJumpDistance = base.r end) end
        end
    end
end
add({ key = "x_chain", page = 3, label = "Zap-O-Matic chain length (all players)", options = { "Game default", "5 jumps", "10 jumps", "20 jumps (chaos)" },
    get = function() return state.trChain or "Game default" end,
    set = function(v) state.trChain = v; chainWanted = CHAINS[v]; applyChain(); state.p2ZapCfgReset = true; log("Trainer: zap chain %s", v) end,
    reset = function() if chainWanted then chainWanted = nil; applyChain() end; state.trChain = nil; chainBase = {} end })
OK.addTickJob("x_chainKeep", 2.0, function() if chainWanted then applyChain() end end)
OK.onWorldChange(function() chainWanted, chainBase = nil, {}; state.trChain = nil end)

------------------------------------------------------------------------------------------
-- TEST PK: things stay weightless after you let go
------------------------------------------------------------------------------------------
local pkFloat, floatList = false, {}
local function heldBy(pc)
    local t = nil
    pcall(function()
        local mental = subObj(getPawn(pc), "m_pMentalAbilityComponent")
        for _, ab in ipairs(state.p2Abilities(mental)) do
            if valid(ab) and OK.nameOf(ab):find("kinesis") then
                local a = ab.m_pActiveTarget
                if valid(a) then t = a end
            end
        end
    end)
    return t
end
local function setGravity(actor, on)
    pcall(function()
        local root = actor:K2_GetRootComponent()
        root:SetEnableGravity(on)
    end)
    pcall(function() actor.Mesh:SetEnableGravity(on) end)
    pcall(function() actor.CharacterMovement.GravityScale = on and 1.0 or 0.0 end)
end
-- TEST: knock players down 10 s after it's picked, to test reviving and the game over screen
-- (god mode is switched off for it). Their shield is emptied, which the mod's downed system
-- turns into "down"; anyone it didn't down has their health emptied too.
do
    local KILL = { pick = "Off" }
    local function killPlayer(slot)
        local pc = (slot == 1) and OK.player1Controller() or (slot == 2 and state.p2) or (state.extraPlayers and state.extraPlayers[slot])
        local pawn = nil
        if valid(pc) then pcall(function() pawn = pc.Pawn end) end
        if not valid(pawn) then return false end
        pcall(function() OK.setRatio(OK.stat(pawn, "m_pShieldStat"), 0.0) end)
        OK.later(0.6, "testKill" .. slot, function()
            if state.dsIsDown and state.dsIsDown(slot) then return end
            if valid(pawn) then pcall(function() OK.setRatio(OK.stat(pawn, "m_pHealthStat"), 0.0) end) end
        end)
        return true
    end
    add({ key = "x_testkill", page = 3, label = "TEST  Knock players down 10 s from now (revives, game over)", options = { "Off", "All players", "Player 1", "Player 2", "Player 3", "Player 4" },
        get = function() return KILL.pick end,
        set = function(v)
            KILL.pick = v
            if v == "Off" then return end
            if state.trGod and state.trGod ~= "Off" then log("Trainer: test knock-down switches god mode off (was %s)", tostring(state.trGod)); state.trGod = "Off" end
            if state.toast then pcall(state.toast, "TEST: " .. v .. " go down in 10 s", 3) end
            log("Trainer: test knock-down of %s in 10 s", v)
            OK.later(10, "testKillAll", function()
                local n = 0
                for slot = 1, 4 do
                    if v == "All players" or v == ("Player " .. slot) then if killPlayer(slot) then n = n + 1 end end
                end
                log("Trainer: test knock-down: %d player(s) knocked down", n)
                KILL.pick = "Off"
            end)
        end })
end
add({ key = "x_pkfloat", page = 3, label = "TEST  PK: thrown things float, weightless, for 10 s", options = { "Off", "On" },
    get = function() return state.trPkFloat or "Off" end,
    set = function(v) state.trPkFloat = v; pkFloat = v == "On"; log("Trainer: PK float %s", v) end,
    reset = function()
        pkFloat = false; state.trPkFloat = nil
        for k, e in pairs(floatList) do if valid(e.a) then setGravity(e.a, true) end; floatList[k] = nil end
    end })
OK.addTickJob("x_pkFloat", 0.1, function()
    local now = os.clock()
    if pkFloat then
        for _, pc in ipairs(players()) do
            local a = heldBy(pc)
            if a then
                local k = OK.keyOf(a)
                if not floatList[k] then setGravity(a, false) end
                floatList[k] = { a = a, untilT = now + 10.0 }
            end
        end
    end
    for k, e in pairs(floatList) do
        if now >= e.untilT or not valid(e.a) then
            if valid(e.a) then setGravity(e.a, true) end
            floatList[k] = nil
        end
    end
end)
OK.onWorldChange(function() pkFloat, floatList = false, {}; state.trPkFloat = nil end)

------------------------------------------------------------------------------------------
-- TEST Leash: keep the players together
------------------------------------------------------------------------------------------
local LEASH = { ["Off"] = nil, ["50 m"] = 5000, ["100 m"] = 10000, ["25 m"] = 2500 }
local leash = nil
add({ key = "x_leash", page = 3, label = "TEST  Leash: the others are pulled back to Player 1 past this distance", options = { "Off", "25 m", "50 m", "100 m" },
    p2only = true,
    get = function() return state.trLeash or "Off" end,
    set = function(v) state.trLeash = v; leash = LEASH[v]; log("Trainer: leash %s", v) end,
    reset = function() leash = nil; state.trLeash = nil end })
OK.addTickJob("x_leash", 0.5, function()
    if not (leash and valid(state.p2)) then return end
    local p1 = getPawn(OK.player1Controller())
    if not valid(p1) then return end
    local ok1, a = pcall(function() return p1:K2_GetActorLocation() end)
    if not ok1 then return end
    for i, pc in ipairs(players()) do   -- (Players 2, 3 and 4)
        local pw = i > 1 and getPawn(pc)
        if valid(pw) then
            local ok2, b = pcall(function() return pw:K2_GetActorLocation() end)
            if ok2 and b then
                local dx, dy, dz = b.X - a.X, b.Y - a.Y, b.Z - a.Z
                local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                if d > leash then
                    -- yank them towards Player 1 (a strong pull rather than a teleport)
                    local f = 2200 / d
                    pcall(function() pw:LaunchCharacter({ X = -dx * f, Y = -dy * f, Z = 600 }, true, true) end)
                end
            end
        end
    end
end)
OK.onWorldChange(function() leash = nil; state.trLeash = nil end)

log("Extra trainer options loaded (marked TEST)")

------------------------------------------------------------------------------------------
-- Player 2's skin, picked from a list (best done on the mothership, like the game's own)
------------------------------------------------------------------------------------------
local SKINS = {
    { "Default", "Skin.Crypto.Default" }, { "Damaged", "Skin.Crypto.Damaged" }, { "Retro Pulp", "Skin.Crypto.Pulp" },
    { "Clown", "Skin.Crypto.Clown" }, { "Clown (dark)", "Skin.Crypto.ClownDark" }, { "OG137", "Skin.Crypto.OG137" },
    { "Elvis", "Skin.Crypto.Elvis" }, { "Cowboy", "Skin.Crypto.Cowboy" }, { "Darksiders", "Skin.Crypto.Darksiders" },
    { "Xenowolf", "Skin.Crypto.Xenowolf" }, { "Krampus", "Skin.Crypto.Krampus" }, { "Frozen", "Skin.Crypto.Frozen" },
    { "24 Karat", "Skin.Crypto.24kt" }, { "Camouflage 1", "Skin.Crypto.Camouflage1" }, { "Camouflage 2", "Skin.Crypto.Camouflage2" },
}
local skinNames = { "(keep current)" }
for _, e in ipairs(SKINS) do skinNames[#skinNames + 1] = e[1] end
add({ key = "x_p2skin", page = 3, p2only = true, show = function() return false end,   -- (row taken out: Delete still changes Player 2's skin)
    label = "Player 2 skin (safest on the mothership)", options = skinNames,
    get = function() return skinNames[1] end,
    set = function(v)
        for _, e in ipairs(SKINS) do
            if e[1] == v and state.setP2Skin then state.setP2Skin(e[2]) end
        end
    end })

------------------------------------------------------------------------------------------
-- Shield bar placement, concentration meter colours, PK blue mode
------------------------------------------------------------------------------------------
-- two players: each player's own bar by the split line (the default), unless picked otherwise
state.barPlace = state.barPlace or "By the split line"
add({ key = "x_bars", page = 3, label = "Split-screen shield bars", options = { "By the split line", "Outer edges", "Game's spot, each player's own (game look)", "Game's own only" },
    get = function() return state.barPlace or "By the split line" end,
    set = function(v) state.barPlace = v end })
add({ key = "x_meter", page = 3, label = "Concentration meter colours", options = { "Cyan & white", "Classic yellow" },
    get = function() return state.meterStyle or "Cyan & white" end,
    set = function(v) state.meterStyle = v end })
add({ key = "x_pkblue", page = 3, label = "Shrink / grow ray (blue PK: L3 / R3 shrink and grow instead of in / out)", options = { "Off", "On" },
    get = function() return (state.pkConfig and state.pkConfig.BlueResize) and "On" or "Off" end,
    set = function(v) if state.pkConfig then state.pkConfig.BlueResize = (v == "On" or v == "Shrink / grow") end end })

------------------------------------------------------------------------------------------
-- TEST Raining people: people drop out of the sky around the players
------------------------------------------------------------------------------------------
local rain = { mode = "Off", list = {}, at = 0 }
local RAIN = { ["Off"] = 0, ["Light"] = 1.2, ["Heavy"] = 0.35 }
OK.onWorldChange(function() rain.list = {} end)
add({ key = "x_rain", page = 4, label = "Raining people", options = { "Off", "Light", "Heavy" },
    get = function() return rain.mode end,
    set = function(v) rain.mode = v; log("Trainer: raining people %s", v) end,
    reset = function() rain.mode = "Off" end })
OK.addTickJob("x_rain", 0.1, function()
    local every = RAIN[rain.mode] or 0
    if every <= 0 or not state.spawnNpcAt or os.clock() < rain.at then return end
    rain.at = os.clock() + every
    -- only ordinary people (civilians, police, soldiers, agents), not planes, bosses or robots
    local types = {}
    for _, t in ipairs(state.npcTypes and state.npcTypes() or {}) do
        local l = t:lower()
        local person = l:find("civilian") or l:find("police") or l:find("soldier") or l:find("military")
            or l:find("agent") or l:find("majestic") or l:find("scientist") or l:find("farmer")
        local odd = l:find("plane") or l:find("pilot") or l:find("boss") or l:find("armquist") or l:find("robot")
            or l:find("mutant") or l:find("vehicle") or l:find("tank") or l:find("heli") or l:find("drone")
        if person and not odd then types[#types + 1] = t end
    end
    if #types == 0 then return end
    local list = players()
    local pc = list[math.random(#list)]
    local pw = getPawn(pc)
    if not valid(pw) then return end
    local okL, l = pcall(function() return pw:K2_GetActorLocation() end)
    if not okL then return end
    local a = math.random() * 2 * math.pi
    local r = 300 + math.random() * 1500
    local pos = { X = l.X + math.cos(a) * r, Y = l.Y + math.sin(a) * r, Z = l.Z + 1800 + math.random() * 800 }
    local npc = state.spawnNpcAt(types[math.random(#types)], pos, math.random() * 360)
    if npc then
        rain.list[#rain.list + 1] = npc
        -- keep it to a sensible number: the oldest go
        while #rain.list > 40 do
            local old = table.remove(rain.list, 1)
            if valid(old) then pcall(function() old:K2_DestroyActor() end) end
        end
    end
end)

------------------------------------------------------------------------------------------
-- TEST No-clip: fly through anything. A goes up, B goes down, the stick flies.
------------------------------------------------------------------------------------------
local noclip = { mode = "Off", on = {} }
local function setNoclip(pc, on)
    local pw = getPawn(pc)
    if not valid(pw) then return end
    local cm = subObj(pw, "CharacterMovement")
    pcall(function() pw:SetActorEnableCollision(not on) end)
    if cm then pcall(function() cm:SetMovementMode(on and 5 or 1, 0) end) end   -- 5 = flying, 1 = walking
    noclip.on[OK.keyOf(pw)] = on or nil
end
add({ key = "x_noclip", page = 3, label = "No-clip (A up, B down)", options = { "Off", "Player 1", "Player 2", "Player 3", "Player 4", "Both", "All players" },
    get = function() return noclip.mode end,
    set = function(v)
        noclip.mode = v
        -- (Players 3 and 4 too)
        local list = state.allPCs and state.allPCs() or { OK.player1Controller(), state.p2 }
        for i, pc in ipairs(list) do
            if valid(pc) then setNoclip(pc, v == "All players" or (v == "Both" and i <= 2) or v == ("Player " .. i)) end
        end
        log("Trainer: no-clip %s", v)
    end,
    reset = function()
        for _, pc in ipairs(players()) do setNoclip(pc, false) end
        noclip.mode = "Off"
    end })
OK.addTickJob("x_noclip", 0.0, function()
    if noclip.mode == "Off" then return end
    for i, pc in ipairs(state.allPCs and state.allPCs() or { OK.player1Controller(), state.p2 }) do
        if valid(pc) and (noclip.mode == "All players" or (noclip.mode == "Both" and i <= 2) or noclip.mode == ("Player " .. i)) then
            local pw = getPawn(pc)
            local cm = subObj(pw, "CharacterMovement")
            if cm then
                local okM, mode = pcall(function() return cm.MovementMode end)
                if okM and mode ~= 5 then setNoclip(pc, true) end
                local up = OK.kbDown(pc, "Gamepad_FaceButton_Bottom") and 900 or (OK.kbDown(pc, "Gamepad_FaceButton_Right") and -900 or 0)
                pcall(function()
                    local v = cm.Velocity
                    cm.Velocity = { X = v.X, Y = v.Y, Z = up }
                end)
            end
        end
    end
end)

------------------------------------------------------------------------------------------
-- Boost / skate speed: the jetpack's own numbers (UBFGDataAsset_JetpackParams, from the header
-- dump: skate start / top speed and acceleration, cruise and glide), scaled; Normal puts the
-- game's values back. (Pushing the velocity didn't speed up the skate, and the walk got faster.)
------------------------------------------------------------------------------------------
local SKATE_X = { ["Normal"] = 1, ["x1.5"] = 1.5, ["x2"] = 2, ["x3"] = 3, ["x5"] = 5 }
local SKATE_FIELDS = { "m_fSkateForwardAcceleration", "m_fSkateStartForwardSpeed", "m_fSkateMaxForwardSpeed",
    "m_fCruiseForwardAcceleration", "m_fCruiseMaxForwardSpeed", "m_fGlideForwardAcceleration", "m_fGlideMaxForwardSpeed",
    "m_fTakeOffMaxForwardSpeed", "m_fHoverMaxForwardSpeed" }
local skateFast = { pick = "Normal", base = {} }
local function applySkateSpeed()
    local mult = SKATE_X[skateFast.pick] or 1
    local n = 0
    pcall(function()
        for _, a in ipairs(FindAllOf("BFGDataAsset_JetpackParams") or {}) do
            if valid(a) then
                local k = OK.keyOf(a)
                local b = skateFast.base[k]
                if not b then
                    b = {}
                    for _, f in ipairs(SKATE_FIELDS) do local ok, v = pcall(function() return a[f] end); if ok and type(v) == "number" then b[f] = v end end
                    skateFast.base[k] = b
                end
                for f, v in pairs(b) do pcall(function() a[f] = v * mult end) end
                n = n + 1
            end
        end
    end)
    -- the dodge (dash) too: each of its phases' top speed and acceleration
    local nd = 0
    pcall(function()
        for _, a in ipairs(FindAllOf("BFGDataAsset_DashParams") or {}) do
            if valid(a) then
                local k = "dash" .. tostring(OK.keyOf(a))
                local b = skateFast.base[k]
                if not b then
                    b = {}
                    pcall(function()
                        local arr = a.m_aDashPhases
                        for ix = 1, arr:GetArrayNum() do
                            local ph = arr[ix]
                            b[ix] = { s = ph.m_fMaxSpeed, a = ph.m_fMaxAcceleration }
                        end
                    end)
                    skateFast.base[k] = b
                end
                pcall(function()
                    local arr = a.m_aDashPhases
                    for ix, v in pairs(b) do
                        local ph = arr[ix]
                        if type(v.s) == "number" then ph.m_fMaxSpeed = v.s * mult end
                        if type(v.a) == "number" then ph.m_fMaxAcceleration = v.a * mult end
                    end
                end)
                nd = nd + 1
            end
        end
    end)
    log("Trainer: boost / skate / dodge speed %s (%d jetpack, %d dodge setting(s))", skateFast.pick, n, nd)
end
add({ key = "x_skatespeed", page = 3, label = "Boost / skate / jetpack / dodge speed", options = { "Normal", "x1.5", "x2", "x3", "x5" },
    get = function() return skateFast.pick end,
    set = function(v) skateFast.pick = v; applySkateSpeed() end,
    -- (on a map change only if it was ever sped up: the leave-map moment is no time to
    -- go through the game's data for nothing)
    reset = function()
        local was = skateFast.pick
        skateFast.pick = "Normal"
        if was and was ~= "Normal" then applySkateSpeed() end
    end })
-- (a new map can bring the settings back in fresh)
OK.onWorldChange(function() if skateFast.pick ~= "Normal" then OK.later(5, "skateSpeedAgain", applySkateSpeed) end end)

------------------------------------------------------------------------------------------
-- TEST Skate in the air: while Crypto skates, he keeps his height instead of dropping.
-- No collision change (it's not no-clip), no buttons: let go of skate and he falls as usual.
------------------------------------------------------------------------------------------
local skateAir = { mode = "Off", held = {} }
add({ key = "x_skateair", page = 3, label = "Skate in the air (no drop while skating)", options = { "Off", "On" },
    get = function() return skateAir.mode end,
    set = function(v) skateAir.mode = v; log("Trainer: skate in the air %s", v) end,
    reset = function()
        skateAir.mode = "Off"
        for k, e in pairs(skateAir.held) do if valid(e.cm) then pcall(function() e.cm.GravityScale = e.g end) end end
        skateAir.held = {}
    end })
OK.addTickJob("x_skateair", 0.0, function()
    if skateAir.mode == "Off" and next(skateAir.held) == nil then return end
    for _, pc in ipairs(players()) do
        local pw = getPawn(pc)
        local cm = subObj(pw, "CharacterMovement")
        local jp = subObj(pw, "m_pJetpackPilotComponent")
        if cm and jp then
            local k = OK.keyOf(cm)
            local okS, skating = pcall(function() return jp:GetSkateActive() end)
            local on = skateAir.mode == "On" and okS and skating
            local e = skateAir.held[k]
            if on then
                if not e then
                    local okG, g = pcall(function() return cm.GravityScale end)
                    e = { cm = cm, g = okG and g or 1.0 }
                    skateAir.held[k] = e
                end
                pcall(function() cm.GravityScale = 0.0 end)
                pcall(function() local v = cm.Velocity; if v.Z < 0 then cm.Velocity = { X = v.X, Y = v.Y, Z = 0 } end end)
            elseif e then
                pcall(function() cm.GravityScale = e.g end)
                skateAir.held[k] = nil
            end
        end
    end
end)

------------------------------------------------------------------------------------------
-- TEST Endless concentration (the mind-power meter never runs out)
------------------------------------------------------------------------------------------
add({ key = "x_conc", page = 3, label = "Endless concentration (mind powers)", options = { "Off", "On" },
    get = function() return state.endlessConc and "On" or "Off" end,
    set = function(v) state.endlessConc = v == "On"; log("Trainer: endless concentration %s", v) end,
    reset = function() state.endlessConc = false end })
-- PK throw strength: a throw (not a drop) sent further; the other Crypto further still
-- how far the aimed powers reach (Swap, Ball Lightning, Cryo, Pyro... anything picked by aim)
add({ key = "x_powerreach", page = 10, label = "Powers' reach (anything you aim a power at)", options = { "x1 (as before)", "x1.5", "x2 (default)", "x3", "x4" },
    get = function() local m = CFG.POWER_RANGE_MULT or 2.0; for _, o in ipairs({ "x1 (as before)", "x1.5", "x2 (default)", "x3", "x4" }) do if tonumber(o:match("x([%d%.]+)")) == m then return o end end return "x2 (default)" end,
    set = function(v) CFG.POWER_RANGE_MULT = tonumber(v:match("x([%d%.]+)")) or 2.0; log("Trainer: powers' reach %s", v) end })
-- Co-op: when a player goes down (the downed / revive system)
add({ key = "x_downat", page = 12, label = "Co-op: a player goes down when...", options = { "Shield gone (as before)", "Health at 25%", "Health at 15%", "Health at 8%" },
    get = function() return state.downAtLabel or "Shield gone (as before)" end,
    set = function(v)
        state.downAtLabel = v
        state.downAtHealth = ({ ["Health at 25%"] = 0.25, ["Health at 15%"] = 0.15, ["Health at 8%"] = 0.08 })[v]
        log("Trainer: co-op down at %s", v)
    end })
-- Co-op: how far a PK throw sends the other Crypto (on top of the PK throw strength)
add({ key = "x_pkcoopthrow", page = 12, label = "Co-op: PK throwing the other player - distance", options = { "x1 (same as anything)", "x1.5", "x2.2 (default)", "x3", "x5", "x8 (into orbit)" },
    get = function() return state.pkCoopThrow or "x2.2 (default)" end,
    set = function(v) state.pkCoopThrow = v; log("Trainer: co-op PK throw of a player %s", v) end })
add({ key = "x_pkthrow", page = 10, label = "PK throw strength", options = { "Normal", "Strong (x1.6)", "Huge (x2.5)", "Cannon (x4)" },
    get = function() return state.pkThrow or "Strong (x1.6)" end,
    set = function(v) state.pkThrow = v; log("Trainer: PK throw strength %s", v) end })
-- (and the Holobob disguise never runs out with it: its own drain set to nothing while it's
-- on, put back after; the separate "Holobob never runs out" row was taken out)
;(function()
    local HOLO = { "m_fConcentrationDrainPerSecond", "m_fConcentrationDrainPerSecond_Disrupted", "m_fConcentrationDrainPerSecond_SuppressionAura" }
    local saved = {}
    OK.onWorldChange(function() saved = {} end)
    OK.addTickJob("x_concHolobob", 2.0, function()
        if not state.endlessConc and next(saved) == nil then return end
        for _, a in ipairs(FindAllOf("BP_MentalAbility_Holobob_C") or {}) do
            if valid(a) then
                local k = OK.keyOf(a)
                if state.endlessConc then
                    if not saved[k] then saved[k] = { a = a }; for _, pn in ipairs(HOLO) do pcall(function() saved[k][pn] = a[pn] end) end end
                    for _, pn in ipairs(HOLO) do pcall(function() a[pn] = 0.0 end) end
                end
            end
        end
        if not state.endlessConc then
            for _, e in pairs(saved) do
                if valid(e.a) then for _, pn in ipairs(HOLO) do if type(e[pn]) == "number" then pcall(function() e.a[pn] = e[pn] end) end end end
            end
            saved = {}
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- TEST Fragile people: everyone near you goes down from one hit (one-hit kills)
------------------------------------------------------------------------------------------
local fragile = { mode = "Off", touched = {} }
add({ key = "x_fragile", page = 4, label = "One-hit kills (people near you are fragile)", options = { "Off", "On" },
    get = function() return fragile.mode end,
    set = function(v) fragile.mode = v; log("Trainer: one-hit kills %s", v) end,
    reset = function() fragile.mode = "Off"; fragile.touched = {} end })
OK.addTickJob("x_fragile", 1.0, function()
    if fragile.mode ~= "On" then return end
    for _, n in ipairs(npcs(6000)) do
        local st = OK.stat(n, "m_pHealthStat")
        local r = OK.healthRatio(n)
        if st and type(r) == "number" and r > 0.02 then pcall(function() OK.setRatio(st, 0.02) end) end
    end
end)
OK.onWorldChange(function() fragile.mode = "Off" end)

------------------------------------------------------------------------------------------
-- TEST Bullet time: people near you move in slow motion (you don't)
------------------------------------------------------------------------------------------
local SLOWS = { ["Off"] = 1.0, ["Half speed"] = 0.5, ["Slow"] = 0.25, ["Crawl"] = 0.1, ["Frozen (filming)"] = 0.0 }
local slow = { mode = "Off", touched = {} }
local function applySlow()
    local f = SLOWS[slow.mode] or 1.0
    state.aiTimeScale = f   -- (the mod's own enemies - planes, helicopter, dragon - go at this speed too)
    local seen = {}
    -- (frozen: everyone on the map, not only the people near Player 1)
    for _, n in ipairs(npcs(f == 0.0 and (CFG.FREEZE_RANGE or nil) or 8000)) do
        local k = OK.keyOf(n)
        seen[k] = true
        if f ~= 1.0 or slow.touched[k] then
            pcall(function() n.CustomTimeDilation = f end)
            slow.touched[k] = f ~= 1.0 and n or nil
        end
    end
    -- (frozen: the traffic stops too)
    if f == 0.0 or slow.carsTouched then
        for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
            if valid(v) then
                local k = OK.keyOf(v)
                if f == 0.0 or slow.touched[k] then
                    pcall(function() v.CustomTimeDilation = (f == 0.0) and 0.0 or 1.0 end)
                    slow.touched[k] = (f == 0.0) and v or nil
                end
            end
        end
        slow.carsTouched = f == 0.0 or nil
    end
end
-- NumPad * : freeze / unfreeze everyone but the players (for filming), no trainer needed
pcall(state.realBind or RegisterKeyBind, Key.MULTIPLY, function()
    OK.runGame("freezeKey", function()
        if slow.mode == "Frozen (filming)" then
            slow.mode = "Off"
            state.aiTimeScale = 1
            for _, n in pairs(slow.touched) do if valid(n) then pcall(function() n.CustomTimeDilation = 1.0 end) end end
            slow.touched = {}
        else slow.mode = "Frozen (filming)"; applySlow() end
        log("NumPad *: everyone %s", slow.mode == "Off" and "moving again" or "frozen")
    end)
end)
add({ key = "x_slow", page = 4, label = "Bullet time for people near you (NumPad * = frozen)", options = { "Off", "Half speed", "Slow", "Crawl", "Frozen (filming)" },
    get = function() return slow.mode end,
    set = function(v) slow.mode = v; applySlow(); log("Trainer: bullet time %s", v) end,
    reset = function()
        slow.mode = "Off"
        state.aiTimeScale = 1
        for _, n in pairs(slow.touched) do if valid(n) then pcall(function() n.CustomTimeDilation = 1.0 end) end end
        slow.touched = {}
    end })
OK.addTickJob("x_slowKeep", 1.0, function() if slow.mode ~= "Off" then applySlow() end end)
OK.onWorldChange(function() slow.mode, slow.touched = "Off", {}; state.aiTimeScale = 1 end)

------------------------------------------------------------------------------------------
-- TEST Bouncing traffic: cars near you hop into the air now and then
------------------------------------------------------------------------------------------
local bounce = { mode = "Off" }
add({ key = "x_bounce", page = 4, label = "Bouncing traffic", options = { "Off", "Hops", "Moon launch" },
    get = function() return bounce.mode end,
    set = function(v) bounce.mode = v; log("Trainer: bouncing traffic %s", v) end,
    reset = function() bounce.mode = "Off" end })
OK.addTickJob("x_bounce", 1.5, function()
    if bounce.mode == "Off" then return end
    local center = nil
    pcall(function() center = getPawn(OK.player1Controller()):K2_GetActorLocation() end)
    if not center then return end
    local up = bounce.mode == "Moon launch" and 2600 or 900
    for _, v in ipairs(FindAllOf("BFGBasicVehicle") or {}) do
        if valid(v) and math.random() < 0.35 then
            local okL, l = pcall(function() return v:K2_GetActorLocation() end)
            if okL and l then
                local dx, dy = l.X - center.X, l.Y - center.Y
                if dx * dx + dy * dy < 4000 * 4000 then
                    pcall(function()
                        local root = v:K2_GetRootComponent()
                        root:SetSimulatePhysics(true)
                        pcall(function() root:SetEnableGravity(true) end)
                        root:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = up }, true, FName("None"))
                    end)
                    -- traffic cars float once they're physics objects: pull them back down
                    local car = v
                    OK.later(up > 1000 and 1.6 or 0.7, "bounceDown", function()
                        if not valid(car) then return end
                        pcall(function()
                            local root = car:K2_GetRootComponent()
                            local g = math.max(1200, up)
                            root:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = -g }, false, FName("None"))
                        end)
                        -- landing on someone hurts: anyone under it when it comes down
                        for _, wait in ipairs({ 0.35, 0.7 }) do
                            OK.later(wait, "bounceLand", function()
                                if not valid(car) then return end
                                local okC, cl = pcall(function() return car:K2_GetActorLocation() end)
                                if not (okC and cl) then return end
                                local by = getPawn(OK.player1Controller())
                                for _, n in ipairs(npcs and npcs(4500) or {}) do
                                    local okN, nl = pcall(function() return n:K2_GetActorLocation() end)
                                    if okN and nl then
                                        local dx, dy, dz = nl.X - cl.X, nl.Y - cl.Y, nl.Z - cl.Z
                                        if dx * dx + dy * dy < 330 * 330 and math.abs(dz) < 260 then
                                            local hp = OK.healthRatio(n)
                                            if state.gameDamage then pcall(state.gameDamage, n, 99999, by) end
                                            if type(hp) == "number" then pcall(function() OK.setRatio(OK.stat(n, "m_pHealthStat"), 0) end) end
                                        end
                                    end
                                end
                            end)
                        end
                    end)
                end
            end
        end
    end
end)

------------------------------------------------------------------------------------------
-- Aura: a coloured glow that follows a player, set for each player on their own
------------------------------------------------------------------------------------------
local AURAS = { ["Off"] = nil, ["Cyan"] = { R = 0.2, G = 0.9, B = 1.0 }, ["Green"] = { R = 0.3, G = 1.0, B = 0.2 },
                ["Purple"] = { R = 0.6, G = 0.2, B = 1.0 }, ["Red"] = { R = 1.0, G = 0.15, B = 0.1 },
                ["Gold"] = { R = 1.0, G = 0.75, B = 0.15 }, ["White"] = { R = 1.0, G = 1.0, B = 1.0 } }
local AURA_NAMES = { "Off", "Cyan", "Green", "Purple", "Red", "Gold", "White", "Purple embers" }
-- "Purple embers": the ion skeleton embers (effect 95 in the catalog) on the player, plus a purple glow
AURAS["Purple embers"] = { R = 0.6, G = 0.2, B = 1.0, fx = "/Game/VFX/PFX/Gameplay/Weapons/CharacterDesintegration/PFX_EmbersIonSkeleteonHorizontal.PFX_EmbersIonSkeleteonHorizontal" }
local aura = { mode = {}, lights = {} }     -- [slot] = colour name / light actor
local function auraPlayer(slot)
    if slot == 1 then return OK.player1Controller() end
    if slot == 2 then return state.p2 end
    return state.extraPlayers and state.extraPlayers[slot] or nil
end
local function clearAura(slot)
    local l = aura.lights[slot]
    if valid(l) then pcall(function() l:K2_DestroyActor() end) end
    aura.lights[slot] = nil
end
for slot = 1, 4 do
    add({ key = "x_aura" .. slot, page = 3, p2only = slot == 2,
        show = slot > 2 and function() return valid(auraPlayer(slot)) end or nil, label = "Aura: Player " .. slot .. " (glow around them)", options = AURA_NAMES,
        get = function() return aura.mode[slot] or "Off" end,
        set = function(v) aura.mode[slot] = v; clearAura(slot); log("Trainer: aura P%d %s", slot, v) end,
        reset = function() aura.mode[slot] = nil; clearAura(slot) end })
end
OK.addTickJob("x_aura", 1.0, function()
    for slot = 1, 4 do
        local c = AURAS[aura.mode[slot] or "Off"]
        local pw = c and getPawn(auraPlayer(slot))
        if not c or not valid(pw) then
            if aura.lights[slot] and not c then clearAura(slot) end
        else
            -- a new body (respawn, rejoin): the glow moves onto it
            local l = aura.lights[slot]
            local okP, parent = false, nil
            if valid(l) then okP, parent = pcall(function() return l:GetAttachParentActor() end) end
            if valid(l) and okP and parent and OK.keyOf(parent) ~= OK.keyOf(pw) then clearAura(slot); l = nil end
            if c.fx and state.playFx and os.clock() >= (aura["fxAt" .. slot] or 0) then
                aura["fxAt" .. slot] = os.clock() + (CFG.AURA_FX_EVERY or 1.0)
                pcall(state.playFx, c.fx, nil, CFG.AURA_FX_SCALE or 1.0, subObj(pw, "Mesh"))
            end
            if not valid(l) then
                pcall(function()
                    local a = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.PointLight"), pw:K2_GetActorLocation(), { Pitch = 0, Yaw = 0, Roll = 0 })
                    local lc = a.PointLightComponent or a.LightComponent
                    lc:SetMobility(2)
                    lc:SetLightColor({ R = c.R, G = c.G, B = c.B, A = 1 }, true)
                    lc:SetIntensity(4000)
                    pcall(function() lc:SetAttenuationRadius(300) end)
                    a:K2_AttachToActor(pw, FName("None"), 2, 1, 1, false)
                    aura.lights[slot] = a
                end)
            end
        end
    end
end)
OK.onWorldChange(function() aura.lights = {}; aura.mode = {} end)

------------------------------------------------------------------------------------------
-- TEST Hats (Crypto's own attachment meshes, found in FModel): every player wears it
------------------------------------------------------------------------------------------
local HATS = {
    ["Sombrero"] = "/Game/Meshes/Characters/Attachments/Crypto_sombrero.Crypto_sombrero",
    ["Antenna helmet"] = "/Game/Meshes/Characters/Attachments/Crypto_Antenna_Helmet.Crypto_Antenna_Helmet",
}
-- (the likely crash: the hat was loaded from disk in the middle of a map. They're loaded in
-- the main menu now, and only ever put on Crypto on foot once the map has settled)
if state.bankAdd then for _, pth in pairs(HATS) do state.bankAdd(pth) end end
local hatWanted, hatWorn = nil, {}   -- hatWorn[pawn key] = { actor, name }
local function takeHatsOff()
    for k, h in pairs(hatWorn) do if valid(h.a) then pcall(function() h.a:K2_DestroyActor() end) end hatWorn[k] = nil end
end
local function hatTick()
    if not hatWanted then return end
    if os.clock() < (state.mapQuietUntil or 0) + 3 then return end
    local path = HATS[hatWanted]
    local mesh = StaticFindObject(path)
    if not valid(mesh) then
        if not state.hatMissingLogged then state.hatMissingLogged = true; log("Hat: %s isn't loaded yet (it loads in the main menu: back to the menu once)", hatWanted) end
        return
    end
    for _, pc in ipairs(players()) do
        local pw = getPawn(pc)
        local body = subObj(pw, "Mesh")
        -- (Crypto on foot only: not the saucer, not a body being swapped)
        if body and valid(pw) and not OK.nameOf(pw):find("UFO") and OK.nameOf(pw):find("Character") then
            local k = OK.keyOf(pw)
            local h = hatWorn[k]
            if not (h and valid(h.a) and h.name == hatWanted) then
                if h and valid(h.a) then pcall(function() h.a:K2_DestroyActor() end) end
                pcall(function()
                    local a = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), pw:K2_GetActorLocation(), { Pitch = 0, Yaw = 0, Roll = 0 })
                    local smc = a.StaticMeshComponent
                    smc:SetMobility(2)
                    smc:SetStaticMesh(mesh)
                    smc:SetCollisionEnabled(0)
                    a:SetActorEnableCollision(false)
                    -- the hats are modelled where they sit on Crypto, so they go on at the body's origin
                    a:K2_AttachToComponent(body, FName(CFG.HAT_SOCKET or "None"), 0, 0, 0, false)
                    a:K2_SetActorRelativeLocation({ X = 0, Y = 0, Z = CFG.HAT_RAISE or 0 }, false, {}, true)
                    a:K2_SetActorRelativeRotation({ Pitch = 0, Yaw = CFG.HAT_YAW or 0, Roll = 0 }, false, {}, true)
                    hatWorn[k] = { a = a, name = hatWanted }
                end)
            end
        end
    end
end
OK.onWorldChange(function() hatWorn = {} end)
-- (hats crashed the game in testing: the row is only there with CFG.HATS_TEST = true)
if CFG.HATS ~= false then add({ key = "x_hat", page = 13, label = "Hat (every player)", options = { "None", "Sombrero", "Antenna helmet" },
    get = function() return hatWanted or "None" end,
    set = function(v) takeHatsOff(); hatWanted = HATS[v] and v or nil; log("Trainer: hat %s", v) end,
    reset = function() takeHatsOff(); hatWanted = nil end }) end
OK.addTickJob("x_hats", 1.0, hatTick)

------------------------------------------------------------------------------------------
-- Mod features (Welcome page): every part of the mod that works outside the menus can be
-- switched off here, for a near-vanilla game. CO-OP marks the ones split screen needs.
-- These stay as set across maps (save with X to keep them between sessions).
------------------------------------------------------------------------------------------
local function feature(key, label, flags, coop, note)
    local function isOn()
        for _, f in ipairs(flags) do if CFG[f] == false then return false end end
        return true
    end
    add({ key = key, page = 1, label = label .. (coop and "   [CO-OP]" or "") .. (note and ("   (" .. note .. ")") or ""),
        options = { "On", "Off" },
        get = function() return isOn() and "On" or "Off" end,
        set = function(v)
            local on = v ~= "Off"
            for _, f in ipairs(flags) do CFG[f] = on end
            log("Mod features: %s %s%s", label, on and "on" or "off", (coop and not on and valid(state.p2)) and " (WARNING: split screen needs this)" or "")
        end })
end
-- Near-vanilla: every switch below off at once (the trainer itself stays)
local ALL_FEATURE_KEYS = {}
local function featureRow(e) ALL_FEATURE_KEYS[#ALL_FEATURE_KEYS + 1] = e; add(e) end
local realFeature = feature
feature = function(key, label, flags, coop, note)
    realFeature(key, label, flags, coop, note)
    ALL_FEATURE_KEYS[#ALL_FEATURE_KEYS + 1] = state.trainerExtras[#state.trainerExtras]
end
add({ key = "f_vanilla", page = 1, label = "Near-vanilla game (all of the mod's features below off; trainer stays)",
    options = { "Off", "On" },
    get = function()
        for _, e in ipairs(ALL_FEATURE_KEYS) do local okG, v = pcall(e.get); if okG and v ~= "Off" then return "Off" end end
        return "On"
    end,
    set = function(v)
        local off = v == "On"
        for _, e in ipairs(ALL_FEATURE_KEYS) do pcall(e.set, off and "Off" or "On") end
        log("Mod features: near-vanilla %s%s", off and "on (everything off)" or "off (everything back on)",
            (off and valid(state.p2)) and " (WARNING: Player 2 is in: split screen needs the co-op features)" or "")
    end })
-- single player
feature("f_wheel", "Mind & weapons wheel on LB (off: the game's own wheel)", { "MIND_WHEEL" }, true)
feature("f_saucerwheel", "Saucer weapon wheel on LB (each player their own; off: the game's)", { "SAUCER_WHEEL" }, true)
feature("f_powers", "Mind powers on LT (the mod's new powers)", { "MIND_POWERS" })
feature("f_panel", "Power panel and concentration meter", { "WHEEL_PANEL" })
featureRow({ key = "f_pk", page = 1, label = "PK overhaul (hold / push / pull, sizes, throws)", options = { "On", "Off" },
    get = function() return (state.pkIsEnabled and not state.pkIsEnabled()) and "Off" or "On" end,
    set = function(v) if state.pkSetEnabled then state.pkSetEnabled(v ~= "Off") end; log("Mod features: PK overhaul %s", v) end })
feature("f_map", "Map on a held Select / Back button", { "MAP_ON_SELECT" })
feature("f_bosswarm", "Boss warm-up in the main menu (lets the trainer spawn bosses)", { "WARM_SPAWN" })
-- (left out of near-vanilla: bug marks and snapshots are how a vanilla run is reported)
realFeature("f_recorder", "Test recorder (Guide button writes the last 12 s to the log)", { "TEST_RECORDER" }, false, "stays on in near-vanilla")
-- co-op: everything that only runs while Player 2 is in. The fixes split screen can't work
-- without (each player's HUD, radar, aim and markers) only ever run in split screen, so a
-- one-player game is untouched by them; these are the extras on top.
feature("f_join", "Player 2 can join (Start on pad 2)", { "PAD_SPAWN_ON_START" })
feature("f_coop", "Co-op extras (revive, shared pickups, tags, own shield bars, P2 zap chain and more)",
    { "DOWNED_SYSTEM", "P2_PICKUPS", "PARTNER_MARKERS", "TAG_SKIN_ICON", "PLAYER_BARS", "OWN_DAMAGE_VIGNETTE", "SPLIT_LOD_PROFILE",
      "P2_ZAP_CHAIN", "P2_ZAP_BRACKET", "P2_ZAP_ARCS", "P2_TARGET_HEALTH", "P2_SKIN_COMBO", "PK_CROWD_PER_PLAYER" }, true)

------------------------------------------------------------------------------------------
-- SKINS for Players 2-4 by name (the keyboard keys and pad combos still step through them),
-- and the MENU LOOK page: the trainer's own colours
------------------------------------------------------------------------------------------
;(function()
    local NOW = "(as now)"
    add({ key = "x_skinshuffle", page = 13, label = "Shuffle everyone's look (also Ctrl+Shift+L)", options = { "-", "Shuffle now", "Skins + own colour style (7 / F9)", "Skins + everyone's colours the same (8)" },
        get = function() return "-" end,
        set = function(v)
            if v == "Shuffle now" and state.shuffleLooks then state.shuffleLooks()
            elseif v:find("own colour", 1, true) and state.shuffleLooksMode then state.shuffleLooksMode("full")
            elseif v:find("the same", 1, true) and state.shuffleLooksMode then state.shuffleLooksMode("same") end
        end })
    for slot = 1, 4 do
        add({ key = "x_skinpick" .. slot, page = 13, label = "Player " .. slot .. " skin" .. (slot == 1 and " (look only: not saved, the mothership pick stays)" or ""),
            options = function()
                local o = { NOW }
                for _, n in ipairs(state.skinList and state.skinList() or {}) do o[#o + 1] = n end
                return o
            end,
            show = function() return slot == 1 or (slot == 2 and valid(state.p2)) or (slot >= 3 and state.extraPlayers and valid(state.extraPlayers[slot])) end,
            get = function() return (state.skinOf and state.skinOf(slot)) or NOW end,
            set = function(v) if v ~= NOW and state.setSkinFor then state.setSkinFor(slot, v) end end })
    end

    local function C(r, g, b, a) return { R = r, G = g, B = b, A = a or 1 } end
    local ACCENTS = {
        ["Cyan (standard)"] = { C(0.36, 0.92, 1), C(0.25, 0.6, 0.68) },
        ["Green"]  = { C(0.4, 1, 0.45), C(0.25, 0.62, 0.3) },
        ["Purple"] = { C(0.78, 0.5, 1), C(0.5, 0.32, 0.68) },
        ["Red"]    = { C(1, 0.4, 0.38), C(0.68, 0.26, 0.25) },
        ["Orange"] = { C(1, 0.65, 0.25), C(0.68, 0.43, 0.17) },
        ["Pink"]   = { C(1, 0.5, 0.82), C(0.68, 0.33, 0.55) },
        ["White"]  = { C(0.92, 0.94, 0.96), C(0.6, 0.62, 0.65) },
    }
    local HIGHS = {
        ["Yellow (standard)"] = { C(1, 0.8, 0.2), C(1, 0.9, 0.55) },
        ["Green"] = { C(0.45, 1, 0.4), C(0.7, 1, 0.65) },
        ["Cyan"]  = { C(0.36, 0.92, 1), C(0.65, 0.96, 1) },
        ["Red"]   = { C(1, 0.35, 0.3), C(1, 0.62, 0.58) },
        ["Pink"]  = { C(1, 0.45, 0.8), C(1, 0.7, 0.9) },
        ["White"] = { C(1, 1, 1), C(0.9, 0.9, 0.9) },
    }
    local BGS = {
        ["Deep teal (standard)"] = { 0.0, 0.075, 0.095 },
        ["Black"] = { 0.0, 0.0, 0.0 },
        ["Navy"] = { 0.02, 0.03, 0.12 },
        ["Deep purple"] = { 0.07, 0.02, 0.1 },
        ["Dark green"] = { 0.01, 0.07, 0.03 },
        ["Dark red"] = { 0.1, 0.01, 0.01 },
    }
    local OPS = { ["Solid"] = 0.98, ["Standard"] = 0.93, ["See-through"] = 0.8, ["Very see-through"] = 0.65, ["Transparent"] = 0.0 }
    local look = { accent = "Cyan (standard)", hi = "Yellow (standard)", bg = "Deep teal (standard)", op = "Standard" }
    local function apply()
        local a, h, b = ACCENTS[look.accent], HIGHS[look.hi], BGS[look.bg]
        state.trTheme = {
            accent = a[1], dim = a[2], hi = h[1], hiPale = h[2],
            bg = { R = b[1], G = b[2], B = b[3], A = OPS[look.op] or 0.93 },
        }
        log("Trainer: menu look %s / %s / %s / %s", look.accent, look.hi, look.bg, look.op)
        if state.trRefresh then state.trRefresh() end
    end
    local function keys(t, first)
        local o = { first }
        for k in pairs(t) do if k ~= first then o[#o + 1] = k end end
        table.sort(o, function(x, y) if x == first then return true elseif y == first then return false end return x < y end)
        return o
    end
    add({ key = "x_look_accent", page = 14, label = "Menu colour (edges, list, tabs)", options = keys(ACCENTS, "Cyan (standard)"),
        get = function() return look.accent end, set = function(v) look.accent = v; apply() end })
    add({ key = "x_look_hi", page = 14, label = "Highlight colour (title, page tab)", options = keys(HIGHS, "Yellow (standard)"),
        get = function() return look.hi end, set = function(v) look.hi = v; apply() end })
    add({ key = "x_look_bg", page = 14, label = "Background", options = keys(BGS, "Deep teal (standard)"),
        get = function() return look.bg end, set = function(v) look.bg = v; apply() end })
    for _, fp in pairs(state.MOD_FONTS or {}) do if fp and state.bankAdd then state.bankAdd(fp) end end
    -- (the logo-style font is the default for new players: "Game HUD font" picks the game's)
    if state.modFont == nil and CFG.DEFAULT_WORD_FONT ~= false then state.modFont = CFG.DEFAULT_WORD_FONT or "Dusk Demon (logo style)" end
    add({ key = "x_look_words", page = 14, label = "Words over people's heads (FROZEN, BURNING, IN! / OUT!, THROW)", options = { "Shown", "None" },
        get = function() return state.noWords and "None" or "Shown" end,
        set = function(v) state.noWords = (v == "None") or nil; log("Trainer: words over people's heads %s", v) end })
    add({ key = "x_look_font", page = 14, label = "Font for the words over people's heads (FROZEN, BURNING, PK) and name tags",
        options = { "Game HUD font", "Dusk Demon (logo style)", "Godzilla (logo style)", "Wensley (world words)", "License plate (world words)", "Exo", "Gruppo", "Alien lines",
            "EB Garamond", "IM Fell English", "Lato Black", "League Gothic" },
        get = function() return state.modFont or "Game HUD font" end,
        set = function(v)
            state.modFont = (v ~= "Game HUD font") and v or nil
            state.modFontMissLogged = nil
            state.worldFontLogged = nil
            state.deadTexLogged = nil
            log("Trainer: world words font %s (new words use it)", v)
        end })
    add({ key = "x_look_op", page = 14, label = "Background see-through", options = { "Standard", "Solid", "See-through", "Very see-through", "Transparent" },
        get = function() return look.op end, set = function(v) look.op = v; apply() end })
end)()

-- bodyguards: their routine loaded in the main menu; kept on the player's side
if state.bankAdd and state.guardRoutine then state.bankAdd(state.guardRoutine) end
if state.bankAdd then state.bankAdd("/Game/Blueprints/MentalAbilities/BP_MentalAbility_Hypnotize_Follow.BP_MentalAbility_Hypnotize_Follow_C") end
-- (on the player's side by default: kept on their own side they still turned on the players)
state.trGuardSide = state.trGuardSide or "Player's side (can't be hurt)"
add({ key = "x_guardside", page = 11, label = "Bodyguards are on (TEST)", options = { "Player's side (can't be hurt)", "Their own side (can be hurt)" },
    get = function() return state.trGuardSide end, set = function(v) state.trGuardSide = v end })
-- (twice a second: a bodyguard that has a player as its target loses it and goes back to
-- guarding: a spawned cop turned on Player 1)
OK.addTickJob("guardKeep", 0.5, function()
    local isP = {}
    for _, pc in ipairs({ OK.player1Controller(), state.p2, state.extraPlayers and state.extraPlayers[3], state.extraPlayers and state.extraPlayers[4] }) do
        local pw = valid(pc) and OK.getPawn(pc)
        if valid(pw) then isP[OK.keyOf(pw)] = true end
    end
    for k, g in pairs(state.guards or {}) do
        if not valid(g.a) or (state.deadChar and state.deadChar(g.a)) then
            -- (their hearts go with them: they stayed over dead bodies)
            if g.fx and valid(g.fx) then
                pcall(function() g.fx:DeactivateSystem() end)
                pcall(function() g.fx:Deactivate() end)
                pcall(function() g.fx:K2_DestroyComponent(g.fx) end)
            end
            if state.armedByMod then state.armedByMod[k] = nil end
            state.guards[k] = nil
        elseif state.isPuppet and state.isPuppet(g.a) then
            g.treeAt = os.clock() + 2   -- (being driven: their routine waits till they're let go)
        elseif valid(g.owner) then
            if state.trGuardSide == "Player's side (can't be hurt)" then
                pcall(function() if g.a.m_faction ~= g.owner.m_faction then g.a.m_faction = g.owner.m_faction end end)
            end
            pcall(function()
                local c = g.a:GetController()
                local bb = state.bbOf(c)
                local t = bb:GetValueAsObject(FName("AttackTarget"))
                if t and valid(t) and isP[OK.keyOf(t)] then
                    bb:ClearValue(FName("AttackTarget"))
                    pcall(function() g.a:SetCurrentTarget(nil) end)
                    pcall(function() c:K2_ClearFocus() end)
                    bb:SetValueAsObject(FName("DefendTarget"), g.owner)
                    if not g.calmed then g.calmed = true; log("Bodyguard: %s was after a player: called off", OK.shortName(g.a)) end
                end
            end)
            -- still "following" in the game's own eyes, and their follow routine back on every
            -- few seconds (their own AI took over again)
            pcall(function() if g.a.m_eHypnotizeState ~= 4 then g.a.m_eHypnotizeState = 4 end end)
            if os.clock() >= (g.treeAt or 0) then
                g.treeAt = os.clock() + (CFG.GUARD_ROUTINE_EVERY or 6)
                pcall(function()
                    local tree = StaticFindObject(state.guardRoutine)
                    local c = g.a:GetController()
                    local bb = state.bbOf(c)
                    local def = bb:GetValueAsObject(FName("DefendTarget"))
                    if not (def and valid(def)) and valid(tree) then
                        c:RunBehaviorTree(tree)
                        bb = state.bbOf(c)
                        bb:SetValueAsObject(FName("DefendTarget"), g.owner)
                        bb:SetValueAsObject(FName("SelfActor"), g.a)
                        bb:SetValueAsBool(FName("ShouldAttack"), true)
                        if not g.rerunLogged then g.rerunLogged = true; log("Bodyguard: %s's follow routine put back", OK.shortName(g.a)) end
                    end
                end)
            end
            -- the hearts over their heads, as people Crypto has following him wear
            if CFG.GUARD_HEARTS ~= false and state.playFx and not (g.fx and valid(g.fx)) and os.clock() >= (g.fxAt or 0) then
                g.fxAt = os.clock() + 5
                local mesh = subObj(g.a, "Mesh")
                local okF, fx = pcall(state.playFx, CFG.GUARD_HEARTS_FX or "loveHearts", nil, 1.0, mesh)
                if okF and fx then
                    g.fx = fx
                    -- (over the head: attached to the body it sat at their feet)
                    -- (bosses and mutants have no bone called "head": attached there, the hearts
                    -- sat at their feet. The head bone under the names they use, or above the body)
                    local sockName = nil
                    for _, nm in ipairs({ "head", "Head", "head_jnt", "Head_jnt", "c_head_01_01SHJnt", "head_01", "neck_01" }) do
                        local okE, ex = pcall(function() return mesh:DoesSocketExist(FName(nm)) end)
                        if okE and ex then sockName = nm break end
                    end
                    if sockName then
                        pcall(function() fx:K2_AttachToComponent(mesh, FName(sockName), 2, 2, 2, false) end)
                        pcall(function() fx:K2_SetRelativeLocation({ X = 0, Y = 0, Z = 25 }, false, {}, true) end)
                    else
                        local hgt = CFG.GUARD_HEARTS_HEIGHT or 190
                        pcall(function() local o, e, r = {}, {}, {}; StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetComponentBounds(mesh, o, e, r); if e.Z and e.Z > 10 then hgt = e.Z * 2 + 20 end end)
                        pcall(function() fx:K2_AttachToComponent(mesh, FName("None"), 2, 2, 2, false) end)
                        pcall(function() fx:K2_SetRelativeLocation({ X = 0, Y = 0, Z = hgt }, false, {}, true) end)
                    end
                end
                if not state.guardHeartsLogged then state.guardHeartsLogged = true; log("Bodyguard hearts: %s", (okF and fx) and "on" or "the effect wasn't there") end
            end
        end
    end
end)
OK.onWorldChange(function() state.guards = {} end)

------------------------------------------------------------------------------------------
-- PK extras (TEST): a held thing bobs and turns slowly; how hard a held thing hurts what
-- it's swept into
------------------------------------------------------------------------------------------
;(function()
    local bob = { mode = "Off", t = 0 }
    add({ key = "x_pkbob", page = 10, label = "PK: held things bob and turn slowly (TEST)", options = { "Off", "On", "Lots" },
        get = function() return bob.mode end, set = function(v) bob.mode = v end, reset = function() bob.mode = "Off" end })
    OK.addTickJob("x_pkBob", 0.0, function()
        if bob.mode == "Off" then return end
        bob.t = bob.t + 0.016
        local lots = bob.mode == "Lots"
        for _, a in pairs(state.pkHeld or {}) do
            if valid(a) then
                pcall(function()
                    local root = a:K2_GetRootComponent()
                    if root:IsSimulatingPhysics(FName("None")) then
                        root:SetPhysicsAngularVelocityInDegrees({ X = 0, Y = 0, Z = lots and 90 or 35 }, true, FName("None"))
                        root:SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = math.sin(bob.t * 3) * (lots and 60 or 25) }, true, FName("None"))
                    else
                        local r = a:K2_GetActorRotation()
                        a:K2_SetActorRotation({ Pitch = r.Pitch, Yaw = r.Yaw + (lots and 1.5 or 0.6), Roll = r.Roll }, false)
                        a:K2_AddActorWorldOffset({ X = 0, Y = 0, Z = math.sin(bob.t * 3) * (lots and 1.2 or 0.5) }, false, {}, true)
                    end
                end)
            end
        end
    end)
    local HURTS = { ["Standard"] = 0.35, ["None"] = 0.0, ["Light"] = 0.15, ["Full"] = 1.0, ["Double"] = 2.0, ["Brutal (x4)"] = 4.0 }
    local hurt = "Standard"
    add({ key = "x_pkheldhurt", page = 10, label = "PK: damage when a held thing hits people (TEST)",
        options = { "Standard", "None", "Light", "Full", "Double", "Brutal (x4)" },
        get = function() return hurt end,
        set = function(v)
            hurt = v
            local C = state.pkConfig
            if C and C.Damage and C.Damage.Modes and C.Damage.Modes.held then
                C.Damage.Modes.held.Scale = HURTS[v] or 0.35
                C.Damage.Modes.held.KeepHealth = (HURTS[v] or 0.35) >= 1.0 and 0.0 or 0.15
            end
            log("Trainer: PK held-hit damage %s", v)
        end })
end)()

------------------------------------------------------------------------------------------
-- Brain mode (TEST): every brain extracted makes that player bigger; with no brain for a
-- while they shrink back to normal
------------------------------------------------------------------------------------------
;(function()
    local bm = { mode = "Off", size = {}, last = {} }
    local function players()
        local out = {}
        for slot, pc in ipairs({ OK.player1Controller(), state.p2, state.extraPlayers and state.extraPlayers[3], state.extraPlayers and state.extraPlayers[4] }) do
            local pw = valid(pc) and OK.getPawn(pc)
            if valid(pw) then out[#out + 1] = { slot = slot, pawn = pw } end
        end
        return out
    end
    local function setSize(pw, s) pcall(function() pw:SetActorScale3D({ X = s, Y = s, Z = s }) end) end
    local hooked = false
    local function hook()
        if hooked then return end
        hooked = true
        local okH = pcall(RegisterHook, "/Script/BFGCore.BFGMentalAbility_Holobob:OnBrainExtracted", function(ctx, target)
            if bm.mode == "Off" then return end
            -- (where the brain came from is read right here: the hook's values are only good
            -- during the hook, and the person is gone a moment later; reading it later
            -- crashed the game)
            local at = nil
            pcall(function()
                local l = target:get():K2_GetActorLocation()
                at = { X = l.X, Y = l.Y, Z = l.Z }
            end)
            OK.runGame("brainGrow", function()
                -- (the brain goes to whoever is nearest the person it came from)
                local best, bd = nil, nil
                for _, p in ipairs(players()) do
                    local l = OK.locOf and OK.locOf(p.pawn) or p.pawn:K2_GetActorLocation()
                    local d = at and l and ((l.X - at.X) ^ 2 + (l.Y - at.Y) ^ 2) or 0
                    if not bd or d < bd then best, bd = p, d end
                end
                if not best then return end
                local s = math.min(CFG.BRAIN_MAX_SIZE or 3.0, (bm.size[best.slot] or 1.0) + (bm.mode == "Big gains" and 0.3 or 0.12))
                bm.size[best.slot] = s
                bm.last[best.slot] = os.clock()
                setSize(best.pawn, s)
                log("Brain mode: Player %d is now x%.2f", best.slot, s)
            end)
        end)
        log("Brain mode: %s", okH and "watching brain extractions" or "couldn't watch brain extractions")
    end
    add({ key = "x_brainmode", page = 11, label = "Brains make you bigger, you shrink without them", options = { "Off", "On", "Big gains" },
        get = function() return bm.mode end,
        set = function(v)
            bm.mode = v
            if v ~= "Off" then hook() else
                for _, p in ipairs(players()) do if bm.size[p.slot] then setSize(p.pawn, 1.0) end end
                bm.size = {}
            end
        end })
    OK.addTickJob("x_brainShrink", 2.0, function()
        if bm.mode == "Off" then return end
        for _, p in ipairs(players()) do
            local s = bm.size[p.slot]
            if s and s > 1.0 and os.clock() - (bm.last[p.slot] or 0) > (CFG.BRAIN_SHRINK_AFTER or 20) then
                s = math.max(1.0, s - 0.03)
                bm.size[p.slot] = s
                setSize(p.pawn, s)
            elseif s then setSize(p.pawn, s) end   -- (kept, as a new body after a map change starts at x1)
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- THE PICTURE: fog, bloom, the sun and light shafts (World page, next to the time of day and
-- the sky); the mission / landing pad beams and shots' trails and tracers (Display & camera) - each with an Off and a few
-- strengths. "Game default" puts back what each part had before the mod touched it.
------------------------------------------------------------------------------------------
;(function()
    local LK = { fog = "Game default", bloom = "Game default", sun = "Game default", shafts = "Game default",
        beams = "Shown", trails = "Normal", tracers = "Normal", base = {}, shotDone = {}, shotLogged = false }
    local function console(cmd)
        pcall(function() StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):ExecuteConsoleCommand(OK.getWorld(), cmd, nil) end)
    end
    local function baseOf(c, field, read)
        local k = OK.keyOf(c) .. ":" .. field
        if LK.base[k] == nil then local okR, v = pcall(read); LK.base[k] = okR and v or false end
        return LK.base[k] or nil
    end
    local function comps(cn) local out = {}; for _, c in ipairs(FindAllOf(cn) or {}) do if valid(c) then out[#out + 1] = c end end; return out end
    OK.onWorldChange(function() LK.base, LK.shotDone, LK.fogDone, LK.sunDone = {}, {}, {}, {} end)

    -- fog: every height fog in the map, thinner / thicker, or off (its colour is the World
    -- page's Fog colour row). Only what was changed is put back, and only what's new is touched
    -- again later.
    local FOG = { ["Off"] = 0, ["Light (x0.5)"] = 0.5, ["Thick (x3)"] = 3, ["Very thick (x10)"] = 10, ["Pea soup (x40)"] = 40 }
    for m = 1, 15 do FOG["x" .. m] = m end
    LK.fogDone = {}
    local function applyFog(all)
        for _, f in ipairs(comps("ExponentialHeightFogComponent")) do
            local k = OK.keyOf(f)
            if all or LK.fogDone[k] ~= LK.fog then
                local d0 = baseOf(f, "density", function() return tonumber(f.FogDensity) end)
                local x = FOG[LK.fog]
                pcall(function() f:SetVisibility(LK.fog ~= "Off", false) end)
                if d0 then pcall(function() f:SetFogDensity(d0 * (x or 1)) end) end
                LK.fogDone[k] = LK.fog
            end
        end
    end
    add({ key = "v_fog", page = 4, label = "Fog", options = { "Game default", "Off", "Light (x0.5)", "x1", "x2", "x3", "x4", "x5", "x6", "x7", "x8", "x9", "x10", "x11", "x12", "x13", "x14", "x15", "Pea soup (x40)" },
        get = function() return LK.fog end,
        set = function(v) LK.fog = v; LK.fogOwn = v; applyFog(true); log("Trainer: fog %s", v) end })
    -- the weather follows the wanted level: the fog closes in the hotter it gets, and lifts
    -- back to the Fog row's own pick once it's calm
    local FOG_BY_LEVEL = { [1] = "x2", [2] = "x3", [3] = "x5", [4] = "x8" }
    LK.fogWanted = "Off"
    add({ key = "v_fogwanted", page = 4, label = "Fog thickens with the wanted level", options = { "Off", "On" },
        get = function() return LK.fogWanted end,
        set = function(v)
            LK.fogWanted = v
            if v == "Off" and LK.fogByLevel then LK.fogByLevel = nil; LK.fog = LK.fogOwn or LK.fog; applyFog(true) end
            log("Trainer: fog follows the wanted level: %s", v)
        end })
    OK.addTickJob("fogWanted", 2.0, function()
        if LK.fogWanted ~= "On" or not state.inLiveMap then return end
        local lv = 0
        pcall(function() lv = FindFirstOf("GameStateBase"):GetAlertSystemManager():GetCurrentResponseLevelIndex() end)
        local want = FOG_BY_LEVEL[lv or 0]
        if want ~= LK.fogByLevel then
            LK.fogOwn = LK.fogOwn or LK.fog
            LK.fogByLevel = want
            LK.fog = want or LK.fogOwn
            applyFog(true)
            log("Trainer: wanted level %d: fog %s", lv or 0, tostring(LK.fog))
        end
    end)

    -- bloom: the glow around bright things (the engine's own quality setting)
    local BLOOM = { ["Off"] = 0, ["Soft"] = 2, ["Full"] = 5 }
    add({ key = "v_bloom", page = 4, label = "Bloom (glow around bright things)", options = { "Game default", "Off", "Soft", "Full" },
        get = function() return LK.bloom end,
        set = function(v) LK.bloom = v; console("r.BloomQuality " .. tostring(BLOOM[v] or 5)); log("Trainer: bloom %s", v) end })

    -- the sun: off, dimmer or brighter, and its light shafts. Only suns that are showing are
    -- touched (another map's sky puts this map's own away), and "Game default" puts back only
    -- what this row changed (it had been undoing the time of day's brightness)
    local SUN = { ["Off"] = 0, ["Dim (x0.5)"] = 0.5, ["Bright (x2)"] = 2, ["Blinding (x5)"] = 5 }
    local SHAFT = { ["Off"] = 0, ["Strong (x3)"] = 3, ["Blinding (x8)"] = 8 }
    LK.sunDone = {}
    local function applySun(all)
        for _, s in ipairs(comps("DirectionalLightComponent")) do
            local k = OK.keyOf(s)
            local want = LK.sun .. "|" .. LK.shafts
            local was = LK.sunDone[k]
            if all or was ~= want then
                local owner = nil
                pcall(function() owner = s:GetOwner() end)
                local hiddenSky = false
                pcall(function() hiddenSky = valid(owner) and owner.bHidden == true end)
                if not hiddenSky then
                    local i0 = baseOf(s, "int", function() return tonumber(s.Intensity) end)
                    if LK.sun ~= "Game default" then
                        pcall(function() s:SetVisibility(LK.sun ~= "Off", false) end)
                        if i0 then pcall(function() s:SetIntensity(i0 * (SUN[LK.sun] or 1)) end) end
                    elseif was and not was:find("^Game default|") then
                        pcall(function() s:SetVisibility(true, false) end)
                        if i0 then pcall(function() s:SetIntensity(i0) end) end
                    end
                    local b0 = baseOf(s, "bloom", function() return tonumber(s.BloomScale) end)
                    local sh0 = baseOf(s, "shaftb", function() return s.bEnableLightShaftBloom end)
                    local oc0 = baseOf(s, "shafto", function() return s.bEnableLightShaftOcclusion end)
                    local x = SHAFT[LK.shafts]
                    if x then
                        pcall(function() s:SetEnableLightShaftBloom(x > 0) end)
                        pcall(function() s:SetEnableLightShaftOcclusion(x > 0) end)
                        if x > 0 then pcall(function() s:SetBloomScale((b0 and b0 > 0 and b0 or 0.2) * x) end) end
                    elseif was and not was:find("|Game default$") then
                        pcall(function() s:SetEnableLightShaftBloom(sh0 == true) end)
                        pcall(function() s:SetEnableLightShaftOcclusion(oc0 == true) end)
                        if b0 then pcall(function() s:SetBloomScale(b0) end) end
                    end
                    LK.sunDone[k] = want
                end
            end
        end
    end
    -- (the time of day sets the sun's brightness itself: the row's own brightness is taken
    -- from it again after that)
    state.lookSunAgain = function()
        for k in pairs(LK.base) do if k:find(":int$") then LK.base[k] = nil end end
        LK.sunDone = {}
        if LK.sun ~= "Game default" or LK.shafts ~= "Game default" then pcall(applySun, true) end
    end
    add({ key = "v_sun", page = 4, label = "Sun", options = { "Game default", "Off", "Dim (x0.5)", "Bright (x2)", "Blinding (x5)" },
        get = function() return LK.sun end, set = function(v) LK.sun = v; applySun(true); log("Trainer: sun %s", v) end })
    add({ key = "v_shafts", page = 4, label = "Light shafts (sun rays)", options = { "Game default", "Off", "Strong (x3)", "Blinding (x8)" },
        get = function() return LK.shafts end, set = function(v) LK.shafts = v; applySun(true); log("Trainer: light shafts %s", v) end })

    -- the tall beams over missions and landing pads
    local function applyBeams()
        local n = 0
        for _, cn in ipairs({ "BP_ObjectiveMarker_Beam_C", "BP_ObjectiveMarker_Beam_F2S_C", "BP_ObjectiveMarker_Beam_F2S_SideQuest_C",
            "BP_ObjectiveMarker_Beam_F2S_Silhouette_C", "BP_ObjectiveMarker_Beam_F2S_Thin_C", "BP_LandingSite_Beam_C" }) do
            local pad = cn == "BP_LandingSite_Beam_C"
            local hide = LK.beams == "Hidden" or (LK.beams == "Landing pad beams hidden" and pad) or (LK.beams == "Mission beams hidden" and not pad)
            for _, a in ipairs(FindAllOf(cn) or {}) do
                if valid(a) then pcall(function() a:SetActorHiddenInGame(hide) end); n = n + 1 end
            end
        end
        return n
    end
    add({ key = "v_beams", page = 14, label = "Beams over missions and landing pads", options = { "Shown", "Hidden", "Mission beams hidden", "Landing pad beams hidden" },
        get = function() return LK.beams end, set = function(v) LK.beams = v; log("Trainer: beams %s (%d)", v, applyBeams()) end })

    -- shots: their trail (the streak behind) and their tracer (the glowing shot itself)
    local SHOT = { ["Off"] = 0, ["Thick (x2)"] = 2, ["Huge (x4)"] = 4, ["Big (x2)"] = 2 }
    add({ key = "v_trails", page = 14, label = "Shot trails (the streak behind a shot)", options = { "Normal", "Off", "Thick (x2)", "Huge (x4)" },
        get = function() return LK.trails end, set = function(v) LK.trails = v; log("Trainer: shot trails %s", v) end })
    add({ key = "v_tracers", page = 14, label = "Shot tracers (the glowing shot itself)", options = { "Normal", "Off", "Big (x2)", "Huge (x4)" },
        get = function() return LK.tracers end, set = function(v) LK.tracers = v; log("Trainer: shot tracers %s", v) end })
    local function sized(c, x)
        if x == 0 then pcall(function() c:SetVisibility(false, true) end); pcall(function() c:Deactivate() end); return end
        pcall(function() local s = c.RelativeScale3D; c:SetRelativeScale3D({ X = s.X * x, Y = s.Y * x, Z = s.Z * x }) end)
    end
    OK.addTickJob("v_shots", 0.05, function()
        if LK.trails == "Normal" and LK.tracers == "Normal" then return end
        local list = FindAllOf("BFGProjectile") or {}
        if #list == 0 then return end
        local tr, tc = SHOT[LK.trails], SHOT[LK.tracers]
        local seen = {}
        for _, p in ipairs(list) do
            local k = valid(p) and OK.keyOf(p)
            if k then
                seen[k] = true
                if not LK.shotDone[k] then
                    LK.shotDone[k] = true
                    local names = {}
                    for _, cn in ipairs({ "ParticleSystemComponent", "NiagaraComponent", "StaticMeshComponent" }) do
                        local okC, arr = pcall(function() return p:K2_GetComponentsByClass(StaticFindObject((cn == "NiagaraComponent" and "/Script/Niagara." or "/Script/Engine.") .. cn)) end)
                        for _, c in ipairs(okC and OK.arrayToList(arr) or {}) do
                            if valid(c) then
                                names[#names + 1] = OK.shortName(c) or cn
                                if cn == "StaticMeshComponent" then if tc then sized(c, tc) end
                                elseif tr then sized(c, tr) end
                            end
                        end
                    end
                    if not LK.shotLogged then LK.shotLogged = true; log("Trainer: shot looks - %s's parts: %s", OK.shortName(p) or "?", table.concat(names, ", ")) end
                end
            end
        end
        for k in pairs(LK.shotDone) do if not seen[k] then LK.shotDone[k] = nil end end
    end)
    -- (parts that load in later, or that the sky resets, get the same)
    OK.addTickJob("v_lookKeep", 3.0, function()
        if LK.fog ~= "Game default" then pcall(applyFog, false) end
        if LK.sun ~= "Game default" or LK.shafts ~= "Game default" then pcall(applySun, false) end
        if LK.beams ~= "Shown" then pcall(applyBeams) end
    end)
end)()

-- (PK in a Holobob disguise: taken out in build 229 - the game itself breaks the disguise
-- when PK is used, and nothing the mod cleared kept the human look)

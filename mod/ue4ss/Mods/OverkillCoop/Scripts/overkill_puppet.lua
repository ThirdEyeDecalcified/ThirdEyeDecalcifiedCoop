--[[
    Third Eye Decalcified Co-op - Puppet (a power on the wheel)
    LT on someone, or on a boss (Robo-Prez, Robo-Armiquist, Silhouette): you take over their body.
    Their own mind stops, Crypto hides inside them, and a camera follows behind (further back
    for big bodies). While you drive:
      left stick   walk (they walk the way they always do)
      right stick  turn the camera
      A            jump (a boss: its own leap)          L3  run          RB  Crypto's PK          Y  ragdoll
      RT           fire the body's own weapons (each fires like that gun: its projectile, rate,
                   clip, reload); X switches between them when it has more than one
      D-pad left   their own attack (the game's routine; steps through a boss's moves)
      D-pad down   kick / slam in the air / a power suit's stomp
      D-pad up     grenade (soldiers and power suits only: the ones who carry them)
      D-pad right  stand back up from a ragdoll
      B (or LT)    let go: Crypto steps out beside them, and their mind comes back
    A card in the bottom left of your screen shows who you are, their health, their gun and
    the buttons that body has.
    Bosses outside their own fights need to be in memory: they're loaded in the main menu once
    the mod has seen them (npcs.txt), and spawned from Trainer > Spawn.
]]

local OK = OverkillCoop
if not OK then return end
local state, log, valid = OK.state, OK.log, OK.valid
local CFG = OK.CFG or {}
local function plog(fmt, ...) log("Puppet: " .. fmt, ...) end

local CAST, POWERS = state.wheelCAST, state.wheelPOWERS
if not (CAST and POWERS) then plog("the wheel isn't loaded, so Puppet isn't on it") return end

local function locOf(a)
    local ok, l = pcall(function() return a:K2_GetActorLocation() end)
    return (ok and l and type(l.X) == "number") and { X = l.X, Y = l.Y, Z = l.Z } or nil
end
local function dist(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2) end
local function axis(pc, name)
    local ok, v = pcall(function() return pc:GetInputAnalogKeyState(OK.axisKey(name)) end)
    return (ok and type(v) == "number") and v or 0
end
local function down(pc, name) return OK.kbDown(pc, name) end
local function short(o) return ((OK.shortName(o) or ""):gsub("_C$", "")) end

local active = {}   -- [player slot] = puppet state

-- the body's own guns: weapons held by it (holder, owner or attached), known to the gun powers
local BOSS_GUNS = {
    { "roboprez", { "roboprez", "boss_seeking" } },
    { "armquist", { "bossprojectile", "bossaoe_left", "bossaoe_right", "bossaoe_airforce", "bossaoe_navy" } },
    { "silhouette", { "atomizer", "particleexploder" } },
}
-- (from the header dump) people carry guns in an equipment manager; bosses name theirs
local BOSS_FIELDS = { "m_pMachineGunLeft", "m_pMachineGunRight", "m_pRocketsLeft", "m_pRocketsRight",
    "m_pWeapon_Beam", "m_pAirMineLauncherRight", "m_pSeekingRocketsLeft", "m_pSeekingRocketsRight",
    "m_pAtomizerBeam_Left", "m_pAtomizerBeam_Right", "m_pParticleExploder", "m_pShockomator", "m_pNasalProbe" }
local function equipOf(n)
    for _, f in ipairs({ "m_pEquipmentManagerComponent", "m_pEquipmentManager" }) do
        local ok, em = pcall(function() return n[f] end)
        if ok and em and valid(em) then return em end
    end
    return nil
end
local function gunsOf(n)
    local out, seen, unknown = {}, {}, {}
    local guns = state.npcGuns or {}
    local function add(w)
        if not (w and valid(w)) then return end
        local gname = short(w:GetClass())
        if seen[gname] then return end
        seen[gname] = true
        -- (their real gun first, the way they use it - its own shots, rate and moves - aimed
        -- where you aim; the mod's stand-in only if nothing comes out of it)
        -- (now the mod's shots from their gun by default: the gun firing itself aimed where the
        -- body's own aiming pointed, not where you aim. CFG.PUPPET_REAL_FIRE = true: the old way)
        if guns[gname] and not guns[gname].standIn and CFG.PUPPET_REAL_FIRE ~= true then out[#out + 1] = { name = gname, actor = w }
        elseif guns[gname] and not guns[gname].standIn then out[#out + 1] = { name = gname, actor = w, native = true, standIn = true }
        else
            -- (a gun the mod hasn't recorded, like Robo-Prez's chest beam: it fires itself,
            -- told to by RT)
            unknown[#unknown + 1] = gname
            -- (Robo-Prez's AOE told to fire itself crashed the game: left off the list)
            local crashy = false
            for _, bad in ipairs(CFG.PUPPET_NATIVE_SKIP or { "BFGWeapon_RoboprezAOE" }) do if gname:find(bad, 1, true) then crashy = true end end
            if CFG.PUPPET_NATIVE_GUNS ~= false and not crashy then out[#out + 1] = { name = gname, actor = w, native = true, standIn = guns[gname] ~= nil } end
        end
    end
    local em = equipOf(n)
    if em then
        for _, f in ipairs({ "m_apCurrentlyEquipWeapons", "m_aWeaponList", "m_aPrespawnedWeaponList" }) do
            pcall(function()
                em[f]:ForEach(function(_, e)
                    local okG, w = pcall(function() return e:get() end)
                    if okG then add(w) end
                end)
            end)
        end
    end
    for _, f in ipairs(BOSS_FIELDS) do
        local ok, w = pcall(function() return n[f] end)
        if ok then add(w) end
    end
    -- anything else whose holder is them
    if #out == 0 then
        local nk = OK.keyOf(n)
        pcall(function()
            local arr = {}
            OK.getStatics():GetAllActorsOfClass(OK.getWorld(), StaticFindObject("/Script/BFGCore.BFGWeapon"), arr)
            for _, a in ipairs(arr) do
                local w = a
                if type(a) == "userdata" and not valid(a) then pcall(function() w = a:get() end) end
                if valid(w) then
                    local mine = false
                    pcall(function() if valid(w.m_pHolder) and OK.keyOf(w.m_pHolder) == nk then mine = true end end)
                    if mine then add(w) end
                end
            end
        end)
    end
    if #unknown > 0 then plog("guns that fire themselves (the mod has no record of them): %s", table.concat(unknown, ", ")) end
    return out
end
-- Crypto's own crosshair (his weapons' widgets): hidden while he drives someone, since it sits
-- at a fixed spot on screen that ended up on the puppet's body
local function cryptoCrosshairs(pawn)
    local out = {}
    local em = equipOf(pawn)
    if not em then return out end
    pcall(function()
        em.m_aWeaponList:ForEach(function(_, e)
            local okG, w = pcall(function() return e:get() end)
            if okG and valid(w) then
                local okX, xh = pcall(function() return w.m_CrosshairInstance end)
                if okX and xh and valid(xh) then out[#out + 1] = xh end
            end
        end)
    end)
    return out
end
local function sizeOf(n)
    local h, r = 90, 40
    pcall(function() h = n.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
    pcall(function() r = n.CapsuleComponent:GetScaledCapsuleRadius() end)
    h = (type(h) == "number" and h > 0) and h or 90
    r = (type(r) == "number" and r > 0) and r or 40
    -- bosses stand far taller than their capsule (Robo-Prez: a 176 cm capsule): their body's
    -- own size counts (the camera sat at their feet)
    -- (the mesh's bounds: Mesh.Bounds can't be read from Lua, so the engine's own
    -- GetComponentBounds / GetActorBounds, which fill in the tables given)
    local ez, ex, how = nil, nil, "capsule"
    pcall(function()
        local o, e, rad = {}, {}, {}
        StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetComponentBounds(n.Mesh, o, e, rad)
        if type(e.Z) == "number" and e.Z > 0 then ez, ex, how = e.Z, math.max(e.X or 0, e.Y or 0), "mesh bounds" end
    end)
    if not ez then pcall(function()
        local o, e = {}, {}
        n:GetActorBounds(false, o, e)
        if type(e.Z) == "number" and e.Z > 0 then ez, ex, how = e.Z, math.max(e.X or 0, e.Y or 0), "actor bounds" end
    end) end
    local nmB = OK.nameOf(n)
    local scl = 1
    pcall(function() local s3 = n:GetActorScale3D(); if type(s3.Z) == "number" and s3.Z > 0 then scl = s3.Z end end)
    for key, half in pairs(CFG.PUPPET_BOSS_HALF or { Roboprez = 480, Armquist = 330, Silhouette = 130 }) do
        if nmB:find(key, 1, true) then ez, ex, how = half * scl, half * 0.8 * scl, scl ~= 1 and string.format("known size x%.2f", scl) or "known size" end
    end
    if ez and ez > h * 1.3 and ez < 3000 then h = ez end
    if ex and ex > r * 1.5 and ex < 3000 then r = ex * 0.6 end
    -- (the bosses' known sizes, if the bounds couldn't be read: half their height in cm)
    if how == "capsule" then
        local nm = OK.nameOf(n)
        for key, half in pairs(CFG.PUPPET_BOSS_HALF or { Roboprez = 480, Armquist = 330, Silhouette = 130, PowerSuit = 220 }) do
            if nm:find(key, 1, true) and half > h then h, r, how = half, math.max(r, half * 0.45), "known size" end
        end
    end
    plog("size of %s from the %s: %.0f cm tall, %.0f cm wide", short(n:GetClass()), how, h * 2, r * 2)
    return h, r
end
local function isBoss(n) return OK.nameOf(n):find("Boss", 1, true) ~= nil end
-- back on their feet from a ragdoll: the game's own stand-up first, a plain reset if that
-- doesn't take (the body is put back on the capsule where it lies)
local function standUp(n, pp)
    pcall(function() n:OnReadyToStandUp(false, {}) end)
    OK.later(0.4, "puppetStand", function()
        if not valid(n) then return end
        local limp = state.wIsLimp and state.wIsLimp(n)
        if not limp then return end
        local at = nil
        pcall(function() if n.Mesh:DoesSocketExist(FName("pelvis")) then at = n.Mesh:GetSocketLocation(FName("pelvis")) end end)
        if not (at and type(at.X) == "number" and (at.X ~= 0 or at.Y ~= 0)) then pcall(function()
            local o, e, rad = {}, {}, {}
            StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetComponentBounds(n.Mesh, o, e, rad)
            if type(o.X) == "number" then at = { X = o.X, Y = o.Y, Z = o.Z - (e.Z or 0) } end
        end) end
        pcall(function() n.Mesh:SetSimulatePhysics(false) end)
        pcall(function() n.Mesh:SetCollisionProfileName(FName("CharacterMesh")) end)
        pcall(function() n.Mesh:SetAllBodiesSimulatePhysics(false) end)
        if at and type(at.X) == "number" and (at.X ~= 0 or at.Y ~= 0) then
            local hh = 90
            pcall(function() hh = n.CapsuleComponent:GetScaledCapsuleHalfHeight() end)
            pcall(function() n:K2_SetActorLocation({ X = at.X, Y = at.Y, Z = at.Z + (type(hh) == "number" and hh or 90) + 20 }, false, {}, true) end)
        end
        pcall(function() n.Mesh:K2_AttachToComponent(n.CapsuleComponent, FName("None"), 1, 1, 1, true) end)
        if pp and pp.meshRel then
            pcall(function() n.Mesh:K2_SetRelativeLocationAndRotation(pp.meshRel.l, pp.meshRel.r, false, {}, true) end)
        end
        pcall(function() n.CharacterMovement:SetMovementMode(1, 0) end)
        pcall(function() n:OnFinishedStandingUp() end)
        plog("stood back up (reset)")
    end)
end
local function brain(n, on)
    pcall(function()
        local c = n:GetController()
        if not valid(c) then return end
        if on then
            pcall(function() c.BrainComponent:RestartLogic() end)
        else
            pcall(function() c.BrainComponent:StopLogic("Puppet") end)
            pcall(function() c:StopMovement() end)
        end
    end)
end

-- THE PUPPET HUD: while you drive someone, Crypto's HUD is hidden and this card sits in the
-- bottom left of your part of the screen: who you are, their health, their gun, and only the
-- buttons this body actually has (a cow gets no grenade, a boss's A is its leap).
-- CFG.PUPPET_HUD = false turns it off.
local HUD = {}
-- (who throws grenades on D-pad up: the ones who carry them)
local GRENADIERS = CFG.PUPPET_GRENADE_WHO or { "Army", "Soldier", "Military", "Marine", "PowerSuit" }
local function canGrenade(n)
    local nm = OK.nameOf(n)
    if isBoss(n) or nm:find("Animal", 1, true) then return false end
    for _, w in ipairs(GRENADIERS) do if nm:find(w, 1, true) then return true end end
    return false
end
local function niceBody(n)
    local s = short(n:GetClass())
    s = s:gsub("^BP_Character_", ""):gsub("^BP_Animal_", ""):gsub("^BP_", ""):gsub("^Enemy_", ""):gsub("^Boss_?", "")
    s = s:gsub("_", " "):gsub("(%l)(%u)", "%1 %2")
    if isBoss(n) then s = s .. "  (boss)" end
    return s
end
function HUD.build(i, pp)
    local ui = state.wheelUI
    if CFG.PUPPET_HUD == false then return end
    if not ui then plog("P%d puppet HUD: the wheel's UI kit isn't there", i) return end
    local okB, err = pcall(function()
        local w, tree = ui.newHost(pp.pc)
        if not w then plog("P%d puppet HUD: no widget to build it in", i) return end
        local U, nm, COL = ui.U, ui.nm, ui.COL
        local card = ui.border(tree, { R = 0.0, G = 0.06, B = 0.09, A = 0.72 }, 10)
        local v = U("VerticalBox", tree, nm("PupV"))
        local function line(str, size, col)
            local t = ui.textBlock(tree, str, size, col)
            pcall(function() t:SetJustification(0) end)
            local sl = v:AddChildToVerticalBox(t)
            pcall(function() sl:SetHorizontalAlignment(0); sl:SetPadding({ Left = 0, Top = 1, Right = 0, Bottom = 1 }) end)
            return t
        end
        -- header: a cyan PUPPET chip and the body's name
        local top = U("HorizontalBox", tree, nm("PupTop"))
        local chip = ui.border(tree, COL.cyan, 0)
        pcall(function() chip:SetPadding({ Left = 6, Top = 0, Right = 6, Bottom = 0 }) end)
        pcall(function() chip:SetContent(ui.textBlock(tree, "PUPPET", 12, { R = 0.0, G = 0.1, B = 0.12, A = 1 })) end)
        local name = ui.textBlock(tree, niceBody(pp.n), 16, COL.yellow)
        pcall(function() local sl = top:AddChildToHorizontalBox(chip); sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 0, Top = 0, Right = 8, Bottom = 0 }) end)
        pcall(function() local sl = top:AddChildToHorizontalBox(name); sl:SetVerticalAlignment(2) end)
        pcall(function() local sl = v:AddChildToVerticalBox(top); sl:SetHorizontalAlignment(0) end)
        -- health: a cyan bar on a dark track (the game's HUD colours)
        -- health in the game HUD's own style: a slanted row of cyan pills in a thin cyan rim
        -- (like the concentration meter), spent pills dark
        local BAR = CFG.PUPPET_HUD_BAR or 230
        local PILLS = CFG.PUPPET_HUD_PILLS or 20
        local rim = ui.border(tree, COL.cyan, 1)
        local glass = ui.border(tree, { R = 0.0, G = 0.05, B = 0.07, A = 0.85 }, 3)
        local row = U("HorizontalBox", tree, nm("PupHp"))
        local pills = {}
        for k = 1, PILLS do
            local pb = ui.border(tree, COL.cyan, 0)
            pills[k] = pb
            pcall(function() local sl = row:AddChildToHorizontalBox(ui.sized(tree, pb, 7, 14)); sl:SetPadding({ Left = 2, Top = 0, Right = 2, Bottom = 0 }) end)
        end
        pcall(function() glass:SetContent(row) end)
        pcall(function() rim:SetContent(glass) end)
        pcall(function() rim:SetRenderShear({ X = -12, Y = 0 }) end)
        pcall(function() local sl = v:AddChildToVerticalBox(rim); sl:SetHorizontalAlignment(1); sl:SetPadding({ Left = 6, Top = 6, Right = 0, Bottom = 6 }) end)
        -- a boss: its phases as lightning bolts under the bar, as the game's own boss bar
        -- (each phase's bar runs down to nothing, a bolt goes out, the bar starts full again)
        local bolts = {}
        if isBoss(pp.n) then
            local phases = 0
            pcall(function() phases = pp.n.m_pBossDataAsset.m_aPhases:GetArrayNum() end)
            -- (the game's own bar shows one fewer: Robo-Prez's list holds 4, his bar has 3)
            if type(phases) == "number" and phases > 1 then phases = phases - (CFG.BOSS_PHASES_LESS or 1) end
            if type(phases) == "number" and phases > 1 then
                local brow = U("HorizontalBox", tree, nm("PupBolts"))
                for k = 1, math.min(6, phases) do
                    -- (a slanted orange mark: a bolt in the game's own font wasn't sure to draw)
                    local bt = ui.border(tree, { R = 1, G = 0.62, B = 0.15, A = 1 }, 0)
                    bolts[k] = bt
                    pcall(function() bt:SetRenderShear({ X = -25, Y = 0 }) end)
                    pcall(function() local sl = brow:AddChildToHorizontalBox(ui.sized(tree, bt, 8, 20)); sl:SetPadding({ Left = 6, Top = 0, Right = 6, Bottom = 0 }) end)
                end
                pcall(function() local sl = v:AddChildToVerticalBox(brow); sl:SetHorizontalAlignment(2) end)
            end
        end
        local fillBox = nil
        local gun = line("", 14, COL.white)
        local status = line("", 14, COL.yellow)
        local ctl = line("", 13, COL.cyanDim or COL.grey)
        pcall(function() card:SetContent(v) end)
        pcall(function() tree.RootWidget = card end)
        pcall(function() w:SetVisibility(4) end)          -- (never takes clicks)
        if not pcall(function() w:AddToPlayerScreen(6) end) then plog("P%d puppet HUD: couldn't put it on screen", i) return end
        pcall(function() w:SetAlignmentInViewport({ X = 0.5, Y = 1 }) end)
        HUD[i] = { w = w, gun = gun, status = status, ctl = ctl, pills = pills, bolts = bolts, bar = BAR, shown = {}, nextAt = 0, placeAt = 0 }
        plog("P%d puppet HUD up for %s", i, niceBody(pp.n))
    end)
    if not okB then plog("P%d puppet HUD failed: %s", i, tostring(err)) end
end
function HUD.close(i)
    local h = HUD[i]
    HUD[i] = nil
    if h and valid(h.w) then pcall(function() h.w:RemoveFromParent() end) end
end
local function hudSet(h, key, widget, str)
    if h.shown[key] ~= str then h.shown[key] = str; state.wheelUI.setText(widget, str) end
end
function HUD.update(i, pp, now)
    local h = HUD[i]
    if not h or now < h.nextAt then return end
    h.nextAt = now + 0.2
    if not valid(h.w) then HUD[i] = nil return end
    -- (hiding Crypto's HUD must not hide this card)
    -- (the borrowed widget class collapses itself now and then: the log showed visibility 1)
    pcall(function() local v = h.w:GetVisibility(); if v == 1 or v == 2 then h.w:SetVisibility(4) end end)
    pcall(function() if h.w:GetRenderOpacity() < 1 then h.w:SetRenderOpacity(1.0) end end)
    -- (bottom left of this player's part of the screen)
    if now >= h.placeAt then
        h.placeAt = now + 2
        pcall(function()
            local wbl = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
            local size = wbl:GetViewportSize(OK.getWorld())
            local sc = wbl:GetViewportScale(OK.getWorld())
            sc = (type(sc) == "number" and sc > 0) and sc or 1
            local aw, ah = state.wheelUI.areaOf(i, size)
            -- (build 394, Keaton: "pilot on bomber card blocked ui" - beside the radar it still
            -- covered the health and radar on a narrow view. Bottom middle of this player's view,
            -- where Crypto's HUD has nothing)
            local x, y = aw * (CFG.PUPPET_HUD_X or 0.5), ah - (CFG.PUPPET_HUD_BOTTOM or 30) * sc
            h.w:SetPositionInViewport({ X = x, Y = y }, true)
            if not h.placedLogged then
                h.placedLogged = true
                local vis, op = nil, nil
                pcall(function() vis = h.w:GetVisibility() end)
                pcall(function() op = h.w:GetRenderOpacity() end)
                plog("P%d puppet HUD at %.0f, %.0f (screen %.0f x %.0f, visibility %s, opacity %s, in viewport %s)", i, x, y, size.X, size.Y,
                    tostring(vis), tostring(op), tostring(h.w:IsInViewport()))
            end
        end)
    end
    local n = pp.n
    local hp = OK.healthRatio(n)
    -- a boss's health comes in phases, as the game shows it: the bar is the current phase's
    -- health (it empties, then starts full again), and a lit bolt for each phase still to go
    local boss = isBoss(n)
    if boss and type(hp) == "number" and h.bolts and #h.bolts > 0 then
        local phases, cur = #h.bolts, 0
        pcall(function() cur = n.m_iCurrentPhase end)
        if type(cur) == "number" then
            cur = math.max(0, math.min(phases - 1, cur))
            local left = phases - cur
            if h.shown.bolts ~= left then
                h.shown.bolts = left
                for k, bt in ipairs(h.bolts) do
                    pcall(function() bt:SetBrushColor(k <= left and { R = 1, G = 0.62, B = 0.15, A = 1 } or { R = 0.2, G = 0.15, B = 0.1, A = 0.5 }) end)
                end
            end
            if not h.phaseLogged then h.phaseLogged = true; plog("P%d puppet HUD: %s has %d health phases (on %d)", i, short(n:GetClass()), phases, cur + 1) end
        end
    end
    if type(hp) == "number" then
        local wd = math.floor(math.max(0, math.min(1, hp)) * h.bar + 0.5)
        local on = math.floor(math.max(0, math.min(1, hp)) * #h.pills + 0.5)
        if h.shown.hp ~= on then
            h.shown.hp = on
            local low = hp < 0.3
            for k, pb in ipairs(h.pills) do
                local full = boss and { R = 1, G = 0.55, B = 0.12, A = 1 } or state.wheelUI.COL.cyan
                local col = k <= on and ((low and not boss) and { R = 1, G = 0.35, B = 0.25, A = 1 } or full) or { R = 0.05, G = 0.18, B = 0.22, A = 0.7 }
                pcall(function() pb:SetBrushColor(col) end)
            end
        end
    end
    -- gun
    local g = pp.guns[pp.gi]
    local gtxt = g and ("RT  " .. (state.gunNice and state.gunNice(g.name) or g.name) .. (#pp.guns > 1 and string.format("      X  next gun (%d/%d)", pp.gi, #pp.guns) or "")) or "No gun the mod knows yet"
    hudSet(h, "gun", h.gun, gtxt)
    -- what they're doing
    local st = ""
    if pp.aiUntil then st = string.format("Attacking: %s  (%.0f s)", pp.aiName or "own attack", math.max(0, pp.aiUntil - now))
    elseif state.wIsLimp and state.wIsLimp(n) then st = "Down!  D-pad right to stand up" end
    hudSet(h, "status", h.status, st)
    -- the buttons this body has
    local moves = HUD.movesFor and HUD.movesFor(n)
    local nextMove = moves and moves[(pp.mi or 0) % #moves + 1][1] or nil
    local stomper = OK.nameOf(n):find("PowerSuit", 1, true) ~= nil
    local lines = {}
    if moves then
        for mi, k in ipairs(HUD.moveKeysFor(n)) do
            if moves[mi] then lines[#lines + 1] = string.format("%-12s %s", k[2], moves[mi][1]) end
        end
    end
    if stomper or isBoss(n) or CFG.PUPPET_HUMAN_SHOVE == true then lines[#lines + 1] = "D-pad down   " .. (stomper and "Stomp" or "Shove  (in the air: slam)") end
    if canGrenade(n) then lines[#lines + 1] = "D-pad up     Grenade" end
    lines[#lines + 1] = "D-pad right  Stand up"
    lines[#lines + 1] = (isBoss(n) and "A  Leap" or "A  Jump") .. "     Y  Ragdoll (hold: cruise control)     L3  Run     RB  PK     B  Let go"
    hudSet(h, "ctl", h.ctl, table.concat(lines, "\n"))
end

local function stop(i, why)
    local pp = active[i]
    if not pp then return end
    active[i] = nil
    local n, pawn, pc = pp.n, pp.pawn, pp.pc
    if valid(pawn) then
        pcall(function() pawn:K2_DetachFromActor(1, 1, 1) end)
        local l = valid(n) and locOf(n) or locOf(pawn)
        if l then
            local side = (pp.r or 40) + 140
            local y = math.rad(pp.yaw or 0)
            pcall(function() pawn:K2_SetActorLocation({ X = l.X - math.sin(y) * side, Y = l.Y + math.cos(y) * side, Z = l.Z + 40 }, false, {}, true) end)
        end
        pcall(function() pawn:SetActorHiddenInGame(false) end)
        -- (only the gun in his hand comes back: the game keeps the others hidden while they're
        -- put away, and showing them all left Crypto holding every gun at once)
        local cur = nil
        pcall(function() cur = equipOf(pawn):GetCurrentWeapon() end)
        if not valid(cur) then pcall(function() cur = OK.arrayToList(equipOf(pawn):GetCurrentWeapons())[1] end) end
        for _, w in ipairs(pp.hiddenGuns or {}) do
            if valid(w) then
                local mine = valid(cur) and OK.keyOf(w) == OK.keyOf(cur)
                pcall(function() w:SetActorHiddenInGame(not mine) end)
            end
        end
        pcall(function() pawn:SetActorEnableCollision(true) end)
        pcall(function() pawn.CharacterMovement:SetMovementMode(1, 0) end)
        -- (out of any aiming: his body stayed turned one way after)
        pcall(function() pawn.m_bPlayerIsADS = false end)
        if valid(pc) then pcall(function() pawn:EnableInput(pc) end) end
        if valid(pc) then pcall(function() pc:SetViewTargetWithBlend(pawn, 0.3, 0, 0, false) end) end
    end
    if valid(pp.cam) then pcall(function() pp.cam:K2_DestroyActor() end) end
    for _, x in ipairs(pp.xhs or {}) do if valid(x.w) then pcall(function() x.w:SetVisibility(x.vis or 4) end) end end
    if state.texMarkerHide then pcall(state.texMarkerHide, "puppetAim" .. i) end
    if state.setHudHidden then pcall(state.setHudHidden, i, false) end
    HUD.close(i)
    if valid(n) then
        if pp.walk0 then pcall(function() n.CharacterMovement.MaxWalkSpeed = pp.walk0 end) end
        if pp.mode0 == 2 then pcall(function() n.CharacterMovement:SetMovementMode(2, 0) end) end
        if valid(pp.mark) then pcall(function() pp.mark:K2_DestroyActor() end) end
        if pp.faction0 ~= nil then pcall(function() n.m_faction = pp.faction0 end) end
        if pp.ctrlYaw0 ~= nil then pcall(function() n.bUseControllerRotationYaw = pp.ctrlYaw0 end) end
        if pp.orient ~= nil then pcall(function() n.CharacterMovement.bOrientRotationToMovement = pp.orient end) end
        if pp.desired0 ~= nil then pcall(function() n.CharacterMovement.bUseControllerDesiredRotation = pp.desired0 end) end
        if pp.rotRate0 then pcall(function() n.CharacterMovement.RotationRate = pp.rotRate0 end) end
        if CFG.PUPPET_MIND_BACK ~= false then brain(n, true) end
    end
    local p = state.wheelP and state.wheelP[i]
    if p then p.powerLabel = nil end
    plog("P%d let go of %s (%s)", i, valid(n) and OK.nameOf(n) or "?", why or "B")
end
state.puppetStop = stop

-- whatever they were acting out (searching with a torch, talking, looking around) stops, so
-- they walk and aim instead of finishing it
local function stopTheirAnim(n)
    pcall(function() n:StopAnimMontage(nil) end)
    pcall(function() n.Mesh:GetAnimInstance():Montage_Stop(0.15, nil) end)
    pcall(function() n.Mesh:GetAnimInstance():StopAllMontages(0.15) end)
end
-- THEIR OWN ATTACKS (D-pad left): the game's own attack routine for that kind of character
-- (from its behaviour trees), run for a few seconds at whoever is under the crosshair, then
-- control comes back. Bosses step through their moves: charge, leap, stomp, beam, probe...
local BTP = "/Game/Blueprints/Behaviour/BehaviorTrees/"
local function bt(sub, name) return BTP .. sub .. name .. "." .. name end
local MOVES = {
    { match = "Armquist", moves = {
        { "Charge", bt("Enemy/Boss/Armquist/", "BT_Boss_Armquist_Charge") },
        { "Leap", bt("Enemy/Boss/Armquist/", "BT_Boss_Armquist_LeapAtTarget") },
        { "Stomp", bt("Enemy/Boss/Armquist/", "BT_Boss_Armquist_Stomp") },
        { "Burst fire", bt("Enemy/Boss/Armquist/", "BT_Boss_Armquist_Fire_3") },
        { "Air support", bt("Enemy/Boss/Armquist/", "BT_Boss_Armquist_CallSupport_Fire") } } },
    { match = "Silhouette", moves = {
        -- (her beam routine crashed the game when run at a person: it's tied to her fight's
        -- setup. Her beam gun stays on RT)
        { "Spin attack", "SPIN" },
        { "Nasal probe", bt("Enemy/Boss/Silhouette/", "BT_Boss_Silhouette_NasalProbe"), "NasalProbe" },
        { "Strafe and fire", bt("Enemy/Boss/Silhouette/", "BT_Boss_Silhouette_Strafe_Fire_Run") },
        { "Stand and fire", bt("Enemy/Boss/Silhouette/", "BT_Boss_Silhouette_Stand_Fire") } } },
    { match = "Roboprez", moves = {
        { "Attack", bt("Enemy/Boss/Roboprez/", "BT_Boss_Roboprez_SpawnFire") },
        { "Full fight", bt("Enemy/Boss/Roboprez/", "BT_Boss_Roboprez") } } },
    { match = "PowerSuit", moves = {
        { "Attack (stomps up close)", bt("PowersuitSoldier/", "BT_PowersuitSoldier_Combat") } } },
    { match = "PsiMutant", moves = { { "Attack", bt("PsiMutant/", "BT_PsiMutant_Combat") } } },
    { match = "Psi_Mutant", moves = { { "Attack", bt("PsiMutant/", "BT_PsiMutant_Combat") } } },
    { match = "", moves = { { "Attack", bt("Enemy/", "BT_Enemy_Combat_Attack") } } },
}
for _, m in ipairs(MOVES) do for _, mv in ipairs(m.moves) do if state.bankAdd and mv[2]:sub(1, 1) == "/" then state.bankAdd(mv[2]) end end end
if state.bankAdd then
    state.bankAdd("/Game/Animation/Characters/_human_animations/male/holobob/M_holobob_jump_in_place.M_holobob_jump_in_place")
    state.bankAdd("/Game/Animation/Characters/_human_animations/male/holobob/M_holobob_run_jump_front.M_holobob_run_jump_front")
end
local function movesFor(n)
    local nm = OK.nameOf(n)
    for _, m in ipairs(MOVES) do if m.match == "" or nm:find(m.match, 1, true) then return m.moves end end
end
HUD.movesFor = movesFor
-- each of their moves on its own button, any time: D-pad left, LB, R3, L3, and D-pad up for
-- bodies that don't throw grenades (Armquist's five all fit)
local MOVE_KEYS = {
    { "Gamepad_DPad_Left", "D-pad left" }, { "Gamepad_LeftShoulder", "LB" }, { "Gamepad_RightThumbstick", "R3" },
    { "Gamepad_LeftThumbstick", "L3" }, { "Gamepad_DPad_Up", "D-pad up" },
}
local function moveKeysFor(n)
    local out = {}
    for _, k in ipairs(MOVE_KEYS) do
        if not (k[1] == "Gamepad_DPad_Up" and canGrenade(n)) then out[#out + 1] = k end
    end
    return out
end
HUD.moveKeysFor = moveKeysFor
-- Boss weapons (Robo-Prez's chest beam, Silhouette's Shockomator) don't fire on a plain
-- "fire" request: the boss fight hands them a pattern (where to sweep, how long) first.
-- The patterns are the game's BP_Pattern_* classes (in memory while the boss is), found
-- once by their family (BFGPattern_Beam / _Projectile / _AOE) and logged.
local patternCache = nil
local function patternClasses()
    if patternCache then return patternCache end
    patternCache = {}
    -- (looking through every class in memory: off unless asked for; it found nothing outside a
    -- boss's own fight anyway, and Robo-Prez crashed around it)
    if CFG.PUPPET_PATTERN_SCAN ~= true then return patternCache end
    pcall(function()
        for _, cls in ipairs(FindAllOf("BlueprintGeneratedClass") or {}) do
            local full = ""
            pcall(function() full = cls:GetFullName() end)
            if full:find("/Patterns/", 1, true) then
                local fam, sup = nil, nil
                pcall(function() sup = cls:GetSuperStruct() end)
                for _ = 1, 6 do
                    if not valid(sup) then break end
                    local sn = sup:GetFName():ToString()
                    if sn:find("^BFGPattern_") then fam = sn break end
                    sup = sup:GetSuperStruct()
                end
                patternCache[#patternCache + 1] = { cls = cls, name = cls:GetFName():ToString(), fam = fam or "?" }
            end
        end
    end)
    local names = {}
    for _, e in ipairs(patternCache) do names[#names + 1] = e.name .. "(" .. e.fam:gsub("BFGPattern_", "") .. ")" end
    plog("boss patterns in memory: %d: %s", #patternCache, table.concat(names, ", "))
    return patternCache
end
local function armBossWeapon(w, n)
    local info = {}
    local isBeam = short(w:GetClass()):find("Beam", 1, true) and not short(w:GetClass()):find("Atomizer", 1, true)
    -- the beam's own projectile class (a soft link: it has to be in memory)
    pcall(function()
        local bp = w.m_BeamClass.AssetPathName:ToString()
        local okB = valid(StaticFindObject(bp))
        info[#info + 1] = "beam class " .. bp .. (okB and " (in memory)" or " (NOT in memory)")
        if not okB and state.bankAdd then state.bankAdd(bp) end
    end)
    local count = 0
    pcall(function() count = w.m_aPatterns:GetArrayNum() end)
    info[#info + 1] = "own patterns " .. count
    if count == 0 then
        -- prepare one: a pattern of the right family, the boss's own first (by its short tag)
        local tag = OK.nameOf(n):find("Silhouette", 1, true) and "SIL" or (OK.nameOf(n):find("Roboprez", 1, true) and "RBP" or "")
        local want = isBeam and "BFGPattern_Beam" or "BFGPattern_Projectile"
        local pick = nil
        for _, e in ipairs(patternClasses()) do
            if e.fam == want and (not pick or (e.name:find(tag, 1, true) and not pick.name:find(tag, 1, true))) then pick = e end
        end
        if pick then
            local okP = pcall(function() w:TryPreparePattern(pick.cls) end)
            pcall(function() count = w.m_aPatterns:GetArrayNum() end)
            info[#info + 1] = string.format("prepared %s: %s (now %d)", pick.name, okP and "ok" or "failed", count)
        else info[#info + 1] = "no " .. want .. " in memory" end
    end
    if count > 0 then
        local okS = pcall(function() w:SetActivePattern(0) end)
        local okA = pcall(function() w:TryActivatePattern() end)
        info[#info + 1] = string.format("set active %s, started %s", okS and "ok" or "failed", okA and "ok" or "failed")
    end
    pcall(function() info[#info + 1] = "active pattern " .. (valid(w.m_pActivePattern) and short(w.m_pActivePattern:GetClass()) or "none") end)
    return table.concat(info, "; ")
end
-- where you aim, as something they can be told to attack: an invisible marker moved to the
-- crosshair's spot (their own attacks and guns go for a target, not a point)
local VOCLS = nil
local function aimMark(pp, at)
    if not at then return nil end
    if not valid(pp.mark) then
        local okM, m = pcall(function() return OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.TargetPoint"), at, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
        if okM and valid(m) then pp.mark = m; pcall(function() m:SetActorHiddenInGame(true) end) else return nil end
    end
    pcall(function() pp.mark:K2_SetActorLocation(at, false, {}, true) end)
    return pp.mark
end
-- tell them what to go for: the person under the crosshair, or the marker where it points
local function aimThem(pp, pc, n)
    local tgt = state.wheelAimedNPC and state.wheelAimedNPC(pc, n, 9000) or nil
    local at = state.aimHit and state.aimHit(pc, n, 20000) or nil
    if not at and valid(pp.cam) then
        pcall(function() local cl, f = locOf(pp.cam), pp.cam:GetActorForwardVector(); at = { X = cl.X + f.X * 8000, Y = cl.Y + f.Y * 8000, Z = cl.Z + f.Z * 8000 } end)
    end
    if not valid(tgt) then tgt = aimMark(pp, at) end
    pcall(function()
        local c = n:GetController()
        local bb = state.bbOf(c)
        if valid(tgt) then bb:SetValueAsObject(FName("AttackTarget"), tgt) end
        if at then bb:SetValueAsVector(FName("AttackTargetLocation"), at) end
        if at then c:K2_SetFocalPoint(at) end
    end)
    if valid(tgt) then pcall(function() n:SetCurrentTarget(tgt) end) end
    return tgt, at
end
local function ownAttack(i, pp, pc, n, which)
    local moves = movesFor(n)
    if not moves then return end
    pp.mi = which or ((pp.mi or 0) % #moves + 1)
    local mv = moves[pp.mi]
    if not mv then return end
    -- Silhouette's spin: her own spin (the game's start and stop for it), a few seconds
    if mv[2] == "SPIN" then
        local okS = pcall(function() n:StartSpin() end)
        -- (spinning on the move: faster while it lasts, steered by the stick)
        pp.spinUntil = os.clock() + (CFG.PUPPET_SPIN_SECONDS or 3.5)
        pcall(function() n.CharacterMovement.MaxWalkSpeed = (pp.jog or 400) * (CFG.PUPPET_SPIN_SPEED or 1.8) end)
        OK.later(CFG.PUPPET_SPIN_SECONDS or 3.5, "puppetSpinStop" .. i, function() if valid(n) then pcall(function() n:StopSpin() end) end end)
        plog("P%d own attack: Silhouette's spin %s", i, okS and "started" or "not available")
        if state.toast then pcall(state.toast, "Own attack: " .. mv[1] .. (#moves > 1 and ("   (next: " .. moves[pp.mi % #moves + 1][1] .. ")") or ""), 3) end
        return
    end
    local tree = StaticFindObject(mv[2])
    if not valid(tree) then plog("own attack %s: its routine isn't loaded (start from the main menu)", mv[1]) return end
    -- who: the person under the crosshair, or the nearest one to where it points
    local target = state.wheelAimedNPC and state.wheelAimedNPC(pc, n, 8000) or nil
    if not valid(target) and state.aimHit then
        local at = state.aimHit(pc, n, 20000)
        local best, bd = nil, CFG.PUPPET_ATTACK_PICK or 900
        for _, m in ipairs(at and state.wheelNpcs and state.wheelNpcs() or {}) do
            local ml = valid(m) and OK.keyOf(m) ~= OK.keyOf(n) and locOf(m)
            if ml then local d = dist(ml, at); if d < bd then best, bd = m, d end end
        end
        target = best
    end
    if not valid(target) then
        -- (nobody there: at the spot you aim)
        target = select(1, aimThem(pp, pc, n))
        pp.aimTracked = true
        if not valid(target) then
            if state.toast then pcall(state.toast, "Own attack: nowhere to aim", 2) end
            return
        end
    end
    local c = nil
    pcall(function() c = n:GetController() end)
    if not valid(c) then plog("own attack: no AI controller") return end
    local okR = pcall(function() c:RunBehaviorTree(tree) end)
    pcall(function()
        local bb = state.bbOf(c)
        bb:SetValueAsObject(FName("AttackTarget"), target)
        bb:SetValueAsVector(FName("AttackTargetLocation"), target:K2_GetActorLocation())
        bb:SetValueAsObject(FName("SelfActor"), n)
        bb:SetValueAsBool(FName("PSS_ShouldGroundstomp"), true)
    end)
    pcall(function() n:SetCurrentTarget(target) end)
    -- (bosses: their move follows where you aim while it runs - Armquist's charge steered,
    -- Robo-Prez's attack swept - even when it started on a person)
    if isBoss(n) and CFG.PUPPET_BOSS_STEER ~= false then pp.aimTracked = true end
    pp.aiUntil = os.clock() + (CFG.PUPPET_ATTACK_TIME or 4)
    pp.aiName = mv[1]
    -- (a move tied to one of their guns: that gun fires for a moment too)
    if mv[3] then
        for gi, g in ipairs(pp.guns or {}) do
            if g.name:find(mv[3], 1, true) then pp.gi = gi; pp.burstUntil = os.clock() + (CFG.PUPPET_MOVE_BURST or 2.0) end
        end
    end
    plog("P%d own attack: %s at %s (%s)", i, mv[1], short(target), okR and "running" or "couldn't start")
    if state.toast then pcall(state.toast, "Own attack: " .. mv[1] .. (#moves > 1 and ("   (next: " .. moves[pp.mi % #moves + 1][1] .. ")") or ""), 3) end
end
local function start(i, p, pc, pawn, n)
    local h, r = sizeOf(n)
    -- (how this body moves: walking, flying, its speed; Silhouette's puppet didn't play her walk)
    pcall(function()
        local cm = n.CharacterMovement
        local ai = n.Mesh:GetAnimInstance()
        plog("P%d puppet body: moves by mode %s, top speed %.0f, animation %s", i, tostring(cm.MovementMode), cm.MaxWalkSpeed or -1, short(ai:GetClass()))
    end)
    -- (people move on the navigation mesh's own walking, which can't jump and snaps them along
    -- the paths: walking as a player does instead, and allowed to jump)
    local mode0 = nil
    if CFG.PUPPET_WALKING ~= false then
        pcall(function()
            local cm = n.CharacterMovement
            mode0 = cm.MovementMode
            if mode0 == 2 then cm:SetMovementMode(1, 0) end
            pcall(function() local np = cm.NavAgentProps; np.bCanJump = true; cm.NavAgentProps = np end)
            pcall(function() n.JumpMaxCount = 1 end)
            pcall(function() if (tonumber(cm.MaxStepHeight) or 0) < 45 then cm.MaxStepHeight = 45 end end)
        end)
    end
    local cam
    local okC, a = pcall(function() return OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.CameraActor"), locOf(n), { Pitch = 0, Yaw = 0, Roll = 0 }) end)
    if okC and valid(a) then cam = a else plog("couldn't make the camera") return false end
    pcall(function() cam.CameraComponent.bConstrainAspectRatio = false end)
    local yaw = 0
    pcall(function() yaw = pc.PlayerCameraManager:GetCameraRotation().Yaw end)
    local pp = { n = n, pawn = pawn, pc = pc, cam = cam, h = h, r = r, yaw = yaw, pitch = -12,
        guns = gunsOf(n), gi = 1, fake = {}, was = {}, stopAt = 0, hp = nil, mode0 = mode0 }
    -- their mind off, Crypto inside them; and their gun out (calm cops keep it holstered).
    -- They're on Crypto's side now (enemies go for them), and their AI's focus is cleared
    -- (alert, it kept turning them toward their old target)
    brain(n, false)
    stopTheirAnim(n)
    pcall(function() pp.meshRel = { l = n.Mesh:GetRelativeLocation(), r = n.Mesh:GetRelativeRotation() } end)
    if not (pp.meshRel and pp.meshRel.l and type(pp.meshRel.l.X) == "number") then
        pcall(function() pp.meshRel = { l = n.Mesh.RelativeLocation, r = n.Mesh.RelativeRotation } end)
    end
    -- (in a cop, soldier or agent: the others take you for one of their own until you shoot,
    -- attack or kick - then you're on Crypto's side and they turn on you)
    local nm0 = OK.nameOf(n)
    pp.cover = CFG.PUPPET_DISGUISE ~= false and (nm0:find("Enemy_Cop", 1, true) or nm0:find("Enemy_Soldier", 1, true) or nm0:find("Enemy_Majestic", 1, true)) and true or nil
    pcall(function() pp.faction0 = n.m_faction end)
    if not pp.cover then pcall(function() n.m_faction = pawn.m_faction end) end
    pcall(function() local c = n:GetController(); c:K2_ClearFocus() end)
    pcall(function() pp.ctrlYaw0 = n.bUseControllerRotationYaw; n.bUseControllerRotationYaw = false end)
    pcall(function() local em = equipOf(n); if em then em:RequestFirstWeaponEquipped(0, false) end end)
    pcall(function() pp.orient = n.CharacterMovement.bOrientRotationToMovement; n.CharacterMovement.bOrientRotationToMovement = true end)
    -- (taken in the middle of a fight: they stayed in their combat stance, turned to where
    -- their AI looked and aiming, and couldn't turn freely)
    pcall(function() pp.desired0 = n.CharacterMovement.bUseControllerDesiredRotation; n.CharacterMovement.bUseControllerDesiredRotation = false end)
    state.puppetCalm = state.puppetCalm or function(n2)
        pcall(function()
            local em = n2.m_pEquipmentManagerComponent
            for _, w in ipairs(em and em:GetCurrentWeapons() or {}) do
                local ww = w
                if type(w) == "userdata" and not valid(w) then pcall(function() ww = w:get() end) end
                if valid(ww) and ww.m_bIsAiming then pcall(function() ww:SetAiming(false, 0) end) end
            end
        end)
        pcall(function() if n2.CharacterMovement.bUseControllerDesiredRotation then n2.CharacterMovement.bUseControllerDesiredRotation = false end end)
    end
    pcall(state.puppetCalm, n)
    -- (some bodies turn very slowly or not at all on their own: a boss's turn rate is raised
    -- while driven, put back after)
    pcall(function()
        local rr = n.CharacterMovement.RotationRate
        pp.rotRate0 = { Pitch = rr.Pitch, Yaw = rr.Yaw, Roll = rr.Roll }
        if (rr.Yaw or 0) < (CFG.PUPPET_TURN_RATE or 360) then n.CharacterMovement.RotationRate = { Pitch = rr.Pitch, Yaw = CFG.PUPPET_TURN_RATE or 360, Roll = rr.Roll } end
    end)
    pcall(function() pawn:DisableInput(pc) end)
    pcall(function() pawn:SetActorHiddenInGame(true) end)
    pp.hiddenGuns = {}
    pcall(function()
        local em = equipOf(pawn)
        if not em then return end
        em.m_aWeaponList:ForEach(function(_, e)
            local w = e:get()
            if valid(w) then pcall(function() w:SetActorHiddenInGame(true) end); pp.hiddenGuns[#pp.hiddenGuns + 1] = w end
        end)
    end)
    pcall(function() pawn:SetActorEnableCollision(false) end)
    pcall(function() pawn.CharacterMovement:DisableMovement() end)
    pcall(function() pawn:K2_AttachToActor(n, FName("None"), 2, 2, 1, false) end)
    pcall(function() pc:SetViewTargetWithBlend(cam, 0.4, 0, 0, false) end)
    pcall(function() pp.hp = OK.healthRatio(pawn) end)
    -- their walk (AI pace) up to a jog; RB runs. Crypto's own HUD off while driving
    pcall(function() pp.walk0 = n.CharacterMovement.MaxWalkSpeed end)
    if type(pp.walk0) ~= "number" then pp.walk0 = 350 end
    pp.jog = math.max(pp.walk0, CFG.PUPPET_JOG or 380)
    pcall(function() n.CharacterMovement.MaxWalkSpeed = pp.jog end)
    if state.setHudHidden and CFG.PUPPET_HIDE_HUD ~= false then pcall(state.setHudHidden, i, true) end
    pp.xhs = {}
    for _, xh in ipairs(cryptoCrosshairs(pawn)) do
        local okV, v = pcall(function() return xh:GetVisibility() end)
        pp.xhs[#pp.xhs + 1] = { w = xh, vis = okV and v or 4 }
    end
    active[i] = pp
    pp.regunAt = os.clock() + 1.0
    if state.wheelArc then pcall(state.wheelArc, pawn, n, 0.6) end
    if state.wheelMark then pcall(state.wheelMark, n, "Puppet", 2) end
    local names = {}
    for _, g in ipairs(pp.guns) do names[#names + 1] = state.gunNice and state.gunNice(g.name) or g.name end
    plog("P%d took over %s (%.0f cm tall); guns: %s", i, OK.nameOf(n), h * 2, #names > 0 and table.concat(names, ", ") or "none")
    HUD.build(i, pp)
    if not HUD[i] and state.toast and i == 1 then pcall(state.toast, "Puppet: left stick walk, RT fire, X next gun, A jump, D-pad right stand up, B let go", 5) end
    return true
end

-- which body: the person you aim at, or a boss in front of you (they're big and far)
local function pick(pc, pawn)
    local me = locOf(pawn)
    local best, bestScore = nil, nil
    local fx, fy = 1, 0
    pcall(function()
        local rr = pc.PlayerCameraManager:GetCameraRotation()
        fx, fy = math.cos(math.rad(rr.Yaw)), math.sin(math.rad(rr.Yaw))
    end)
    if me and state.wheelNpcs then
        for _, n in ipairs(state.wheelNpcs()) do
            if valid(n) and OK.nameOf(n):find("Boss", 1, true) and not (state.deadChar and state.deadChar(n)) then
                local l = locOf(n)
                if l then
                    local d = dist(l, me)
                    local dx, dy = (l.X - me.X) / math.max(1, d), (l.Y - me.Y) / math.max(1, d)
                    if d < (CFG.PUPPET_BOSS_RANGE or 9000) and dx * fx + dy * fy > 0.75 and (not bestScore or d < bestScore) then best, bestScore = n, d end
                end
            end
        end
    end
    if best then return best end
    local n = state.wheelAimedNPC and state.wheelAimedNPC(pc, pawn, CFG.PUPPET_RANGE or 2500) or nil
    -- (people and animals only: an explosive crate was taken over once, a SAM site crashed
    -- the game; a body needs legs: the character movement)
    if n then
        local nm = OK.nameOf(n)
        if not (nm:find("BP_Character", 1, true) or nm:find("BP_Animal", 1, true)) then return nil end
        for _, bad in ipairs({ "SAM", "Turret", "Tank", "Vehicle", "Tesla", "Sentry", "Cannon", "Gun_", "Battery", "Generator" }) do
            if nm:find(bad, 1, true) then plog("not a body you can drive: %s", short(n)) return nil end
        end
        local okM, cm = pcall(function() return n.CharacterMovement end)
        if not (okM and cm and valid(cm)) then plog("not a body you can drive: %s", short(n)) return nil end
    end
    return n
end

CAST.puppet = function(i, p, pc, pawn, pressed)
    if not pressed then return end
    -- (build 353: L3 or R3 held - vehicles only: the one nearest your aim, driven by you)
    if state.vehiclePuppet and not active[i] and (OK.kbDown(pc, "Gamepad_LeftThumbstick") or OK.kbDown(pc, "Gamepad_RightThumbstick")) then
        local okV, took = pcall(state.vehiclePuppet, i, pc, pawn)
        if okV and took then return end
        if not okV then plog("P%d vehicle puppet failed: %s", i, tostring(took)) end
    end
    -- (a jet in the sky in front of you: you fly it - see the jets in overkill_fun.lua)
    if state.jetPuppet and not active[i] then
        local okJ, took = pcall(state.jetPuppet, i, p, pc, pawn)
        if okJ and took then return end
        if not okJ then plog("P%d jet puppet failed: %s", i, tostring(took)) end
    end
    if active[i] then
        -- BODY HOP: LT at someone else jumps straight into them (the body left wakes up
        -- confused); LT at nobody lets go as before
        local pp = active[i]
        local tgt = CFG.PUPPET_HOP ~= false and state.wheelAimedNPC and state.wheelAimedNPC(pc, pp.n, CFG.PUPPET_HOP_RANGE or 6000) or nil
        local okBody = valid(tgt) and OK.keyOf(tgt) ~= OK.keyOf(pp.n) and not (state.deadChar and state.deadChar(tgt))
        if okBody then pcall(function() okBody = valid(tgt.CharacterMovement) end) end
        for _, other in pairs(active) do if okBody and OK.keyOf(other.n) == OK.keyOf(tgt) then okBody = false end end
        if okBody then
            local old, ol, tl = pp.n, locOf(pp.n), locOf(tgt)
            stop(i, "hop")
            -- (the charge-up ripple loops for ever: each is switched off after a moment - they were
            -- left floating as blue orbs, more with every body taken)
            for _, at0 in ipairs({ ol or false, tl or false }) do
                if state.playFx and at0 then
                    local okF, fxc = pcall(state.playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtract_ripple_chargeUp.PFX_BrainExtract_ripple_chargeUp", at0, 1.0)
                    if okF and fxc then
                        OK.later(CFG.PUPPET_RIPPLE_SECONDS or 1.2, "puppetRipple" .. tostring(fxc), function()
                            pcall(function() fxc:DeactivateSystem() end)
                            pcall(function() fxc:K2_DestroyComponent(fxc) end)
                        end)
                    end
                end
            end
            -- (the one left behind: dazed for a moment)
            if valid(old) and state.wheelGoLimp and CFG.PUPPET_HOP_DAZE ~= false then pcall(state.wheelGoLimp, old) end
            start(i, p, pc, pawn, tgt)
            plog("P%d hopped from %s to %s", i, short(old), short(tgt))
            return
        end
        stop(i, "LT")
        return
    end
    local n = pick(pc, pawn)
    if not n then plog("P%d: nobody in front of you", i) return end
    for _, other in pairs(active) do if OK.keyOf(other.n) == OK.keyOf(n) then plog("P%d: someone already drives them", i) return end end
    if state.wheelSpend and not state.wheelSpend(p, CFG.PUPPET_COST or 2) then plog("P%d: not enough concentration", i) return end
    start(i, p, pc, pawn, n)
end

local last = os.clock()
state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "c_puppetgod", page = 10, label = "Puppet god mode (the body you take over stays at full health)", options = { "Off", "On" },
    get = function() return state.puppetGod or "Off" end, set = function(v) state.puppetGod = v; plog("puppet god mode %s", v) end }
OK.addTickJob("puppet", 0.0, function()
    local now = os.clock()
    local dt = math.min(0.1, now - last)
    last = now
    if not next(active) then return end
    for i, pp in pairs(active) do
        local n, pawn, pc = pp.n, pp.pawn, pp.pc
        if not (valid(n) and valid(pawn) and valid(pc)) then stop(i, "gone")
        elseif state.deadChar and state.deadChar(n) then
            -- RIDE IT TO THE END: Crypto bursts out where the body fell, and takes its brain
            -- (the game's brain-burst look and the DNA a brain is worth)
            local dl = locOf(n)
            local boss = isBoss(n)
            stop(i, "they died")
            if dl then
                pcall(function() pawn:K2_SetActorLocation({ X = dl.X, Y = dl.Y, Z = dl.Z + 120 }, false, {}, true) end)
                pcall(function() pawn:LaunchCharacter({ X = 0, Y = 0, Z = CFG.PUPPET_DEATH_POP or 700 }, true, true) end)
                if CFG.PUPPET_DEATH_BRAIN ~= false then
                    if state.playFx then pcall(state.playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtractPSI_Explode.PFX_BrainExtractPSI_Explode", { X = dl.X, Y = dl.Y, Z = dl.Z + 80 }, 1.0) end
                    local dna = boss and (CFG.PUPPET_BRAIN_DNA_BOSS or 250) or (CFG.PUPPET_BRAIN_DNA or 40)
                    pcall(function() local ps = pc.PlayerState; ps.m_iDNA = (ps.m_iDNA or 0) + dna end)
                    if state.toast then pcall(state.toast, string.format("Brain extracted  +%d DNA", dna), 2) end
                    plog("P%d rode it to the end: brain taken (+%d DNA)", i, dna)
                end
            end
        else
            local function edge(key)
                local d = down(pc, key)
                local e = d and not pp.was[key]
                pp.was[key] = d
                return e
            end
            if edge("Gamepad_FaceButton_Right") then stop(i, "B")
            else
                -- (puppet god mode: the body you're in stays at full health)
                if state.puppetGod == "On" and now >= (pp.godAt or 0) then
                    pp.godAt = now + 0.1
                    pcall(function() OK.setRatio(OK.stat(n, "m_pHealthStat"), 1.0) end)
                end
                HUD.update(i, pp, now)
                -- (their mind stays off; Crypto's own buttons stay off: the wheel turns them back on)
                if now >= pp.stopAt then
                    pp.stopAt = now + 0.25
                    -- (no target or focus held while you walk them: they turn the way you go)
                    if not pp.aiUntil then pcall(function() n:GetController():K2_ClearFocus() end); pcall(state.puppetCalm, n) end
                    -- (not while their own attack runs: stopping their mind every quarter second
                    -- cut the attack routine off before it got going)
                    if not pp.aiUntil then brain(n, false) end
                    if not (state.startPauseOn and state.startPauseOn(pc)) then pcall(function() pawn:DisableInput(pc) end) end
                end
                -- Crypto can't be hurt in there
                if pp.hp then pcall(function() OK.setRatio(OK.stat(pawn, "m_pHealthStat"), pp.hp) end) end
                -- camera
                local rx, ry = axis(pc, "Gamepad_RightX"), axis(pc, "Gamepad_RightY")
                if math.abs(rx) < 0.15 then rx = 0 end
                if math.abs(ry) < 0.15 then ry = 0 end
                pp.yaw = pp.yaw + rx * (CFG.PUPPET_TURN or 140) * dt
                pp.pitch = math.max(-60, math.min(35, pp.pitch - ry * (CFG.PUPPET_TILT or 90) * (CFG.PUPPET_INVERT and -1 or 1) * dt))
                local y, pt = math.rad(pp.yaw), math.rad(pp.pitch)
                -- (their size changed while driven: the camera measures them again)
                if now >= (pp.sizeAt or 0) then
                    pp.sizeAt = now + 1
                    local sc = 1
                    pcall(function() sc = n:GetActorScale3D().Z end)
                    if pp.scl == nil then pp.scl = sc
                    elseif type(sc) == "number" and math.abs(sc - pp.scl) > 0.01 then
                        pp.scl = sc
                        local okS, h2, r2 = pcall(sizeOf, n)
                        if okS and h2 then pp.h, pp.r = h2, r2 end
                    end
                end
                local c = locOf(n)
                if c then
                    local back = (CFG.PUPPET_CAM_BACK or 420) + pp.h * (CFG.PUPPET_CAM_SCALE or 3.2)
                    -- over the right shoulder and above the head: the crosshair (above the
                    -- middle of the screen) looks past them, not into their back
                    -- (from their feet, where their body model stands, not their capsule's middle:
                    -- a boss's capsule sits low, and the camera was down at Robo-Prez's legs)
                    local mid = c.Z
                    if isBoss(n) and CFG.PUPPET_CAM_BONES ~= false then
                        -- (once: which bone is their middle, then followed each frame)
                        if pp.camBone == nil then
                            pp.camBone = false
                            for _, b in ipairs({ "pelvis", "Pelvis", "spine_01", "Spine", "spine_02", "hips", "Hips", "root" }) do
                                local okB, l = pcall(function() return n.Mesh:GetSocketLocation(FName(b)) end)
                                if okB and l and (l.X ~= 0 or l.Y ~= 0) and n.Mesh:DoesSocketExist(FName(b)) then pp.camBone = b break end
                            end
                            plog("camera centre for %s: %s", short(n:GetClass()), tostring(pp.camBone or "its capsule"))
                        end
                        if pp.camBone then pcall(function()
                            local l = n.Mesh:GetSocketLocation(FName(pp.camBone))
                            if pp.camBone == "root" then l = { X = l.X, Y = l.Y, Z = l.Z + pp.h } end
                            c = { X = l.X, Y = l.Y, Z = l.Z }
                            mid = l.Z
                        end) end
                    end
                    local high = CFG.PUPPET_CAM_HIGH or 1.35
                    if isBoss(n) and not pp.camBone and CFG.PUPPET_CAM_BOUNDS ~= false then
                        pcall(function()
                            local o, e, rad = {}, {}, {}
                            StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetComponentBounds(n.Mesh, o, e, rad)
                            if type(o.X) == "number" and type(e.Z) == "number" and e.Z > 50 and e.Z < 3000 then
                                c = { X = o.X, Y = o.Y, Z = o.Z }
                                mid = o.Z
                                high = CFG.PUPPET_BOSS_CAM_HIGH or 0.7
                                back = (CFG.PUPPET_CAM_BACK or 420) + (CFG.PUPPET_BOSS_CAM_EXTRA or 300) + pp.h * (CFG.PUPPET_BOSS_CAM_SCALE or 2.6)
                                if not pp.boundsLogged then pp.boundsLogged = true; plog("camera centre for %s: its body's bounds (%.0f cm up from its capsule)", short(n:GetClass()), o.Z - (locOf(n) or o).Z) end
                            end
                        end)
                    end
                    local tz = mid + pp.h * high
                    local side = pp.r + (CFG.PUPPET_CAM_SIDE or 70)
                    local sx, sy = -math.sin(y) * side, math.cos(y) * side
                    local camL = { X = c.X + sx - math.cos(pt) * math.cos(y) * back, Y = c.Y + sy - math.cos(pt) * math.sin(y) * back, Z = tz - math.sin(pt) * back }
                    pcall(function() pp.cam:K2_SetActorLocation(camL, false, {}, true) end)
                    pcall(function() pp.cam:K2_SetActorRotation({ Pitch = pp.pitch, Yaw = pp.yaw, Roll = 0 }, false) end)
                    -- keep the view ours (the game hands it back after some events)
                    if now >= (pp.viewAt or 0) then
                        pp.viewAt = now + 1.0
                        pcall(function() local vt = pc:GetViewTarget(); if not (valid(vt) and OK.keyOf(vt) == OK.keyOf(pp.cam)) then pc:SetViewTargetWithBlend(pp.cam, 0, 0, 0, false) end end)
                    end
                end
                -- where the shots go: the mod's own reticle there (the game's is hidden)
                for _, x in ipairs(pp.xhs or {}) do if valid(x.w) then pcall(function() if x.w:IsVisible() then x.w:SetVisibility(2) end end) end end
                if state.aimHit and state.texMarkerAt then
                    local at, d2 = state.aimHit(pc, n, 20000)
                    local cl = locOf(pp.cam)
                    if not at and d2 and cl then at = { X = cl.X + d2.X * 8000, Y = cl.Y + d2.Y * 8000, Z = cl.Z + d2.Z * 8000 } end
                    if at then
                        -- (prototype crosshair 12 in the NumPad - viewer)
                        pcall(state.texMarkerAt, "puppetAim" .. i, pc, CFG.PUPPET_RETICLE or "PLACEHOLDER_Crosshair_DeathRay",
                            at, CFG.PUPPET_RETICLE_SIZE or 56, nil)
                    end
                end
                -- walking, the way the camera faces
                -- run: L3 (click: run on, until the stick is let go) - RB is Crypto's PK now.
                -- A body with a move of its own on L3 runs with the stick pushed all the way.
                local running = false
                do
                    local l3Move, mv = false, movesFor(n) or {}
                    for mi, k in ipairs(moveKeysFor(n)) do if k[1] == "Gamepad_LeftThumbstick" and mv[mi] then l3Move = true end end
                    local sx, sy = axis(pc, "Gamepad_LeftX"), axis(pc, "Gamepad_LeftY")
                    local smag = math.sqrt(sx * sx + sy * sy)
                    if CFG.PUPPET_RUN_KEY == "RB" then running = down(pc, "Gamepad_RightShoulder")
                    elseif l3Move then running = smag > 0.95
                    else
                        local l3 = down(pc, "Gamepad_LeftThumbstick")
                        if l3 and not pp.l3RunWas then pp.runToggle = not pp.runToggle end
                        pp.l3RunWas = l3
                        if smag < 0.2 then pp.runToggle = false end
                        running = pp.runToggle == true
                    end
                end
                if running ~= pp.running then
                    pp.running = running
                    pcall(function() n.CharacterMovement.MaxWalkSpeed = running and pp.jog * (CFG.PUPPET_RUN or 2.2) or pp.jog end)
                end
                local lx, ly = axis(pc, "Gamepad_LeftX"), axis(pc, "Gamepad_LeftY")
                local mag = math.min(1, math.sqrt(lx * lx + ly * ly))
                -- (their old act can start again from their animation: stopped while they move)
                if not pp.aiUntil and (mag > 0.18 or down(pc, "Gamepad_RightTrigger")) and now >= (pp.animStopAt or 0) then
                    pp.animStopAt = now + 0.5
                    stopTheirAnim(n)
                end
                -- their own attacks, each on its own button (another press starts another one)
                do
                    local moves = movesFor(n) or {}
                    for mi, k in ipairs(moveKeysFor(n)) do
                        if edge(k[1]) and moves[mi] then pcall(ownAttack, i, pp, pc, n, mi) end
                    end
                end
                -- (the move follows your aim while it runs)
                if pp.aiUntil and pp.aimTracked and now >= (pp.trackAt or 0) then
                    pp.trackAt = now + 0.1
                    pcall(aimThem, pp, pc, n)
                end
                if pp.spinUntil and now >= pp.spinUntil then
                    pp.spinUntil = nil
                    pcall(function() n.CharacterMovement.MaxWalkSpeed = pp.jog end)
                end
                if pp.aiUntil and now >= pp.aiUntil then
                    pp.aimTracked = nil
                    pp.aiUntil = nil
                    brain(n, false)
                    -- (their focus let go too: Armquist stayed facing his last target and
                    -- couldn't be turned)
                    pcall(function() local c = n:GetController(); c:StopMovement(); c:K2_ClearFocus() end)
                    pcall(function() n:SetCurrentTarget(nil) end)
                    pcall(function() state.bbOf(n:GetController()):ClearValue(FName("AttackTarget")) end)
                    -- (their own attack can leave its pace and turning behind: Armquist's charge
                    -- left him very fast and slow to turn) back to the puppet's own
                    pp.running = nil
                    pcall(function() n.CharacterMovement.MaxWalkSpeed = pp.jog end)
                    pcall(function()
                        local rr = n.CharacterMovement.RotationRate
                        if (rr.Yaw or 0) < (CFG.PUPPET_TURN_RATE or 360) then n.CharacterMovement.RotationRate = { Pitch = rr.Pitch, Yaw = CFG.PUPPET_TURN_RATE or 360, Roll = rr.Roll } end
                    end)
                    pcall(function() n.CharacterMovement.bOrientRotationToMovement = true end)
                end
                -- (and checked every second: a routine can change them mid-walk)
                -- (not firing, not attacking: nobody to go for - their old wish to find Crypto
                    -- kept turning them and holding them up)
                if not pp.aiUntil and not pp.cruise and not down(pc, "Gamepad_RightTrigger") and now >= (pp.calmAt or 0) then
                    pp.calmAt = now + 0.5
                    pcall(function() n:GetController():K2_ClearFocus() end)
                    pcall(function() n:SetCurrentTarget(nil) end)
                    pcall(function() state.bbOf(n:GetController()):ClearValue(FName("AttackTarget")) end)
                end
                if not pp.aiUntil and not pp.cruise and now >= (pp.paceAt or 0) then
                    pp.paceAt = now + 1
                    pcall(function()
                        local want = pp.running and pp.jog * (CFG.PUPPET_RUN or 2.2) or pp.jog
                        if math.abs((n.CharacterMovement.MaxWalkSpeed or want) - want) > 5 then n.CharacterMovement.MaxWalkSpeed = want end
                    end)
                end
                if pp.aiUntil and CFG.PUPPET_MOVE_IN_ATTACK == false then mag = 0 end
                if pp.cruise then mag = 0 end
                if mag > 0.18 then
                    local fx, fy = math.cos(y), math.sin(y)
                    local wx, wy = fx * ly - fy * lx, fy * ly + fx * lx
                    local wl = math.max(0.001, math.sqrt(wx * wx + wy * wy))
                    pcall(function() n:AddMovementInput({ X = wx / wl, Y = wy / wl, Z = 0 }, mag, true) end)
                    if not down(pc, "Gamepad_RightTrigger") then pcall(function()
                        local r = n:K2_GetActorRotation()
                        local want = math.deg(math.atan(wy, wx))
                        local d = (want - r.Yaw + 540) % 360 - 180
                        local step = math.max(-1, math.min(1, d / 30)) * (CFG.PUPPET_TURN_SPEED or 240) * dt
                        if math.abs(d) < math.abs(step) then step = d end
                        n:K2_SetActorRotation({ Pitch = 0, Yaw = r.Yaw + step, Roll = 0 }, false)
                    end) end
                end
                -- A: a jump (with the way they're going)
                -- D-pad right: back on their feet (from a ragdoll)
                if edge("Gamepad_DPad_Right") then standUp(n, pp) end
                -- (a boss's jump is its own leap; launching one knocked it over)
                local leaper = isBoss(n) and OK.nameOf(n):find("Armquist", 1, true) ~= nil
                local dodger = isBoss(n) and OK.nameOf(n):find("Silhouette", 1, true) ~= nil and CFG.PUPPET_SILHOUETTE_EVADE ~= false
                if dodger and edge("Gamepad_FaceButton_Bottom") then
                    -- Silhouette: her own leap (the evade she does in her fight), toward where
                    -- the stick points, or ahead of her
                    local at = locOf(n)
                    local fx, fy = 0, 0
                    pcall(function() local v = n.CharacterMovement.Velocity; fx, fy = v.X or 0, v.Y or 0 end)
                    local len = math.sqrt(fx * fx + fy * fy)
                    if len < 50 then pcall(function() local f = n:GetActorForwardVector(); fx, fy, len = f.X, f.Y, 1 end) end
                    local far = CFG.PUPPET_EVADE_DIST or 900
                    local okE = at and pcall(function() n:BeginBossAction_Evasion({ X = at.X + fx / len * far, Y = at.Y + fy / len * far, Z = at.Z }) end)
                    plog("Silhouette leap %s", okE and "asked for" or "not available")
                    if not okE then pcall(function() n:LaunchCharacter({ X = fx / math.max(len, 1) * 600, Y = fy / math.max(len, 1) * 600, Z = 700 }, false, true) end) end
                    pp.jumpAt = now
                elseif leaper and edge("Gamepad_FaceButton_Bottom") then
                    local okL = pcall(function() n.Mesh:GetAnimInstance():G2ABossLeapAction() end)
                    plog("boss leap %s", okL and "asked for" or "not available")
                elseif not isBoss(n) and CFG.PUPPET_JUMP_MODE ~= "game" and not pp.hop and edge("Gamepad_FaceButton_Bottom") then
                    -- people: Holobob's own jump animation, and the mod carries them up and down
                    -- in an arc (flying, not falling: every fall, the game's jump or a hop, ended
                    -- with the game knocking them over into a ragdoll)
                    local l0 = locOf(n)
                    if l0 then
                        local moving = false
                        pcall(function() local v = n.CharacterMovement.Velocity; moving = (v.X * v.X + v.Y * v.Y) > 90000 end)
                        local seqP = moving and "/Game/Animation/Characters/_human_animations/male/holobob/M_holobob_run_jump_front.M_holobob_run_jump_front"
                            or "/Game/Animation/Characters/_human_animations/male/holobob/M_holobob_jump_in_place.M_holobob_jump_in_place"
                        local seq = StaticFindObject(seqP)
                        local played = false
                        -- (only on a body with the same skeleton: a male animation on a female body
                        -- crashed the game before)
                        local fits = false
                        pcall(function()
                            local sk1, sk2 = n.Mesh.SkeletalMesh.Skeleton, seq:GetSkeleton()
                            fits = valid(sk1) and valid(sk2) and OK.keyOf(sk1) == OK.keyOf(sk2)
                        end)
                        if valid(seq) and fits then
                            played = pcall(function() n.Mesh:GetAnimInstance():PlaySlotAnimationAsDynamicMontage(seq, FName("DefaultSlot"), 0.1, 0.2, 1.0, 1, -1.0, 0.0) end)
                        end
                        pcall(function() pp.hopMode = n.CharacterMovement.MovementMode end)
                        pcall(function() n.CharacterMovement:SetMovementMode(5, 0) end)
                        pp.hop = { t0 = now, z0 = l0.Z, H = CFG.PUPPET_HOP_HEIGHT or 120, T = CFG.PUPPET_HOP_TIME or 0.7 }
                        if not state.puppetHopLogged then state.puppetHopLogged = true; plog("puppet jump: Holobob's jump (%s), carried in an arc", played and "animation on" or (valid(seq) and "animation didn't play" or "animation not loaded")) end
                    end
                    pp.jumpAt = now
                elseif not pp.hop and edge("Gamepad_FaceButton_Bottom") then
                    -- people: a real jump (the character's own, as Holobob's), not a launch:
                    -- launched, a person was knocked over
                    local okJ = false
                    if CFG.PUPPET_REAL_JUMP ~= false then
                        okJ = pcall(function()
                            -- (on the paths' own walking they can't jump at all: plain walking first)
                            if not isBoss(n) then pcall(function() n.CharacterMovement:SetMovementMode(1, 0) end) end
                            n.CharacterMovement.JumpZVelocity = isBoss(n) and (CFG.PUPPET_JUMP_BOSS or 700) or (CFG.PUPPET_JUMP_PERSON or 520)
                            n:Jump()
                        end)
                        if okJ then OK.later(0.25, "puppetJumpStop" .. i, function() if valid(n) then pcall(function() n:StopJumping() end) end end) end
                        -- (did they leave the ground? people on the paths' own walking couldn't
                        -- jump at all: then a gentle hop, no harder than a jump)
                        if okJ and not isBoss(n) then
                            local nn = n
                            OK.later(0.12, "puppetJumpCheck" .. i, function()
                                if not valid(nn) then return end
                                local up = 0
                                pcall(function() up = nn.CharacterMovement.Velocity.Z or 0 end)
                                if up < 50 then
                                    -- (lifted by setting their speed upward and letting them fall -
                                    -- a launch makes the game knock a person over, the ragdoll hop)
                                    local v = { X = 0, Y = 0, Z = 0 }
                                    pcall(function() v = nn.CharacterMovement.Velocity end)
                                    pcall(function() nn.CharacterMovement:SetMovementMode(3, 0) end)
                                    pcall(function() nn.CharacterMovement.Velocity = { X = v.X or 0, Y = v.Y or 0, Z = CFG.PUPPET_HOP or 480 } end)
                                    if not state.puppetHopLogged then state.puppetHopLogged = true; plog("puppet jump: the body's own jump didn't lift them; a hop instead") end
                                end
                            end)
                        end
                    end
                    if not okJ and not isBoss(n) then
                        local v = { X = 0, Y = 0, Z = 0 }
                        pcall(function() v = n.CharacterMovement.Velocity end)
                        pcall(function() n.CharacterMovement:SetMovementMode(3, 0) end)
                        pcall(function() n.CharacterMovement.Velocity = { X = v.X or 0, Y = v.Y or 0, Z = CFG.PUPPET_HOP or 480 } end)
                    end
                    pp.jumpAt = now
                end
                -- the jump's arc
                if pp.hop then
                    local hp = pp.hop
                    local t = (now - hp.t0) / hp.T
                    local l = locOf(n)
                    if t >= 1 or not l then
                        pp.hop = nil
                        pcall(function() n.CharacterMovement:SetMovementMode((pp.hopMode == 2) and 2 or 1, 0) end)
                    else
                        local z = hp.z0 + 4 * hp.H * t * (1 - t)
                        pcall(function() n:K2_SetActorLocation({ X = l.X, Y = l.Y, Z = math.max(z, l.Z - 40) }, true, {}, false) end)
                        pcall(function() local v = n.CharacterMovement.Velocity; n.CharacterMovement.Velocity = { X = v.X, Y = v.Y, Z = 0 } end)
                    end
                end
                -- a person left lying (a fall, a hit): back up by themselves after a moment
                if state.wIsLimp and CFG.PUPPET_AUTO_STAND_ON ~= false and not (state.deadChar and state.deadChar(n)) then
                    local limp = false
                    pcall(function() limp = state.wIsLimp(n) end)
                    if limp then
                        pp.limpSince = pp.limpSince or now
                        if now - pp.limpSince > (CFG.PUPPET_AUTO_STAND or 3.0) and now - (pp.standTried or 0) > 2 then
                            pp.standTried = now
                            standUp(n, pp)
                        end
                    else pp.limpSince = nil end
                end
                -- Y: ragdoll on purpose; they get back up by themselves
                -- Y held (0.6 s): CRUISE CONTROL - they do their own fighting routine against
                -- your enemies until you hold Y again; a tap of Y is still the ragdoll
                local yOn = down(pc, "Gamepad_FaceButton_Top")
                if yOn and not pp.yWas then pp.yAt, pp.yDone = now, false end
                if yOn and not pp.yDone and pp.yAt and now - pp.yAt >= (CFG.PUPPET_CRUISE_HOLD or 0.6) then
                    pp.yDone = true
                    pp.cruise = not pp.cruise
                    if pp.cruise then
                        pp.aiUntil = nil
                        -- (their own fighting routine just stood there - the people you're after
                        -- are on their own side: the mod drives them instead. CFG.PUPPET_CRUISE_AI
                        -- = true: their routine as before)
                        if CFG.PUPPET_CRUISE_AI == true then brain(n, true) end
                        pp.cruiseAt, pp.cruiseTarget = 0, nil
                    else
                        brain(n, false)
                        pcall(function() local c = n:GetController(); c:StopMovement(); c:K2_ClearFocus() end)
                        pcall(function() n:SetCurrentTarget(nil) end)
                        pcall(function() n.CharacterMovement.MaxWalkSpeed = pp.jog end)
                        pcall(function() n.CharacterMovement.bOrientRotationToMovement = true end)
                    end
                    plog("P%d cruise control %s", i, pp.cruise and "on" or "off")
                    if state.toast then pcall(state.toast, pp.cruise and "Cruise control: they fight your enemies on their own (hold Y to take back over)" or "Cruise control off: you're driving again", 2.5) end
                end
                local yTap = (not yOn) and pp.yWas and not pp.yDone
                pp.yWas = yOn
                -- (cruising: their target is the nearest of your enemies, picked again every 2 s)
                if pp.cruise and (now >= (pp.cruiseAt or 0) or not valid(pp.cruiseTarget) or (state.deadChar and state.deadChar(pp.cruiseTarget))) then
                    pp.cruiseAt = now + 2
                    pp.cruiseTarget = nil
                    local me = locOf(n)
                    local best, bd = nil, (CFG.PUPPET_CRUISE_RANGE or 6000) ^ 2
                    for _, m in ipairs(me and state.wheelNpcs and state.wheelNpcs() or {}) do
                        local k = valid(m) and OK.keyOf(m)
                        if k and k ~= OK.keyOf(n) and not (state.guards and state.guards[k]) and not (state.deadChar and state.deadChar(m)) then
                            local nm = OK.nameOf(m)
                            if nm:find("Enemy_", 1, true) or nm:find("Boss", 1, true) then
                                local ml = locOf(m)
                                local dd = ml and ((ml.X - me.X) ^ 2 + (ml.Y - me.Y) ^ 2 + (ml.Z - me.Z) ^ 2)
                                if dd and dd < bd then best, bd = m, dd end
                            end
                        end
                    end
                    if valid(best) then
                        pcall(function()
                            local bb = state.bbOf(n:GetController())
                            bb:SetValueAsObject(FName("AttackTarget"), best)
                            bb:SetValueAsVector(FName("AttackTargetLocation"), best:K2_GetActorLocation())
                            bb:SetValueAsObject(FName("SelfActor"), n)
                        end)
                        pcall(function() n:SetCurrentTarget(best) end)
                        pp.cruiseTarget = best
                        if pp.cruiseLast ~= OK.keyOf(best) then pp.cruiseLast = OK.keyOf(best); plog("P%d cruising: after %s", i, short(best)) end
                    end
                end
                -- cruising: walk to within range of the target, face it and fire their gun at it
                if pp.cruise and CFG.PUPPET_CRUISE_AI ~= true and valid(pp.cruiseTarget) then
                    local t, me = pp.cruiseTarget, locOf(n)
                    local tl = locOf(t)
                    if me and tl then
                        local dx, dy = tl.X - me.X, tl.Y - me.Y
                        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                        local keep = CFG.PUPPET_CRUISE_KEEP or 1100
                        if d > keep then pcall(function() n:AddMovementInput({ X = dx / d, Y = dy / d, Z = 0 }, 1.0, true) end) end
                        pcall(function()
                            local r = n:K2_GetActorRotation()
                            local want = math.deg(math.atan(dy, dx))
                            local dyaw = ((want - r.Yaw + 540) % 360) - 180
                            n:K2_SetActorRotation({ Pitch = 0, Yaw = r.Yaw + dyaw * math.min(1, dt * 8), Roll = 0 }, false)
                        end)
                        local g = pp.guns and pp.guns[pp.gi]
                        if g and state.shootAt and d < (CFG.PUPPET_CRUISE_FIRE_RANGE or 4000) and now >= (pp.cruiseShotAt or 0) then
                            pp.cruiseShotAt = now + (CFG.PUPPET_CRUISE_GAP or 0.45) + math.random() * 0.4
                            local from = { X = me.X + dx / d * ((pp.r or 40) + 60), Y = me.Y + dy / d * ((pp.r or 40) + 60), Z = me.Z + 50 }
                            local okS, fired = pcall(state.shootAt, g.name, from, { X = tl.X, Y = tl.Y, Z = tl.Z + 30 }, isBoss(n) and n or pawn, g.actor, t)
                            if okS and fired and valid(g.actor) then pcall(function() g.actor:OnWeaponFire(FName(CFG.PUPPET_MUZZLE or "Muzzle")) end) end
                            if not pp.cruiseShotLogged then pp.cruiseShotLogged = true; plog("P%d cruising: firing %s at them (%s)", i, g.name, okS and (fired and "shot out" or "nothing came out") or tostring(fired)) end
                        end
                    end
                end
                if yTap and state.wheelGoLimp then
                    pcall(state.wheelGoLimp, n)
                    pp.limpSince = now   -- (time to lie there before getting up)
                    local yy = y
                    OK.later(0.2, "puppetRagdoll" .. i, function()
                        if not valid(n) then return end
                        local limp = state.wIsLimp and state.wIsLimp(n)
                        if not limp then
                            pcall(function() n.CharacterMovement:DisableMovement() end)
                            pcall(function() n.Mesh:SetCollisionProfileName(FName("Ragdoll")) end)
                            pcall(function() n.Mesh:SetAllBodiesSimulatePhysics(true) end)
                            pcall(function() n.Mesh:SetSimulatePhysics(true) end)
                            pcall(function() n.Mesh:WakeAllRigidBodies() end)
                        end
                        pcall(function() n.Mesh:SetAllPhysicsLinearVelocity({ X = math.cos(yy) * 300, Y = math.sin(yy) * 300, Z = 250 }, false) end)
                        plog("P%d ragdoll: %s", i, limp and "the game's own" or ((state.wIsLimp and state.wIsLimp(n)) and "physics switched on" or "wouldn't go limp"))
                    end)
                end
                -- D-pad down: a mech stomps; in the air, a ground slam; on foot, a kick
                -- (people's shove taken off: only bosses and power suits have one)
                if edge("Gamepad_DPad_Down") and c and (CFG.PUPPET_HUMAN_SHOVE == true or isBoss(n) or OK.nameOf(n):find("PowerSuit", 1, true)) then
                    pp.kickedAt = now
                    local falling = false
                    pcall(function() falling = n.CharacterMovement:IsFalling() end)
                    local stomper = pcall(function() return n.OnStompAttackStarted end) and OK.nameOf(n):find("PowerSuit") ~= nil
                    local function shove(radius, power, lift, boom)
                        local hit = 0
                        for _, m in ipairs(state.wheelNpcs and state.wheelNpcs() or {}) do
                            local ml = valid(m) and OK.keyOf(m) ~= OK.keyOf(n) and OK.keyOf(m) ~= OK.keyOf(pawn) and locOf(m)
                            if ml then
                                local dx, dy = ml.X - c.X, ml.Y - c.Y
                                local d = math.sqrt(dx * dx + dy * dy)
                                local inFront = radius < 400 and ((dx * math.cos(y) + dy * math.sin(y)) / math.max(1, d) > 0.3) or radius >= 400
                                if d < pp.r + radius and inFront and state.wheelFling then
                                    local k = power * (1.2 - d / (pp.r + radius))
                                    pcall(state.wheelFling, m, { X = dx / math.max(1, d) * k, Y = dy / math.max(1, d) * k, Z = lift }, false)
                                    hit = hit + 1
                                end
                            end
                        end
                        if boom and state.wheelBoom then pcall(state.wheelBoom, { X = c.X, Y = c.Y, Z = c.Z - pp.h * 0.8 }, pawn) end
                        return hit
                    end
                    if stomper then
                        pcall(function() n:OnStompAttackStarted(0.6, math.random() < 0.5) end)
                        OK.later(0.35, "puppetStomp" .. i, function() if valid(n) then c = locOf(n) or c; plog("P%d stomp: %d thrown", i, shove(CFG.PUPPET_STOMP_RADIUS or 650, 1500, 700, true)) end end)
                    elseif falling then
                        -- slam: straight down, then a ring of people thrown on landing
                        pcall(function() n:LaunchCharacter({ X = 0, Y = 0, Z = -2600 }, true, true) end)
                        pp.slam = true
                    else
                        -- (people have no kick or punch of their own in this game, so it showed
                        -- nothing: their arm-swing - the grenade throw - plays as a shove)
                        local anim = nil
                        for _, ap in ipairs(CFG.PUPPET_SHOVE_ANIMS or {
                            OK.nameOf(n):find("Majestic", 1, true) and "/Game/Animation/Characters/_human_animations/male/majestic_agent/Other/M_majestic_agent_throw_grenade.M_majestic_agent_throw_grenade" or "",
                            "/Game/Animation/Characters/_human_animations/male/rifle_01/M_rifle_aim_throw_grenade.M_rifle_aim_throw_grenade",
                            "/Game/Animation/Characters/Army_power_suit/Other/army_power_suit_aim_melee_close_R.army_power_suit_aim_melee_close_R" }) do
                            if not anim and ap ~= "" then local a2 = StaticFindObject(ap); if valid(a2) then anim = a2 end end
                        end
                        local okA = anim and pcall(function() n.Mesh:GetAnimInstance():PlaySlotAnimationAsDynamicMontage(anim, FName("DefaultSlot"), 0.08, 0.15, CFG.PUPPET_SHOVE_RATE or 1.5, 1, -1, 0) end)
                        local cc = c
                        OK.later(0.2, "puppetShove" .. i, function()
                            if not valid(n) then return end
                            c = locOf(n) or cc
                            plog("P%d shove (%s): %d sent flying", i, okA and "arm swing" or "no animation loaded", shove(CFG.PUPPET_KICK_REACH or 260, 1500, 500, false))
                        end)
                    end
                end
                if pp.slam then
                    local falling = true
                    pcall(function() falling = n.CharacterMovement:IsFalling() end)
                    if not falling then
                        pp.slam = nil
                        c = locOf(n) or c
                        local cnt = 0
                        for _, m in ipairs(state.wheelNpcs and state.wheelNpcs() or {}) do
                            local ml = valid(m) and OK.keyOf(m) ~= OK.keyOf(n) and locOf(m)
                            if ml and dist(ml, c) < pp.r + (CFG.PUPPET_SLAM_RADIUS or 500) and state.wheelFling then
                                local dx, dy = ml.X - c.X, ml.Y - c.Y
                                local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                                pcall(state.wheelFling, m, { X = dx / d * 1100, Y = dy / d * 1100, Z = 650 }, false)
                                cnt = cnt + 1
                            end
                        end
                        if state.wheelBoom then pcall(state.wheelBoom, { X = c.X, Y = c.Y, Z = c.Z - pp.h * 0.8 }, pawn) end
                        plog("P%d slam: %d thrown", i, cnt)
                    end
                end
                -- D-pad up: an army grenade, for the ones who carry them (when the mod knows that gun)
                if canGrenade(n) and edge("Gamepad_DPad_Up") and state.gunFire and state.npcGuns and state.npcGuns["BP_Weapon_Grenade"] then
                    pp.nade = pp.nade or {}
                    pcall(state.gunFire, "BP_Weapon_Grenade", i, pp.nade, pc, pawn, false, true,
                        { aimPawn = n, origin = n, clear = pp.r + 120, owner = pawn })
                    OK.later(0.1, "puppetNade" .. i, function() pcall(state.gunFire, "BP_Weapon_Grenade", i, pp.nade, pc, pawn, false, false, { aimPawn = n, origin = n, clear = pp.r + 120, owner = pawn }) end)
                end
                -- guns (read again a second in: the gun they just drew)
                if pp.regunAt and now >= pp.regunAt then
                    pp.regunAt = nil
                    local g2 = gunsOf(n)
                    if #g2 > 0 then pp.guns = g2; pp.gi = math.min(pp.gi, #g2) end
                end
                -- X: the next of their guns, then their own attacks (RT uses whichever is picked)
                local mvList = (CFG.PUPPET_CYCLE_MOVES ~= false) and (movesFor(n) or {}) or {}
                local total = #pp.guns + #mvList
                -- X held (0.6 s): they say something, in their own voice (a tap is still the
                -- next gun / attack, on letting go)
                local xOn = down(pc, "Gamepad_FaceButton_Left")
                if xOn and not pp.xWas then pp.xAt, pp.xTalked = now, false end
                if xOn and not pp.xTalked and pp.xAt and now - pp.xAt >= (CFG.PUPPET_TALK_HOLD or 0.6) then
                    pp.xTalked = true
                    pcall(function()
                        VOCLS = VOCLS or StaticFindObject("/Script/BFGCore.BFGActorComponent_NPCBehaviorVO")
                        local vo = n:GetComponentByClass(VOCLS)
                        local lines = { "OnPlayerBumped", "OnRanInFireline", "OnEvade", "OnSawPlayerDisguise" }
                        pp.talkN = (pp.talkN or 0) % #lines + 1
                        local fn = lines[pp.talkN]
                        local okT = pcall(function() vo[fn](vo) end)
                        plog("P%d talks (%s: %s)", i, fn, okT and "said" or "no line")
                    end)
                end
                local xTap = (not xOn) and pp.xWas and not pp.xTalked
                pp.xWas = xOn
                pp.was["Gamepad_FaceButton_Left"] = xOn
                if total > 1 and xTap then
                    pp.sel = ((pp.sel or pp.gi) % total) + 1
                    if pp.sel <= #pp.guns then
                        pp.gi, pp.selMove = pp.sel, nil
                        local nm = state.gunNice and state.gunNice(pp.guns[pp.gi].name) or pp.guns[pp.gi].name
                        plog("P%d: %s", i, nm)
                        if state.toast then pcall(state.toast, "RT: " .. nm, 1.5) end
                    else
                        pp.selMove = pp.sel - #pp.guns
                        if state.toast then pcall(state.toast, "RT: " .. tostring(mvList[pp.selMove] and mvList[pp.selMove][1] or "their attack"), 1.5) end
                    end
                end
                if pp.selMove and edge("Gamepad_RightTrigger") then pcall(ownAttack, i, pp, pc, n, pp.selMove) end
                local g = pp.guns[pp.gi]
                if pp.selMove and not (pp.burstUntil and now < pp.burstUntil) then g = nil end
                local p = state.wheelP and state.wheelP[i]
                local rtHeld = (down(pc, "Gamepad_RightTrigger") or (pp.burstUntil ~= nil and now < pp.burstUntil)) and not pp.cruise
                -- Crypto's own guns stay hidden all the while (the game kept showing them again)
                if now >= (pp.rehideAt or 0) then
                    pp.rehideAt = now + 0.2
                    pcall(function()
                        local em = equipOf(pawn)
                        for _, f in ipairs({ "m_aWeaponList", "m_apCurrentlyEquipWeapons" }) do
                            pcall(function() em[f]:ForEach(function(_, e)
                                local w = e:get()
                                if valid(w) then
                                    pcall(function() if not w.bHidden then w:SetActorHiddenInGame(true) end end)
                                    local k = OK.keyOf(w); pp.hidSeen = pp.hidSeen or {}
                                    if not pp.hidSeen[k] then pp.hidSeen[k] = true; pp.hiddenGuns[#pp.hiddenGuns + 1] = w end
                                end
                            end) end)
                        end
                    end)
                end
                -- a gun that fires itself: held on while RT is (the gun aims at their target)
                if g and g.native then
                    local held = rtHeld
                    -- (aimed where you aim, all the while it fires)
                    if held then pcall(aimThem, pp, pc, n) end
                    if held ~= pp.nativeHeld then
                        pp.nativeHeld = held
                        pcall(function() g.actor:SetAiming(held, 0) end)
                        local arm = nil
                        if held and short(g.actor:GetClass()):find("Boss", 1, true) then arm = armBossWeapon(g.actor, n) end
                        local okR = pcall(function() g.actor:SetRequestWeaponFire(held) end)
                        if arm then plog("P%d: %s: %s", i, g.name, arm) end
                        pp.nativeSince = held and now or nil
                        if held then pcall(function() g.actor:OnStartedFire() end) else pcall(function() g.actor:OnStoppedFire() end) end
                        if not pp.nativeLogged then pp.nativeLogged = true; plog("P%d: %s fires itself: %s", i, g.name, okR and "asked" or "couldn't") end
                    end
                    -- (nothing came out of it after a second: the stand-in stream fires instead)
                    if held and g.standIn and pp.nativeSince and now - pp.nativeSince > 1.0 then
                        local shown = false
                        pcall(function() shown = valid(g.actor.m_pActivePattern) end)
                        if not shown then
                            if not pp.standInLogged then pp.standInLogged = true; plog("P%d: %s showed nothing; the stand-in fires", i, g.name) end
                            pcall(state.gunFire, g.name, i, pp.fake, pc, pawn, false, true,
                                { aimPawn = n, origin = n, clear = pp.r + 120, owner = isBoss(n) and n or pawn, weaponActor = g.actor })
                        end
                    end
                elseif pp.nativeHeld then
                    pp.nativeHeld = nil
                    for _, g2 in ipairs(pp.guns) do if g2.native and valid(g2.actor) then pcall(function() g2.actor:SetRequestWeaponFire(false) end) end end
                end
                if g and not g.native and state.gunFire then
                    local held = rtHeld
                    local W = pp.fake.guns and pp.fake.guns[g.name]
                    local before = W and W.shots or 0
                    pcall(state.gunFire, g.name, i, pp.fake, pc, pawn, false, held,
                        { aimPawn = n, origin = valid(g.actor) and g.actor or n, clear = pp.r + 120, owner = (isBoss(n) and CFG.PUPPET_BOSS_SHOTS_OWN ~= false) and n or pawn, weaponActor = g.actor })
                    W = pp.fake.guns and pp.fake.guns[g.name]
                    -- a shot went out: the gun's own fire event (its flash and sound)
                    if W and W.shots ~= before and W.shots > 0 and valid(g.actor) then
                        pcall(function() g.actor:OnStartedFire() end)
                        local okW = pcall(function() g.actor:OnWeaponFire(FName(CFG.PUPPET_MUZZLE or "Muzzle")) end)
                        if not pp.fireLogged then pp.fireLogged = true; plog("P%d: the gun's own fire event %s", i, okW and "called" or "not there") end
                        -- (the psi mutant's Mutant Pulse Field fired its look and hurt nobody: its
                        -- burst goes off where you aim, hurting who's there)
                        if g.name:find("Pulse", 1, true) and state.wheelBlast and state.aimHit then
                            local at = state.aimHit(pc, n, CFG.PUPPET_PULSE_RANGE or 4000)
                            if at then
                                local okB = pcall(state.wheelBlast, at, pawn, CFG.PUPPET_PULSE_RADIUS or 450, OK.keyOf(n))
                                if not pp.pulseLogged then pp.pulseLogged = true; plog("P%d: Mutant Pulse Field bursts at the aim point (%s)", i, okB and "hurt who's there" or "failed") end
                            end
                        end
                    end
                end
                -- firing: they turn to where you aim (otherwise they face the way they walk)
                if rtHeld then
                    pcall(function()
                        local r = n:K2_GetActorRotation()
                        local dy = ((pp.yaw - r.Yaw + 540) % 360) - 180
                        n:K2_SetActorRotation({ Pitch = 0, Yaw = r.Yaw + dy * math.min(1, dt * 12), Roll = 0 }, false)
                    end)
                end
                -- enemies near go for the puppet (it's on Crypto's side now)
                -- (cover blown: firing, their own attack, a kick)
                if pp.cover and (rtHeld or pp.aiUntil or pp.kickedAt) then
                    pp.cover = nil
                    pcall(function() n.m_faction = pawn.m_faction end)
                    plog("P%d cover blown", i)
                    if state.toast then pcall(state.toast, "Cover blown - they know it's you", 2) end
                end
                if CFG.PUPPET_TARGETED ~= false and not pp.cover and now >= (pp.taunt or 0) and c then
                    pp.taunt = now + 1.5
                    for _, m in ipairs(state.wheelNpcs and state.wheelNpcs() or {}) do
                        local ml = valid(m) and OK.keyOf(m) ~= OK.keyOf(n) and locOf(m)
                        if ml and dist(ml, c) < (CFG.PUPPET_TARGET_RANGE or 4000) and equipOf(m) and not (state.deadChar and state.deadChar(m)) then
                            pcall(function() m:SetCurrentTarget(n) end)
                            pcall(function() m:GetController():SetCurrentTarget(n) end)
                        end
                    end
                end
                -- the controls, at the top of the screen
                if i == 1 and state.toast and not HUD[i] and now >= (pp.helpAt or 0) then
                    pp.helpAt = now + 3
                    pcall(state.toast, "PUPPET  LS walk  L3 run  RB PK  A jump  RT fire  X next gun  Y ragdoll  D-left their own attack  D-right stand up  D-up grenade  B let go"
                        .. (pp.fake.powerLabel and ("   |   " .. pp.fake.powerLabel) or ""), 3.5)
                end
                if p then
                    p.powerLabel = "Puppet: " .. short(n):gsub("^BP_Character_", ""):gsub("_", " ") .. (pp.fake.powerLabel and ("  |  " .. pp.fake.powerLabel) or "")
                end
            end
        end
    end
end)
OK.onWorldChange(function()
    -- (a new map: the bodies are gone; Crypto comes back with the new map)
    for i in pairs(active) do active[i] = nil end
end)

-- on the wheel in Body Snatch's place (and with its icon): Puppet does what it did, and more
local PUPPET = { name = "Puppet", cost = "2", ready = true, beta = true, cast = "puppet",
    desc = "LT on someone or a boss: drive their body. LS walk, L3 run, A jump, RT their guns, X next gun, Y ragdoll, D-pad right stand up, D-pad up grenade, RB PK pick up / throw, B let go." }
local replaced = false
for k, e in ipairs(POWERS) do
    if e.name == "Body Snatch" then POWERS[k] = PUPPET; replaced = true; break end
end
if not replaced then POWERS[#POWERS + 1] = PUPPET end
-- retired powers (Mutant Shockwave's throw lives on in Psi-Barrage's blast)
if CFG.KEEP_RETIRED_POWERS ~= true then
    local GONE = { ["Mutant Shockwave"] = true, ["Zero-G Cone"] = true }
    for k = #POWERS, 1, -1 do if GONE[POWERS[k].name] then table.remove(POWERS, k) end end
    for _, p0 in pairs(state.wheelP or {}) do if p0.power and p0.power > #POWERS then p0.power = 1 end end
end
state.puppetBusy = function(i) return active[i] ~= nil end
-- (for Crypto's PK on puppets: the body being driven, and whether R3 is free on it - bodies
-- with three or more own moves use R3 for one)
state.puppetBody = function(i) return active[i] and active[i].n or nil end
state.puppetR3Free = function(i)
    -- (Crypto's PK is on RB for a puppet now - no body's moves use RB, and running went to L3)
    local n = active[i] and active[i].n
    if not valid(n) then return false end
    local key = CFG.BODY_PK_PUPPET_KEY or "Gamepad_RightShoulder"
    local moves = movesFor(n) or {}
    local keys = moveKeysFor(n)
    for mi, k in ipairs(keys) do if k[1] == key and moves[mi] then return false end end
    return true
end
-- (is this body someone's puppet right now: bodyguard upkeep leaves it alone meanwhile)
-- (build 394, Keaton: "I could not pause game in puppet". While you drive someone - Puppet, a
-- jet, a car - Crypto's own buttons are off, and the game's pause is one of them. Start, while
-- your view is away from Crypto, hands his buttons back for 2 s so the game hears it (a second
-- press opens the menu if the first only woke them), then takes them away again if you're still
-- driving. The game's pause and menu managers are written to dump files once, to open the menu
-- directly later. CFG.PUPPET_START_PAUSE = false: off)
state.startPause = state.startPause or {}
function state.startPauseOn(pc)
    local e = state.startPause[OK.keyOf(pc) or "?"]
    return e ~= nil and os.clock() < e.untilT
end
OK.onWorldChange(function() state.startPause = {} end)
OK.addTickJob("startPauseWhileDriving", 0.0, function()
    if CFG.PUPPET_START_PAUSE == false or state.trainerOpen then return end
    local now = os.clock()
    for _, pc in ipairs((state.wx and state.wx.controllers and state.wx.controllers()) or {}) do
        local k = OK.keyOf(pc) or "?"
        local e = state.startPause[k]
        local d = OK.kbDown(pc, "Gamepad_Special_Right")
        local pawn = OK.getPawn(pc)
        if valid(pawn) then
            local away = false
            pcall(function() away = OK.keyOf(pc:GetViewTarget()) ~= OK.keyOf(pawn) end)
            if d and not (e and e.down) and away then
                e = { untilT = now + (CFG.PUPPET_START_SECONDS or 2.0), pawn = pawn, pc = pc }
                state.startPause[k] = e
                pcall(function() pawn:EnableInput(pc) end)
                plog("Start while driving: Crypto's buttons back for %.0f s so the pause menu can open", CFG.PUPPET_START_SECONDS or 2.0)
                if not state.puppetPauseDumped and state.dumpClassToFile then
                    state.puppetPauseDumped = true
                    pcall(function()
                        local gi = OK.getWorld().OwningGameInstance
                        pcall(state.dumpClassToFile, "PauseManager", gi:GetPauseManager())
                        pcall(state.dumpClassToFile, "MenuFactory", gi:GetMenuFactory())
                        pcall(state.dumpClassToFile, "MenuLifetimeManager", gi:GetMenuLifetimeManager())
                    end)
                end
            elseif e and now >= e.untilT and not e.done then
                e.done = true
                if away and valid(e.pawn) then pcall(function() e.pawn:DisableInput(pc) end) end
            end
        end
        if e then e.down = d end
    end
end)

state.isPuppet = function(a)
    local k = OK.keyOf(a)
    for _, pp in pairs(active) do if pp and pp.n and OK.keyOf(pp.n) == k then return true end end
    return false
end

state.anyPuppet = function()
    for _, pp in pairs(active) do if pp and pp.n then return true end end
    return false
end

-- Bosses on foot: the game only lets a saucer hurt Robo-Prez. Crypto's own guns on foot now
-- chip at a boss a little (BOSS_FOOT_DAMAGE of its health per shot moment, RT held with the
-- crosshair on it), and a boss that runs out of health drops as a ragdoll instead of standing
-- there spinning.
local bossDown = {}
local bossSize = {}
OK.onWorldChange(function() bossSize = {} end)
OK.addTickJob("bossOnFoot", 0.25, function()
    if CFG.BOSS_FOOT_DAMAGE == false or CFG.BOSS_FOOT_DAMAGE == 0 then return end
    -- (nobody firing: nothing to look for; it went through every person on the map 4 times a
    -- second before checking a trigger)
    local anyFire = false
    for _, pc in ipairs(state.wx and state.wx.controllers and state.wx.controllers() or { OK.player1Controller() }) do
        if down(pc, "Gamepad_RightTrigger") or down(pc, "LeftMouseButton") then anyFire = true break end
    end
    if not anyFire then return end
    local bosses = {}
    for _, n in ipairs(state.wheelNpcs and state.wheelNpcs() or {}) do
        if valid(n) and isBoss(n) then bosses[#bosses + 1] = n end
    end
    if #bosses == 0 then return end
    local hurt = CFG.BOSS_FOOT_DAMAGE or 0.004
    for i, pc in ipairs(state.wx and state.wx.controllers and state.wx.controllers() or { OK.player1Controller() }) do
        local pawn = OK.getPawn(pc)
        if valid(pawn) and not active[i] and not OK.nameOf(pawn):find("UFO", 1, true)
            and (down(pc, "Gamepad_RightTrigger") or down(pc, "LeftMouseButton")) and state.aimHit then
            local at = state.aimHit(pc, pawn, 20000)
            if at then
                for _, b in ipairs(bosses) do
                    local l = locOf(b)
                    -- (measured once per boss: the measuring wrote a log line every time)
                    local bk = OK.keyOf(b)
                    if not bossSize[bk] then local h0, r0 = sizeOf(b); bossSize[bk] = { h0, r0 } end
                    local h, r = bossSize[bk][1], bossSize[bk][2]
                    if l and not (state.deadChar and state.deadChar(b)) and math.abs(at.Z - l.Z) < h * 1.3 and math.sqrt((at.X - l.X) ^ 2 + (at.Y - l.Y) ^ 2) < r * 2.2 then
                        local hp = OK.healthRatio(b)
                        if type(hp) == "number" and hp > 0 then
                            -- (a boss in its own fight keeps its last bit: the game ends it)
                            local low = (state.modSpawned and state.modSpawned[OK.keyOf(b)]) and 0 or 0.02
                            if hp > low then pcall(function() OK.setRatio(OK.stat(b, "m_pHealthStat"), math.max(low, hp - hurt)) end) end
                            if not state.bossFootLogged then state.bossFootLogged = true; plog("Crypto's guns on foot chip at %s", short(b)) end
                        end
                    end
                end
            end
        end
    end
    -- out of health: a ragdoll (once)
    for _, b in ipairs(bosses) do
        local k = OK.keyOf(b)
        local hp = OK.healthRatio(b)
        -- (only bosses the trainer made: in their real fight the game's own ending runs)
        if not bossDown[k] and type(hp) == "number" and hp <= 0.001 and CFG.BOSS_DEATH_RAGDOLL ~= false and state.modSpawned and state.modSpawned[k] then
            bossDown[k] = true
            pcall(function() b:GetController().BrainComponent:StopLogic("dead") end)
            pcall(function() b.CharacterMovement:DisableMovement() end)
            pcall(function() b.Mesh:SetCollisionProfileName(FName("Ragdoll")) end)
            pcall(function() b.Mesh:SetAllBodiesSimulatePhysics(true) end)
            pcall(function() b.Mesh:SetSimulatePhysics(true) end)
            pcall(function() b.CapsuleComponent:SetCollisionEnabled(0) end)
            plog("%s is down: ragdoll", short(b))
        end
    end
end)
OK.onWorldChange(function() bossDown = {} end)
if state.rebuildGunPowers then pcall(state.rebuildGunPowers) end
plog("on the wheel (%d powers)", #POWERS)

-- The montage check: which attack animations the game plays on whom (bosses, mechs, mutants,
-- soldiers throwing grenades). A scripted attack's animation fires the attack itself, so these
-- names are what a puppet can play to use that attack. Each new pair is written down once.
do
    local seenM, n = {}, 0
    for _, fn in ipairs({ "/Script/Engine.AnimInstance:Montage_Play", "/Script/Engine.Character:PlayAnimMontage" }) do
        local okH, err = pcall(RegisterHook, fn, function(ctx, a1)
            if CFG.MONTAGE_CHECK == false or n > 400 then return end
            local who, what = "?", "?"
            pcall(function()
                local self0 = ctx:get()
                local owner = self0
                pcall(function() owner = self0:TryGetPawnOwner() end)
                who = OK.shortName(owner:GetClass())
            end)
            pcall(function() what = OK.shortName(a1:get()) end)
            local k = who .. "|" .. what
            if seenM[k] then return end
            seenM[k] = true
            n = n + 1
            plog("Montage check: %s plays %s", who, what)
        end)
        plog("Montage check: watching %s %s", fn:match(":(.+)$"), okH and "" or ("(couldn't: " .. tostring(err) .. ")"))
    end
end

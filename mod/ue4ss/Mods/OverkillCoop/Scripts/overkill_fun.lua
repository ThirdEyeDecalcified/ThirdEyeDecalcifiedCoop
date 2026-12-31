--[[
    Third Eye Decalcified Co-op - update 3 trainer options
    Combat & Powers: PK up/down force, PK costing concentration, PK drag / flailing / heavy
    vehicles, contagious overload, Weapon Shots pick, Holobob with weapons, the mind-link look,
    Pox's drone hologram, brain extraction speed.
    Players: saucer size, each player's colour.
    World: people & traffic amount, traffic speed, explosion size, building toughness, fog and
    sun colour.
    Fun: what cars do, cars exploding when they hit something, raining cars, random animals
    (overloaded if you like), brain colours worth different DNA.
    Every option is off / normal until picked, and they all go through pcall: a missing field
    just means that option does nothing (the log says so once).
]]

local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid
local subObj, getPawn = OK.subObj, OK.getPawn
state.trainerExtras = state.trainerExtras or {}
local function add(e) state.trainerExtras[#state.trainerExtras + 1] = e end
local function flog(fmt, ...) log("Trainer: " .. fmt, ...) end
local once = {}
local function logOnce(key, fmt, ...) if not once[key] then once[key] = true; flog(fmt, ...) end end
OK.onWorldChange(function() once = {} end)

-- the page numbers (the trainer's page list: 3 Players, 4 World, 5 Spawn & travel,
-- 10 Combat & Powers, 11 Fun, 12 Co-op)
local P_PLAYERS, P_WORLD, P_SPAWN, P_COMBAT, P_FUN = 3, 4, 5, 10, 11

-- each player's controller: 1 and 2, and Players 3 and 4 (the party module's)
local function slotPc(slot)
    if slot == 1 then return OK.player1Controller() end
    if slot == 2 then return state.p2 end
    return state.extraPlayers and state.extraPlayers[slot] or nil
end
local function slotShow(slot)
    if slot <= 1 then return nil end
    return function() return valid(slotPc(slot)) end
end
local function wx() return state.wx or {} end
local function controllers()
    local list = { OK.player1Controller() }
    if valid(state.p2) then list[#list + 1] = state.p2 end
    -- (Players 3 and 4 too: waking, the real-scan and the rest of this file cover them)
    for s = 3, 4 do
        local xp = state.extraPlayers and state.extraPlayers[s]
        if valid(xp) then list[#list + 1] = xp end
    end
    return list
end
local function locOf(a)
    local ok, l = pcall(function() return a:K2_GetActorLocation() end)
    return ok and l or nil
end
local function dist2(a, b) return (a.X - b.X) ^ 2 + (a.Y - b.Y) ^ 2 + (a.Z - b.Z) ^ 2 end
local function playerLocs()
    local out = {}
    for _, pc in ipairs(controllers()) do
        local pw = valid(pc) and getPawn(pc)
        local l = valid(pw) and locOf(pw)
        if l then out[#out + 1] = { pawn = pw, l = l } end
    end
    return out
end
local function nearestPlayer(l)
    local best, bd = nil, math.huge
    for _, e in ipairs(playerLocs()) do
        local d = dist2(e.l, l)
        if d < bd then best, bd = e, d end
    end
    return best, math.sqrt(bd)
end
local function allOf(className)
    local out = {}
    pcall(function()
        local raw = {}
        OK.getStatics():GetAllActorsOfClass(OK.getWorld(), StaticFindObject(className), raw)
        for _, a in ipairs(raw) do
            local v = a
            if type(a) == "userdata" and not valid(a) then pcall(function() v = a:get() end) end
            if valid(v) then out[#out + 1] = v end
        end
    end)
    return out
end
local function lin(c) return { R = c[1], G = c[2], B = c[3], A = 1 } end
local COLOURS = {
    ["Red"] = { 1, 0.08, 0.05 }, ["Green"] = { 0.15, 1, 0.2 }, ["Blue"] = { 0.1, 0.35, 1 }, ["Purple"] = { 0.6, 0.1, 1 },
    ["Gold"] = { 1, 0.72, 0.1 }, ["Pink"] = { 1, 0.35, 0.75 }, ["Cyan"] = { 0.1, 0.95, 1 }, ["White"] = { 1, 1, 1 },
    ["Black"] = { 0.02, 0.02, 0.02 }, ["Pale"] = { 0.85, 0.9, 1 },
}

------------------------------------------------------------------------------------------
-- COMBAT & POWERS
------------------------------------------------------------------------------------------
add({ key = "c_pkud", page = P_COMBAT, label = "PK: R3 / L3 while holding", options = { "In / out (normal)", "Up / down force" },
    get = function() return (state.pkConfig and state.pkConfig.UpDownForce) and "Up / down force" or "In / out (normal)" end,
    set = function(v) if state.pkConfig then state.pkConfig.UpDownForce = (v == "Up / down force") end; flog("PK R3/L3: %s", v) end })
add({ key = "c_pkcost", page = P_COMBAT, label = "PK costs concentration (it lets go when the bar's empty)", options = { "Off", "Light", "Heavy" },
    get = function() return state.pkCost or "Off" end,
    set = function(v) state.pkCost = v; flog("PK costs concentration: %s", v) end })

-- PK drag, heavy vehicles, flailing
local pkFeel = { drag = "Off", heavy = "Off", flail = "Off", touched = {} }
local DRAG = { ["Off"] = 0, ["Light"] = 0.8, ["Heavy"] = 2.5 }
add({ key = "c_pkdrag", page = P_COMBAT, label = "PK: air drag (what you hold and throw slows down)", options = { "Off", "Light", "Heavy" },
    get = function() return pkFeel.drag end, set = function(v) pkFeel.drag = v end })
add({ key = "c_pkheavy", page = P_COMBAT, label = "PK: vehicles feel heavier", options = { "Off", "On" },
    get = function() return pkFeel.heavy end, set = function(v) pkFeel.heavy = v end })
local function setDamping(a, k)
    pcall(function() a:K2_GetRootComponent():SetLinearDamping(k) end)
    pcall(function() a.Mesh:SetLinearDamping(k) end)
end
OK.onWorldChange(function() pkFeel.touched = {} end)
OK.addTickJob("funPkFeel", 0.1, function()
    local drag = DRAG[pkFeel.drag] or 0
    local heavy = pkFeel.heavy == "On"
    local flail = pkFeel.flail == "On"
    local now = os.clock()
    if (drag > 0 or heavy or flail) and state.pkHeldOf then
        for _, pc in ipairs(controllers()) do
            local pw = valid(pc) and getPawn(pc)
            local t = valid(pw) and state.pkHeldOf(pw)
            if t then
                local isCar = OK.nameOf(t):find("Vehicle") ~= nil
                local k = drag + ((heavy and isCar) and 3.0 or 0)
                if k > 0 then setDamping(t, k) end
                local key = OK.keyOf(t)
                pkFeel.touched[key] = { a = t, untilT = now + 3 }
                if flail and not isCar and wx().goLimp and not (pkFeel.limp and pkFeel.limp[key]) then
                    pkFeel.limp = pkFeel.limp or {}
                    pkFeel.limp[key] = true
                    pcall(wx().goLimp, t)
                end
            end
        end
    end
    -- thrown things keep the drag for 3 s after letting go, then back to normal
    for key, e in pairs(pkFeel.touched) do
        if now > e.untilT or not valid(e.a) then
            if valid(e.a) then setDamping(e.a, 0.01) end
            pkFeel.touched[key] = nil
            if pkFeel.limp then pkFeel.limp[key] = nil end
        end
    end
end)

add({ key = "c_contagious", page = P_COMBAT, label = "Overload Mutation is contagious (people its blast catches get it too)", options = { "On", "Off" },
    get = function() return CFG.OVERLOAD_CONTAGIOUS == false and "Off" or "On" end,
    set = function(v) CFG.OVERLOAD_CONTAGIOUS = (v ~= "Off") end })
-- (test) the mod's mind powers press one of the game's own mind abilities on the person, its
-- link held at the start so its own effect never lands: his raised hand and the game's chain.
-- Brain Extract / Transmogrify lift his hand and chain from his brain to their head, but
-- their link may light the person's head green
add({ key = "c_poselook", page = P_COMBAT, label = "Mind powers borrow the game's link look (hand + chain)", options = { "Off", "Brain Extract", "Transmogrify", "Forget" },
    get = function() return CFG.MIND_POSE_ABILITY == true and (CFG.MIND_POSE_LABEL or "Forget") or "Off" end,
    set = function(v)
        CFG.MIND_POSE_ABILITY = v ~= "Off"
        CFG.MIND_POSE_LABEL = v
        CFG.MIND_POSE_FROM = ({ ["Brain Extract"] = "ExtractBrain", ["Transmogrify"] = "Transmogrify", ["Forget"] = "Forget" })[v] or "Forget"
        flog("Mind powers borrow %s", v)
    end })
-- Psychic Tether's pull toward buildings (a test slider: how hard the rope pulls, how fast it
-- reels in and how fast the swing may go)
;(function()
    local T = { ["Light (x0.7)"] = 0.7, ["Normal (x1)"] = 1.0, ["Strong (x1.4)"] = 1.4, ["Stronger (x1.8)"] = 1.8, ["Spider (x2.5)"] = 2.5 }
    local base = nil
    local pick = CFG.TETHER_PULL_DEFAULT or "Spider (x2.5)"
    local function apply()
        base = base or { pull = CFG.TETHER_PULL or 3500, reel = CFG.TETHER_MAX_REEL or 1100, speed = CFG.TETHER_SPEED or 4500, kick = CFG.TETHER_MAX_KICK or 3600 }
        local k = T[pick] or 1
        CFG.TETHER_PULL, CFG.TETHER_MAX_REEL = base.pull * k, base.reel * k
        CFG.TETHER_SPEED, CFG.TETHER_MAX_KICK = base.speed * math.sqrt(k), base.kick * math.sqrt(k)
    end
    OK.later(1.0, "tetherPullDefault", apply)
    add({ key = "c_tetherpull", page = P_COMBAT, label = "Psychic Tether: pull on buildings (test)",
        options = { "Light (x0.7)", "Normal (x1)", "Strong (x1.4)", "Stronger (x1.8)", "Spider (x2.5)" },
        get = function() return pick end,
        set = function(v) pick = v; apply(); flog("Tether pull %s (pull %.0f, reel %.0f, top speed %.0f)", v, CFG.TETHER_PULL, CFG.TETHER_MAX_REEL, CFG.TETHER_SPEED) end })
end)()
local LINKS = { ["Chain (Brain Extract's)"] = "chain", ["Ripple rings (the box art's)"] = "rings", ["Both"] = "both" }
add({ key = "c_linklook", page = P_COMBAT, label = "Mind-link look on the mod's powers (with Crypto's hand pose)", options = { "Chain (Brain Extract's)", "Ripple rings (the box art's)", "Both", "Off" },
    get = function()
        if CFG.MIND_LINK_LOOK == false then return "Off" end
        for k, v in pairs(LINKS) do if v == (CFG.MIND_LINK_STYLE or "chain") then return k end end
        return "Chain (Brain Extract's)"
    end,
    set = function(v)
        -- (old saved values "On" / "Off" still work)
        if v == "Off" then CFG.MIND_LINK_LOOK = false return end
        CFG.MIND_LINK_LOOK = true
        CFG.MIND_LINK_STYLE = LINKS[v] or "chain"
    end })
-- (row removed: "Sentry drone hologram" covers it)
;(function(e) end)({ key = "c_droneholo", page = P_COMBAT, label = "Pox's hologram rides the Sentry drone (after a visit to the mothership)", options = { "Off", "On" },
    get = function() return CFG.DRONE_HOLO == true and "On" or "Off" end,
    set = function(v) CFG.DRONE_HOLO = (v == "On") end })

-- brain extraction speed: the ability's own timings, scaled
local BRAIN = { ["Normal"] = 1, ["Slower"] = 2, ["Much slower"] = 4, ["Faster"] = 0.5 }
local brainPick, brainBase = "Normal", {}
local function applyBrain()
    local f = BRAIN[brainPick] or 1
    local n = 0
    for _, pc in ipairs(controllers()) do
        local pw = valid(pc) and getPawn(pc)
        local mental = valid(pw) and subObj(pw, "m_pMentalAbilityComponent")
        if mental and state.p2Abilities then
            for _, ab in ipairs(state.p2Abilities(mental)) do
                if valid(ab) and OK.nameOf(ab):find("ExtractBrain") then
                    local k = OK.keyOf(ab)
                    if not brainBase[k] then
                        pcall(function() brainBase[k] = { ab.m_fEffectDuration, ab.m_fMentalLinkChannelTime } end)
                    end
                    local b = brainBase[k]
                    if b then
                        pcall(function() ab.m_fEffectDuration = b[1] * f end)
                        pcall(function() ab.m_fMentalLinkChannelTime = b[2] * f end)
                        n = n + 1
                    end
                end
            end
        end
    end
    return n
end
OK.onWorldChange(function() brainBase = {} end)
add({ key = "c_brain", page = P_COMBAT, label = "Brain extraction speed", options = { "Normal", "Slower", "Much slower", "Faster" },
    get = function() return brainPick end,
    set = function(v) brainPick = v; flog("brain extraction %s (%d abilities)", v, applyBrain()) end })
OK.addTickJob("funBrainSpeed", 3.0, function() if brainPick ~= "Normal" then applyBrain() end end)

------------------------------------------------------------------------------------------
-- PLAYERS: saucer size, each player's colour
------------------------------------------------------------------------------------------
local UFO_SIZES = { ["Normal"] = 1, ["Smallest (x0.25)"] = 0.25, ["Small (x0.5)"] = 0.5, ["Big (x2)"] = 2, ["Huge (x4)"] = 4, ["Colossal (x8)"] = 8 }
local ufoPick, ufoDone = "Normal", {}
local function springArms(a)
    local out = {}
    pcall(function()
        local arr = a:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.SpringArmComponent"))
        for _, c in ipairs(arr or {}) do
            local v = c
            if type(c) == "userdata" and not valid(c) then pcall(function() v = c:get() end) end
            if valid(v) then out[#out + 1] = v end
        end
    end)
    return out
end
local function applyUfoSize()
    local f = UFO_SIZES[ufoPick] or 1
    for _, pc in ipairs(controllers()) do
        local pw = valid(pc) and getPawn(pc)
        if valid(pw) and OK.nameOf(pw):find("UFO") then
            local k = OK.keyOf(pw)
            local d = ufoDone[k]
            if not d then
                d = { arms = {} }
                for _, sa in ipairs(springArms(pw)) do
                    local okL, len = pcall(function() return sa.TargetArmLength end)
                    if okL then d.arms[#d.arms + 1] = { c = sa, len = len } end
                end
                ufoDone[k] = d
            end
            if d.f ~= f then
                d.f = f
                pcall(function() pw:SetActorScale3D({ X = f, Y = f, Z = f }) end)
                for _, e in ipairs(d.arms) do pcall(function() e.c.TargetArmLength = e.len * math.max(1, f ^ 0.85) end) end
                flog("saucer size x%.2f (%d camera arm(s) moved)", f, #d.arms)
            end
        end
    end
end
OK.onWorldChange(function() ufoDone = {} end)
add({ key = "p_ufosize", page = P_PLAYERS, label = "Saucer size", options = { "Normal", "Smallest (x0.25)", "Small (x0.5)", "Big (x2)", "Huge (x4)", "Colossal (x8)" },
    get = function() return ufoPick end, set = function(v) ufoPick = v; applyUfoSize() end })
OK.addTickJob("funUfoSize", 1.0, function() if ufoPick ~= "Normal" then applyUfoSize() end end)

;(function()
-- each player's colour: Crypto's materials get a tint (whatever skin is on)
local TINTS = { "Normal", "Red", "Green", "Blue", "Purple", "Gold", "Pink", "Cyan", "White", "Black" }
local tint = { { glow = "Normal", eye = "Normal" }, { glow = "Normal", eye = "Normal" }, { glow = "Normal", eye = "Normal" }, { glow = "Normal", eye = "Normal" } }   -- [slot] = { glow, eye, pawnKey, orig }
-- the colour names a material has: its own list and every parent's (a dynamic copy made by the
-- skins starts with an empty list, so the names only show up further up the chain)
local paramLogged = {}
local function colourParamNames(mat)
    local names, seen = {}, {}
    local m, depth = mat, 0
    while m and valid(m) and depth < 8 do
        pcall(function()
            m.VectorParameterValues:ForEach(function(_, e)
                local okN, n = pcall(function() return e:get().ParameterInfo.Name:ToString() end)
                if okN and n and not seen[n] then seen[n] = true; names[#names + 1] = n end
            end)
        end)
        local okP, par = pcall(function() return m.Parent end)
        m = (okP and par and valid(par)) and par or nil
        depth = depth + 1
    end
    local base = OK.shortName and OK.shortName(mat) or OK.nameOf(mat)
    if not paramLogged[base] then
        paramLogged[base] = true
        flog("Tint: %s has colours: %s", base, (#names > 0) and table.concat(names, ", ") or "(none)")
    end
    return names
end
local function applyTint(slot)
    local t = tint[slot]
    local pc = slotPc(slot)
    local pw = valid(pc) and getPawn(pc)
    local mesh = valid(pw) and subObj(pw, "Mesh")
    if not mesh then return end
    local pick = (t.glow or "Normal") .. "|" .. (t.eye or "Normal")
    local key = OK.keyOf(pw)
    if t.pawnKey ~= key then t.pawnKey, t.orig, t.applied = key, {}, nil end
    -- (after the skin styles put their own materials on, a map in: the colours go on again;
    -- they used to stay on only in the map where they were picked)
    if os.clock() < (state.mapQuietUntil or 0) + 7 then return end
    local nmat = 0
    pcall(function() nmat = mesh:GetNumMaterials() end)
    local sigParts = {}
    for k = 0, nmat - 1 do
        local okM, mat = pcall(function() return mesh:GetMaterial(k) end)
        sigParts[#sigParts + 1] = okM and valid(mat) and tostring(OK.keyOf(mat)) or "-"
    end
    local matSig = table.concat(sigParts, ",")
    if t.applied == pick and t.matSig == matSig then return end
    if t.matSig ~= matSig and t.applied == pick and pick == "Normal|Normal" then t.matSig = matSig return end
    local done = 0
    for k = 0, nmat - 1 do
        local okM, mat = pcall(function() return mesh:GetMaterial(k) end)
        if okM and valid(mat) then
            local names = colourParamNames(mat)
            local want = {}
            for _, n in ipairs(names) do
                local l = n:lower()
                if l:find("glow") or l:find("eye") or l:find("colo") or l:find("emiss") or l:find("light") or l:find("tint") then want[#want + 1] = n end
            end
            if #want > 0 then
                -- the first time: keep the original values to put back
                t.orig[k] = t.orig[k] or {}
                local isDyn = OK.nameOf(mat):find("MaterialInstanceDynamic") ~= nil
                local mid = mat
                if not isDyn then
                    local okD, m2 = pcall(function() return mesh:CreateDynamicMaterialInstance(k, mat, FName("None")) end)
                    mid = (okD and valid(m2)) and m2 or nil
                end
                if mid then
                    for _, n in ipairs(want) do
                        if t.orig[k][n] == nil then
                            pcall(function() local v = mid:K2_GetVectorParameterValue(FName(n)); t.orig[k][n] = { R = v.R, G = v.G, B = v.B, A = v.A } end)
                        end
                        -- the eyes have their own pick; everything else that glows (the suit lights) the other
                        local which = n:lower():find("eye") and (t.eye or "Normal") or (t.glow or "Normal")
                        local col = (which == "Normal") and t.orig[k][n] or lin(COLOURS[which])
                        if col then
                            -- glow colours read better brighter
                            if which ~= "Normal" and (n:lower():find("glow") or n:lower():find("emiss") or n:lower():find("light")) then col = { R = col.R * 4, G = col.G * 4, B = col.B * 4, A = 1 } end
                            pcall(function() mid:SetVectorParameterValue(FName(n), col) end)
                        end
                    end
                    done = done + 1
                end
            end
        end
    end
    t.applied = pick
    -- (what the body wears now, after any new dynamic copies made just above)
    local sp2 = {}
    for k = 0, nmat - 1 do
        local okM, mat = pcall(function() return mesh:GetMaterial(k) end)
        sp2[#sp2 + 1] = okM and valid(mat) and tostring(OK.keyOf(mat)) or "-"
    end
    t.matSig = table.concat(sp2, ",")
    flog("Player %d lights|eyes colour %s (%d material(s) changed)", slot, pick, done)
end
for slot = 1, 4 do
    add({ key = "p_lights" .. slot, page = 13, label = "Player " .. slot .. " suit lights colour", options = TINTS,
        show = slotShow(slot),
        get = function() return tint[slot].glow or "Normal" end,
        set = function(v) tint[slot].glow = v; tint[slot].applied = nil; applyTint(slot) end })
    add({ key = "p_eyes" .. slot, page = 13, label = "Player " .. slot .. " eye colour", options = TINTS,
        show = slotShow(slot),
        get = function() return tint[slot].eye or "Normal" end,
        set = function(v) tint[slot].eye = v; tint[slot].applied = nil; applyTint(slot) end })
end
OK.addTickJob("funTint", 1.0, function()
    for slot = 1, 4 do
        if (tint[slot].glow or "Normal") ~= "Normal" or (tint[slot].eye or "Normal") ~= "Normal" or tint[slot].applied ~= "Normal|Normal" then
            if tint[slot].applied ~= nil or (tint[slot].glow ~= "Normal" or tint[slot].eye ~= "Normal") then pcall(applyTint, slot) end
        end
    end
end)
end)()

-- each player's skin colours: the skin's colour pictures swapped for recoloured copies
-- (Mods/OverkillCoop/Skins/<style>/<picture name>.jpg), loaded from disk while playing.
-- Only skins that have pictures in that folder change; the log says which ones were found.
;(function()
    local STYLES = { "Normal", "Inverted", "Hue60", "Hue120", "Hue180", "Hue240", "Hue300", "NoRed", "NoGreen", "NoBlue",
        "SwapRB", "SwapRG", "SwapGB", "Grey", "XRay", "Sepia", "Neon", "Pastel", "Dark",
        "PaletteA", "PaletteB", "PaletteC", "Thermal", "Gold", "Chrome", "Comic",
        "Fire", "TieDye", "Fractal", "Fifties", "RealXRay",
        "Nature", "Beach", "Octopus", "Arctic", "OpArt", "Anatomy" }
    local LABEL = { Normal = "Normal", Inverted = "Inverted", Hue60 = "Hue shift +60", Hue120 = "Hue shift +120",
        Hue180 = "Hue shift +180", Hue240 = "Hue shift +240", Hue300 = "Hue shift +300",
        NoRed = "No red", NoGreen = "No green", NoBlue = "No blue", SwapRB = "Red/blue swapped",
        SwapRG = "Red/green swapped", SwapGB = "Green/blue swapped", Grey = "Greyscale", XRay = "X-ray (inverted grey)",
        Sepia = "Sepia (old photo)", Neon = "Neon (extra vivid)", Pastel = "Pastel (washed out)", Dark = "Shadow (darker)",
        PaletteA = "Palette swap A (colours handed round)", PaletteB = "Palette swap B", PaletteC = "Palette swap C (flipped)",
        Thermal = "Thermal camera", Hologram = "Hologram", Gold = "Gold", Chrome = "Chrome", Comic = "Comic (flat colours)",
        Fire = "Fire", TieDye = "Tie-dye", Fractal = "Fractal", Fifties = "1950s diner (polka dots)", RealXRay = "Real X-ray",
        Nature = "Nature (leaves, bark, grass)", Beach = "Beach (waves and sand)", Octopus = "Octopus",
        Arctic = "Arctic ice", OpArt = "Optical illusion", Anatomy = "Muscle and veins" }
    -- which part of Crypto a picture belongs to (by its name)
    local function partOf(texName)
        local l = (texName or ""):lower()
        if l:find("jet") or l:find("pack") then return "jetpack" end
        if l:find("head") or l:find("hair") or l:find("eye") then return "head" end
        return "body"
    end
    local PARTS = { "body", "head", "jetpack" }
    local function sigOf(sk) return sk.parts.body .. "|" .. sk.parts.head .. "|" .. sk.parts.jetpack end
    local NORMAL_SIG = "Normal|Normal|Normal"
    local here = (debug.getinfo(1, "S").source or ""):gsub("^@", ""):gsub("/", "\\")
    local dir = (here:match("^(.*\\)Scripts\\[^\\]*$") or "") .. "Skins\\"
    -- only the styles still in the Skins folder are offered (delete a .pack to take one out)
    do
        local kept, gone = {}, {}
        for _, v in ipairs(STYLES) do
            local f = (v == "Normal") or io.open(dir .. v .. ".pack", "rb") or io.open(dir .. v .. "_CryptoV2_Body_c.jpg", "rb")
            if f then if f ~= true then f:close() end; kept[#kept + 1] = v else gone[#gone + 1] = v end
        end
        STYLES = kept
        flog("Skin styles: %d in the Skins folder%s", #kept - 1, #gone > 0 and (" (not there: " .. table.concat(gone, ", ") .. ")") or "")
    end
    local OPTS, BYLABEL = {}, {}
    for _, v in ipairs(STYLES) do OPTS[#OPTS + 1] = LABEL[v] or v; BYLABEL[LABEL[v] or v] = v end
    local skin = {}
    for s2 = 1, 4 do skin[s2] = { parts = { body = "Normal", head = "Normal", jetpack = "Normal" }, applied = NORMAL_SIG } end  -- [slot] = { pick, pawnKey, mats = { [k] = { mid, orig = { [param] = texture } } } }
    local texCache = {}
    local function fileExists(p) local f = io.open(p, "rb"); if f then f:close(); return true end return false end
    -- each style ships as one file, Skins/<style>.pack; a picture is taken out of it (next to
    -- it, as <style>_<name>.jpg) the first time it's needed. Loose files in Skins/<style>/ work too.
    local packIndex = {}
    local function readIndex(style)
        if packIndex[style] ~= nil then return packIndex[style] end
        packIndex[style] = false
        local f = io.open(dir .. style .. ".pack", "rb")
        if not f then return false end
        local idx, list = {}, {}
        if f:read("*l") == "TEDPACK1" then
            for line in f:lines() do
                if line == "END" then break end
                local n, len = line:match("^(%S+) (%d+)$")
                if n then list[#list + 1] = { n, tonumber(len) } end
            end
            local off = f:seek("cur")
            for _, e in ipairs(list) do idx[e[1]:gsub("%.jpg$", "")] = { off = off, len = e[2] }; off = off + e[2] end
            packIndex[style] = idx
        end
        f:close()
        return packIndex[style]
    end
    local function picturePath(style, name)
        local loose = dir .. style .. "\\" .. name .. ".jpg"
        if fileExists(loose) then return loose end
        local out = dir .. style .. "_" .. name .. ".jpg"
        if fileExists(out) then return out end
        local idx = readIndex(style)
        local e = idx and idx[name]
        if not e then return nil end
        local f = io.open(dir .. style .. ".pack", "rb")
        if not f then return nil end
        f:seek("set", e.off)
        local data = f:read(e.len)
        f:close()
        local w = io.open(out, "wb")
        if not w then return nil end
        w:write(data); w:close()
        return out
    end
    -- (the recoloured pictures the mod loaded: never taken for a skin's own picture. The game
    -- makes its own copies of Crypto's materials on top of ours (the jetpack's glow does), and
    -- their pictures were read as ours, so after the first recolour nothing matched any more)
    local styleTex = {}
    local function loadPicture(path)
        if valid(texCache[path]) then return texCache[path] end
        local krl = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
        local ok, t = pcall(function() return krl:ImportFileAsTexture2D(OK.getWorld(), path) end)
        if ok and valid(t) then texCache[path] = t; styleTex[OK.keyOf(t)] = true; return t end
        logOnce("skinload" .. path, "skin picture would not load: %s (%s)", path, tostring(t))
        return nil
    end
    -- the picture slots of a material, nearest first (an instance overrides what it's made from)
    local function textureParams(mat)
        local out, order = {}, {}
        local m, depth = mat, 0
        while valid(m) and depth < 5 do
            pcall(function()
                m.TextureParameterValues:ForEach(function(_, e)
                    local v = e:get()
                    local okN, n = pcall(function() return v.ParameterInfo.Name:ToString() end)
                    local okT, t = pcall(function() return v.ParameterValue end)
                    if okN and n and okT and valid(t) and out[n] == nil and not styleTex[OK.keyOf(t)] then out[n] = t; order[#order + 1] = n end
                end)
            end)
            local okP, par = pcall(function() return m.Parent end)
            m = okP and par or nil
            depth = depth + 1
        end
        return out, order
    end
    local function applySkin(slot)
        local sk = skin[slot]
        if os.clock() < (state.mapQuietUntil or 0) + 5 then return end
        if sk.holdUntil and os.clock() < sk.holdUntil then return end
        local pc = slotPc(slot)
        local pw = valid(pc) and getPawn(pc)
        local mesh = valid(pw) and subObj(pw, "Mesh")
        if not mesh or OK.nameOf(pw):find("UFO") then return end
        local key = OK.keyOf(pw)
        if sk.pawnKey ~= key then sk.pawnKey, sk.mats = key, {}; sk.applied = (sigOf(sk) == NORMAL_SIG) and NORMAL_SIG or nil end
        local nmat = 0
        pcall(function() nmat = mesh:GetNumMaterials() end)
        -- the game put a different material on (skin changed): start that slot again
        for k = 0, nmat - 1 do
            local okM, mat = pcall(function() return mesh:GetMaterial(k) end)
            local e = sk.mats[k]
            local expect = e and (valid(e.mid) and OK.keyOf(e.mid) or e.matKey)
            if e and not (okM and valid(mat) and OK.keyOf(mat) == expect) then
                sk.mats[k] = nil; sk.applied = nil
            end
        end
        local sig = sigOf(sk)
        if sk.applied == sig then return end
        local swapped, missing, partSeen = 0, {}, {}
        for k = 0, nmat - 1 do
            local okM, mat = pcall(function() return mesh:GetMaterial(k) end)
            if okM and valid(mat) then
                local e = sk.mats[k]
                if not e then
                    -- first look at this material: remember its own colour pictures
                    local params, order = textureParams(mat)
                    local orig = {}
                    for _, n in ipairs(order) do
                        local tn = OK.shortName(params[n]) or ""
                        if tn:sub(-2) == "_c" and not tn:lower():find("^default") then orig[n] = params[n] end
                    end
                    if next(orig) then e = { orig = orig, matKey = OK.keyOf(mat) }; sk.mats[k] = e end
                end
                if e then
                    for n, origTex in pairs(e.orig) do
                        local want = origTex
                        local part = partOf(OK.shortName(origTex))
                        partSeen[part] = true
                        local style = sk.parts[part] or "Normal"
                        if style ~= "Normal" then
                            local path = picturePath(style, OK.shortName(origTex) or "?")
                            if path then want = loadPicture(path) or origTex
                            else missing[#missing + 1] = OK.shortName(origTex) or "?" end
                        end
                        if want ~= origTex or valid(e.mid) then
                            if not valid(e.mid) then
                                if OK.nameOf(mat):find("MaterialInstanceDynamic") then e.mid = mat
                                else
                                    local okD, m2 = pcall(function() return mesh:CreateDynamicMaterialInstance(k, mat, FName("None")) end)
                                    if okD and valid(m2) then e.mid = m2; e.base = mat end
                                end
                            end
                            if valid(e.mid) then
                                local okS = pcall(function() e.mid:SetTextureParameterValue(FName(n), want) end)
                                if okS and want ~= origTex then swapped = swapped + 1 end
                            end
                        end
                    end
                end
            end
        end
        sk.applied = sig
        -- some skins paint the head on the body picture (OG137, Elvis): a head-only pick can't
        -- reach it there, and a body pick colours the head too
        local noPart = {}
        for _, part in ipairs(PARTS) do
            if sk.parts[part] ~= "Normal" and not partSeen[part] then noPart[#noPart + 1] = part end
        end
        if #noPart > 0 and nmat > 0 then
            flog("Player %d skin: this skin has no separate %s picture (it's on the body picture)", slot, table.concat(noPart, "/"))
            pcall(function() if state.toast and not (state.shuffleQuietUntil and os.clock() < state.shuffleQuietUntil) then state.toast("This skin has no separate " .. table.concat(noPart, "/") .. " picture: it's part of the body", 5) end end)
        end
        flog("Player %d skin colours (body|head|jetpack) %s: %d picture(s) swapped%s", slot, sig, swapped,
            #missing > 0 and (" | no recoloured copy yet for: " .. table.concat(missing, ", ")) or "")
    end
    for slot = 1, 4 do
        local function changed() skin[slot].applied = nil; pcall(applySkin, slot) end
        add({ key = "p_skinstyle" .. slot, page = P_PLAYERS, label = "Player " .. slot .. " skin colours (whole skin)", options = OPTS,
            show = slotShow(slot),
            get = function() return LABEL[skin[slot].parts.body] or "Normal" end,
            set = function(v) local st = BYLABEL[v] or "Normal"; for _, part in ipairs(PARTS) do skin[slot].parts[part] = st end; changed() end })
        for _, part in ipairs(PARTS) do
            add({ key = "p_skin" .. part .. slot, page = P_PLAYERS, label = "Player " .. slot .. " " .. part .. " colours only", options = OPTS,
                show = slotShow(slot),
                get = function() return LABEL[skin[slot].parts[part]] or "Normal" end,
                set = function(v) skin[slot].parts[part] = BYLABEL[v] or "Normal"; changed() end })
        end
    end
    -- Select + D-pad, for that player only:
    --   Up    = next colour variant, the whole skin (body, head and jetpack together)
    --   Down  = a random mix of variants (body / head / jetpack each their own), same skin
    --   Left / Right (Player 1; pads 2-4 go through the pad DLL) = previous / next skin, the
    --   look only: the skin picked at the mothership stays saved
    -- Pads 2-4 come from the pad DLL (padrouter_skin_request.txt: "up2", "down3"...)
    state.skinVariant = function(slot, how)
        local sk = skin[slot]
        if not sk then return end
        if how == "up" then
            local cur, idx = LABEL[sk.parts.body] or "Normal", 1
            for n, o in ipairs(OPTS) do if o == cur then idx = n end end
            local nxt = BYLABEL[OPTS[(idx % #OPTS) + 1]] or "Normal"
            for _, part in ipairs(PARTS) do sk.parts[part] = nxt end
            if state.toast then pcall(state.toast, string.format("Player %d: %s", slot, LABEL[nxt] or nxt), 2) end
        else
            for _, part in ipairs(PARTS) do sk.parts[part] = BYLABEL[OPTS[math.random(#OPTS)]] or "Normal" end
            if state.toast and not (state.shuffleQuietUntil and os.clock() < state.shuffleQuietUntil) then pcall(state.toast, string.format("Player %d: mixed colours", slot), 2) end
        end
        sk.applied = nil
        pcall(applySkin, slot)
        flog("Player %d skin colours: Select + %s", slot, how)
    end
    local padWas = {}
    local selOff = nil      -- Player 1's body while Select is held (its own buttons paused)
    OK.addTickJob("skinPad", 0.03, function()
        local pc = OK.player1Controller()
        if CFG.SKIN_PAD == false or not valid(pc) then return end
        local sel = OK.kbDown(pc, "Gamepad_Special_Left") and not state.trainerOpen
        -- Select is the mod's shortcut button: while it's held, Player 1's own buttons are
        -- paused on foot (in the saucer that made the game drop every held button)
        if CFG.SELECT_BLOCKS_GAME ~= false then
            local pawn = getPawn(pc)
            local onFoot = valid(pawn) and not OK.nameOf(pawn):find("UFO", 1, true)
            if sel and onFoot and not selOff then
                pcall(function() pawn:DisableInput(pc) end)
                selOff = { pawn = pawn, pc = pc }
            elseif selOff and (not sel or not valid(selOff.pawn)) then
                -- (never while the trainer is open: it keeps his buttons off itself, and letting go
                -- of Select after Select + R3 turned them back on, so he moved behind the menu)
                if valid(selOff.pawn) and not state.trainerOpen then pcall(function() selOff.pawn:EnableInput(selOff.pc) end) end
                selOff = nil
            end
        end
        for _, k in ipairs({ "Gamepad_DPad_Up", "Gamepad_DPad_Down", "Gamepad_DPad_Left", "Gamepad_DPad_Right" }) do
            local d = sel and OK.kbDown(pc, k) or false
            if d and not padWas[k] then
                if k == "Gamepad_DPad_Up" then state.skinVariant(1, "up")
                elseif k == "Gamepad_DPad_Down" then state.skinVariant(1, "down")
                elseif state.cycleP1Look then pcall(state.cycleP1Look, k == "Gamepad_DPad_Right" and 1 or -1) end
            end
            padWas[k] = d
        end
    end)
    OK.onWorldChange(function() texCache = {}; for s2 = 1, 4 do skin[s2].pawnKey = nil end end)
    -- a new skin on a player: the colour styles start again from that skin's own pictures (they
    -- were kept from the old skin and put the old skin back, recoloured)
    state.skinStyleRefresh = function(slot)
        local sk = skin[slot]
        if not sk then return end
        sk.mats, sk.applied = {}, nil
    end
    -- (before a new skin goes on: the body's own materials back, so the game's new skin lands
    -- on them and not on the recoloured copies)
    state.skinStyleRestore = function(slot)
        local sk = skin[slot]
        if not sk then return end
        local pc = slotPc(slot)
        local pw = valid(pc) and getPawn(pc)
        local mesh = valid(pw) and subObj(pw, "Mesh")
        if mesh then
            for k, e in pairs(sk.mats or {}) do
                if e.base and valid(e.base) then pcall(function() mesh:SetMaterial(k, e.base) end) end
            end
        end
        sk.mats, sk.applied = {}, nil
        -- (the new skin loads for a moment: its colours wait, or the old skin's were put back)
        sk.holdUntil = os.clock() + (CFG.SKIN_STYLE_WAIT or 3.0)
    end
    -- (a new skin from Select + left / right: the colour style goes back to Normal, as Player
    -- 2's is, so the new skin shows as it is; Select + up / down recolours it again)
    -- (a shuffle has already dressed the body in the new skin: its colours needn't wait)
    state.skinStyleUnhold = function(slot) local sk = skin[slot]; if sk then sk.holdUntil = nil; sk.mats, sk.applied = {}, nil end end
    state.skinStyleClear = function(slot)
        local sk = skin[slot]
        if not sk then return end
        local had = sigOf(sk) ~= NORMAL_SIG
        state.skinStyleRestore(slot)
        for _, part in ipairs(PARTS) do sk.parts[part] = "Normal" end
        sk.applied = nil
        if had then flog("Player %d skin colours back to Normal for the new skin", slot) end
    end
    OK.addTickJob("funSkinStyle", 1.0, function()
        for slot = 1, 4 do
            if sigOf(skin[slot]) ~= NORMAL_SIG or skin[slot].applied ~= NORMAL_SIG then pcall(applySkin, slot) end
        end
    end)
    -- cutscenes: the game shows its own copy of Crypto there. Same model, so Player 1's
    -- recoloured materials go onto it slot for slot (looked for while the game's HUD is off)
    local cutLogged = false
    OK.addTickJob("funSkinCutscene", 2.0, function()
        if CFG.SKIN_IN_CUTSCENES == false then return end
        -- (a shuffled skin counts too: its model and colours go onto the cutscene's Crypto)
        local shuffled = state.shuffleLastAt ~= nil
        if sigOf(skin[1]) == NORMAL_SIG and not shuffled then return end
        -- (the meter already knows if the game's HUD is up: nothing to do while it is, unless a
        -- cutscene is playing)
        local cut = state.inCutscene and state.inCutscene(OK.player1Controller())
        if not cut and state.wheelGameHudShown and state.wheelGameHudShown(1) == true then return end
        local pc = OK.player1Controller()
        local pw = valid(pc) and getPawn(pc)
        local body = valid(pw) and subObj(pw, "Mesh")
        if not body then return end
        -- (only while the game's HUD is hidden: a cutscene or a menu)
        local hudOn = true
        pcall(function() local hud = pc.MyHUD; if hud and valid(hud) and hud.bShowHUD == false then hudOn = false end end)
        if hudOn then
            pcall(function()
                for _, hw in ipairs(OK.hudWidgetsOf(pc)) do
                    if valid(hw) and OK.nameOf(hw):find("BPW_HUD_Base", 1, true) then if not hw:IsVisible() then hudOn = false end break end
                end
            end)
        end
        if hudOn and cut then hudOn = false end
        if hudOn then return end
        local model = nil
        pcall(function() model = body.SkeletalMesh end)
        if not valid(model) then return end
        local mk, bk = OK.keyOf(model), OK.keyOf(body)
        local nmat = 0
        pcall(function() nmat = body:GetNumMaterials() end)
        local done = 0
        -- (never a player's own body: Player 2 is Crypto too, with their own skin)
        local mine = {}
        for _, opc in ipairs({ OK.player1Controller(), state.p2, state.extraPlayers and state.extraPlayers[3], state.extraPlayers and state.extraPlayers[4] }) do
            local opw = valid(opc) and getPawn(opc)
            if valid(opw) then mine[OK.keyOf(opw)] = true end
        end
        for _, c in ipairs(FindAllOf("SkeletalMeshComponent") or {}) do
            local okO, own = pcall(function() return c:GetOwner() end)
            if valid(c) and OK.keyOf(c) ~= bk and not (okO and valid(own) and mine[OK.keyOf(own)]) then
                local okM, m = pcall(function() return c.SkeletalMesh end)
                local same = okM and valid(m) and OK.keyOf(m) == mk
                -- (a skin with its own model: the cutscene's Crypto is given the player's model
                -- first, then its materials; every Crypto model shares one skeleton)
                if not same and okM and valid(m) and CFG.SKIN_CUTSCENE_MODEL ~= false then
                    local nm = (OK.shortName(m) or ""):lower()
                    local okS1, s1 = pcall(function() return m.Skeleton end)
                    local okS2, s2 = pcall(function() return model.Skeleton end)
                    if nm:find("crypto") and okS1 and okS2 and valid(s1) and valid(s2) and OK.keyOf(s1) == OK.keyOf(s2) then
                        if pcall(function() c:SetSkeletalMesh(model, false) end) then same = true end
                    end
                end
                -- (the cutscene's Crypto can be a copy of the model: same name family, same slots)
                if not same and okM and valid(m) and CFG.SKIN_CUTSCENE_LOOSE ~= false then
                    local nm = (OK.shortName(m) or ""):lower()
                    local okN, cn = pcall(function() return c:GetNumMaterials() end)
                    if nm:find("crypto") and okN and cn == nmat then same = true end
                end
                if same then
                    for k = 0, nmat - 1 do
                        pcall(function()
                            local want = body:GetMaterial(k)
                            if valid(want) and OK.keyOf(c:GetMaterial(k)) ~= OK.keyOf(want) then c:SetMaterial(k, want) end
                        end)
                    end
                    done = done + 1
                end
            end
        end
        if done > 0 and not cutLogged then cutLogged = true; flog("Skin in cutscenes: %d copy/copies of Crypto painted", done) end
    end)
end)()

------------------------------------------------------------------------------------------
-- Extra real crowd around far players: the game makes the people and cars near Player 2
-- only half real when Player 1 is far away. With this on, real people (kinds already on
-- this map) are made around any player who is far from the others, and taken away again
-- once no player is near them.
------------------------------------------------------------------------------------------
;(function()
    local ec = { mode = "Off", made = {} }
    local COUNTS = { ["Off"] = 0, ["Some (6)"] = 6, ["Lots (12)"] = 12, ["Packed (20)"] = 20 }
    OK.onWorldChange(function() ec.made = {} end)
    add({ key = "w_extracrowd", page = P_WORLD or 4, label = "Extra real crowd around far players (two players)", options = { "Off", "Some (6)", "Lots (12)", "Packed (20)" },
        get = function() return ec.mode end, set = function(v) ec.mode = v; flog("Extra real crowd: %s", v) end })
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
    OK.addTickJob("extraCrowd", 2.0, function()
        local want = COUNTS[ec.mode] or 0
        local pcs = controllers()
        local locs = {}
        for _, pc in ipairs(pcs) do local pw = getPawn(pc); local l = valid(pw) and locOf(pw); if l then locs[#locs + 1] = l end end
        -- away again once no player is within 150 m (or the option's off / one player)
        local alive = {}
        for _, e in ipairs(ec.made) do
            local keep = false
            local l = valid(e.a) and locOf(e.a)
            if l and want > 0 and #locs > 1 then
                for _, pl in ipairs(locs) do if dist2(l, pl) < (CFG.EXTRA_CROWD_KEEP or 15000) ^ 2 then keep = true end end
            end
            if keep then alive[#alive + 1] = e
            elseif valid(e.a) then pcall(function() e.a:K2_DestroyActor() end) end
        end
        ec.made = alive
        if want == 0 or #locs < 2 then return end
        -- kinds already walking this map (all they need is loaded)
        local kinds = {}
        local seenK = {}
        for _, n in ipairs(wx().npcList and wx().npcList() or {}) do
            if #kinds < 12 and valid(n) then
                local c = n:GetClass()
                local cn = valid(c) and OK.nameOf(c) or ""
                if cn:find("Civilian", 1, true) and not seenK[cn] then seenK[cn] = true; kinds[#kinds + 1] = c end
            end
        end
        if #kinds == 0 then return end
        for i, pl in ipairs(locs) do
            -- far from every other player?
            local far = true
            for j, o in ipairs(locs) do if j ~= i and dist2(pl, o) < (CFG.EXTRA_CROWD_FAR or 6000) ^ 2 then far = false end end
            if far then
                local near = 0
                for _, e in ipairs(ec.made) do local l = valid(e.a) and locOf(e.a); if l and dist2(l, pl) < 9000 ^ 2 then near = near + 1 end end
                -- a few at a time, 15-45 m away, on the ground
                for _ = 1, math.min(3, want - near) do
                    local ang, r = math.random() * 2 * math.pi, 1500 + math.random() * 3000
                    local g = groundAt(pl.X + math.cos(ang) * r, pl.Y + math.sin(ang) * r, pl.Z)
                    if g then
                        local cls = kinds[math.random(#kinds)]
                        local xf = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = { X = g.X, Y = g.Y, Z = g.Z + 100 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
                        local okS, a = pcall(function()
                            local st = OK.getStatics()
                            return st:FinishSpawningActor(st:BeginDeferredActorSpawnFromClass(OK.getWorld(), cls, xf, 1, nil), xf)
                        end)
                        if okS and valid(a) then
                            pcall(function() a:SpawnDefaultController() end)
                            ec.made[#ec.made + 1] = { a = a }
                        end
                    end
                end
                if not ec.logged then ec.logged = true; flog("Extra real crowd: %d around a far player", #ec.made) end
            end
        end
    end)
end)()

-- Keeping the world real around every player (two players and more). The game builds the
-- living world (people and cars that can be hit, bumped and talk) around one "main player"
-- only, and hands that to Player 2 when they join, so Player 1's side went half-real.
-- 1) Who the main player is: the game's choice, Player 1, or swapped between the players.
-- 2) People and cars near any player are told not to drop to their simple far-away version
--    (the game's own per-agent LOD switch), and not to be cleared away as out of sight, so a
--    swap doesn't make anyone vanish. Let go again once no player is near.
;(function()
    local rw = { primary = "Game decides (Player 2 once they join)", keep = "Off", held = {}, flip = false, swapAt = 0, logAt = 0 }
    -- The game's own crowd settings (console values found in the game itself): a person or
    -- car becomes a real actor within DefaultTransitionDistance_ToActor of the main player's
    -- camera (65 m) and a stand-in past ..._ToLightweight (70 m). With two players that left
    -- the other player among stand-ins. Raised while two or more play; the game's own back
    -- with one.
    local RANGES = { ["Game's own (70 m)"] = 7000, ["150 m"] = 15000, ["250 m"] = 25000, ["400 m"] = 40000, ["Everyone real (no stand-ins)"] = -1 }
    rw.range = CFG.REAL_RANGE_DEFAULT or "Everyone real (no stand-ins)"
    local function console(cmd)
        local ok = pcall(function() StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):ExecuteConsoleCommand(OK.getWorld(), cmd, nil) end)
        return ok
    end
    local function applyRange(many)
        local want = many and (RANGES[rw.range] or 7000) or 7000
        if rw.appliedRange == want then return end
        rw.appliedRange = want
        -- (everyone real also stops the game putting actors to sleep (hibernating: kept but
        -- hidden), checking what the main camera can see, and switching far actors off)
        local all = want < 0 and CFG.REAL_ALL_EXTRAS ~= false
        console("bfg.Crowd.AllowHibernate " .. (all and "0" or "1"))
        console("bfg.Crowd.DisableCameraChecks " .. (all and "1" or "0"))
        console("bfg.ActorActivation.ForceAllActiveState " .. (all and "1" or "0"))
        -- (and effects: none culled, full detail, whichever player is near)
        console("FX.AllowCulling " .. (all and "0" or "1"))
        console("r.ParticleLODBias " .. (all and "-1" or "0"))
        if want < 0 then
            console("bfg.Crowd.LightWeightActors 0")
        else
            console("bfg.Crowd.LightWeightActors 1")
            console("bfg.Crowd.DefaultTransitionDistance_ToActor " .. tostring(want - 500))
            console("bfg.Crowd.DefaultTransitionDistance_ToLightweight " .. tostring(want))
        end
        local back = "?"
        pcall(function() back = tostring(StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):GetConsoleVariableFloatValue("bfg.Crowd.DefaultTransitionDistance_ToLightweight")) end)
        -- (does the game have these settings at all? a plain engine one read the same way to compare:
        -- the game's own may be test-only and left out of the released game)
        if not rw.cvarChecked then
            rw.cvarChecked = true
            local ks = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
            local parts = {}
            for _, nm in ipairs({ "r.ParticleLODBias", "r.ViewDistanceScale", "bfg.Crowd.LightWeightActors", "bfg.Crowd.AllowHibernate", "FX.AllowCulling" }) do
                local v = "?"
                pcall(function() v = tostring(ks:GetConsoleVariableIntValue(nm)) end)
                parts[#parts + 1] = nm .. "=" .. v
            end
            flog("Console settings as the game reads them: %s", table.concat(parts, ", "))
        end
        flog("Real people range: %s (%s; the game now reads %s)", want < 0 and "everyone real" or string.format("%.0f m", want / 100), many and "two or more players" or "one player: the game's own", back)
    end
    OK.onWorldChange(function() rw.appliedRange = nil end)
    add({ key = "w_realrange", page = P_WORLD or 4, label = "Real people and cars around both players (how far from the main player)",
        options = { "Game's own (70 m)", "150 m", "250 m", "400 m", "Everyone real (no stand-ins)" },
        get = function() return rw.range end,
        set = function(v) rw.range = v; rw.appliedRange = nil end })
    OK.addTickJob("realRange", 2.0, function() applyRange(#playerLocs() > 1) end)
    -- the radars: each one updated with its own player as the main player for that moment
    ;(function(e) end)({ key = "w_radartrick", page = P_WORLD or 4, label = "Radars centred on their own player (trick)", options = { "On", "Off" },
        get = function() return CFG.RADAR_OWN_CENTER == false and "Off" or "On" end,
        set = function(v) CFG.RADAR_OWN_CENTER = (v == "On"); flog("Radar trick %s", v) end })
    local SWAP = { ["Swap between players every 0.5 s"] = 0.5, ["Swap between players every 1 s"] = 1, ["Swap between players every 2 s"] = 2, ["Swap between players every 5 s"] = 5 }
    local function keyOf(o) local k = nil; pcall(function() k = tostring(o:GetAddress()) end); return k end
    local release   -- (made below, with the distance steps)
    OK.onWorldChange(function() rw.held = {} end)
    add({ key = "w_mainplayer", page = P_WORLD or 4, label = "Main player (the game builds people and traffic around them)",
        options = { "Game decides (Player 2 once they join)", "Player 1" },   -- (the swaps are gone: people popped in and out with their sounds)
        get = function() return rw.primary end,
        set = function(v)
            rw.primary = v
            flog("Main player: %s", v)
            if v:find("Game decides", 1, true) then
                -- hand it back to whoever the game had picked: Player 2 while they're in
                local gs = FindFirstOf("GameStateBase")
                local p2pw = valid(state.p2) and getPawn(state.p2)
                if valid(gs) and valid(p2pw) then pcall(function() gs.m_pLastKnownPrimaryPlayerPawn = p2pw end) end
            end
        end })
    -- (rows taken out of the menu: the real-people range does this job; the radar trick
    -- never worked; each player's own radar replaces it)
    ;(function(e) end)({ key = "w_keepreal", page = P_WORLD or 4, label = "Keep people and cars real near every player (two players)", options = { "On", "Off" },
        get = function() return rw.keep end,
        set = function(v)
            rw.keep = v
            local n = (v ~= "On") and release(true) or 0
            flog("Keep people and cars real near every player: %s%s", v, n > 0 and string.format(" (%d let go)", n) or "")
        end })
    -- who the main player is
    OK.addTickJob("mainPlayer", 0.25, function()
        if rw.primary:find("Game decides", 1, true) or not valid(state.p2) or state.p1Down then return end
        local gs = FindFirstOf("GameStateBase")
        local a, b = getPawn(OK.player1Controller()), getPawn(state.p2)
        if not (valid(gs) and valid(a) and valid(b)) then return end
        local want = a
        local every = SWAP[rw.primary]
        if every then
            local now = os.clock()
            if now >= rw.swapAt then rw.swapAt = now + every; rw.flip = not rw.flip end
            want = rw.flip and b or a
        end
        local okC, cur = pcall(function() return gs.m_pLastKnownPrimaryPlayerPawn end)
        if not (okC and valid(cur) and keyOf(cur) == keyOf(want)) then
            pcall(function() gs.m_pLastKnownPrimaryPlayerPawn = want end)
        end
    end)
    -- people and cars near any player stay real. Each person or car picks its real or simple
    -- version by its distance to one camera (the main player's, it seems): its distance steps
    -- are stretched so it picks as if the NEAREST player's camera were the one measuring.
    -- (the first try switched the game's per-agent switch off instead: that froze the far
    -- side's people in their simple version, so P1's civilians stayed fake)
    local function lodItems(c)
        local items = {}
        pcall(function()
            local arr = c.m_lodInfo.LevelsOfDetail
            local n = arr:GetArrayNum()
            for i = 1, n do
                local e = arr[i]
                items[#items + 1] = { d = e.DistanceToCamera, t = e.Threshold, cls = (function() local cn = "?"; pcall(function() cn = OK.shortName(e.Actortype) end); return cn end)() }
            end
        end)
        return items
    end
    local function stretch(h, k)
        -- (each step looked up again every time: a kept reference could point at old memory)
        pcall(function()
            local arr = h.c.m_lodInfo.LevelsOfDetail
            if arr:GetArrayNum() ~= #h.items then return end
            for i, it in ipairs(h.items) do
                local e = arr[i]
                if type(it.d) == "number" then e.DistanceToCamera = it.d * k end
                if type(it.t) == "number" then e.Threshold = it.t * k end
            end
        end)
        h.k = k
    end
    release = function(all)
        local n = 0
        for key, h in pairs(rw.held) do
            if all or h.drop then
                if valid(h.c) then stretch(h, 1) end
                rw.held[key] = nil
                n = n + 1
            end
        end
        return n
    end
    OK.addTickJob("keepReal", 1.0, function()
        local locs = playerLocs()
        if rw.keep ~= "On" or #locs < 2 then
            if next(rw.held) then
                local n = release(true)
                flog("Keep real: %d people and cars back to normal (one player now, or switched off)", n)
            end
            return
        end
        local R = (CFG.KEEP_REAL_RADIUS or 15000) ^ 2
        local comps = nil
        pcall(function() comps = FindAllOf("BFGNetworkPathAgentComponent") end)
        local seen, added, kept = {}, 0, 0
        for _, c in ipairs(comps or {}) do
            if valid(c) then
                local key = keyOf(c)
                local okO, owner = pcall(function() return c:GetOwner() end)
                local l = okO and valid(owner) and locOf(owner)
                -- (never the dead: bodies were thrown about)
                local dead = l and state.deadChar and state.deadChar(owner)
                if key and l and not dead then
                    seen[key] = true
                    local near, far = math.huge, 0
                    for _, pl in ipairs(locs) do local d = dist2(l, pl.l); if d < near then near = d end; if d > far then far = d end end
                    local h = rw.held[key]
                    if near < R then
                        local k = math.min(CFG.KEEP_REAL_MAX_STRETCH or 40, math.max(1, math.sqrt(far) / math.max(500, math.sqrt(near))))
                        if not h then
                            h = { c = c, items = lodItems(c), k = 1 }
                            rw.held[key] = h
                            added = added + 1
                            -- (one of each kind: the first one written was a gun turret)
                            local kind = OK.shortName(owner:GetClass()):match("Civilian") and "civ"
                                or OK.shortName(owner:GetClass()):match("Vehicle") and "car" or nil
                            rw.lodKinds = rw.lodKinds or {}
                            if kind and not rw.lodKinds[kind] then
                                rw.lodKinds[kind] = true
                                local d = {}
                                for _, it in ipairs(h.items) do d[#d + 1] = string.format("%s at %.0f (+%.0f)", it.cls, it.d or -1, it.t or -1) end
                                local lodOn = "?"
                                pcall(function() lodOn = tostring(c.m_bLODEnabled) end)
                                local mode = "?"
                                pcall(function() mode = tostring(c.m_pAgent.m_eAgentMode) end)
                                flog("Keep real: a %s (switch %s, agent mode %s) picks its version by distance: %s", OK.shortName(owner:GetClass()), lodOn, mode,
                                    #d > 0 and table.concat(d, ", ") or "no distance steps")
                            end
                        end
                        h.drop = nil
                        if #h.items > 0 and math.abs(k - h.k) > 0.15 * h.k then
                            stretch(h, k)
                            if not rw.writeLogged then
                                rw.writeLogged = true
                                local back = nil
                                pcall(function() back = c.m_lodInfo.LevelsOfDetail[1].DistanceToCamera end)
                                flog("Keep real: distance steps stretched x%.1f (reads back %.0f, was %.0f)", k, back or -1, h.items[1].d or -1)
                            end
                        end
                        -- (and not counted as out of sight, which clears people away)
                        pcall(function() local ag = c.m_pAgent; if valid(ag) then ag.m_fTimeSinceNotVisible = 0 end end)
                        kept = kept + 1
                    elseif h then
                        h.drop = true
                    end
                end
            end
        end
        for key in pairs(rw.held) do if not seen[key] then rw.held[key] = nil end end
        local dropped = release(false)
        local now = os.clock()
        if (added > 0 or dropped > 0) and now >= rw.logAt then
            rw.logAt = now + 30
            flog("Keep real: %d people and cars near the players (+%d, -%d), of %d", kept, added, dropped, #(comps or {}))
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- WORLD
------------------------------------------------------------------------------------------
-- (People & traffic amount: taken out in build 222 - the crowd setting it changed made no difference in game)

-- traffic speed: every car's path speed
local TRAFFIC = { ["Normal"] = 1, ["Slow (x0.5)"] = 0.5, ["Fast (x1.6)"] = 1.6, ["Insane (x3)"] = 3 }
local trafficPick, trafficBase = "Normal", {}
OK.onWorldChange(function() trafficBase = {} end)
-- (Traffic speed row removed: it did nothing you could see)
OK.addTickJob("funTraffic", 0.5, function()
    local f = TRAFFIC[trafficPick] or 1
    if f == 1 and next(trafficBase) == nil then return end
    local n = 0
    pcall(function()
        for _, ag in ipairs(FindAllOf("BFGNetworkPathAgent_Vehicle") or {}) do
            if valid(ag) then
                local k = OK.keyOf(ag)
                if not trafficBase[k] then local okB, b = pcall(function() return ag.m_fSpeed end); if okB then trafficBase[k] = b end end
                local b = trafficBase[k]
                if b then pcall(function() ag.m_fSpeed = b * f end); n = n + 1 end
            end
        end
    end)
    if f == 1 then trafficBase = {} end
    logOnce("traffic", "traffic speed working on %d car(s)", n)
end)

-- explosion size: every explosive thing's radius, push and damage
local BOOM = { ["Normal"] = 1, ["Tiny (x0.5)"] = 0.5, ["Bigger (x1.5)"] = 1.5, ["Huge (x2.5)"] = 2.5, ["Nuke (x5)"] = 5 }
local boomPick, boomBase = "Normal", {}
OK.onWorldChange(function() boomBase = {} end)
add({ key = "w_boom", page = P_WORLD, label = "TEST  Explosion size", options = { "Normal", "Tiny (x0.5)", "Bigger (x1.5)", "Huge (x2.5)", "Nuke (x5)" },
    get = function() return boomPick end, set = function(v) boomPick = v end })
OK.addTickJob("funBoom", 2.0, function()
    local f = BOOM[boomPick] or 1
    if f == 1 and next(boomBase) == nil then return end
    local n = 0
    pcall(function()
        for _, c in ipairs(FindAllOf("BFGActorComponent_ExplosiveItem") or {}) do
            if valid(c) then
                local k = OK.keyOf(c)
                if not boomBase[k] then
                    pcall(function() boomBase[k] = { c.m_fExplosionRadius, c.m_fExplosionImpulse, c.m_fDamage } end)
                end
                local b = boomBase[k]
                if b then
                    pcall(function() c.m_fExplosionRadius = b[1] * f; c.m_fExplosionImpulse = b[2] * f; c.m_fDamage = b[3] * math.sqrt(f) end)
                    n = n + 1
                end
            end
        end
    end)
    if f == 1 then boomBase = {} end
    logOnce("boom", "explosion size working on %d explosive thing(s)", n)
end)

-- building toughness: damage a building takes is cut down (or made worse)
local BUILD = { ["Normal"] = 1, ["Tough (x2)"] = 2, ["Very tough (x5)"] = 5, ["Glass (x0.3)"] = 0.3 }
local buildPick, buildLast = "Normal", {}
OK.onWorldChange(function() buildLast = {} end)
add({ key = "w_build", page = P_WORLD, label = "TEST  Building toughness", options = { "Normal", "Tough (x2)", "Very tough (x5)", "Glass (x0.3)" },
    get = function() return buildPick end, set = function(v) buildPick = v; buildLast = {} end })
OK.addTickJob("funBuild", 0.1, function()
    local k = BUILD[buildPick] or 1
    if k == 1 then return end
    local players = playerLocs()
    if #players == 0 then return end
    state.funBuildings = (state.funBuildingsAt or 0) > os.clock() and state.funBuildings or allOf("/Script/BFGCore.BFGActorBuilding")
    if (state.funBuildingsAt or 0) <= os.clock() then state.funBuildingsAt = os.clock() + 5 end
    for _, b in ipairs(state.funBuildings or {}) do
        local l = valid(b) and locOf(b)
        local near = false
        if l then for _, p in ipairs(players) do if dist2(p.l, l) < 20000 * 20000 then near = true break end end end
        if near then
            local key = OK.keyOf(b)
            local r = OK.healthRatio(b)
            if type(r) == "number" then
                local last = buildLast[key]
                if last and r < last - 0.0001 and r > 0 then
                    local drop = last - r
                    local nr = math.max(0.001, math.min(1, last - drop / k))
                    pcall(function() OK.setRatio(OK.stat(b, "m_pHealthStat"), nr) end)
                    r = nr
                end
                buildLast[key] = r
            end
        end
    end
end)

-- fog colour and sun colour
local fogPick, sunPick, fogOrig, sunOrig = "Normal", "Normal", {}, {}
OK.onWorldChange(function() fogOrig, sunOrig = {}, {} end)
local function applyFogColour()
    local n = 0
    pcall(function()
        for _, c in ipairs(FindAllOf("ExponentialHeightFogComponent") or {}) do
            if valid(c) then
                local k = OK.keyOf(c)
                if not fogOrig[k] then pcall(function() local o = c.FogInscatteringColor; fogOrig[k] = { R = o.R, G = o.G, B = o.B, A = o.A } end) end
                if not fogOrig[k .. "d"] then pcall(function() local o = c.DirectionalInscatteringColor; fogOrig[k .. "d"] = { R = o.R, G = o.G, B = o.B, A = o.A } end) end
                local col = (fogPick == "Normal") and fogOrig[k] or lin(COLOURS[fogPick])
                if col then pcall(function() c:SetFogInscatteringColor(col) end); n = n + 1 end
                -- (the fog toward the sun has its own colour, and it's what tints the far hills
                -- on a sunny map: coloured too)
                local dcol = (fogPick == "Normal") and fogOrig[k .. "d"] or lin(COLOURS[fogPick])
                if dcol then pcall(function() c:SetDirectionalInscatteringColor(dcol) end) end
            end
        end
    end)
    return n
end
local function applySunColour()
    local n = 0
    pcall(function()
        for _, c in ipairs(FindAllOf("DirectionalLightComponent") or {}) do
            if valid(c) then
                local k = OK.keyOf(c)
                if not sunOrig[k] then pcall(function() local o = c.LightColor; sunOrig[k] = { R = o.R / 255, G = o.G / 255, B = o.B / 255, A = 1 } end) end
                local col = (sunPick == "Normal") and sunOrig[k] or lin(COLOURS[sunPick])
                if col then pcall(function() c:SetLightColor(col, true) end); n = n + 1 end
            end
        end
    end)
    return n
end
add({ key = "w_fogcol", page = P_WORLD, label = "Fog colour", options = { "Normal", "Black", "White", "Green", "Red", "Purple", "Blue", "Cyan", "Gold", "Pink" },
    get = function() return fogPick end, set = function(v) fogPick = v; flog("fog colour %s (%d fog(s))", v, applyFogColour()) end })
add({ key = "w_suncol", page = P_WORLD, label = "Sun colour", options = { "Normal", "Black", "White", "Red", "Green", "Blue", "Purple", "Cyan", "Gold", "Pink", "Pale" },
    get = function() return sunPick end, set = function(v) sunPick = v; flog("sun colour %s (%d light(s))", v, applySunColour()) end })
-- (put back on at once after the sky changes: a time of day, another map's sky)
state.sunColourApply = function()
    if fogPick ~= "Normal" then applyFogColour() end
    if sunPick ~= "Normal" then applySunColour() end
end
OK.addTickJob("funSkyColours", 5.0, function()
    if fogPick ~= "Normal" then applyFogColour() end
    if sunPick ~= "Normal" then applySunColour() end
end)

------------------------------------------------------------------------------------------
-- FUN: cars
------------------------------------------------------------------------------------------
local cars = { mode = "Normal", explode = "Off", rain = "Off", touched = {}, speed = {}, boomed = {}, rained = {} }
OK.onWorldChange(function() cars.touched, cars.speed, cars.boomed, cars.rained = {}, {}, {}, {} end)
add({ key = "f_cars", page = P_FUN, label = "What cars do", options = { "Normal", "Chase you", "Magnet (pulled to Player 1)", "Float away" },
    get = function() return cars.mode end, set = function(v) cars.mode = v; flog("cars: %s", v) end })
add({ key = "f_carboom", page = P_FUN, label = "Cars explode when they hit something", options = { "Off", "On" },
    get = function() return cars.explode end, set = function(v) cars.explode = v end })
local function carNear(maxD)
    local out = {}
    local list = wx().carList and wx().carList() or {}
    local players = playerLocs()
    for _, v in ipairs(list) do
        local l = valid(v) and locOf(v)
        if l then
            for _, p in ipairs(players) do
                local d = math.sqrt(dist2(p.l, l))
                if d < maxD then out[#out + 1] = { v = v, l = l, d = d, p = p } break end
            end
        end
    end
    table.sort(out, function(a, b) return a.d < b.d end)
    return out
end
OK.addTickJob("funCars", 0.1, function()
    local W = wx()
    if not W.fling then return end
    local mode = cars.mode
    if cars.lastMode and cars.lastMode ~= mode then
        for k, v in pairs(cars.touched) do
            if valid(v) then pcall(function() v:K2_GetRootComponent():SetEnableGravity(true) end) end
            cars.touched[k] = nil
        end
    end
    cars.lastMode = mode
    if mode ~= "Normal" then
        local list = carNear(mode == "Float away" and 5000 or 7000)
        for idx, e in ipairs(list) do
            if idx > 8 then break end
            local k = OK.keyOf(e.v)
            if mode == "Float away" then
                if not cars.touched[k] then
                    cars.touched[k] = e.v
                    W.fling(e.v, { X = 0, Y = 0, Z = 150 }, true)
                    pcall(function() e.v:K2_GetRootComponent():SetEnableGravity(false) end)
                end
            elseif mode:find("Magnet") then
                -- magnet: pulled in to a ring round Player 1 and held there, floating
                local p1 = getPawn(OK.player1Controller())
                local c = valid(p1) and locOf(p1)
                if c then
                    local dx, dy = e.l.X - c.X, e.l.Y - c.Y
                    local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                    local ring = CFG.CAR_MAGNET_RING or 1300
                    local pull = (d - ring) * 2.2
                    pull = math.max(-900, math.min(2200, pull))
                    -- round and round the ring, a little above the ground
                    local tx, ty = -dy / d, dx / d
                    local up = ((c.Z + 250) - e.l.Z) * 2
                    pcall(function() e.v:K2_GetRootComponent():SetEnableGravity(false) end)
                    W.fling(e.v, { X = -dx / d * pull + tx * 500, Y = -dy / d * pull + ty * 500, Z = math.max(-400, math.min(400, up)) }, true)
                    cars.touched[k] = e.v
                end
            else
                -- chase: they drive at the nearest player and swerve past, never closer than ~6 m
                local target = e.p.l
                local dx, dy = target.X - e.l.X, target.Y - e.l.Y
                local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                local keep = CFG.CAR_CHASE_GAP or 600
                local vx, vy = dx / d, dy / d
                if d < keep * 2.5 then
                    -- close: veer round the player instead of into them
                    local ks = tostring(OK.keyOf(e.v)); local side = (ks:byte(#ks) % 2 == 0) and 1 or -1
                    vx, vy = vx * 0.3 + (-dy / d) * side, vy * 0.3 + (dx / d) * side
                end
                local sp = (d < keep) and 600 or 1700
                local vz = 0
                pcall(function() vz = e.v:GetVelocity().Z end)
                W.fling(e.v, { X = vx * sp, Y = vy * sp, Z = math.min(vz, 200) }, true)
                cars.touched[k] = e.v
            end
        end
    else
        -- back to normal: gravity back on for floaters and magnet cars
        for k, v in pairs(cars.touched) do
            if valid(v) then pcall(function() v:K2_GetRootComponent():SetEnableGravity(true) end) end
            cars.touched[k] = nil
        end
    end
    -- explode on a hard hit: a sudden stop at speed
    if cars.explode == "On" and W.gameExplosion then
        for _, e in ipairs(carNear(8000)) do
            local k = OK.keyOf(e.v)
            local okV, vel = pcall(function() return e.v:GetVelocity() end)
            local sp = okV and math.sqrt(vel.X ^ 2 + vel.Y ^ 2 + vel.Z ^ 2) or 0
            local was = cars.speed[k]
            cars.speed[k] = sp
            if was and was > 900 and sp < was * 0.35 and not cars.boomed[k] then
                cars.boomed[k] = true
                local by = e.p and e.p.pawn
                pcall(W.gameExplosion, e.l, by)
                logOnce("carboom", "a car hit something at speed and blew up")
            end
        end
    end
end)
------------------------------------------------------------------------------------------
-- FUN: random animals (overloaded if you like)
------------------------------------------------------------------------------------------
local animals = { mode = "Off", overload = "Off", list = {} }
OK.onWorldChange(function() animals.list = {} end)
local ANIMAL_WORDS = { "cow", "bull", "animal", "dog", "pig", "sheep", "horse", "chicken", "goat" }
add({ key = "f_animals", page = P_FUN, label = "Random animals turn up", options = { "Off", "Some", "Lots" },
    get = function() return animals.mode end, set = function(v) animals.mode = v end })
add({ key = "f_animalboom", page = P_FUN, label = "...and they're overloaded (glowing, then they blow)", options = { "Off", "On" },
    get = function() return animals.overload end, set = function(v) animals.overload = v end })
local ANIMAL_EVERY = { ["Off"] = 0, ["Some"] = 6, ["Lots"] = 1.5 }
OK.addTickJob("funAnimals", 0.5, function()
    local every = ANIMAL_EVERY[animals.mode] or 0
    if every <= 0 or os.clock() < (animals.at or 0) or not state.spawnNpcAt then return end
    animals.at = os.clock() + every
    local types = {}
    for _, t in ipairs(state.npcTypes and state.npcTypes() or {}) do
        local l = t:lower()
        for _, w in ipairs(ANIMAL_WORDS) do if l:find(w) then types[#types + 1] = t break end end
    end
    if #types == 0 then logOnce("noanimals", "random animals: no animals known yet (visit a farm map once)") return end
    local players = playerLocs()
    if #players == 0 then return end
    local p = players[math.random(#players)]
    local a = math.random() * 2 * math.pi
    local r = 1500 + math.random() * 2500
    local at = { X = p.l.X + math.cos(a) * r, Y = p.l.Y + math.sin(a) * r, Z = p.l.Z + 200 }
    local npc = state.spawnNpcAt(types[math.random(#types)], at, math.random() * 360)
    if npc then
        animals.list[#animals.list + 1] = npc
        if animals.overload == "On" and state.overloadOn then
            local who = p.pawn
            OK.later(1.0, "animalOverload", function() if valid(npc) then pcall(state.overloadOn, 1, who, npc, 0) end end)
        end
        while #animals.list > 15 do
            local old = table.remove(animals.list, 1)
            if valid(old) then pcall(function() old:K2_DestroyActor() end) end
        end
    end
end)

-- (Brain colours and DNA like the original game: taken out in build 222 - it never worked in game)

;(function()
    -- Car horns: as they are, muted (the horn sounds turned to nothing), or a car that honks
    -- gets thrown into the air (once every few seconds per car)
    local horn = { mode = "Normal", hooked = false, last = {}, cues = nil, vol = {} }
    local function hornCues()
        if horn.cues then return horn.cues end
        horn.cues = {}
        pcall(function()
            for _, c in ipairs(FindAllOf("SoundCue") or {}) do
                if valid(c) and OK.nameOf(c):lower():find("vehicle_horn", 1, true) then horn.cues[#horn.cues + 1] = c end
            end
        end)
        return horn.cues
    end
    local function applyMute(on)
        horn.cues = nil
        for _, c in ipairs(hornCues()) do
            local k = OK.keyOf(c)
            if horn.vol[k] == nil then pcall(function() horn.vol[k] = c.VolumeMultiplier end) end
            pcall(function() c.VolumeMultiplier = on and 0.0 or (horn.vol[k] or 1.0) end)
        end
        flog("car horns %s (%d horn sounds)", on and "muted" or "back", #hornCues())
    end
    local function hookHonk()
        if horn.hooked then return end
        horn.hooked = true
        for _, fn in ipairs({ "/Script/BFGCore.BFGBasicVehicle:HonkAtObstacleInFront", "/Script/BFGCore.BFGWheeledVehicle:HonkAtObstacleInFront" }) do
            local okH, err = pcall(RegisterHook, fn, function(ctx)
                if horn.mode ~= "Honk and get thrown" then return end
                local v = nil
                pcall(function() v = ctx:get() end)
                if not valid(v) then return end
                local k = OK.keyOf(v)
                if os.clock() < (horn.last[k] or 0) then return end
                horn.last[k] = os.clock() + (CFG.HONK_THROW_COOLDOWN or 6)
                OK.later(0, "honkThrow", function()
                    if valid(v) and wx().fling then
                        pcall(wx().fling, v, { X = math.random(-300, 300), Y = math.random(-300, 300), Z = CFG.HONK_THROW_UP or 1800 }, true)
                    end
                end)
            end)
            flog("car horns: watching %s %s", fn:match(":(.+)$"), okH and "" or ("(couldn't: " .. tostring(err) .. ")"))
        end
    end
    -- the game sounds its horns from inside its own code (the honk call never reaches the
    -- mod), so a car is caught honking by its horn sound playing
    local audioCls = nil
    OK.addTickJob("hornWatch", 0.4, function()
        if horn.mode ~= "Honk and get thrown" or not state.wheelCars then return end
        audioCls = audioCls or StaticFindObject("/Script/Engine.AudioComponent")
        for _, v in ipairs(state.wheelCars() or {}) do
            if valid(v) then
                local k = OK.keyOf(v)
                if os.clock() >= (horn.last[k] or 0) then
                    -- (the car's own "obstacle in front" state says when it honks: m_bShouldHonk)
                    local honk = false
                    pcall(function() honk = v.m_obstacleInFront.m_bShouldHonk == true end)
                    if honk then
                        horn.last[k] = os.clock() + (CFG.HONK_THROW_COOLDOWN or 6)
                        if wx().fling then pcall(wx().fling, v, { X = math.random(-300, 300), Y = math.random(-300, 300), Z = CFG.HONK_THROW_UP or 1800 }, true) end
                        if (horn.n or 0) < 5 then horn.n = (horn.n or 0) + 1; flog("car horns: %s honked (obstacle in front) and was thrown", OK.shortName(v:GetClass())) end
                    end
                    if not honk then pcall(function()
                        for _, c in ipairs(v:K2_GetComponentsByClass(audioCls) or {}) do
                            local cc = c
                            if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end
                            if valid(cc) and cc:IsPlaying() then
                                local okS, snd = pcall(function() return OK.nameOf(cc.Sound):lower() end)
                                if okS and snd and snd:find("horn", 1, true) then
                                    horn.last[k] = os.clock() + (CFG.HONK_THROW_COOLDOWN or 6)
                                    if wx().fling then pcall(wx().fling, v, { X = math.random(-300, 300), Y = math.random(-300, 300), Z = CFG.HONK_THROW_UP or 1800 }, true) end
                                    if (horn.n or 0) < 5 then horn.n = (horn.n or 0) + 1; flog("car horns: %s honked and was thrown", OK.shortName(v:GetClass())) end
                                    return
                                end
                            end
                        end
                    end) end
                end
            end
        end
    end)
    OK.onWorldChange(function()
        horn.last = {}
        if horn.mode == "Muted" then OK.later(6, "hornMute", function() applyMute(true) end) end
    end)
    -- ("Honk and get thrown" is gone: thrown cars left their roads and drove off anywhere)
    add({ key = "f_horns", page = P_FUN, label = "Car horns", options = { "Normal", "Muted" },
        get = function() return horn.mode end,
        set = function(v)
            if v ~= "Muted" then v = "Normal" end
            local was = horn.mode
            horn.mode = v
            if v == "Muted" then applyMute(true) elseif was == "Muted" then applyMute(false) end
        end })
end)()

log("Update 3 trainer options loaded (Combat & Powers, Fun, World, Players)")


------------------------------------------------------------------------------------------
-- Matrix mode (TEST): anyone who comes after a player turns into a Majestic agent on the
-- spot (the agents are loaded in the main menu once they've been met)
------------------------------------------------------------------------------------------
;(function()
    local AGENTS = {
        "/Game/Blueprints/Character/Humanoids/Enemies/BP_Character_Enemy_Majestic_AlienTechPistol.BP_Character_Enemy_Majestic_AlienTechPistol_C",
        "/Game/Blueprints/Character/Humanoids/Enemies/BP_Character_Enemy_Majestic_AlienTechRifle.BP_Character_Enemy_Majestic_AlienTechRifle_C",
        "/Game/Blueprints/Character/Humanoids/Enemies/BP_Character_Enemy_Majestic_Tommy.BP_Character_Enemy_Majestic_Tommy_C",
    }
    for _, a in ipairs(AGENTS) do
        if state.bankAdd then state.bankAdd(a) end
        if state.warmAdd then state.warmAdd(a) end   -- (made once in the menu: then a swap is safe)
    end
    local mx = { mode = "Off", n = 0, done = {} }
    add({ key = "f_matrix", page = P_FUN, label = "Matrix mode: anyone on full alert or after you becomes a Majestic agent (TEST)", options = { "Off", "On" },
        get = function() return mx.mode end, set = function(v) mx.mode = v; flog("Matrix mode %s", v) end })
    OK.onWorldChange(function() mx.n, mx.done, mx.noneLogged = 0, {}, nil end)
    OK.addTickJob("f_matrix", 0.7, function()
        if mx.mode ~= "On" or mx.n >= (CFG.MATRIX_MAX or 40) then return end
        local players = {}
        for _, pc in ipairs({ OK.player1Controller(), state.p2, state.extraPlayers and state.extraPlayers[3], state.extraPlayers and state.extraPlayers[4] }) do
            local pw = valid(pc) and getPawn(pc)
            if valid(pw) then players[OK.keyOf(pw)] = pw end
        end
        for _, n in ipairs(state.wheelNpcs and state.wheelNpcs() or {}) do
            local k = valid(n) and OK.keyOf(n)
            local nm = ""
            if k then pcall(function() nm = OK.nameOf(n:GetClass()) end) end
            -- (never the people the mod made: spawned ones and bodyguards)
            local mine = k and ((state.modSpawned and state.modSpawned[k]) or (state.guards and state.guards[k]))
            if k and not mine and not mx.done[k] and not nm:find("Majestic", 1, true) and not nm:find("Boss", 1, true) and not nm:find("PowerSuit", 1, true)
                and nm:find("Humanoids", 1, true) and not (state.deadChar and state.deadChar(n)) then
                local tgt, st = nil, nil
                pcall(function() tgt = state.bbOf(n:GetController()):GetValueAsObject(FName("AttackTarget")) end)
                -- (the NPC's own state: the voice component keeps m_currentAIState; 3 = Alert, 7 = Coward/panicking)
                pcall(function()
                    local c = n:GetComponentByClass(StaticFindObject("/Script/BFGCore.BFGActorComponent_NPCBehaviorVO"))
                    if valid(c) then st = c.m_currentAIState end
                end)
                if st == nil then pcall(function() st = n.m_eBehaviourState end) end
                local alerted = (st == 3 or st == 7)
                -- (a holstered gun counts: a calm cop's gun is in its list, not in their hand)
                local unarmed = true
                if alerted then pcall(function()
                    local eq = n.m_pEquipmentManagerComponent
                    if valid(eq) and (eq.m_aWeaponList:GetArrayNum() > 0 or eq.m_apCurrentlyEquipWeapons:GetArrayNum() > 0) then unarmed = false end
                end) end
                if (tgt and valid(tgt) and players[OK.keyOf(tgt)]) or (alerted and unarmed and CFG.MATRIX_ON_ALERT ~= false) then
                    flog("Matrix mode: %s -> agent (state %s, unarmed %s)", nm, tostring(st), tostring(unarmed))
                    mx.done[k] = true
                    -- only an agent kind that's already on this map (everything it needs is in
                    -- memory): making one that isn't loaded its whole body from disk mid-game and
                    -- hung the game
                    local ready = {}
                    for _, ap in ipairs(AGENTS) do
                        local c0 = StaticFindObject(ap)
                        local short = ap:match("%.([^%.]+)$") or ""
                        -- (one already walking this map only: a menu-warmed one hung the game again
                        -- in build 219, so the warmed ones are only used with MATRIX_USE_WARMED = true)
                        if valid(c0) and (#(FindAllOf(short) or {}) > 0 or (CFG.MATRIX_USE_WARMED == true and state.warmed and state.warmed[ap])) then ready[#ready + 1] = c0 end
                    end
                    local cls = ready[1] and ready[math.random(#ready)] or nil
                    if not cls then
                        if not mx.noneLogged then mx.noneLogged = true; flog("Matrix mode: no Majestic agent on this map yet: nobody is swapped here") end
                        return
                    end
                    local l, r = n:K2_GetActorLocation(), n:K2_GetActorRotation()
                    local yaw = math.rad(r.Yaw or 0)
                    local xf = { Rotation = { X = 0, Y = 0, Z = math.sin(yaw / 2), W = math.cos(yaw / 2) }, Translation = { X = l.X, Y = l.Y, Z = l.Z + 10 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
                    -- (hidden and switched off, not destroyed: the crowd system still owns them, and
                    -- destroying one under it hung the game)
                    -- (each step written down first: the log ends at the step that hangs)
                    flog("Matrix mode: step 1 - the person's brain off, hidden")
                    pcall(function() n:GetController().BrainComponent:StopLogic("Matrix") end)
                    pcall(function() n:SetActorHiddenInGame(true) end)
                    pcall(function() n:SetActorEnableCollision(false) end)
                    -- (not frozen any more: a person at time 0 under the crowd system may be what hung it)
                    if CFG.MATRIX_FREEZE == true then pcall(function() n.CustomTimeDilation = 0.0 end) end
                    flog("Matrix mode: step 2 - making %s", OK.nameOf(cls))
                    -- (made from the game-thread queue, like the trainer's spawner: made inside this
                    -- job, the game hung)
                    local function make()
                        local okS, a = pcall(function()
                            local st = OK.getStatics()
                            local d = st:BeginDeferredActorSpawnFromClass(OK.getWorld(), cls, xf, 1, nil)
                            return st:FinishSpawningActor(d, xf)
                        end)
                        flog("Matrix mode: step 3 - made: %s", tostring(okS and valid(a)))
                        if okS and valid(a) then
                            pcall(function() a:SpawnDefaultController() end)
                            flog("Matrix mode: step 4 - its brain on")
                            mx.n = mx.n + 1
                            if state.playFx then pcall(state.playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/Holobob/PFX_HolobobSwirl_start.PFX_HolobobSwirl_start", l, 1.0) end   -- (the disguise's swirl as one becomes an agent)
                        end
                    end
                    if CFG.SPAWN_IN_QUEUE ~= false and type(ExecuteInGameThread) == "function" then ExecuteInGameThread(function() pcall(make) end) else make() end
                    return   -- (one a moment)
                end
            end
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- (TEST) Weapon damage sliders. The game's damage table (DT_DamageModifiers) is kept in the
-- game state as a cache: weapon type -> armour type -> multiplier. The trainer scales a
-- weapon type's multipliers (only the ones that already do damage, so a gun that can't hurt
-- buildings still can't), or lets every weapon hurt buildings. The original values are kept
-- and put back at 1x. The weapon types are in the table's row order (Keaton's export).
------------------------------------------------------------------------------------------
;(function()
    local TYPES = {   -- (row order = the enum's numbers)
        { n = 2, label = "Zap-O-Matic" }, { n = 3, label = "Disintegrator Ray" }, { n = 4, label = "Ion Detonator" },
        { n = 6, label = "Saucer Death Ray" }, { n = 7, label = "Saucer Sonic Boom" }, { n = 8, label = "Saucer Quantum Deconstructor" },
        { n = 18, label = "Anal Probe" }, { n = 1, label = "Everything else (enemy guns, Crypto's shots)" },
    }
    local BUILDING = { 6, 7 }
    local OPTS = { "0.25x", "0.5x", "1x", "1.5x", "2x", "3x", "5x", "10x" }
    local dm = { scale = {}, base = {}, buildings = "Off", logged = false }
    local function cache()
        local c = nil
        pcall(function() c = OK.getWorld().GameState.m_pDamageModifiers end)
        return valid(c) and c or nil
    end
    local function apply()
        local c = cache()
        if not c then return false end
        local ok, err = pcall(function()
            c.m_aModifiersByWeapon:ForEach(function(k, e)
                local w = k:get()
                local entry = e:get()
                if not valid(entry) then return end
                entry.m_aModifersByArmorType:ForEach(function(k2, v)
                    local a, id = k2:get(), nil
                    id = w .. ":" .. a
                    if dm.base[id] == nil then dm.base[id] = v:get() end
                    local base = dm.base[id]
                    local s = tonumber((dm.scale[w] or "1x"):match("[%d%.]+")) or 1
                    local val = base * s
                    -- (armour 8 = Crypto on foot, 9 = his saucer: "Damage to Crypto" scales those)
                    if (a == 8 or a == 9) and dm.toCrypto then val = val * dm.toCrypto end
                    if dm.buildings == "On" and base == 0 and (a == BUILDING[1] or a == BUILDING[2]) and w >= 2 and w ~= 5 then val = s end
                    if v:get() ~= val then v:set(val) end
                end)
            end)
        end)
        if not dm.logged then
            dm.logged = true
            local lines = {}
            pcall(function()
                c.m_aModifiersByWeapon:ForEach(function(k, e)
                    local parts = {}
                    pcall(function() e:get().m_aModifersByArmorType:ForEach(function(k2, v) parts[#parts + 1] = k2:get() .. "=" .. v:get() end) end)
                    lines[#lines + 1] = k:get() .. ": " .. table.concat(parts, " ")
                end)
            end)
            flog("Damage table %s (%d weapon types): %s", ok and "read" or ("failed: " .. tostring(err)), #lines, table.concat(lines, " | "))
        end
        return ok
    end
    for _, t in ipairs(TYPES) do
        -- (one weapon's slider: on the Projectiles page with its shots; the ones that cover
        -- many weapons stay on Combat)
        add({ key = "x_dmg" .. t.n, page = (t.n == 1) and P_COMBAT or 8, label = "Damage: " .. t.label, options = OPTS,
            get = function() return dm.scale[t.n] or "1x" end,
            set = function(v) dm.scale[t.n] = v; apply(); flog("Damage %s %s", t.label, v) end })
    end
    -- (human guns: the mod fires them, so it scales their shots itself; the game's table
    -- above files them under "Everything else", which also moves the enemies' guns)
    -- (the "Human guns vs people" row was taken out: human guns use the game's own damage)
    state.humanGunReal = false
    add({ key = "x_dmgcrypto", page = P_COMBAT, label = "Damage to Crypto (on foot and in the saucer)", options = OPTS,
        get = function() return dm.toCryptoLabel or "1x" end,
        set = function(v)
            dm.toCryptoLabel = v
            dm.toCrypto = tonumber(v:match("[%d%.]+")) or 1
            apply(); flog("Damage to Crypto %s", v)
        end })
    add({ key = "x_dmghuman", page = P_COMBAT, label = "Damage: human guns Crypto fires", options = OPTS,
        get = function() return dm.human or "1x" end,
        set = function(v) dm.human = v; state.humanGunDmg = tonumber(v:match("[%d%.]+")) or 1; flog("Damage human guns %s", v) end })
    -- (row removed: redundant)
    ;(function(e) end)({ key = "x_dmgbuild", page = P_COMBAT, label = "Every weapon hurts buildings (TEST)", options = { "Off", "On" },
        get = function() return dm.buildings end, set = function(v) dm.buildings = v; apply() end })
    OK.onWorldChange(function() dm.base, dm.logged = {}, false end)
    -- (re-applied now and then: a new map brings a new game state)
    OK.addTickJob("dmgSliders", 3.0, function()
        local any = dm.buildings == "On" or (dm.toCrypto ~= nil and dm.toCrypto ~= 1)
        for _, v in pairs(dm.scale) do if v ~= "1x" then any = true end end
        if any or not dm.logged then apply() end
    end)
end)()

------------------------------------------------------------------------------------------
-- (TEST) PVP extras on the Co-op page:
--   the Zap-O-Matic hurts the other players (the game never lets a player's zap hit a player:
--   whoever is in front of a zapping player, close to their aim and in reach, takes the hits)
--   PK can grab the other players: hold PK at another Crypto with nothing else lifted and they
--   float in front of you, steered with your aim; let go and they're thrown where you look.
------------------------------------------------------------------------------------------
;(function()
    local function controllers()
        local out = {}
        for i, pc in ipairs({ OK.player1Controller(), state.p2, state.extraPlayers and state.extraPlayers[3], state.extraPlayers and state.extraPlayers[4] }) do
            local pw = valid(pc) and getPawn(pc)
            if valid(pw) then out[#out + 1] = { i = i, pc = pc, pw = pw } end
        end
        return out
    end
    local function camOf(pc)
        local l, r
        pcall(function() l = pc.PlayerCameraManager:GetCameraLocation(); r = pc.PlayerCameraManager:GetCameraRotation() end)
        if not (l and r) then return nil end
        local cp, sp = math.cos(math.rad(r.Pitch)), math.sin(math.rad(r.Pitch))
        return { X = l.X, Y = l.Y, Z = l.Z }, { X = cp * math.cos(math.rad(r.Yaw)), Y = cp * math.sin(math.rad(r.Yaw)), Z = sp }
    end
    local function locOf(a)
        local ok, l = pcall(function() return a:K2_GetActorLocation() end)
        return (ok and l and type(l.X) == "number") and { X = l.X, Y = l.Y, Z = l.Z } or nil
    end
    -- the other player closest to where this one aims (within range and a narrow cone)
    local function aimedPlayer(me, list, range, cone)
        local cl, fwd = camOf(me.pc)
        if not cl then return nil end
        local best, bestDot = nil, cone
        for _, o in ipairs(list) do
            if o.i ~= me.i then
                local l = locOf(o.pw)
                if l then
                    local dx, dy, dz = l.X - cl.X, l.Y - cl.Y, l.Z - cl.Z
                    local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                    if d > 1 and d < range then
                        local dot = (dx * fwd.X + dy * fwd.Y + dz * fwd.Z) / d
                        if dot > bestDot then best, bestDot = o, dot end
                    end
                end
            end
        end
        return best
    end
    local function hurt(victim, amount, by)
        if state.cantHurt and state.cantHurt(victim) then return end
        local hs = OK.stat(victim, "m_pHealthStat")
        local r0 = hs and OK.healthRatio(victim)
        if state.gameDamage then pcall(state.gameDamage, victim, amount, by) end
        local r1 = hs and OK.healthRatio(victim)
        if type(r0) == "number" and type(r1) == "number" and r1 >= r0 - 0.0001 then
            local mx = nil
            pcall(function() mx = hs.m_fMaxValue end)
            r1 = r0 - amount / ((type(mx) == "number" and mx > 0) and mx or 100)
            pcall(OK.setRatio, hs, math.max(0, r1))
        end
        if state.trPVP == "Deathless" and type(r1) == "number" and r1 < 0.1 then pcall(OK.setRatio, hs, 0.1) end
    end
    local zapLogged = false
    OK.addTickJob("pvpZap", 0.15, function()
        if not (state.trPVP and state.trPVP ~= "Off") then return end
        local list = controllers()
        if #list < 2 then return end
        for _, me in ipairs(list) do
            local firing = OK.kbDown(me.pc, "Gamepad_RightTrigger") or (me.i == 1 and OK.kbDown(me.pc, "LeftMouseButton"))
            if firing then
                local wn = ""
                pcall(function() wn = OK.nameOf(OK.arrayToList(me.pw.m_pEquipmentManagerComponent:GetCurrentWeapons())[1]) end)
                if wn:find("ZapOMatic", 1, true) or wn:find("Zap_O_Matic", 1, true) or wn:find("Zap%-O%-Matic") then
                    local v = aimedPlayer(me, list, CFG.PVP_ZAP_RANGE or 2600, CFG.PVP_ZAP_CONE or 0.97)
                    if v then
                        hurt(v.pw, (CFG.PVP_ZAP_PER_SEC or 14) * 0.15, me.pw)
                        if not zapLogged then zapLogged = true; flog("PVP: Player %d's Zap-O-Matic hit Player %d", me.i, v.i) end
                    end
                end
            end
        end
    end)

    local pkp = { mode = "On", grab = {} }   -- (on: with one other player, RB at them lifts them)   -- grab[grabber slot] = { v = victim entry, dist }
    add({ key = "x_pkplayers", page = 12, label = "PK can grab the other players", options = { "Off", "On" },
        get = function() return pkp.mode end, set = function(v) pkp.mode = v; flog("PK grabs players %s", v) end })
    local function letGo(slot, throw)
        local g = pkp.grab[slot]
        pkp.grab[slot] = nil
        if not g or not valid(g.v.pw) then return end
        pcall(function() g.v.pw.CharacterMovement:SetMovementMode(3, 0) end)   -- falling
        if throw and g.fwd then
            local k = CFG.PVP_PK_THROW or 1800
            pcall(function() g.v.pw:LaunchCharacter({ X = g.fwd.X * k, Y = g.fwd.Y * k, Z = g.fwd.Z * k + 350 }, true, true) end)
        end
        flog("PK: Player %d let go of Player %d", slot, g.v.i)
    end
    OK.onWorldChange(function() pkp.grab = {} end)
    OK.addTickJob("pkPlayers", 0.0, function()
        if pkp.mode ~= "On" then
            for s in pairs(pkp.grab) do letGo(s, false) end
            return
        end
        local list = controllers()
        if #list < 2 then return end
        for _, me in ipairs(list) do
            -- (RB itself: PK's own "holding" was only true with something picked up)
            local holding = (state.pkRB and state.pkRB[me.i]) or (state.pkHolding and state.pkHolding[me.i])
            pkp.was = pkp.was or {}
            local wasHeld = pkp.was[me.i]
            pkp.was[me.i] = holding
            local g = pkp.grab[me.i]
            state.pvpGrab = state.pvpGrab or {}
            state.pvpGrab[me.i] = g ~= nil
            -- (prototype crosshair 9, the PSI lock, over the player being lifted, on every
            -- player's screen; not in free cam)
            if state.texMarkerAt then
                local id = "pvpLock" .. me.i
                local victim = g and valid(g.v.pw) and g.v.pw or nil
                local hl = nil
                if victim and not state.freecamOn then
                    pcall(function() hl = victim.Mesh:GetSocketLocation(FName("head")) end)
                    if not (hl and (hl.X ~= 0 or hl.Y ~= 0)) then hl = locOf(victim) end
                end
                for _, v in ipairs(list) do
                    if hl then pcall(state.texMarkerAt, id .. "_" .. v.i, v.pc, CFG.PVP_LOCK_MARKER or "Crosshair_PSI_Lock", { X = hl.X, Y = hl.Y, Z = hl.Z + 60 }, CFG.PVP_LOCK_SIZE or 64)
                    elseif state.texMarkerHide then pcall(state.texMarkerHide, id .. "_" .. v.i) end
                end
            end
            if g then
                if not holding or not valid(g.v.pw) then letGo(me.i, true)
                else
                    -- the game's PK stays off while a player is held (it took whatever was near too)
                    pcall(function()
                        local ab = state.pkAbility and state.pkAbility[me.i]
                        if valid(ab) and ab.m_eAbilityState ~= 0 then
                            pcall(function() ab:OnAbilityEnd() end)
                            pcall(function() ab:SetState(0, true) end)
                            if not pkp.endLogged then pkp.endLogged = true; flog("PK: the game's own PK stopped while Player %d holds a player", me.i) end
                        end
                    end)
                    -- they float where you look, at the distance you grabbed them from
                    local cl, fwd = camOf(me.pc)
                    local l = locOf(g.v.pw)
                    if cl and l then
                        g.fwd = fwd
                        local to = { X = cl.X + fwd.X * g.dist, Y = cl.Y + fwd.Y * g.dist, Z = cl.Z + fwd.Z * g.dist }
                        local k = CFG.PVP_PK_PULL or 7
                        pcall(function()
                            local cm = g.v.pw.CharacterMovement
                            if cm.MovementMode ~= 5 then cm:SetMovementMode(5, 0) end   -- flying: no gravity
                            cm.Velocity = { X = (to.X - l.X) * k, Y = (to.Y - l.Y) * k, Z = (to.Z - l.Z) * k }
                        end)
                    end
                end
            elseif holding then
                -- (a player under the aim wins over whatever PK picked up at the same moment;
                -- it used to wait for PK to hold nothing, which it rarely did)
                local v = (not wasHeld) and aimedPlayer(me, list, CFG.PVP_PK_RANGE or 3000, CFG.PVP_PK_CONE or 0.96) or nil
                if not v and not wasHeld and not pkp.missLogged then
                    pkp.missLogged = true
                    flog("PK: Player %d held RB with no player in the aim (within %.0f cm, %.0f degrees)", me.i, CFG.PVP_PK_RANGE or 3000, math.deg(math.acos(CFG.PVP_PK_CONE or 0.96)))
                end
                local taken = false
                for _, og in pairs(pkp.grab) do if v and og.v.i == v.i then taken = true end end
                if v and not taken then
                    local cl = camOf(me.pc)
                    local l = locOf(v.pw)
                    if cl and l then
                        local d = math.sqrt((l.X - cl.X) ^ 2 + (l.Y - cl.Y) ^ 2 + (l.Z - cl.Z) ^ 2)
                        pkp.grab[me.i] = { v = v, dist = math.max(500, math.min(d, CFG.PVP_PK_HOLD or 1200)) }

                        flog("PK: Player %d grabbed Player %d", me.i, v.i)
                    end
                end
            end
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- Real-scan (in every snapshot, two or more players): what differs between the people, cars
-- and effects near the game's main player and those near the other player. Several of each
-- near each player are read the same way, and every reading whose usual value differs
-- between the two sides is written down: that's what the game does only around the main
-- player, and what the mod can then switch on for everyone.
------------------------------------------------------------------------------------------
;(function()
    local function majority(vals)
        local c, best, bn = {}, nil, 0
        for _, v in ipairs(vals) do c[v] = (c[v] or 0) + 1; if c[v] > bn then best, bn = v, c[v] end end
        return best, bn, #vals
    end
    local function b(fn) local ok, v = pcall(fn); if not ok then return "?" end; if type(v) == "userdata" then return "obj" end; return tostring(v) end
    local READ = {
        people = {
            hidden = function(a) return b(function() return a:IsHidden() end) end,
            tick = function(a) return b(function() return a:IsActorTickEnabled() end) end,
            meshVisible = function(a) return b(function() return a.Mesh:IsVisible() end) end,
            meshTick = function(a) return b(function() return a.Mesh:IsComponentTickEnabled() end) end,
            collision = function(a) return b(function() return a:GetActorEnableCollision() end) end,
            moveMode = function(a) return b(function() return a.CharacterMovement.MovementMode end) end,
            moveTick = function(a) return b(function() return a.CharacterMovement:IsComponentTickEnabled() end) end,
            controller = function(a) return b(function() return valid(a:GetController()) end) end,
            brainRunning = function(a) return b(function() return a:GetController().BrainComponent:IsRunning() end) end,
            timeDilation = function(a) return b(function() return math.floor((a.CustomTimeDilation or 1) * 100) / 100 end) end,
            animUpdate = function(a) return b(function() return a.Mesh.VisibilityBasedAnimTickOption end) end,
            lod = function(a) return b(function() return a.Mesh:GetPredictedLODLevel() end) end,
        },
        cars = {
            hidden = function(a) return b(function() return a:IsHidden() end) end,
            tick = function(a) return b(function() return a:IsActorTickEnabled() end) end,
            riders = function(a) return b(function() local out = {}; a:GetAttachedActors(out); local n = 0; for _ in pairs(out) do n = n + 1 end; return math.min(n, 3) end) end,
            physics = function(a) return b(function() return a:K2_GetRootComponent():IsSimulatingPhysics(FName("None")) end) end,
            collision = function(a) return b(function() return a:GetActorEnableCollision() end) end,
            timeDilation = function(a) return b(function() return math.floor((a.CustomTimeDilation or 1) * 100) / 100 end) end,
        },
        effects = {
            active = function(c) return b(function() return c:IsActive() end) end,
            visible = function(c) return b(function() return c:IsVisible() end) end,
            tick = function(c) return b(function() return c:IsComponentTickEnabled() end) end,
            hiddenInGame = function(c) return b(function() return c.bHiddenInGame end) end,
            lodLevel = function(c) return b(function() return c.LODLevel end) end,
            significant = function(c) return b(function() return c:GetCurrentSignificance() end) end,
        },
    }
    local function nearest(list, at, n, maxD)
        local picks = {}
        for _, a in ipairs(list) do
            local l = nil
            pcall(function() l = a:K2_GetActorLocation() end)
            if not l then pcall(function() l = a:K2_GetComponentLocation() end) end
            if l then
                local d = (l.X - at.X) ^ 2 + (l.Y - at.Y) ^ 2 + (l.Z - at.Z) ^ 2
                if d < maxD * maxD then picks[#picks + 1] = { a = a, d = d } end
            end
        end
        table.sort(picks, function(x, y) return x.d < y.d end)
        local out = {}
        for k = 1, math.min(n, #picks) do out[k] = picks[k].a end
        return out
    end
    state.realScan = function()
        local locs = playerLocs()
        if #locs < 2 then return end
        local gs = FindFirstOf("GameStateBase")
        local mainK = nil
        pcall(function() mainK = OK.keyOf(gs.m_pLastKnownPrimaryPlayerPawn) end)
        local mainAt, otherAt = nil, nil
        for _, pl in ipairs(locs) do
            if OK.keyOf(pl.pawn) == mainK then mainAt = pl.l elseif not otherAt then otherAt = pl.l end
        end
        if not (mainAt and otherAt) then log("  real-scan: main player not among the players"); return end
        local pools = {}
        pcall(function()
            local mine = {}
            for _, pl in ipairs(locs) do mine[OK.keyOf(pl.pawn)] = true end
            local ppl = {}
            for _, n in ipairs(wx().npcList and wx().npcList() or {}) do if valid(n) and not mine[OK.keyOf(n)] then ppl[#ppl + 1] = n end end
            pools.people = ppl
        end)
        pools.cars = (FindAllOf("BFGBasicVehicle") or {})
        pcall(function()
            local fx = {}
            for _, c in ipairs(FindAllOf("ParticleSystemComponent") or {}) do if valid(c) then fx[#fx + 1] = c end end
            pools.effects = fx
        end)
        for _, kind in ipairs({ "people", "cars", "effects" }) do
            local list = pools[kind] or {}
            local A = nearest(list, mainAt, 8, 4000)
            local B = nearest(list, otherAt, 8, 4000)
            local diffs = {}
            for field, fn in pairs(READ[kind]) do
                local va, vb = {}, {}
                for _, x in ipairs(A) do va[#va + 1] = fn(x) end
                for _, x in ipairs(B) do vb[#vb + 1] = fn(x) end
                local ma, na, ta = majority(va)
                local mb, nb, tb = majority(vb)
                if ma ~= mb then diffs[#diffs + 1] = string.format("%s %s(%d/%d) vs %s(%d/%d)", field, tostring(ma), na, ta, tostring(mb), nb, tb) end
            end
            table.sort(diffs)
            log("  real-scan %s (%d near main player / %d near the other): %s", kind, #A, #B, #diffs > 0 and table.concat(diffs, " | ") or "no difference found")
        end
    end
end)()

------------------------------------------------------------------------------------------
-- Wake the people near the other player. The real-scan found what differs: near the main
-- player people tick (move, animate, think) and have an AI controller; near the other
-- player they don't tick at all and have no controller (put to sleep, so P2's side felt
-- fake). Here people (and cars) near any player who aren't ticking are woken: ticking,
-- their mesh and movement ticking, and given their AI if they have none.
------------------------------------------------------------------------------------------
;(function()
    local W = { mode = CFG.WAKE_DEFAULT or "On", woke = 0, logAt = 0 }
    add({ key = "w_wake", page = P_WORLD or 4, label = "Wake sleeping people and cars near every player (test)", options = { "On", "Off" },
        get = function() return W.mode end, set = function(v) W.mode = v; flog("Wake near every player: %s", v) end })
    -- How: a person asleep near a player is given a tiny knock (0.01 damage): the game itself
    -- wakes a stand-in that is hurt (that's why shooting them made them real). Once awake,
    -- near any player, their per-person switch between real and stand-in is locked, so they
    -- stay real (the woken ones vanished again when the game switched them back). Let go once
    -- no player is near. If the knock doesn't wake one, it's switched on by hand as before.
    local comps, compsAt, locked, tried = {}, -10, {}, {}
    OK.onWorldChange(function() comps, compsAt, locked, tried = {}, -10, {}, {} end)
    local function compOf(n)
        if os.clock() - compsAt > 2.0 then
            compsAt = os.clock()
            comps = {}
            pcall(function()
                for _, c in ipairs(FindAllOf("BFGNetworkPathAgentComponent") or {}) do
                    local okO, o = pcall(function() return c:GetOwner() end)
                    if okO and valid(o) then comps[OK.keyOf(o)] = c end
                end
            end)
        end
        -- (the list is up to 2 s old: a part whose person was removed since is not handed out,
        -- calling into it took the game down - build 305's crash, last job wakeNear)
        local c = comps[OK.keyOf(n)]
        if c and valid(c) then return c end
        return nil
    end
    OK.addTickJob("wakeNear", 1.5, function()
        if W.mode ~= "On" then
            for k, c in pairs(locked) do if valid(c) then pcall(function() c:SetLODEnabled(true) end) end; locked[k] = nil end
            return
        end
        local locs = playerLocs()
        if #locs < 2 then
            for k, c in pairs(locked) do if valid(c) then pcall(function() c:SetLODEnabled(true) end) end; locked[k] = nil end
            return
        end
        local R2 = (CFG.WAKE_RADIUS or 12000) ^ 2
        local now = os.clock()
        local knocked, byHand, newLocks, freed = 0, 0, 0, 0
        local function nearAny(l, r2)
            for _, pl in ipairs(locs) do if dist2(l, pl.l) < r2 then return true end end
            return false
        end
        local dmgType = StaticFindObject("/Script/Engine.DamageType")
        local seen = {}
        for _, n in ipairs(wx().npcList and wx().npcList() or {}) do
            if valid(n) and not (state.deadChar and state.deadChar(n)) then
                local k = OK.keyOf(n)
                local l = locOf(n)
                if k and l and nearAny(l, R2) then
                    seen[k] = true
                    local okT, ticking = pcall(function() return n:IsActorTickEnabled() end)
                    if okT and ticking == false then
                        local t = tried[k]
                        if not t or (now - t.at > 3 and t.n < 2) then
                            tried[k] = { at = now, n = (t and t.n or 0) + 1 }
                            pcall(function() OK.getStatics():ApplyDamage(n, CFG.WAKE_KNOCK or 0.01, nil, nil, dmgType) end)
                            knocked = knocked + 1
                        elseif t.n >= 2 and now - t.at > 3 and not t.hand then
                            -- (the knock didn't wake them: switched on by hand)
                            t.hand = true
                            pcall(function() n:SetActorTickEnabled(true) end)
                            pcall(function() n.Mesh:SetComponentTickEnabled(true) end)
                            pcall(function() n.CharacterMovement:SetComponentTickEnabled(true) end)
                            local okC, c = pcall(function() return n:GetController() end)
                            if not (okC and valid(c)) then pcall(function() n:SpawnDefaultController() end) end
                            byHand = byHand + 1
                        end
                    elseif okT and ticking == true and not locked[k] and CFG.WAKE_LOCK ~= false then
                        local c = compOf(n)
                        if c then pcall(function() c:SetLODEnabled(false) end); locked[k] = c; newLocks = newLocks + 1 end
                    end
                end
            end
        end
        -- let go of the ones no player is near any more (or whose person is gone: a kept part
        -- is checked before anything is asked of it, it may have been removed with its person)
        local far2 = R2 * 1.7
        for k, c in pairs(locked) do
            local o, l = nil, nil
            if valid(c) then
                pcall(function() o = c:GetOwner() end)
                l = valid(o) and locOf(o)
            end
            if not (l and nearAny(l, far2)) then
                if valid(c) then pcall(function() c:SetLODEnabled(true) end) end
                locked[k] = nil
                tried[k] = nil
                freed = freed + 1
            end
        end
        if (knocked + byHand + newLocks + freed) > 0 and now >= W.logAt then
            W.logAt = now + 20
            local nl = 0
            for _ in pairs(locked) do nl = nl + 1 end
            flog("Wake: %d knocked awake, %d switched on by hand, %d newly kept real, %d let go (%d kept real now)", knocked, byHand, newLocks, freed, nl)
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- People's health bars on every player's screen. Each person's bar is the game's own little
-- widget, drawn on one player's screen only (its "owner player"); the other players never
-- saw it. A copy of the same widget (the game's own look) is put on each other player's
-- screen over that person, with the same fill and fade, while the original shows.
------------------------------------------------------------------------------------------
;(function()
    local M = { mode = CFG.NPC_BARS_ALL ~= false and "On" or "Off", copies = {}, scanAt = 0, shown = {} }
    add({ key = "w_npcbars", page = P_WORLD or 4, label = "People's health bars on every player's screen", options = { "On", "Off" },
        get = function() return M.mode end, set = function(v) M.mode = v end })
    local function allPcs()
        local out = {}
        for s = 1, 4 do local pc = slotPc(s); if valid(pc) then out[#out + 1] = pc end end
        return out
    end
    local function drop(key)
        for _, c in pairs(M.copies[key] or {}) do if valid(c.w) then pcall(function() c.w:RemoveFromParent() end) end end
        M.copies[key] = nil
    end
    OK.onWorldChange(function() M.copies, M.shown = {}, {} end)
    OK.addTickJob("npcBarsMirror", 0.033, function()
        local pcs = allPcs()
        if M.mode ~= "On" or #pcs < 2 then
            for k in pairs(M.copies) do drop(k) end
            return
        end
        local now = os.clock()
        -- (which bars are up: looked for 4 times a second)
        if now >= M.scanAt then
            M.scanAt = now + 0.25
            M.locs = playerLocs()
            local shown = {}
            for _, n in ipairs(wx().npcList and wx().npcList() or {}) do
                if valid(n) then
                    local comp = subObj(n, "m_pHealthBarComponent")
                    if comp then
                        local okW, w = pcall(function() return comp:GetUserWidgetObject() end)
                        if okW and valid(w) then
                            local vis, op = false, 0
                            pcall(function() vis = w:IsVisible(); op = w:GetRenderOpacity() end)
                            if vis and op > 0.02 then shown[OK.keyOf(n)] = { n = n, comp = comp, w = w }
                            elseif CFG.NPC_BARS_HURT_NEAR ~= false then
                                -- (the game shows a bar only to its owner player, and only while that
                                -- player is near: someone hurt near ANY player gets theirs on every
                                -- screen, the owner's included, even when the game hides its own)
                                local l = locOf(n)
                                local near = false
                                if l then for _, pl in ipairs(M.locs or {}) do if dist2(l, pl.l) < (CFG.NPC_BARS_NEAR or 3000) ^ 2 then near = true end end end
                                local r = near and OK.healthRatio and OK.healthRatio(n)
                                if r and r > 0.001 and r < 0.995 then shown[OK.keyOf(n)] = { n = n, comp = comp, w = w, all = true } end
                            end
                        end
                    end
                end
            end
            M.shown = shown
            for k in pairs(M.copies) do if not shown[k] then drop(k) end end
        end
        local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
        for k, e in pairs(M.shown) do
            if not (valid(e.n) and valid(e.w) and valid(e.comp)) or (state.deadChar and state.deadChar(e.n)) then
                drop(k); M.shown[k] = nil
            else
                local ownerLP = nil
                pcall(function() ownerLP = OK.keyOf(e.comp:GetOwnerPlayer()) end)
                local pct, op = nil, 1
                pcall(function() pct = e.w.Bar_NPCHP.Percent end)
                pcall(function() op = e.w:GetRenderOpacity() end)
                -- (the person's real health: the bar's own fill read empty until they were hit)
                local hr = OK.healthRatio and OK.healthRatio(e.n)
                if type(hr) == "number" then pct = hr end
                if e.all then op = 1 end
                local at = nil
                pcall(function() at = e.comp:K2_GetComponentLocation() end)
                M.copies[k] = M.copies[k] or {}
                for _, pc in ipairs(pcs) do
                    local lpk = nil
                    pcall(function() lpk = OK.keyOf(pc.Player) end)
                    if lpk and lpk == ownerLP and not e.all and M.copies[k][lpk] then
                        -- (the game's own bar is back for its owner: our copy there goes)
                        local c0 = M.copies[k][lpk]
                        if valid(c0.w) then pcall(function() c0.w:RemoveFromParent() end) end
                        M.copies[k][lpk] = nil
                    end
                    if lpk and (lpk ~= ownerLP or e.all) and at then
                        local ck = lpk
                        local c = M.copies[k][ck]
                        if not (c and valid(c.w)) then
                            local okC, w2 = pcall(function() return wbl:Create(OK.getWorld(), e.w:GetClass(), pc) end)
                            if okC and valid(w2) then
                                pcall(function() w2:AddToPlayerScreen(5) end)
                                pcall(function() w2:SetAlignmentInViewport({ X = 0.5, Y = 0.5 }) end)
                                pcall(function() w2:SetVisibility(4) end)
                                -- (told whose bar it is: its fill is bound to that person's health)
                                pcall(function() w2:SetWidgetComponent(e.comp) end)
                                pcall(function() w2:ShowWidget(true) end)
                                c = { w = w2 }
                                M.copies[k][ck] = c
                                if not M.logged then M.logged = true; flog("People's health bars: copies on the other players' screens (%s)", OK.shortName(e.w:GetClass()) or "?") end
                            end
                        end
                        if c and valid(c.w) then
                            local out = {}
                            local okP, on = pcall(function() return pc:ProjectWorldLocationToScreen(at, out, true) end)
                            if okP and on and type(out.X) == "number" then
                                pcall(function() c.w:SetPositionInViewport({ X = out.X, Y = out.Y }, true) end)
                                if c.pct ~= pct and pct then pcall(function() c.w.Bar_NPCHP:SetPercent(pct) end); c.pct = pct end
                                if c.op ~= op then pcall(function() c.w:SetRenderOpacity(op) end); c.op = op end
                                if c.hidden then pcall(function() c.w:SetVisibility(4) end); c.hidden = false end
                            elseif not c.hidden then
                                pcall(function() c.w:SetVisibility(1) end); c.hidden = true
                            end
                        end
                    end
                end
            end
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- Wanted response for the far player. The game sends police / soldiers / Majestic only
-- around its main player, so a player far from them was left alone while wanted. The mod
-- sends the same kind of response to them: out of sight (behind their camera, 70-95 m off,
-- on walkable ground when the game can find it), a few at a time, up to a cap for the level,
-- told to head toward that player. Ones the mod sent that end up far from everyone are
-- removed out of view; when the wanted level is gone they're removed once nobody is near.
------------------------------------------------------------------------------------------
;(function()
    local R = { mode = CFG.FAR_RESPONSE == false and "Off" or "On", sent = {}, nextAt = 0, calmSince = nil, logAt = 0 }
    add({ key = "w_farresponse", page = P_WORLD or 4, label = "Wanted response comes for the far player too (spawns out of sight)", options = { "On", "Off" },
        get = function() return R.mode end, set = function(v) R.mode = v; flog("Far player wanted response: %s", v) end })
    local KINDS = {
        [1] = { "BP_Character_Enemy_Cop_Base" },
        [2] = { "BP_Character_Enemy_Cop_Base", "BP_Character_Enemy_Cop_Sheriff" },
        [3] = { "BP_Character_Enemy_Soldier_Base", "BP_Character_Enemy_Soldier_Sergeant", "BP_Character_Enemy_Soldier_Rocket" },
        [4] = { "BP_Character_Enemy_Majestic_Base", "BP_Character_Enemy_Majestic_Tommy", "BP_Character_Enemy_Majestic_AlienTechRifle" },
    }
    local CAP = { 3, 5, 6, 6 }
    local function isEnemy(n)
        local nm = OK.nameOf(n) or ""
        return nm:find("Enemy_Cop", 1, true) or nm:find("Enemy_Soldier", 1, true) or nm:find("Enemy_Majestic", 1, true)
    end
    -- walkable ground near a spot (the game's navigation), or nil
    local function ground(p)
        local nav = StaticFindObject("/Script/NavigationSystem.Default__NavigationSystemV1")
        if not valid(nav) then return nil end
        local out = {}
        local ok, r = pcall(function() return nav:K2_ProjectPointToNavigation(OK.getWorld(), p, out, nil, nil, { X = 800, Y = 800, Z = 4000 }) end)
        if ok and r and type(out.X) == "number" then return { X = out.X, Y = out.Y, Z = out.Z + 100 } end
        out = {}
        ok = pcall(function() nav:K2_GetRandomReachablePointInRadius(OK.getWorld(), p, out, 1500, nil, nil) end)
        if ok and type(out.X) == "number" then return { X = out.X, Y = out.Y, Z = out.Z + 100 } end
        return nil
    end
    OK.onWorldChange(function() R.sent, R.calmSince = {}, nil end)
    OK.addTickJob("farResponse", 2.0, function()
        if R.mode ~= "On" or not state.inLiveMap or not state.spawnNpcAt then return end
        local locs = playerLocs()
        local now = os.clock()
        local lv = 0
        pcall(function() lv = FindFirstOf("GameStateBase"):GetAlertSystemManager():GetCurrentResponseLevelIndex() end)
        lv = math.max(0, math.min(4, lv or 0))
        -- tidy up the ones the mod sent
        if lv == 0 then R.calmSince = R.calmSince or now else R.calmSince = nil end
        local mine = 0
        for k, e in pairs(R.sent) do
            local l = valid(e.a) and locOf(e.a)
            local dead = not valid(e.a) or (state.deadChar and state.deadChar(e.a))
            local nearest = math.huge
            if l then for _, pl in ipairs(locs) do nearest = math.min(nearest, dist2(l, pl.l)) end end
            local calmGone = R.calmSince and now - R.calmSince > 30 and nearest > 6000 ^ 2
            if dead or not l or nearest > 15000 ^ 2 or calmGone then
                if valid(e.a) and not dead then pcall(function() e.a:K2_DestroyActor() end) end
                R.sent[k] = nil
            else
                mine = mine + 1
            end
        end
        if #locs < 2 or lv < 1 or now < R.nextAt then return end
        local mainKey = nil
        pcall(function() mainKey = OK.keyOf(FindFirstOf("GameStateBase").m_pLastKnownPrimaryPlayerPawn) end)
        local main = nil
        for _, pl in ipairs(locs) do if OK.keyOf(pl.pawn) == mainKey then main = pl end end
        if not main then return end
        local npcs = wx().npcList and wx().npcList() or {}
        for slot, pc in ipairs(controllers()) do
            local pw = getPawn(pc)
            local l = valid(pw) and OK.keyOf(pw) ~= mainKey and locOf(pw)
            if l and dist2(l, main.l) > (CFG.FAR_RESPONSE_FROM or 8000) ^ 2 then
                -- how many enemies already near them
                local near = 0
                for _, n in ipairs(npcs) do
                    if valid(n) and isEnemy(n) and not (state.deadChar and state.deadChar(n)) then
                        local nl = locOf(n)
                        if nl and dist2(nl, l) < 9000 ^ 2 then near = near + 1 end
                    end
                end
                local want = (CAP[lv] or 3) - near
                if want > 0 then
                    local yaw = 0
                    pcall(function() yaw = pc.PlayerCameraManager:GetCameraRotation().Yaw end)
                    local made = 0
                    for i = 1, math.min(2, want) do
                        local a = math.rad(yaw + 180 + (math.random() - 0.5) * 120)
                        local d = 7000 + math.random() * 2500
                        local spot = { X = l.X + math.cos(a) * d, Y = l.Y + math.sin(a) * d, Z = l.Z + 300 }
                        local g = ground(spot)
                        if g or CFG.FAR_RESPONSE_NO_NAV_OK == true then
                            local kinds = KINDS[lv]
                            local label = kinds[math.random(#kinds)]
                            -- (made from the game-thread queue: made inside the job, a spawn hung the game)
                            made = made + 1
                            state.spawnNpcAtQueued(label, g or spot, math.deg(a) + 180, function(npc)
                                if not valid(npc) then return end
                                R.sent[OK.keyOf(npc)] = { a = npc }
                                -- told to head for the player (their own senses take it from there)
                                pcall(function()
                                    local c = npc:GetController()
                                    c:MoveToLocation(l, 600, true, true, false, true, nil, true)
                                end)
                            end)
                        end
                    end
                    if made > 0 and now >= R.logAt then
                        R.logAt = now + 15
                        flog("Far player wanted response: %d sent toward player %d (wanted %d, %d already near, %d of the mod's out now)", made, slot, lv, near, mine + made)
                    elseif made == 0 and now >= R.logAt then
                        R.logAt = now + 15
                        flog("Far player wanted response: no walkable spot found out of sight of player %d this time", slot)
                    end
                end
            end
        end
        R.nextAt = now + (CFG.FAR_RESPONSE_EVERY or 5)
    end)
end)()

------------------------------------------------------------------------------------------
-- Heavier wanted levels (Combat page): at wanted level 3 rocket soldiers come too, at level 4
-- robots (power suits); and at level 4 the bosses one after another - Armquist, then
-- Robo-Prez, then Silhouette, looping - the next one a little after the last is beaten.
-- They're made out of sight behind a player and sent toward them; the ones left over are
-- removed out of view once the wanted level has been gone a while. Bosses only come when
-- they can be made safely (met this session, as the boss spawner).
------------------------------------------------------------------------------------------
;(function()
    local H = { rockets = "Off", robots = "Off", bosses = "Off", more = "Normal", sent = {}, nextAt = 0, boss = nil, bossN = 0, bossAt = 0, calmSince = nil, logAt = 0, missLogged = {}, seenSoldier = {} }
    -- more of everyone the wanted level sends: the mod tops up the enemies near the players to
    -- this many times what the game has out (the same kinds, as the level would)
    local MORE = { ["Normal"] = 1, ["x1.5"] = 1.5, ["x2"] = 2, ["x3"] = 3, ["x4"] = 4, ["x5"] = 5, ["x8"] = 8, ["x10 (chaos)"] = 10 }
    local KINDS = {
        [1] = { "BP_Character_Enemy_Cop_Base" },
        [2] = { "BP_Character_Enemy_Cop_Base", "BP_Character_Enemy_Cop_Sheriff" },
        [3] = { "BP_Character_Enemy_Soldier_Base", "BP_Character_Enemy_Soldier_Sergeant" },
        [4] = { "BP_Character_Enemy_Majestic_Base", "BP_Character_Enemy_Majestic_Tommy", "BP_Character_Enemy_Majestic_AlienTechRifle" },
    }
    add({ key = "c_alertmore", page = P_COMBAT, label = "Wanted level: how many enemies come (the mod tops up what the game sends)", options = { "Normal", "x1.5", "x2", "x3", "x4", "x5", "x8", "x10 (chaos)" },
        get = function() return H.more end, set = function(v) H.more = v; flog("Wanted level enemies: %s", v) end })
    add({ key = "c_alert3rockets", page = P_COMBAT, label = "Wanted level 3 also sends rocket soldiers", options = { "Off", "On" },
        get = function() return H.rockets end, set = function(v) H.rockets = v; flog("Wanted level 3 rocket soldiers: %s", v) end })
    add({ key = "c_alert4robots", page = P_COMBAT, label = "Wanted level 4 also sends robots (power suits)", options = { "Off", "On" },
        get = function() return H.robots end, set = function(v) H.robots = v; flog("Wanted level 4 robots: %s", v) end })
    add({ key = "c_alert4bosses", page = P_COMBAT, label = "Wanted level 4: bosses one after another (Armquist, Robo-Prez, Silhouette, looping)", options = { "Off", "On" },
        get = function() return H.bosses end, set = function(v) H.bosses = v; flog("Wanted level 4 bosses: %s", v) end })
    local BOSSES = { "BP_Character_Enemy_Boss_Armquist", "BP_Character_Enemy_Boss_Roboprez", "BP_Character_Enemy_BossSilhouette" }
    local function navSpot(p)
        local nav = StaticFindObject("/Script/NavigationSystem.Default__NavigationSystemV1")
        if not valid(nav) then return nil end
        local out = {}
        local ok, r = pcall(function() return nav:K2_ProjectPointToNavigation(OK.getWorld(), p, out, nil, nil, { X = 800, Y = 800, Z = 4000 }) end)
        if ok and r and type(out.X) == "number" then return { X = out.X, Y = out.Y, Z = out.Z + 100 } end
        return nil
    end
    -- one made behind a player's camera (or next to the game's own soldiers who just got out
    -- of their truck), sent toward them
    local function sendOne(label, pl, pc, near, far, kind, beside)
        local yaw = 0
        pcall(function() yaw = pc.PlayerCameraManager:GetCameraRotation().Yaw end)
        for _ = 1, 3 do
            local a = math.rad(yaw + 180 + (math.random() - 0.5) * 140)
            local d = near + math.random() * (far - near)
            local spot
            if beside then
                local ba = math.random() * math.pi * 2
                spot = navSpot({ X = beside.X + math.cos(ba) * 250, Y = beside.Y + math.sin(ba) * 250, Z = beside.Z + 200 })
                a = math.atan(pl.l.Y - beside.Y, pl.l.X - beside.X) + math.pi
            end
            spot = spot or navSpot({ X = pl.l.X + math.cos(a) * d, Y = pl.l.Y + math.sin(a) * d, Z = pl.l.Z + 300 })
            -- (never right next to a player, and never up on a roof: the walkable ground found
            -- could be a rooftop, or beside a player who stood by the soldiers)
            if spot then
                local ok = math.abs(spot.Z - pl.l.Z) < (CFG.ALERT_SPAWN_MAX_RISE or 450)
                for _, p2 in ipairs(playerLocs()) do
                    if dist2(spot, p2.l) < (CFG.ALERT_SPAWN_MIN_DIST or 2200) ^ 2 then ok = false end
                end
                if not ok then spot = nil; beside = nil end
            end
            if spot then
                -- (made from the game-thread queue: made right here, inside the job, the game hung)
                H.waiting = (H.waiting or 0) + 1
                local target = pl.l
                state.spawnNpcAtQueued(label, spot, math.deg(a) + 180, function(npc)
                    H.waiting = math.max(0, (H.waiting or 1) - 1)
                    if valid(npc) then
                        H.sent[OK.keyOf(npc)] = { a = npc, kind = kind }
                        if kind == "boss" then H.boss = npc end
                        pcall(function() npc:GetController():MoveToLocation(target, 600, true, true, false, true, nil, true) end)
                        flog("Wanted level extras: %s sent", label)
                    else
                        if kind == "boss" then H.bossAt = os.clock() + 10 end
                        if not H.missLogged[label] then H.missLogged[label] = true; flog("Wanted level extras: %s can't be made here yet (not loaded this session)", label) end
                    end
                end)
                return true
            end
        end
        return nil
    end
    OK.onWorldChange(function() H.sent, H.boss, H.calmSince, H.bossAt, H.waiting, H.seenSoldier = {}, nil, nil, 0, 0, {} end)
    state.alertExtrasOut = function() local c = 0; for _ in pairs(H.sent) do c = c + 1 end; return c end
    OK.addTickJob("alertExtras", 2.0, function()
        if H.rockets ~= "On" and H.robots ~= "On" and H.bosses ~= "On" and H.more == "Normal" then return end
        if not state.inLiveMap or not state.spawnNpcAt then return end
        local now = os.clock()
        local lv = 0
        pcall(function() lv = FindFirstOf("GameStateBase"):GetAlertSystemManager():GetCurrentResponseLevelIndex() end)
        lv = lv or 0
        local locs = playerLocs()
        if #locs == 0 then return end
        -- tidy up: the dead and the far-off are let go; when the wanted level has been gone
        -- 30 s, the ones nobody is near are removed
        if lv == 0 then H.calmSince = H.calmSince or now else H.calmSince = nil end
        local count = { rocket = 0, robot = 0, boss = 0, more = 0 }
        for k, e in pairs(H.sent) do
            local l = valid(e.a) and locOf(e.a)
            local dead = not valid(e.a) or (state.deadChar and state.deadChar(e.a))
            local nearest = math.huge
            if l then for _, pl in ipairs(locs) do nearest = math.min(nearest, dist2(l, pl.l)) end end
            local calmGone = H.calmSince and now - H.calmSince > 30 and nearest > 5000 ^ 2 and e.kind ~= "boss"
            if dead or not l or nearest > 20000 ^ 2 or calmGone then
                if valid(e.a) and not dead and (calmGone or nearest > 20000 ^ 2) then pcall(function() e.a:K2_DestroyActor() end) end
                if e.kind == "boss" and H.boss == e.a then H.boss = nil; H.bossAt = now + (CFG.ALERT_BOSS_GAP or 12); flog("Wanted level 4 boss %s is gone: the next in %d s", OK.shortName(e.a) or "?", CFG.ALERT_BOSS_GAP or 12) end
                H.sent[k] = nil
            else
                count[e.kind] = (count[e.kind] or 0) + 1
                -- (still heading for the players: ones made far off stood still at times)
                if now >= (e.pushAt or 0) and nearest > 2500 ^ 2 then
                    e.pushAt = now + 6
                    local best = nil
                    for _, pl in ipairs(locs) do if not best or dist2(l, pl.l) < dist2(l, best) then best = pl.l end end
                    if best then pcall(function() e.a:GetController():MoveToLocation(best, 600, true, true, false, true, nil, true) end) end
                end
            end
        end
        -- the game's own soldiers, when they first show up (out of their truck): rocket
        -- soldiers are made among them
        local fresh = nil
        if H.rockets == "On" and lv >= 3 then
            for _, n in ipairs(wx().npcList and wx().npcList() or {}) do
                local k = valid(n) and OK.keyOf(n)
                if k and not H.sent[k] and not H.seenSoldier[k] and OK.nameOf(n):find("Enemy_Soldier", 1, true) then
                    H.seenSoldier[k] = now
                    local nl = locOf(n)
                    if nl and not fresh then
                        for _, pl in ipairs(locs) do if dist2(nl, pl.l) < 9000 ^ 2 then fresh = nl end end
                    end
                end
            end
        end
        if lv < 1 or now < H.nextAt or (H.waiting or 0) > 0 then return end
        if lv < 3 and (MORE[H.more] or 1) <= 1 then return end
        H.nextAt = now + (CFG.ALERT_EXTRA_EVERY or 6)
        local pcs = controllers()
        local i = math.random(#locs)
        local pl, pc = locs[i], pcs[i]
        if not valid(pc) then pc = pcs[1] end
        local made = {}
        if H.rockets == "On" and lv >= 3 and count.rocket < (CFG.ALERT_ROCKETS_MAX or 3) then
            if sendOne("BP_Character_Enemy_Soldier_Rocket", pl, pc, 3500, 5500, "rocket", fresh) then made[#made + 1] = fresh and "rocket soldier (with the soldiers)" or "rocket soldier" end
        end
        if H.robots == "On" and lv >= 4 and count.robot < (CFG.ALERT_ROBOTS_MAX or 2) then
            if sendOne("BP_Character_Enemy_PowerSuit_Base", pl, pc, 2500, 3500, "robot") then made[#made + 1] = "robot" end
        end
        -- more of everyone: the enemies near the players topped up to the picked multiple
        local mult = MORE[H.more] or 1
        if mult > 1 and lv >= 1 then
            local near = 0
            for _, n in ipairs(wx().npcList and wx().npcList() or {}) do
                local k = valid(n) and OK.keyOf(n)
                if k and not H.sent[k] then
                    local nm = OK.nameOf(n)
                    if (nm:find("Enemy_Cop", 1, true) or nm:find("Enemy_Soldier", 1, true) or nm:find("Enemy_Majestic", 1, true))
                        and not (state.deadChar and state.deadChar(n)) then
                        local nl = locOf(n)
                        if nl and dist2(nl, pl.l) < 9000 ^ 2 then near = near + 1 end
                    end
                end
            end
            local want = math.floor(near * (mult - 1) + 0.5)
            local cap = math.min(want, CFG.ALERT_MORE_MAX or math.floor(6 * mult))
            local per = math.min(4, math.max(1, math.floor(mult / 2)))
            for _ = 1, per do
                if count.more < cap then
                    local kinds = KINDS[math.min(4, lv)]
                    if sendOne(kinds[math.random(#kinds)], pl, pc, 3000, 4500, "more", fresh) then
                        count.more = count.more + 1
                        made[#made + 1] = string.format("1 more (%d out, %d of the game's near)", count.more, near)
                    end
                end
            end
        end
        if H.bosses == "On" and lv >= 4 and not valid(H.boss) and now >= H.bossAt then
            local label = BOSSES[(H.bossN % #BOSSES) + 1]
            local b = sendOne(label, pl, pc, 2500, 4000, "boss")
            if b then
                H.bossAt = now + 9999   -- (the next only once this one is made and then beaten)
                H.bossN = H.bossN + 1
                made[#made + 1] = label:gsub("BP_Character_Enemy_", "")
            else
                -- (can't be made here: the next one in the loop is tried later)
                H.bossN = H.bossN + 1
                H.bossAt = now + 10
            end
        end
        if #made > 0 and now >= H.logAt then
            H.logAt = now + 10
            flog("Wanted level %d extras: %s asked for (out now: %d rocket, %d robot, boss %s)", lv, table.concat(made, ", "), count.rocket, count.robot, valid(H.boss) and "yes" or "no")
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- Wanted-level arms (Combat page): at wanted 3 some of the soldiers come with Tommy guns, at
-- wanted 4 the Majestic agents carry only their energy guns (no Tommy guns or revolvers).
-- Handed over the way Riot Hysteria's guns are, the first time each one is seen.
------------------------------------------------------------------------------------------
;(function()
    local A = { tommy = "Off", energy = "Off", seen = {} }
    add({ key = "c_alert3tommy", page = P_COMBAT, label = "Wanted level 3: some soldiers carry Tommy guns", options = { "Off", "1 in 4", "1 in 2", "All" },
        get = function() return A.tommy end, set = function(v) A.tommy = v; flog("Wanted level 3 Tommy guns: %s", v) end })
    add({ key = "c_alert4energy", page = P_COMBAT, label = "Wanted level 4: Majestic carry only energy guns", options = { "Off", "On" },
        get = function() return A.energy end, set = function(v) A.energy = v; flog("Wanted level 4 Majestic energy guns: %s", v) end })
    local SHARE = { ["1 in 4"] = 0.25, ["1 in 2"] = 0.5, ["All"] = 1.0 }
    OK.onWorldChange(function() A.seen = {} end)
    OK.addTickJob("alertArms", 1.5, function()
        if (A.tommy == "Off" and A.energy == "Off") or not state.giveNpcGun or not state.inLiveMap then return end
        local lv = 0
        pcall(function() lv = FindFirstOf("GameStateBase"):GetAlertSystemManager():GetCurrentResponseLevelIndex() end)
        lv = lv or 0
        if lv < 3 then return end
        local n0 = 0
        for _, n in ipairs(wx().npcList and wx().npcList() or {}) do
            local k = valid(n) and OK.keyOf(n)
            if k and not A.seen[k] and not (state.deadChar and state.deadChar(n)) then
                A.seen[k] = true
                local nm = OK.nameOf(n)
                local label = nil
                if A.tommy ~= "Off" and nm:find("Enemy_Soldier", 1, true) and not nm:find("Rocket", 1, true) and math.random() < (SHARE[A.tommy] or 0) then
                    label = "Tommy gun"
                elseif A.energy == "On" and lv >= 4 and nm:find("Enemy_Majestic", 1, true) and not nm:find("AlienTech", 1, true) then
                    label = (math.random() < 0.6) and "Alien-tech rifle" or "Alien-tech pistol"
                end
                if label and n0 < 4 then
                    n0 = n0 + 1
                    state.gunGiveWhy = "spawned"
                    local ok = pcall(state.giveNpcGun, n, label)
                    state.gunGiveWhy = nil
                    if not A.logged then A.logged = true; flog("Wanted-level arms: %s given a %s (%s)", OK.shortName(n:GetClass()) or "?", label, ok and "ok" or "failed") end
                end
            end
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- The game's own head count for the wanted level (Combat page). The alert system keeps a
-- count of what it has sent out per kind, each with a most; once that's reached it sends no
-- more (trucks and tanks included). The mod's extra people may count in it too, so room is
-- made for them, and the most can be raised so the game itself sends more of everything.
------------------------------------------------------------------------------------------
;(function()
    local L = { pick = "Normal", base = {}, logged = false }
    local LIM = { ["Normal"] = 1, ["x1.5"] = 1.5, ["x2"] = 2, ["x3"] = 3, ["x5"] = 5 }
    add({ key = "c_alertlimit", page = P_COMBAT, label = "Wanted level: the game's own limit on how many it sends (cars, tanks and people)", options = { "Normal", "x1.5", "x2", "x3", "x5" },
        get = function() return L.pick end, set = function(v) L.pick = v; flog("Wanted level game limit: %s", v) end })
    OK.onWorldChange(function() L.base, L.logged = {}, false end)
    OK.addTickJob("alertLimit", 2.0, function()
        if not state.inLiveMap then return end
        local m = nil
        pcall(function() m = FindFirstOf("GameStateBase"):GetAlertSystemManager() end)
        if not valid(m) then return end
        local lv = 0
        pcall(function() lv = m:GetCurrentResponseLevelIndex() end)
        local f = LIM[L.pick] or 1
        local extra = state.alertExtrasOut and state.alertExtrasOut() or 0
        local fixOn = CFG.ALERT_COUNT_FIX ~= false and (lv or 0) >= 2
        if f == 1 and extra == 0 and not fixOn and (L.logged or (lv or 0) < 1) and next(L.base) == nil then return end
        local lines = {}
        -- the head count can leak: people and cars the game sent that die or wreck without it
        -- hearing (killed by the mod's powers, bosses with no death, cars the mod drives or
        -- parks) stay counted, until it's full and the game sends nobody more - the wanted
        -- level then stalls. When a kind is full, it's counted again from what's really alive.
        local now = os.clock()
        local live = nil
        local function liveFor(tag)
            if not live then
                live = { people = {}, cars = {} }
                for _, n in ipairs(state.wheelNpcs and state.wheelNpcs() or {}) do
                    if valid(n) and not (state.deadChar and state.deadChar(n)) then live.people[#live.people + 1] = OK.nameOf(n:GetClass()) or "" end
                end
                for _, v in ipairs(state.wheelCars and state.wheelCars() or {}) do
                    local hr = valid(v) and (OK.healthRatio and OK.healthRatio(v)) or 1
                    if valid(v) and (hr or 1) > 0 then live.cars[#live.cars + 1] = OK.nameOf(v:GetClass()) or "" end
                end
            end
            local words, list = nil, live.people
            if tag:find("Vehicle", 1, true) then
                list = live.cars
                if tag:find("Tank", 1, true) then words = { "Tank" }
                elseif tag:find("Majestic", 1, true) then words = { "Majestic", "Agent" }
                elseif tag:find("Police", 1, true) then words = { "Police", "Cop" }
                else words = { (tag:match("([%w]+)$") or "") } end
            elseif tag:find("Cop", 1, true) then words = { "Cop", "Police" }
            elseif tag:find("Soldier", 1, true) then words = { "Soldier", "Army", "Military", "Marine" }
            elseif tag:find("Majestic", 1, true) then words = { "Majestic", "Agent" }
            elseif tag:find("Farmer", 1, true) then words = { "Farmer" }
            elseif tag:find("PSI", 1, true) then words = { "PSI", "Psi", "Mutant" }
            else return nil end
            local c = 0
            for _, nm in ipairs(list) do for _, w in ipairs(words) do if nm:find(w, 1, true) then c = c + 1 break end end end
            return c
        end
        pcall(function()
            m.m_aPopulationCountByTags:ForEach(function(idx, e)
                local v = e:get()
                local count, mx = nil, nil
                pcall(function() count = v.Count end)
                pcall(function() mx = v.CountMax end)
                local tag = "?"
                pcall(function() tag = v.GameplayTags.GameplayTags[1].TagName:ToString() end)
                if tag == "?" then pcall(function() tag = tostring(v.Actortype) end) end
                if type(mx) == "number" then
                    if L.base[idx] == nil then L.base[idx] = mx end
                    local want = math.floor(L.base[idx] * f + 0.5) + ((f > 1 or extra > 0) and extra or 0)
                    if want ~= mx then pcall(function() v.CountMax = want end) end
                    local now2 = nil
                    pcall(function() now2 = v.CountMax end)
                    if fixOn and type(count) == "number" and type(now2) == "number" and count >= now2 and count > 0 then
                        local real = liveFor(tag)
                        if real and real < count then
                            pcall(function() v.Count = real end)
                            flog("Wanted level head count: %s was full at %d/%d but only %d are about - set to %d so the game sends more", tag, count, now2, real, real)
                            count = real
                        end
                    end
                    lines[#lines + 1] = string.format("%s %s/%s%s", tag, tostring(count), tostring(now2), now2 ~= want and (" (wanted " .. want .. ")") or "")
                end
            end)
        end)
        if (not L.logged and (lv or 0) >= 1 and #lines > 0) or ((lv or 0) >= 3 and #lines > 0 and now >= (L.logAt or 0)) then
            L.logged = true
            L.logAt = now + 30
            flog("Wanted level head count (sent / most): %s", table.concat(lines, ", "))
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- The wanted meter (Combat page): how fast it fills toward the next level, and the mod's own
-- mind powers counting like guns (the game didn't know who was hurting people with them).
-- The meter is the alert system's response value: each rise is scaled, falls are left alone.
------------------------------------------------------------------------------------------
;(function()
    local A = { pace = "Normal", mind = "On", last = nil, lastP = nil, logged = 0, hitAt = {} }
    local PACE = { ["Normal"] = 1, ["Slower (x0.5)"] = 0.5, ["Much slower (x0.25)"] = 0.25, ["Very slow (x0.1)"] = 0.1, ["Faster (x2)"] = 2 }
    add({ key = "c_alertpace", page = P_COMBAT, label = "Wanted meter speed (how much it takes to reach the next level)", options = { "Normal", "Slower (x0.5)", "Much slower (x0.25)", "Very slow (x0.1)", "Faster (x2)" },
        get = function() return A.pace end, set = function(v) A.pace = v; A.last, A.lastP = nil, nil; flog("Wanted meter speed: %s", v) end })
    add({ key = "c_mindalert", page = P_COMBAT, label = "Mind powers raise the wanted level like guns do", options = { "On", "Off" },
        get = function() return A.mind end, set = function(v) A.mind = v; flog("Mind powers raise the wanted level: %s", v) end })
    local function mgr()
        local m = nil
        pcall(function() m = FindFirstOf("GameStateBase"):GetAlertSystemManager() end)
        return valid(m) and m or nil
    end
    OK.onWorldChange(function() A.last, A.lastP, A.hitAt = nil, nil, {} end)
    OK.addTickJob("alertPace", 0.1, function()
        local f = PACE[A.pace] or 1
        if f == 1 then A.last, A.lastP = nil, nil; return end
        local m = mgr()
        if not m then return end
        local v, p = nil, nil
        pcall(function() v = m.m_fResponseValue end)
        pcall(function() p = m.m_fPotentialResponseValue end)
        if type(v) == "number" and type(A.last) == "number" and v > A.last then
            local nv = A.last + (v - A.last) * f
            pcall(function() m.m_fResponseValue = nv end)
            v = nv
        end
        if type(p) == "number" and type(A.lastP) == "number" and p > A.lastP then
            local np = A.lastP + (p - A.lastP) * f
            pcall(function() m.m_fPotentialResponseValue = np end)
            p = np
        end
        A.last, A.lastP = v, p
    end)
    -- the mod's powers: a hit or a kill by a player raises the meter as a seen attack would
    -- (once a second per person; not while the player can't be seen)
    local function bump(victim, pw, amount)
        if A.mind ~= "On" or state.trIgnore == "On" or not valid(victim) or not valid(pw) then return end
        local isPlayer = false
        for _, pc in ipairs(controllers()) do if valid(pc) and OK.keyOf(getPawn(pc)) == OK.keyOf(pw) then isPlayer = true end end
        if not isPlayer then return end
        local person = false
        pcall(function() person = valid(victim.CharacterMovement) end)
        if not person or (state.modSpawned and state.modSpawned[OK.keyOf(victim)] and state.guards and state.guards[OK.keyOf(victim)]) then return end
        local inv = false
        pcall(function() inv = OK.stat(pw, "m_pIsInvisibleStat"):GetValue() == true end)
        if inv then return end
        local k = OK.keyOf(victim)
        local now = os.clock()
        local dead = state.deadChar and state.deadChar(victim)
        if not dead and now - (A.hitAt[k] or -10) < 1 then return end
        A.hitAt[k] = now
        local add0 = dead and (CFG.MIND_ALERT_KILL or 50) or (CFG.MIND_ALERT_HIT or 10)
        local m = mgr()
        if not m then return end
        local v0, v1 = nil, nil
        pcall(function() v0 = m.m_fResponseValue end)
        if type(v0) ~= "number" then return end
        add0 = add0 * (PACE[A.pace] or 1)
        pcall(function() m.m_fResponseValue = v0 + add0 end)
        pcall(function() local p = m.m_fPotentialResponseValue; if type(p) == "number" then m.m_fPotentialResponseValue = math.max(p, v0 + add0) end end)
        pcall(function() m:ResetDecay() end)
        pcall(function() v1 = m.m_fResponseValue end)
        if type(A.last) == "number" then A.last = v1 end
        if A.logged < 6 then
            A.logged = A.logged + 1
            local lv = nil
            pcall(function() lv = m:GetCurrentResponseLevelIndex() end)
            flog("Mind power %s %s: wanted meter %.1f -> %s (level %s)", dead and "kill" or "hit", OK.shortName(victim) or "?", v0, tostring(v1), tostring(lv))
        end
    end
    -- (wraps the mod's own damage: the powers all go through it)
    OK.later(1.0, "mindAlertHook", function()
        if state.gameDamage and not state.gameDamageWrapped then
            local orig = state.gameDamage
            state.gameDamageWrapped = true
            state.gameDamage = function(victim, amount, pw, ...)
                local r = orig(victim, amount, pw, ...)
                pcall(bump, victim, pw, amount)
                return r
            end
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- Prompts over things ("X  EXPLODE" on a barrel, and the like) are drawn on one player's
-- screen only; it showed on Player 1's screen for a barrel hundreds of metres away, near the
-- other player. Each prompt is handed to the nearest player within reach, so it shows on the
-- screen of whoever can actually use it.
------------------------------------------------------------------------------------------
;(function()
    local O = { list = {}, at = -10 }
    OK.onWorldChange(function() O.list, O.at = {}, -10 end)
    OK.addTickJob("promptOwner", 0.5, function()
        if CFG.PROMPT_TO_NEAREST == false then return end
        local pcs = controllers()
        if #pcs < 2 then return end
        local now = os.clock()
        -- (the list of prompts every 6 s, and each prompt's thing and where it is every 2 s:
        -- this went through every prompt in the map twice a second)
        if now - O.at > 6 then
            O.at = now
            O.list = FindAllOf("BP_OVerheadOpportunityWidgetComponent_C") or {}
        end
        O.info = O.info or {}
        if now - (O.infoReset or 0) > 30 then O.info, O.infoReset = {}, now end
        local locs = {}
        for _, pc in ipairs(pcs) do
            local pw = getPawn(pc)
            local l = valid(pw) and locOf(pw)
            if l then locs[#locs + 1] = { pc = pc, l = l, k = OK.keyOf(pw) } end
        end
        for _, c in ipairs(O.list) do
            local ck = valid(c) and OK.keyOf(c)
            if ck then
                local inf = O.info[ck]
                if not inf or now - inf.at > 2 then
                    local o0 = nil
                    pcall(function() o0 = c:GetOwner() end)
                    inf = { at = now, o = o0, l = valid(o0) and locOf(o0) or nil, k = valid(o0) and OK.keyOf(o0) or nil }
                    O.info[ck] = inf
                end
                local o, ol, ok0 = inf.o, inf.l, inf.k
                local isPlayer = false
                for _, e in ipairs(locs) do if e.k == ok0 then isPlayer = true end end
                if ol and not isPlayer then
                    local best, bd = nil, (CFG.PROMPT_REACH or 4000) ^ 2
                    for _, e in ipairs(locs) do
                        local d = dist2(ol, e.l)
                        if d < bd then best, bd = e, d end
                    end
                    if best then
                        local lp, cur = nil, nil
                        pcall(function() lp = best.pc.Player end)
                        pcall(function() cur = c:GetOwnerPlayer() end)
                        if valid(lp) and not (valid(cur) and OK.keyOf(cur) == OK.keyOf(lp)) then
                            pcall(function() c:SetOwnerPlayer(lp) end)
                            if not O.logged then O.logged = true; flog("Prompts over things go to the nearest player (%s)", OK.shortName(o) or "?") end
                        end
                    end
                end
            end
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- Silhouette's nasal probe could leave a player "nasal probed" for good: her beam's effect
-- stayed on Crypto and he never got his weapons back (her ending of the attack, which lets
-- go, didn't always run, e.g. for a spawned or hypnotized Silhouette). If a player is still
-- marked as probed after a few seconds, the mark is cleared and the effect on his head put out.
------------------------------------------------------------------------------------------
;(function()
    local since, lockSince, lastProbed, probeSince = {}, {}, {}, {}
    OK.onWorldChange(function() since = {}; lockSince = {}; lastProbed = {}; probeSince = {} end)
    -- (snapshots) what holds each player in the probe: the flag, his speed, the probe's own
    -- effects / sounds on him, her probe shots near him, and his animation's probe settings
    state.nasalReport = function()
        for slot, pc in ipairs(controllers()) do
            local pw = getPawn(pc)
            if valid(pw) then
                local flag, speed = "?", "?"
                pcall(function() flag = tostring(pw.m_bIsNasalProbed) end)
                pcall(function() speed = string.format("%.0f", pw.CharacterMovement.MaxWalkSpeed) end)
                local pk, on = OK.keyOf(pw), {}
                for _, cn in ipairs({ "ParticleSystemComponent", "NiagaraComponent", "AudioComponent" }) do
                    for _, c in ipairs(FindAllOf(cn) or {}) do
                        local o, act = nil, false
                        pcall(function() o = c:GetOwner() end)
                        pcall(function() act = c:IsActive() end)
                        if act and valid(o) and OK.keyOf(o) == pk then
                            local tn = "?"
                            pcall(function() tn = OK.shortName(c.Template) or OK.shortName(c.Asset) or OK.shortName(c.Sound) or "?" end)
                            if tn ~= "?" and tn ~= "<invalid>" then on[#on + 1] = tn end
                        end
                    end
                end
                local me, probesNear = locOf(pw), 0
                for _, a in ipairs(FindAllOf("BFGProjectile_NasalProbe") or {}) do
                    local al = locOf(a)
                    if me and al and ((al.X - me.X) ^ 2 + (al.Y - me.Y) ^ 2 + (al.Z - me.Z) ^ 2) < 1000 ^ 2 then probesNear = probesNear + 1 end
                end
                local av = {}
                pcall(function()
                    local v = pw.Mesh:GetAnimInstance().m_pVariables
                    v:GetClass():ForEachProperty(function(prop)
                        local nm = prop:GetFName():ToString()
                        local l = nm:lower()
                        if l:find("nasal") or l:find("probe") or l:find("stun") or l:find("shock") or l:find("disable") then
                            local okV, x = pcall(function() return v[nm] end)
                            av[#av + 1] = nm .. "=" .. tostring(okV and x or "?")
                        end
                    end)
                end)
                flog("  P%d probe state: flag %s, walk speed %s, probe shots within 10 m %d, effects/sounds on him: %s | animation: %s",
                    slot, flag, speed, probesNear, #on > 0 and table.concat(on, ", ") or "none", #av > 0 and table.concat(av, ", ") or "-")
            end
        end
    end
    local function silhouettes()
        local out = {}
        for _, b in ipairs(FindAllOf("BP_Character_Enemy_BossSilhouette_C") or {}) do if valid(b) then out[#out + 1] = b end end
        return out
    end
    local function lockList(ia)
        local l = {}
        pcall(function() ia.m_aLockedGroups:ForEach(function(_, e) l[#l + 1] = tostring(e:get()) end) end)
        return l
    end
    -- everything that keeps him walking with no weapons, let go: the flag, the effect on his
    -- head, the input locks (walk only, no weapons, no dash), a swapped-in control scheme, and
    -- Silhouette's own end of the probe (the game's release, forced)
    local function release(slot, pw, why)
        pcall(function() pw.m_bIsNasalProbed = false end)
        local sock, put = nil, 0
        pcall(function() sock = pw.m_sNasalEffectSocket:ToString() end)
        local mesh = valid(pw) and pw.Mesh
        for _, cn in ipairs({ "ParticleSystemComponent", "NiagaraComponent" }) do
            for _, c in ipairs(FindAllOf(cn) or {}) do
                local par, sn = nil, nil
                pcall(function() par = c:GetAttachParent() end)
                pcall(function() sn = c:GetAttachSocketName():ToString() end)
                if valid(par) and valid(mesh) and OK.keyOf(par) == OK.keyOf(mesh) then
                    local tn = ""
                    pcall(function() tn = (OK.shortName(c.Template) or OK.shortName(c.Asset) or ""):lower() end)
                    if tn:find("nasal") or tn:find("probe") or tn:find("shockomator") or (sock and sn == sock) then
                        pcall(function() c:DeactivateSystem() end)
                        pcall(function() c:Deactivate() end)
                        pcall(function() c:K2_DestroyComponent(c) end)
                        put = put + 1
                    end
                end
            end
        end
        -- the probe itself: her probe shot stays stuck on him and keeps its effect and sound going
        local pk, probes = OK.keyOf(pw), 0
        local me = locOf(pw)
        for _, cn in ipairs({ "BFGProjectile_NasalProbe", "BP_Projectile_NasalProbe_C" }) do
            for _, a in ipairs(FindAllOf(cn) or {}) do
                if valid(a) then
                    local par, near = nil, false
                    pcall(function() par = a:GetAttachParentActor() end)
                    local al = locOf(a)
                    if me and al then near = ((al.X - me.X) ^ 2 + (al.Y - me.Y) ^ 2 + (al.Z - me.Z) ^ 2) < 600 ^ 2 end
                    if (valid(par) and OK.keyOf(par) == pk) or near then
                        pcall(function() a.m_pNasalProbeProjectileComp:DeactivateSystem() end)
                        pcall(function() a:K2_DestroyActor() end)
                        probes = probes + 1
                    end
                end
            end
        end
        -- and the probe's effects and sounds anywhere on his body (not only on his mesh)
        for _, cn in ipairs({ "ParticleSystemComponent", "NiagaraComponent", "AudioComponent" }) do
            for _, c in ipairs(FindAllOf(cn) or {}) do
                local o = nil
                pcall(function() o = c:GetOwner() end)
                if valid(o) and OK.keyOf(o) == pk then
                    local tn = ""
                    pcall(function() tn = (OK.shortName(c.Template) or OK.shortName(c.Asset) or OK.shortName(c.Sound) or ""):lower() end)
                    if tn:find("nasal") or tn:find("probe") then
                        pcall(function() c:DeactivateSystem() end)
                        pcall(function() c:Stop() end)
                        pcall(function() c:K2_DestroyComponent(c) end)
                        put = put + 1
                    end
                end
            end
        end
        local ia = subObj(pw, "m_pInputActionsComponent")
        local locks = ia and lockList(ia) or {}
        local scheme = "none"
        if ia then
            pcall(function() ia.m_aLockedGroups:Empty() end)
            pcall(function()
                local o = ia.m_pInputSchemeOverride
                if valid(o) then scheme = OK.shortName(o) or "?"; ia.m_pInputSchemeOverride = nil end
            end)
            pcall(function() ia.m_pNextInputSchemeOverride = nil end)
            pcall(function() ia:EnableInput(true) end)
            pcall(function() ia:RefreshCache() end)
        end
        local ended = 0
        for _, b in ipairs(silhouettes()) do
            if pcall(function() b:BeginBossAction_NasalProbe_EndSequence(true) end) then ended = ended + 1 end
        end
        pcall(function() pw:ShowWeapons() end)
        flog("Player %d was stuck (%s): let go (%d effect(s) put out, %d probe(s) taken off, locks [%s] cleared, control override %s, Silhouette's probe ended %d)",
            slot, why, put, probes, table.concat(locks, ","), scheme, ended)
    end
    local fightLogged = false
    OK.addTickJob("nasalUnstick", 0.5, function()
        if CFG.NASAL_UNSTICK == false then return end
        local now = os.clock()
        local sils = silhouettes()
        local boss = #sils > 0
        -- her own story fight is left exactly as the game made it: the probe reverses Crypto's
        -- controls and ends when her shield is broken and she's hit. Only a Silhouette the mod
        -- made (trainer, puppet), or a probe left over after she's gone, is let go.
        if CFG.NASAL_UNSTICK_IN_FIGHT ~= true then
            for _, b in ipairs(sils) do
                local mine = state.modSpawned and state.modSpawned[OK.keyOf(b)]
                local dead = state.deadChar and state.deadChar(b)
                if not mine and not dead then
                    if not fightLogged then fightLogged = true; flog("Silhouette's own fight: her probe is left to the game (it ends when her shield is broken and she's hit)") end
                    since = {}; lockSince = {}; probeSince = {}
                    return
                end
            end
        end
        for slot, pc in ipairs(controllers()) do
            local pw = getPawn(pc)
            local probed = false
            if valid(pw) then pcall(function() probed = pw.m_bIsNasalProbed == true end) end
            if probed then lastProbed[slot] = now end
            if not probed then
                since[slot] = nil
            else
                since[slot] = since[slot] or now
                if now - since[slot] > (CFG.NASAL_MAX_SECONDS or 6) then
                    since[slot] = nil
                    lockSince[slot] = nil
                    release(slot, pw, "nasal probe")
                end
            end
            -- her probe still stuck on him after the flag went (its effect and sound kept going)
            if valid(pw) and not probed then
                local stuck = false
                local me = locOf(pw)
                for _, a in ipairs(FindAllOf("BFGProjectile_NasalProbe") or {}) do
                    local par = nil
                    pcall(function() par = a:GetAttachParentActor() end)
                    if valid(par) and OK.keyOf(par) == OK.keyOf(pw) then stuck = true break end
                end
                if stuck then
                    probeSince[slot] = probeSince[slot] or now
                    if now - probeSince[slot] > (CFG.NASAL_MAX_SECONDS or 6) then probeSince[slot] = nil; release(slot, pw, "probe still on him") end
                else probeSince[slot] = nil end
            end
            -- her purple beam and a probe that already let go of the flag: locked controls that
            -- last while Silhouette is about (or soon after a probe), outside cutscenes
            if valid(pw) and not probed and (boss or (lastProbed[slot] and now - lastProbed[slot] < 30)) then
                local ia = subObj(pw, "m_pInputActionsComponent")
                local n = 0
                pcall(function() n = ia.m_aLockedGroups:GetArrayNum() end)
                local cut = state.inCutscene and state.inCutscene(pc)
                if n > 0 and not cut then
                    lockSince[slot] = lockSince[slot] or now
                    if now - lockSince[slot] > (CFG.LOCK_MAX_SECONDS or 8) then
                        lockSince[slot] = nil
                        release(slot, pw, "controls locked")
                    end
                else
                    lockSince[slot] = nil
                end
            else
                lockSince[slot] = nil
            end
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- Boss recorder (for the vanilla boss fights): while a boss is about, once a second every
-- effect (particles, beams), sound and shot coming from it is written to the log the first
-- time it's seen, with what the boss was doing (its animation) at that moment. Beams aren't
-- ordinary shots: they're effects on the boss's gun or body, so this is where they show up.
-- Written to boss_moves.txt too (Mods\OverkillCoop), one line per new thing.
------------------------------------------------------------------------------------------
;(function()
    local seen = {}
    local function bossList()
        local out = {}
        for _, n in ipairs(wx().npcList and wx().npcList() or {}) do
            local nm = valid(n) and (OK.shortName(n:GetClass()) or "") or ""
            if nm:find("Boss", 1, true) or nm:find("Roboprez", 1, true) or nm:find("Silhouette", 1, true) or nm:find("Armquist", 1, true) or nm:find("PowerSuit", 1, true) then out[#out + 1] = n end
        end
        return out
    end
    local function note(line)
        if seen[line] then return end
        seen[line] = true
        flog("Boss recorder: %s", line)
        pcall(function()
            local f = io.open("ue4ss/Mods/OverkillCoop/boss_moves.txt", "a")
            if f then f:write(os.date("%H:%M:%S") .. "  " .. line .. "\n"); f:close() end
        end)
    end
    OK.addTickJob("bossRecorder", CFG.BOSS_RECORDER_EVERY or 2.0, function()
        -- (a testing recorder - Robo-Prez and Silhouette's effects - now only when asked for in
        -- the config: it went through every effect and sound in the map every 2 s)
        if CFG.BOSS_RECORDER ~= true or not state.inLiveMap then return end
        local bosses = bossList()
        if #bosses == 0 then return end
        local keys = {}
        for _, b in ipairs(bosses) do keys[OK.keyOf(b)] = b end
        local function ownerBoss(c)
            local o = nil
            pcall(function() o = c:GetOwner() end)
            for _ = 1, 3 do
                if not valid(o) then return nil end
                if keys[OK.keyOf(o)] then return o end
                -- (Robo-Prez's wreck in Silhouette's fight fires the red wave: any Robo-Prez piece counts)
                local cn = ""
                pcall(function() cn = OK.shortName(o:GetClass()) or "" end)
                if cn:find("Roboprez", 1, true) or cn:find("RBP", 1, true) then return o end
                local o2 = nil
                pcall(function() o2 = o:GetOwner() end)
                o = o2
            end
            return nil
        end
        local function doing(b)
            local m = "-"
            pcall(function() m = OK.shortName(b.Mesh:GetAnimInstance():GetCurrentActiveMontage()) or "-" end)
            return m
        end
        for _, cn in ipairs({ "ParticleSystemComponent", "NiagaraComponent", "AudioComponent" }) do
            for _, c in ipairs(FindAllOf(cn) or {}) do
                local act = false
                pcall(function() act = c:IsActive() end)
                if act then
                    local b = ownerBoss(c)
                    if b then
                        local tpl = nil
                        pcall(function() tpl = c.Template end)
                        if not valid(tpl) then pcall(function() tpl = c.Asset end) end
                        if not valid(tpl) then pcall(function() tpl = c.Sound end) end
                        local path = "?"
                        pcall(function() path = tostring(tpl:GetFullName()):match("^%S+%s+(/%S+)$") or path end)
                        local sock = "-"
                        pcall(function() sock = c:GetAttachSocketName():ToString() end)
                        note(string.format("%s %s: %s (on %s, while %s)", OK.shortName(b:GetClass()) or "?", cn:gsub("Component", ""), path, sock, doing(b)))
                    end
                end
            end
        end
        -- shots in flight from a boss
        for _, pr in ipairs(FindAllOf("BFGProjectile") or {}) do
            local b = ownerBoss(pr)
            if b then note(string.format("%s shot: %s (while %s)", OK.shortName(b:GetClass()) or "?", OK.shortName(pr:GetClass()) or "?", doing(b))) end
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- The mod's powers on bosses: no more than an Ion Detonator's worth. Every hit from a power
-- (through the powers' shared damage helpers) goes through the game's own damage, capped per
-- hit, and each boss can lose at most a small share of its health to powers every few
-- seconds; powers never finish a boss off in one go. Overload Mutation doesn't take on
-- bosses at all. Guns (the game's and the human ones) are untouched.
------------------------------------------------------------------------------------------
;(function()
    local BOSS_WORDS = { "Boss", "Roboprez", "Silhouette", "Armquist", "Armquest" }
    -- (asked for every person around twice a second: the answer kept by address, for 20 s)
    local bossMemo, bossMemoAt = {}, 0
    OK.onWorldChange(function() bossMemo = {} end)
    state.isBossActor = function(n)
        if not valid(n) then return false end
        local now = os.clock()
        if now - bossMemoAt > 20 then bossMemo, bossMemoAt = {}, now end
        local k = OK.keyOf(n)
        if k and bossMemo[k] ~= nil then return bossMemo[k] end
        local cn = ""
        pcall(function() cn = OK.shortName(n:GetClass()) or "" end)
        local res = false
        for _, w in ipairs(BOSS_WORDS) do if cn:find(w, 1, true) then res = true; break end end
        if k then bossMemo[k] = res end
        return res
    end
    local CAPS = { ["Ion Detonator cap"] = 1, ["Half that"] = 0.5, ["Off (full damage)"] = false }
    local mode = "Ion Detonator cap"
    local used = {}   -- [boss key] = { t0, lost }
    OK.onWorldChange(function() used = {} end)
    add({ key = "c_bosscap", page = P_COMBAT, label = "Mod powers on bosses (Overload never works on them)", options = { "Ion Detonator cap", "Half that", "Off (full damage)" },
        get = function() return mode end,
        set = function(v) mode = CAPS[v] ~= nil and v or "Ion Detonator cap"; CFG.BOSS_POWER_CAP = CAPS[mode] ~= false; flog("Mod powers on bosses: %s", mode) end })
    local logged = {}
    -- true = handled here (the caller does nothing more)
    state.bossGuard = function(n, amount, pawn)
        if CFG.BOSS_POWER_CAP == false or CAPS[mode] == false then return false end
        if not state.isBossActor(n) then return false end
        local scale = CAPS[mode] or 1
        local k = OK.keyOf(n)
        local now = os.clock()
        local u = used[k]
        if not u or now - u.t0 > (CFG.BOSS_POWER_WINDOW or 3) then u = { t0 = now, lost = 0 }; used[k] = u end
        local maxLoss = (CFG.BOSS_POWER_MAX_SHARE or 0.05) * scale   -- (a share of the boss's health per window)
        if u.lost >= maxLoss then return true end
        local before = OK.healthRatio(n)
        local hit = math.min(amount, (CFG.BOSS_POWER_MAX_HIT or 250) * scale)
        if state.gameDamage then pcall(state.gameDamage, n, hit, pawn) end
        local after = OK.healthRatio(n)
        if type(before) == "number" and type(after) == "number" then
            local loss = before - after
            if loss > 0 then
                -- (more than this window allows: given back, and never down to nothing)
                local allowed = math.max(0, maxLoss - u.lost)
                local floor = CFG.BOSS_POWER_FLOOR or 0.02
                local target = math.max(before - allowed, floor)
                if after < target then pcall(function() OK.setRatio(OK.stat(n, "m_pHealthStat"), target) end); loss = before - target end
                u.lost = u.lost + loss
            end
        end
        if not logged[k] then logged[k] = true; flog("Mod powers on boss %s: capped (%s)", OK.shortName(n:GetClass()) or "?", mode) end
        return true
    end
end)()

------------------------------------------------------------------------------------------
-- Guns for people (TEST): a real game gun put in a person's hands, the game's own way (made
-- as theirs, added to their equipment, equipped). Used by the Riot Hysteria test and by the
-- spawner ("Spawned people carry"). Each time, the log also says what the person had before:
-- their equipment's weapon slots (what decides why the same kind of person is armed one time
-- and not the next) and their weapon list.
------------------------------------------------------------------------------------------
;(function()
    local GUNS = {
        ["Shotgun (farmer)"] = "BP_Weapon_EnemyShotgun", ["Cop shotgun"] = "BP_Weapon_EnemyShotgun_Cop",
        ["Pistol"] = "BP_Weapon_EnemyPistol", ["Rifle"] = "BP_Weapon_EnemySemiAutoRifle",
        ["Tommy gun"] = "BP_Weapon_EnemyMajesticTommyGun", ["Revolver"] = "BP_Weapon_EnemyMajesticRevolver",
        ["Alien-tech rifle"] = "BP_Weapon_EnemyMajesticAlienTechRifle", ["Alien-tech pistol"] = "BP_Weapon_EnemyMajesticAlienTechPistol",
    }
    local NAMES = { "Shotgun (farmer)", "Cop shotgun", "Pistol", "Rifle", "Tommy gun", "Revolver", "Alien-tech rifle", "Alien-tech pistol" }
    -- (loaded in the main menu with the rest: nothing is loaded from disk inside a map)
    if state.bankAdd then
        for _, nm in pairs(GUNS) do pcall(state.bankAdd, "/Game/Blueprints/Weapon/Enemies/" .. nm .. "." .. nm .. "_C") end
    end
    -- people only: not animals, robots, mutants, power suits or bosses
    local NOT_PEOPLE = { "Animal", "Cow", "PowerSuit", "Powersuit", "Robot", "Sentry", "Mutant", "Drone", "Turret", "Tank", "Psi" }
    state.isGunPerson = function(a)
        if not valid(a) or (state.isBossActor and state.isBossActor(a)) then return false end
        local cn = ""
        pcall(function() cn = OK.nameOf(a:GetClass()) end)
        if not cn:find("/Humanoids/", 1, true) then return false end
        for _, w in ipairs(NOT_PEOPLE) do if cn:find(w, 1, true) then return false end end
        return true
    end
    local function gunClass(name)
        local path = "/Game/Blueprints/Weapon/Enemies/" .. name .. "." .. name .. "_C"
        local c = StaticFindObject(path)
        if not valid(c) then
            -- (one already in someone's hands)
            for _, w in ipairs(FindAllOf(name .. "_C") or {}) do if valid(w) then pcall(function() c = w:GetClass() end) break end end
        end
        if not valid(c) then pcall(function() LoadAsset("/Game/Blueprints/Weapon/Enemies/" .. name) end); c = StaticFindObject(path) end
        return valid(c) and c or nil, path
    end
    -- what the person carries now (the log's answer to "why armed this time")
    state.npcGunReport = function(n)
        local eq = subObj(n, "m_pEquipmentManagerComponent")
        if not eq then return "no equipment part" end
        local slots, list, cur = {}, {}, {}
        pcall(function()
            eq.m_aWeaponInfo:ForEach(function(_, e)
                local info = e:get()
                local parts = {}
                for _, f in ipairs({ "m_pWeaponClass", "m_WeaponClass", "WeaponClass", "m_oWeaponClass" }) do
                    local okV, v = pcall(function() return info[f] end)
                    if okV and v ~= nil then
                        local s = nil
                        pcall(function() s = OK.shortName(v) end)
                        if not s then pcall(function() s = v.AssetPathName:ToString() end) end
                        if not s then pcall(function() s = v:ToString() end) end
                        if s then parts[#parts + 1] = f .. "=" .. s end
                    end
                end
                local okI, inst = pcall(function() return info.m_pWeaponInstance end)
                parts[#parts + 1] = "made " .. ((okI and valid(inst)) and (OK.shortName(inst) or "yes") or "no")
                slots[#slots + 1] = "[" .. table.concat(parts, " ") .. "]"
            end)
        end)
        pcall(function() eq.m_aWeaponList:ForEach(function(_, e) local w = e:get(); if valid(w) then list[#list + 1] = OK.shortName(w) or "?" end end) end)
        pcall(function() eq.m_apCurrentlyEquipWeapons:ForEach(function(_, e) local w = e:get(); if valid(w) then cur[#cur + 1] = OK.shortName(w) or "?" end end) end)
        return string.format("weapon slots %d %s | weapons %s | in hand %s", #slots, table.concat(slots, " "),
            #list > 0 and table.concat(list, ", ") or "none", #cur > 0 and table.concat(cur, ", ") or "none")
    end
    local handSock = {}
    state.npcHandSocket = function(n)
        local skel = "?"
        pcall(function() skel = OK.keyOf(n.Mesh.SkeletalMesh.Skeleton) end)
        if handSock[skel] then return handSock[skel] end
        -- the right hand's item point from the body's own list (a soldier's gun at rest sits on
        -- the auxiliary point at the hip: the gun ended up held there sideways)
        local names = {}
        pcall(function()
            local arr = n.Mesh:GetAllSocketNames()
            arr:ForEach(function(_, e) names[#names + 1] = e:get():ToString() end)
        end)
        if #names > 0 then
            local items = {}
            for _, nm in ipairs(names) do if nm:lower():find("item") or nm:lower():find("hand") or nm:lower():find("weapon") then items[#items + 1] = nm end end
            flog("Guns for people: %s's hand / item points: %s", OK.shortName(n:GetClass()) or "?", table.concat(items, ", "))
            for _, pat in ipairs(CFG.NPC_HAND_PATTERNS or { "^r_item_main", "^r_item", "r_hand_item", "^r_.*item", "weapon_r", "hand_r", "^r_hand" }) do
                for _, nm in ipairs(names) do
                    if nm:lower():find(pat) and not nm:lower():find("aux") then handSock[skel] = nm; return nm end
                end
            end
        end
        -- someone of the same build already holding a gun: where it sits
        for _, w in ipairs(FindAllOf("BFGWeapon") or {}) do
            local par, sk2, sn = nil, nil, nil
            pcall(function() par = w:GetAttachParentActor() end)
            pcall(function() sk2 = OK.keyOf(par.Mesh.SkeletalMesh.Skeleton) end)
            pcall(function() sn = w:GetAttachParentSocketName():ToString() end)
            if valid(par) and sk2 == skel and sn and sn ~= "None" and not sn:lower():find("aux") and not OK.nameOf(par):find("Player", 1, true) then
                handSock[skel] = sn
                flog("Guns for people: hand point learned from %s: %s", OK.shortName(par:GetClass()) or "?", sn)
                return sn
            end
        end
        for _, sn in ipairs(CFG.NPC_HAND_SOCKETS or { "WeaponSocket", "weapon_r", "RightHandSocket", "r_hand_item_01_01SHJntSocket", "r_hand_weapon", "hand_r" }) do
            local ok, has = pcall(function() return n.Mesh:DoesSocketExist(FName(sn)) end)
            if ok and has then handSock[skel] = sn; return sn end
        end
        return nil
    end
    -- (build 347, Keaton: "the tommy gun marines held guns wrong". A person's arms only know the
    -- guns their own kind carries in the game: a soldier given a Majestic Tommy gun held it
    -- hanging at his side. Each known kind now gets a gun its arms fit - the one picked if it
    -- fits, else its own kind's. CFG.GUN_ANY_PERSON = true: any gun to anyone, as before)
    local FITS = {
        { "Majestic", { "Tommy gun", "Revolver", "Alien-tech rifle", "Alien-tech pistol" } },
        { "Soldier", { "Rifle" } },
        { "Cop", { "Cop shotgun", "Pistol" } },
        { "Farmer", { "Shotgun (farmer)", "Pistol" } },
    }
    local fitSaid = {}
    local function fitGun(n, label)
        if CFG.GUN_ANY_PERSON == true or not GUNS[label] then return label end
        local cn = OK.nameOf(n:GetClass()) or ""
        for _, f in ipairs(FITS) do
            if cn:find(f[1], 1, true) then
                for _, g in ipairs(f[2]) do if g == label then return label end end
                if not fitSaid[f[1] .. label] then fitSaid[f[1] .. label] = true; flog("Guns for people: a %s's arms don't fit a %s: given a %s instead", f[1], label, f[2][1]) end
                return f[2][1]
            end
        end
        return label
    end
    state.giveNpcGun = function(n, label)
        if not valid(n) or not label or label == "Off" or label == "None (as made)" then return false end
        label = fitGun(n, label)
        local who = OK.shortName(n:GetClass()) or "?"
        local before = state.npcGunReport(n)
        local eq = subObj(n, "m_pEquipmentManagerComponent")
        if not eq then flog("Guns for people: %s has no equipment part (can't hold a gun)", who) return false end
        local name = GUNS[label]
        if label == "Their own (if they have a slot)" then
            -- (a weapon slot with nothing made in it: the game's own equip from the first slot)
            local okR = pcall(function() eq:RequestFirstWeaponEquipped(0, false) end)
            flog("Guns for people: %s before: %s | first slot equipped: %s | after: %s", who, before, tostring(okR), state.npcGunReport(n))
            return okR
        end
        local cls, path = gunClass(name)
        if not cls then flog("Guns for people: %s isn't loaded (%s)", name, path) return false end
        local xf = { Rotation = { X = 0, Y = 0, Z = 0, W = 1 }, Translation = locOf(n) or { X = 0, Y = 0, Z = 0 }, Scale3D = { X = 1, Y = 1, Z = 1 } }
        local okS, w = pcall(function()
            local st = OK.getStatics()
            local d = st:BeginDeferredActorSpawnFromClass(OK.getWorld(), cls, xf, 1, n)
            return st:FinishSpawningActor(d, xf)
        end)
        if not (okS and valid(w)) then flog("Guns for people: couldn't make %s (%s)", name, tostring(w)) return false end
        pcall(function() w:SetOwner(n) end)
        pcall(function() w.Instigator = n end)
        local added = pcall(function() local arr = eq.m_aWeaponList; arr[arr:GetArrayNum() + 1] = w end)
        local okE = pcall(function() eq:RequestWeaponEquipped(w) end)
        -- (the game marks it equipped, but the hand is filled by an equip animation the person
        -- never plays: the gun is put in the hand here, at the same hand point as anyone's
        -- gun already in hand, and whatever they held before is put away)
        local sock = state.npcHandSocket and state.npcHandSocket(n) or nil
        for _, old in ipairs(OK.arrayToList(eq.m_aWeaponList) or {}) do
            if valid(old) and OK.keyOf(old) ~= OK.keyOf(w) then pcall(function() old:SetActorHiddenInGame(true) end) end
        end
        pcall(function() w:SetActorHiddenInGame(false) end)
        local okA = sock and pcall(function() w:K2_AttachToComponent(n.Mesh, FName(sock), 2, 2, 1, false) end)
        pcall(function() eq:OnWeaponVisibile(cls) end)
        pcall(function() eq:OnWeaponReady(cls) end)
        local par = nil
        pcall(function() par = w:GetAttachParentActor() end)
        if not state.gunSockLogged then state.gunSockLogged = true; flog("Guns for people: hand point %s (%s)", tostring(sock), okA and "attached" or "not attached") end
        -- (they hold it now; they fight with it through a soldier's attack routine)
        state.armedByMod = state.armedByMod or {}
        state.armedByMod[OK.keyOf(n)] = { n = n, why = state.gunGiveWhy or "spawned", gun = name, w = w }
        flog("Guns for people: %s given %s | before: %s | added to list %s, equip asked %s, in their hands %s | after: %s",
            who, name, before, tostring(added), tostring(okE), (valid(par) and OK.keyOf(par) == OK.keyOf(n)) and "yes" or "no", state.npcGunReport(n))
        return true
    end
    -- TEST row: Riot Hysteria hands out a gun (to find out what makes a person armed)
    local hyst = "Off"
    state.trainerExtras[#state.trainerExtras + 1] = { key = "x_hystgun", page = 15, label = "TEST Riot Hysteria hands out a real gun",
        options = { "Off", "Their own (if they have a slot)", table.unpack(NAMES) },
        get = function() return hyst end, set = function(v) hyst = v; flog("TEST Riot Hysteria hands out: %s", v) end }
    state.hystGunHook = function(n)
        if hyst ~= "Off" and state.isGunPerson(n) then
            state.gunGiveWhy = "riot"
            pcall(state.giveNpcGun, n, hyst)
            state.gunGiveWhy = nil
        end
    end
    -- people the mod armed fight with it: they turn to someone and their gun fires its own
    -- shots from its barrel, in bursts (the soldiers' attack routine was tried: it took over
    -- bodyguards' follow, and nobody fired). Bodyguards shoot every person near (hostile or
    -- not) and keep following; rioters shoot the nearest other person (and chase them with
    -- the soldiers' routine); spawned ones shoot at the nearest player.
    local ATTACK_BT = "/Game/Blueprints/Behaviour/BehaviorTrees/Enemy/BT_Enemy_Combat_Attack.BT_Enemy_Combat_Attack"
    if state.bankAdd then pcall(state.bankAdd, ATTACK_BT) end
    -- the soldiers' own aim-and-shoot moves, by gun (a woman borrows a man's, see borrowAnim)
    local AH = "/Game/Animation/Characters/_human_animations/male/"
    local AIM = {
        { "Shotgun_Cop", AH .. "shotgun/M_police_shotgun_aim_shoot.M_police_shotgun_aim_shoot" },
        { "DoubleBarrel", AH .. "double_barrel/M_double_barrel_shotgun_aim_shoot.M_double_barrel_shotgun_aim_shoot" },
        { "EnemyShotgun", AH .. "double_barrel/M_double_barrel_shotgun_aim_shoot.M_double_barrel_shotgun_aim_shoot" },
        { "Shotgun", AH .. "shotgun/M_police_shotgun_aim_shoot.M_police_shotgun_aim_shoot" },
        { "Rifle", AH .. "rifle_01/M_rifle_aim_shoot.M_rifle_aim_shoot" },
        { "Tommy", AH .. "rifle_01/M_rifle_aim_shoot.M_rifle_aim_shoot" },
        { "", AH .. "pistol_01/M_pistol_aim_shoot.M_pistol_aim_shoot" },
    }
    if state.bankAdd then for _, a in ipairs(AIM) do pcall(state.bankAdd, a[2]) end end
    local function aimAnimFor(gun)
        for _, a in ipairs(AIM) do
            if gun:find(a[1], 1, true) then
                local an = StaticFindObject(a[2])
                if valid(an) then return an end
            end
        end
        return StaticFindObject(AIM[#AIM][2])
    end
    local function muzzleOf(w, n, e)
        -- (where the barrel is: found once per gun, then read straight off)
        if e and e.mz and valid(e.mz.m) then
            local okM, l = pcall(function() return e.mz.m:GetSocketLocation(FName(e.mz.s)) end)
            if okM and l and (l.X ~= 0 or l.Y ~= 0) then return l end
        end
        local at = nil
        for _, cn in ipairs({ "m_pMesh", "Mesh", "WeaponMesh", "SkeletalMeshComponent" }) do
            if not at then pcall(function()
                local m = w[cn]
                for _, sn in ipairs({ "Muzzle", "muzzle", "MuzzleFlash", "Barrel", "muzzle_jnt" }) do
                    if not at and m:DoesSocketExist(FName(sn)) then at = m:GetSocketLocation(FName(sn)); if e then e.mz = { m = m, s = sn } end end
                end
            end) end
        end
        if not (at and type(at.X) == "number" and (at.X ~= 0 or at.Y ~= 0)) then
            pcall(function() at = w:K2_GetActorLocation() end)
        end
        if not (at and type(at.X) == "number" and (at.X ~= 0 or at.Y ~= 0)) then
            local l = locOf(n)
            at = l and { X = l.X, Y = l.Y, Z = l.Z + 40 } or nil
        end
        return at
    end
    OK.addTickJob("armedPeopleFight", 0.1, function()
        if not state.armedByMod or CFG.ARMED_PEOPLE_FIGHT == false then return end
        if state.deathHold and state.deathHold() then return end   -- (build 337: no shots at the dead)
        local now = os.clock()
        local players = {}
        for _, pc in ipairs(controllers()) do local pw = getPawn(pc); if valid(pw) then players[OK.keyOf(pw)] = pw end end
        local people = nil   -- (read once a tick, only when someone needs a new target)
        -- (the world frozen - the trainer's speed, a pause: nobody fights)
        local okG, gd = pcall(function() return OK.getStatics():GetGlobalTimeDilation(OK.getWorld()) end)
        if okG and type(gd) == "number" and gd < 0.05 then return end
        for k, e in pairs(state.armedByMod) do
            local n = e.n
            if not valid(n) or (state.deadChar and state.deadChar(n)) then state.armedByMod[k] = nil
            elseif not (state.isPuppet and state.isPuppet(n)) and not (state.wIsLimp and state.wIsLimp(n))
                and not (function() local okT, td = pcall(function() return n.CustomTimeDilation end); return okT and type(td) == "number" and td < 0.05 end)() then
                local me = locOf(n)
                local guard = state.guards and state.guards[k] ~= nil
                -- (a new target every couple of seconds)
                if me and (now >= (e.pickAt or 0) or not valid(e.target) or (state.deadChar and state.deadChar(e.target))) then
                    e.pickAt = now + 2 + math.random()
                    local target, best = nil, (CFG.ARMED_REACH or 3000) ^ 2
                    if e.why == "spawned" and not guard then
                        for _, pw in pairs(players) do
                            local l = locOf(pw)
                            if l and dist2(l, me) < best then target, best = pw, dist2(l, me) end
                        end
                    else
                        people = people or (wx().npcList and wx().npcList() or {})
                        for _, m in ipairs(people) do
                            local mk = valid(m) and OK.keyOf(m)
                            local l = mk and mk ~= k and not players[mk] and locOf(m)
                            if l and dist2(l, me) < best and not (guard and state.guards[mk]) and not (state.deadChar and state.deadChar(m))
                                and not (state.isPuppet and state.isPuppet(m))
                                and not (state.isBossActor and state.isBossActor(m) and guard and CFG.GUARDS_SHOOT_BOSSES ~= true) then
                                target, best = m, dist2(l, me)
                            end
                        end
                    end
                    e.target = target
                    -- (rioters and spawned people chase with the soldiers' routine; bodyguards never:
                    -- it took over their follow)
                    if target and not guard and CFG.ARMED_CHASE ~= false and now >= (e.btAt or 0) then
                        e.btAt = now + 4
                        pcall(function()
                            local tree = StaticFindObject(ATTACK_BT)
                            local c = n:GetController()
                            if valid(tree) and valid(c) then
                                c:RunBehaviorTree(tree)
                                local bb = state.bbOf(c)
                                bb:SetValueAsObject(FName("AttackTarget"), target)
                                bb:SetValueAsVector(FName("AttackTargetLocation"), target:K2_GetActorLocation())
                                bb:SetValueAsObject(FName("SelfActor"), n)
                            end
                        end)
                    end
                end
                -- a bodyguard keeps up with whoever they guard (an armed one stopped following):
                -- walked over when they fall behind
                if guard and me and now >= (e.followAt or 0) then
                    e.followAt = now + 1
                    local g = state.guards[k]
                    local ol = g and valid(g.owner) and locOf(g.owner)
                    if ol and dist2(ol, me) > (CFG.GUARD_KEEP_UP or 700) ^ 2 then
                        pcall(function() n:GetController():MoveToActor(g.owner, CFG.GUARD_KEEP_NEAR or 300, true, true, true, nil, true) end)
                        e.following = true
                    end
                end
                local t = e.target
                -- (the gun points at who they shoot: they hold it at the hip otherwise)
                if valid(t) and valid(e.w) and me then
                    local tl0 = locOf(t)
                    local wl = nil
                    pcall(function() wl = e.w:K2_GetActorLocation() end)
                    -- (which way its barrel runs, measured once against the gun's own axes from
                    -- its muzzle point: the guns' models don't all point along the same axis)
                    if not e.barrel and e.mz and valid(e.mz.m) and wl then pcall(function()
                        local mzl = e.mz.m:GetSocketLocation(FName(e.mz.s))
                        local dx, dy, dz = mzl.X - wl.X, mzl.Y - wl.Y, mzl.Z - wl.Z
                        local F, R, U = e.w:GetActorForwardVector(), e.w:GetActorRightVector(), e.w:GetActorUpVector()
                        local lx = dx * F.X + dy * F.Y + dz * F.Z
                        local ly = dx * R.X + dy * R.Y + dz * R.Z
                        local lz = dx * U.X + dy * U.Y + dz * U.Z
                        if math.abs(lx) + math.abs(ly) + math.abs(lz) > 5 then
                            e.barrel = { yaw = math.deg(math.atan(ly, lx)), pitch = math.deg(math.atan(lz, math.sqrt(lx * lx + ly * ly))) }
                            if not state.barrelLogged then state.barrelLogged = true; flog("Guns for people: %s's barrel runs %.0f deg round, %.0f deg up from its forward", e.gun or "?", e.barrel.yaw, e.barrel.pitch) end
                        end
                    end) end
                    if tl0 and wl then pcall(function()
                        local dx, dy, dz = tl0.X - wl.X, tl0.Y - wl.Y, tl0.Z + 30 - wl.Z
                        local b = e.barrel or { yaw = 0, pitch = 0 }
                        e.w:K2_SetActorRotation({ Pitch = math.deg(math.atan(dz, math.sqrt(dx * dx + dy * dy))) - b.pitch,
                            Yaw = math.deg(math.atan(dy, dx)) - b.yaw + (CFG.NPC_GUN_YAW or 0), Roll = 0 }, false)
                    end) end
                end
                if me and valid(t) and now >= (e.shotAt or 0) then
                    -- the gun in their hands, and its name for its shot
                    if not valid(e.w) then
                        e.w = nil
                        pcall(function()
                            for _, w in ipairs(OK.arrayToList(n.m_pEquipmentManagerComponent.m_aWeaponList) or {}) do
                                local hid = true
                                pcall(function() hid = w.bHidden end)
                                if valid(w) and not hid then e.w = w end
                            end
                        end)
                        e.gun = valid(e.w) and ((OK.shortName(e.w:GetClass()) or ""):gsub("_C$", "")) or e.gun
                    end
                    local tl = locOf(t)
                    -- (turned to face them)
                    if tl then pcall(function()
                        n:K2_SetActorRotation({ Pitch = 0, Yaw = math.deg(math.atan(tl.Y - me.Y, tl.X - me.X)), Roll = 0 }, false)
                    end) end
                    local from = valid(e.w) and muzzleOf(e.w, n, e) or nil
                    if from and tl and e.gun and state.shootAt then
                        local aim = { X = tl.X, Y = tl.Y, Z = tl.Z + (CFG.ARMED_AIM_Z or 20) }
                        if guard then
                            local skip = {}
                            for gk2, g2 in pairs(state.guards) do skip[gk2] = g2.a end
                            for pk, pw in pairs(players) do skip[pk] = pw end
                            state.gunSkipSet = skip
                        end
                        local ok, fired = pcall(state.shootAt, e.gun, from, aim, n, e.w, t)
                        state.gunSkipSet = nil
                        if ok and fired then pcall(function() e.w:OnWeaponFire(FName("Muzzle")) end) end
                        -- (gun up, aimed: the soldiers' own move, at the start of each burst)
                        -- (women: their borrowed aim looked off: their own body, the gun aimed alone)
                        local woman = OK.nameOf(n:GetClass()):find("Female", 1, true) ~= nil
                        if (e.burst or 0) == 0 and CFG.ARMED_AIM_POSE == true and state.borrowAnim and (not woman or CFG.ARMED_AIM_WOMEN == true) then
                            local an = aimAnimFor(e.gun)
                            if valid(an) then
                                local okA, how = pcall(state.borrowAnim, n, an, CFG.ARMED_AIM_SECONDS or 0.9, false)
                                if not state.aimPoseLogged then state.aimPoseLogged = true; flog("Guns for people: aim move %s (%s)", OK.shortName(an) or "?", (okA and how) and "playing" or "wouldn't play") end
                            end
                        end
                        e.burst = (e.burst or 0) + 1
                        local sg = e.gun:lower():find("shotgun") ~= nil
                        if e.burst >= (sg and 1 or (CFG.ARMED_BURST or 3)) then
                            e.burst = 0
                            e.shotAt = now + (sg and 1.3 or 1.0) + math.random() * 0.6
                        else
                            e.shotAt = now + (CFG.ARMED_GAP or 0.18)
                        end
                        if not e.logged then
                            e.logged = true
                            flog("Guns for people: %s (%s) shoots %s at %s (%s)", OK.shortName(n:GetClass()) or "?", guard and "bodyguard" or e.why,
                                e.gun, OK.shortName(t:GetClass()) or "?", (ok and fired) and "shot out" or "its shot isn't known")
                        end
                    else
                        e.shotAt = now + 1
                    end
                end
            end
        end
    end)
    -- Riot Hysteria's brawl move (the pistol swing looked goofy)
    local HSTYLE = { ["Their own attack (civilians' routine)"] = "own", ["Pistol swing"] = "swing", ["Punches only (no move)"] = "none" }
    add({ key = "x_hyststyle", page = P_FUN, label = "Riot Hysteria brawl move", options = { "Their own attack (civilians' routine)", "Pistol swing", "Punches only (no move)" },
        get = function() for k2, v2 in pairs(HSTYLE) do if v2 == (CFG.HYSTERIA_STYLE or "own") then return k2 end end return "Their own attack (civilians' routine)" end,
        set = function(v) CFG.HYSTERIA_STYLE = HSTYLE[v] or "own"; flog("Riot Hysteria brawl move: %s", v) end })
    -- spawner: people made by the trainer carry a gun (bosses never)
    local spawnGun = "None (as made)"
    add({ key = "s_spawngun", page = P_SPAWN, label = "Spawned people carry (not bosses)", options = { "None (as made)", table.unpack(NAMES) },
        get = function() return spawnGun end, set = function(v) spawnGun = v; flog("Spawned people carry: %s", v) end })
    state.spawnGunHook = function(a)
        if spawnGun == "None (as made)" or not state.isGunPerson(a) then return end
        -- (a moment after it's made, once its equipment has set itself up)
        OK.later(1.0, "spawnGun", function() if valid(a) then pcall(state.giveNpcGun, a, spawnGun) end end)
    end
end)()

------------------------------------------------------------------------------------------
-- Spawned bosses roam: a boss the trainer made (Robo-Prez only moves when his fight's script
-- tells him to) walks after the nearest player, wherever they are, instead of standing still.
-- The AI's own path-finding move first; if he doesn't budge, he's walked there directly.
------------------------------------------------------------------------------------------
;(function()
    -- SPAWNED BOSSES' WHOLE FIGHT: a spawned boss isn't in its mission, so nothing moved it
    -- through its phases (Robo-Prez's laser and later attacks come with them) or ran its fight.
    -- Here its phases move on as it's hurt (and with time, as a spawned one is hard to hurt),
    -- and Robo-Prez runs his own boss routine at the nearest player, on foot or in the saucer.
    local fight = "On (phases by damage and time)"
    add({ key = "s_bossfight", page = P_SPAWN, label = "Spawned bosses use all their attacks", options = { "On (phases by damage and time)", "Phases by damage only", "Off" },
        get = function() return fight end, set = function(v) fight = v; flog("Spawned bosses' whole fight: %s", v) end })
    local ROBO_BT = "/Game/Blueprints/Behaviour/BehaviorTrees/Enemy/Boss/Roboprez/BT_Boss_Roboprez.BT_Boss_Roboprez"
    if state.bankAdd then pcall(state.bankAdd, ROBO_BT) end
    local function bossFight(b, t, target, now, robo)
        if fight == "Off" then return false end
        -- its phases: how many the game's bar shows (the list holds one more)
        local n = 0
        pcall(function() n = b.m_pBossDataAsset.m_aPhases:GetArrayNum() end)
        local shown = math.max(1, (n or 0) - 1)
        local cur = 0
        pcall(function() cur = b.m_iCurrentPhase end)
        if shown > 1 then
            local hr = (OK.healthRatio and OK.healthRatio(b)) or 1
            local byHp = math.min(shown - 1, math.floor((1 - hr) * shown))
            t.phaseAt = t.phaseAt or (now + (CFG.BOSS_PHASE_EVERY or 45))
            local want = math.max(cur or 0, byHp)
            if fight == "On (phases by damage and time)" and now >= t.phaseAt then
                t.phaseAt = now + (CFG.BOSS_PHASE_EVERY or 45)
                want = ((cur or 0) + 1) % shown
            end
            if want ~= cur then
                pcall(function() b.m_iCurrentPhase = want end)
                local okR = pcall(function() b:RetriggerChangePhase() end)
                pcall(function() b:OnPhaseChanged(want) end)
                flog("Spawned boss %s: phase %d of %d (%s)", OK.shortName(b:GetClass()) or "?", want + 1, shown, okR and "its phase change played" or "set")
            end
        end
        -- Robo-Prez's own fight, at the nearest player (the saucer too)
        if robo and valid(target) and now >= (t.btAt or 0) then
            t.btAt = now + 4
            local ctl = nil
            pcall(function() ctl = b:GetController() end)
            if valid(ctl) then
                if not t.btRun then
                    local tree = StaticFindObject(ROBO_BT)
                    local okB = valid(tree) and pcall(function() ctl:RunBehaviorTree(tree) end)
                    t.btRun = okB or "tried"
                    flog("Spawned Robo-Prez: his own boss fight %s", okB and "running" or "not loaded yet")
                end
                local bbs = {}
                pcall(function() bbs[#bbs + 1] = state.bbOf(ctl) end)
                pcall(function() bbs[#bbs + 1] = b.m_BlackBoardComponent end)
                for _, bb in ipairs(bbs) do
                    for _, key in ipairs({ "TargetActor", "AttackTarget", "Target", "EnemyActor", "PlayerActor", "Player" }) do
                        pcall(function() bb:SetValueAsObject(FName(key), target) end)
                    end
                    pcall(function() bb:SetValueAsVector(FName("AttackTargetLocation"), target:K2_GetActorLocation()) end)
                end
                pcall(function() b:SetCurrentTarget(target) end)
            end
            return t.btRun == true
        end
        return robo and t.btRun == true
    end
    local mode = "On (chase the nearest player)"
    add({ key = "s_bossroam", page = P_SPAWN, label = "Spawned bosses walk after players", options = { "On (chase the nearest player)", "Off" },
        get = function() return mode end, set = function(v) mode = v; flog("Spawned bosses walk after players: %s", v) end })
    local track = {}
    OK.onWorldChange(function() track = {} end)
    local logged = {}
    OK.addTickJob("bossRoam", 0.1, function()
        if (mode == "Off" and fight == "Off") or not state.modSpawned or not state.isBossActor then return end
        local now = os.clock()
        for k in pairs(state.modSpawned) do
            local b = track[k] and track[k].b
            if not b and (not track[k] or (now >= (track[k].retryAt or 0) and (track[k].tries or 0) < 4)) then
                -- (looked up now and then: the spawner only keeps keys, and people aren't bosses)
                local tries = track[k] and track[k].tries or 0
                for _, n in ipairs(wx().npcList and wx().npcList() or {}) do
                    if valid(n) and OK.keyOf(n) == k then
                        if state.isBossActor(n) then track[k] = { b = n, at = 0 }; b = n else track[k] = { b = false, tries = 99 } end
                        break
                    end
                end
                if not b and not (track[k] and track[k].tries == 99) then track[k] = { b = false, tries = tries + 1, retryAt = now + 3 } end
            end
            local t = track[k]
            -- a spawned boss that has died: no fight script to play his death out, so he stood
            -- there (Robo-Prez kept turning to face you) - his mind switched off and his body let
            -- go to fall as a ragdoll, then cleared away after a while
            if b and valid(b) and not t.deathDone and CFG.BOSS_DEATH_RAGDOLL ~= false then
                local hr = OK.healthRatio and OK.healthRatio(b)
                if (state.deadChar and state.deadChar(b)) or (hr and hr <= 0.001) then
                    t.deathDone = true
                    pcall(function() b:GetController().BrainComponent:StopLogic("dead") end)
                    pcall(function() b:GetController():UnPossess() end)
                    pcall(function() b.CharacterMovement:DisableMovement() end)
                    pcall(function() b.CapsuleComponent:SetCollisionEnabled(0) end)
                    local okR = pcall(function()
                        local m = b.Mesh
                        m:SetCollisionProfileName(FName("Ragdoll"))
                        m:SetAllBodiesSimulatePhysics(true)
                        m:SetSimulatePhysics(true)
                        m:WakeAllRigidBodies()
                    end)
                    flog("Spawned boss %s died: %s", OK.shortName(b:GetClass()) or "?", okR and "falls as a ragdoll" or "stopped (no ragdoll)")
                    local bb = b
                    OK.later(CFG.BOSS_BODY_SECONDS or 30, "bossBody" .. k, function() if valid(bb) then pcall(function() bb:K2_DestroyActor() end) end end)
                end
            end
            if b and valid(b) and not (t and t.deathDone) and not (state.deadChar and state.deadChar(b)) and not (state.isPuppet and state.isPuppet(b)) then
                local bl = locOf(b)
                local target, best = nil, nil
                for _, pc in ipairs(controllers()) do
                    local pw = getPawn(pc)
                    local l = valid(pw) and locOf(pw)
                    if l and bl then local d = dist2(l, bl); if not best or d < best then target, best = pw, d end end
                end
                local robo = OK.shortName(b:GetClass()):find("Roboprez", 1, true) ~= nil
                -- (against a saucer: his own fight, untouched - walked and kept weak he shook)
                local saucer = target and OK.nameOf(target:GetClass()):find("Saucer", 1, true) ~= nil
                -- (his whole fight; when his own routine runs, it moves him - no walking him too)
                local okF, own = pcall(bossFight, b, t, target, now, robo)
                local noWalk = saucer or (okF and own) or mode == "Off"
                local keep = robo and (CFG.BOSS_ROAM_STOP_ROBOPREZ or 4000) or (CFG.BOSS_ROAM_STOP or 1500)
                -- (Robo-Prez on foot: open to damage, as in his weak moments of the fight; a
                -- spawned one never got there and only the saucer could hurt him)
                -- (hurtable all the time: his weak state once, and the game's "can be damaged"
                -- switch held on - the fight turns it off between his weak moments; his health
                -- is logged when it first drops, to show it works)
                if robo and CFG.ROBOPREZ_ON_FOOT_DAMAGE ~= false then
                    if not t.weakDone then
                        t.weakDone = true
                        local okW = pcall(function() b:OnEnterWeakState() end)
                        flog("Spawned Robo-Prez: hurtable all the time (%s)", okW and "his weak state on, damage switch held on" or "damage switch held on")
                    end
                    pcall(function() if not b.bCanBeDamaged then b.bCanBeDamaged = true end end)
                    -- (his shield - the lightning bolts on his bar - soaked every hit until a
                    -- whole bolt went at once; it's kept empty, and anything he's immune to cleared)
                    if now >= (t.shieldAt or 0) then
                        t.shieldAt = now + 0.5
                        pcall(function() OK.setRatio(OK.stat(b, "m_pShieldStat"), 0) end)
                        if not t.immuneDone then
                            t.immuneDone = true
                            local okI = pcall(function()
                                local dc = b.m_pDamageComponent or OK.subObj(b, "m_pDamageComponent")
                                dc.m_aImmuneAgainstDamageTypes:Empty()
                            end)
                            flog("Spawned Robo-Prez: shield kept empty, immunities %s", okI and "cleared" or "not found")
                        end
                    end
                    local hr = OK.healthRatio and OK.healthRatio(b)
                    if hr and t.hr0 and hr < t.hr0 - 0.001 and not t.hurtLogged then t.hurtLogged = true; flog("Spawned Robo-Prez: took damage (%.0f%% left)", hr * 100) end
                    t.hr0 = t.hr0 or hr
                end
                if noWalk then goto nextBoss end
                if target and best and best > keep ^ 2 then
                    -- the AI's own walk, asked again every 2 s
                    if now >= (t.at or 0) then
                        t.at = now + 2
                        local ctl = nil
                        pcall(function() ctl = b:GetController() end)
                        local okM, r = pcall(function() return ctl:MoveToActor(target, keep * 0.6, true, true, false, nil, true) end)
                        pcall(function() b.CharacterMovement:SetMovementMode(1, 0) end)
                        if not logged[k] then logged[k] = true; flog("Spawned boss %s walks after the nearest player (AI move: %s)", OK.shortName(b:GetClass()) or "?", okM and tostring(r) or "not taken") end
                        -- (has he moved since the last ask? if not, walk him directly)
                        if t.last and bl and dist2(t.last, bl) < 60 ^ 2 then t.push = true else t.push = false end
                        t.last = bl
                    end
                    if t.push then
                        local tl = locOf(target)
                        if tl and bl then
                            local dx, dy = tl.X - bl.X, tl.Y - bl.Y
                            local len = math.sqrt(dx * dx + dy * dy)
                            if len > 1 then
                                pcall(function() b:AddMovementInput({ X = dx / len, Y = dy / len, Z = 0 }, 1.0, true) end)
                                -- (turned smoothly toward them: snapping each step made his feet jitter)
                                local want = math.deg(math.atan(dy, dx))
                                local cur = want
                                pcall(function() cur = b:K2_GetActorRotation().Yaw end)
                                local diff = (want - cur + 540) % 360 - 180
                                local step = (CFG.BOSS_TURN_RATE or 90) * 0.1
                                if math.abs(diff) > 2 then
                                    pcall(function() b:K2_SetActorRotation({ Pitch = 0, Yaw = cur + math.max(-step, math.min(step, diff)), Roll = 0 }, false) end)
                                end
                            end
                        end
                    end
                else
                    t.push = false
                end
            end
            ::nextBoss::
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- Silhouette on your side (your puppet, or your bodyguard): her shots hurt people too. In
-- her fight they're made to hurt only Crypto; here every shot of hers (probe, atomizer,
-- purple beam, her blasts) damages the people it passes, never the players.
------------------------------------------------------------------------------------------
;(function()
    local hit = {}      -- [shot key .. person key] = time
    OK.onWorldChange(function() hit = {} end)
    local DMG = { NasalProbe = 60, Atomizer = 35, Shockomator = 25, AOE = 80 }
    local function kindOf(cn)
        for k in pairs(DMG) do if cn:find(k, 1, true) then return k end end
        return nil
    end
    local function onOurSide(b)
        local k = OK.keyOf(b)
        return (state.isPuppet and state.isPuppet(b)) or (state.guards and state.guards[k] ~= nil)
    end
    local SHOTS = { "BP_Projectile_NasalProbe_C", "BP_ProjectileBullet_AtomizerBeam_C", "BP_Projectile_Beam_Shockomator_C", "BP_Projectile_BossAOE_ParticleExploder_C" }
    local born = {}   -- [shot key] = first seen
    OK.addTickJob("silhouetteHurtsPeople", 0.3, function()
        if CFG.SILHOUETTE_HURTS_PEOPLE == false or not state.gameDamage then return end
        -- (only a Silhouette on our side counts: no bodyguard and no puppet, no search for her)
        if next(state.guards or {}) == nil and not (state.anyPuppet and state.anyPuppet()) then return end
        local sils = {}
        for _, b in ipairs(FindAllOf("BP_Character_Enemy_BossSilhouette_C") or {}) do
            if valid(b) and onOurSide(b) then sils[OK.keyOf(b)] = b end
        end
        if not next(sils) then return end
        local people = nil
        local now = os.clock()
        if now >= (state.silHitTrimAt or 0) then
            state.silHitTrimAt = now + 20
            for k, t in pairs(hit) do if now - t > 10 then hit[k] = nil end end
            for k, t in pairs(born) do if now - t > 60 then born[k] = nil end end
        end
        local players = {}
        for _, pc in ipairs(controllers()) do local pw = getPawn(pc); if valid(pw) then players[OK.keyOf(pw)] = true end end
        -- (only her own kinds of shot: looking through every shot in the world and every person
        -- for each one cost most of a second each second, and the frame rate fell apart)
        local shots = {}
        for _, cn in ipairs(SHOTS) do for _, pr in ipairs(FindAllOf(cn) or {}) do shots[#shots + 1] = pr end end
        if #shots > (CFG.SIL_SHOTS_MAX or 40) then
            -- (her probe shots never go away: only the newest ones count)
            local keep = {}
            for k = #shots - (CFG.SIL_SHOTS_MAX or 40) + 1, #shots do keep[#keep + 1] = shots[k] end
            shots = keep
        end
        if not state.silPeopleAt or now >= state.silPeopleAt then
            state.silPeopleAt = now + 1
            state.silPeople = {}
            local bl0 = nil
            for _, b in pairs(sils) do bl0 = locOf(b) break end
            for _, n in ipairs(wx().npcList and wx().npcList() or {}) do
                local nl = valid(n) and locOf(n)
                if nl and bl0 and dist2(nl, bl0) < (CFG.SIL_PEOPLE_RANGE or 6000) ^ 2 then state.silPeople[#state.silPeople + 1] = n end
            end
        end
        local playerLocs = {}
        for _, pc in ipairs(controllers()) do local pw = getPawn(pc); local l = valid(pw) and locOf(pw); if l then playerLocs[#playerLocs + 1] = l end end
        for _, pr in ipairs(shots) do
            if valid(pr) then
                local o = nil
                pcall(function() o = pr:GetOwner() end)
                if valid(o) and not sils[OK.keyOf(o)] then pcall(function() o = o:GetOwner() end) end
                local b = valid(o) and sils[OK.keyOf(o)] or nil
                local kind = b and kindOf(OK.shortName(pr:GetClass()) or "") or nil
                local pk0 = OK.keyOf(pr)
                born[pk0] = born[pk0] or now
                -- (her probe shots never go away by themselves: hers on our side are cleared after a while)
                if kind == "NasalProbe" and now - born[pk0] > (CFG.SIL_PROBE_LIFE or 8) then
                    pcall(function() pr:K2_DestroyActor() end); born[pk0] = nil; kind = nil
                end
                -- (on our side her charged purple beam still locked onto Crypto: a beam of hers
                -- that reaches a player is put out)
                if kind == "Shockomator" and state.guards and state.guards[OK.keyOf(b)] then
                    local pl0, bl0 = locOf(pr), locOf(b)
                    for _, l in ipairs(playerLocs) do
                        if pl0 and bl0 then
                            local dx, dy, dz = pl0.X - bl0.X, pl0.Y - bl0.Y, pl0.Z - bl0.Z
                            local len2 = dx * dx + dy * dy + dz * dz
                            local t = len2 > 0 and math.max(0, math.min(1, ((l.X - bl0.X) * dx + (l.Y - bl0.Y) * dy + (l.Z - bl0.Z) * dz) / len2)) or 0
                            if dist2(l, { X = bl0.X + dx * t, Y = bl0.Y + dy * t, Z = bl0.Z + dz * t }) < 300 ^ 2 then
                                pcall(function() pr:K2_DestroyActor() end)
                                if not state.silBeamOffLogged then state.silBeamOffLogged = true; flog("Silhouette bodyguard: her purple beam at a player put out") end
                                kind = nil
                                break
                            end
                        end
                    end
                end
                if kind then
                    people = state.silPeople or {}
                    local pl = locOf(pr)
                    local bl = locOf(b)
                    local beam = kind == "Shockomator"
                    for _, n in ipairs(people) do
                        local nk = valid(n) and OK.keyOf(n)
                        if nk and nk ~= OK.keyOf(b) and not players[nk] and not (state.deadChar and state.deadChar(n)) then
                            local nl = locOf(n)
                            local near = false
                            if nl and pl then
                                if beam and bl then
                                    -- (the beam: anywhere along the line from her to its end)
                                    local dx, dy, dz = pl.X - bl.X, pl.Y - bl.Y, pl.Z - bl.Z
                                    local len2 = dx * dx + dy * dy + dz * dz
                                    local t = len2 > 0 and math.max(0, math.min(1, ((nl.X - bl.X) * dx + (nl.Y - bl.Y) * dy + (nl.Z - bl.Z) * dz) / len2)) or 0
                                    near = dist2(nl, { X = bl.X + dx * t, Y = bl.Y + dy * t, Z = bl.Z + dz * t }) < (CFG.SIL_BEAM_WIDTH or 160) ^ 2
                                else
                                    near = dist2(nl, pl) < (CFG.SIL_SHOT_REACH or (kind == "AOE" and 450 or 180)) ^ 2
                                end
                            end
                            local key = OK.keyOf(pr) .. ":" .. nk
                            -- (once per shot; the beam again every half second)
                            if near and (not hit[key] or (beam and now - hit[key] > 0.5)) then
                                hit[key] = now
                                pcall(state.gameDamage, n, DMG[kind] * (CFG.SIL_PEOPLE_DAMAGE or 1), b)
                                if not state.silHurtLogged then state.silHurtLogged = true; flog("Silhouette on your side: her %s hurts people", kind) end
                            end
                        end
                    end
                end
            end
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- A boss removed by the trainer left its health bar on the HUD: with no boss alive, the
-- game's boss bar is put away (the game shows it again when a boss fight starts).
------------------------------------------------------------------------------------------
-- and while every boss alive is on our side (a bodyguard or a puppet), its bar stays away
-- too; it comes back when a boss is an enemy again
;(function()
    local hiddenByUs = false
    -- (kept by address, and a new map can put an enemy boss at an old one's address)
    OK.onWorldChange(function() state.ourBosses = {} end)
    OK.addTickJob("bossBarOurSide", 0.5, function()
        if CFG.BOSS_BAR_OUR_SIDE == false then return end
        local ours, enemy = 0, 0
        state.ourBosses = state.ourBosses or {}
        -- (no bodyguard, no puppet, no boss that was ours, and no bar put away: nothing to look
        -- for, so the people around aren't gone through twice a second)
        if not hiddenByUs and next(state.ourBosses) == nil and next(state.guards or {}) == nil
            and not (state.anyPuppet and state.anyPuppet()) then return end
        local pl = {}
        for _, pc in ipairs(controllers()) do local pw = getPawn(pc); local l = valid(pw) and locOf(pw); if l then pl[#pl + 1] = l end end
        local enemyNames = {}
        for _, n in ipairs(wx().npcList and wx().npcList() or {}) do
            if valid(n) and state.isBossActor and state.isBossActor(n) and not (state.deadChar and state.deadChar(n)) then
                local k = OK.keyOf(n)
                if (state.guards and state.guards[k] ~= nil) or (state.isPuppet and state.isPuppet(n)) then state.ourBosses[k] = true end
                if state.ourBosses[k] then ours = ours + 1
                else
                    -- (an enemy boss only counts near a player: one standing far off in the map
                    -- kept the bar up)
                    local l, near = locOf(n), false
                    for _, p in ipairs(pl) do if l and dist2(l, p) < (CFG.BOSS_BAR_NEAR or 15000) ^ 2 then near = true end end
                    if near then enemy = enemy + 1; enemyNames[#enemyNames + 1] = OK.shortName(n:GetClass()) or "?" end
                end
            end
        end
        if ours > 0 and enemy > 0 and not state.bossBarWhyLogged then
            state.bossBarWhyLogged = true
            flog("Boss on your side, but its bar stays: enemy boss(es) near: %s", table.concat(enemyNames, ", "))
        end
        local want = ours > 0 and enemy == 0
        if want or hiddenByUs then
            for _, pc in ipairs(controllers()) do
                for _, hud in ipairs(OK.hudWidgetsOf(pc)) do
                    local bar = subObj(hud, "BPW_UI_HUD_BossHealthBar")
                    if bar then
                        if want then pcall(function() if bar:GetVisibility() ~= 1 then bar:SetVisibility(1) end end)
                        elseif enemy > 0 then pcall(function() bar:SetVisibility(3) end) end
                    end
                end
            end
            if want and not hiddenByUs then flog("Boss on your side: its health bar put away") end
            hiddenByUs = want
        end
    end)
end)()
state.hideBossBarIfNone = function()
    for _, n in ipairs(wx().npcList and wx().npcList() or {}) do
        if valid(n) and state.isBossActor and state.isBossActor(n) and not (state.deadChar and state.deadChar(n)) then return end
    end
    local hidden = 0
    for _, pc in ipairs(controllers()) do
        for _, hud in ipairs(OK.hudWidgetsOf(pc)) do
            local bar = subObj(hud, "BPW_UI_HUD_BossHealthBar")
            if bar then pcall(function() bar:SetVisibility(1) end); hidden = hidden + 1 end
        end
    end
    if hidden > 0 then flog("No boss left: the boss health bar put away (%d)", hidden) end
end

------------------------------------------------------------------------------------------
-- AREA 42 JETS (Combat page): the parked planes from Area 42 take off as an enemy. Two jets
-- circle in, line up on a player and make strafing runs with their guns - pull up, come round,
-- again. Turned on by the wanted level, the saucer or always (for testing). They're people as
-- far as the game is concerned (a character with a plane's body), so they can be shot down:
-- then they dive and blow up. Their landing gear is folded away (hidden) in the air.
------------------------------------------------------------------------------------------
;(function()
    local CLS = "/Game/Blueprints/Character/Objects/BP_PlaneCharacter.BP_PlaneCharacter_C"
    local GUN = "/Game/Blueprints/Projectiles/BP_ProjectileBullet_ArmquistMachineGun.BP_ProjectileBullet_ArmquistMachineGun_C"
    local MISSILE = "/Game/Blueprints/Projectiles/BP_Projectile_HomingMissile.BP_Projectile_HomingMissile_C"
    local ENGINE = "/Game/Audio/Waves/Boss_VTS/Roboprez/Roboprez_SFX_Projectile_SAM_Jet_Loop.Roboprez_SFX_Projectile_SAM_Jet_Loop"
    -- (the bomber's model too, loaded in the menu: away from Area 42 it couldn't be found and
    -- the bomber went up wearing the jet)
    if state.bankAdd then for _, p in ipairs({ CLS, GUN, MISSILE, ENGINE, "/Game/Meshes/Vehicles/Big_Airplane.Big_Airplane", "/Game/Meshes/Vehicles/Military_Jet.Military_Jet" }) do pcall(state.bankAdd, p) end end
    local J = { mode = "Off", jets = {}, logged = false }
    state.area42J = J   -- (build 336: overkill_planes.lua puts our own jet and bomber on them)
    -- (the enemy clock: stops while the trainer is open or people are frozen - build 327)
    local function clk() return state.enemyNow and state.enemyNow() or os.clock() end
    local GUNSND = "/Game/Audio/Cues/Weapon/NPC/s_weap_armquist_machinegun_shoot_cue.s_weap_armquist_machinegun_shoot_cue"
    local PASSSND = "/Game/Audio/Cues/Weapon/NPC/s_weap_armquist_rocket_pass_cue.s_weap_armquist_rocket_pass_cue"
    local DIESND = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_destroy_cue.s_vehicle_tank_destroy_cue"
    local HITSND = "/Game/Audio/Cues/Vehicle/s_vehicle_tank_damage_hull_cue.s_vehicle_tank_damage_hull_cue"
    if state.bankAdd then for _, p in ipairs({ GUNSND, PASSSND, DIESND, HITSND }) do pcall(state.bankAdd, p) end end
    local function esnd(p, at, v, pitch) if state.enemySound and at then pcall(state.enemySound, p, at, v, pitch) end end
    local MODES = { "Off", "Wanted level 3 and up", "Saucer only", "Wanted 3+ or the saucer", "Always (test)" }
    add({ key = "c_jets", page = P_COMBAT, label = "Area 42 jets: strafing runs", options = MODES,
        get = function() return J.mode end, set = function(v) J.mode = v; flog("Area 42 jets: %s", v) end })
    -- (for testing: two jets sent straight at Player 1, whatever the wanted level)
    J.force = "Off"
    add({ key = "c_jetsnow", page = P_COMBAT, label = "Area 42 jets: send two at me now (test)", options = { "Off", "Send them", "One circling right above me", "Three bombers only" },
        get = function() return J.force end,
        set = function(v)
            J.force = v
            if v == "Send them" or v == "Three bombers only" then J.nextSpawn = 0 end
            if v == "One circling right above me" then J.showNow = true end
            flog("Area 42 jets test: %s (plane %s)", v, valid(StaticFindObject(CLS)) and "loaded" or "NOT loaded yet")
        end })
    local function obj(p) local o = StaticFindObject(p); if not valid(o) then pcall(function() LoadAsset(p) end); o = StaticFindObject(p) end; return valid(o) and o or nil end
    local function players()
        local out = {}
        -- (the list is of controllers themselves: read as {pc, slot} it was always empty, so
        -- no jet ever took off)
        for slot, pc in ipairs(controllers()) do
            local pw = nil
            pcall(function() pw = pc.Pawn end)
            if valid(pw) then out[#out + 1] = { pc = pc, pawn = pw, slot = slot } end
        end
        return out
    end
    local function wanted()
        local lv = 0
        pcall(function() lv = FindFirstOf("GameStateBase"):GetAlertSystemManager():GetCurrentResponseLevelIndex() end)
        lv = lv or 0
        if J.mode ~= "Off" and lv ~= J.lastLv then J.lastLv = lv; flog("Area 42 jets: wanted level now %s", tostring(lv)) end
        return lv
    end
    local function anyInSaucer()
        for _, p in ipairs(players()) do if state.wheelInSaucer and state.wheelInSaucer(p.pawn) then return true, p end end
        return false
    end
    local function wantJets()
        if not state.inLiveMap then return false end
        if J.force == "Send them" or J.force == "One circling right above me" or J.force == "Three bombers only" then return true end
        if J.mode == "Off" then return false end
        if J.mode == "Always (test)" then return true end
        local w3, sc = wanted() >= 3, anyInSaucer()
        if J.mode == "Wanted level 3 and up" then return w3 end
        if J.mode == "Saucer only" then return sc end
        return w3 or sc
    end
    local function ground(x, y, z, ignore)
        local gz = nil
        pcall(function()
            local hit = {}
            if StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"):LineTraceSingle(OK.getWorld(), { X = x, Y = y, Z = z + 20000 }, { X = x, Y = y, Z = z - 20000 }, 0, false, ignore or {}, 0, hit, true,
                { R = 0, G = 0, B = 0, A = 0 }, { R = 0, G = 0, B = 0, A = 0 }, 0) then
                local p = hit.ImpactPoint or hit.Location
                if p and type(p.Z) == "number" then gz = p.Z end
            end
        end)
        return gz
    end
    -- the landing gear: any bone named like a wheel or the gear, hidden (and logged once)
    local function foldGear(a, meshIn)
        local mesh = meshIn
        if not valid(mesh) then pcall(function() mesh = a.Mesh end) end
        if not valid(mesh) then return 0 end
        local names, hidden = {}, 0
        pcall(function()
            local n = mesh:GetNumBones()
            for b = 0, n - 1 do
                local bn = mesh:GetBoneName(b):ToString()
                names[#names + 1] = bn
                local lo = bn:lower()
                if lo:find("wheel", 1, true) or lo:find("gear", 1, true) or lo:find("tire", 1, true) or lo:find("tyre", 1, true) or lo:find("strut", 1, true) then
                    mesh:HideBoneByName(FName(bn), 0)
                    hidden = hidden + 1
                end
            end
        end)
        if not J.bonesLogged then
            J.bonesLogged = true
            flog("Area 42 jet: %d bones on %s (%s), %d landing gear bones hidden", #names, OK.shortName(mesh) or "?", table.concat(names, ", "):sub(1, 900), hidden)
        end
        return hidden
    end
    -- THE REAL PARKED JETS: Area 42's parked jets are these same plane characters, built from
    -- separate pieces (body, wings, tanks...) that fly apart when one blows up. The pieces of one
    -- are written down (model, where it sits on the plane) the first time one is near, so the
    -- mod's jets are built from the same pieces anywhere - and come apart into them when they
    -- crash.
    local PARTS_FILE = "overkill_jet_parts.txt"
    local function assetPath(o) local p = nil; pcall(function() p = (o:GetFullName():gsub("^%S+%s+", "")) end); return p end
    local function readParts()
        if J.parts ~= nil then return J.parts end
        local list = {}
        pcall(function()
            local fh = io.open(PARTS_FILE, "r")
            if not fh then return end
            for line in fh:lines() do
                local kind, path, x, y, z, p, yw, r, sx, sy, sz = line:match("^(%a+)|([^|]+)|([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)|([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)|([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)")
                if kind then list[#list + 1] = { kind = kind, path = path, loc = { X = tonumber(x), Y = tonumber(y), Z = tonumber(z) }, rot = { Pitch = tonumber(p), Yaw = tonumber(yw), Roll = tonumber(r) }, sc = { X = tonumber(sx), Y = tonumber(sy), Z = tonumber(sz) } } end
            end
            fh:close()
        end)
        J.parts = (#list > 0) and list or false
        return J.parts
    end
    local function captureParts()
        if J.partsCaptured or (readParts() and CFG.JET_PARTS_RECAPTURE ~= true) then return end
        local mine = {}
        for _, jet in ipairs(J.jets) do if valid(jet.a) then mine[OK.keyOf(jet.a)] = true end end
        for _, pl in ipairs(FindAllOf("BP_PlaneCharacter_C") or {}) do
            if valid(pl) and not mine[OK.keyOf(pl)] then
                local al, ar = locOf(pl), nil
                pcall(function() ar = pl:K2_GetActorRotation() end)
                if al and ar then
                    local comps = {}
                    pcall(function()
                        local arr = pl:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.MeshComponent"))
                        for _, c in ipairs(OK.arrayToList(arr) or {}) do local cc = c; if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end; if valid(cc) then comps[#comps + 1] = cc end end
                    end)
                    -- (the list by class came back empty last time - nothing was written down:
                    -- everything under the plane's root as well, and its own mesh)
                    if #comps == 0 then
                        local seen = {}
                        local function take(c) if valid(c) and not seen[OK.keyOf(c)] then seen[OK.keyOf(c)] = true; comps[#comps + 1] = c end end
                        pcall(function() take(pl.Mesh) end)
                        pcall(function()
                            local out = {}
                            pl:K2_GetRootComponent():GetChildrenComponents(true, out)
                            for _, c in ipairs(out) do local cc = c; if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end; take(cc) end
                        end)
                    end
                    if not J.captureDiag then
                        J.captureDiag = true
                        local names = {}
                        for _, c in ipairs(comps) do names[#names + 1] = OK.shortName(c) or "?" end
                        flog("Area 42 jets: parked jet %s has %d part(s): %s", OK.shortName(pl) or "?", #comps, table.concat(names, ", "):sub(1, 600))
                    end
                    local lines, desc = {}, {}
                    local yr = math.rad(ar.Yaw)
                    for _, c in ipairs(comps) do
                        local kind, asset = nil, nil
                        pcall(function() local m = c.StaticMesh; if valid(m) then kind, asset = "static", m end end)
                        if not kind then pcall(function() local m = c.SkeletalMesh; if valid(m) then kind, asset = "skel", m end end) end
                        local vis = true
                        pcall(function() vis = c:IsVisible() end)
                        local path = kind and assetPath(asset)
                        if kind and path and vis then
                            local cl, cr, cs = c:K2_GetComponentLocation(), c:K2_GetComponentRotation(), c:K2_GetComponentScale()
                            local dx, dy, dz = cl.X - al.X, cl.Y - al.Y, cl.Z - al.Z
                            local lx = dx * math.cos(-yr) - dy * math.sin(-yr)
                            local ly = dx * math.sin(-yr) + dy * math.cos(-yr)
                            lines[#lines + 1] = string.format("%s|%s|%.1f,%.1f,%.1f|%.1f,%.1f,%.1f|%.3f,%.3f,%.3f", kind, path, lx, ly, dz, cr.Pitch - ar.Pitch, cr.Yaw - ar.Yaw, cr.Roll - ar.Roll, cs.X, cs.Y, cs.Z)
                            desc[#desc + 1] = (OK.shortName(c) or "?") .. "=" .. (OK.nameOf(asset) or "?"):gsub("^%S+%s+", "")
                        end
                    end
                    if #lines > 0 then
                        J.partsCaptured = true
                        pcall(function() local fh = io.open(PARTS_FILE, "w"); if fh then fh:write(table.concat(lines, "\n"), "\n"); fh:close() end end)
                        J.parts = nil
                        flog("Area 42 jets: a parked jet's %d piece(s) written down: %s", #lines, table.concat(desc, ", "):sub(1, 1200))
                        return
                    end
                end
            end
        end
    end
    -- (snapshots: the nearest parked plane's facing and the camera's - stand on one facing
    -- its nose and press the Guide button, and the log says which way its model points)
    state.planeReport = function()
        local pc = OK.player1Controller()
        local pw = nil
        pcall(function() pw = pc.Pawn end)
        local pl = valid(pw) and locOf(pw)
        if not pl then return end
        local best, bd = nil, 6000 * 6000
        for _, p in ipairs(FindAllOf("BP_PlaneCharacter_C") or {}) do
            local l = valid(p) and locOf(p)
            if l then local d = (l.X - pl.X) ^ 2 + (l.Y - pl.Y) ^ 2; if d < bd then bd, best = d, p end end
        end
        if not best then return end
        local ay, cy = "?", "?"
        pcall(function() ay = string.format("%.0f", best:K2_GetActorRotation().Yaw) end)
        pcall(function() cy = string.format("%.0f", pc.PlayerCameraManager:GetCameraRotation().Yaw) end)
        flog("  nearest plane %s %.0f m away: plane yaw %s, camera yaw %s", OK.shortName(best) or "?", math.sqrt(bd) / 100, ay, cy)
        -- (and the nearest parked bomber: stand on one facing its nose for the bomber's turn)
        local bb, bbd = nil, 8000 * 8000
        for _, p in ipairs(FindAllOf("BP_Big_Airplane_C") or {}) do
            local l = valid(p) and locOf(p)
            if l then local d = (l.X - pl.X) ^ 2 + (l.Y - pl.Y) ^ 2; if d < bbd then bbd, bb = d, p end end
        end
        if bb then
            local by, sc = "?", "?"
            pcall(function() by = string.format("%.0f", bb:K2_GetActorRotation().Yaw) end)
            pcall(function() local v = bb:GetActorScale3D(); sc = string.format("%.2f", v.X) end)
            flog("  nearest bomber %s %.0f m away: bomber yaw %s, scale %s, camera yaw %s", OK.shortName(bb) or "?", math.sqrt(bbd) / 100, by, sc, cy)
        end
    end
    -- the pieces put on one of the mod's jets, riding on it
    local function buildParts(a, at)
        local parts = readParts()
        if not parts then return nil end
        local out = {}
        -- (the parked planes' noses point 90 degrees round from their own forward - stood on
        -- one facing its nose: plane -89, view -5 - so the pieces are all turned that much
        -- the other way, positions too, and the nose leads)
        local nose = CFG.JET_NOSE_YAW or 90
        local na = math.rad(-nose)
        for _, pt0 in ipairs(parts) do
            local pt = { kind = pt0.kind, path = pt0.path, sc = pt0.sc,
                loc = { X = pt0.loc.X * math.cos(na) - pt0.loc.Y * math.sin(na), Y = pt0.loc.X * math.sin(na) + pt0.loc.Y * math.cos(na), Z = pt0.loc.Z },
                rot = { Pitch = pt0.rot.Pitch, Yaw = pt0.rot.Yaw - nose, Roll = pt0.rot.Roll } }
            local m = obj(pt.path)
            if m then
                local cls = StaticFindObject(pt.kind == "skel" and "/Script/Engine.SkeletalMeshActor" or "/Script/Engine.StaticMeshActor")
                local b = nil
                pcall(function() b = OK.getWorld():SpawnActor(cls, at, { Pitch = 0, Yaw = 0, Roll = 0 }) end)
                if valid(b) then
                    pcall(function()
                        local c = (pt.kind == "skel") and b.SkeletalMeshComponent or b.StaticMeshComponent
                        pcall(function() c:SetMobility(2) end)
                        if pt.kind == "skel" then c:SetSkeletalMesh(m, true) else c:SetStaticMesh(m) end
                        pcall(function() c:SetCollisionEnabled(0); b:SetActorEnableCollision(false) end)
                        pcall(function() c.bNeverDistanceCull = true end)
                    end)
                    pcall(function() b:K2_AttachToActor(a, FName("None"), 0, 0, 0, false) end)
                    pcall(function() b:K2_SetActorRelativeLocation(pt.loc, false, {}, true) end)
                    pcall(function() b:K2_SetActorRelativeRotation(pt.rot, false, {}, true) end)
                    pcall(function() b:SetActorRelativeScale3D(pt.sc) end)
                    out[#out + 1] = b
                end
            end
        end
        return #out > 0 and out or nil
    end
    -- a crash: every piece let go, thrown out from the blast and left lying for a while
    local function breakApart(jet)
        local pieces = {}
        for _, b in ipairs(jet.parts or {}) do pieces[#pieces + 1] = b end
        if valid(jet.body) then pieces[#pieces + 1] = jet.body end
        local c0 = jet.at
        for _, b in ipairs(pieces) do
            if valid(b) then
                pcall(function() b:K2_DetachFromActor(1, 1, 1) end)
                pcall(function()
                    local c = b.StaticMeshComponent or b.SkeletalMeshComponent
                    pcall(function() c = b:K2_GetRootComponent() end)
                    b:SetActorEnableCollision(true)
                    c:SetCollisionProfileName(FName("PhysicsActor"))
                    c:SetCollisionEnabled(3)
                    c:SetSimulatePhysics(true)
                    c:SetEnableGravity(true)
                    local l = locOf(b) or c0
                    local dx, dy = l.X - c0.X, l.Y - c0.Y
                    local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                    local sp = CFG.JET_PIECE_SPEED or 1400
                    local y = math.rad(jet.yaw)
                    c:SetPhysicsLinearVelocity({ X = dx / d * sp + math.cos(y) * jet.speed * 0.25 + (math.random() - 0.5) * 600, Y = dy / d * sp + math.sin(y) * jet.speed * 0.25 + (math.random() - 0.5) * 600, Z = 600 + math.random() * 900 }, false, FName("None"))
                    c:SetPhysicsAngularVelocityInDegrees({ X = (math.random() - 0.5) * 500, Y = (math.random() - 0.5) * 500, Z = (math.random() - 0.5) * 500 }, false, FName("None"))
                end)
                local bb = b
                OK.later(CFG.JET_WRECK_SECONDS or 25, "jetPiece" .. tostring(OK.keyOf(b)), function() if valid(bb) then pcall(function() bb:K2_DestroyActor() end) end end)
            end
        end
        jet.parts, jet.body = nil, nil
    end
    local function spawnJet(target, k, above)
        local cls = obj(CLS)
        if not cls then
            if not J.noCls then J.noCls = true; flog("Area 42 jets: the plane isn't loaded (start from the main menu once Area 42 has been visited)") end
            return nil
        end
        local tl = locOf(target.pawn)
        if not tl then return nil end
        local an = math.random() * math.pi * 2
        -- (they started 2.5 km out and 90 m up and stayed far too high: now a little under a
        -- kilometre out, around 30 m up - about 100 feet - and strafing at rooftop height)
        local far = CFG.JET_SPAWN_DIST or 100000
        local at = { X = tl.X + math.cos(an) * far, Y = tl.Y + math.sin(an) * far, Z = tl.Z + (CFG.JET_CRUISE or 3000) + k * 300 }
        if above then at = { X = tl.X + (CFG.JET_SHOW_RADIUS or 2500), Y = tl.Y, Z = tl.Z + (CFG.JET_SHOW_UP or 2500) }; an = 0 end
        local a = nil
        local okS, errS = pcall(function() a = OK.getWorld():SpawnActor(cls, at, { Pitch = 0, Yaw = math.deg(an) + 180, Roll = 0 }) end)
        if not valid(a) then
            if not J.spawnFailLogged then J.spawnFailLogged = true; flog("Area 42 jets: the plane wouldn't spawn (%s)", okS and "nothing came back" or tostring(errS)) end
            return nil
        end
        -- (the plane came with no model at all - invisible, only its engine heard: the game puts
        -- the model on the planes it places in Area 42. Taken from one of those if any are
        -- here, else the one remembered from Area 42, else any plane-like model in memory)
        pcall(function()
            local m = a.Mesh
            local has = false
            pcall(function() has = valid(m.SkeletalMesh) end)
            if has then return end
            local MEMF = "overkill_jet_model.txt"
            local sk = nil
            for _, p in ipairs(FindAllOf("BP_PlaneCharacter_C") or {}) do
                if valid(p) and OK.keyOf(p) ~= OK.keyOf(a) then
                    pcall(function() local x = p.Mesh.SkeletalMesh; if valid(x) then sk = x end end)
                    if sk then break end
                end
            end
            if sk then
                pcall(function() local fh = io.open(MEMF, "w"); if fh then fh:write((sk:GetFullName():gsub("^%S+%s+", "")), "\n"); fh:close() end end)
            else
                local path = nil
                pcall(function() local fh = io.open(MEMF, "r"); if fh then path = (fh:read("*l") or ""):gsub("%s+$", ""); fh:close() end end)
                if path and path ~= "" then sk = obj(path) end
            end
            if not sk then
                for _, x in ipairs(FindAllOf("SkeletalMesh") or {}) do
                    local nm = (OK.nameOf(x) or ""):lower()
                    if (nm:find("plane", 1, true) or nm:find("fighter", 1, true) or nm:find("aircraft", 1, true) or nm:find("airplane", 1, true) or nm:find("f86", 1, true) or nm:find("sabre", 1, true))
                        and not nm:find("jetpack", 1, true) then sk = x; break end
                end
            end
            if sk then
                m:SetSkeletalMesh(sk, true)
                pcall(function() a.Mesh:SetVisibility(true, true) end)
                if not J.modelSet then J.modelSet = true; flog("Area 42 jet: model %s put on", OK.nameOf(sk) or "?") end
            elseif not J.noModel then
                J.noModel = true
                flog("Area 42 jets: no plane model in memory - visit Area 42 once (the planes there give theirs) and they'll have one after")
            end
        end)
        -- (Area 42's own planes turned out to be plain models, not plane characters - the AVA
        -- jets and the "49" bombers on the airfield: a jet model of those is found among what's
        -- loaded (every plane-like name written to the log once, the pick remembered) and
        -- rides on the jet)
        local hasModel = false
        pcall(function() hasModel = valid(a.Mesh.SkeletalMesh) end)
        -- TWO PLANES AT ONCE: the plane carries its own jet model ("SkeletonMesh", with the
        -- landing gear and the break-into-pieces), and the plain model was put on as well, a
        -- quarter turn apart - a cross of two planes. Now one model: the plane's own, turned so
        -- its nose leads (the same quarter turn as the parked ones), gear folded. A bomber
        -- hides it and wears the big "49" bomber instead.
        local bomber = J.nextKind == "bomber"
        local skel = nil
        -- (found by the parts list the parked-plane look uses - by name and by its root's children
        -- it was missed, so the second model stayed on and nothing was turned)
        local diag, others = {}, {}
        pcall(function()
            local arr = a:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.MeshComponent"))
            for _, c in ipairs(OK.arrayToList(arr) or {}) do
                local cc = c
                if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end
                if valid(cc) then
                    local nm = OK.shortName(cc) or "?"
                    local asset, vis = nil, false
                    pcall(function() local m = cc.SkeletalMesh; if valid(m) then asset = m end end)
                    if not asset then pcall(function() local m = cc.StaticMesh; if valid(m) then asset = m end end) end
                    pcall(function() vis = cc:IsVisible() end)
                    diag[#diag + 1] = string.format("%s=%s%s", nm, asset and ((OK.nameOf(asset) or "?"):gsub("^%S+%s+", ""):match("[^%.]+$") or "?") or "none", vis and "" or " (hidden)")
                    if asset and nm ~= "CharacterMesh0" then
                        local isSk = false
                        pcall(function() isSk = valid(cc.SkeletalMesh) end)
                        if isSk and not skel then skel = cc else others[#others + 1] = cc end
                    end
                end
            end
        end)
        if not J.compsLogged then J.compsLogged = true; flog("Area 42 jet: its parts as spawned: %s", table.concat(diag, ", ")) end
        if not skel then pcall(function() local x = a.SkeletonMesh; if valid(x) then skel = x end end) end
        if not skel then
            pcall(function()
                local out = {}
                a:K2_GetRootComponent():GetChildrenComponents(true, out)
                for _, c in ipairs(out) do local cc = c; if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end; if valid(cc) and (OK.shortName(cc) or ""):find("SkeletonMesh", 1, true) then skel = cc end end
            end)
        end
        local skelHas = false
        pcall(function() skelHas = valid(skel.SkeletalMesh) end)
        if skelHas and bomber then pcall(function() skel:SetVisibility(false, true) end)
            for _, o in ipairs(others) do pcall(function() o:SetVisibility(false, true) end) end
        elseif skelHas and CFG.JET_OWN_MODEL ~= false then
            hasModel = true
            -- (any other model it carries put away: one plane, not two)
            for _, o in ipairs(others) do pcall(function() o:SetVisibility(false, true) end) end
            local rr = { Pitch = 0, Yaw = 0, Roll = 0 }
            pcall(function() local r = skel.RelativeRotation; rr = { Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll } end)
            pcall(function() skel:K2_SetRelativeRotation({ Pitch = rr.Pitch, Yaw = rr.Yaw - (CFG.JET_NOSE_YAW or 90), Roll = rr.Roll }, false, {}, true) end)
            pcall(function() skel:SetVisibility(true, true) end)
            J.skelOf = J.skelOf or {}
            J.skelOf[OK.keyOf(a)] = skel
            if not J.ownLogged then J.ownLogged = true; flog("Area 42 jet: its own model %s (turned %.0f to lead with the nose)", (OK.nameOf(skel.SkeletalMesh) or "?"):gsub("^%S+%s+", ""), -(CFG.JET_NOSE_YAW or 90)) end
        end
        local body = nil
        -- (jets: their own model is looked for in the first moments of flight - right after
        -- spawning its parts aren't listed yet, which is why it was never found)
        local parts = nil
        if not bomber then hasModel = true end
        if parts then
            hasModel = true
            pcall(function() a.Mesh:SetVisibility(false, true) end)
            if not J.partsLogged then J.partsLogged = true; flog("Area 42 jet: built from a parked jet's %d piece(s)", #parts) end
        end
        if not hasModel then
            pcall(function()
                -- (last time "ava" matched Military_Caravan: the jet flew as a caravan. The game's
                -- own jet model is asked for by name first; the remembered pick is a new file)
                local MEMS = "overkill_jet_static2.txt"
                local sm = nil
                sm = obj(bomber and (CFG.BOMBER_MODEL or "/Game/Meshes/Vehicles/Big_Airplane.Big_Airplane") or CFG.JET_STATIC_MODEL or "/Game/Meshes/Vehicles/Military_Jet.Military_Jet")
                if bomber and not sm then
                    if not J.noBomberLogged then J.noBomberLogged = true; flog("Area 42 bomber: its model isn't loaded - no bomber this time") end
                    return
                end
                if not sm then
                    local path = nil
                    pcall(function() local fh = io.open(MEMS, "r"); if fh then path = (fh:read("*l") or ""):gsub("%s+$", ""); fh:close() end end)
                    if path and path ~= "" then sm = obj(path) end
                end
                if not sm and not J.staticScanned then
                    J.staticScanned = true
                    local cands, names = {}, {}
                    local WANT = { "military_jet", "fighter", "f84", "thunderjet", "meteor", "jet", "aircraft", "airplane", "b29", "bomber" }
                    for _, x in ipairs(FindAllOf("StaticMesh") or {}) do
                        local nm = (OK.nameOf(x) or "")
                        local lo = nm:lower()
                        if not (lo:find("jetpack", 1, true) or lo:find("jepack", 1, true) or lo:find("plane_1m", 1, true) or lo:find("water", 1, true) or lo:find("sm_plane_", 1, true) or lo:find("plane_12x2", 1, true) or lo:find("oob_", 1, true) or lo:find("planet", 1, true) or lo:find("caravan", 1, true) or lo:find("basicshapes", 1, true)) then
                            for rank, w in ipairs(WANT) do
                                if lo:find(w, 1, true) then cands[#cands + 1] = { x = x, rank = rank }; names[#names + 1] = nm; break end
                            end
                        end
                    end
                    flog("Area 42 jets: plane-like models in memory: %s", #names > 0 and table.concat(names, ", "):sub(1, 1500) or "none")
                    table.sort(cands, function(p, q) return p.rank < q.rank end)
                    if cands[1] then
                        sm = cands[1].x
                        pcall(function() local fh = io.open(MEMS, "w"); if fh then fh:write((sm:GetFullName():gsub("^%S+%s+", "")), "\n"); fh:close() end end)
                    end
                end
                if not sm then return end
                body = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), at, { Pitch = 0, Yaw = 0, Roll = 0 })
                if not valid(body) then body = nil; return end
                local c = body.StaticMeshComponent
                pcall(function() c:SetMobility(2) end)
                c:SetStaticMesh(sm)
                pcall(function() c:SetCollisionEnabled(0); body:SetActorEnableCollision(false) end)
                pcall(function() c.bNeverDistanceCull = true end)
                pcall(function() c.LDMaxDrawDistance = 0; c.CachedMaxDrawDistance = 0 end)
                -- (THE INVISIBLE BOMBER: attached "keeping relative", the spot it was made at was
                -- kept as its offset - it flew 974 m from its plane, out of sight. Snapped on now)
                pcall(function() body:K2_AttachToActor(a, FName("None"), 2, 2, 1, false) end)
                pcall(function() body:K2_SetActorRelativeLocation({ X = 0, Y = 0, Z = 0 }, false, {}, true) end)
                -- (it flew sideways: the model's nose isn't along its own forward. The parked
                -- planes hold it turned the right way - that turn is used when written down)
                local myaw = CFG.JET_MODEL_YAW
                if myaw == nil then
                    for _, pt in ipairs(readParts() or {}) do if pt.path:find("Military_Jet", 1, true) then myaw = pt.rot.Yaw - (CFG.JET_NOSE_YAW or 90) end end
                end
                if myaw == nil then myaw = 0 end
                -- (the bomber: its wings are its longest side, so its nose is a quarter turn from
                -- that; which way round is CFG.BOMBER_NOSE_YAW, logged with snapshots)
                if bomber then
                    -- (measured: stood on a parked bomber facing its nose the view was 56 against its
                    -- -32, facing the tail -125 - its nose is a quarter turn round, like the jets)
                    myaw = CFG.BOMBER_NOSE_YAW or -90
                    if myaw == nil then
                        myaw = 0
                        pcall(function()
                            local b = sm:GetBounds()
                            local e = b.BoxExtent
                            if e.X > e.Y then myaw = -90 end
                            if not J.bomberLogged then J.bomberLogged = true; flog("Area 42 bomber: model %.0f x %.0f m, turned %d", e.X * 2 / 100, e.Y * 2 / 100, myaw) end
                        end)
                    end
                end
                pcall(function() body:K2_SetActorRelativeRotation({ Pitch = CFG.JET_MODEL_PITCH or 0, Yaw = myaw, Roll = 0 }, false, {}, true) end)
                local ms = CFG.JET_MODEL_SCALE or 1.0
                if ms ~= 1 then pcall(function() body:SetActorRelativeScale3D({ X = ms, Y = ms, Z = ms }) end) end
                pcall(function() a.Mesh:SetVisibility(false, true) end)
                hasModel = true
                if not J.staticLogged then J.staticLogged = true; flog("Area 42 jet: model %s put on (CFG.JET_STATIC_MODEL to pick another)", OK.nameOf(sm) or "?") end
            end)
        end
        if not hasModel and CFG.JET_WITHOUT_MODEL ~= true then pcall(function() a:K2_DestroyActor() end); return nil end
        pcall(function() a:DetachFromControllerPendingDestroy() end)
        pcall(function() a.CharacterMovement:DisableMovement() end)
        pcall(function() a.CharacterMovement.GravityScale = 0 end)
        -- (build 351, Keaton: "plane movement looks low frame rate". The plane is one of the
        -- game's characters: far off, the engine updates such a body less often, and smooths
        -- it as if it came over a network. Both off: it's drawn where it is, every frame)
        pcall(function() a.CharacterMovement.NetworkSmoothingMode = 0 end)
        pcall(function() a.Mesh.bEnableUpdateRateOptimizations = false end)
        pcall(function() a.Mesh.VisibilityBasedAnimTickOption = 0 end)
        pcall(function() a:SetActorTickEnabled(true) end)
        local sc = CFG.JET_SCALE or 1.0
        if sc ~= 1 then pcall(function() a:SetActorScale3D({ X = sc, Y = sc, Z = sc }) end) end
        local hid = foldGear(a, (skelHas and not bomber) and skel or nil)
        if not J.meshLogged then J.meshLogged = true; pcall(function() flog("Area 42 jet's model: %s", a.Mesh.SkeletalMesh:GetFullName()) end) end
        -- its engine: a jet roar riding on it
        local snd = nil
        pcall(function()
            local w = obj(ENGINE)
            -- (it played flat at full volume wherever the jet was: now it fades with distance,
            -- by the game's explosion falloff, and is quieter)
            local att = obj(CFG.JET_SOUND_FALLOFF or "/Game/Audio/Attenuation/SAttenuation_Explosion.SAttenuation_Explosion")
            if w then snd = StaticFindObject("/Script/Engine.Default__GameplayStatics"):SpawnSoundAttached(w, a:K2_GetRootComponent(), FName("None"), { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, 0, false, CFG.JET_VOLUME or 1.0, bomber and (CFG.BOMBER_ENGINE_PITCH or 0.45) or 0.8, 0, (CFG.JET_SOUND_FALLOFF and att) or nil, nil, false) end
        end)
        flog("Area 42 %s engine sound %s", bomber and "bomber" or "jet", valid(snd) and "on" or "missing")
        local jet = { a = a, body = body, parts = parts, bomber = bomber, at = at, yaw = math.deg(an) + 180, pitch = 0, roll = 0, spin = 0, speed = bomber and (CFG.BOMBER_SPEED or 2800) or (CFG.JET_SPEED or 4200), mode = "inbound", target = target,
            fireAt = 0, t0 = clk(), modeAt = clk(), snd = snd, k = k, gearHidden = hid }
        flog("Area 42 %s %d took off (%.0f m out)%s", bomber and "bomber" or "jet", k, far / 100, (bomber or hid > 0) and "" or " - no landing gear bones found to fold")
        return jet
    end
    local function remove(jet)
        if valid(jet.body) then pcall(function() jet.body:K2_DestroyActor() end) end
        for _, b in ipairs(jet.parts or {}) do if state.modelRelease then state.modelRelease(b) elseif valid(b) then pcall(function() b:K2_DestroyActor() end) end end
        if valid(jet.snd) then pcall(function() jet.snd:Stop() end) end
        if valid(jet.a) then pcall(function() jet.a:K2_DestroyActor() end) end
    end
    -- (build 337: all of them gone when every player is down; the next a while after)
    if state.onPlayersDown then state.onPlayersDown("jets", function()
        for _, jet in ipairs(J.jets) do pcall(remove, jet) end
        J.jets = {}
        J.nextSpawn = (state.enemyNow and state.enemyNow() or os.clock()) + (CFG.JET_ALERT_COOLDOWN or 40)
    end) end
    -- (build 340: one plane on its own, from the Spawn page's modded enemies - it stays to
    -- fight whatever the wanted level is, until it's shot down or two minutes are up)
    function state.spawnPlaneNow(kind)
        local ps = players()
        if #ps == 0 then return false end
        J.nextKind = kind == "bomber" and "bomber" or "jet"
        local jet = spawnJet(ps[1], #J.jets + 1)
        if not jet then return false end
        jet.keep = true
        J.jets[#J.jets + 1] = jet
        flog("Area 42 %s spawned from the Spawn page", jet.bomber and "bomber" or "jet")
        return true
    end
    local function steer(jet, want, dt, turnRate)
        local diff = ((want - jet.yaw + 540) % 360) - 180
        local step = math.max(-turnRate * dt, math.min(turnRate * dt, diff))
        jet.yaw = jet.yaw + step
        -- (banks into the turn)
        -- (leaned the wrong way in turns: a right turn rolls the right wing down)
        local wantRoll = math.max(-70, math.min(70, diff * 1.2 * (CFG.JET_ROLL_SIGN or 1)))
        jet.roll = jet.roll + (wantRoll - jet.roll) * math.min(1, dt * 3)
    end
    -- (build 338: the target's height followed slowly - up at CFG.PLANE_FOLLOW_UP, 120 cm/s - so
    -- a player jetpacking up to a plane reaches it instead of it climbing away: Keaton, "too
    -- quick to react to crypto jetpacking up to them")
    local function slowZ(jet, dt, z)
        if not z then return jet.tzS end
        jet.tzS = jet.tzS or z
        if z > jet.tzS then jet.tzS = math.min(z, jet.tzS + (CFG.PLANE_FOLLOW_UP or 120) * dt)
        else jet.tzS = math.max(z, jet.tzS - (CFG.PLANE_FOLLOW_DOWN or 800) * dt) end
        return jet.tzS
    end
    local function fly(jet, dt, gz, wantAlt)
        -- (bombers bobbed straight up and down in the distance: a big plane climbs and dives
        -- slowly and stays nearly level)
        if jet.bomber then
            local tz0 = jet.target and valid(jet.target.pawn) and locOf(jet.target.pawn)
            local base = slowZ(jet, dt, tz0 and tz0.Z) or gz
            local dz = (base + wantAlt) - jet.at.Z
            local climb = math.max(-(CFG.BOMBER_CLIMB or 500), math.min(CFG.BOMBER_CLIMB or 500, dz * 0.5))
            jet.pitch = jet.pitch + (math.deg(math.atan(climb, jet.speed)) - jet.pitch) * math.min(1, dt)
            local y = math.rad(jet.yaw)
            jet.at = { X = jet.at.X + math.cos(y) * jet.speed * dt, Y = jet.at.Y + math.sin(y) * jet.speed * dt, Z = jet.at.Z + climb * dt }
            pcall(function() jet.a:K2_SetActorLocationAndRotation(jet.at, { Pitch = jet.pitch, Yaw = jet.yaw + (CFG.JET_YAW_OFFSET or 0), Roll = jet.roll * 0.4 }, false, {}, true) end)
            return
        end
        -- (from the ground under the jet, but never far below the target: over a cliff edge
        -- or a missed ground trace it dived to the valley floor or flew miles up)
        local tz = jet.target and valid(jet.target.pawn) and locOf(jet.target.pawn)
        local tzs = slowZ(jet, dt, tz and tz.Z)
        if tzs then gz = math.max(gz, tzs - 400) end
        local wantZ = gz + wantAlt
        local dz = wantZ - jet.at.Z
        local cl = CFG.JET_CLIMB or 900
        local climb = math.max(-2500, math.min(cl, dz * 1.2))
        jet.pitch = jet.pitch + (math.deg(math.atan(climb, jet.speed)) - jet.pitch) * math.min(1, dt * 2.5)
        local y = math.rad(jet.yaw)
        jet.at = { X = jet.at.X + math.cos(y) * jet.speed * dt, Y = jet.at.Y + math.sin(y) * jet.speed * dt, Z = jet.at.Z + climb * dt }
        pcall(function()
            jet.a:K2_SetActorLocationAndRotation(jet.at, { Pitch = jet.pitch, Yaw = jet.yaw + (CFG.JET_YAW_OFFSET or 0), Roll = jet.roll + (jet.spin or 0) }, false, {}, true)
        end)
    end
    -- the jet's own model (with the landing gear, and the one that breaks apart): found once
    -- its parts are listed, turned so the nose leads, gear folded, anything else hidden. If it
    -- isn't found in the first seconds, the parked jet's pieces go on instead.
    local function ownModel(jet, now)
        local a = jet.a
        if J.skelOf and J.skelOf[OK.keyOf(a)] then jet.modelDone = true; return end
        local skel, others, names = nil, {}, {}
        local function consider(cc)
            if not valid(cc) then return end
            -- (only the plane's own parts: the bomber model riding on it was listed too and
            -- hidden along with the jet - the bomber was heard but never seen)
            local own = nil
            pcall(function() own = cc:GetOwner() end)
            if valid(own) and OK.keyOf(own) ~= OK.keyOf(a) then return end
            local nm = OK.shortName(cc) or "?"
            if nm == "CharacterMesh0" then return end
            local sk, st = nil, nil
            pcall(function() local m = cc.SkeletalMesh; if valid(m) then sk = m end end)
            if not sk then pcall(function() local m = cc.StaticMesh; if valid(m) then st = m end end) end
            if sk or st then names[#names + 1] = nm .. "=" .. (((OK.nameOf(sk or st) or "?"):match("[^%.]+$")) or "?") end
            if sk and not skel then skel = cc elseif sk or st then others[#others + 1] = cc end
        end
        -- (the plane's own jet model turned out to be a plain one - "Area42_planes", the jet
        -- model - not a skeleton: that is the one that showed crossed with the one the mod added,
        -- flying wing-first. It is the model now, turned nose-first; a bomber hides it)
        pcall(function()
            local arr = a:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.MeshComponent"))
            for _, c in ipairs(OK.arrayToList(arr) or {}) do local cc = c; if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end; consider(cc) end
        end)
        if not skel then
            pcall(function()
                local out = {}
                a:K2_GetRootComponent():GetChildrenComponents(true, out)
                for _, c in ipairs(out) do local cc = c; if type(c) == "userdata" and not valid(c) then pcall(function() cc = c:get() end) end; consider(cc) end
            end)
        end
        if not skel then pcall(function() consider(a.SkeletonMesh) end) end
        if jet.bomber then
            if #others > 0 or skel then
                jet.modelDone = true
                for _, o in ipairs(others) do pcall(function() o:SetVisibility(false, true) end) end
                if skel then pcall(function() skel:SetVisibility(false, true) end) end
                if not J.bomberHideLogged then J.bomberHideLogged = true; flog("Area 42 bomber: the jet model it carries hidden (%s)", table.concat(names, ", ")) end
            elseif now - jet.t0 > (CFG.JET_MODEL_WAIT or 2.5) then jet.modelDone = true end
            return
        end
        if not skel and #others > 0 and CFG.JET_OWN_STATIC ~= false then
            skel = table.remove(others, 1)
        end
        if skel then
            jet.modelDone = true
            for _, o in ipairs(others) do pcall(function() o:SetVisibility(false, true) end) end
            local rr = { Pitch = 0, Yaw = 0, Roll = 0 }
            pcall(function() local r = skel.RelativeRotation; rr = { Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll } end)
            pcall(function() skel:K2_SetRelativeRotation({ Pitch = rr.Pitch, Yaw = rr.Yaw - (CFG.JET_NOSE_YAW or 90), Roll = rr.Roll }, false, {}, true) end)
            pcall(function() skel:SetVisibility(true, true) end)
            J.skelOf = J.skelOf or {}
            J.skelOf[OK.keyOf(a)] = skel
            jet.gearHidden = 0
            pcall(function() if valid(skel.SkeletalMesh) then jet.gearHidden = foldGear(a, skel) end end)
            if not J.jetSizeSaid then J.jetSizeSaid = true; pcall(function()
                local bb = (skel.SkeletalMesh or skel.StaticMesh):GetBounds()
                flog("Area 42 jet's model %s: %.0f x %.0f x %.0f cm (game units), its middle %.0f, %.0f, %.0f off its pivot", OK.shortName(skel.SkeletalMesh or skel.StaticMesh) or "?",
                    bb.BoxExtent.X * 2, bb.BoxExtent.Y * 2, bb.BoxExtent.Z * 2, bb.Origin.X, bb.Origin.Y, bb.Origin.Z)
            end) end
            if not J.ownLogged then J.ownLogged = true; flog("Area 42 jet: its own model found after %.2f s (%s); turned %d, %d gear bone(s) folded", now - jet.t0, table.concat(names, ", "), -(CFG.JET_NOSE_YAW or 90), jet.gearHidden or 0) end
        elseif now - jet.t0 > (CFG.JET_MODEL_WAIT or 2.5) then
            jet.modelDone = true
            jet.parts = buildParts(a, jet.at)
            if not J.ownMissLogged then J.ownMissLogged = true; flog("Area 42 jet: its own model never showed up (parts seen: %s) - the parked jet's pieces put on", #names > 0 and table.concat(names, ", ") or "none") end
        end
    end

    -- PUPPET A JET: the Puppet power aimed at a jet or bomber in the sky takes it over. Left stick
    -- steers (up climbs), A is the throttle, RT its guns, RB a missile, B lets go (it goes back
    -- to fighting you); Puppet again lets go too. Crypto stays where he stood, safe. Fly it
    -- into the ground and it's gone.
    J.pup = {}
    local function pupStop(i, why)
        local pu = J.pup[i]
        if not pu then return end
        J.pup[i] = nil
        if valid(pu.pc) and valid(pu.pawn) then
            pcall(function() pu.pc:SetViewTargetWithBlend(pu.pawn, 0.4, 0, 0, false) end)
            pcall(function() pu.pawn:EnableInput(pu.pc) end)
        end
        if valid(pu.cam) then pcall(function() pu.cam:K2_DestroyActor() end) end
        pcall(pupThrust, pu, false)
        if pu.hud and valid(pu.hud.w) then pcall(function() pu.hud.w:RemoveFromParent() end) end
        if pu.jet and pu.jet.mode == "puppet" then pu.jet.mode, pu.jet.modeAt, pu.jet.spin = "outbound", clk(), 0; pu.jet.outFrom = { X = pu.jet.at.X, Y = pu.jet.at.Y } end
        if pu.jet then pu.jet.pup = nil end
        flog("P%d let go of the %s (%s)", i, pu.jet and pu.jet.bomber and "bomber" or "jet", why or "?")
    end
    state.jetPuppetBusy = function(i) return J.pup[i] ~= nil end
    -- the flown jet's card (bottom left, the puppet card's style) and its afterburner
    local function pupHudOpen(i, pu)
        local ui = state.wheelUI
        if not ui or CFG.JET_PUPPET_HUD == false then return end
        local ok, err = pcall(function()
            local w, tree = ui.newHost(pu.pc)
            if not w then flog("P%d jet HUD: no widget to build it in", i); return end
            local U, nm, COL = ui.U, ui.nm, ui.COL
            local card = ui.border(tree, { R = 0.0, G = 0.06, B = 0.09, A = 0.72 }, 10)
            local v = U("VerticalBox", tree, nm("JetV"))
            local function line(str, size, col)
                local t = ui.textBlock(tree, str, size, col)
                pcall(function() t:SetJustification(0) end)
                local sl = v:AddChildToVerticalBox(t)
                pcall(function() sl:SetHorizontalAlignment(0); sl:SetPadding({ Left = 0, Top = 1, Right = 0, Bottom = 1 }) end)
                return t
            end
            local top = U("HorizontalBox", tree, nm("JetTop"))
            local chip = ui.border(tree, COL.cyan, 0)
            pcall(function() chip:SetPadding({ Left = 6, Top = 0, Right = 6, Bottom = 0 }) end)
            pcall(function() chip:SetContent(ui.textBlock(tree, "PILOT", 12, { R = 0.0, G = 0.1, B = 0.12, A = 1 })) end)
            local name = ui.textBlock(tree, pu.jet.bomber and "Air Army bomber" or "Air Army jet", 16, COL.yellow)
            pcall(function() local sl = top:AddChildToHorizontalBox(chip); sl:SetVerticalAlignment(2); sl:SetPadding({ Left = 0, Top = 0, Right = 8, Bottom = 0 }) end)
            pcall(function() local sl = top:AddChildToHorizontalBox(name); sl:SetVerticalAlignment(2) end)
            pcall(function() local sl = v:AddChildToVerticalBox(top); sl:SetHorizontalAlignment(0) end)
            local stat = line("", 14, COL.white)
            local ctl = line("", 13, COL.cyanDim or COL.grey)
            pcall(function() card:SetContent(v) end)
            pcall(function() tree.RootWidget = card end)
            pcall(function() w:SetVisibility(4) end)
            if not pcall(function() w:AddToPlayerScreen(6) end) then return end
            pcall(function() w:SetAlignmentInViewport({ X = 0.5, Y = 1 }) end)   -- (build 394: bottom middle)
            pu.hud = { w = w, stat = stat, ctl = ctl, shown = {}, nextAt = 0, placeAt = 0 }
            flog("P%d jet HUD up (in viewport %s)", i, tostring(w:IsInViewport()))
        end)
        if not ok then flog("P%d jet HUD failed: %s", i, tostring(err)) end
    end
    local function pupHudUpdate(i, pu, now)
        local h = pu.hud
        if not h or now < h.nextAt or not valid(h.w) then return end
        h.nextAt = now + 0.2
        local ui = state.wheelUI
        pcall(function() local v = h.w:GetVisibility(); if v == 1 or v == 2 then h.w:SetVisibility(4) end end)
        pcall(function() if h.w:GetRenderOpacity() < 1 then h.w:SetRenderOpacity(1.0) end end)
        if now >= h.placeAt then
            h.placeAt = now + 2
            pcall(function()
                local wbl = StaticFindObject("/Script/UMG.Default__WidgetLayoutLibrary")
                local size = wbl:GetViewportSize(OK.getWorld())
                local sc = wbl:GetViewportScale(OK.getWorld())
                sc = (type(sc) == "number" and sc > 0) and sc or 1
                local aw, ah = ui.areaOf(i, size)
                h.w:SetPositionInViewport({ X = aw * (CFG.PUPPET_HUD_X or 0.5), Y = ah - (CFG.PUPPET_HUD_BOTTOM or 30) * sc }, true)
            end)
        end
        local hp = 1
        pcall(function() hp = OK.healthRatio(pu.jet.a) or 1 end)
        local mis = pu.jet.bomber and "" or (now >= pu.missileAt and "     missile ready" or string.format("     missile %.1f s", pu.missileAt - now))
        local st = string.format("Health %d%%     %d km/h%s", math.floor(math.max(0, math.min(1, hp)) * 100 + 0.5), math.floor(pu.speed * 0.036 + 0.5), mis)
        if pu.far then st = st .. string.format("\nToo far from Crypto (%d m) - turning back", math.floor(pu.far / 100)) end
        if h.shown.stat ~= st then h.shown.stat = st; ui.setText(h.stat, st) end
        local c = pu.jet.bomber and "Left stick  steer (up: climb)\nA  throttle     RT  drop bombs\nB  let go" or "Left stick  steer (up: climb)\nA  throttle     RT  guns     RB  missile\nB  let go"
        if h.shown.ctl ~= c then h.shown.ctl = c; ui.setText(h.ctl, c) end
    end
    local THRUST = "/Game/VFX/PFX/Gameplay/Jetpack/PFX_Jetpack_thruster_loop_01.PFX_Jetpack_thruster_loop_01"
    if state.bankAdd then pcall(state.bankAdd, THRUST) end
    local function pupThrust(pu, on)
        if on and not pu.thrust and wx().playFx and CFG.JET_PUPPET_FLAME ~= false then
            local okF, c = pcall(wx().playFx, THRUST, pu.jet.at, CFG.JET_FLAME_SIZE or 3.0, pu.jet.a:K2_GetRootComponent())
            if okF and valid(c) then
                pu.thrust = c
                pcall(function() c:K2_SetRelativeLocationAndRotation({ X = -(pu.jet.bomber and (CFG.BOMBER_TAIL or 1400) or (CFG.JET_TAIL or 650)), Y = 0, Z = CFG.JET_TAIL_UP or 20 }, { Pitch = CFG.JET_FLAME_PITCH or -90, Yaw = 0, Roll = 0 }, false, {}, true) end)
            end
        elseif not on and valid(pu.thrust) then
            local c = pu.thrust
            pu.thrust = nil
            pcall(function() c:DeactivateSystem() end)
            OK.later(1.0, "jetFlameOff" .. tostring(OK.keyOf(c)), function() pcall(function() c:K2_DestroyComponent(c) end) end)
        end
    end
    state.jetPuppet = function(i, p, pc, pawn)
        if J.pup[i] then pupStop(i, "Puppet again"); return true end
        if CFG.JET_PUPPET == false or #J.jets == 0 then return false end
        local cl, cr = nil, nil
        pcall(function() cl = pc.PlayerCameraManager:GetCameraLocation(); cr = pc.PlayerCameraManager:GetCameraRotation() end)
        if not (cl and cr) then return false end
        local y, pt = math.rad(cr.Yaw), math.rad(cr.Pitch)
        local fx, fy, fz = math.cos(y) * math.cos(pt), math.sin(y) * math.cos(pt), math.sin(pt)
        local best, bc = nil, math.cos(math.rad(CFG.JET_PUPPET_CONE or 14))
        for _, jet in ipairs(J.jets) do
            if valid(jet.a) and not jet.pup and jet.mode ~= "down" and jet.mode ~= "leave" then
                local dx, dy, dz = jet.at.X - cl.X, jet.at.Y - cl.Y, jet.at.Z - cl.Z
                local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                local c = (dx * fx + dy * fy + dz * fz) / math.max(1, d)
                if d < (CFG.JET_PUPPET_RANGE or 30000) and c > bc then bc, best = c, jet end
            end
        end
        if not best then return false end
        if state.wheelSpend and not state.wheelSpend(p, CFG.JET_PUPPET_COST or 2) then flog("P%d: not enough concentration to take the jet", i); return true end
        local cam = nil
        pcall(function() cam = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.CameraActor"), best.at, { Pitch = 0, Yaw = best.yaw, Roll = 0 }) end)
        if not valid(cam) then return false end
        pcall(function() cam.CameraComponent.bConstrainAspectRatio = false end)
        pcall(function() pc:SetViewTargetWithBlend(cam, 0.5, 0, 0, false) end)
        pcall(function() pawn:DisableInput(pc) end)
        local hp = nil
        pcall(function() hp = OK.healthRatio(pawn) end)
        best.mode, best.modeAt, best.pup, best.spin = "puppet", clk(), i, 0
        J.pup[i] = { jet = best, pc = pc, pawn = pawn, cam = cam, hp = hp, was = {}, fireAt = 0, missileAt = 0, speed = best.speed, at0 = clk() }
        pcall(pupHudOpen, i, J.pup[i])
        pcall(pupThrust, J.pup[i], true)
        if state.playFx then pcall(state.playFx, "/Game/VFX/PFX/Gameplay/MentalAbilities/BrainExtract/PFX_BrainExtract_ripple_chargeUp.PFX_BrainExtract_ripple_chargeUp", best.at, 1.5) end

        flog("P%d took over the %s %d", i, best.bomber and "bomber" or "jet", best.k)
        return true
    end
    -- a bomb: one of the soldiers' grenades let go from the bomber's belly
    local GRENADE = "/Game/Blueprints/Projectiles/BP_Grenade.BP_Grenade_C"
    if state.bankAdd then pcall(state.bankAdd, GRENADE) end
    local function dropBomb(jet, owner)
        -- (build 343: every fourth bomb, the General's air strike - a boss AOE)
        jet.bombN = (jet.bombN or 0) + 1
        -- (build 349, Keaton: "the missiles that come from the stationary gun turrets in the
        -- vanilla game are good projectiles to add to bombers": the SAM sites' seeking missile,
        -- two from its tail at the player it's after, every sixth bomb, with the game's warning)
        if jet.bombN % 6 == 3 and state.bossShot and CFG.BOMBER_SAMS ~= false then
            local tp = jet.target and jet.target.pawn
            local tl = valid(tp) and locOf(tp)
            if tl then
                local y = math.rad(jet.yaw)
                for s = -1, 1, 2 do
                    local from = { X = jet.at.X - math.cos(y) * 600 - math.sin(y) * s * 200, Y = jet.at.Y - math.sin(y) * 600 + math.cos(y) * s * 200, Z = jet.at.Z - 100 }
                    pcall(state.bossShot, "sam", from, { X = tl.X, Y = tl.Y, Z = tl.Z + 60 }, CFG.BOMBER_SAM_SPEED or 3500, { ignore = jet.a, homingTarget = tp })
                end
            end
        end
        if jet.bombN % 4 == 0 and state.bossShot then
            local y = math.rad(jet.yaw)
            local from = { X = jet.at.X, Y = jet.at.Y, Z = jet.at.Z - 350 }
            if state.bossShot("airforce", from, { X = from.X + math.cos(y) * 600, Y = from.Y + math.sin(y) * 600, Z = from.Z - 3000 }, CFG.BOMB_SPEED or 1500, { ignore = jet.a }) then return end
        end
        local cls = obj(GRENADE)
        if not (cls and state.fireProjectile) then
            if wx().gameExplosion then local bz = ground(jet.at.X, jet.at.Y, jet.at.Z, { jet.a }) or (jet.at.Z - 4000); local bt = { X = jet.at.X, Y = jet.at.Y, Z = bz + 50 }; OK.later(1.0, "bomb" .. tostring(os.clock()), function() pcall(wx().gameExplosion, bt, owner, true) end) end
            return
        end
        local y = math.rad(jet.yaw)
        local from = { X = jet.at.X, Y = jet.at.Y, Z = jet.at.Z - 350 }
        local to = { X = from.X + math.cos(y) * 600, Y = from.Y + math.sin(y) * 600, Z = from.Z - 3000 }
        local okB, pr = pcall(state.fireProjectile, cls, from, to, owner, CFG.BOMB_SPEED or 1500, 0)
        if okB and pr then pcall(function() pr:K2_GetRootComponent():IgnoreActorWhenMoving(jet.a, true) end) end
    end
    -- one frame of flying the jet you've taken
    local function pupStep(jet, dt, now, gz, crash)
        local pu = J.pup[jet.pup]
        if not pu or not valid(pu.pc) then jet.mode = "outbound"; jet.outFrom = { X = jet.at.X, Y = jet.at.Y }; return end
        local pc = pu.pc
        local function ax(n) local ok, v = pcall(function() return pc:GetInputAnalogKeyState({ KeyName = FName(n) }) end); v = (ok and type(v) == "number") and v or 0; return math.abs(v) < 0.15 and 0 or v end
        local function edge(key) local d = OK.kbDown(pc, key); local e = d and not pu.was[key]; pu.was[key] = d; return e end
        if edge("Gamepad_FaceButton_Right") then pupStop(jet.pup, "B"); return end
        local lx, ly = ax("Gamepad_LeftX"), ax("Gamepad_LeftY")
        -- THE LEASH: flown far from Crypto, the game unloaded the ground around him and he was
        -- lost (no body, no pause - the game had to be closed). Past a distance it turns itself
        -- back towards him; much further and you're let go.
        local cl = valid(pu.pawn) and locOf(pu.pawn)
        pu.far = nil
        if cl then
            local fdx, fdy = jet.at.X - cl.X, jet.at.Y - cl.Y
            local fd = math.sqrt(fdx * fdx + fdy * fdy)
            if fd > (CFG.JET_PUPPET_LEASH_HARD or 90000) then pupStop(jet.pup, "too far from Crypto"); return end
            if fd > (CFG.JET_PUPPET_LEASH or 55000) then
                pu.far = fd
                local back = math.deg(math.atan(-fdy, -fdx))
                local diff = ((back - jet.yaw + 540) % 360) - 180
                lx = math.max(-1, math.min(1, diff / 30))
            end
        elseif not valid(pu.pawn) then pupStop(jet.pup, "Crypto is gone"); return end
        -- throttle: A held speeds up, let go it eases back to cruising
        local top = jet.bomber and (CFG.BOMBER_SPEED or 2800) * 1.6 or (CFG.JET_PUPPET_TOP or 7500)
        local cruise = jet.bomber and (CFG.BOMBER_SPEED or 2800) or (CFG.JET_SPEED or 4200)
        local wantSp = OK.kbDown(pc, "Gamepad_FaceButton_Bottom") and top or cruise
        pu.speed = pu.speed + (wantSp - pu.speed) * math.min(1, dt * 1.5)
        jet.speed = pu.speed
        local turn = jet.bomber and 45 or (CFG.JET_PUPPET_TURN or 80)
        jet.yaw = jet.yaw + lx * turn * dt
        local wantPitch = ly * (CFG.JET_PUPPET_PITCH or 45) * (CFG.JET_PUPPET_INVERT and -1 or 1)
        jet.pitch = jet.pitch + (wantPitch - jet.pitch) * math.min(1, dt * 3)
        jet.roll = jet.roll + ((lx * 60 * (CFG.JET_ROLL_SIGN or 1)) - jet.roll) * math.min(1, dt * 4)
        local y, p = math.rad(jet.yaw), math.rad(jet.pitch)
        local fx, fy, fz = math.cos(y) * math.cos(p), math.sin(y) * math.cos(p), math.sin(p)
        jet.at = { X = jet.at.X + fx * jet.speed * dt, Y = jet.at.Y + fy * jet.speed * dt, Z = jet.at.Z + fz * jet.speed * dt }
        pcall(function() jet.a:K2_SetActorLocationAndRotation(jet.at, { Pitch = jet.pitch, Yaw = jet.yaw + (CFG.JET_YAW_OFFSET or 0), Roll = jet.roll }, false, {}, true) end)
        -- chase camera: behind and a little above, looking past the nose
        local back, up = jet.bomber and 4200 or 1800, jet.bomber and 1100 or 450
        local ca = { X = jet.at.X - fx * back, Y = jet.at.Y - fy * back, Z = jet.at.Z - fz * back + up }
        local la = { X = jet.at.X + fx * 3000, Y = jet.at.Y + fy * 3000, Z = jet.at.Z + fz * 3000 }
        local ddx, ddy, ddz = la.X - ca.X, la.Y - ca.Y, la.Z - ca.Z
        pcall(function() pu.cam:K2_SetActorLocationAndRotation(ca, { Pitch = math.deg(math.atan(ddz, math.sqrt(ddx * ddx + ddy * ddy))), Yaw = math.deg(math.atan(ddy, ddx)), Roll = jet.roll * 0.3 }, false, {}, true) end)
        pupHudUpdate(jet.pup, pu, now)
        -- (the afterburner flares with the throttle)
        if valid(pu.thrust) then pcall(function() local f = (CFG.JET_FLAME_SIZE or 3.0) * (0.7 + 0.6 * math.max(0, (pu.speed - cruise) / math.max(1, top - cruise))); pu.thrust:SetWorldScale3D({ X = f, Y = f, Z = f }) end) end
        -- Crypto, standing where he was, can't be hurt meanwhile
        if pu.hp then pcall(function() OK.setRatio(OK.stat(pu.pawn, "m_pHealthStat"), pu.hp) end) end
        -- guns (RT) and a missile (RB) straight ahead (the bomber: RT drops bombs)
        local nose = { X = jet.at.X + fx * 900, Y = jet.at.Y + fy * 900, Z = jet.at.Z + fz * 900 - 60 }
        if OK.kbDown(pc, "Gamepad_RightTrigger") and now >= pu.fireAt then
            if jet.bomber then
                pu.fireAt = now + 0.3
                pcall(dropBomb, jet, pu.pawn)
            elseif state.fireProjectile then
                pu.fireAt = now + (CFG.JET_FIRE_EVERY or 0.07)
                local cls = obj(GUN)
                if cls then
                    local okF, pr = pcall(state.fireProjectile, cls, nose, { X = nose.X + fx * 20000 + (math.random() - 0.5) * 150, Y = nose.Y + fy * 20000 + (math.random() - 0.5) * 150, Z = nose.Z + fz * 20000 }, pu.pawn, CFG.JET_BULLET_SPEED or 40000, 0)
                    if okF and pr then pcall(function() pr:K2_GetRootComponent():IgnoreActorWhenMoving(jet.a, true) end) end
                end
            end
        end
        if edge("Gamepad_RightShoulder") and now >= pu.missileAt and state.fireProjectile and not jet.bomber then
            pu.missileAt = now + (CFG.JET_PUPPET_MISSILE_EVERY or 2)
            local cls = obj(MISSILE)
            if cls then
                local from = { X = jet.at.X + fx * 2000, Y = jet.at.Y + fy * 2000, Z = jet.at.Z + fz * 2000 - 150 }
                local okM, pr = pcall(state.fireProjectile, cls, from, { X = from.X + fx * 30000, Y = from.Y + fy * 30000, Z = from.Z + fz * 30000 }, pu.pawn, 9000, 0)
                if okM and pr then pcall(function() pr:K2_GetRootComponent():IgnoreActorWhenMoving(jet.a, true) end) end
            end
        end
        -- flown into the ground
        local realG = jet.gz or (gz - 1000)
        if jet.at.Z <= realG + 60 and now - (pu.at0 or 0) > 0.8 then
            local i = jet.pup
            pupStop(i, "crashed")
            jet.mode = "down"
            crash()
        end
    end
    -- (the heaviest job in the cost log: its pieces are timed into the "inside" list as jets: ...)
    local function jcost(name, t0) state.fxCost = state.fxCost or {}; state.fxCost["jets: " .. name] = (state.fxCost["jets: " .. name] or 0) + os.clock() - t0 end
    -- (bombers: their big model can't be hit - only the little plane it rides on can. A
    -- player's shot that ends on a bomber's body hurts it)
    -- (listed in state.shotWatch only while a bomber is up: always listed, it kept the shot
    -- watcher looking through the whole shot pool 10 times a second with nothing to watch)
    state.shotWatch = state.shotWatch or {}
    local function bomberHit(e, powerOf)
        if not (e.mine and e.at) then return end
        for _, jet in ipairs(J.jets) do
            if jet.bomber and valid(jet.a) and jet.mode ~= "down" then
                local R = CFG.BOMBER_HIT_REACH or 1600
                if math.abs(e.at.X - jet.at.X) < R and math.abs(e.at.Y - jet.at.Y) < R and math.abs(e.at.Z - jet.at.Z) < 600 then
                    local dmg = (powerOf and powerOf(e.n) or 10) * (CFG.BOMBER_DAMAGE or 1)
                    if state.gameDamage then pcall(state.gameDamage, jet.a, dmg, e.by or e.shooter) end
                    if clk() >= (jet.hitSndAt or 0) then jet.hitSndAt = clk() + 0.4; esnd(HITSND, e.at, 0.8) end
                    jet.hits = (jet.hits or 0) + 1
                    if jet.hits <= 3 then flog("Area 42 bomber %d hit by %s (-%.0f)", jet.k, tostring(e.n), dmg) end
                    return
                end
            end
        end
    end
    OK.addTickJob("area42Jets", 0.0, function()
        local now = clk()
        local bomberUp = false
        for _, jet in ipairs(J.jets) do if jet.bomber then bomberUp = true; break end end
        state.shotWatch = state.shotWatch or {}
        state.shotWatch.bombers = bomberUp and bomberHit or nil
        -- (paused - the trainer open, people frozen: they hang where they are, engines quiet)
        if state.enemyPaused and state.enemyPaused() then
            if not J.wasPaused then J.wasPaused = true; for _, jet in ipairs(J.jets) do if valid(jet.snd) then pcall(function() jet.snd:SetPaused(true) end) end end end
            return
        elseif J.wasPaused then
            J.wasPaused = false
            for _, jet in ipairs(J.jets) do if valid(jet.snd) then pcall(function() jet.snd:SetPaused(false) end) end end
        end
        -- (whether jets are wanted - wanted level, anyone in a saucer - asked 4 times a second, not every frame)
        local tW = os.clock()
        if J.wantAt == nil or now >= J.wantAt or J.force ~= "Off" then J.wantAt = now + 0.25; J.wantV = wantJets() end
        local want = J.wantV
        jcost("wanted?", tW)
        -- how many: two (or a number set in the config)
        local nWant = want and ((CFG.JET_COUNT or 2) + (CFG.BOMBER_COUNT or 1)) or 0
        -- (wanted level 3: one plane at a time, a rest after each is brought down, every third
        -- one a bomber. The test: three bombers only)
        J.oneAtATime = J.mode == "Wanted level 3 and up" and J.force == "Off" and CFG.JET_ALERT_ONE_AT_A_TIME ~= false
        if want and J.oneAtATime then nWant = 1 end
        if want and J.force == "Three bombers only" then nWant = 3 end
        local ps = players()
        if #ps == 0 then return end
        if now >= (J.captureAt or 0) then J.captureAt = now + 5; local tC = os.clock(); pcall(captureParts); jcost("parked parts", tC) end
        -- (nothing flying, nothing to send, nobody flying one: nothing more to do this frame)
        if #J.jets == 0 and nWant == 0 and not J.showNow and not (J.missiles and #J.missiles > 0) and not next(J.pup or {}) then
            -- (looked at again in a fifth of a second. No longer: the enemy clock counts a gap
            -- between calls as a quarter second at most)
            J.quietUntil = os.clock() + 0.2
            return
        end
        -- incoming missiles: the rocket marker on each while it flies
        if J.missiles and #J.missiles > 0 then
            for mi = #J.missiles, 1, -1 do
                local m = J.missiles[mi]
                local ml = valid(m.pr) and locOf(m.pr)
                local hid = false
                pcall(function() hid = m.pr.bHidden == true end)
                if not ml or hid or now - m.t0 > 8 then
                    if state.texMarkerHide then pcall(state.texMarkerHide, m.id) end
                    table.remove(J.missiles, mi)
                elseif state.texMarkerAt and valid(m.pc) then
                    pcall(state.texMarkerAt, m.id, m.pc, CFG.JET_MISSILE_MARK or "SHOOT_Marker", ml, CFG.JET_MISSILE_MARK_SIZE or 56, nil)
                end
            end
        end
        -- take off / leave
        -- (test: one jet circling slowly just above Player 1 for half a minute, no shooting -
        -- to see whether one shows at all)
        if J.force == "One circling right above me" then
            nWant = 0
            if J.showNow then
                J.showNow = false
                local jet = spawnJet(ps[1], #J.jets + 1, true)
                if jet then
                    jet.mode, jet.modeAt, jet.speed, jet.circ = "show", now, CFG.JET_SHOW_SPEED or 1800, 0
                    J.jets[#J.jets + 1] = jet
                    flog("Area 42 jet: one circling right above you (%s)", jet.body and "plain model riding on it" or "its own model")
                else flog("Area 42 jet: the test jet couldn't be made (see above)") end
            end
        end
        local alive = 0
        for _, jet in ipairs(J.jets) do if valid(jet.a) and jet.mode ~= "leave" and jet.mode ~= "show" then alive = alive + 1 end end
        if alive < nWant and now >= (J.nextSpawn or 0) then
            J.nextSpawn = now + (CFG.JET_SPAWN_GAP or 12)
            -- (the big "49" bombers too: every third plane is one)
            -- (a flight of two jets and one big bomber)
            local nj, nb = 0, 0
            for _, j2 in ipairs(J.jets) do if valid(j2.a) and j2.mode ~= "leave" and j2.mode ~= "show" then if j2.bomber then nb = nb + 1 else nj = nj + 1 end end end
            J.nextKind = (nj >= (CFG.JET_COUNT or 2) and nb < (CFG.BOMBER_COUNT or 1)) and "bomber" or "jet"
            if J.force == "Three bombers only" then J.nextKind = "bomber"
            elseif J.oneAtATime then J.nextKind = (((J.sent or 0) + 1) % 3 == 0) and "bomber" or "jet" end
            local target = ps[math.random(#ps)]
            local _, sp = anyInSaucer()
            if sp and J.mode ~= "Wanted level 3 and up" then target = sp end
            if J.force == "Send them" then target = ps[1] end
            local jet = spawnJet(target, #J.jets + 1)
            if jet then
                J.jets[#J.jets + 1] = jet
                if J.oneAtATime then J.sent = (J.sent or 0) + 1; flog("Area 42: plane %d of the wanted level sent (%s)", J.sent, jet.bomber and "a bomber" or "a jet") end
            end
        end
        for _, jet in ipairs(J.jets) do
            local stay = jet.keep and (now - (jet.t0 or now)) < (CFG.SPAWNED_PLANE_SECONDS or 120)
            if not want and not stay and jet.mode ~= "leave" and jet.mode ~= "down" and jet.mode ~= "puppet" then jet.mode, jet.modeAt = "leave", now end
        end
        -- (a flown jet that's gone or out of your hands: you're let go)
        for pi, pu in pairs(J.pup) do if not (pu.jet and valid(pu.jet.a) and pu.jet.mode == "puppet") then pupStop(pi, "it's gone") end end
        local tAll = os.clock()
        for k = #J.jets, 1, -1 do
            local jet = J.jets[k]
            local dt = math.min(0.05, now - (jet.last or now))
            jet.last = now
            if not valid(jet.a) then remove(jet); table.remove(J.jets, k)
            else
                -- shot down: a burning dive into the ground
                -- (a plane with no health of its own read "dead" at once: only a change counts)
                -- (its health read 10 times a second, not every frame)
                if jet.deadAt == nil or now >= jet.deadAt then
                    local tD = os.clock()
                    jet.deadAt = now + 0.1
                    jet.deadNow = (state.deadChar and state.deadChar(jet.a)) and true or false
                    jcost("health", tD)
                end
                if jet.deadStart == nil then jet.deadStart = jet.deadNow end
                if jet.mode ~= "down" and jet.mode ~= "show" and jet.mode ~= "puppet" and not jet.deadStart and jet.deadNow then
                    jet.mode, jet.modeAt = "down", now
                    flog("Area 42 jet %d shot down!", jet.k)
                    -- (build 348, Keaton: "no green cow explosion when they die". The planes are the
                    -- game's plane "characters", and the game's death for them plays the exploding
                    -- cow's green burst. It's put out as it starts, a few times over the next second)
                    if CFG.JET_NO_COW_BURST ~= false then
                        for _, d in ipairs({ 0.05, 0.2, 0.45, 0.8 }) do
                            OK.later(d, "noCowBurst", function()
                                local n = 0
                                for _, c in ipairs(FindAllOf("ParticleSystemComponent") or {}) do
                                    pcall(function()
                                        if valid(c) and valid(c.Template) and (OK.nameOf(c.Template) or ""):find("CowExplosion", 1, true) then
                                            c:DeactivateSystem(); c:SetVisibility(false, false); n = n + 1
                                        end
                                    end)
                                end
                                if n > 0 and not J.cowSaid then J.cowSaid = true; flog("Area 42 jets: the game's green cow burst put out (%d)", n) end
                            end, true)
                        end
                    end
                    -- (build 334: a bomber blows up where it's hit - "bombers did not blow up")
                    if jet.bomber and state.bigBoom then pcall(state.bigBoom, jet.at, 3.0) end
                end
                local tl = valid(jet.target.pawn) and locOf(jet.target.pawn) or nil
                if not tl then jet.target = ps[1]; tl = locOf(ps[1].pawn) end
                -- (THE CLIMB: the ground was looked for straight down through the jet itself, so it
                -- found its own body as "the ground" and kept climbing above it - ever higher.
                -- The jets and the players are left out of that look now)
                -- (looked up a few times a second, not every frame: the jets were the heaviest job;
                -- the list of things the look ignores is only made when it looks)
                if not jet.gz or now >= (jet.gzAt or 0) then
                    local tG = os.clock()
                    local ign = { jet.a }
                    for _, j2 in ipairs(J.jets) do if valid(j2.a) then ign[#ign + 1] = j2.a end end
                    for _, p2 in ipairs(ps) do if valid(p2.pawn) then ign[#ign + 1] = p2.pawn end end
                    jet.gzAt = now + 0.12; jet.gz = ground(jet.at.X, jet.at.Y, jet.at.Z, ign)
                    jcost("ground", tG)
                end
                local gz = jet.gz or (tl and tl.Z - 100) or jet.at.Z - 9000
                local dx, dy = tl.X - jet.at.X, tl.Y - jet.at.Y
                local hd = math.sqrt(dx * dx + dy * dy)
                local toT = math.deg(math.atan(dy, dx))
                local off = math.abs(((toT - jet.yaw + 540) % 360) - 180)
                -- (its own model looked for 5 times a second until found, not every frame)
                if not jet.modelDone and now >= (jet.modelAt or 0) then jet.modelAt = now + 0.2; local tM = os.clock(); pcall(ownModel, jet, now); jcost("model", tM) end
                -- (the engine: louder as it comes close, nearly silent far off)
                if valid(jet.snd) and now >= (jet.sndAt or 0) then
                    jet.sndAt = now + 0.15
                    local d3 = math.sqrt(hd * hd + (jet.at.Z - tl.Z) ^ 2)
                    local f = math.max(0, math.min(1, 1 - d3 / (CFG.JET_HEAR or 120000)))
                    local vol = (CFG.JET_VOLUME or 1.0) * (jet.mode == "puppet" and 0.8 or (0.05 + 0.95 * f * f))
                    -- (build 338: louder close by - up to 3x inside 80 m - so you know it's there)
                    if jet.mode ~= "puppet" then vol = vol * (1 + (CFG.JET_NEAR_BOOST or 2) * math.max(0, 1 - d3 / (CFG.JET_NEAR or 8000))) end
                    pcall(function() jet.snd:SetVolumeMultiplier(vol) end)
                    if state.keepPlaying and jet.mode ~= "down" then state.keepPlaying(jet.snd) end
                end
                -- (the bomber was never seen though its bombs fell: what its model is doing, written down)
                if jet.bomber and (jet.diagN or 0) < 3 and now >= (jet.diagAt or 0) then
                    jet.diagAt, jet.diagN = now + 4, (jet.diagN or 0) + 1
                    local b, vis, hid, bl, sm = jet.body, "?", "?", nil, "?"
                    pcall(function() vis = tostring(b.StaticMeshComponent:IsVisible()) end)
                    pcall(function() hid = tostring(b.bHidden) end)
                    pcall(function() sm = (OK.nameOf(b.StaticMeshComponent.StaticMesh) or "?"):match("[^%.]+$") end)
                    bl = valid(b) and locOf(b)
                    -- (build 334: its size, once, for our own planes' design - the model's own box,
                    -- nothing read from inside it: that crashed in 328)
                    if not J.sizeSaid then J.sizeSaid = true; pcall(function()
                        local bb = b.StaticMeshComponent.StaticMesh:GetBounds()
                        flog("Area 42 bomber's model %s: %.0f x %.0f x %.0f cm (game units), its middle %.0f, %.0f, %.0f off its pivot", sm,
                            bb.BoxExtent.X * 2, bb.BoxExtent.Y * 2, bb.BoxExtent.Z * 2, bb.Origin.X, bb.Origin.Y, bb.Origin.Z)
                    end) end
                    flog("Area 42 bomber %d: %.0f m from you, %.0f m up; model %s %s, visible %s, hidden %s, %s", jet.k, hd / 100, (jet.at.Z - tl.Z) / 100, valid(b) and "there" or "GONE", sm, vis, hid,
                        bl and string.format("%.0f m from the plane", math.sqrt((bl.X - jet.at.X) ^ 2 + (bl.Y - jet.at.Y) ^ 2 + (bl.Z - jet.at.Z) ^ 2) / 100) or "-")
                end
                -- (held with PK: the PK moves it; let go, it falls out of the sky)
                local held = jet.mode == "held"
                if state.pkHeldOf and now >= (jet.pkAt or 0) then jet.pkAt = now + 0.15; held = false; for _, p2 in ipairs(ps) do local okH, t2 = pcall(state.pkHeldOf, p2.pawn); if okH and valid(t2) and OK.keyOf(t2) == OK.keyOf(jet.a) then held = true end end end
                if held and jet.mode ~= "held" and jet.mode ~= "puppet" then jet.mode, jet.modeAt = "held", now; flog("Area 42 %s %d caught with PK", jet.bomber and "bomber" or "jet", jet.k) end
                local function crash()
                    -- (the jets lost their break-apart: the game breaks a plane up when it dies, so
                    -- a crash kills it properly first)
                    if state.gameDamage and not (state.deadChar and state.deadChar(jet.a)) then pcall(state.gameDamage, jet.a, 100000, jet.target and jet.target.pawn) end
                    if valid(jet.fire) then pcall(function() jet.fire:DeactivateSystem() end); local ff = jet.fire; OK.later(1.5, "jetFire" .. tostring(OK.keyOf(ff)), function() if valid(ff) then pcall(function() ff:K2_DestroyComponent(ff) end) end end) end
                    if wx().gameExplosion then pcall(wx().gameExplosion, { X = jet.at.X, Y = jet.at.Y, Z = math.max(gz + 100, jet.at.Z - 100) }, jet.target.pawn, true) end
                    if state.ourPlaneBreak then pcall(state.ourPlaneBreak, jet, gz) end
                    pcall(breakApart, jet)
                    if jet.bomber and state.bigBoom then pcall(state.bigBoom, { X = jet.at.X, Y = jet.at.Y, Z = math.max(gz + 100, jet.at.Z - 100) }, 4.0) end
                    local skel = J.skelOf and J.skelOf[OK.keyOf(jet.a)]
                    if valid(skel) and CFG.JET_WRECK_PHYSICS ~= false then
                        if valid(jet.snd) then pcall(function() jet.snd:Stop() end) end
                        pcall(function()
                            skel:SetCollisionProfileName(FName("Ragdoll"))
                            skel:SetCollisionEnabled(3)
                            skel:SetSimulatePhysics(true)
                            local y = math.rad(jet.yaw)
                            skel:SetAllPhysicsLinearVelocity({ X = math.cos(y) * jet.speed * 0.3, Y = math.sin(y) * jet.speed * 0.3, Z = 500 }, false)
                        end)
                        local aa = jet.a
                        OK.later(CFG.JET_WRECK_SECONDS or 25, "jetWreck" .. tostring(OK.keyOf(aa)), function() if valid(aa) then pcall(function() aa:K2_DestroyActor() end) end end)
                    else
                        remove(jet)
                    end
                    esnd(DIESND, jet.at, 1.0)
                    esnd("/Game/Audio/Cues/Weapon/NPC/s_weap_explosion_cue.s_weap_explosion_cue", jet.at, 1.0, 0.7)
                    flog("Area 42 %s %d crashed", jet.bomber and "bomber" or "jet", jet.k)
                    table.remove(J.jets, k)
                    local rest = J.oneAtATime and (CFG.JET_ALERT_COOLDOWN or 40) or (CFG.JET_RESPAWN or 25)
                    J.nextSpawn = math.max(J.nextSpawn or 0, now + rest)
                    if J.oneAtATime then flog("Area 42: the next plane in %d s", rest) end
                end
                local function guns()
                    local d3 = math.sqrt(hd * hd + (jet.at.Z - tl.Z) ^ 2)
                    if jet.bomber or d3 > (CFG.JET_GUN_RANGE or 7000) or (jet.at.Z - tl.Z) > (CFG.JET_GUN_MAX_UP or 1800) or off > 14 then return end
                    if now < jet.fireAt or not state.fireProjectile then return end
                    jet.fireAt = now + (CFG.JET_FIRE_EVERY or 0.07)
                    local cls = obj(GUN)
                    if not cls then return end
                    local y, p = math.rad(jet.yaw), math.rad(jet.pitch)
                    local nose = (state.ourPlaneNose and state.ourPlaneNose(jet)) or { X = jet.at.X + math.cos(y) * 700, Y = jet.at.Y + math.sin(y) * 700, Z = jet.at.Z + math.sin(p) * 700 - 80 }
                    local spread = CFG.JET_SPREAD or 350
                    pcall(state.fireProjectile, cls, nose, { X = tl.X + (math.random() - 0.5) * spread, Y = tl.Y + (math.random() - 0.5) * spread, Z = tl.Z + (math.random() - 0.5) * 120 }, nil, CFG.JET_BULLET_SPEED or 40000, 0, { ignore = jet.a })
                    -- (the guns heard: a burst sound now and then while it fires, not one per bullet)
                    if now >= (jet.gunSndAt or 0) then jet.gunSndAt = now + 0.35; esnd(GUNSND, nose, 0.9) end
                end
                if jet.mode == "puppet" then
                    if jet.deadStart == false and jet.deadNow then
                        local pi = jet.pup
                        pupStop(pi, "shot down")
                        jet.mode, jet.modeAt = "down", now
                    else
                        pcall(pupStep, jet, dt, now, gz, crash)
                    end
                elseif jet.mode == "held" then
                    jet.at = locOf(jet.a) or jet.at
                    if not held then
                        jet.mode, jet.modeAt = "down", now
                        flog("Area 42 %s %d let go - going down", jet.bomber and "bomber" or "jet", jet.k)
                    end
                elseif jet.mode == "show" then
                    jet.circ = (jet.circ or 0) + dt * (jet.speed / (CFG.JET_SHOW_RADIUS or 2500))
                    local R = CFG.JET_SHOW_RADIUS or 2500
                    local pl = locOf(ps[1].pawn) or tl
                    jet.at = { X = pl.X + math.cos(jet.circ) * R, Y = pl.Y + math.sin(jet.circ) * R, Z = pl.Z + (CFG.JET_SHOW_UP or 2500) }
                    jet.yaw, jet.roll, jet.pitch = math.deg(jet.circ) + 90, -25, 0
                    pcall(function() jet.a:K2_SetActorLocationAndRotation(jet.at, { Pitch = 0, Yaw = jet.yaw + (CFG.JET_YAW_OFFSET or 0), Roll = jet.roll }, false, {}, true) end)
                    if now >= (jet.showLog or 0) then
                        jet.showLog = now + 3
                        local al, hid = locOf(jet.a), "?"
                        pcall(function() hid = tostring(jet.a.bHidden) end)
                        local bl = valid(jet.body) and locOf(jet.body)
                        flog("Area 42 test jet: at %.0f m from you, hidden %s, model %s", al and math.sqrt((al.X - pl.X) ^ 2 + (al.Y - pl.Y) ^ 2 + (al.Z - pl.Z) ^ 2) / 100 or -1, hid,
                            bl and string.format("riding %.0f m from it", math.sqrt((bl.X - al.X) ^ 2 + (bl.Y - al.Y) ^ 2 + (bl.Z - al.Z) ^ 2) / 100) or "none")
                    end
                    if now - jet.modeAt > (CFG.JET_SHOW_SECONDS or 30) then remove(jet); table.remove(J.jets, k); flog("Area 42 test jet gone") end
                elseif jet.mode == "inbound" then
                    -- STRAIGHT AT HIM: lined up from far out, coming down to a low pass as it
                    -- closes - guns only when close enough to hit, a missile (which can be caught
                    -- with PK, like the rocket soldiers') once per pass from further out
                    steer(jet, toT, dt, jet.bomber and (CFG.BOMBER_TURN or 18) or (CFG.JET_INBOUND_TURN or 30))
                    jet.spin = jet.spin * math.max(0, 1 - dt * 4)
                    local alt
                    if jet.bomber then alt = CFG.BOMBER_ALT or 1500
                    else
                        local f = math.max(0, math.min(1, (hd - 15000) / 45000))
                        alt = (CFG.JET_RUN_ALT or 500) + f * ((CFG.JET_CRUISE or 3000) - (CFG.JET_RUN_ALT or 500))
                    end
                    fly(jet, dt, gz, alt)
                    guns()
                    if not jet.bomber and not jet.missileFired and hd > (CFG.JET_MISSILE_MIN or 500) and hd < (CFG.JET_MISSILE_RANGE or 1600) and off < 20 and state.fireProjectile then
                        jet.missileFired = true
                        local cls = obj(MISSILE)
                        if cls then
                            local y = math.rad(jet.yaw)
                            -- (slower than the jet, it was flown into straight away: faster now, further
                            -- out ahead, and the jet doesn't hit it)
                            -- (fired close - about 50 feet - from the nose, homing on him the way the
                            -- rocket soldiers' missiles do, so the game's own warning shows; the mod's
                            -- marker rides on it too)
                            local okM, pr = pcall(state.fireProjectile, cls, { X = jet.at.X + math.cos(y) * 700, Y = jet.at.Y + math.sin(y) * 700, Z = jet.at.Z - 150 }, { X = tl.X, Y = tl.Y, Z = tl.Z + 60 }, nil, CFG.JET_MISSILE_SPEED or 5000, 0, { homingTarget = jet.target.pawn, ignore = jet.a })
                            if okM and pr then
                                pcall(function() pr:K2_GetRootComponent():IgnoreActorWhenMoving(jet.a, true) end)
                                if state.missileWarn then pcall(state.missileWarn, pr) end
                                J.missiles = J.missiles or {}
                                J.missiles[#J.missiles + 1] = { pr = pr, pc = jet.target.pc, t0 = now, id = "jetMissile" .. tostring(now) }
                                if state.toast and CFG.JET_MISSILE_TOAST == true then pcall(state.toast, "Incoming missile!", 1.2) end
                            end
                            flog("Area 42 jet %d: missile away", jet.k)
                        end
                    end
                    if jet.bomber and hd < (CFG.BOMBER_DROP_REACH or 4500) and now >= (jet.bombAt or 0) then
                        jet.bombAt = now + (CFG.BOMBER_DROP_EVERY or 0.3)
                        pcall(dropBomb, jet, nil)
                    end
                    -- (badly hurt and close: now and then it dives straight into him)
                    if not jet.bomber and not jet.kamiChecked and hd < 40000 then
                        local hr = 1
                        pcall(function() hr = OK.healthRatio(jet.a) or 1 end)
                        if type(hr) == "number" and hr < (CFG.JET_KAMIKAZE_HEALTH or 0.4) then
                            jet.kamiChecked = true
                            if math.random() < (CFG.JET_KAMIKAZE_CHANCE or 0.3) then jet.mode, jet.modeAt = "kamikaze", now; flog("Area 42 jet %d: kamikaze!", jet.k) end
                        end
                    end
                    -- past him: keep going (with the roar of it going over)
                    if jet.mode == "inbound" and (hd < 1500 or (off > 90 and hd < 20000)) then
                        esnd(PASSSND, jet.at, 1.0, jet.bomber and 0.6 or 1.0)
                        jet.mode, jet.modeAt, jet.outFrom, jet.missileFired = "outbound", now, { X = tl.X, Y = tl.Y }, false
                    end
                elseif jet.mode == "outbound" then
                    -- straight on out past him and up a little, then a stunt turn to come back
                    jet.roll = jet.roll * math.max(0, 1 - dt * 3)
                    fly(jet, dt, gz, jet.bomber and (CFG.BOMBER_ALT or 1500) + 500 or (CFG.JET_CRUISE or 3000))
                    local ox, oy = jet.at.X - jet.outFrom.X, jet.at.Y - jet.outFrom.Y
                    if math.sqrt(ox * ox + oy * oy) > (jet.bomber and (CFG.BOMBER_RUNOUT or 18000) or (CFG.JET_RUNOUT or 55000)) then
                        local tricks = { "roll", "loop", "bank" }
                        jet.trick = jet.bomber and "bank" or tricks[math.random(#tricks)]
                        jet.mode, jet.modeAt, jet.spin = "turn", now, 0
                    end
                elseif jet.mode == "turn" then
                    local t = now - jet.modeAt
                    if jet.trick == "loop" and t < 1.4 then
                        -- (up and over: a hard climb rolling half over before it comes round)
                        fly(jet, dt, gz, (CFG.JET_CRUISE or 3000) + 3000)
                        jet.spin = math.min(180, t / 1.4 * 180)
                    else
                        if jet.trick == "roll" and t < 1.3 then jet.spin = t / 1.3 * 360
                        elseif jet.trick == "loop" then jet.spin = math.max(0, 180 - (t - 1.4) / 0.8 * 180)
                        else jet.spin = jet.spin * math.max(0, 1 - dt * 4) end
                        steer(jet, toT, dt, jet.bomber and (CFG.BOMBER_TURN_RATE or 30) or (CFG.JET_TURN_RATE or 75))
                        fly(jet, dt, gz, jet.bomber and (CFG.BOMBER_ALT or 1500) + 500 or (CFG.JET_CRUISE or 3000))
                    end
                    if off < 20 and t > 1.5 then jet.mode, jet.modeAt, jet.spin = "inbound", now, 0 end
                    if t > 12 then jet.mode, jet.modeAt, jet.spin = "inbound", now, 0 end
                elseif jet.mode == "kamikaze" then
                    local tz = tl.Z + 60
                    local d3 = math.sqrt(hd * hd + (tz - jet.at.Z) ^ 2)
                    steer(jet, toT, dt, 120)
                    local sp = jet.speed * 1.3
                    jet.pitch = math.deg(math.atan(tz - jet.at.Z, math.max(1, hd)))
                    local y, p = math.rad(jet.yaw), math.rad(jet.pitch)
                    jet.at = { X = jet.at.X + math.cos(y) * math.cos(p) * sp * dt, Y = jet.at.Y + math.sin(y) * math.cos(p) * sp * dt, Z = jet.at.Z + math.sin(p) * sp * dt }
                    pcall(function() jet.a:K2_SetActorLocationAndRotation(jet.at, { Pitch = jet.pitch, Yaw = jet.yaw + (CFG.JET_YAW_OFFSET or 0), Roll = jet.roll }, false, {}, true) end)
                    if d3 < 600 or jet.at.Z <= gz + 100 or now - jet.modeAt > 10 then
                        if wx().gameExplosion then pcall(wx().gameExplosion, jet.at, jet.a, true) end
                        crash()
                    end
                elseif jet.mode == "leave" then
                    fly(jet, dt, gz, 20000)
                    if now - jet.modeAt > 12 then remove(jet); table.remove(J.jets, k) end
                elseif jet.mode == "down" then
                    jet.pitch = math.max(-55, jet.pitch - dt * 25)
                    jet.roll = jet.roll + dt * 160
                    local y = math.rad(jet.yaw)
                    local p = math.rad(jet.pitch)
                    jet.at = { X = jet.at.X + math.cos(y) * jet.speed * dt * math.cos(p), Y = jet.at.Y + math.sin(y) * jet.speed * dt * math.cos(p), Z = jet.at.Z + math.sin(p) * jet.speed * dt }
                    pcall(function() jet.a:K2_SetActorLocationAndRotation(jet.at, { Pitch = jet.pitch, Yaw = jet.yaw + (CFG.JET_YAW_OFFSET or 0), Roll = jet.roll }, false, {}, true) end)
                    if not jet.fire and wx().playFx then
                        local okF, c = pcall(wx().playFx, "/Game/VFX/PFX/Gameplay/Weapons/Mech/PFX_ArmquistRemainingFlames.PFX_ArmquistRemainingFlames", jet.at, 2.0, jet.a:K2_GetRootComponent())
                        jet.fire = (okF and valid(c)) and c or false
                    end
                    if jet.at.Z <= gz + 150 or now - jet.modeAt > 12 then crash() end
                end
            end
        end
        if #J.jets > 0 then jcost("all planes (with the above)", tAll) end
    end, function() return J.quietUntil ~= nil and os.clock() < J.quietUntil and #J.jets == 0 and J.force == "Off" and not J.showNow end)
    OK.onWorldChange(function() J.jets = {}; J.nextSpawn = nil; J.pup = {} end)
    -- (build 349, Keaton: "PK and thrown cars go through the bomber". The planes have no body
    -- the game's physics meets, so as the helicopter does: a thrown car reaching one hurts it
    -- (a jet goes down, a bomber at the second), and anything held in PK pushed into it too)
    OK.addTickJob("jetThreats", 0.1, function()
        if not (J.jets and #J.jets > 0) or not state.gameDamage then return end
        if state.enemyPaused and state.enemyPaused() then return end
        local cars = state.wheelCars and state.wheelCars() or {}
        local held = {}
        for _, pc in ipairs(state.allPCs and state.allPCs() or {}) do
            local pw = valid(pc) and getPawn(pc) or nil
            local okH, h = pcall(state.pkHeldOf or function() return nil end, pw)
            if okH and valid(h) then held[#held + 1] = { h = h, pw = pw } end
        end
        local p1 = getPawn(OK.player1Controller())
        for _, jet in ipairs(J.jets) do
            if valid(jet.a) and jet.at and jet.mode ~= "down" and jet.mode ~= "puppet" and clk() >= (jet.ramAt or 0) then
                local R = jet.bomber and (CFG.BOMBER_HIT_RADIUS or 1400) or (CFG.JET_HIT_RADIUS or 800)
                local function near(l) return l and (l.X - jet.at.X) ^ 2 + (l.Y - jet.at.Y) ^ 2 + ((l.Z - jet.at.Z) * 1.5) ^ 2 < R * R end
                local by, what = nil, nil
                for _, v in ipairs(cars) do
                    local okL, l = pcall(function() return v:K2_GetActorLocation() end)
                    if okL and near(l) then
                        local sp = 0
                        pcall(function() local u = v:GetVelocity(); sp = math.sqrt(u.X * u.X + u.Y * u.Y + u.Z * u.Z) end)
                        if sp > (CFG.HELI_CAR_SPEED or 700) or l.Z > jet.at.Z - 300 then by, what = p1, v break end
                    end
                end
                local soft = false
                if not by then
                    -- (build 385, Keaton: "I am always blowing up jets when trying to pk them". Anything
                    -- held anywhere near counted as a hit that downed it - the jet itself while PK
                    -- held it, the missile it had just fired, a cop held close. Now: never the jet
                    -- itself, and only a held thing swung into it fast; it takes two of those)
                    for _, e in ipairs(held) do
                        if OK.keyOf(e.h) ~= OK.keyOf(jet.a) then
                            local okL, l = pcall(function() return e.h:K2_GetActorLocation() end)
                            local sp = 0
                            pcall(function() local u = e.h:GetVelocity(); sp = math.sqrt(u.X * u.X + u.Y * u.Y + u.Z * u.Z) end)
                            if okL and near(l) and sp > (CFG.JET_SWING_SPEED or 900) then
                                local hn = OK.nameOf(e.h) or ""
                                by, what, soft = e.pw, e.h, not (hn:find("Missile", 1, true) or hn:find("Rocket", 1, true) or hn:find("Vehicle", 1, true))
                                break
                            end
                        end
                    end
                end
                if by then
                    jet.ramAt = clk() + 0.6
                    jet.rams = (jet.rams or 0) + (soft and 0.5 or 1)
                    local need = jet.bomber and (CFG.BOMBER_RAMS or 2) or 1
                    flog("Area 42 %s %d hit by %s (%.1f of %d)", jet.bomber and "bomber" or "jet", jet.k, OK.shortName(what) or "?", jet.rams, need)
                    if state.bigBoom then pcall(state.bigBoom, jet.at, jet.rams >= need and 1.5 or 0.7) end
                    if jet.rams >= need then pcall(state.gameDamage, jet.a, 100000, by) end
                    pcall(function() what:GetRootComponent():SetPhysicsLinearVelocity({ X = 0, Y = 0, Z = -500 }, true, FName("None")) end)
                end
            end
        end
    end)
end)()

------------------------------------------------------------------------------------------
-- BOOST EFFECTS ON THE WRONG BODY: another player's jetpack / dash effects showed on
-- Player 1's jetpack (the game puts some effects on "player 1" whoever made them). Each
-- player's body is watched for jetpack / dash effects starting: one that starts on Player 1
-- while Player 1 is standing still and another player is the one moving fast is put out on
-- Player 1 and played on that player instead. Every start is written to the log with how
-- fast each player was going, so the rule can be tuned.
------------------------------------------------------------------------------------------
;(function()
    local W = { seen = {}, logs = 0, at = 0 }
    OK.onWorldChange(function() W.seen = {} end)
    local function isBoostFx(name)
        local l = (name or ""):lower()
        return l:find("jetpack", 1, true) or l:find("dash", 1, true) or l:find("boost", 1, true) or l:find("thruster", 1, true)
    end
    local function speedOf(pw)
        local v = 0
        pcall(function() local u = pw:GetVelocity(); v = math.sqrt(u.X * u.X + u.Y * u.Y + u.Z * u.Z) end)
        return v
    end
    OK.addTickJob("boostFxOwner", 0.1, function()
        if CFG.BOOST_FX_FIX == false or not valid(state.p2) then return end
        local pcs = controllers()
        if #pcs < 2 then return end
        local pawns, speeds = {}, {}
        for i, pc in ipairs(pcs) do
            pawns[i] = getPawn(pc)
            speeds[i] = valid(pawns[i]) and speedOf(pawns[i]) or 0
        end
        local p1 = pawns[1]
        if not valid(p1) then return end
        local cls = StaticFindObject("/Script/Engine.ParticleSystemComponent")
        local comps = {}
        pcall(function() comps = OK.arrayToList(p1:K2_GetComponentsByClass(cls)) or {} end)
        -- (and on whatever is attached to him - the jetpack is its own piece; nothing on his body
        -- itself was ever caught)
        pcall(function()
            local out = {}
            p1:GetAttachedActors(out)
            for _, a0 in ipairs(out) do
                local a = a0
                if type(a0) == "userdata" and not valid(a0) then pcall(function() a = a0:get() end) end
                if valid(a) then
                    for _, c in ipairs(OK.arrayToList(a:K2_GetComponentsByClass(cls)) or {}) do comps[#comps + 1] = c end
                end
            end
        end)
        local now = os.clock()
        for _, c0 in ipairs(comps) do
            local c = c0
            if type(c0) == "userdata" and not valid(c0) then pcall(function() c = c0:get() end) end
            local k = valid(c) and OK.keyOf(c)
            if k then
                local act = false
                pcall(function() act = c:IsActive() end)
                local was = W.seen[k]
                W.seen[k] = act
                if act and not was then
                    local tn = "?"
                    pcall(function() tn = OK.shortName(c.Template) or "?" end)
                    if isBoostFx(tn) then
                        -- whose is it? Player 1 nearly still while someone else is moving fast
                        local fastest, fv = nil, 0
                        for i = 2, #pawns do if speeds[i] > fv then fastest, fv = i, speeds[i] end end
                        local wrong = speeds[1] < (CFG.BOOST_FX_STILL or 250) and fastest and fv > (CFG.BOOST_FX_FAST or 700)
                        if W.logs < 30 then
                            W.logs = W.logs + 1
                            local parts = {}
                            for i = 1, #pawns do parts[#parts + 1] = string.format("P%d %.0f", i, speeds[i]) end
                            flog("Boost effect %s started on Player 1's body (speeds: %s)%s", tn, table.concat(parts, ", "),
                                wrong and string.format(" -> it's Player %d's: moved to them", fastest) or "")
                        end
                        if wrong then
                            local tpl = nil
                            pcall(function() tpl = c.Template end)
                            local sock = nil
                            pcall(function() sock = c:GetAttachSocketName() end)
                            pcall(function() c:DeactivateSystem() end)
                            pcall(function() c:SetVisibility(false, true) end)
                            local target = pawns[fastest]
                            if valid(tpl) and valid(target) then
                                pcall(function()
                                    local mesh = target.Mesh
                                    OK.getStatics():SpawnEmitterAttached(tpl, valid(mesh) and mesh or target:K2_GetRootComponent(), sock or FName("None"),
                                        { X = 0, Y = 0, Z = 0 }, { Pitch = 0, Yaw = 0, Roll = 0 }, { X = 1, Y = 1, Z = 1 }, 0, true, 0)
                                end)
                            end
                            -- (shown again on Player 1 the next time it really is his)
                            OK.later(1.5, "boostFxBack" .. k, function() if valid(c) then pcall(function() c:SetVisibility(true, true) end) end end)
                        end
                    end
                end
            end
        end
    end)
end)()

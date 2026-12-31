--[[
  THE DRIVE-IN BY DAY (build 341) - World page, off by default

  Keaton: "Id like to make sure we can turn that on even during day time because it is on at
  night on its own ... play it in sky?" Rockwell's drive-in film is shown by the game's own
  projector, BP_CinemaProjectionBeam, which is only placed in the night lighting set: it starts
  the film by itself 4 s after it's made, its picture a light function on its spotlight. By day
  the mod makes one at the night one's spot, brighter so the picture shows in sunlight (the
  brightness is picked on the row). Only in Rockwell, never while the game's own is there (they
  share one media player), gone when switched off, with the map, or when the night one comes.

  The sky (test, second row): a light can't show on open sky, so a big flat screen high up in
  front of Player 1, with a copy of the sky material whose picture is the film's video texture.
  First it says in the log whether the material takes that texture at all.
  The films are the game's: nothing of them is in the mod.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid

local CLS = "/Game/Blueprints/Items/MM08/BP_CinemaProjectionBeam.BP_CinemaProjectionBeam_C"
local VIDEO = "/Game/Movies/MediaPlayer_MovieProjector_Video.MediaPlayer_MovieProjector_Video"
local PLAYER = "/Game/Movies/MediaPlayer_MovieProjector.MediaPlayer_MovieProjector"
local SKY_MAT = "/Game/Materials/MaterialsBase/Material_sky.Material_sky"
local AT = { X = 40415.9, Y = -85927.1, Z = -6934.6 }
local ROT = { Pitch = 3.117, Yaw = -180.276, Roll = -0.015 }
local LEVELS = { "Off", "On: 200 (as at night)", "On: 2,000", "On: 10,000", "On: 50,000", "On: 200,000" }
local SKY = { "Off", "On (test)" }

local V = { mode = "Off", sky = "Off" }
local function asset(p)
    local a = StaticFindObject(p)
    if not valid(a) then pcall(function() LoadAsset(p) end); a = StaticFindObject(p) end
    return valid(a) and a or nil
end
local function inRockwell()
    local n = ""
    pcall(function() n = OK.getWorld():GetFullName() end)
    return n:find("Rockwell", 1, true) ~= nil
end
local function gamesOwn()
    local any = nil
    pcall(function()
        for _, b in ipairs(FindAllOf("BP_CinemaProjectionBeam_C") or {}) do
            if valid(b) and b ~= V.beam then any = b end
        end
    end)
    return any
end
local function level() return tonumber((V.mode:match("On: ([%d,]+)") or ""):gsub(",", "") .. "") end

local function drop(why)
    if valid(V.beam) then pcall(function() V.beam:K2_DestroyActor() end); log("Drive-in by day: projector taken away (%s)", why) end
    V.beam, V.checkAt = nil, nil
end
local function dropSky(why)
    if valid(V.screen) then pcall(function() V.screen:K2_DestroyActor() end); log("Drive-in: sky screen taken away (%s)", why) end
    V.screen = nil
end
OK.onWorldChange(function() V.beam, V.screen, V.checkAt = nil, nil, nil end)

local function bright()
    local v = level()
    if not (v and valid(V.beam)) then return end
    pcall(function() if valid(V.beam.SpotLight) then V.beam.SpotLight:SetIntensity(v) end end)
    pcall(function() V.beam.DefaultIntensity = v end)
end
local function make()
    local c = asset(CLS)
    if not c then log("Drive-in by day: the projector couldn't be loaded"); return end
    local a = nil
    local ok, err = pcall(function() a = OK.getWorld():SpawnActor(c, AT, ROT) end)
    if not valid(a) then log("Drive-in by day: the projector couldn't be made (%s)", tostring(ok and "nothing back" or err)); return end
    V.beam = a
    V.checkAt = os.clock() + 6
    bright()
    log("Drive-in by day: projector made at the drive-in, brightness %s", tostring(level()))
end

-- the sky screen: a big plane facing Player 1, high up, the film's video on a copy of the sky material
local function makeSky()
    local pc = (state.allPCs and state.allPCs() or {})[1]
    local p = pc and OK.getPawn(pc)
    if not valid(p) then return end
    local L, yaw = nil, 0
    pcall(function() L = p:K2_GetActorLocation(); yaw = p:K2_GetActorRotation().Yaw end)
    if not L then return end
    local y = math.rad(yaw)
    local D, UP = CFG.DRIVEIN_SKY_AWAY or 30000, CFG.DRIVEIN_SKY_UP or 12000
    local at = { X = L.X + math.cos(y) * D, Y = L.Y + math.sin(y) * D, Z = L.Z + UP }
    local res = {}
    pcall(function()
        local a = OK.getWorld():SpawnActor(StaticFindObject("/Script/Engine.StaticMeshActor"), at, { Pitch = 0, Yaw = 0, Roll = 0 })
        V.screen = a
        local c = a.StaticMeshComponent
        c:SetMobility(2)
        c:SetStaticMesh(asset("/Engine/BasicShapes/Plane.Plane"))
        c:SetCollisionEnabled(0)
        c:SetCastShadow(false)
        -- (the plane faces up: tipped to stand on its edge, turned to face him; 640 x 448 film)
        local s = CFG.DRIVEIN_SKY_SIZE or 300
        a:K2_SetActorLocationAndRotation(at, { Pitch = 0, Yaw = yaw + 90, Roll = 90 }, false, {}, true)
        a:SetActorScale3D({ X = s, Y = s * 448 / 640, Z = 1 })
        local base = asset(SKY_MAT)
        res[#res + 1] = "sky material " .. (base and "found" or "missing")
        local mid = nil
        pcall(function() mid = c:CreateDynamicMaterialInstance(0, base, FName("None")) end)
        if not valid(mid) then
            pcall(function()
                mid = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary"):CreateDynamicMaterialInstance(OK.getWorld(), base, FName("None"))
                state.setMat(c, 0, mid)
            end)
        end
        res[#res + 1] = "copy " .. (valid(mid) and "made" or "not made")
        local tex = asset(VIDEO)
        res[#res + 1] = "video texture " .. (tex and "found" or "missing")
        if valid(mid) and tex then
            local pn = "?"
            pcall(function() pn = StaticFindObject(SKY_MAT .. ":MaterialExpressionTextureSampleParameter2D_3").ParameterName:ToString() end)
            local okS, eS = pcall(function() mid:SetTextureParameterValue(FName(pn), tex) end)
            local back = nil
            pcall(function() back = mid:K2_GetTextureParameterValue(FName(pn)) end)
            res[#res + 1] = string.format("set %s: %s, reads back %s", pn, okS and "no error" or tostring(eS), valid(back) and (back == tex and "the video" or "something else") or "nothing")
            pcall(function() mid:SetScalarParameterValue(FName(StaticFindObject(SKY_MAT .. ":MaterialExpressionScalarParameter_0").ParameterName:ToString()), CFG.DRIVEIN_SKY_BRIGHT or 2) end)
        end
    end)
    log("Drive-in: sky screen %s %.0f m ahead, %.0f m up: %s", valid(V.screen) and "made" or "not made", (CFG.DRIVEIN_SKY_AWAY or 30000) / 100, (CFG.DRIVEIN_SKY_UP or 12000) / 100, table.concat(res, "; "))
end

OK.addTickJob("driveIn", 1.0, function()
    if not state.inLiveMap then return end
    if V.mode ~= "Off" then
        if not inRockwell() then
            if valid(V.beam) then drop("not in Rockwell") end
        elseif gamesOwn() then
            -- (night, or the mission: the game's own is there - ours goes)
            if valid(V.beam) then drop("the game's own projector is here") end
        elseif not valid(V.beam) then
            OK.runGame("driveInMake", make)
        end
        if valid(V.beam) and V.checkAt and os.clock() >= V.checkAt then
            V.checkAt = nil
            local pl, url = "?", "?"
            pcall(function()
                local mp = V.beam.MediaPlayer
                if not valid(mp) then mp = asset(PLAYER) end
                pl = tostring(mp:IsPlaying()); url = mp:GetUrl():ToString()
            end)
            log("Drive-in by day: the film playing %s (%s)", pl, url)
        end
    end
    if V.sky ~= "Off" and not valid(V.screen) and not V.skyTried then
        V.skyTried = true
        OK.runGame("driveInSky", makeSky)
    end
end)

state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "w_drivein", page = 4,
    label = "Drive-in film by day (Rockwell): the night's projector at the drive-in, this bright",
    options = LEVELS,
    get = function() return V.mode end,
    set = function(v)
        V.mode = v
        if v == "Off" then OK.runGame("driveInOff", function() drop("switched off") end)
        else OK.runGame("driveInBright", bright) end
        log("Trainer: drive-in by day %s", v)
    end }
state.trainerExtras[#state.trainerExtras + 1] = { key = "w_driveinsky", page = 4,
    label = "TEST  Drive-in film in the sky: a big screen up ahead of Player 1",
    options = SKY,
    get = function() return V.sky end,
    set = function(v)
        V.sky = v
        V.skyTried = false
        OK.runGame("driveInSkyOff", function() dropSky("switched") end)
        log("Trainer: drive-in film in the sky %s", v)
    end }

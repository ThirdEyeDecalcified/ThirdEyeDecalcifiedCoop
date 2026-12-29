--[[
  BOSS SHOTS (build 343) - the game's own boss projectiles for our modded enemies

  Keaton: "feel free to try using some of the boss projectiles for these things if it seems
  to make sense. not too crazy but more than just missiles and tommy gun fire." Each of our
  enemies gets one signature shot, borrowed from a boss (or a Majestic agent), fired with no
  shooter as all of ours are (a shooter that goes away crashed the game). Every class is loaded
  at the main menu, so it can be had on any map; each one's first shot says in the log whether
  it was there and flew. If one isn't loaded, the enemy's old shot goes instead.

    helicopter    every third missile is a salvo of three of Robo-Prez's SAMs
    bomber        every fourth bomb is the General's air strike (the boss AOE "Airforce")
    dragon        a head breathes Robo-Prez's firebomb at its target every 9 s
    Majestic      the Majestic agents' alien-tech rifle, a burst of 8 from its gun

  The TEST row "Boss shots, one of each" (Test run page) fires every boss projectile the mod
  knows, one every 4 s, from 20 m up onto a spot 25 m ahead of Player 1 - to see what each
  looks like and does on this map. CFG.BOSS_SHOTS = false: the old shots only.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid

local P = "/Game/Blueprints/Projectiles/"
local KINDS = {
    sam       = { P .. "BP_Projectile_SAM.BP_Projectile_SAM_C", "Robo-Prez's SAM (seeking missile)" },
    rpmissile = { P .. "BP_ProjectileMissile_Roboprez.BP_ProjectileMissile_Roboprez_C", "Robo-Prez's missile" },
    firebomb  = { P .. "BP_Projectile_BossAOE_Incendiary_RBP.BP_Projectile_BossAOE_Incendiary_RBP_C", "Robo-Prez's firebomb (boss AOE)" },
    airmines  = { P .. "BP_Projectile_RoboprezAirMineCarrier.BP_Projectile_RoboprezAirMineCarrier_C", "Robo-Prez's air-mine carrier" },
    airforce  = { P .. "BP_Projectile_BossAOE_Airforce.BP_Projectile_BossAOE_Airforce_C", "the General's air strike (boss AOE Airforce)" },
    navy      = { P .. "BP_Projectile_BossAOE_Navy.BP_Projectile_BossAOE_Navy_C", "the General's navy shell (boss AOE Navy)" },
    aoe       = { P .. "BP_Projectile_BossAOE_NotHoming.BP_Projectile_BossAOE_NotHoming_C", "boss AOE (not homing)" },
    exploder  = { P .. "BP_Projectile_BossAOE_ParticleExploder.BP_Projectile_BossAOE_ParticleExploder_C", "boss AOE particle exploder" },
    atomizer  = { P .. "BP_ProjectileBullet_AtomizerBeam.BP_ProjectileBullet_AtomizerBeam_C", "Silhouette's atomizer shot" },
    armquist  = { P .. "BP_ProjectileBullet_ArmquistMachineGun.BP_ProjectileBullet_ArmquistMachineGun_C", "Armquist's machine gun" },
    alienrifle= { P .. "BP_ProjectileBullet_MajesticAlienTechRifle.BP_ProjectileBullet_MajesticAlienTechRifle_C", "Majestic alien-tech rifle" },
    alienpistol={ P .. "BP_ProjectileBullet_MajesticAlienTechPistol.BP_ProjectileBullet_MajesticAlienTechPistol_C", "Majestic alien-tech pistol" },
    tesla     = { P .. "BP_Projectile_TeslaCoil.BP_Projectile_TeslaCoil_C", "the tesla coil turret's bolt" },
}
local ORDER = { "sam", "rpmissile", "firebomb", "airmines", "airforce", "navy", "aoe", "exploder", "atomizer", "armquist", "alienrifle", "alienpistol", "tesla" }
if state.bankAdd then for _, k in ipairs(ORDER) do pcall(state.bankAdd, KINDS[k][1]) end end

local told = {}
local function cls(kind)
    local k = KINDS[kind]
    if not k then return nil end
    local c = StaticFindObject(k[1])
    if not valid(c) then pcall(function() LoadAsset(k[1]) end); c = StaticFindObject(k[1]) end
    return valid(c) and c or nil
end
-- one boss shot: from, to; opts as fireProjectile's (homingTarget, ignore). Nil when it couldn't go.
function state.bossShot(kind, from, to, speed, opts)
    if CFG.BOSS_SHOTS == false or not state.fireProjectile then return nil end
    local c = cls(kind)
    if not c then
        if not told[kind] then told[kind] = true; log("Boss shots: %s isn't loaded (loads at the next main menu visit): the old shot instead", KINDS[kind] and KINDS[kind][2] or kind) end
        return nil
    end
    local ok, pr = pcall(state.fireProjectile, c, from, to, nil, speed, 0, opts)
    if not told[kind] then
        told[kind] = true
        log("Boss shots: first %s %s", KINDS[kind][2], (ok and pr) and "on its way" or ("couldn't be fired: " .. tostring(pr)))
    end
    if ok and pr then
        if opts and valid(opts.ignore) then pcall(function() pr:K2_GetRootComponent():IgnoreActorWhenMoving(opts.ignore, true) end) end
        if state.missileWarn then pcall(state.missileWarn, pr) end
        return pr
    end
    return nil
end

-- the test: one of each, from above onto a spot ahead of Player 1
local T = { on = "Off", i = 0, at = 0 }
OK.addTickJob("bossShotTest", 0.5, function()
    if T.on == "Off" or not state.inLiveMap then return end
    if os.clock() < T.at then return end
    T.at = os.clock() + 4
    local pc = (state.allPCs and state.allPCs() or {})[1]
    local p = pc and OK.getPawn(pc)
    if not valid(p) then return end
    local L, yaw = nil, 0
    pcall(function() L = p:K2_GetActorLocation(); yaw = p:K2_GetActorRotation().Yaw end)
    if not L then return end
    T.i = T.i % #ORDER + 1
    local kind = ORDER[T.i]
    local y = math.rad(yaw)
    local to = { X = L.X + math.cos(y) * 2500, Y = L.Y + math.sin(y) * 2500, Z = L.Z - 80 }
    local from = { X = to.X - math.cos(y) * 800, Y = to.Y - math.sin(y) * 800, Z = to.Z + 2000 }
    told[kind] = nil
    OK.runGame("bossShotTest", function()
        local pr = state.bossShot(kind, from, to, 2500, nil)
        log("Boss shots test %d of %d: %s - %s", T.i, #ORDER, KINDS[kind][2], pr and "fired" or "not fired")
    end)
end)
state.trainerExtras = state.trainerExtras or {}
state.trainerExtras[#state.trainerExtras + 1] = { key = "x_bossshots", page = 15,
    label = "TEST  Boss shots, one of each: every boss projectile in turn onto a spot 25 m ahead of Player 1",
    options = { "Off", "On" },
    get = function() return T.on end,
    set = function(v) T.on = v; T.i = 0; T.at = 0; log("Trainer: boss shots test %s", v) end }

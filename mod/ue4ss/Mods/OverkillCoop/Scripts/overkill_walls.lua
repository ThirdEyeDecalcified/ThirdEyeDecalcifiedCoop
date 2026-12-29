--[[
  WALLS (build 363): our vehicles stop at buildings

  Keaton (362): "they also can go through buildings and they should not. collision is needed."
  Each vehicle asks before it moves: state.wallXY(key, from, nx, ny, radius, ignore, up)
  gives back where it may go. One line trace (the world's fixed things only: buildings, walls,
  rocks) along the way it's going, at most ten a second for each vehicle, the answer kept in
  between. A wall in the way: it slides along it, never into it. 'up' lifts the trace off the
  ground (a tank's hull height), so the road itself isn't a wall.
  CFG.WALLS = false: off.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log, valid = OK.state, OK.CFG, OK.log, OK.valid

local seen = {}     -- key -> { at, nx, ny, d, said }
local NONE = { R = 0, G = 0, B = 0, A = 0 }
OK.onWorldChange(function() seen = {} end)

local function trace(a, b, ign)
    local hit, n, d = false, nil, nil
    pcall(function()
        local h = {}
        local ks = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary")
        local ok = ks:LineTraceSingleForObjects(OK.getWorld(), a, b, { 0 }, false, ign or {}, 0, h, true, NONE, NONE, 0)
        if ok then
            local hp, hn = h.ImpactPoint or h.Location, h.ImpactNormal or h.Normal
            if hp and type(hp.X) == "number" then
                hit = true
                d = math.sqrt((hp.X - a.X) ^ 2 + (hp.Y - a.Y) ^ 2)
                if hn and type(hn.X) == "number" then n = { X = hn.X, Y = hn.Y, Z = hn.Z } end
            end
        end
    end)
    return hit, n, d
end

function state.wallXY(key, from, nx, ny, radius, ign, up)
    if CFG.WALLS == false or not from then return nx, ny, false end
    local mx, my = nx - from.X, ny - from.Y
    local m = math.sqrt(mx * mx + my * my)
    if m < 0.5 then return nx, ny, false end
    local ux, uy = mx / m, my / m
    local now = os.clock()
    local s = seen[key]
    if not s or now >= s.at or (s.ux and ux * s.ux + uy * s.uy < 0.7) then
        s = s or {}
        seen[key] = s
        s.at = now + (CFG.WALLS_EVERY or 0.1)
        s.ux, s.uy = ux, uy
        local z = from.Z + (up or 0)
        local reach = (radius or 300) + math.max(m, 150)
        local hit, n, d = trace({ X = from.X, Y = from.Y, Z = z }, { X = from.X + ux * reach, Y = from.Y + uy * reach, Z = z }, ign)
        -- (a slope the trace lands on - ground rising ahead - isn't a wall: only steep faces)
        if hit and n and math.abs(n.Z) > 0.6 then hit = false end
        s.hit, s.n, s.d = hit, n, d
        if hit and not s.said then
            s.said = true
            log("Walls: %s stopped at a building (%.1f m ahead)", tostring(key), (d or 0) / 100)
        end
    end
    if not s.hit or (s.d or 0) > (radius or 300) + m then return nx, ny, false end
    -- slide along the wall: take away the part of the step that goes into it
    local n = s.n
    if n then
        local l = math.sqrt(n.X * n.X + n.Y * n.Y)
        if l > 0.01 then
            local wx, wy = n.X / l, n.Y / l
            local into = mx * wx + my * wy
            if into < 0 then
                mx, my = mx - wx * into, my - wy * into
                return from.X + mx, from.Y + my, true
            end
            return nx, ny, false
        end
    end
    return from.X, from.Y, true
end
log("Walls: ready")

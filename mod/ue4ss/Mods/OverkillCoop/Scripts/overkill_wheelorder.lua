--[[
  POWER WHEEL ORDER (build 353) - Keaton: "want to sort our extra powers on weapon wheel by what
  ones are most advanced in terms of complexity. and grouping things together."

  The power grid is put in groups, each from the simplest to the most advanced:
    mind (charm, fear, riots, taking bodies), the elements (ice, fire, lightning, blasts),
    telekinesis (PK and what's thrown), and getting about / help (blink, cloak, probe, saucer).
  Lock-on stays first. A power not in the list keeps its place after these, in its old order.
  Whoever has a power picked keeps the same power (picked by what it is, not where it was).
  CFG.WHEEL_SORT = false keeps the old order.
]]
local OK = OverkillCoop
if not OK then return end
local state, CFG, log = OK.state, OK.CFG, OK.log

local ORDER = {
    -- mind
    "Lock-on", "Free Love", "Free Fear", "Riot Hysteria", "Swap Places", "Psychic Tether", "Body Snatch", "Puppet",
    -- the elements
    "Cryokinesis", "Pyrokinesis", "Ball Lightning", "Mutant Shockwave", "Mass Pyro", "Kinetic Overload", "Overload Mutation",
    -- telekinesis
    "Psi-Barrage", "Super Baller Disc", "Black Hole PK", "Silhouette Spin",
    -- getting about and help
    "Blink", "Cloak & Deflector", "Abducto-Beam", "Furon Sentry Probe", "Call Saucer",
}
local rank = {}
for k, n in ipairs(ORDER) do rank[n] = k end

function state.wheelSort()
    if CFG.WHEEL_SORT == false then return end
    local P, POW = state.wheelP, state.wheelPOWERS
    if type(POW) ~= "table" or #POW == 0 then return end
    local picked = {}
    for slot, p in pairs(P or {}) do if p.power then picked[slot] = POW[p.power] end end
    local list = {}
    for k, e in ipairs(POW) do list[#list + 1] = { e = e, k = k, r = rank[e.name] or (1000 + k) } end
    table.sort(list, function(a, b) return a.r < b.r end)
    for k, x in ipairs(list) do POW[k] = x.e end
    for slot, e in pairs(picked) do
        for k, x in ipairs(POW) do if x == e then P[slot].power = k break end end
    end
    local names = {}
    for _, e in ipairs(POW) do names[#names + 1] = e.name end
    log("Power wheel: put in groups, simplest first: %s", table.concat(names, ", "))
end
pcall(state.wheelSort)
-- (once more after the guns and late powers are added at the first map)
OK.later(8, "wheelSort", function() pcall(state.wheelSort) end)

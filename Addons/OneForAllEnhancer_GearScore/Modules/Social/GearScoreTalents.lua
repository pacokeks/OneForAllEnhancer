-- Talents of other players for the Group Finder and player tooltips: inspected (PlayerTalents.lua) or sent by the
-- players themselves with their GearScore, as Gearscore Forever does: main tree and points per tree, "2:0/48/3".
local _, enhancer = ...
local FLT, GS = enhancer.OneForAll, enhancer.GearScore
if not (FLT and FLT.QoL and FLT.L and GS and GS.Finder) then return end

local Q, L = FLT.QoL, FLT.L
local CLASS_ID = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }
local known = {} -- [name] = { class ID, "0/48/3", time, true when told by the player }
local talents = {}
GS.Talents = talents

local function sharing() return Q.Get("playerTooltipTalents") and Q.Get("talentSharing") end

-- Keeps the talents of players whose score is known (GearScoreFinder.lua calls this at login).
function talents.restore(scores)
  local saved = OneForAllEnhancerDB.gearTalents
  if type(saved) == "table" then known = saved end
  OneForAllEnhancerDB.gearTalents = known
  for name, e in pairs(known) do
    if not scores[name] or type(e) ~= "table" or type(e[2]) ~= "string" or type(e[3]) ~= "number" then known[name] = nil end
  end
end

local function data(name)
  local e = name and known[name]
  local reader = enhancer.PlayerTalents
  if not (e and reader) then return end
  local a, b, c = e[2]:match("^(%d+)/(%d+)/(%d+)$")
  if a then return (reader.Summary(e[1], { tonumber(a), tonumber(b), tonumber(c) })), e[4] end
end

function talents.record(name, line)
  known[name] = { line.classID, table.concat(line.points, "/"), time() }
  if GS.Finder.refresh then GS.Finder.refresh() end
end

function talents.learn(name, class, points)
  local a, b, c = points:match("^(%d%d?)/(%d%d?)/(%d%d?)$")
  if not (sharing() and a and CLASS_ID[class]) or a + b + c == 0 then return end
  local old = known[name]
  if old and not old[4] and time() - old[3] < 86400 then return end
  known[name] = { CLASS_ID[class], points, time(), true }
  if GS.Finder.refresh then GS.Finder.refresh() end
end

-- Our own talents for the GearScore message; 0 and "" mean unknown.
function talents.wire()
  local own = sharing() and enhancer.PlayerTalents and enhancer.PlayerTalents.Own()
  if own and own.points[own.main] > 0 then return own.main, table.concat(own.points, "/") end
  return 0, ""
end

function talents.shared(name)
  local line, told = data(name)
  if line and told and sharing() then return line end
end

function talents.text(name)
  local line, told = data(name)
  if line and Q.Get("playerTooltipTalents") and (not told or sharing()) then
    return L[line.name] .. " " .. table.concat(line.points, "/")
  end
end

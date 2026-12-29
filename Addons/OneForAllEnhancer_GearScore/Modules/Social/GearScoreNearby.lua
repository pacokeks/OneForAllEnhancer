-- Inspects players nearby one by one out of combat, so the Group Finder knows more scores. GearScorePlayer.lua reads
-- the result. Only players with a unit can be inspected: target, focus, group and visible name plates.
local _, enhancer = ...
local FLT, GS = enhancer.OneForAll, enhancer.GearScore
if not (FLT and FLT.QoL and GS and GS.Finder and enhancer.TooltipInspect and C_Timer and C_Timer.NewTicker
    and CheckInteractDistance) then return end

local Q, finder = FLT.QoL, GS.Finder
local GAP, RETRY, FRESH = 4, 60, 3600 -- seconds between inspections, until a new try, until a known player is due again
local tried = {} -- [GUID] = time

local units = { "target", "focus" }
for i = 1, 4 do units[#units + 1] = "party" .. i end
for i = 1, 40 do units[#units + 1] = "raid" .. i end
for i = 1, 40 do units[#units + 1] = "nameplate" .. i end

local function plain(value)
  if not (issecretvalue and issecretvalue(value)) then return value end
end

local function due(unit, now)
  local guid = plain(UnitGUID(unit))
  if not guid or not plain(UnitIsPlayer(unit)) or plain(UnitIsUnit(unit, "player")) then return end
  if tried[guid] and now - tried[guid] < RETRY then return end
  local name = finder.unit(unit)
  if not name then return end
  local score, _, shared, age = finder.lookup(name)
  if score and not shared and age < FRESH then return end
  if plain(CheckInteractDistance(unit, 1)) then return guid end
end

C_Timer.NewTicker(GAP, function()
  if not Q.Get("gsNearby") or InCombatLockdown() or (InspectFrame and InspectFrame:IsShown()) then return end
  -- the player under the cursor is inspected by the tooltip
  local _, hovered = GameTooltip:GetUnit()
  if GameTooltip:IsShown() and plain(hovered) then return end
  local now = GetTime()
  for guid, at in pairs(tried) do if now - at >= RETRY then tried[guid] = nil end end
  for _, unit in ipairs(units) do
    local guid = due(unit, now)
    if guid then
      local wait = enhancer.TooltipInspect(unit, guid)
      if not wait then tried[guid], GS.nearbyUnit = now, unit end
      return
    end
  end
end)

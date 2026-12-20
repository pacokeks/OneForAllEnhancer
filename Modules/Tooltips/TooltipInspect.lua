local _, enhancer = ...
if not (enhancer.OneForAll and NotifyInspect and CanInspect and GetTime and hooksecurefunc) then return end

-- Both tooltip consumers share one budget, including the delay after manual inspections.
local nextRequest, current, attempts = 0, nil, 0
hooksecurefunc("NotifyInspect", function() nextRequest = GetTime() + 1.5 end)

function enhancer.TooltipInspect(unit, guid)
  local now = GetTime()
  if now < nextRequest then return nextRequest - now end
  if current ~= guid or now > nextRequest + 5 then current, attempts = guid, 0 end
  if attempts >= 3 then return end
  attempts = attempts + 1
  if InCombatLockdown() or (InspectFrame and InspectFrame:IsShown()) then return end
  local allowed = CanInspect(unit)
  if (not issecretvalue or not issecretvalue(allowed)) and allowed then
    local ok = pcall(NotifyInspect, unit)
    return nil, ok
  end
end

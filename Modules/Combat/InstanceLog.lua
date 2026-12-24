local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and LoggingCombat and IsInInstance and enhancer.OptionEvents) then return end
local owned
local function update()
  local inside, kind = IsInInstance()
  if FLT.QoL.Get("instanceLogging") and inside and (kind == "party" or kind == "raid") then
    if not LoggingCombat() then
      LoggingCombat(true)
      owned = LoggingCombat()
    end
  elseif owned then
    LoggingCombat(false)
    owned = nil
  end
end
enhancer.OptionEvents("instanceLogging", "PLAYER_ENTERING_WORLD ZONE_CHANGED_NEW_AREA", update, update)

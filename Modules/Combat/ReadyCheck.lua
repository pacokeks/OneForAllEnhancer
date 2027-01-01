local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and CreateFrame) then return end
function enhancer.WatchReady(callback,confirm)
  local f=CreateFrame("Frame")
  f:RegisterEvent("READY_CHECK")
  f:RegisterEvent("READY_CHECK_FINISHED")
  f:RegisterEvent("PLAYER_LEAVING_WORLD")
  if confirm then f:RegisterEvent("READY_CHECK_CONFIRM") end
  f:SetScript("OnEvent",callback)
end

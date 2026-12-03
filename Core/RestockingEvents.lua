local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local Q = FLT.QoL

-- Drives Modules\Merchant\Restocking.lua (loaded later, so it is looked up per event).
local lastBagUpdate

local events = CreateFrame("Frame")
events:RegisterEvent("MERCHANT_SHOW")
events:RegisterEvent("MERCHANT_CLOSED")
events:SetScript("OnEvent", function(_, event)
  local restocking = FLT.Restocking
  if event == "BAG_UPDATE" then
    lastBagUpdate = GetTime()
  elseif event == "MERCHANT_CLOSED" then
    events:UnregisterEvent("BAG_UPDATE")
    restocking.Close()
  else
    -- Let the release's junk-sale ticker finish updating bags before buying.
    lastBagUpdate = GetTime()
    events:RegisterEvent("BAG_UPDATE")
    restocking.Open(IsShiftKeyDown and IsShiftKeyDown(), function()
      return not Q.Get("sellJunk") or GetTime() - lastBagUpdate >= 0.5
    end)
  end
end)

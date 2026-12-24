local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CreateFrame) then return end
local Q = FLT.QoL

-- Each option owns its event subscriptions. Pass the current state on login and on changes.
function enhancer.OptionEvents(key, events, handle, apply)
  local frame = CreateFrame("Frame")
  local function sync()
    local on = Q.Get(key)
    frame:UnregisterAllEvents()
    if on then
      for event in events:gmatch("%S+") do frame:RegisterEvent(event) end
    end
    if apply then apply(on, frame) end
  end
  frame:RegisterEvent("PLAYER_LOGIN")
  frame:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_LOGIN" then sync()
    elseif Q.Get(key) then handle(self, event, ...) end
  end)
  Q.On(key, sync)
end

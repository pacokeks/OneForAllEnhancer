local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.WatchReady and CreateFrame and GetTime and UIParent) then return end

local timer, deadline, shown
local function stop()
  if timer then timer:Hide() end
  shown = nil
end
local function update()
  local left = math.ceil(deadline - GetTime())
  if left <= 0 then stop(); return end
  if left ~= shown then
    timer.label:SetText(FLT.L["Ready check: %d s"]:format(left))
    shown = left
  end
end
local function ready(_, event, _, seconds)
  stop()
  if event ~= "READY_CHECK" or (issecretvalue and issecretvalue(seconds)) or type(seconds) ~= "number" or seconds <= 0 then return end
  if not timer then
    timer = CreateFrame("Frame", nil, UIParent)
    timer:SetSize(240, 24)
    timer:SetPoint("CENTER", UIParent, "CENTER", 0, 130)
    timer.label = timer:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    timer.label:SetPoint("CENTER")
    timer:SetScript("OnUpdate", update)
  end
  deadline = GetTime()+seconds
  timer:Show()
  update()
end
enhancer.WatchReady(function(...)
  if FLT.QoL.Get("readyTimer") then ready(...) end
end)
FLT.QoL.On("readyTimer",stop)

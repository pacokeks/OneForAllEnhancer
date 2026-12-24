local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and RegisterStateDriver and UnregisterStateDriver and MouselookStart and MouselookStop) then return end
local Q = FLT.QoL
local driver, camera
local function release()
  camera:UnregisterEvent("GLOBAL_MOUSE_UP")
  if IsMouselooking() then MouselookStop() end
end
local function configure()
  local enemy, ally = Q.Get("guardEnemies"), Q.Get("guardAllies")
  if not (enemy or ally or driver) then return end
  if InCombatLockdown() then return end
  if not driver then
    driver = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    camera = CreateFrame("Button", "OneForAllEnhancerCamera", UIParent)
    camera:RegisterForClicks("AnyDown", "AnyUp")
    camera:SetScript("OnEvent", function(_, _, key) if key == "RightButton" then release() end end)
    camera:SetScript("OnClick", function(self, _, down)
      if down then
        self:RegisterEvent("GLOBAL_MOUSE_UP")
        MouselookStart()
      else release() end
    end)
    driver:SetAttribute("_onstate-camera", [[
      self:ClearBindings()
      if newstate == "turn" then self:SetBindingClick(true, "BUTTON2", "OneForAllEnhancerCamera") end
    ]])
    if SecureStateDriverManager then SecureStateDriverManager:RegisterEvent("UPDATE_MOUSEOVER_UNIT") end
  end
  UnregisterStateDriver(driver, "camera")
  ClearOverrideBindings(driver)
  if enemy or ally then
    local targets = enemy and "[@mouseover,harm,nodead]" or ""
    if ally then targets = targets .. "[@mouseover,party,combat][@mouseover,raid,combat]" end
    RegisterStateDriver(driver, "camera", targets .. "turn; select")
  end
end
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", configure)
Q.On("guardEnemies", configure)
Q.On("guardAllies", configure)

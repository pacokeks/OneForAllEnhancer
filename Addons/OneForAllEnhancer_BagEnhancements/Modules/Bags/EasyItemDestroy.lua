-- Easy item destroy: fills in the confirmation text of the destroy-item popup, so one click confirms.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.L and FLT.QoL and FLT.QoL.Get and FLT.QoL.On
    and CreateFrame and UIParent and C_Timer and C_Timer.After and StaticPopup_FindVisible
    and CursorHasItem and DeleteCursorItem and InCombatLockdown) then return end

local Q, L = FLT.QoL, FLT.L
local key = "easyItemDestroy"
local button, dialog
local hooked = {}

local function findDialog()
  return StaticPopup_FindVisible("DELETE_GOOD_ITEM")
      or StaticPopup_FindVisible("DELETE_GOOD_QUEST_ITEM")
end

local function hideButton()
  dialog = nil
  if button then button:Hide() end
end

local function showButton()
  if not (Q.Get(key) and CursorHasItem() and not InCombatLockdown()) then return end
  local popup = findDialog()
  if not popup then return end

  if not button then
    button = CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
    button:SetSize(240, 24)
    button:SetFrameStrata("FULLSCREEN_DIALOG")
    button:SetText(L["Destroy item"])
    button:SetScript("OnClick", function()
      if dialog and Q.Get(key) and not InCombatLockdown()
          and CursorHasItem() and findDialog() == dialog then
        hideButton()
        DeleteCursorItem()
      end
    end)
  end

  if not hooked[popup] then
    popup:HookScript("OnHide", function(self)
      if dialog == self then hideButton() end
    end)
    hooked[popup] = true
  end
  dialog = popup
  button:ClearAllPoints()
  button:SetPoint("TOP", popup, "BOTTOM", 0, -4)
  button:Show()
end

local events = CreateFrame("Frame")
events:RegisterEvent("DELETE_ITEM_CONFIRM")
events:SetScript("OnEvent", function()
  hideButton()
  -- Wait for Blizzard to finish opening the confirmation.
  if Q.Get(key) then C_Timer.After(0, showButton) end
end)
Q.On(key, function()
  if not Q.Get(key) then hideButton() end
end)

local _, enhancer = ...
local FLT = enhancer.OneForAll
if FLT and not FLT.QoL.Get("bookAlertDisableButton") then return end
if not (FLT and FLT.ShowNearbyBookAlert and FLT.SetNearbyAlertsEnabled) then return end

local disable
hooksecurefunc(FLT, "ShowNearbyBookAlert", function(_, book)
  local popup = OneForAllNearbyAlert
  local snooze = popup and popup.snoozeButton
  if not (book and snooze) then return end

  if not disable then
    -- Other alerts reuse this frame and hide the book snooze button.
    disable = CreateFrame("Button", nil, snooze, "UIPanelButtonTemplate")
    disable:SetPoint("LEFT", snooze, "RIGHT", 8, 0)
    if FLT.UI.SkinBlizzButton then FLT.UI.SkinBlizzButton(disable, 25) end
    disable:SetText(FLT.L["Turn off book alerts"])
    disable:SetSize(math.max(112, disable:GetFontString():GetStringWidth() + 20), 25)
    disable:SetScript("OnClick", function() FLT:SetNearbyAlertsEnabled(false) end)
  end
  local rowWidth = popup.mapButton:GetWidth() + popup.dismissButton:GetWidth() + snooze:GetWidth() + disable:GetWidth()
  -- The button row starts 82 pixels in, with 8-pixel gaps and 16 pixels of right padding.
  popup:SetWidth(math.max(popup:GetWidth(), 82 + rowWidth + 3 * 8 + 16))
end)

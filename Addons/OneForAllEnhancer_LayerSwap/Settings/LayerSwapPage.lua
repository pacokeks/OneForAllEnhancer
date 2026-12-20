-- Settings page of the Layer Swap sub-addon.
local _, enhancer = ...
local FLT, S = enhancer.OneForAll, enhancer.LayerSwap
if not (FLT and S) then return end
local L, Q = FLT.L, FLT.QoL

local Settings = enhancer.Settings
if not (S.Toggle and Settings and Settings.pages) then return end

function Settings.pages.layers(page)
  page:heading("Layer Swap")
  page:option("layerSwap", "Layer Swap", "Open with /layer or /ofalayer. Searches share your zone and rounded map position.")
  if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("LayerSwap") then
    page:row("Another layer swap addon is running. Disable it and reload.")
  end
  page:option("layerHost", "Host layer swaps", "Invite matching players while solo.", nil,
    "Players in your zone who search for another layer can join your group and move to your layer. Only while you are not in a group.")
  page:option("layerAccept", "Accept host invitations automatically", "During your search, joins the group of a host who invites you.")
  page:option("layerLeave", "Leave after a confirmed transfer", "Leaves the host's group once you are on the new layer.")
  page:option("layerNearby", "Nearby players on my layer", "Counts visible players only. Hidden nameplates can reduce the count.")
  page:option("layerLocked", "Lock the layer window", "The layer window can no longer be dragged.")
  local row = page:row("Layer Swap", "Open the window or put it back at its starting position.")
  local reset = FLT.UI.GoldButton(row, L["Reset position"], 128, 22)
  reset:SetPoint("RIGHT", -10, 0)
  reset:SetScript("OnClick", function() Q.Set("layerPosition", { 0, 0 }) end)
  local open = FLT.UI.GoldButton(row, L["Open"], 74, 22)
  open:SetPoint("RIGHT", reset, "LEFT", -6, 0)
  open:SetScript("OnClick", S.Toggle)
  page:macro("LayerSwap OFAE", "/layer", "Spell_Arcane_PortalStormWind")
  page:opacity("layerBgAlpha")
end

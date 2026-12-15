local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL

-- The "Rares (Enh.)" tab.
function Settings.pages.rares(page)
  page:heading("Rare Alerts")
  page:option("nearbyRareAlerts", "Nearby rare alerts", "Alerts when a rare creature, treasure chest or event is nearby, and shows them on the world map. Choose below what alerts you and how.")
  page:option("rareAlertNpcs", "Alert for rare creatures", "Alerts when a rare creature is nearby.", 16)
  page:option("rareAlertContainers", "Alert for treasure chests", "Alerts when a treasure chest is nearby. Chests you already opened stay silent.", 16)
  page:option("rareAlertEvents", "Alert for events", "Alerts when an event marker appears nearby.", 16)
  page:option("rareScanWorldMap", "Scan world map markers", "Also alerts for markers on the world map, not only on the minimap.", 16)
  page:option("rareAlertSound", "Alert sound", "Plays a sound with each alert.", 16)
  page:option("rareAlertMessages", "Raid warning and chat line", "Shows a raid-warning message and prints a chat line.", 16)
  page:option("rareAlertButton", "Alert button with model", "Shows a button with the rare's model. Click it to target the rare.", 16)
  page:option("rareAlertLoot", "Loot bar", "Shows the items it can drop below the button.", 16,
    "Hover an item for its tooltip, Shift-click to link it, Ctrl-click to preview it.")
  page:option("rareMapNpcs", "Rare creatures on the world map", "Shows where rare creatures spawn on the world map.", 16,
    "Hover an icon to see when you last saw or killed it. Left-click shows every spawn spot, right-click hides them, Ctrl+Alt+Left-click hides the icon.")
  page:option("rareMapContainers", "Treasure chests on the world map", "Shows where treasure chests are on the world map.", 16,
    "Hover a chest to see when you last opened it. Ctrl+Alt+Left-click hides the icon.")
  page:option("rareMapEvents", "Events on the world map", "Shows current event markers on the world map.", 16)
  if enhancer.RareMapPins then
    local hiddenRow = page:row("Hidden map icons", "Icons you hid with Ctrl+Alt+Left-click on the world map.", 16)
    local showHidden = UI.GoldButton(hiddenRow, L["Show hidden icons"], 150, 22, nil, 11)
    showHidden:SetPoint("RIGHT", -10, 0)
    local function refreshHidden() showHidden:SetEnabled(enhancer.RareMapPins.HiddenCount() > 0) end
    showHidden:SetScript("OnClick", function()
      enhancer.RareMapPins.ShowHidden()
      refreshHidden()
    end)
    page:addRefresher(refreshHidden)
  end
end

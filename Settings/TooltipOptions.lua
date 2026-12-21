local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and enhancer.Settings and FLT.QoL and FLT.UI) then return end
local Q, L, UI = FLT.QoL, FLT.L, FLT.UI
local function N(s) return s end

local function slider(page, key, title, low, high, tip)
  page:slider(page:row(title, nil, 16, tip), low, high, function() return Q.Get(key) end,
    function(value) Q.Set(key, value) end)
end

local function picker(page, key, title, choices, tip)
  local row = page:row(title, nil, 16, tip)
  local button = UI.GoldButton(row, "", 158, 22, nil, 11)
  page:shareHelp(row, button)
  button:SetPoint("RIGHT", -10, 0)
  local function refresh()
    for _, choice in ipairs(choices) do
      if choice.key == Q.Get(key) then button:SetLabel(choice.label .. "  ▾") end
    end
  end
  button:SetScript("OnClick", function(self)
    UI.OpenDropDown(self, choices, Q.Get(key), function(value) Q.Set(key, value); refresh() end, 158)
  end)
  page:addRefresher(refresh)
end

function enhancer.Settings.TooltipOptions(page)
  page:heading("Tooltip appearance")
  page:option("tipBorder", "Border by class or reaction", nil, nil, "Uses class colors for players and reaction colors for NPCs so you can spot hostile units.")
  page:option("tipQuality", "Equipment border by quality", nil, nil, "Only equippable items get a quality border. For example, rare gear gets a blue edge.")
  slider(page, "tipWidth", N"Border width (px)", 1, 5, N"Sets the thickness of both unit and equipment borders. Enable the corresponding border first.")
  page:option("tipTint", "Background by class or reaction", nil, nil, "Uses class colors for players and reaction colors for NPCs so you can spot hostile units.")
  slider(page, "tipIntensity", N"Tint intensity (%)", 5, 100, N"Higher values make the class or reaction tint stronger. Enable background coloring first.")
  page:option("tipName", "Class-coloured player names", nil, nil, "Identifies the player’s class on the name line. The icon and name color can be used together.")
  page:option("tipScale", "Custom tooltip scale", nil, nil, "At 100% the tooltip keeps its original size. Enable custom scale before adjusting this value.")
  slider(page, "tipScalePct", N"Tooltip size (%)", 50, 200, N"At 100% the tooltip keeps its original size. Enable custom scale before adjusting this value.")
  page:option("tipOpacity", "Custom tooltip opacity", nil, nil, "Changes the tooltip background only. At zero the text stays visible.")
  slider(page, "tipOpacityPct", N"Backdrop opacity (%)", 0, 100, N"Changes the tooltip background only. At zero the text stays visible.")
  page:option("tipPortrait", "Live 3D portrait", nil, nil, "Enable portraits first. Switch to 2D for a still image instead of the animated model.")
  page:option("tipFlat", "Use a 2D portrait", nil, 16, "Enable portraits first. Switch to 2D for a still image instead of the animated model.")
  page:option("tipNoPlayers", "Hide player portraits", nil, 16, "Applies to both 2D and 3D portraits. Hiding both groups leaves the tooltip without a portrait.")
  page:option("tipNoNPC", "Hide NPC portraits", nil, 16, "Applies to both 2D and 3D portraits. Hiding both groups leaves the tooltip without a portrait.")
  page:option("tipDock", "Custom portrait position", nil, 16, "Automatic uses the side with more room. Even a fixed side can switch near the screen edge.")
  picker(page, "tipSide", N"Portrait side", {
    { key = "auto", label = L["Automatic side"] }, { key = "left", label = LEFT or L["Left side"] }, { key = "right", label = RIGHT or L["Right side"] },
  }, N"Automatic uses the side with more room. Even a fixed side can switch near the screen edge.")
  page:option("tipResize", "Custom portrait size and zoom", nil, 16, "Enable custom portrait sizing to use the size and zoom sliders. Zoom affects only 3D portraits.")
  slider(page, "tipSize", N"Portrait size (%)", 50, 200, N"Enable custom portrait sizing to use the size and zoom sliders. Zoom affects only 3D portraits.")
  slider(page, "tipZoom", N"3D zoom (%)", 0, 100, N"Enable custom portrait sizing to use the size and zoom sliders. Zoom affects only 3D portraits.")
  page:heading("Player and NPC details")
  local function badgeEnabled() return Q.Get("tipFaction") end
  page:checkbox("Faction badge", nil, nil, badgeEnabled,
    function(value) Q.Set("tipFaction", value); page.refreshLayout() end, "Shows Alliance or Horde beside the player’s name. The badge has its own size independent of other icons.")
  local finishBadge = page:collapsible(badgeEnabled)
  page:slider(page:row(N"Faction badge size (px)", nil, nil, N"Shows Alliance or Horde beside the player’s name. The badge has its own size independent of other icons."), 8, 48, function() return Q.Get("tipFactionSize") end,
    function(value) Q.Set("tipFactionSize", value) end)
  finishBadge()
  page:option("tipClass", "Class icon by name", nil, nil, "Identifies the player’s class on the name line. The icon and name color can be used together.")
  page:option("tipPvP", "PvP flag indicator", nil, nil, "Adds a banner only while the player is flagged for PvP. Faction alone does not trigger it.")
  page:option("tipRank", "Guild rank in tooltips", nil, nil, "Adds the rank to the existing guild line or highlights your own guild in green. Both options can be combined.")
  page:option("tipGuild", "Highlight your guild", nil, nil, "Adds the rank to the existing guild line or highlights your own guild in green. Both options can be combined.")
  page:option("tipRole", "Assigned group role", nil, nil, "Shows the assigned tank, healer or damage role. No icon appears if no role is assigned.")
  page:option("tipRare", "Rare, elite and boss markers", nil, nil, "Places a symbol before the NPC name in the tooltip without marking the creature in the world.")
  page:option("tipStatus", "AFK and DND status", nil, nil, "Adds the current away or busy status in brackets after the player’s name.")
  page:option("tipTarget", "Mark the target line when targeted", nil, nil, "Adds a skull to the existing Target line when the unit you hover is targeting you.")
  page:option("tipIcons", "Custom tooltip icon size", nil, nil, "Overrides the usual 16 pixel icons. The faction badge keeps its separate size.")
  slider(page, "tipIconSize", N"Symbol size (px)", 12, 32, N"Overrides the usual 16 pixel icons. The faction badge keeps its separate size.")
  page:heading("Tooltip health and power")
  page:option("tipHealth", "Enhanced health bar", nil, nil, "Enable the health bar to show health as numbers, a percentage or both. Unavailable values stay hidden.")
  slider(page, "tipHealthHeight", N"Health height (px)", 6, 24, N"Below 12 pixels the text shrinks with the bar. Increase the height if the numbers are hard to read.")
  page:option("tipHealthText", "Current and maximum health", nil, 16, "Enable the health bar to show health as numbers, a percentage or both. Unavailable values stay hidden.")
  page:option("tipHealthPct", "Health percentage", nil, 16, "Enable the health bar to show health as numbers, a percentage or both. Unavailable values stay hidden.")
  page:option("tipHealthAlt", "Alternative health colour", nil, 16, "Enable alternative health colour to use class colours or a gradient from green at full health to red at low health.")
  picker(page, "tipHealthMode", N"Health colouring", {
    { key = "class", label = L["Class colour"] }, { key = "gradient", label = L["Health gradient"] },
  }, N"Enable alternative health colour to use class colours or a gradient from green at full health to red at low health.")
  page:option("tipPower", "Resource bar in tooltips", nil, nil, "Shows the unit’s current resource, such as mana or rage. Numbers and percentages can appear together.")
  slider(page, "tipPowerHeight", N"Resource height (px)", 6, 24, N"Below 12 pixels the text shrinks with the bar. Increase the height if the numbers are hard to read.")
  page:option("tipPowerText", "Current and maximum power", nil, 16, "Shows the unit’s current resource, such as mana or rage. Numbers and percentages can appear together.")
  page:option("tipPowerPct", "Resource percentage", nil, 16, "Shows the unit’s current resource, such as mana or rage. Numbers and percentages can appear together.")
  page:option("tipSmooth", "Smooth tooltip bars", nil, nil, "Smooths changes to health and resource bars. A longer transition makes them catch up more slowly.")
  slider(page, "tipDuration", N"Transition (ms)", 50, 500, N"Smooths changes to health and resource bars. A longer transition makes them catch up more slowly.")
end

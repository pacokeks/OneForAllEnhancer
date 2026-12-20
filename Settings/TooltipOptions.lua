local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and enhancer.Settings and FLT.QoL and FLT.UI) then return end
local Q, L, UI = FLT.QoL, FLT.L, FLT.UI
local function N(s) return s end

local function slider(page, key, title, low, high)
  page:slider(page:row(title, nil, 16), low, high, function() return Q.Get(key) end,
    function(value) Q.Set(key, value) end)
end

local function picker(page, key, title, choices)
  local button = UI.GoldButton(page:row(title, nil, 16), "", 158, 22, nil, 11)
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
  page:option("tipBorder", "Border by class or reaction")
  page:option("tipQuality", "Equipment border by quality")
  slider(page, "tipWidth", N"Border width (px)", 1, 5)
  page:option("tipTint", "Background by class or reaction")
  slider(page, "tipIntensity", N"Tint intensity (%)", 5, 100)
  page:option("tipName", "Class-coloured player names")
  page:option("tipScale", "Custom tooltip scale")
  slider(page, "tipScalePct", N"Tooltip size (%)", 50, 200)
  page:option("tipOpacity", "Custom tooltip opacity")
  slider(page, "tipOpacityPct", N"Backdrop opacity (%)", 0, 100)
  page:option("tipPortrait", "Live 3D portrait")
  page:option("tipFlat", "Use a 2D portrait", nil, 16)
  page:option("tipNoPlayers", "Hide player portraits", nil, 16)
  page:option("tipNoNPC", "Hide NPC portraits", nil, 16)
  page:option("tipDock", "Custom portrait position", nil, 16)
  picker(page, "tipSide", N"Portrait side", {
    { key = "auto", label = L["Automatic side"] }, { key = "left", label = LEFT or L["Left side"] }, { key = "right", label = RIGHT or L["Right side"] },
  })
  page:option("tipResize", "Custom portrait size and zoom", nil, 16)
  slider(page, "tipSize", N"Portrait size (%)", 50, 200)
  slider(page, "tipZoom", N"3D zoom (%)", 0, 100)
  page:heading("Player and NPC details")
  local function badgeEnabled() return Q.Get("tipFaction") end
  page:checkbox("Faction badge", nil, nil, badgeEnabled,
    function(value) Q.Set("tipFaction", value); page.refreshLayout() end)
  local finishBadge = page:collapsible(badgeEnabled)
  page:slider(page:row(N"Faction badge size (px)"), 8, 48, function() return Q.Get("tipFactionSize") end,
    function(value) Q.Set("tipFactionSize", value) end)
  finishBadge()
  page:option("tipClass", "Class icon by name")
  page:option("tipPvP", "PvP flag indicator")
  page:option("tipRank", "Guild rank in tooltips")
  page:option("tipGuild", "Highlight your guild")
  page:option("tipRole", "Assigned group role")
  page:option("tipRare", "Rare, elite and boss markers")
  page:option("tipStatus", "AFK and DND status")
  page:option("tipTarget", "Mark the target line when targeted")
  page:option("tipIcons", "Custom tooltip icon size")
  slider(page, "tipIconSize", N"Symbol size (px)", 12, 32)
  page:heading("Tooltip health and power")
  page:option("tipHealth", "Enhanced health bar")
  slider(page, "tipHealthHeight", N"Health height (px)", 6, 24)
  page:option("tipHealthText", "Current and maximum health", nil, 16)
  page:option("tipHealthPct", "Health percentage", nil, 16)
  page:option("tipHealthAlt", "Alternative health colour", nil, 16)
  picker(page, "tipHealthMode", N"Health colouring", {
    { key = "class", label = L["Class colour"] }, { key = "gradient", label = L["Health gradient"] },
  })
  page:option("tipPower", "Resource bar in tooltips")
  slider(page, "tipPowerHeight", N"Resource height (px)", 6, 24)
  page:option("tipPowerText", "Current and maximum power", nil, 16)
  page:option("tipPowerPct", "Resource percentage", nil, 16)
  page:option("tipSmooth", "Smooth tooltip bars")
  slider(page, "tipDuration", N"Transition (ms)", 50, 500)
end

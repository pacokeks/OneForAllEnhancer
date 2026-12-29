-- Settings page of the GearScore sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and FLT.QoL and Settings and enhancer.GearScore) then return end

-- The "GearScore (Enh.)" tab.
function Settings.pages.gearscore(page)
  page:heading("GearScore")
  page:option("gearScoreTooltip", "Show in item tooltips", "Adds the item level and GearScore to the tooltip of every piece of gear.")
  page:option("gsItemLayout", "Alternative item design", nil, 16, "The compact layout puts GearScore on the left and item level on the right. You can hide either value independently.")
  page:option("gsItemHideScore", "Hide item GearScore", nil, 16, "The compact layout puts GearScore on the left and item level on the right. You can hide either value independently.")
  page:option("gsItemHideLevel", "Hide item level", nil, 16, "The compact layout puts GearScore on the left and item level on the right. You can hide either value independently.")
  page:option("gsItemCompare", "Compare GearScore with equipped slots", nil, 16, "Compares the hovered item with equipped gear for each compatible slot, including both ring slots.")
  page:option("gearScorePlayerTooltip", "Show in player tooltips", "Shows the GearScore and average item level of players you point at. Other players are inspected for this when they are close enough.")
  page:option("gsPlayerLayout", "Alternative player design", nil, 16, "Splits the two player values into separate lines with icons. Each value can be hidden without changing item tooltips.")
  page:option("gsPlayerHideScore", "Hide player GearScore", nil, 16, "Splits the two player values into separate lines with icons. Each value can be hidden without changing item tooltips.")
  page:option("gsPlayerHideLevel", "Hide average item level", nil, 16, "Splits the two player values into separate lines with icons. Each value can be hidden without changing item tooltips.")
  page:option("gsCompare", "Compare player GearScore", nil, 16, "Compares the other player with your equipment. A positive difference means their value is higher.")
  page:option("gsLevelCompare", "Compare average item level", nil, 16, "Compares the other player with your equipment. A positive difference means their value is higher.")
  page:option("gsMissing", "Show missing permanent enchants", nil, 16, "Lists slots missing a permanent enchant when equipment data is available.")
  page:option("gsProgress", "Show inspection progress", nil, 16, "Shows when inspection is pending. Stay close to the player until their equipment data arrives.")
  page:option("gsCached", "Mark cached equipment data", nil, 16, "Marks previously saved inspection results so you can tell when gear may have changed.")
  page:option("gsGroupFinder", "Show in Group Finder", "Shows known scores and asks compatible leaders for theirs on hover.")
  page:option("gsSharing", "Share GearScore", "Share with groups and answer score requests.", nil, "Sends your name, character ID, class, GearScore and average item level to compatible group members and players who request it. Turn off to stop sending and receiving scores and requesting them on hover.")
  local Q = FLT.QoL
  local function slotsEnabled() return Q.Get("gearScoreSlots") end
  page:checkbox("Show on character slots", "Shows the GearScore (top) and item level (bottom) on each equipped item in the character window.", nil,
    slotsEnabled, function(value) Q.Set("gearScoreSlots", value); page.refreshLayout() end)
  local finishSlots = page:collapsible(slotsEnabled)
  page:option("gsSlotLevel", "Show item level", nil, nil, "On each equipped item, GearScore appears at the top and item level at the bottom.")
  page:option("gsSlotScore", "Show GearScore", nil, nil, "On each equipped item, GearScore appears at the top and item level at the bottom.")
  finishSlots()
  local function totalEnabled() return Q.Get("gearScoreTotal") end
  page:checkbox("Show total in character window", "Shows your GearScore and average item level next to the main hand slot.", nil,
    totalEnabled, function(value) Q.Set("gearScoreTotal", value); page.refreshLayout() end)
  local finishTotal = page:collapsible(totalEnabled)
  page:option("gsTotalLevel", "Show average item level", nil, nil, "Shows the character total or average beside the main hand slot, separately from individual items.")
  page:option("gsTotalScore", "Show GearScore", nil, nil, "Shows the character total or average beside the main hand slot, separately from individual items.")
  finishTotal()
  page:option("gearScoreEnchants", "Show enchants on character slots", "Shows the enchant of each equipped item next to its slot in the character window.")

  page:checkbox("Show in inspect window", "Shows equipment details when you inspect another player.", nil, function() return Q.Get("gsInspect") end,
    function(value) Q.Set("gsInspect", value); page.refreshLayout() end)
  local finishInspect = page:collapsible(function() return Q.Get("gsInspect") end)
  page:checkbox("Show on character slots", nil, 0, function() return Q.Get("gsInspectSlots") end,
    function(value) Q.Set("gsInspectSlots", value); page.refreshLayout() end, "On each equipped item, GearScore appears at the top and item level at the bottom.")
  finishInspect()
  local finishInspectSlots = page:collapsible(function() return Q.Get("gsInspect") and Q.Get("gsInspectSlots") end)
  page:option("gsInspectSlotLevel", "Show item level", nil, 16, "On each equipped item, GearScore appears at the top and item level at the bottom.")
  page:option("gsInspectSlotScore", "Show GearScore", nil, 16, "On each equipped item, GearScore appears at the top and item level at the bottom.")
  finishInspectSlots()
  local finishInspectSummary = page:collapsible(function() return Q.Get("gsInspect") end)
  page:checkbox("Show totals", nil, 0, function() return Q.Get("gsInspectTotal") end,
    function(value) Q.Set("gsInspectTotal", value); page.refreshLayout() end, "Shows the character total or average beside the main hand slot, separately from individual items.")
  finishInspectSummary()
  local finishInspectTotal = page:collapsible(function() return Q.Get("gsInspect") and Q.Get("gsInspectTotal") end)
  page:option("gsInspectTotalLevel", "Show average item level", nil, 16, "Shows the character total or average beside the main hand slot, separately from individual items.")
  page:option("gsInspectTotalScore", "Show GearScore", nil, 16, "Shows the character total or average beside the main hand slot, separately from individual items.")
  finishInspectTotal()
  local finishInspectEnchants = page:collapsible(function() return Q.Get("gsInspect") end)
  page:option("gsInspectEnchants", "Show enchants on character slots", "Shows permanent enchants beside equipped items.")
  finishInspectEnchants()
end

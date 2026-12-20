-- Settings page of the GearScore sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and FLT.QoL and Settings and enhancer.GearScore) then return end

-- The "GearScore (Enh.)" tab.
function Settings.pages.gearscore(page)
  page:heading("GearScore")
  page:option("gearScoreTooltip", "Show in item tooltips", "Adds the item level and GearScore to the tooltip of every piece of gear.")
  page:option("gsItemLayout", "Alternative item design", nil, 16)
  page:option("gsItemHideScore", "Hide item GearScore", nil, 16)
  page:option("gsItemHideLevel", "Hide item level", nil, 16)
  page:option("gsItemCompare", "Compare GearScore with equipped slots", nil, 16)
  page:option("gearScorePlayerTooltip", "Show in player tooltips", "Shows the GearScore and average item level of players you point at. Other players are inspected for this when they are close enough.")
  page:option("gsPlayerLayout", "Alternative player design", nil, 16)
  page:option("gsPlayerHideScore", "Hide player GearScore", nil, 16)
  page:option("gsPlayerHideLevel", "Hide average item level", nil, 16)
  page:option("gsCompare", "Compare player GearScore", nil, 16)
  page:option("gsLevelCompare", "Compare average item level", nil, 16)
  page:option("gsMissing", "Show missing permanent enchants", nil, 16)
  page:option("gsProgress", "Show inspection progress", nil, 16)
  page:option("gsCached", "Mark cached equipment data", nil, 16)
  local Q = FLT.QoL
  local function slotsEnabled() return Q.Get("gearScoreSlots") end
  page:checkbox("Show on character slots", "Shows the GearScore (top) and item level (bottom) on each equipped item in the character window.", nil,
    slotsEnabled, function(value) Q.Set("gearScoreSlots", value); page.refreshLayout() end)
  local finishSlots = page:collapsible(slotsEnabled)
  page:option("gsSlotLevel", "Show item level")
  page:option("gsSlotScore", "Show GearScore")
  finishSlots()
  local function totalEnabled() return Q.Get("gearScoreTotal") end
  page:checkbox("Show total in character window", "Shows your GearScore and average item level next to the main hand slot.", nil,
    totalEnabled, function(value) Q.Set("gearScoreTotal", value); page.refreshLayout() end)
  local finishTotal = page:collapsible(totalEnabled)
  page:option("gsTotalLevel", "Show average item level")
  page:option("gsTotalScore", "Show GearScore")
  finishTotal()
  page:option("gearScoreEnchants", "Show enchants on character slots", "Shows the enchant of each equipped item next to its slot in the character window.")
end

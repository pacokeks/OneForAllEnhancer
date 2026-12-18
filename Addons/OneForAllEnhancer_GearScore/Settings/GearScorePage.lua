-- Settings page of the GearScore sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings and enhancer.GearScore) then return end

-- The "GearScore (Enh.)" tab.
function Settings.pages.gearscore(page)
  page:heading("GearScore")
  page:option("gearScoreTooltip", "Show in item tooltips", "Adds the item level and GearScore to the tooltip of every piece of gear.")
  page:option("gearScorePlayerTooltip", "Show in player tooltips", "Shows the GearScore and average item level of players you point at. Other players are inspected for this when they are close enough.")
  page:option("gearScoreSlots", "Show on character slots", "Shows the GearScore (top) and item level (bottom) on each equipped item in the character window.")
  page:option("gearScoreTotal", "Show total in character window", "Shows your GearScore and average item level next to the main hand slot.")
  page:option("gearScoreEnchants", "Show enchants on character slots", "Shows the enchant of each equipped item next to its slot in the character window.")
end

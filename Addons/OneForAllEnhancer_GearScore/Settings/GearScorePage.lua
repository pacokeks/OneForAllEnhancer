-- Settings page of the GearScore sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and FLT.QoL and Settings and enhancer.GearScore) then return end

-- The "GearScore (Enh.)" tab.
function Settings.pages.gearscore(page)
  page:heading("GearScore")
  page:option("gsGroupEnchants","Group enchants","Inspected gear only. Age in seconds.")
  if enhancer.GearScore.GroupEnchants then
    Settings.Report(page,"gsGroupEnchants","Missing enchants",enhancer.GearScore.GroupEnchants)
  end
  page:option("gsEnchanted", "Count enchants in GearScore", "Adds 5% for each enchanted item.", nil, "Applies to every GearScore you see: items, character and inspect window, player tooltips, comparisons and inspected players in the Group Finder. A new item without an enchant looks weaker next to your enchanted one. Scores other players sent you stay as received, and you still share your normal score.")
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
  page:option("gsGroupFinder", "Show in Group Finder", "Shows known scores and asks listed leaders for theirs.")
  page:option("gsSharing", "Share GearScore", "Share with group and guild, answer score requests.", nil, "Sends your name, character ID, class, GearScore and average item level to compatible group and guild members and players who request it. Turn off to stop sending and receiving scores and requesting them.")
  page:option("gsRelay", "Exchange known scores", "Swaps scores of other players with Enhancer users.", 16, "Asks Enhancer users in your guild and group about players without a score in the Group Finder, and answers with scores you know. Such scores are marked as shared, and your own recent inspections take priority. Requires Share GearScore.")
  page:option("gsTaco", "Sync with TacoTip Extras", "Exchanges scores with TacoTip Extras users.", 16, "Sends your name, character ID, class, level, GearScore, average item level and, on request, the item numbers of your gear to TacoTip Extras users in your guild, group and the hidden chat channel ttgssync, which reaches the whole realm, and receives the scores they know. The Enhancer joins this channel. These scores count 5% more for each enchanted item. ~ marks them in the Group Finder until the player's gear is known and the normal score can be worked out. Requires Share GearScore.")
  page:option("gsNearby", "Inspect nearby players", "Fills the Group Finder with scores outside combat.", nil, "Inspects your target, focus, group and visible name plates one by one while you are out of combat and close enough. Known players are checked again after an hour. Turn off to only inspect players you point at.")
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

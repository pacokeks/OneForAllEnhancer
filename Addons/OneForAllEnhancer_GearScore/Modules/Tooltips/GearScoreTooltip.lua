-- Item level and GearScore at the bottom of every gear tooltip.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local GS = enhancer.GearScore
local itemType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
if not (GS and FLT and FLT.QoL and FLT.L and FLT.IsSecret and ITEM_LEVEL and itemType
    and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then return end

local Q, L = FLT.QoL, FLT.L

TooltipDataProcessor.AddTooltipPostCall(itemType, function(tooltip)
  if not Q.Get("gearScoreTooltip") or not tooltip.GetItem or tooltip:IsForbidden() then return end
  local _, link = tooltip:GetItem()
  if not link or FLT.IsSecret(link) then return end
  local score, level, quality = GS.Item(link)
  if not score then return end
  local c = ITEM_QUALITY_COLORS[quality] or ITEM_QUALITY_COLORS[1]
  tooltip:AddLine(ITEM_LEVEL:format(level), 1, 0.82, 0)
  tooltip:AddLine(L["GearScore: %d"]:format(score), c.r, c.g, c.b)
end)

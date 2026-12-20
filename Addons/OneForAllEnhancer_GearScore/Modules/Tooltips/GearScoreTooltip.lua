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
  if FLT.IsSecret(link) or not link then return end
  local score, level, quality, loc = GS.Item(link)
  if not score then return end
  local c = ITEM_QUALITY_COLORS[quality] or ITEM_QUALITY_COLORS[1]
  local levelOn, scoreOn = not Q.Get("gsItemHideLevel"), not Q.Get("gsItemHideScore")
  if Q.Get("gsItemLayout") and (levelOn or scoreOn) then
    local left = scoreOn and L["GearScore: %d"]:format(score) or ""
    local right = levelOn and L["iLvl"] .. " " .. level or ""
    tooltip:AddDoubleLine(left, right, c.r, c.g, c.b, 1, 0.82, 0)
  else
    if levelOn then tooltip:AddLine(ITEM_LEVEL:format(level), 1, 0.82, 0) end
    if scoreOn then tooltip:AddLine(L["GearScore: %d"]:format(score), c.r, c.g, c.b) end
  end
  if Q.Get("gsItemCompare") then
    for _, row in ipairs(GS.Comparisons(link, loc) or {}) do
      tooltip:AddDoubleLine(L["GearScore"] .. " · " .. row[1], row[2], 1, 0.82, 0, 1, 1, 1)
    end
  end
end)

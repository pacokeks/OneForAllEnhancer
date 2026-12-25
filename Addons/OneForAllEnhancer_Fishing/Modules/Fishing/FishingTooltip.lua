-- Fishing lines in tooltips: on a fish you caught (how often, best zones, auction price, stock) and on the Fishing spell
-- (skill, cast key, this zone's casts, catches and most common fish).
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
local types = Enum and Enum.TooltipDataType
if not (F and F.ZonesOf and F.Value and F.Skill and types and types.Item and types.Spell and FLT.IsSecret
    and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then return end
local L, Q = FLT.L, FLT.QoL
local AQUA = { 0.2, 0.8, 1 }

local function percent(share) return ("%d %%"):format(math.floor(share * 100 + 0.5)) end

local function header(tooltip)
  tooltip:AddLine(" ")
  tooltip:AddLine(L["Fishing"], AQUA[1], AQUA[2], AQUA[3])
end

local function itemLines(tooltip, id)
  local caught = F.Store().fish[id]
  local lure = false
  for _, entry in ipairs(F.LURES) do if entry[1] == id then lure = true end end
  local showItem = Q.Get("fishingTooltipItem") and caught
  local showPrice = Q.Get("fishingTooltipPrices") and (caught or lure) and F.AuctionPrice(id)
  local showStock = Q.Get("fishingTooltipStock") and (caught or lure)
  if not (showItem or showPrice or showStock) then return end
  header(tooltip)
  if showItem then
    tooltip:AddDoubleLine(L["Caught"], L["%d times, %d in all"]:format(caught.catches, caught.qty), 1, 1, 1, 1, 1, 1)
    for i, zone in ipairs(F.ZonesOf(id)) do
      if i > 3 then break end
      tooltip:AddDoubleLine("   " .. zone.name, percent(zone.share), 0.75, 0.75, 0.75, 0.75, 0.75, 0.75)
    end
  end
  if showPrice then
    tooltip:AddDoubleLine(L["Auction"], F.Money(showPrice), 1, 1, 1, 1, 1, 1)
    local history = F.PriceHistory(id)
    if #history > 1 then
      local sum = 0
      for _, day in ipairs(history) do sum = sum + day[2] end
      tooltip:AddDoubleLine(L["Average of %d days"]:format(#history), F.Money(sum / #history), 0.75, 0.75, 0.75, 0.75, 0.75, 0.75)
    end
  end
  if showStock then
    local bags, all = F.Stock(id)
    tooltip:AddDoubleLine(L["In bags / with bank"], ("%d / %d"):format(bags, all), 1, 1, 1, 1, 1, 1)
  end
end

local function spellLines(tooltip)
  header(tooltip)
  local rank, max, bonus = F.Skill()
  if rank then
    tooltip:AddDoubleLine(L["Skill"], ("%d / %d"):format(rank, max) .. (bonus > 0 and " +" .. bonus or ""), 1, 1, 1, 1, 1, 1)
  end
  local key = F.Key and F.Key()
  if key then tooltip:AddDoubleLine(L["Fishing key"], key, 1, 1, 1, 1, 1, 1) end
  local id, name = F.Zone()
  local zone = F.Store().zones[id]
  if not (zone and zone.casts > 0) then
    tooltip:AddLine(L["Nothing caught in %s yet."]:format(name), 0.75, 0.75, 0.75)
    return
  end
  tooltip:AddDoubleLine(name, L["%d casts, %d catches (%s)"]:format(zone.casts, zone.catches, percent(zone.catches / zone.casts)),
    1, 1, 1, 1, 1, 1)
  if (zone.escaped or 0) + (zone.empty or 0) > 0 then
    tooltip:AddDoubleLine(L["Escaped / nothing hooked"], ("%d / %d"):format(zone.escaped or 0, zone.empty or 0), 1, 1, 1, 1, 1, 1)
  end
  for i, fish in ipairs(F.FishOf(zone)) do
    if i > 4 then break end
    tooltip:AddDoubleLine("   " .. F.ItemName(fish.id), percent(fish.qty / math.max(1, zone.catches)), 0.75, 0.75, 0.75, 0.75, 0.75, 0.75)
  end
end

TooltipDataProcessor.AddTooltipPostCall(types.Item, function(tooltip)
  if not Q.Get("fishing") or not tooltip.GetItem or tooltip:IsForbidden() then return end
  local _, link = tooltip:GetItem()
  if not link or FLT.IsSecret(link) then return end
  local id = tonumber(link:match("item:(%d+)"))
  if id then itemLines(tooltip, id) end
end)

TooltipDataProcessor.AddTooltipPostCall(types.Spell, function(tooltip, data)
  if not (Q.Get("fishing") and Q.Get("fishingTooltipSpell")) or tooltip:IsForbidden() then return end
  local id = data and data.id
  if id and not FLT.IsSecret(id) and F.IsFishingSpell(id) then spellLines(tooltip) end
end)

-- Fishing journal, the lists: fish (caught first, then what can still be caught), zones, lures and fishing gear, each
-- entry with its numbers, value and stock. FishingJournalView.lua draws them. What can be caught comes from OneForAll's
-- reagent data (items with fishing zones, FLT.REAGENT_SOURCES[id].f) and its fishing guide.
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
if not (F and F.ZonesOf and F.Value and F.Stock and C_Item) then return end
local Q = FLT.QoL
local GetItemInfo = C_Item.GetItemInfo or GetItemInfo

-- Fishing poles, hats and boots with a fishing bonus (Classic and WoW Forever item IDs); the bonus is read from the item tooltip.
F.GEAR = { 19970, 19022, 6367, 6366, 6365, 12225, 6256, 285094, 19972, 7996, 259846, 19969, 276274, 19979 }

local function quality(id)
  return (C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(id)) or (GetItemInfo and select(3, GetItemInfo(id)))
end
F.Quality = quality

-- Items that can be fished, by OneForAll's data: { [itemID] = "zone, zone" or true }.
local catalogue
function F.Catalogue()
  if catalogue then return catalogue end
  catalogue = {}
  for id, source in pairs(FLT.REAGENT_SOURCES or {}) do
    if type(source) == "table" and source.f then catalogue[id] = source.f end
  end
  local guide = FLT.GATHER_GUIDE and FLT.GATHER_GUIDE.Fishing
  for _, step in ipairs(guide and guide.steps or {}) do
    for _, id in ipairs(step.items or {}) do catalogue[id] = catalogue[id] or true end
  end
  return catalogue
end

-- Fishing skill bonus written in an item's tooltip ("+25 Fishing"), or nil.
local bonusCache = {}
function F.Bonus(id)
  for _, lure in ipairs(F.LURES) do if lure[1] == id then return lure[2] end end
  if bonusCache[id] ~= nil then return bonusCache[id] or nil end
  local data = C_TooltipInfo and C_TooltipInfo.GetItemByID and C_TooltipInfo.GetItemByID(id)
  local skill = F.SpellName()
  if not (data and data.lines and skill) then return nil end
  for _, line in ipairs(data.lines) do
    local text = line.leftText
    if type(text) == "string" and not FLT.IsSecret(text) and text:find(skill, 1, true) then
      local bonus = tonumber(text:match("%+(%d+)"))
      if bonus then bonusCache[id] = bonus return bonus end
    end
  end
  bonusCache[id] = false
end

local function matches(name, search) return search == "" or name:lower():find(search, 1, true) ~= nil end

local SORTS = {
  count = function(a, b) return a.qty > b.qty end,
  value = function(a, b) return (a.value or 0) > (b.value or 0) end,
  last = function(a, b) return (a.last or 0) > (b.last or 0) end,
}

-- Fish: caught ones first (by the chosen sort, then name), then the ones not caught yet (by name).
function F.JournalFish(search)
  search = (search or ""):lower()
  local store, list, seen = F.Store(), {}, {}
  local function add(id, caught)
    if seen[id] then return end
    seen[id] = true
    local name = F.ItemName(id)
    if not Q.Get("fishingJournalJunk") and quality(id) == 0 then return end
    if not matches(name, search) then return end
    list[#list + 1] = { kind = "fish", id = id, name = name, caught = caught, qty = caught and caught.qty or 0,
      last = caught and caught.last, value = F.Value(id), where = F.Catalogue()[id] }
  end
  for id, caught in pairs(store.fish) do add(id, caught) end
  if Q.Get("fishingJournalMissing") then
    for id in pairs(F.Catalogue()) do add(id, nil) end
  end
  local by = SORTS[Q.Get("fishingJournalSort")]
  table.sort(list, function(a, b)
    if (a.caught ~= nil) ~= (b.caught ~= nil) then return a.caught ~= nil end
    if a.caught and by and by(a, b) ~= by(b, a) then return by(a, b) end
    return a.name < b.name
  end)
  return list
end

-- Zones, most catches first.
function F.JournalZones(search)
  search = (search or ""):lower()
  local list = {}
  for id, zone in pairs(F.Store().zones) do
    if zone.casts > 0 and matches(zone.name, search) then
      list[#list + 1] = { kind = "zone", id = id, name = zone.name, zone = zone, qty = zone.catches }
    end
  end
  table.sort(list, function(a, b) if a.qty ~= b.qty then return a.qty > b.qty end return a.name < b.name end)
  return list
end

local function items(kind, ids, search, uses)
  search = (search or ""):lower()
  local list = {}
  for _, id in ipairs(ids) do
    local name = F.ItemName(id)
    if matches(name, search) then
      local bags, all = F.Stock(id)
      local worn = false
      for _, slot in ipairs({ F.MAIN, F.HEAD, F.HANDS, F.FEET }) do worn = worn or F.Worn(slot) == id end
      list[#list + 1] = { kind = kind, id = id, name = name, bonus = F.Bonus(id), bags = bags, all = all, worn = worn,
        uses = uses and uses[id] or 0, value = F.AuctionPrice(id), qty = all }
    end
  end
  -- strongest first; what you have before what you do not
  table.sort(list, function(a, b)
    local ha, hb = a.all > 0 or a.worn, b.all > 0 or b.worn
    if ha ~= hb then return ha end
    if (a.bonus or 0) ~= (b.bonus or 0) then return (a.bonus or 0) > (b.bonus or 0) end
    return a.name < b.name
  end)
  return list
end

function F.JournalLures(search)
  local ids = {}
  for _, lure in ipairs(F.LURES) do ids[#ids + 1] = lure[1] end
  return items("lure", ids, search, F.Store().lures)
end

-- Fishing gear: the known list plus whatever you remembered as fishing gear.
function F.JournalGear(search)
  local ids, seen = {}, {}
  for _, id in ipairs(F.GEAR) do ids[#ids + 1] = id; seen[id] = true end
  for _, id in pairs(F.Char().gear) do if not seen[id] then ids[#ids + 1] = id; seen[id] = true end end
  return items("gear", ids, search)
end

-- Sessions, newest first: the running one, then the finished ones.
function F.JournalSessions(search)
  search = (search or ""):lower()
  local store, list = F.Store(), {}
  local function add(period)
    local name = date("%d.%m.%Y  %H:%M", period.t0)
    if period.catches > 0 and matches(name, search) then
      list[#list + 1] = { kind = "session", id = period.t0, name = name, period = period, qty = period.catches }
    end
  end
  if store.session then add(store.session) end
  for _, period in ipairs(store.sessions) do add(period) end
  return list
end

-- Totals for the journal's head line.
function F.JournalTotals()
  local store = F.Store()
  local kinds, items, value, casts, catches = 0, 0, 0, 0, 0
  for id, entry in pairs(store.fish) do
    kinds, items = kinds + 1, items + entry.qty
    value = value + (F.Value(id) or 0) * entry.qty
  end
  for _, zone in pairs(store.zones) do casts, catches = casts + zone.casts, catches + zone.catches end
  return { kinds = kinds, items = items, value = value, casts = casts, catches = catches }
end

-- Bagnon sorting: sorts the player's bags and bank in Blizzard's order, leaving locked slots alone.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.QoL.Get and FLT.QoL.On) then return end

local Q = FLT.QoL
local addon
local active = false
local nativeSort = {}
local reagentFamily = 0x80000 -- Bagnon's family for the reagent bag.
local function N(s) return s end
local groups = {
  { "hearthstone", N"Hearthstone" },
  { "consumables", N"Consumables" },
  { "weapons", N"Weapons" },
  { "equipment", N"Armor and accessories" },
  { "containers", N"Containers" },
  { "reagents", N"Reagents" },
  { "tradeGoods", N"Trade goods" },
  { "recipes", N"Recipes" },
  { "quest", N"Quest items" },
  { "other", N"Miscellaneous" },
  { "empty", N"Free slots" },
  { "poor", N"Poor-quality items" },
}
local labels, classGroups = {}, {
  [0] = "consumables", "containers", "weapons", [4] = "equipment",
  [5] = "reagents", [7] = "tradeGoods", [9] = "recipes",
}
for _, group in ipairs(groups) do labels[group[1]] = group[2] end

local function sortOrder()
  local order, positions = {}, {}
  local saved = Q.Get("bagnonSortOrder")
  if type(saved) == "table" then
    for _, key in ipairs(saved) do
      if labels[key] and not positions[key] then
        order[#order + 1] = key
        positions[key] = #order
      end
    end
  end
  local customized = #order > 0
  for _, group in ipairs(groups) do
    local key = group[1]
    if not positions[key] then
      order[#order + 1] = key
      positions[key] = #order
    end
  end
  return order, positions, customized
end

function enhancer.GetBagnonSortOrder()
  local order, _, customized = sortOrder()
  return order, labels, customized
end

local equipmentOrder = {
  INVTYPE_SHIELD = 3, INVTYPE_HEAD = 4, INVTYPE_SHOULDER = 5,
  INVTYPE_CHEST = 6, INVTYPE_ROBE = 6, INVTYPE_WRIST = 7, INVTYPE_HAND = 8,
  INVTYPE_WAIST = 9, INVTYPE_LEGS = 10, INVTYPE_FEET = 11, INVTYPE_CLOAK = 12,
  INVTYPE_NECK = 13, INVTYPE_FINGER = 13, INVTYPE_TRINKET = 13,
  INVTYPE_BODY = 14, INVTYPE_TABARD = 14,
}

local function rank(item, equip, class, subclass)
  if item.itemID == 6948 then return 0, 0, 0, 0 end
  if class == 0 then
    local price = select(11, C_Item.GetItemInfo(item.itemID)) or 0
    return 1, 0, -(subclass or 0), -price
  end
  if class == 2 then
    local typeOrder = equip == "INVTYPE_2HWEAPON" and 0 or 1
    if subclass == 14 then typeOrder = 2 elseif subclass == 20 then typeOrder = 3 end
    return 2, typeOrder, 0, -item.level
  end
  local category = class == 4 and equipmentOrder[equip]
  if category then return category, 0, 0, -(category >= 13 and item.itemID or item.level) end
  if class == 1 then return 15, 10, -(subclass or 0), -item.level end
  if class == 5 then return 15, 11, -(subclass or 0), -item.level end
  if class == 15 then return 15, 15, subclass or 0, -item.level end
  if class == 9 and subclass == 5 then subclass = 1.5 end -- Cooking sorts between tailoring and leatherworking.
  return 15, class or item.class, -(subclass or item.subclass), -item.level
end

local function compare(a, b)
  if a.group ~= b.group then return a.group < b.group end
  if a.poor ~= b.poor then return not a.poor end
  for i = 1, 4 do
    if a[i] ~= b[i] then
      if a.poor then return a[i] > b[i] end
      return a[i] < b[i]
    end
  end
  if a[1] == 15 and a[2] == 9 and a.item.quality ~= b.item.quality then
    return a.item.quality > b.item.quality
  end
  if a.item.itemID ~= b.item.itemID then
    if a.poor then return a.item.itemID < b.item.itemID end
    return a.item.itemID > b.item.itemID
  end
  local countA, countB = a.item.stackCount or 1, b.item.stackCount or 1
  if countA ~= countB then
    if a.poor then return countA < countB end
    return countA > countB
  end
  return a.item.space.index < b.item.space.index
end

local function arrange(order, slots)
  local _, positions, customized = sortOrder()
  local ranked = {}
  for i, item in ipairs(order) do
    local _, _, _, equip, _, class, subclass = C_Item.GetItemInfoInstant(item.itemID)
    -- Quest objectives of other classes (Great Goretusk Snout) only show up here, like Bagnon's quest border.
    local quest = C_Container.GetContainerItemQuestInfo
      and C_Container.GetContainerItemQuestInfo(item.space.bag, item.space.slot)
    if class == 12 or item.class == 12 or quest == true or (type(quest) == "table" and quest.isQuestItem) then
      class, subclass = 12, 0
    end
    local entry = { rank(item, equip, class, subclass) }
    entry.item, entry.poor = item, item.quality == 0
    if customized then
      local group
      if class == 12 then group = "quest"
      elseif entry.poor then group = "poor"
      elseif item.itemID == 6948 then group = "hearthstone"
      else group = classGroups[class or item.class] or "other" end
      entry.group = positions[group]
    end
    ranked[i] = entry
  end
  table.sort(ranked, compare)

  local gap = math.max(0, #slots - #order)
  local destinations = {}
  for i, entry in ipairs(ranked) do
    order[i] = entry.item
    local afterGap = entry.poor
    if customized then afterGap = entry.group > positions.empty end
    destinations[i] = slots[afterGap and i + gap or i]
  end
  return order, destinations
end

local function supportedFrame(target)
  return target and (target.id == "inventory" or (target.id == "bank" and addon.IsForever))
end

local function liveTarget(target)
  return supportedFrame(target) and target:GetOwner() == addon.player and not target:IsCached()
end

local function ignoresCleanup(bag)
  local C = C_Container
  if bag == BACKPACK_CONTAINER then
    return C.GetBackpackAutosortDisabled and C.GetBackpackAutosortDisabled()
  end
  local flags = Enum.BagSlotFlags
  return bag > BACKPACK_CONTAINER and flags and flags.DisableAutoSort and C.GetBagSlotFlag
    and C.GetBagSlotFlag(bag, flags.DisableAutoSort)
end

if enhancer.BagItemInfo then
  enhancer.BagItemInfo.arrange = arrange
  enhancer.BagItemInfo.ignoresCleanup = ignoresCleanup
end

local function install(bagnon)
  addon = bagnon
  local sorter = addon.Sorting
  local getSpaces, getOrder = sorter.GetSpaces, sorter.GetOrder
  local start, stop = sorter.Start, sorter.Stop
  local seen, repeated = {}, 0

  function sorter:Start(target)
    seen, repeated = {}, 0
    return start(self, target)
  end

  function sorter:Stop()
    seen, repeated = {}, 0
    return stop(self)
  end

  function sorter:GetSpaces()
    local spaces = getSpaces(self)
    if not liveTarget(self.target) then return spaces end
    if active then
      local excluded, positions, included = {}, {}, {}
      for i, bag in ipairs(self.target.Bags) do
        excluded[bag] = (self.target.id == "bank" and (bag > addon.LastBankBag or self.target:IsCached(bag)))
          or (self.target.id == "inventory" and bag == KEYRING_CONTAINER)
          or ignoresCleanup(bag)
        positions[bag] = i
      end
      for _, space in ipairs(spaces) do
        if not excluded[space.bag] then included[#included + 1] = space end
      end
      local reverse = self.target.profile.reverseSort
      table.sort(included, function(a, b)
        local va, vb = positions[a.bag], positions[b.bag]
        if va == vb then va, vb = a.slot, b.slot end
        if reverse then return va > vb end
        return va < vb
      end)
      for i, space in ipairs(included) do space.index = i end
      spaces = included
    end

    local slots = {}
    for i, space in ipairs(spaces) do
      local item = space.item
      slots[i] = ("%d:%d:%q:%d"):format(space.bag, space.slot,
        tostring(item.hyperlink or item.itemID or ""), item.stackCount or 0)
    end
    local layout = table.concat(slots, "\n")
    if seen[layout] then
      repeated = repeated + 1
      -- No slots to move lets BagBrother stop and reset the broom normally.
      if repeated >= 20 then return {} end
    else
      seen[layout], repeated = true, 0
    end
    return spaces
  end

  function sorter:GetOrder(spaces, family)
    local order, slots = getOrder(self, spaces, family)
    if active and liveTarget(self.target) and (family == 0 or family == reagentFamily) then return arrange(order, slots) end
    return order, slots
  end
end

local function updateSortMode(class, enabled)
  if not class then return end
  -- The broom and its menu both check ServerSort to select native cleanup.
  if enabled and nativeSort[class] == nil then
    nativeSort[class] = class.ServerSort or false
    class.ServerSort = false
  elseif not enabled and nativeSort[class] ~= nil then
    class.ServerSort = nativeSort[class] or nil
    nativeSort[class] = nil
  end
end

function enhancer.ApplyBagnonSort()
  local enabled = not not Q.Get("bagnonBlizzardStyleSort")
  local bagnon = _G.Bagnon
  -- Installed even when Blizzard-style sorting is off: the retry guard also protects Bagnon's own sort.
  if bagnon and bagnon ~= addon and bagnon.Inventory and bagnon.Sorting then install(bagnon) end
  if not addon then return end
  if enabled ~= active and supportedFrame(addon.Sorting.target) then addon.Sorting:Stop() end
  active = enabled
  updateSortMode(addon.Inventory, enabled)
  if addon.IsForever then updateSortMode(addon.Bank, enabled) end
end

Q.On("bagnonSortOrder", function()
  if active and supportedFrame(addon.Sorting.target) then addon.Sorting:Stop() end
end)

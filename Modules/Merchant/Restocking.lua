local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local R = {}
FLT.Restocking = R
local categories = {"food", "drink", "ammo", "bandage", "poison", "reagent"}
local ammoType = {[2] = 2, [3] = 3, [18] = 2}
-- Spell reagents by item ID and class, with the first spell level.
local reagents = {
  [17034] = {DRUID = 20}, -- Maple Seed
  [17035] = {DRUID = 30}, -- Stranglethorn Seed
  [17036] = {DRUID = 40}, -- Ashwood Seed
  [17037] = {DRUID = 50}, -- Hornbeam Seed
  [17038] = {DRUID = 60}, -- Ironwood Seed
  [17021] = {DRUID = 50}, -- Wild Berries
  [17026] = {DRUID = 60}, -- Wild Thornroot
  [17031] = {MAGE = 20}, -- Rune of Teleportation
  [17032] = {MAGE = 40}, -- Rune of Portals
  [17020] = {MAGE = 56}, -- Arcane Powder
  [17056] = {MAGE = 12, PRIEST = 34}, -- Light Feather
  [17033] = {PALADIN = 30}, -- Symbol of Divinity
  [21177] = {PALADIN = 52}, -- Symbol of Kings
  [17028] = {PRIEST = 48}, -- Holy Candle
  [17029] = {PRIEST = 56}, -- Sacred Candle
  [5140] = {ROGUE = 22}, -- Flash Powder
  [5530] = {ROGUE = 34}, -- Blinding Powder
  [17030] = {SHAMAN = 30}, -- Ankh
  [17057] = {SHAMAN = 22}, -- Shiny Fish Scales
  [17058] = {SHAMAN = 28}, -- Fish Oil
  [5565] = {WARLOCK = 50}, -- Infernal Stone
  [16583] = {WARLOCK = 60}, -- Demonic Figurine
}
local poisonFamily = {}
for _, ranks in ipairs({
  {
    6947, -- Instant Poison
    6949, -- Instant Poison II
    6950, -- Instant Poison III
    8926, -- Instant Poison IV
    8927, -- Instant Poison V
    8928, -- Instant Poison VI
  },
  {
    2892, -- Deadly Poison
    2893, -- Deadly Poison II
    8984, -- Deadly Poison III
    8985, -- Deadly Poison IV
    20844, -- Deadly Poison V
  },
  {
    3775, -- Crippling Poison
    3776, -- Crippling Poison II
  },
  {
    5237, -- Mind-numbing Poison
    6951, -- Mind-numbing Poison II
    9186, -- Mind-numbing Poison III
  },
  {
    10918, -- Wound Poison
    10920, -- Wound Poison II
    10921, -- Wound Poison III
    10922, -- Wound Poison IV
  },
}) do
  for _, id in ipairs(ranks) do poisonFamily[id] = ranks[1] end
end
local itemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local instant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
local itemSpell = C_Item and C_Item.GetItemSpell or GetItemSpell
local itemCount = C_Item and C_Item.GetItemCount or GetItemCount
local itemUsable = C_Item and C_Item.IsUsableItem or IsUsableItem
local spellName = C_Spell and C_Spell.GetSpellName or GetSpellInfo
local merchantCount = GetMerchantNumItems or (C_MerchantFrame and C_MerchantFrame.GetNumItems)
local buyItem = BuyMerchantItem or (C_MerchantFrame and C_MerchantFrame.BuyItem)
local itemQuantities = type(C_MerchantFrame) == "table" and type(C_MerchantFrame.GetItemInfo) == "function"

function R.Settings(create)
  local db = OneForAllCharDB
  if type(db) ~= "table" then return {items = {}} end
  -- Own key: OneForAll keeps its own restock list (item id -> amount) in db.restock, so sharing that key let each
  -- addon overwrite the other's data. Keys saved there by earlier Enhancer versions (not item ids) move over once.
  if not db.enhancerRestock and type(db.restock) == "table" and type(db.restock.items) == "table" then
    local moved = {}
    for key, value in pairs(db.restock) do
      if not tonumber(key) then moved[key] = value end
    end
    for key in pairs(moved) do db.restock[key] = nil end
    db.enhancerRestock = moved
  end
  if not db.enhancerRestock and create then db.enhancerRestock = {items = {}} end
  local settings = db.enhancerRestock
  if settings and type(settings.items) ~= "table" then settings.items = {} end
  return settings or {items = {}}
end

-- Whether the player's class can use a category at all (ammo: ranged weapons, poisons: rogues, reagents: the table above).
local AMMO_CLASSES = {HUNTER = true, WARRIOR = true, ROGUE = true}
function R.ClassUses(kind)
  local _, class = UnitClass("player")
  if kind == "ammo" then return AMMO_CLASSES[class] == true end
  if kind == "poison" then return class == "ROGUE" end
  if kind == "reagent" then
    for _, classes in pairs(reagents) do
      if classes[class] then return true end
    end
    return false
  end
  return true
end

local function merchantItem(index)
  local id = GetMerchantItemID and GetMerchantItemID(index)
  if id and id > 0 then return id end
  local link = GetMerchantItemLink and GetMerchantItemLink(index)
  return link and tonumber(link:match("item:(%d+)"))
end

local function offer(index)
  local info = C_MerchantFrame and C_MerchantFrame.GetItemInfo and C_MerchantFrame.GetItemInfo(index)
  if info then
    return info.price, info.stackCount, info.numAvailable, info.isPurchasable, info.isUsable, info.hasExtendedCost
  end
  if GetMerchantItemInfo then return select(3, GetMerchantItemInfo(index)) end
end

local function itemDetails(id, cache)
  if cache[id] ~= nil then return cache[id] end
  local _, _, _, _, _, class, subclass = instant(id)
  local reagent, poison = reagents[id], poisonFamily[id]
  if not reagent and not poison and class and class ~= 0 and class ~= 6 then
    cache[id] = false
    return false
  end
  local name, _, _, itemLevel, level, _, _, maxStack, _, _, _, itemClass, itemSubclass = itemInfo(id)
  if not name or not level then return nil end
  class, subclass = itemClass or class, itemSubclass or subclass

  local kind, family
  if reagent or poison then
    local _, playerClass = UnitClass("player")
    if reagent and reagent[playerClass] then
      kind, family, level = "reagent", id, math.max(level, reagent[playerClass])
    elseif poison and playerClass == "ROGUE" then
      kind, family = "poison", poison
    end
  elseif class == 6 and (subclass == 2 or subclass == 3) then
    kind = "ammo"
  elseif class == 0 and subclass == 7 then
    kind = "bandage"
  elseif class == 0 and itemSpell then
    -- shortcut: recognizes the client's standard Food and Drink effects, extend for custom effects as needed
    local spell, spellID = itemSpell(id)
    if spellID == 433 or (spell and spellName and spell == spellName(433)) then
      kind = "food"
    elseif spellID == 430 or (spell and spellName and spell == spellName(430)) then
      kind = "drink"
    end
  end
  local item = kind and {
    kind = kind, family = family, name = name, level = level, subclass = subclass, maxStack = maxStack,
    tier = kind == "bandage" and itemLevel or level,
  } or false
  cache[id] = item
  return item
end

local function usableAtLevel(id, item, level)
  return item.level <= level and (item.kind ~= "bandage" or not itemUsable or itemUsable(id))
end

local function merchantStock(level, cache, skipped)
  local stock, waiting = {}, false
  local catalog
  for index = 1, merchantCount() do
    local id = merchantItem(index)
    local item = id and itemDetails(id, cache)
    if item then
      local price, bundle, available, buyable, usable, extended = offer(index)
      if not price or not bundle then waiting = true end
      if price and price >= 0 and bundle and bundle > 0 and not extended then
        catalog = catalog or R.Settings(true).items
        local known = catalog[id]
        if not known or known.name ~= item.name or known.level ~= item.level or known.kind ~= item.kind then
          catalog[id] = {kind = item.kind, name = item.name, level = item.level}
        end
        if not skipped[index] and usableAtLevel(id, item, level) and available ~= 0 and buyable ~= false and usable ~= false then
          stock[#stock + 1] = {id = id, index = index, item = item}
        end
      end
    elseif item == nil then
      waiting = true
    end
  end
  return stock, waiting
end

local function bagItems(level, cache, wanted, ammo)
  local bags, seen = {}, {}
  local container = C_Container
  if not (container and container.GetContainerNumSlots and container.GetContainerItemID) then return bags, true end
  for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
    for slot = 1, container.GetContainerNumSlots(bag) do
      local id = container.GetContainerItemID(bag, slot)
      if id and not seen[id] then
        seen[id] = true
        local item = itemDetails(id, cache)
        if item == nil then return bags, true end
        if item and wanted[item.kind] and usableAtLevel(id, item, level)
          and (item.kind ~= "ammo" or item.subclass == ammo) then
          bags[id] = item
        end
      end
    end
  end
  return bags, false
end

local function choices(stock, kind, selected, ammo)
  local rows, byFamily = {}, {}
  for _, row in ipairs(stock) do
    local item = row.item
    if item.kind == kind then
      if selected then
        if row.id == selected then return {row} end
      elseif kind ~= "ammo" or item.subclass == ammo then
        local family = item.family or kind
        local index = byFamily[family] or #rows + 1
        local best = rows[index]
        if not best or item.tier > best.item.tier or (item.tier == best.item.tier and itemCount(row.id) > itemCount(best.id)) then
          rows[index], byFamily[family] = row, index
        end
      end
    end
  end
  return rows
end

local function heldCount(row, bags, selected)
  local wanted = row.item
  if selected or wanted.kind == "reagent" then return itemCount(row.id) end
  local total = 0
  for id, item in pairs(bags) do
    if item.kind == wanted.kind and item.family == wanted.family and item.tier >= wanted.tier then
      total = total + itemCount(id)
    end
  end
  return total
end

local function buy(row, shortfall)
  if merchantItem(row.index) ~= row.id then return end
  local price, bundle, available, buyable, usable, extended = offer(row.index)
  if not price or price < 0 or not bundle or bundle < 1 or extended or buyable == false or usable == false then return end
  local limit = GetMerchantItemMaxStack and GetMerchantItemMaxStack(row.index)
  if not limit or limit < 1 then limit = row.item.maxStack or bundle end
  local units = itemQuantities and 1 or bundle
  local quantity = math.min(math.ceil(shortfall / units), math.floor(limit / units))
  if available and available >= 0 then quantity = math.min(quantity, available * bundle / units) end
  if price > 0 then
    quantity = math.min(quantity, math.floor(GetMoney() * bundle / (price * units)))
  end
  if quantity <= 0 then return end
  if not itemQuantities and bundle > 1 then quantity = 1 end
  buyItem(row.index, quantity)
  return quantity * units
end

local visit, pending = 0, nil
function R.Open(paused, ready)
  visit = visit + 1
  if not (instant and itemInfo and itemCount and merchantCount and buyItem and C_Timer and C_Timer.After) then return end
  local token, cache, skipped = visit, {}, {}
  local deadline
  local function step()
    if visit ~= token then return end
    if not ready() then
      C_Timer.After(0.25, step)
      return
    end
    deadline = deadline or GetTime() + 3
    if pending then
      local arrived = itemCount(pending.row.id) >= pending.expected
      if not arrived and GetTime() < pending.deadline then
        C_Timer.After(0.25, step)
        return
      end
      if not arrived and pending.visit == token then skipped[pending.row.index] = true end
      pending = nil
    end

    local level = UnitLevel("player")
    local stock, waiting = merchantStock(level, cache, skipped)
    if waiting then
      if GetTime() < deadline then C_Timer.After(0.25, step) end
      return
    end
    local settings = R.Settings()
    if not settings.enabled or paused or (IsShiftKeyDown and IsShiftKeyDown()) then return end

    local ammo, wanted, bags = nil, {}, {}
    local ranged = GetInventoryItemID and GetInventoryItemID("player", INVSLOT_RANGED or 18)
    if ranged then
      local _, _, _, _, _, class, subclass = instant(ranged)
      if class == 2 then ammo = ammoType[subclass] end
    end
    for _, row in ipairs(stock) do
      local kind = row.item.kind
      if kind ~= "reagent" and (settings[kind] or 0) > 0 and not settings[kind .. "Off"] and not settings[kind .. "Item"]
        and (kind ~= "ammo" or row.item.subclass == ammo) then
        wanted[kind] = true
      end
    end
    if next(wanted) then
      bags, waiting = bagItems(level, cache, wanted, ammo)
      if waiting then
        if GetTime() < deadline then C_Timer.After(0.25, step) end
        return
      end
    end

    for _, kind in ipairs(categories) do
      local target, selected = settings[kind] or 0, settings[kind .. "Item"]
      if target > 0 and not settings[kind .. "Off"] then -- switched off by its icon on the Restock page
        for _, row in ipairs(choices(stock, kind, selected, ammo)) do
          local total = heldCount(row, bags, selected)
          if total < target then
            local before = itemCount(row.id)
            local bought = buy(row, target - total)
            if bought then
              pending = {row = row, expected = before + bought, deadline = GetTime() + 3, visit = token}
            else
              skipped[row.index] = true
            end
            C_Timer.After(0.25, step)
            return
          end
        end
      end
    end
  end
  C_Timer.After(0.5, step)
end

function R.Close()
  visit = visit + 1
end

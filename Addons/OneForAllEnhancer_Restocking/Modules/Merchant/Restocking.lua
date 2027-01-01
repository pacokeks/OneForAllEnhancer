-- Merchant restocking: buys food, drink, ammo, reagents and more up to each character's targets.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local D = enhancer.RestockingItems
if not D then return end
local R = {}
FLT.Restocking = R
local categories = {"food", "drink", "ammo", "bandage", "poison", "reagent"}
local ammoType = {[2] = 2, [3] = 3, [18] = 2}
local reagents = D.reagents
local poisonFamily = {}
for _, ranks in ipairs(D.poisonRanks) do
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
  -- kept by GUID: on WoW Forever characters with the same first name share OneForAllCharDB
  local settings = enhancer.CharData(db, "enhancerRestock", not create)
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

local function merchantStock(level, cache)
  local stock, waiting = {}, false
  local catalog
  for index = 1, merchantCount() do
    local id = merchantItem(index)
    local item = id and itemDetails(id, cache)
    if item then
      local price, bundle, available, _, usable, extended = offer(index)
      if not price or not bundle then waiting = true end
      if price and price >= 0 and bundle and bundle > 0 and not extended then
        catalog = catalog or R.Settings(true).items
        local known = catalog[id]
        if not known or known.name ~= item.name or known.level ~= item.level or known.kind ~= item.kind then
          catalog[id] = {kind = item.kind, name = item.name, level = item.level}
        end
        if usableAtLevel(id, item, level) and available ~= 0 and usable ~= false then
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

local function choices(stock, kind, selected, ammo, targets, baseEnabled)
  local rows, byFamily = {}, {}
  for _, row in ipairs(stock) do
    local item = row.item
    if item.kind == kind then
      if targets[row.id] or (baseEnabled and row.id == selected) then
        rows[#rows + 1] = row
      elseif baseEnabled and not selected and (kind ~= "ammo" or item.subclass == ammo) then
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
      if item.tier > wanted.tier and (wanted.kind == "food" or wanted.kind == "drink") then return nil end
      total = total + itemCount(id)
    end
  end
  return total
end

-- "Keep food and drinks in one stack": nearly full (85 % of the target) on food or drink of this tier, a top-up only buys an item you
-- already carry, never a second kind that would take another bag slot.
local function newStackOnly(settings, kind, selected, row, total, target)
  return settings.keepStacks and not selected and (kind == "food" or kind == "drink")
    and total * 100 >= target * 85 and itemCount(row.id) == 0
end

local function quote(row, shortfall, budget)
  if merchantItem(row.index) ~= row.id then return end
  local price, bundle, available, buyable, usable, extended = offer(row.index)
  if not price or price < 0 or not bundle or bundle < 1 or extended or buyable == false or usable == false then return end
  local limit = GetMerchantItemMaxStack and GetMerchantItemMaxStack(row.index)
  if not limit or limit < 1 then limit = row.item.maxStack or bundle end
  local units = itemQuantities and 1 or bundle
  local required = math.ceil(shortfall / units)
  local amount = required * units
  if available and available >= 0 then amount = math.min(amount, available * bundle) end
  if not budget and price > 0 and required > math.floor(GetMoney() * bundle / (price * units)) then return end
  local quantity = math.min(required, math.floor(limit / units))
  if available and available >= 0 then quantity = math.min(quantity, available * bundle / units) end
  if quantity <= 0 then return end
  if not itemQuantities and bundle > 1 then quantity = 1 end
  local cost = math.ceil(price * amount / bundle)
  if budget and cost > budget then amount, cost = 0, 0 end
  return {id=row.id, name=row.item.name, missing=shortfall, amount=amount, cost=cost,
    price=price, bundle=bundle, units=units, quantity=quantity}
end

local visit, pending = 0, nil
function R.Open(paused, ready)
  visit = visit + 1
  if not (instant and itemInfo and itemCount and merchantCount and buyItem and C_Timer and C_Timer.After) then return end
  local token, cache, skipped = visit, {}, {}
  local approved, remaining, reserve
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
    local stock, waiting = merchantStock(level, cache)
    if waiting then
      if GetTime() < deadline then C_Timer.After(0.25, step) end
      return
    end
    local settings = R.Settings()
    if not settings.enabled or paused or (IsShiftKeyDown and IsShiftKeyDown()) then return end

    if approved and (not settings.preview or (settings.reserve or 0)*10000 > reserve) then return end
    local planning = settings.preview and not approved
    local rows, offers, sum
    if planning then
      rows, offers, sum = {}, {}, 0
      reserve = math.max(0, settings.reserve or 0) * 10000
      remaining = math.max(0, GetMoney() - reserve)
    end
    local ammo, wanted, bags = nil, {}, {}
    local ranged = GetInventoryItemID and GetInventoryItemID("player", INVSLOT_RANGED or 18)
    if ranged then
      local _, _, _, _, _, class, subclass = instant(ranged)
      if class == 2 then ammo = ammoType[subclass] end
    end
    -- Reserve explicit items even when paused so Automatic cannot refill them.
    local targets = {}
    for kind, entries in pairs(settings.extra or {}) do
      for _, entry in ipairs(entries) do
        local id = entry[kind .. "Item"]
        if id then targets[id] = entry[kind .. "Off"] and 0 or entry[kind] or 0 end
      end
    end
    for _, row in ipairs(stock) do
      local kind = row.item.kind
      if not targets[row.id] and kind ~= "reagent" and (settings[kind] or 0) > 0 and not settings[kind .. "Off"] and not settings[kind .. "Item"]
        and (kind ~= "ammo" or row.item.subclass == ammo) then
        wanted[kind] = true
      end
    end
    if next(wanted) then
      bags, waiting = bagItems(level, cache, wanted, ammo)
      for id in pairs(targets) do bags[id] = nil end
      if waiting then
        if GetTime() < deadline then C_Timer.After(0.25, step) end
        return
      end
    end

    for _, kind in ipairs(categories) do
      local base, item = settings[kind] or 0, settings[kind .. "Item"]
      local baseEnabled = base > 0 and not settings[kind .. "Off"]
      if baseEnabled or (settings.extra and settings.extra[kind]) then
        for _, row in ipairs(choices(stock, kind, item, ammo, targets, baseEnabled)) do
          local target = targets[row.id] or base
          local selected = targets[row.id] and row.id or item
          local total = heldCount(row, bags, selected)
          -- Keep skipped offers in the ranking so a lower tier cannot replace them.
          if total and total < target and not skipped[row.index]
            and not newStackOnly(settings, kind, selected, row, total, target) then
            local offer = quote(row, target - total, planning and remaining - sum or approved and remaining or nil)
            if planning then
              if offer and not offers[row.index] then
                offers[row.index] = offer
                rows[#rows+1] = offer
                sum = sum + offer.cost
              end
            elseif offer then
              local units = offer.quantity * offer.units
              local cost = math.ceil(offer.price * units / offer.bundle)
              local allowed = approved and approved[row.index]
              if not approved or (allowed and allowed.id == row.id and allowed.price == offer.price
                and allowed.bundle == offer.bundle and allowed.amount >= units and cost <= remaining
                and GetMoney() - cost >= reserve) then
                if allowed then
                  allowed.amount = allowed.amount - units
                  remaining = remaining - cost
                end
                pending = {row = row, expected = itemCount(row.id) + units, deadline = GetTime() + 3, visit = token}
                buyItem(row.index, offer.quantity)
                C_Timer.After(0.25, step)
                return
              end
            end
          end
        end
      end
    end
    if planning and #rows > 0 and R.Preview then
      R.Preview(rows, sum, function()
        if token ~= visit or approved then return end
        approved, remaining = offers, sum
        step()
      end)
    end
  end
  C_Timer.After(0.5, step)
end

function R.Close()
  if R.HidePreview then R.HidePreview() end
  visit = visit + 1
end

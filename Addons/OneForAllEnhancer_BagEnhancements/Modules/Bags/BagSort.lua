-- The native cleanup APIs cannot exclude individual slots. Only explicit commands move items.
local _, enhancer = ...
local FLT, info, C = enhancer.OneForAll, enhancer.BagItemInfo, C_Container
if not (FLT and FLT.QoL and info and info.arrange and C and C.GetContainerNumSlots
    and C.GetContainerItemInfo and C.GetContainerNumFreeSlots and C.PickupContainerItem
    and C_Item and C_Timer and C_Timer.After and SlashCmdList) then return end
local Q, L = FLT.QoL, FLT.L
local bankBags, inventory, supported = {}, {}, {}
for id = 0, NUM_BAG_SLOTS or 4 do
  inventory[#inventory + 1], supported[id] = id, true
end
local index = Enum and Enum.BagIndex
for i = 1, 9 do
  local id = index and index["CharacterBankTab_" .. i]
  if id then bankBags[#bankBags + 1] = id end
end
if #bankBags == 0 then
  bankBags[1] = BANK_CONTAINER or -1
  for i = 1, NUM_BANKBAGSLOTS or 7 do bankBags[i + 1] = (NUM_BAG_SLOTS or 4) + i end
end
for _, id in ipairs(bankBags) do supported[id] = true end
info.supported = supported

function info.locked(bag, slot)
  local locks = OneForAllEnhancerCharDB and OneForAllEnhancerCharDB.bagLocks
  return locks and locks[bag] and locks[bag][slot]
end

local function safe()
  return not (InCombatLockdown() or GetCursorInfo() or SpellIsTargeting() or UnitIsDeadOrGhost("player"))
end

local running
function info.toggleLock(bag, slot)
  if running or not Q.Get("bagSlotLocks") or not safe() or not supported[bag]
      or not slot or slot < 1 or slot > C.GetContainerNumSlots(bag) then return end
  OneForAllEnhancerCharDB = OneForAllEnhancerCharDB or {}
  local db = OneForAllEnhancerCharDB
  db.bagLocks = db.bagLocks or {}
  local locks = db.bagLocks
  locks[bag] = locks[bag] or {}
  locks[bag][slot] = not locks[bag][slot] or nil
end

local function read(space)
  return C.GetContainerItemInfo(space.bag, space.slot)
end

local function excluded(bag, slot)
  local addon = rawget(_G, "Bagnon")
  local cache = addon and addon.player and addon.player[bag]
  return info.locked(bag, slot) or (cache and cache.locked and cache.locked[slot])
end

local function collect(bags)
  local items, slots = {}, {}
  for _, bag in ipairs(bags) do
    local count = C.GetContainerNumSlots(bag)
    if count > 0 and not info.ignoresCleanup(bag) then
      local _, family = C.GetContainerNumFreeSlots(bag)
      if not family or family == 0 then
        for slot = 1, count do
          if not excluded(bag, slot) then
            local space = {bag = bag, slot = slot, index = #slots + 1}
            slots[space.index] = space
            local item = read(space)
            if item then
              if item.isLocked or not item.itemID then return end
              local id = item.itemID
              local _, _, _, _, _, class, sub = C_Item.GetItemInfoInstant(id)
              local name, _, quality, level = C_Item.GetItemInfo(id)
              if not (name and class and level and quality) then return end
              space.item = {itemID=id, level=level, quality=quality, class=class, subclass=sub or 0,
                hyperlink=item.hyperlink, stackCount=item.stackCount, space=space}
              items[#items + 1] = space.item
            end
          end
        end
      end
    end
  end
  return info.arrange(items, slots)
end

local function matches(space)
  local live, item = read(space), space.item
  if not live or not item then return not live and not item end
  return not live.isLocked and live.itemID == item.itemID and live.hyperlink == item.hyperlink
    and live.stackCount == item.stackCount
end

local function sort(bank)
  if running then return end
  if bank and not info.bankOpen then print(L["Open your personal bank first."]) return end
  if not safe() then return end
  local order, destinations = collect(bank and bankBags or inventory)
  local function stop()
    running = nil
    print(L["Sort stopped. Wait for item updates and try again."])
  end
  if not order then return stop() end
  local i, lastFrom, lastTo, retries = 1, nil, nil, 0
  local function step()
    if not safe() or (bank and not info.bankOpen) then return stop() end
    if lastFrom and not (matches(lastFrom) and matches(lastTo)) then
      retries = retries + 1
      if retries > 10 then return stop() end
      return C_Timer.After(.1, step)
    end
    while i <= #order do
      local item, dest = order[i], destinations[i]
      local src = item.space
      i = i + 1
      if src ~= dest and dest.item and dest.item.itemID == item.itemID then
        -- Swapping equal IDs can merge stacks. Keep both stacks intact.
        item.stackCount, dest.item.stackCount = dest.item.stackCount, item.stackCount
        item.hyperlink, dest.item.hyperlink = dest.item.hyperlink, item.hyperlink
        dest.item.space, item.space = src, dest
        src.item, dest.item = dest.item, item
      elseif src ~= dest then
        if excluded(src.bag, src.slot) or excluded(dest.bag, dest.slot)
            or not matches(src) or not matches(dest) then return stop() end
        C.PickupContainerItem(src.bag, src.slot)
        if not GetCursorInfo() then return stop() end
        C.PickupContainerItem(dest.bag, dest.slot)
        if GetCursorInfo() and not read(src) then C.PickupContainerItem(src.bag, src.slot) end
        if GetCursorInfo() then ClearCursor() end
        src.item, dest.item = dest.item, item
        item.space = dest
        if src.item then src.item.space = src end
        lastFrom, lastTo, retries = src, dest, 0
        return C_Timer.After(.1, step)
      end
    end
    running = nil
  end
  running = true
  step()
end

SLASH_ONEFORALL_ENHANCER_BAGSORT1 = "/ofabagsort"
SlashCmdList.ONEFORALL_ENHANCER_BAGSORT = function() sort(false) end
SLASH_ONEFORALL_ENHANCER_BANKSORT1 = "/ofabanksort"
SlashCmdList.ONEFORALL_ENHANCER_BANKSORT = function() sort(true) end

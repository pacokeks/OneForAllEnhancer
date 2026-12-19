-- Fishing gear: puts on the pole (and fishing hat, gloves, boots) and back to weapons and normal gear afterwards, either
-- from what we remembered or from two sets of Blizzard's equipment manager. Back to weapons when combat starts or after
-- walking away from the fishing spot.
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
if not (F and C_Item and PickupInventoryItem and CursorHasItem and InCombatLockdown) then return end
local L, Q = FLT.L, FLT.QoL
local equipItem = C_Item.EquipItemByName or EquipItemByName
local ARMOR = { F.HEAD, F.HANDS, F.FEET }
local RESTORE = { F.MAIN, F.OFF, F.HEAD, F.HANDS, F.FEET }
local STEP_DELAY = 0.3 -- an item just moved stays locked for a moment

local swapping = false
function F.Swapping() return swapping end
function F.GearActive() return F.Char().active == true end

-- Works through the steps one by one: { slot, id } puts an item on, { slot } takes it off into a bag. done runs once
-- the last step has settled.
local function run(steps, done)
  swapping = true
  local function pump()
    local step = table.remove(steps, 1)
    if not step then
      swapping = false
      if done then done() end
      F.Changed()
      return
    end
    if step.id then
      equipItem(step.id, step.slot)
    else
      PickupInventoryItem(step.slot)
      if CursorHasItem() then F.DropCursorInBag() end
    end
    C_Timer.After(STEP_DELAY, pump)
  end
  pump()
end

-- Adds a step that puts wanted into slot unless it is worn already; an item missing from the bags is reported instead.
local function putOn(steps, slot, wanted, missing, always)
  if not wanted or F.Worn(slot) == wanted then return end
  if F.InBags(wanted) then
    steps[#steps + 1] = { slot = slot, id = wanted }
  else
    F.Say(missing:format(F.ItemName(wanted)), always)
  end
end

-- The fishing spot, to notice walking away.
local spotX, spotY, spotInstance, walked = nil, nil, nil, 0
local function rememberSpot()
  local y, x, _, instance = UnitPosition("player")
  spotX, spotY, spotInstance, walked = x, y, instance, 0
end

-- Remembered gear -----------------------------------------------------------------------------------------------------
function F.Remember()
  local pole = F.Worn(F.MAIN)
  if not F.IsPole(pole) then
    F.Say(L["Put on a pole before saving. A hat, gloves and boots are optional."], true)
    return
  end
  local gear = { [F.MAIN] = pole }
  for _, slot in ipairs(ARMOR) do gear[slot] = F.Worn(slot) end
  F.Char().gear = gear
  F.Say(L["Saved your fishing gear with %s."]:format(F.ItemName(pole)), true)
  F.Changed()
end

function F.Forget()
  F.Char().gear = {}
  F.Say(L["Removed your saved fishing gear selection."], true)
  F.Changed()
end

-- The remembered pole when it is at hand, else any pole from the bags; nil (with a message) when there is none.
local function poleToUse(remembered)
  if remembered and (F.Worn(F.MAIN) == remembered or F.InBags(remembered)) then return remembered end
  local any = F.FindInBags(F.IsPole)
  if any then return any end
  if remembered then
    F.Say(L["Missing from your bags: %s."]:format(F.ItemName(remembered)), true)
  else
    F.Say(L["No fishing pole found. Equip one and remember it on the Fishing page."], true)
  end
end

local function equipRemembered()
  local data = F.Char()
  local pole = poleToUse(data.gear[F.MAIN])
  if not pole then return end
  local steps = {}
  if F.Worn(F.MAIN) ~= pole then steps[1] = { slot = F.MAIN, id = pole } end
  if Q.Get("fishingSwapArmor") then
    for _, slot in ipairs(ARMOR) do putOn(steps, slot, data.gear[slot], L["%s is not in your bags and is skipped."]) end
  end
  if #steps == 0 then return end

  -- a two-handed pole pushes the off hand into a bag
  local off = F.Worn(F.OFF)
  local pushesOff = steps[1].slot == F.MAIN and off ~= nil and F.IsTwoHanded(pole)
  if pushesOff and F.FreeSlots() < 1 then
    F.Say(L["Fishing gear left off. Bag slots required: %d."]:format(1), true)
    return
  end
  -- what the first swap replaces is the normal gear; another swap while fishing never overwrites it
  local previous = data.active and data.previous or {}
  for _, step in ipairs(steps) do
    if previous[step.slot] == nil then previous[step.slot] = F.Worn(step.slot) or 0 end
  end
  if pushesOff and previous[F.OFF] == nil then previous[F.OFF] = off end
  data.previous, data.active = previous, true
  run(steps, function() rememberSpot(); F.Say(L["Ready to fish."]) end)
end

local function restoreRemembered(weaponsOnly)
  local data = F.Char()
  local steps, empties = {}, 0
  for _, slot in ipairs(RESTORE) do
    local wanted = data.previous[slot]
    if wanted ~= nil and (not weaponsOnly or slot == F.MAIN or slot == F.OFF) then
      if wanted ~= 0 then
        putOn(steps, slot, wanted, L["Missing from your bags: %s."], true)
      elseif slot ~= F.OFF and F.Worn(slot) then -- an empty off hand follows from the main hand
        empties = empties + 1
        steps[#steps + 1] = { slot = slot }
      end
    end
  end
  if empties > F.FreeSlots() then
    F.Say(L["Still wearing fishing gear. Bag slots required: %d."]:format(empties), true)
    return
  end
  run(steps, function()
    if weaponsOnly then
      data.previous[F.MAIN], data.previous[F.OFF] = nil, nil
      data.active = next(data.previous) ~= nil
      F.Say(L["Your weapons are back in hand."])
    else
      data.previous, data.active = {}, false
      F.Say(L["Switched back to your usual gear."])
    end
  end)
end

-- Equipment manager ---------------------------------------------------------------------------------------------------
local Sets = C_EquipmentSet
local SET_EMPTY, SET_IGNORED = 0, 1 -- what GetItemIDs gives for a slot the set empties or leaves alone
local SET_ICONS = { fishingSet = "Trade_Fishing", normalSet = "INV_Sword_27" }

function F.HasSets()
  if not (Sets and Sets.GetEquipmentSetIDs and Sets.GetEquipmentSetID and Sets.UseEquipmentSet and Sets.GetItemIDs) then
    return false
  end
  if not Sets.CanUseEquipmentSets then return true end
  local ok, usable = pcall(Sets.CanUseEquipmentSets)
  return not ok or usable ~= false
end

function F.SetID(name)
  if name == nil or not F.HasSets() then return nil end
  return Sets.GetEquipmentSetID(name) or nil
end

function F.SetNames()
  local names = {}
  for _, id in ipairs(F.HasSets() and Sets.GetEquipmentSetIDs() or {}) do
    names[#names + 1] = Sets.GetEquipmentSetInfo(id)
  end
  table.sort(names)
  return names
end

-- The sets are used only while switched on and both exist; otherwise the remembered gear.
function F.UsesSets()
  local data = F.Char()
  return Q.Get("fishingUseSets") and F.SetID(data.fishingSet) ~= nil and F.SetID(data.normalSet) ~= nil
end

-- field = "fishingSet" or "normalSet"; creates the set when it does not exist yet.
function F.SaveSet(field)
  local problem = not F.HasSets() and L["This client has no equipment manager."]
    or InCombatLockdown() and L["Leave combat first."]
    or field == "fishingSet" and not F.PoleEquipped() and L["Equip your fishing pole first."]
  if problem then F.Say(problem, true); return end
  local name = F.Char()[field]
  local id = F.SetID(name)
  if id then
    pcall(Sets.SaveEquipmentSet, id)
  elseif not (pcall(Sets.CreateEquipmentSet, name, SET_ICONS[field]) and F.SetID(name)) then
    pcall(Sets.CreateEquipmentSet, name) -- a client that takes no icon
  end
  local text = F.SetID(name) and L["Saved equipment set \"%s\"."] or L["Failed to save equipment set \"%s\"."]
  F.Say(text:format(name), true)
  F.Changed()
end

function F.ChooseSet(field, name)
  F.Char()[field] = name
  F.Changed()
end

-- Bag slots a set needs: each worn slot it empties, and the off hand when a two-hander pushes it out anyway.
local function slotsForSet(items)
  local needed = 0
  for slot = 1, 19 do
    local takesOff = items[slot] == SET_EMPTY and F.Worn(slot) ~= nil
    if takesOff then needed = needed + 1 end
  end
  local main = items[F.MAIN]
  local pushesOff = main and main > SET_IGNORED and F.IsTwoHanded(main) and items[F.OFF] ~= SET_EMPTY and F.Worn(F.OFF)
  return pushesOff and needed + 1 or needed
end

local function useSet(name, done)
  local id = F.SetID(name)
  local needed = slotsForSet(Sets.GetItemIDs(id) or {})
  if F.FreeSlots() < needed then
    F.Say(L["You need %d free bag slots to switch to \"%s\"."]:format(needed, name), true)
    return false
  end
  swapping = true
  local ok, result = pcall(Sets.UseEquipmentSet, id)
  C_Timer.After(0.5, function()
    swapping = false
    if done then done() end
    F.Changed()
  end)
  local worked = ok and result ~= false
  if not worked then F.Say(L["Failed to switch to \"%s\"."]:format(name), true) end
  return worked
end

local function equipSet()
  local data = F.Char()
  if not useSet(data.fishingSet, rememberSpot) then return end
  data.active = true
  F.Say(L["Switched to the fishing set."])
end

local function restoreSet(weaponsOnly)
  local data = F.Char()
  if weaponsOnly then
    -- in combat only weapons can change: the normal set's weapons go on one by one
    local items = Sets.GetItemIDs(F.SetID(data.normalSet)) or {}
    local steps = {}
    for _, slot in ipairs({ F.MAIN, F.OFF }) do
      local wanted = items[slot]
      if wanted and wanted > SET_IGNORED and F.Worn(slot) ~= wanted and F.InBags(wanted) then
        steps[#steps + 1] = { slot = slot, id = wanted }
      end
    end
    run(steps, function() F.Say(L["Your weapons are back in hand."]) end)
  elseif useSet(data.normalSet) then
    data.active = false
    F.Say(L["Switched to the regular set."])
  end
end

-- Public --------------------------------------------------------------------------------------------------------------
function F.EquipGear()
  if InCombatLockdown() then F.Say(L["Wait until combat ends to put on fishing gear."]); return end
  if swapping then return end
  if CursorHasItem() then F.Say(L["Clear your cursor before changing gear."]); return end
  local equip = F.UsesSets() and equipSet or equipRemembered
  equip()
end

-- weaponsOnly: only main and off hand, which also works in combat
function F.RestoreGear(weaponsOnly)
  if swapping or not F.GearActive() then return end
  if CursorHasItem() then ClearCursor() end
  local restore = F.UsesSets() and restoreSet or restoreRemembered
  restore(weaponsOnly or InCombatLockdown())
end

function F.ToggleGear()
  if F.GearActive() and F.PoleEquipped() then F.RestoreGear() else F.EquipGear() end
end

-- Walking away and combat ---------------------------------------------------------------------------------------------
-- Distance from the spot, or nil when the spot was only just noted. Without a position (instances) the distance is
-- estimated from the run speed.
local function distanceFromSpot(seconds)
  local y, x, _, instance = UnitPosition("player")
  if not x then
    walked = walked + (GetUnitSpeed("player") or 0) * seconds
    return walked
  end
  if not spotX or instance ~= spotInstance then rememberSpot(); return nil end
  return math.sqrt((x - spotX) ^ 2 + (y - spotY) ^ 2)
end

local watcher, sinceCheck = CreateFrame("Frame"), 0
watcher:SetScript("OnUpdate", function(_, elapsed)
  sinceCheck = sinceCheck + elapsed
  if sinceCheck < 0.2 then return end
  local seconds = sinceCheck
  sinceCheck = 0
  if not (Q.Get("fishing") and Q.Get("fishingRestoreWalking") and F.GearActive()) then return end
  if swapping or InCombatLockdown() or not F.PoleEquipped() then return end
  if F.Channeling() then rememberSpot(); return end
  local distance = distanceFromSpot(seconds)
  if distance and distance >= (Q.Get("fishingRestoreDistance") or 5) then F.RestoreGear() end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
pcall(events.RegisterEvent, events, "EQUIPMENT_SETS_CHANGED") -- missing without an equipment manager
events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    if F.GearActive() then rememberSpot() end
    for _, id in pairs(F.Char().gear) do F.ItemName(id) end
  elseif event == "PLAYER_REGEN_DISABLED" then
    if Q.Get("fishing") and Q.Get("fishingWeaponsOnCombat") and F.GearActive() and F.PoleEquipped() then F.RestoreGear(true) end
  else
    F.Changed()
  end
end)

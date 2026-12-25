-- Fishing: shared helpers (items, bags, the fishing channel), lures, auto loot of the catch, the louder splash and
-- CVars we change only while fishing. FishingGear.lua, FishingCast.lua and FishingView.lua build on enhancer.Fishing.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CreateFrame and C_Timer and C_Item and C_Item.GetItemInfoInstant and C_Container
  and GetInventoryItemID and GetTime) then return end
local L, Q = FLT.L, FLT.QoL

local F = { MAIN = 16, OFF = 17, HEAD = 1, HANDS = 10, FEET = 8 }
enhancer.Fishing = F

-- Lures, best first: item id and the fishing skill they add.
F.LURES = { { 6533, 100 }, { 7307, 75 }, { 6532, 75 }, { 6811, 50 }, { 6530, 50 }, { 6529, 25 } }

local SAY = "|cff33ccff%s:|r %s"
function F.Say(text, always)
  if always or Q.Get("fishingChat") then DEFAULT_CHAT_FRAME:AddMessage(SAY:format(L["Fishing"], text)) end
end

local listeners = {}
function F.OnChange(fn) listeners[#listeners + 1] = fn end
function F.Changed() for _, fn in ipairs(listeners) do fn() end end
-- OneForAll keeps one listener per setting (Q.On replaces it), so every fishing module watches its keys through here.
local watched = {}
function F.Watch(keys)
  for _, key in ipairs(keys) do
    if not watched[key] then watched[key] = true; Q.On(key, F.Changed) end
  end
end

-- Per character: gear = remembered fishing gear { [slot] = id }, previous = what it replaced ({ [slot] = id or 0 }),
-- active = fishing gear is on, fishingSet / normalSet = names in the equipment manager.
local fallback = {}
function F.Char()
  local db = enhancer.Standalone and OneForAllEnhancerCharDB or OneForAllCharDB
  local data = enhancer.CharData and enhancer.CharData(db, "enhancerFishing") or fallback
  data.gear = data.gear or {}
  data.previous = data.previous or {}
  data.fishingSet = data.fishingSet or L["Fishing"]
  data.normalSet = data.normalSet or L["Normal"]
  return data
end

-- Account-wide records (FishingLog.lua, FishingPrices.lua, FishingNPCs.lua): zones, fish, lures, prices,
-- npcs, sessions, goals (FishingGoals.lua).
function F.Store()
  if type(OneForAllEnhancerFishing) ~= "table" then OneForAllEnhancerFishing = {} end
  local s = OneForAllEnhancerFishing
  for _, field in ipairs({ "zones", "fish", "lures", "prices", "npcs", "sessions", "goals" }) do s[field] = s[field] or {} end
  s.goals.fish = s.goals.fish or {}
  return s
end

-- Items and bags ------------------------------------------------------------------------------------------------------
function F.Worn(slot) return GetInventoryItemID("player", slot) end

-- equip location, class and subclass of an item, or nothing without an id
local function kind(id)
  if not id then return end
  local _, _, _, equipLoc, _, class, subclass = C_Item.GetItemInfoInstant(id)
  return equipLoc, class, subclass
end

function F.IsPole(id)
  local _, class, subclass = kind(id)
  return class == 2 and subclass == 20 -- weapon / fishing pole
end

function F.IsTwoHanded(id) return kind(id) == "INVTYPE_2HWEAPON" end

function F.PoleEquipped() return F.IsPole(F.Worn(F.MAIN)) end

-- The first item in the bags that test accepts.
function F.FindInBags(test)
  for bag = 0, NUM_BAG_SLOTS or 4 do
    local slots = C_Container.GetContainerNumSlots(bag) or 0
    for slot = 1, slots do
      local id = C_Container.GetContainerItemID(bag, slot)
      if id and test(id) then return id end
    end
  end
end

function F.InBags(wanted) return F.FindInBags(function(id) return id == wanted end) ~= nil end

-- Room in one bag. Herb, ammo and other special bags take no weapon, so they count as full.
local function roomIn(bag)
  local free, family = C_Container.GetContainerNumFreeSlots(bag)
  if family ~= nil and family ~= 0 then return 0 end
  return free or 0
end

function F.FreeSlots()
  local total = 0
  for bag = 0, NUM_BAG_SLOTS or 4 do total = total + roomIn(bag) end
  return total
end

-- The item on the cursor goes into the first plain bag with room; with no room anywhere it goes back where it was.
function F.DropCursorInBag()
  local last, bag = NUM_BAG_SLOTS or 4, 0
  while bag <= last and roomIn(bag) == 0 do bag = bag + 1 end
  if bag > last then
    ClearCursor()
  elseif bag == 0 then
    PutItemInBackpack()
  else
    PutItemInBag(C_Container.ContainerIDToInventoryID(bag))
  end
end

-- Names of items the client has not loaded yet are asked for once; when they arrive, the lists are drawn again
-- (one F.Changed for a whole batch).
local asked, redrawSoon = {}, false
local function nameArrived()
  if redrawSoon then return end
  redrawSoon = true
  C_Timer.After(0.3, function() redrawSoon = false; F.Changed() end)
end

function F.ItemName(id)
  if not id or id == 0 then return L["(empty)"] end
  local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
  local info = C_Item.GetItemInfo or GetItemInfo
  if not name and info then name = info(id) end
  if name then return name end
  if not asked[id] then
    asked[id] = true
    local item = Item and Item.CreateFromItemID and Item:CreateFromItemID(id)
    if item and not item:IsItemEmpty() then
      item:ContinueOnItemLoad(nameArrived)
    elseif C_Item.RequestLoadItemDataByID then
      C_Item.RequestLoadItemDataByID(id)
    end
  end
  return "item:" .. id
end

-- The fishing channel -------------------------------------------------------------------------------------------------
local FISHING = 7620 -- rank 1; casting by name always uses the highest rank
local function spellName(id)
  local get = C_Spell and C_Spell.GetSpellName or GetSpellInfo
  return get and (get(id))
end
F.SpellNameOf = spellName
function F.SpellName() return spellName(FISHING) end
function F.IsFishingSpell(id) return id ~= nil and spellName(id) == F.SpellName() end

function F.Channeling()
  local spell = F.SpellName()
  return spell ~= nil and UnitChannelInfo ~= nil and UnitChannelInfo("player") == spell
end

-- CVars changed only while fishing --------------------------------------------------------------------------------------
-- Override(group, wants) sets each CVar to wants[name](current); Override(group) puts the old values back, except where
-- someone else changed the value meanwhile. Saved, so a crash or disconnect is undone at the next login.
local getCVar = C_CVar and C_CVar.GetCVar or GetCVar
local setCVar = C_CVar and C_CVar.SetCVar or SetCVar
local function cvar(name)
  local ok, value = pcall(getCVar, name)
  return ok and value or nil
end

function F.Override(group, wants)
  if not (getCVar and setCVar) then return end
  local saved = Q.Get("fishingCVars")
  local all = type(saved) == "table" and saved or {}
  local held = all[group]
  if wants and not held then
    held = {}
    for name, want in pairs(wants) do
      local old = cvar(name)
      local new = old and want(old)
      if new and tonumber(new) ~= tonumber(old) and pcall(setCVar, name, new) then held[name] = { old, cvar(name) or new } end
    end
    all[group] = next(held) and held or nil
  elseif not wants and held then
    for name, values in pairs(held) do
      if cvar(name) == values[2] then pcall(setCVar, name, values[1]) end
    end
    all[group] = nil
  else
    return
  end
  Q.Set("fishingCVars", next(all) and all or false)
end

-- Louder splash: master and effects up by the factor, music and ambience down by it (WoW's volumes stop at 100 %).
local function scaled(factor)
  return function(current)
    local value = tonumber(current)
    return value and ("%.2f"):format(math.max(0, math.min(1, value * factor)))
  end
end
local function always(value) return function() return value end end
-- the sound changes that are switched on, or nil
local function soundWants()
  if not Q.Get("fishing") then return nil end
  local wants = {}
  if Q.Get("fishingLoud") then
    local factor = (Q.Get("fishingLoudness") or 200) / 100
    wants = { Sound_EnableSFX = always("1"), Sound_MasterVolume = scaled(factor), Sound_SFXVolume = scaled(factor),
      Sound_MusicVolume = scaled(1 / factor), Sound_AmbienceVolume = scaled(1 / factor) }
  end
  if Q.Get("fishingSoundBackground") then wants.Sound_EnableSoundWhenGameIsInBG = always("1") end
  if Q.Get("fishingMutePets") then wants.Sound_EnablePetSounds = always("0") end
  return next(wants) and wants or nil
end

-- Lures ---------------------------------------------------------------------------------------------------------------
local skipped, warned = {}, false -- skipped: lures that failed, until /reload; warned: once per session
local try = { at = 0 } -- the last lure put on: its id (until the line goes out) and when

-- No lure on the pole, or (renew early) fewer seconds left than the setting.
local function poleNeedsLure()
  if not GetWeaponEnchantInfo then return false end
  local has, msLeft = GetWeaponEnchantInfo()
  if not has then return true end
  return (msLeft or math.huge) < (Q.Get("fishingLureRenew") or 0) * 1000
end

-- The lure to put on now, or nil. Waits a few seconds after the last try, while the lure is being applied.
function F.LureToApply()
  if not Q.Get("fishingAutoLure") or GetTime() - try.at < 8 or not poleNeedsLure() then return end
  local choice = Q.Get("fishingLure") or 0
  for _, lure in ipairs(F.LURES) do
    local id = lure[1]
    if (choice == 0 or choice == id) and not skipped[id] and F.InBags(id) then
      try.id, try.at = id, GetTime()
      local uses = F.Store().lures
      uses[id] = (uses[id] or 0) + 1
      return id
    end
  end
  if Q.Get("fishingLureWarn") and not warned then
    warned = true
    F.Say(L["No lure in your bags."])
  end
end

-- Events --------------------------------------------------------------------------------------------------------------
F.fishing = false
local restoreToken = 0
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("UI_ERROR_MESSAGE")
events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
-- LOOT_READY comes before the loot window shows; older clients only have LOOT_OPENED
if not pcall(events.RegisterEvent, events, "LOOT_READY") then events:RegisterEvent("LOOT_OPENED") end

local handlers = {}
function handlers.PLAYER_LOGIN()
  F.Override("reel"); F.Override("sound") -- left over from a crash or disconnect
  for _, lure in ipairs(F.LURES) do F.ItemName(lure[1]) end -- warms the item cache for the settings page
  F.Changed()
end

function handlers.PLAYER_LOGOUT()
  F.Override("reel"); F.Override("sound")
end

-- An error within two seconds of a lure (skill too low, ...): that lure is left out until the next /reload.
function handlers.UI_ERROR_MESSAGE()
  local id = try.id
  if not id or GetTime() - try.at >= 2 then return end
  try.id, skipped[id] = nil, true
  local uses = F.Store().lures
  uses[id] = math.max(0, (uses[id] or 1) - 1)
  F.Say(L["Failed to apply %s. Ignoring this lure until /reload."]:format(F.ItemName(id)))
end

function handlers.UNIT_SPELLCAST_CHANNEL_START(_, _, spellID)
  if not F.IsFishingSpell(spellID) then return end
  F.fishing, try.id = true, nil
  if F.Cast then F.Cast() end
  restoreToken = restoreToken + 1
  local wants = soundWants()
  if wants then F.Override("sound", wants) end
  F.Changed()
end

function handlers.UNIT_SPELLCAST_CHANNEL_STOP()
  if not F.fishing then return end
  F.fishing = false
  if F.CastEnded then F.CastEnded() end
  -- the sound stays up a moment, so casting again right away does not swing the music up and down
  restoreToken = restoreToken + 1
  local token = restoreToken
  C_Timer.After(4, function() if token == restoreToken then F.Override("sound") end end)
  F.Changed()
end

-- Notes the catch, then loots it: auto loot without holding the auto loot key; junk may stay in the water.
function handlers.LOOT_READY(autoLoot)
  if not (IsFishingLoot and IsFishingLoot()) then return end
  if F.Catch then F.Catch() end
  if autoLoot or not (Q.Get("fishing") and Q.Get("fishingAutoLoot")) then return end
  local skipJunk = Q.Get("fishingLootSkipJunk")
  for slot = GetNumLootItems(), 1, -1 do
    if not (skipJunk and select(5, GetLootSlotInfo(slot)) == 0) then LootSlot(slot) end
  end
  if skipJunk and CloseLoot then C_Timer.After(0.3, CloseLoot) end
end
handlers.LOOT_OPENED = handlers.LOOT_READY

events:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)
F.Watch({ "fishing", "fishingLoud", "fishingSoundBackground", "fishingMutePets" })
F.OnChange(function() if not soundWants() then F.Override("sound") end end)

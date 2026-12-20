local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CreateFrame and C_Timer and C_Item and C_Item.GetItemInfoInstant and GetInventoryItemLink
  and GetNumMacros and GetMacroInfo and EditMacro and CreateMacro) then return end
local L, Q = FLT.L, FLT.QoL

-- Weapon swap macros. Any macro with a line "#set1" .. "#set5" equips that set's main and off hand through
-- /equipslot lines we keep up to date; the player's other lines stay. Sets are per character. The first time, set 1
-- is what you wear and set 2 the other style from your bags; later a newly equipped weapon replaces the one of the
-- same kind (sword for sword, shield for shield) when it is at least as good. Macro edits wait for combat to end;
-- the swap itself works in combat.
local MAIN, OFF = 16, 17
local MIN_SETS, MAX_SETS = 2, 5
local MACRO_LIMIT = 255
local AUTO_ICON = 134400 -- the "?" icon: #showtooltip picks the weapon's
local HANDS = { main = MAIN, off = OFF }

local function say(text) DEFAULT_CHAT_FRAME:AddMessage("OneForAll Enhancer: " .. text, 1, 1, 1) end
local function marker(n) return "#set" .. n end
local function macroName(n) return "Set " .. n .. " OFAE" end
local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- OneForAllCharDB.enhancerWeaponSwap = { count = 2..5, sets = { [n] = { main = item, off = item } }, filled = true,
-- strip = { [n] = true } }; item = { id = 123, link = "|H..." }. strip: a set the player emptied, whose macros still
-- carry its weapon lines (an empty set otherwise leaves a macro alone: it may be hand-written or another character's).
local function store()
  local charDB = enhancer.Standalone and OneForAllEnhancerCharDB or OneForAllCharDB
  if type(charDB) ~= "table" then return { count = MIN_SETS, sets = { {}, {} } } end
  local db = type(charDB.enhancerWeaponSwap) == "table" and charDB.enhancerWeaponSwap or {}
  charDB.enhancerWeaponSwap = db
  db.sets = type(db.sets) == "table" and db.sets or {}
  db.count = math.max(MIN_SETS, math.min(MAX_SETS, tonumber(db.count) or MIN_SETS))
  for n = 1, db.count do db.sets[n] = db.sets[n] or {} end
  return db
end

-- Items ---------------------------------------------------------------------------------------------------------------
local function fromLink(link)
  if type(link) ~= "string" or FLT.IsSecret(link) then return nil end
  local id = tonumber(link:match("item:(%d+)"))
  return id and { id = id, link = link } or nil
end
local function worn(slot) return fromLink(GetInventoryItemLink("player", slot)) end
local function same(a, b) return a ~= nil and b ~= nil and a.id == b.id end
local function isEmpty(set) return not (set and (set.main or set.off)) end

-- "two", "one", "shield", "holdable", or nil for what a swap never takes (ranged weapons, fishing poles, armour)
local KINDS = { INVTYPE_2HWEAPON = "two", INVTYPE_WEAPON = "one", INVTYPE_WEAPONMAINHAND = "one",
  INVTYPE_WEAPONOFFHAND = "one", INVTYPE_SHIELD = "shield", INVTYPE_HOLDABLE = "holdable" }
local FISHING_POLE = 20
local function kindOf(item)
  if not item then return nil end
  local _, _, _, loc, _, class, subclass = C_Item.GetItemInfoInstant(item.link or item.id)
  if class == 2 and subclass == FISHING_POLE then return nil end
  return KINDS[loc], loc
end
local MAIN_LOCS = { INVTYPE_2HWEAPON = true, INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true }
local OFF_LOCS = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true }
local function fits(item, hand)
  local kind, loc = kindOf(item)
  return kind ~= nil and (hand == "main" and MAIN_LOCS or OFF_LOCS)[loc] == true
end

local function itemLevel(item)
  local level = item.link and C_Item.GetDetailedItemLevelInfo and C_Item.GetDetailedItemLevelInfo(item.link)
  if not level and GetItemInfo then level = select(4, GetItemInfo(item.id)) end
  return tonumber(level) or 0
end

-- The name as the link shows it, random suffix included ("Soldier's Shield of Stamina"): /equipslot needs that one.
local function nameOf(item)
  local name = item.link and item.link:match("|h%[(.-)%]|h")
  if not name and GetItemInfo then name = GetItemInfo(item.id) end
  return name
end

local function canWield(item)
  if C_PlayerInfo and C_PlayerInfo.CanUseItem and C_PlayerInfo.CanUseItem(item.id) == false then return false end
  local needed = GetItemInfo and select(5, GetItemInfo(item.id))
  local level = UnitLevel and UnitLevel("player")
  return not (type(needed) == "number" and type(level) == "number" and needed > level)
end

local function bagItems()
  local items = {}
  if not (C_Container and C_Container.GetContainerNumSlots) then return items end
  for bag = 0, NUM_BAG_SLOTS or 4 do
    for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      items[#items + 1] = fromLink(info and info.hyperlink)
    end
  end
  return items
end

local function best(items, test)
  local found, foundLevel
  for _, item in ipairs(items) do
    if test(item) and canWield(item) and (not found or itemLevel(item) > foundLevel) then
      found, foundLevel = item, itemLevel(item)
    end
  end
  return found
end

-- Still yours: worn or in your bags. A sold or banked weapon can't be equipped by the macro any more.
local function owned(item)
  if same(worn(MAIN), item) or same(worn(OFF), item) then return true end
  return (C_Item.GetItemCount and C_Item.GetItemCount(item.id) or 0) > 0
end

-- Macros --------------------------------------------------------------------------------------------------------------
local function markerSet(body)
  for line in (body or ""):gmatch("[^\r\n]+") do
    local n = tonumber(trim(line):lower():match("^#set ?(%d)$"))
    if n and n >= 1 and n <= MAX_SETS then return n end
  end
end

-- Every swap macro as { index, name, set }: by its marker line, or a character macro by the name we gave it (so one
-- the player emptied fills again) while that set exists.
local function swapMacros(count)
  local found = {}
  local numAccount, numChar = GetNumMacros()
  local accountMax = MAX_ACCOUNT_MACROS or 120
  local function scan(first, last, perChar)
    for index = first, last do
      local name, _, body = GetMacroInfo(index)
      local n = markerSet(body)
      if not n and perChar and name then
        local byName = tonumber(name:match("^Set (%d) OFAE$") or name:match("^OFAE? Set (%d)$"))
        if byName and byName <= count then n = byName end
      end
      if name and n then found[#found + 1] = { index = index, name = name, set = n } end
    end
  end
  scan(1, numAccount or 0, false)
  scan(accountMax + 1, accountMax + (numChar or 0), true)
  return found
end

-- name -> id of every weapon you own; false when two different items share a name (only the id tells them apart)
local function ownedNames()
  local names = {}
  local items = bagItems()
  items[#items + 1] = worn(MAIN)
  items[#items + 1] = worn(OFF)
  for _, item in ipairs(items) do
    local name = kindOf(item) and nameOf(item)
    if name then
      if names[name] == nil then names[name] = item.id elseif names[name] ~= item.id then names[name] = false end
    end
  end
  return names
end

local function equipArg(item, names, ids)
  local name = not ids and nameOf(item)
  if name and not name:find(";", 1, true) and (names[name] == nil or names[name] == item.id) then return name end
  return "item:" .. item.id
end

-- Lines we write and rewrite: the marker, a #show(tooltip) naming nothing or item:<id>, /equipslot 16|17, and an old-style
-- /use or /equip of a weapon or shield (it would fight the /equipslot lines). Everything else is the player's and stays.
local SWAP_LOCS = { INVTYPE_2HWEAPON = true, INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true,
  INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true }
local function showArg(text)
  local lower = text:lower()
  if lower:find("^#showtooltip") then return trim(text:sub(13)) end
  if lower == "#show" or lower:find("^#show%s") then return trim(text:sub(6)) end
end
local function isOurs(line)
  local text = trim(line)
  if markerSet(text) then return true end
  local show = showArg(text)
  if show then return show == "" or show:lower():match("^item:%d+$") ~= nil end
  local lower = text:lower()
  if lower:match("^/equipslot%s+1[67]%s") then return true end
  local command, arg = text:match("^(/%a+)%s+(.+)$")
  command = command and command:lower()
  if (command == "/use" or command == "/equip") and not arg:find("[%[;]") and not arg:find("^%d") then
    return SWAP_LOCS[select(4, C_Item.GetItemInfoInstant(arg))] == true
  end
  return false
end

-- What the button shows: the piece that makes this set what it is (the shield, else the two-hander, else the second weapon).
local function showItem(set)
  if set.off and kindOf(set.off) == "shield" then return set.off end
  if set.main and kindOf(set.main) == "two" then return set.main end
  return set.off or set.main
end

local function buildBody(n, set, old, names, ids)
  local kept, ownShow = {}, nil
  for line in (old or ""):gmatch("[^\r\n]+") do
    if not isOurs(line) then
      if not ownShow and showArg(trim(line)) then ownShow = trim(line) else kept[#kept + 1] = line end
    end
  end
  local show = showItem(set)
  local lines = { ownShow or (show and "#showtooltip item:" .. show.id or "#showtooltip"), marker(n) }
  -- main hand first: from a two-hander to sword and board, the sword frees the off hand for the shield
  if set.main then lines[#lines + 1] = "/equipslot " .. MAIN .. " " .. equipArg(set.main, names, ids) end
  if set.off then lines[#lines + 1] = "/equipslot " .. OFF .. " " .. equipArg(set.off, names, ids) end
  for _, line in ipairs(kept) do lines[#lines + 1] = line end
  return table.concat(lines, "\n")
end

-- Writing -------------------------------------------------------------------------------------------------------------
local frame = CreateFrame("Frame")
local waiting, hookedMacroFrame, warned = false, false, {}
local listeners = {}
local function changed() for _, fn in ipairs(listeners) do fn() end end

local writeMacros
writeMacros = function()
  if InCombatLockdown and InCombatLockdown() then
    waiting = true
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    return
  end
  -- the open macro editor saves its own text over ours when it closes; write after that
  if MacroFrame and MacroFrame:IsShown() then
    waiting = true
    if not hookedMacroFrame then
      hookedMacroFrame = true
      MacroFrame:HookScript("OnHide", function() if waiting then C_Timer.After(0, writeMacros) end end)
    end
    return
  end
  waiting = false
  local db = store()
  local names = ownedNames()
  local strip = db.strip or {}
  for _, macro in ipairs(swapMacros(db.count)) do
    local set = db.sets[macro.set]
    local _, _, body = GetMacroInfo(macro.index)
    if set and (not isEmpty(set) or strip[macro.set]) then
      local new = buildBody(macro.set, set, body, names)
      if #new > MACRO_LIMIT then new = buildBody(macro.set, set, body, names, true) end
      if #new > MACRO_LIMIT then
        if not warned[macro.name] then
          warned[macro.name] = true
          say(L["The macro \"%s\" is too long for the weapon lines (255 characters). Shorten it and it updates."]:format(macro.name))
        end
      elseif new ~= body then
        EditMacro(macro.index, nil, nil, new)
      end
    end
  end
  db.strip = nil
end

-- Filling the sets ----------------------------------------------------------------------------------------------------
-- Once per character: set 1 is what you wear, set 2 the other style from your bags (a shield with your one-hander if
-- you hold none, else a two-hander, else a second weapon if you can dual wield).
local function autoFill(db)
  local main, off = worn(MAIN), worn(OFF)
  if main and not kindOf(main) then main = nil end
  if off and not kindOf(off) then off = nil end
  if not (main or off) then return end -- nothing worn yet: try again next time
  db.filled = true
  local mine, other = 1, 2
  if not isEmpty(db.sets[1]) and isEmpty(db.sets[2]) then mine = nil
  elseif isEmpty(db.sets[1]) and not isEmpty(db.sets[2]) then mine, other = nil, 1 end
  if mine and isEmpty(db.sets[mine]) then db.sets[mine] = { main = main, off = off } end
  if not isEmpty(db.sets[other]) then return end
  local bags = bagItems()
  if kindOf(off) ~= "shield" then
    local shield = best(bags, function(item) return kindOf(item) == "shield" end)
    local weapon = (kindOf(main) == "one" and fits(main, "main")) and main
      or best(bags, function(item) return kindOf(item) == "one" and fits(item, "main") end)
    if shield and weapon then db.sets[other] = { main = weapon, off = shield } end
  else
    local two = best(bags, function(item) return kindOf(item) == "two" end)
    if two then
      db.sets[other] = { main = two }
    elseif CanDualWield and CanDualWield() and kindOf(main) == "one" then
      local second = best(bags, function(item) return kindOf(item) == "one" and fits(item, "off") end)
      if second then db.sets[other] = { main = main, off = second } end
    end
  end
end

-- Worn in this hand as a set item already, so wearing it is a swap, not something new. A second copy in the other hand
-- (a pair of the same dagger) counts only if a set has it in this hand.
local function inSets(db, item, hand)
  local otherHand = hand == "main" and "off" or "main"
  local pair = same(worn(HANDS[otherHand]), item)
  for n = 1, db.count do
    if same(db.sets[n][hand], item) or (not pair and same(db.sets[n][otherHand], item)) then return true end
  end
  return false
end

-- When several sets hold different items of this kind (a rogue's fast and slow dagger), only the set being worn
-- changes: the one whose item just came off this hand, else the one whose other half is still worn, else the weakest.
local function narrow(db, targets, hand, before)
  local first = db.sets[targets[1]][hand]
  local shared = true
  for i = 2, #targets do if not same(db.sets[targets[i]][hand], first) then shared = false end end
  if shared then return targets end
  local otherHand = hand == "main" and "off" or "main"
  local otherWorn = worn(HANDS[otherHand])
  local function keep(test)
    local out = {}
    for _, n in ipairs(targets) do if test(db.sets[n]) then out[#out + 1] = n end end
    return #out > 0 and out
  end
  local cameOff = before[HANDS[hand]]
  local out = (cameOff and keep(function(set) return set[hand].id == cameOff end))
    or (otherWorn and keep(function(set) return same(set[otherHand], otherWorn) end))
  if out then return out end
  local weakest
  for _, n in ipairs(targets) do
    if not weakest or itemLevel(db.sets[n][hand]) < itemLevel(weakest) then weakest = db.sets[n][hand] end
  end
  return keep(function(set) return same(set[hand], weakest) end)
end

-- A kind no set holds in that hand: the set missing exactly this hand next to the other half you wear, else an
-- empty set, else one whose shape it fits (a two-hander with a set without shield, a one-hander or shield with a set
-- without two-hander).
local function fallback(db, hand, kind)
  local otherHand = hand == "main" and "off" or "main"
  if kind ~= "two" then
    local otherWorn = worn(HANDS[otherHand])
    for n = 1, db.count do
      if not db.sets[n][hand] and same(db.sets[n][otherHand], otherWorn) then return n end
    end
  end
  for n = 1, db.count do if isEmpty(db.sets[n]) then return n end end
  for n = 1, db.count do
    local set = db.sets[n]
    if kind == "two" then
      if kindOf(set.off) ~= "shield" then return n end
    elseif kindOf(set.main) ~= "two" then
      return n
    end
  end
end

-- A newly worn weapon replaces the item of the same kind in the sets, if at least as good, so trying on an old weapon
-- never takes over a macro. Only hands that just changed count, and only an item no set holds yet.
local function learn(db, hands, before)
  local notes = {}
  for _, slot in ipairs({ MAIN, OFF }) do
    local hand = slot == MAIN and "main" or "off"
    local item = hands[slot] and worn(slot)
    local kind = kindOf(item)
    if kind and kind ~= "holdable" and not inSets(db, item, hand) then
      local targets = {}
      for n = 1, db.count do
        if db.sets[n][hand] and kindOf(db.sets[n][hand]) == kind then targets[#targets + 1] = n end
      end
      if #targets > 1 then targets = narrow(db, targets, hand, before) end
      if #targets == 0 then targets = { fallback(db, hand, kind) } end
      for _, n in ipairs(targets) do
        local set = db.sets[n]
        local was = set[hand]
        if not was or itemLevel(item) >= itemLevel(was) then
          set[hand] = item
          -- a two-hander fills both hands when the game emptied the off hand too
          if kind == "two" and hand == "main" and not worn(OFF) then set.off = nil end
          notes[#notes + 1] = L["Set %d now uses %s"]:format(n, item.link or nameOf(item) or "?")
        end
      end
    end
  end
  if #notes > 0 then say(table.concat(notes, ". ") .. ".") end
end

-- Scheduling ----------------------------------------------------------------------------------------------------------
local pendingHands, lastWorn, scheduled = {}, {}, false

local function process()
  scheduled = false
  if not Q.Get("weaponSwap") then return end
  local hands, before = pendingHands, lastWorn
  local main, off = worn(MAIN), worn(OFF)
  pendingHands, lastWorn = {}, { [MAIN] = main and main.id, [OFF] = off and off.id }
  local db = store()
  local macros = swapMacros(db.count)
  if #macros == 0 then db.strip = nil; changed(); return end
  for _, macro in ipairs(macros) do
    if macro.set > db.count then db.count = macro.set end -- typing #set4 into a macro asks for set 4
  end
  db = store()
  if not db.filled then autoFill(db) end
  if (hands[MAIN] or hands[OFF]) and Q.Get("weaponSwapAutoUpdate") then learn(db, hands, before) end
  writeMacros()
  changed()
end

local function schedule(delay)
  if scheduled then return end
  scheduled = true
  C_Timer.After(delay or 0.3, process)
end

frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
frame:RegisterEvent("UPDATE_MACROS")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:SetScript("OnEvent", function(_, event, slot)
  if event == "PLAYER_EQUIPMENT_CHANGED" then
    if slot ~= MAIN and slot ~= OFF then return end
    pendingHands[slot] = true
  elseif event == "PLAYER_REGEN_ENABLED" then
    frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
    if not waiting then return end
  elseif event == "PLAYER_ENTERING_WORLD" then
    frame:UnregisterEvent("PLAYER_ENTERING_WORLD")
  end
  schedule(event == "PLAYER_REGEN_ENABLED" and 0 or 0.3)
end)
Q.On("weaponSwap", function(on) if on then schedule(0) end end)

-- Editor actions (Modules/Interface/WeaponSwapView.lua) -----------------------------------------------------------------
local function edited(db, n)
  if isEmpty(db.sets[n]) then db.strip = db.strip or {}; db.strip[n] = true end
  if Q.Get("weaponSwap") then writeMacros() end
  changed()
end

local function blocked()
  if InCombatLockdown and InCombatLockdown() then say(L["Leave combat first."]); return true end
  -- a new or deleted macro moves the others' indexes, and the open editor saves back to the index it had
  if MacroFrame and MacroFrame:IsShown() then say(L["Close the macro window first."]); return true end
end

enhancer.WeaponSwap = {
  MAX_SETS = MAX_SETS, MIN_SETS = MIN_SETS, marker = marker, macroName = macroName,
  owned = owned, store = store, process = process,
  onChange = function(fn) listeners[#listeners + 1] = fn end,
  macros = function() return swapMacros(store().count) end,
  charMacrosFull = function()
    local _, numChar = GetNumMacros()
    return (numChar or 0) >= (MAX_CHARACTER_MACROS or 18)
  end,

  -- Puts an item in a hand and keeps the set wearable: a two-hander empties the off hand and the other way round.
  assign = function(n, hand, item)
    if not fits(item, hand) then
      return false, hand == "main" and L["That can't go in the main hand."] or L["That can't go in the off hand."]
    end
    local db = store()
    local set = db.sets[n]
    set[hand] = item
    if hand == "main" and kindOf(item) == "two" then set.off = nil end
    if hand == "off" and kindOf(set.main) == "two" then set.main = nil end
    edited(db, n)
    return true
  end,
  clear = function(n, hand)
    local db = store()
    db.sets[n][hand] = nil
    edited(db, n)
  end,
  clearSet = function(n)
    local db = store()
    db.sets[n] = {}
    edited(db, n)
  end,
  useEquipped = function(n)
    local main, off = worn(MAIN), worn(OFF)
    main, off = kindOf(main) and main or nil, kindOf(off) and off or nil
    if not (main or off) then say(L["You have no weapons equipped."]); return end
    local db = store()
    db.sets[n] = { main = main, off = off }
    edited(db, n)
  end,
  addSet = function()
    local db = store()
    if db.count >= MAX_SETS then return end
    db.count = db.count + 1
    db.sets[db.count] = {}
    changed()
  end,
  -- Only the last set goes, so the others keep their numbers. Our Set N OFAE macro goes with it while it holds only
  -- our lines; a macro the player wrote the #setN line into is theirs: they take the line out first.
  removeSet = function()
    local db = store()
    local n = db.count
    if n <= MIN_SETS or blocked() then return end
    local ours = {}
    for _, macro in ipairs(swapMacros(n)) do
      if macro.set == n then
        local _, _, body = GetMacroInfo(macro.index)
        local onlyOurs = macro.name == macroName(n) and macro.index > (MAX_ACCOUNT_MACROS or 120)
        for line in (body or ""):gmatch("[^\r\n]+") do if not isOurs(line) then onlyOurs = false end end
        if onlyOurs then
          ours[#ours + 1] = macro.index
        elseif markerSet(body) then
          say(L["The macro \"%s\" uses %s. Take that line out first."]:format(macro.name, marker(n)))
          return
        end
      end
    end
    table.sort(ours, function(a, b) return a > b end) -- highest first: deleting shifts the indexes after it
    for _, index in ipairs(ours) do DeleteMacro(index) end
    db.sets[n], db.count = nil, n - 1
    if db.strip then db.strip[n] = nil end
    changed()
  end,
  -- The missing swap macros as character macros; the next pass fills them.
  createMacros = function()
    if blocked() then return end
    local db = store()
    local have = {}
    for _, macro in ipairs(swapMacros(db.count)) do have[macro.set] = true end
    local _, numChar = GetNumMacros()
    local room = (MAX_CHARACTER_MACROS or 18) - (numChar or 0)
    for n = 1, db.count do
      if not have[n] then
        if room <= 0 then say(L["No free character macro slot."]); break end
        CreateMacro(macroName(n), AUTO_ICON, marker(n), true)
        room = room - 1
      end
    end
    schedule(0)
    changed()
  end,
}

local _, enhancer = ...
local FLT = enhancer.OneForAll
local RT = enhancer.RollTracker
if not (FLT and RT and LOOT_ITEM and LOOT_ITEM_SELF) then return end
local Q, L = FLT.QoL, FLT.L

-- Roll Tracker, second half: who looted what (with CSV lines), the Need / Greed rolls of every group (OneForAll's own parser,
-- FLT.LootRolls, fed into an Enhancer container so it also works outside dungeons) and player notes.
-- Saved account-wide in OneForAllEnhancerRollTracker = { chars = { [GUID] = { loot = { entries }, rolls = { rolls = { LootRolls
-- entries } } } }, notes = { [realm] = { [name] = text } } }: loot and rolls per character, notes shared by all characters of a realm.
local LT = { undo = {} }
enhancer.RollTrackerLoot = LT

local store, char
local function data()
  if not char then
    if type(OneForAllEnhancerRollTracker) ~= "table" then OneForAllEnhancerRollTracker = {} end
    store = OneForAllEnhancerRollTracker
    store.loot, store.rolls = nil, nil -- the old shared lists: no way to tell which character recorded what
    store.notes = type(store.notes) == "table" and store.notes or {}
    store.chars = type(store.chars) == "table" and store.chars or {}
    -- by GUID: on WoW Forever characters share first names. The first to log in takes over the old "realm-name" entry.
    local old = (GetRealmName() or "") .. "-" .. (GetUnitName("player") or "")
    local key = FLT.CharKey and FLT.CharKey() or old
    if type(store.chars[key]) ~= "table" and type(store.chars[old]) == "table" then
      store.chars[key], store.chars[old] = store.chars[old], nil
    end
    char = type(store.chars[key]) == "table" and store.chars[key] or {}
    char.loot = type(char.loot) == "table" and char.loot or {}
    char.rolls = type(char.rolls) == "table" and char.rolls or {}
    store.chars[key] = char
  end
  return char
end
local function changed() if LT.OnChange then LT.OnChange() end end

function LT.Enabled() return RT.Enabled() and Q.Get("rollLoot") and true or false end
function LT.RollsEnabled() return RT.Enabled() and Q.Get("rollLootRolls") and true or false end
function LT.List() return data().loot end
function LT.RollContainer() return data().rolls end

-- Loot rolls ------------------------------------------------------------------------------------------------------------------
-- OneForAll reads "Gewonnen von NAME: ITEM" (German client) up to the last ": ", which cuts items like "Muster: Robe" in
-- two, and the roll never ends. A no-break space after the colon in the item's name keeps the name whole.
local LR = FLT.LootRolls
if LR and LR.OnChat then
  local onChat = LR.OnChat
  function LR.OnChat(container, text)
    if type(text) == "string" then
      text = text:gsub("|h%[[^%]|]*%]|h", function(name) return (name:gsub(": ", ":\194\160")) end)
    end
    return onChat(container, text)
  end
end

LT.STALE = 300 -- seconds; no roll runs that long
-- Rolls whose winner line never came: the best roll won (need before greed). A tie or no known roll stays open.
function LT.Settle()
  for _, entry in ipairs(data().rolls.rolls or {}) do
    if not entry.done and time() - (entry.t or 0) > LT.STALE then
      local winner, top, tie
      for _, player in ipairs(entry.p or {}) do
        local rank = player.r and player.r + (player.k == "need" and 1000 or 0)
        if rank and (not top or rank > top) then winner, top, tie = player.n, rank, false
        elseif rank and rank == top then tie = true end
      end
      if winner and not tie then entry.done, entry.winner = true, winner end
    end
  end
end

-- Loot lines ----------------------------------------------------------------------------------------------------------------
-- "x3" lines first: the plain pattern would read "item|rx3" as the item.
local OTHERS, MINE = {}, {}
for _, format in ipairs({ LOOT_ITEM_MULTIPLE or false, LOOT_ITEM }) do if format then OTHERS[#OTHERS + 1] = RT.Pattern(format, true) end end
for _, format in ipairs({ LOOT_ITEM_SELF_MULTIPLE or false, LOOT_ITEM_SELF }) do if format then MINE[#MINE + 1] = RT.Pattern(format, true) end end

-- name, item link and count of a loot chat line, or nil
function LT.Parse(text)
  for _, pattern in ipairs(OTHERS) do
    local name, item, count = text:match(pattern)
    if name then return name, item, tonumber(count) end
  end
  for _, pattern in ipairs(MINE) do
    local item, count = text:match(pattern)
    if item then return GetUnitName("player"), item, tonumber(count) end
  end
end

local function tracked()
  if IsInRaid() then
    return Q.Get(GetNumGroupMembers() <= 10 and "rollLootSmallRaid" or "rollLootBigRaid")
  elseif IsInGroup() then
    return Q.Get("rollLootParty")
  end
  return Q.Get("rollLootSolo")
end

function LT.Whitelist()
  local ids = {}
  for id in tostring(Q.Get("rollLootWhitelist") or ""):gmatch("%d+") do ids[id] = true end
  return ids
end

local itemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
function LT.Add(name, item, count)
  if not (name and item and LT.Enabled() and tracked()) then return end
  local link = item:match("|H(item:[^|]+)|h") or item
  local itemName, itemLink, rarity, level, _, _, _, _, _, icon, price, class = itemInfo(link)
  itemLink = itemLink or item:gsub("|rx%d+$", "|r")
  local id = itemLink:match("item:(%d+)")
  count = count or tonumber(item:match("|rx(%d+)$")) or 1
  local rarities, types = Q.Get("rollLootRarity") or {}, Q.Get("rollLootTypes") or {}
  if not ((rarity and rarities[rarity]) or (class and types[class]) or (id and LT.Whitelist()[id])) then return end
  local _, members = RT.GroupList()
  local entry = { name = name, class = members[name] and members[name].class, time = time(), id = tonumber(id), link = itemLink,
    itemName = itemName, rarity = rarity, level = level, icon = icon, price = price, type = class, count = count }
  local list = data().loot
  local max = Q.Get("rollLootMax") or 1000
  while #list >= max do table.remove(list, 1) end
  list[#list + 1] = entry
  if LT.OnAdd then LT.OnAdd(entry) end
  changed()
  return entry
end

function LT.Clear()
  local list = data().loot
  if #list == 0 then return end
  LT.undo, data().loot = list, {}
  changed()
end
function LT.Undo()
  if #LT.undo == 0 then return end
  data().loot, LT.undo = LT.undo, {}
  changed()
end
function LT.CanUndo() return #data().loot == 0 and #LT.undo > 0 end

-- The newest `count` loots of one player.
function LT.PastLoot(name, count)
  local found, list = {}, data().loot
  for index = #list, 1, -1 do
    if list[index].name == name then
      found[#found + 1] = list[index]
      if #found == count then break end
    end
  end
  return found
end

-- CSV: every %word% of the format becomes that value of the entry; %% is a plain %, unknown words stay as typed.
local classInfo = (C_Item and C_Item.GetItemClassInfo) or GetItemClassInfo
LT.DEFAULT_CSV = "%yy%-%mm%-%dd%;%HH%:%MM%;%name%;%iid%;%icount%"
local DATE_WORDS = { "yy", "mm", "dd", "HH", "MM", "SS" } -- each is also its date() code: %yy% → date("%y")
function LT.CSVLine(entry, format)
  local t = entry.time or 0
  local item = {
    name = entry.name, class = entry.class or "", timestamp = t,
    iid = entry.id or "", icount = entry.count or 1, ilevel = entry.level or "", iprice = entry.price or "",
    iname = entry.itemName or (entry.link and entry.link:match("%[(.-)%]")) or "",
    irarity = entry.rarity or "", iraritytxt = entry.rarity and _G["ITEM_QUALITY" .. entry.rarity .. "_DESC"] or "",
    itype = entry.type or "", itypetxt = entry.type and classInfo and classInfo(entry.type) or "",
  }
  item[""] = "%"
  for _, word in ipairs(DATE_WORDS) do item[word] = date("%" .. word:sub(1, 1), t) end
  for word, value in pairs(item) do item[word] = tostring(value) end
  return (tostring(format or Q.Get("rollLootCSV") or LT.DEFAULT_CSV):gsub("%%(%w*)%%", item))
end
function LT.CSV()
  local lines = {}
  for index, entry in ipairs(data().loot) do lines[index] = LT.CSVLine(entry) end
  return table.concat(lines, "\n")
end

-- Notes ---------------------------------------------------------------------------------------------------------------------
local function notes()
  local realm = GetRealmName() or ""
  data()
  local all = store.notes
  all[realm] = all[realm] or {}
  return all[realm]
end
function LT.Note(name) return name and notes()[name] end
function LT.SetNote(name, text)
  if not name then return end
  notes()[name] = text and text ~= "" and text or nil
  changed()
end
function LT.ClearNotes() wipe(notes()); changed() end
function LT.PrintNotes()
  local names = {}
  for name in pairs(notes()) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do RT.Info(name .. ": " .. notes()[name]) end
end

local tooltipTypes = Enum and Enum.TooltipDataType
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and tooltipTypes and tooltipTypes.Unit then
  TooltipDataProcessor.AddTooltipPostCall(tooltipTypes.Unit, function(frame)
    if frame ~= GameTooltip or not RT.Enabled() or not store then return end
    local _, unit = frame:GetUnit()
    unit = FLT.Str and FLT.Str(unit) or unit
    if issecretvalue and issecretvalue(unit) then return end
    local note = unit and UnitIsPlayer(unit) and LT.Note(GetUnitName(unit))
    if note then frame:AddLine(note, 1, 0.82, 0, true) end
  end)
end

-- Events --------------------------------------------------------------------------------------------------------------------
local function plain(text) if FLT.Str then return FLT.Str(text) end return type(text) == "string" and text or nil end
local dungeon
function LT.OnEvent(_, event, text, isReload)
  if event == "PLAYER_ENTERING_WORLD" then
    local _, kind, _, _, _, _, _, id = GetInstanceInfo()
    if kind ~= "party" then
      if not UnitIsDeadOrGhost("player") then dungeon = nil end
      return
    end
    local previous = dungeon
    dungeon = id
    if text or isReload or not id or previous == id or not Q.Get("rollClearOnDungeon") then return end
    RT.StopCountdown()
    RT.lastItem = nil
    LT.RollContainer().rolls = {}
    LT.Clear()
    RT.Clear()
    return
  end
  if event == "PLAYER_LOGIN" then data(); LT.Settle(); LT.Apply(); return end
  local LR = FLT.LootRolls
  if event == "START_LOOT_ROLL" then
    if LR and LT.RollsEnabled() then LR.OnStart(data().rolls, text); changed() end
    return
  end
  text = plain(text)
  if not text then return end
  if LR and LT.RollsEnabled() and LR.OnChat(data().rolls, text) then changed(); return end
  local name, item, count = LT.Parse(text)
  if name then LT.Add(name, item, count) end
end
local events = CreateFrame("Frame")
events:SetScript("OnEvent", LT.OnEvent)
events:RegisterEvent("PLAYER_LOGIN")
function LT.Apply()
  if not store then return end
  if RT.Enabled() then events:RegisterEvent("PLAYER_ENTERING_WORLD") else events:UnregisterEvent("PLAYER_ENTERING_WORLD") end
  if LT.Enabled() or LT.RollsEnabled() then events:RegisterEvent("CHAT_MSG_LOOT") else events:UnregisterEvent("CHAT_MSG_LOOT") end
  if LT.RollsEnabled() then events:RegisterEvent("START_LOOT_ROLL") else events:UnregisterEvent("START_LOOT_ROLL") end
  changed()
end
RT.appliers[#RT.appliers + 1] = LT.Apply
Q.On("rollLoot", LT.Apply)
Q.On("rollLootRolls", LT.Apply)

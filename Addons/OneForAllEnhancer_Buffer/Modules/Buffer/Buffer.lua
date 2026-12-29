local _, enhancer = ...
local FLT = enhancer.OneForAll
local D = enhancer.BufferData
if not (FLT and FLT.QoL and D) then return end
local Q = FLT.QoL
local function N(s) return s end -- marks a text that is translated where it is shown

-- Buffer: picks the next missing buff for the mouse wheel (BufferCast.lua casts it). The scan walks the units
-- (target, you and your pet, then party or raid) and for each the buff list in order; the first missing buff wins.
local B = {}
enhancer.Buffer = B
-- party and raid are the damage templates, so their saved buffs survive; a role template starts as a copy of its base
B.TEMPLATES = { { key = "solo", label = N"Solo" },
  { key = "partyTank", label = N"Party (Tank)", base = "party" }, { key = "party", label = N"Party (DD)" },
  { key = "partyHeal", label = N"Party (Heal)", base = "party" },
  { key = "raidTank", label = N"Raid (Tank)", base = "raid" }, { key = "raid", label = N"Raid (DD)" },
  { key = "raidHeal", label = N"Raid (Heal)", base = "raid" } }
B.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local FAMILY_LABELS = { [2862] = N"Sharpening Stones", [3239] = N"Weightstones", [20745] = N"Mana Oils",
  [20744] = N"Wizard Oils" }
local LEVEL_ALLOWANCE = 10 -- a rank may be up to 10 levels above the target

local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  local info = GetSpellInfo and GetSpellInfo(id)
  if type(info) == "table" then return info.name end
  return info
end
B.SpellName = spellName

local function itemCount(id)
  local count = C_Item and C_Item.GetItemCount or GetItemCount
  return count and count(id) or 0
end
B.ItemCount = itemCount

function B.BestItem(entry)
  for index = #entry.items, 1, -1 do
    local id = entry.items[index]
    if itemCount(id) > 0 then return id end
  end
end

local function playerClass() return select(2, UnitClass("player")) end

-- Saved per character, like OneForAll's own buff list: templates[name][key] = { on, selfOnly, mh, oh, classes, roleOnly, roles }.
-- Kept by GUID: on WoW Forever characters with the same first name share OneForAllCharDB.
function B.Settings()
  local settings = enhancer.CharData(enhancer.Standalone and OneForAllEnhancerCharDB or OneForAllCharDB, "enhancerBuffer")
  if not settings then
    B.scratch = B.scratch or { templates = {}, paladin = { blessings = {} } }
    return B.scratch
  end
  settings.templates = settings.templates or {}
  settings.paladin = settings.paladin or {}
  settings.paladin.blessings = settings.paladin.blessings or {}
  return settings
end

function B.Key(entry) return entry.custom and ("custom:" .. entry[1]) or entry.items and ("item:" .. entry.items[1]) or ("spell:" .. entry[1]) end
function B.Kind(entry) return entry.kind or entry[2] end

function B.CanSetRebuffTime(entry)
  local kind = B.Kind(entry)
  return (kind == "group" or kind == "self") and not (entry.aura or entry.pet or entry.conjure)
end

local function validRebuffTime(seconds)
  return type(seconds) == "number" and seconds >= 0 and seconds <= 600 and seconds == math.floor(seconds)
end

function B.GetRebuffTime(entry)
  local timers = Q.Get("bufferRebuffTimes")
  local character = type(timers) == "table" and timers[UnitGUID("player")]
  local seconds = type(character) == "table" and character[B.Key(entry)]
  if validRebuffTime(seconds) then return seconds end
end

function B.SetRebuffTime(entry, seconds)
  if seconds ~= nil and not validRebuffTime(seconds) then return false end
  local guid = UnitGUID("player")
  if not guid or not B.CanSetRebuffTime(entry) then return false end
  if B.GetRebuffTime(entry) == seconds then return true end
  local saved = Q.Get("bufferRebuffTimes")
  local timers = type(saved) == "table" and CopyTable(saved) or {}
  local character = type(timers[guid]) == "table" and timers[guid] or {}
  character[B.Key(entry)] = seconds
  timers[guid] = next(character) and character or nil
  Q.Set("bufferRebuffTimes", timers)
  return true
end

function B.Options(entry, template)
  local templates = B.Settings().templates
  template = template or Q.Get("bufferTemplate")
  if not templates[template] then
    local base
    for _, t in ipairs(B.TEMPLATES) do if t.key == template then base = t.base and templates[t.base] end end
    templates[template] = base and CopyTable(base) or {}
  end
  local key = B.Key(entry)
  local options = templates[template][key]
  if not options then
    local skip = entry.skip or ""
    options = { on = entry.bless ~= nil, mh = true, oh = false, classes = { PET = not skip:find("PET", 1, true) } }
    for _, class in ipairs(B.CLASSES) do options.classes[class] = not skip:find(class, 1, true) end
    templates[template][key] = options
  end
  -- added later: saved buffs get the role filter too, off
  options.roleOnly = options.roleOnly or false
  options.roles = options.roles or { TANK = true, HEALER = true, DAMAGER = true }
  return options
end

function B.Label(entry)
  if entry.custom then return spellName(entry[1]) or entry.name end
  if entry == D.awareness then return spellName(entry[1]) or FLT.L["Magical Awareness"] end
  if entry.items then
    local first = entry.items[1]
    -- in the client's language, like the spell names around it
    local label = FAMILY_LABELS[first]
    if label then return enhancer.ClientText and enhancer.ClientText(label) or FLT.L[label] end
    local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(first)
    return name or ("item:" .. first)
  end
  local name = spellName(entry[1])
  if name and name:find("%S") and not name:match("^spell:%s*%d+$") then return name end
end

-- The spell's or the first item's icon (texture id or path), nil while unknown.
function B.Icon(entry)
  if entry.custom or entry.item then return entry.icon end
  if entry.items then return C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(entry.items[1]) end
  return C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(entry[1])
end

-- Spellbook ranks: Forever gives every rank its own spell ID, so ranks are found by name.
local ranks
local function rebuildRanks()
  ranks = {}
  local book = C_SpellBook
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
  if not (book and book.GetSpellBookItemName and book.GetSpellBookItemType and bank) then return end
  local types = Enum.SpellBookItemType or {}
  for index = 1, 1000 do
    local name, sub = book.GetSpellBookItemName(index, bank)
    if not name then break end
    local kind, id = book.GetSpellBookItemType(index, bank)
    local future = kind == "FUTURESPELL" or kind == "FLYOUT" or (kind ~= nil and (kind == types.FutureSpell or kind == types.Flyout))
    if id and type(name) == "string" and not future then
      local key = name:lower()
      local list = ranks[key] or {}
      ranks[key] = list
      if type(sub) ~= "string" or sub == "" then sub = C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(id) end
      local rank = type(sub) == "string" and tonumber(sub:match("(%d+)")) or nil
      -- lowest rank first; without a rank number the spellbook position decides (index stays below 10000)
      list[#list + 1] = { id = id, rank = rank, sortKey = (rank or 0) * 10000 + index }
    end
  end
  for _, list in pairs(ranks) do
    table.sort(list, function(a, b) return a.sortKey < b.sortKey end)
    for position, rank in ipairs(list) do rank.rank = rank.rank or position end
  end
end

local list, removed, hasAwarenessItem
function B.BagsChanged()
  if not list or hasAwarenessItem == (itemCount(D.awareness.item) > 0) then return end
  list = nil
  if B.RefreshList then B.RefreshList() end
end

function B.Invalidate() ranks, list = nil, nil end

local function knownRanks(entry)
  if not ranks then rebuildRanks() end
  local name = spellName(entry[1])
  return name and ranks[name:lower()]
end

function B.BookRanks()
  if not ranks then rebuildRanks() end
  return ranks
end

function B.Known(entry)
  if entry.custom or entry.item or entry.food then return true end
  if entry.items then return true end
  local found = knownRanks(entry)
  return found ~= nil and #found > 0
end

-- Highest rank number the player knows (nil when unknown).
function B.TopRank(entry)
  local found = knownRanks(entry)
  return found and found[#found] and found[#found].rank
end

-- Highest known rank the unit can receive: rank N needs a target level of levels[N] - 10.
function B.Rank(entry, unit)
  local found = knownRanks(entry)
  if not (found and #found > 0) then return nil end
  local levels = entry.levels
  local level = unit and UnitLevel(unit) -- previews have no target level cap
  if not levels or not level or level <= 0 then return found[#found].id end
  for index = #found, 1, -1 do
    local need = levels[found[index].rank]
    if need and level + LEVEL_ALLOWANCE >= need then return found[index].id end
  end
end

-- The player's class spells, the racials and tracking they know, and the weapon items they can use.
function B.List()
  if list then return list end
  list = {}
  local class = playerClass()
  for _, entry in ipairs(D.classes[class] or {}) do list[#list + 1] = entry end
  for _, group in ipairs({ D.racial, D.tracking }) do
    for _, entry in ipairs(group) do if B.Known(entry) then list[#list + 1] = entry end end
  end
  for _, family in ipairs(D.weapon) do
    if not family.class or family.class == class then
      list[#list + 1] = family
      -- names of items not in the cache arrive later; the settings page shows them on its next refresh
      if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(family.items[1]) end
    end
  end
  list[#list + 1] = D.wellFed
  -- the order the player arranged in the buff window; the scan casts in this order too
  hasAwarenessItem = itemCount(D.awareness.item) > 0
  local offer = hasAwarenessItem
  for _, entry in ipairs(B.Settings().custom or {}) do
    -- Keep an existing custom source and its template choices instead of adding a second row.
    local same = entry[1] == D.awareness[1]
    if same then offer = false end
    if not same or entry.item ~= D.awareness.item or hasAwarenessItem then list[#list + 1] = entry end
  end
  if offer then list[#list + 1] = D.awareness end
  local order = B.Settings().order
  if type(order) == "table" then
    local rank, position = {}, {}
    for index, key in ipairs(order) do rank[key] = index end
    for index, entry in ipairs(list) do position[entry] = index end
    -- buffs not arranged yet (learned later) keep their place after the arranged ones
    table.sort(list, function(a, b)
      local ra, rb = rank[B.Key(a)] or (1000 + position[a]), rank[B.Key(b)] or (1000 + position[b])
      return ra < rb
    end)
  end
  removed = {}
  local gone = B.Settings().removed or {}
  for index = #list, 1, -1 do
    if gone[B.Key(list[index])] then table.insert(removed, 1, table.remove(list, index)) end
  end
  return list
end

-- The buffs the player took off the list: not cast, not reminded, in no template. Their settings stay saved.
function B.Removed()
  B.List()
  return removed
end

function B.SetRemoved(entry, on)
  local settings = B.Settings()
  settings.removed = settings.removed or {}
  settings.removed[B.Key(entry)] = on or nil
  list = nil
end

-- Moves a buff to a new place in the list and saves the whole order.
function B.Move(entry, index)
  local current = B.List()
  for i, other in ipairs(current) do
    if other == entry then table.remove(current, i); break end
  end
  index = math.max(1, math.min(index, #current + 1))
  table.insert(current, index, entry)
  local order = {}
  for i, other in ipairs(current) do order[i] = B.Key(other) end
  B.Settings().order = order
end

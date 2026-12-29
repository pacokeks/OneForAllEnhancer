local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.MacroPatterns and enhancer.MacroSpells and enhancer.ClientText
  and CreateMacro and EditMacro and GetMacroIndexByName and GetMacroInfo and GetNumMacros and PickupMacro) then return end
local L, Q = FLT.L, FLT.QoL
local patterns, general, spells = enhancer.MacroPatterns, enhancer.MacroGeneral, enhancer.MacroSpells
enhancer.MacroPatterns, enhancer.MacroGeneral, enhancer.MacroSpells = nil, nil, nil
local function N(s) return s end -- marks a text that is translated where it is shown

-- The macro collection: every pattern of Data/MacroPatterns.lua with every spell of Data/MacroSpells.lua. Spell names
-- come from the game, so the macros are written in the client's language. An entry is
-- { class, cat, pattern or fixed macro, spells = { first ranks }, form number }.
local M = {}
enhancer.MacroLibrary = M
M.LIMIT, M.NAME_LIMIT = 255, 16
M.CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
M.CATEGORIES = {
  { "damage", N"Damage" }, { "burst", N"Burst" }, { "heal", N"Healing" }, { "group", N"Group" }, { "defense", N"Defense" },
  { "control", N"Control" }, { "target", N"Targeting" }, { "form", N"Forms and stances" }, { "combo", N"Several spells" },
  { "pet", N"Pet" }, { "item", N"Items" },
  { "commands", N"Commands" },
}
local ORDER, LABEL = {}, {}
for index, category in ipairs(M.CATEGORIES) do ORDER[category[1]], LABEL[category[1]] = index, category[2] end

local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  return GetSpellInfo and (GetSpellInfo(id)) or nil
end
M.SpellName = spellName

function M.SpellIcon(id)
  return C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id) or GetSpellTexture and GetSpellTexture(id)
    or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Asked by name as well: only spells of the player's spell book are found that way, whatever their rank.
function M.Known(id)
  if IsPlayerSpell and IsPlayerSpell(id) then return true end
  local name = spellName(id)
  if not name then return false end
  if C_Spell and C_Spell.GetSpellInfo then return C_Spell.GetSpellInfo(name) ~= nil end
  return GetSpellInfo ~= nil and GetSpellInfo(name) ~= nil
end

function M.PlayerClass() return (select(2, UnitClass("player"))) end
function M.ClassName(class)
  if class == "GENERAL" then return L["General"] end
  return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
end
function M.CategoryName(cat) return L[LABEL[cat]] end

local function names(entry)
  local list = {}
  for i, id in ipairs(entry.spells) do list[i] = spellName(id) end
  return list
end

local function characters(text) -- UTF-8
  local list = {}
  for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do list[#list + 1] = char end
  return list
end

-- The game allows 16 characters: "Blessing of Protection" becomes "B.o.Protectio MO".
local function short(text, room)
  if #characters(text) > room then
    local words = {}
    for word in text:gsub("[:']", ""):gmatch("%S+") do words[#words + 1] = word end
    for i = 1, #words - 1 do words[i] = characters(words[i])[1] .. "." end
    text = table.concat(words)
  end
  return table.concat(characters(text), "", 1, math.min(room, #characters(text)))
end

local function baseName(entry)
  if entry.fixed then return entry.fixed[1], "" end
  local list, tag = names(entry), " " .. entry.pattern.tag
  if entry.key == "form" or entry.key == "opener" or entry.key == "shot" then list = { list[1] } end
  local room = M.NAME_LIMIT - #tag
  local each = math.floor((room - (#list - 1)) / #list)
  for i, name in ipairs(list) do list[i] = short(name, each) end
  return table.concat(list, "/"), tag
end

-- Both the worn condition and the spell name must match the game client.
local function rangedBody()
  local subclass = C_Item and C_Item.GetItemSubClassInfo or GetItemSubClassInfo
  if not subclass then return end
  local parts = {}
  for _, pair in ipairs({ { 18, 7919 }, { 2, 2480 }, { 3, 7918 }, { 16, 2764 } }) do
    local weapon, spell = subclass(2, pair[1]), spellName(pair[2])
    if not weapon or not spell then return end
    parts[#parts + 1] = "[worn:" .. weapon .. "] " .. spell
  end
  return "#showtooltip\n/cast " .. table.concat(parts, "; ")
end

local entries
-- Every macro whose spells this client knows, sorted by class, category and data order.
function M.Entries()
  if entries then return entries end
  entries = {}
  local ranged, fishing = rangedBody(), spellName(7620)
  if ranged then
    general[#general + 1] = { "Ranged attack", "damage", "Ability_Marksmanship", N"Ranged attack",
      N"Uses your equipped crossbow, bow, gun or thrown weapon.", ranged }
  end
  if fishing then
    general[#general + 1] = { "Fish", "item", "Trade_Fishing", N"Cast Fishing", N"Casts your fishing line.", "/cast " .. fishing }
  end
  for index, fixed in ipairs(general) do
    entries[#entries + 1] = { class = "GENERAL", cat = fixed[2], fixed = fixed, spells = {}, order = index }
  end
  for class, lists in pairs(spells) do
    for key, list in pairs(lists) do
      local pattern = patterns[key]
      for index, item in ipairs(list) do
        local entry = { class = class, cat = pattern.cat, key = key, pattern = pattern, order = index }
        if type(item) == "number" then entry.spells = { item }
        elseif key == "form" then entry.spells, entry.form = { item[1], item[2] }, item[3]
        else entry.spells = item end
        local complete = true
        for _, id in ipairs(entry.spells) do complete = complete and spellName(id) ~= nil end
        if complete then entries[#entries + 1] = entry end
      end
    end
  end
  local rank = { GENERAL = 0 }
  for index, class in ipairs(M.CLASSES) do rank[class] = index end
  table.sort(entries, function(a, b)
    if a.class ~= b.class then return rank[a.class] < rank[b.class] end
    if a.cat ~= b.cat then return ORDER[a.cat] < ORDER[b.cat] end
    if a.key ~= b.key then return (a.key or "") < (b.key or "") end
    return a.order < b.order
  end)
  -- macro names must differ, even between classes (account macros): the second "A.Schuss" becomes "A.Schus2"
  local taken = {}
  for _, entry in ipairs(entries) do
    local base, tag = baseName(entry)
    local name, number = base .. tag, 1
    while taken[name] do
      number = number + 1
      local list = characters(base)
      name = table.concat(list, "", 1, math.min(#list, M.NAME_LIMIT - #tag - #tostring(number))) .. number .. tag
    end
    taken[name], entry.name = true, name
  end
  return entries
end
function M.Name(entry) return entry.name end

-- Titles stand around spell names, so they follow the client's language; descriptions follow OneForAll's.
function M.Title(entry)
  if entry.fixed then
    local title = L[entry.fixed[4]]
    if entry.fixed[4] == "Macro for %s" then return title:format(entry.fixed[6]) end
    return title
  end
  return enhancer.ClientText(entry.pattern.title):format(unpack(names(entry)))
end
function M.Text(entry) return L[entry.fixed and entry.fixed[5] or entry.pattern.text] end
function M.Icon(entry)
  return entry.fixed and "Interface\\Icons\\" .. entry.fixed[3] or M.SpellIcon(entry.spells[1])
end

-- The number of a form depends on the forms learned so far (a druid's Cat Form is 2 without Aquatic Form).
local function formNumber(entry)
  local wanted = entry.spells[2] and spellName(entry.spells[2])
  for index = 1, GetNumShapeshiftForms and GetNumShapeshiftForms() or 0 do
    local id = select(4, GetShapeshiftFormInfo(index))
    if id and spellName(id) == wanted then return index end
  end
  return entry.form
end

local function template(entry) return entry.fixed and entry.fixed[6] or entry.pattern.body end
-- "name", "item" or nil: what the player has to enter for this macro
function M.Input(entry) return template(entry):match("{(name)}") or template(entry):match("{(item)}") end

-- The finished macro text, and whether the player still has to enter something. A missing input shows as <...>.
function M.Body(entry, input)
  local kind, list = M.Input(entry), names(entry)
  -- a bracket, comma or line break would become part of the macro's conditions
  input = (input or ""):gsub("[%[%],;\r\n]", ""):match("^%s*(.-)%s*$")
  local missing = kind ~= nil and input == ""
  local shown = missing and "<" .. (kind == "name" and L["Name"] or L["Item"]) .. ">" or input
  local text = template(entry):gsub("{(%w+)}", function(key)
    if key == "form" then return tostring(formNumber(entry)) end
    if key == "name" or key == "item" then return shown end
    return list[tonumber(key)]
  end)
  return text, missing
end

-- true, or false and the names of the spells the player has not learned
function M.Available(entry)
  local missing = {}
  for _, id in ipairs(entry.spells) do
    if not M.Known(id) then missing[#missing + 1] = spellName(id) end
  end
  return #missing == 0, table.concat(missing, ", ")
end

-- query = { class = , cat = , text = , known = }; "ALL" or nil means any
function M.Filter(query)
  local result, text = {}, (query.text or ""):lower()
  for _, entry in ipairs(M.Entries()) do
    if (not query.class or query.class == "ALL" or query.class == entry.class)
      and (not query.cat or query.cat == "ALL" or query.cat == entry.cat)
      and (text == "" or (M.Title(entry) .. "\n" .. M.Text(entry) .. "\n" .. M.Body(entry)):lower():find(text, 1, true))
      and (not query.known or M.Available(entry)) then result[#result + 1] = entry end
  end
  return result
end

-- used account macros, their maximum, used character macros, their maximum
function M.Slots()
  local limits = Constants and Constants.MacroConsts or {}
  local account, character = GetNumMacros()
  return account or 0, limits.MAX_ACCOUNT_MACROS or MAX_ACCOUNT_MACROS or 120,
    character or 0, limits.MAX_CHARACTER_MACROS or MAX_CHARACTER_MACROS or 18
end

-- The index of the macro with this name, and whether it already has this text.
function M.Find(name, body)
  local index = GetMacroIndexByName(name)
  if not index or index == 0 then return nil end
  return index, select(3, GetMacroInfo(index)) == body
end

-- Why macros cannot be written now, or nil. The game's open macro window saves its text to a slot number when it closes;
-- a new macro moves the slots, so the text would land in another macro.
function M.Locked()
  if InCombatLockdown() then return "combat" end
  if MacroFrame and MacroFrame:IsShown() then return "open" end
end

-- Writes a macro. Returns true, or false and a reason: M.Locked(), "long", "full" or "exists" (same name, other text;
-- replace = true overwrites it).
function M.Write(name, body, perCharacter, replace, icon)
  local locked = M.Locked()
  if locked then return false, locked end
  if #body > M.LIMIT then return false, "long" end
  icon = icon or 134400 -- the question mark: #showtooltip fills in the spell's icon
  local index, same = M.Find(name, body)
  if index then
    if same then return true end
    if not replace then return false, "exists" end
    EditMacro(index, name, icon, body)
    return true
  end
  local account, accountMax, character, characterMax = M.Slots()
  if perCharacter and character >= characterMax or not perCharacter and account >= accountMax then return false, "full" end
  index = CreateMacro(name, icon, body, perCharacter and true or false)
  if not index or index == 0 then return false, "full" end
  return true
end

M.REASONS = {
  combat = N"Macros cannot be changed in combat.", full = N"No free macro slot.",
  open = N"Close the game's macro window first.",
  long = N"The macro is longer than 255 characters.", input = N"Fill in the field below the macro first.",
}

function M.Create(entry, input, perCharacter, replace)
  local body, missing = M.Body(entry, input)
  if missing then return false, "input" end
  local icon = entry.fixed and not body:find("^#showtooltip") and M.Icon(entry) or nil
  return M.Write(M.Name(entry), body, perCharacter, replace, icon and GetFileIDFromPath and GetFileIDFromPath(icon) or nil)
end

-- Puts a finished macro on the cursor. False when it does not exist (with this text) yet.
function M.Pickup(name, body)
  local index, same = M.Find(name, body)
  if not same or InCombatLockdown() then return false end
  PickupMacro(index)
  return true
end

function M.Enabled() return Q.Get("macroLibrary") and true or false end

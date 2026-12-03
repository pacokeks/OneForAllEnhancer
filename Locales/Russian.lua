local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.LANGUAGES and FLT.Language and FLT.ClientLocale) then return end

local native
for _, language in ipairs(FLT.LANGUAGES) do
  if language.key == "ruRU" then native = true; break end
end
if not native then
  FLT.LANGUAGES[#FLT.LANGUAGES + 1] = { key = "ruRU", label = "Русский" }
end

local selected = FLT.Language() == "ruRU"
local client = FLT.ClientLocale() == "ruRU"
local make = enhancer.RussianStrings
local makeNames = enhancer.RussianNames
enhancer.RussianStrings, enhancer.RussianNames = nil, nil
local strings = selected and make()

if selected then
  local newFS = FLT.NewFS
  if newFS then
    function FLT.NewFS(...)
      local fs = newFS(...)
      local face, size, flags = fs:GetFont()
      -- Widgets reuse this path when resizing text, which drops the game's Cyrillic fallback.
      if face and face:lower():gsub("/", "\\") == "fonts\\frizqt__.ttf" then
        fs:SetFont("Fonts\\FRIZQT___CYR.TTF", size, flags)
      end
      return fs
    end
  end

  -- Keep the shared table because OneForAll's panels capture it as they load.
  local meta = getmetatable(FLT.L)
  local lookup = meta.__index
  meta.__index = function(t, key)
    if native then
      local value = lookup(t, key)
      if value ~= key then return value end
    end
    local value = strings[key]
    if client and value then return (value:gsub("·", FLT.DOT or "∙")) end
    return value or lookup(t, key)
  end
end

if native or not (selected or client) then return end

if selected then
  local unpack = unpack or table.unpack
  function FLT.LNum(text)
    if type(text) ~= "string" or text == "" then return text end
    local numbers = {}
    local key = text:gsub("%%", "%%%%"):gsub("%d[%d%.]*", function(number)
      local digits, period = number:match("^(.-)(%.?)$")
      numbers[#numbers + 1] = digits
      return "%s" .. period
    end)
    if not strings[key] then return text end
    local ok, value = pcall(string.format, FLT.L[key], unpack(numbers))
    return ok and value or text
  end

  function FLT.SlotText(text)
    if type(text) ~= "string" then return text end
    return (text:gsub("[^,]+", function(part)
      local space, word = part:match("^(%s*)(.-)%s*$")
      return space .. FLT.SlotWord(word)
    end))
  end
end

if client then
  local reverse
  function FLT.EnglishOf(word)
    if not word then return word end
    if not reverse then
      reverse = {}
      local catalog = strings or make()
      for key, value in pairs(catalog) do
        if not reverse[value] or key < reverse[value] then reverse[value] = key end
      end
    end
    return reverse[word] or word
  end
end

if not (client and selected and FLT.QoL.Get("russianContentNames")) then return end

local names = makeNames()
function FLT.Name(name)
  return type(name) == "string" and names[name] or name
end

local itemName = FLT.ItemName
function FLT.ItemName(id, fallback)
  local name = itemName(id, fallback)
  return name == fallback and FLT.Name(fallback) or name
end

local wings = {
  ["Scarlet Monastery: Graveyard"] = true, ["Scarlet Monastery: Library"] = true,
  ["Scarlet Monastery: Armory"] = true, ["Scarlet Monastery: Cathedral"] = true,
  ["Dire Maul: East"] = true, ["Dire Maul: North"] = true, ["Dire Maul: West"] = true,
  ["Lower Blackrock Spire"] = true, ["Upper Blackrock Spire"] = true,
}
local dungeons = {}
function FLT.DungeonName(name)
  if type(name) ~= "string" then return name end
  if wings[name] then return FLT.L[name] end
  if dungeons[name] then return dungeons[name] end
  local map = FLT.DUNGEON_MAPS and FLT.DUNGEON_MAPS[name]
  local ok, value
  if map and map.map and GetRealZoneText then ok, value = pcall(GetRealZoneText, map.map) end
  value = ok and type(value) == "string" and value ~= "" and value or names[name] or FLT.L[name]
  dungeons[name] = value
  return value
end

function FLT.PlaceText(text)
  if type(text) ~= "string" then return text end
  if names[text] then return names[text] end
  local who, where = text:match("^(.-), (.+)$")
  if not who then return FLT.ZoneName(text) end
  local zone, tail = where:match("^(.-)(%s*%(.*)$")
  if not zone then zone, tail = where, "" end
  local inside = zone:match("^inside (.+)$")
  where = inside and string.format(FLT.L["inside %s"], FLT.DungeonName(inside)) or FLT.ZoneName(zone)
  return FLT.Name(who) .. ", " .. where .. tail
end

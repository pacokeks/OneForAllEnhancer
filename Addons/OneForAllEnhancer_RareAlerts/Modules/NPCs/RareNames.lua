local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end

-- Targeting still requires the client name regardless of the display setting.
function enhancer.RareDisplayName(id, liveName)
  local english = enhancer.RareNpcIDs[id]
  if not english then return liveName end
  if not FLT.QoL.Get("rareUseWowNames") then return english end
  return liveName or enhancer.RareNpcName(id, english)
end

local names = {}
local function usable(name)
  return not (FLT.IsSecret and FLT.IsSecret(name)) and type(name) == "string" and name ~= "" and name ~= UNKNOWNOBJECT
end

-- Only cache names confirmed by the client. A later hover can resolve a cold creature cache.
function enhancer.RareNpcName(id, fallback)
  if names[id] then return names[id] end
  local locale = GetLocale and GetLocale()
  if locale == "enUS" or locale == "enGB" then return fallback end
  local api = C_TooltipInfo and C_TooltipInfo.GetHyperlink
  if api then
    local ok, data = pcall(api, "unit:Creature-0-0-0-0-" .. id .. "-0")
    local line = ok and data and data.lines and data.lines[1]
    local name = line and line.leftText
    if usable(name) then
      names[id] = name
      return name
    end
  end
  -- The scan macro needs an exact client name and passes no fallback.
  if fallback and QuestieLoader and QuestieLoader.ImportModule then
    local db = QuestieLoader:ImportModule("QuestieDB")
    if db and db.QueryNPCSingle then
      local ok, name = pcall(db.QueryNPCSingle, id, "name")
      if ok and usable(name) then return name end
    end
  end
  return fallback
end

-- Resolve only local speakers and skip ambiguous names.
local indexedMap, candidates
function enhancer.RareChatID(name)
  if not usable(name) or not (C_Map and C_Map.GetBestMapForUnit) then return end
  local map = C_Map.GetBestMapForUnit("player")
  if not map or not enhancer.RareSpawns then return end
  if map ~= indexedMap then
    indexedMap, candidates = map, {}
    for id, spawn in pairs(enhancer.RareSpawns.npc) do
      for i = 1, #spawn, 3 do
        if spawn[i] == map then candidates[#candidates + 1] = id; break end
      end
    end
  end
  local match
  for _, id in ipairs(candidates) do
    local english = enhancer.RareNpcIDs[id]
    if english == name or enhancer.RareNpcName(id, english) == name then
      if match then return end
      match = id
    end
  end
  return match
end

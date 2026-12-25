local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.QoL and H) then return end
local Q = FLT.QoL

-- What the aura rows of a bar show. The client keeps aura data from addons in combat, so the rows are Blizzard's
-- AuraContainer widgets (HealerAuraView.lua): we only hand them filters, sizes and colour curves built here.

H.DISPEL_INDEX = { Magic = 1, Curse = 2, Disease = 3, Poison = 4, Bleed = 9 } -- the client's dispel type numbers

-- Debuff types the player can remove, most important (lowest priority number) first.
function H.Removable(class)
  local list = {}
  for kind in pairs(H.DISPELS[class or ""] or {}) do list[#list + 1] = kind end
  table.sort(list, function(a, b) return H.DEBUFFS[a].priority < H.DEBUFFS[b].priority end)
  return list
end

-- Edge length of an aura icon: a share (percent) of the bar height, minus a 2 pixel gap.
function H.IconSize(barHeight, scalePercent)
  return math.max(4, math.floor(barHeight * scalePercent / 100 - 2 + 0.5))
end

local WEAKENED_SOUL = 6788

-- A restricted list can still contain public entries. Never compare a protected ID.
local function readable(value)
  return not (FLT.IsSecret and FLT.IsSecret(value)) and (not canaccesstable or type(value) ~= "table" or canaccesstable(value))
end

function H.ReadWeakenedSoul(unit, api)
  api = api or _G
  local auras = api.C_UnitAuras
  if not auras then return end
  local function matches(aura)
    return readable(aura) and type(aura) == "table" and readable(aura.spellId) and aura.spellId == WEAKENED_SOUL
  end
  if auras.GetUnitAuras then
    local ok, list = pcall(auras.GetUnitAuras, unit, "HARMFUL")
    if ok and readable(list) and type(list) == "table" then
      for _, aura in ipairs(list) do if matches(aura) then return aura end end
      if #list > 0 then return end -- an empty batch can still hide debuffs, a filled one is complete
    end
  end
  if not auras.GetAuraDataByIndex then return end
  for i = 1, 40 do
    local ok, aura = pcall(auras.GetAuraDataByIndex, unit, i, "HARMFUL")
    if not ok or (readable(aura) and not aura) then return end
    if matches(aura) then return aura end
  end
end

-- Allied aura IDs may be restricted. Let the client match the priest's short, untyped debuff then; other classes get
-- no filter, only the icon we draw ourselves while the debuff is readable (HealerAuraView.lua).
local function weakenedSoulFilter(class)
  local public = Enum and Enum.SecrecyLevel and Enum.SecrecyLevel.NeverSecret
  if public ~= nil and C_Secrets and C_Secrets.GetSpellAuraSecrecy then
    local ok, level = pcall(C_Secrets.GetSpellAuraSecrecy, WEAKENED_SOUL)
    if ok and not (FLT.IsSecret and FLT.IsSecret(level)) and level == public then
      return { includeSpellIDs = { [WEAKENED_SOUL] = true } }
    end
  end
  if class ~= "PRIEST" then return nil end
  return { isFromPlayerOrPlayerPet = true, maxDuration = 15, isBossOrRoleAura = false,
    excludeDispelTypes = { Curse = true, Disease = true, Poison = true, Magic = true, Enrage = true, Bleed = true } }
end

-- The debuff groups of a row, in display order: { key, filter, candidateFilters }.
-- Default: shield lockout, removable debuffs, then boss debuffs; with "all debuffs" every harmful aura. `shown` (always
-- shown, first) and `hidden` (never shown) are spell ID sets from the debuff lists.
function H.DebuffGroups(class, all, shown, hidden)
  local skip, extra = {}, {}
  for id in pairs(hidden or {}) do skip[id] = true end
  for id in pairs(shown or {}) do if not skip[id] then extra[id] = true; skip[id] = true end end
  local groups = {}
  if extra[WEAKENED_SOUL] then
    local filter = weakenedSoulFilter(class)
    extra[WEAKENED_SOUL] = nil
    -- All debuffs already includes other priests' casts, which the restricted filter would lose.
    if all and not (filter and filter.includeSpellIDs) then
      skip[WEAKENED_SOUL] = nil
    else
      groups[1] = { key = "OFAE_HealerWeakenedSoul", shield = true, filter = "HARMFUL", limit = 1, candidateFilters = filter }
      skip[WEAKENED_SOUL] = true
    end
  end
  skip = next(skip) and skip or nil
  if next(extra) then
    groups[#groups + 1] = { key = "OFAE_HealerDebuffsShown", filter = "HARMFUL", candidateFilters = { includeSpellIDs = extra } }
  end
  if all then
    groups[#groups + 1] = { key = "OFAE_HealerDebuffs", filter = "HARMFUL", candidateFilters = skip and { excludeSpellIDs = skip } }
    return groups
  end
  local types = {}
  for _, kind in ipairs(H.Removable(class)) do types[kind] = true end
  if next(types) then
    groups[#groups + 1] = { key = "OFAE_HealerRemovable", filter = "HARMFUL",
      candidateFilters = { includeDispelTypes = types, excludeSpellIDs = skip } }
  end
  groups[#groups + 1] = { key = "OFAE_HealerBoss", filter = "HARMFUL",
    candidateFilters = { isBossOrRoleAura = true, excludeDispelTypes = next(types) and types or nil, excludeSpellIDs = skip } }
  return groups
end

local ranksByName
local function buffName(id)
  local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
  if name then return name end
  local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
  return info and info.name or (GetSpellInfo and GetSpellInfo(id))
end

-- Build once, only for nonempty buff lists. Trainer IDs include ranks not learned yet.
function H.BuffRanks(id)
  local name = buffName(id)
  if not name or name == "" then return end
  if not ranksByName then
    ranksByName = {}
    local function index(other)
      local key = buffName(other)
      if not key or key == "" then return end
      ranksByName[key] = ranksByName[key] or {}
      ranksByName[key][other] = true
    end
    for _, other in ipairs(H.WATCHED_BUFFS or {}) do index(other) end
    for other in pairs(enhancer.TrainerCosts or FLT.TRAINER_COST or {}) do index(other) end
  end
  local ranks = ranksByName[name] or {}
  ranksByName[name] = ranks
  ranks[id] = true
  return ranks
end

-- "Hidden buffs" setting: spell IDs or names, separated by commas. Names become the IDs `lookup` finds for them
-- (GetSpellInfo by default; only spells the player knows resolve, which covers the player's own buffs).
function H.HiddenSpellIDs(text, lookup, helpful)
  lookup = lookup or function(name)
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)
    if info then return info.spellID end
    return GetSpellInfo and select(7, GetSpellInfo(name))
  end
  local ids = {}
  for word in tostring(text or ""):gmatch("[^,]+") do
    word = word:match("^%s*(.-)%s*$")
    local id = tonumber(word) or (word ~= "" and lookup(word))
    if id then
      ids[id] = true
      local ranks = helpful and H.BuffRanks(id)
      if ranks then for other in pairs(ranks) do ids[other] = true end end
    end
  end
  return next(ids) and ids or nil
end

-- Your own buffs from the watch list (H.WATCHED_BUFFS), without the hidden ones and those of the "shown buffs" list
-- (H.ExtraBuffGroup shows them from every caster).
function H.BuffGroup(hiddenText, lookup, extraText)
  local hidden, ids = H.HiddenSpellIDs(hiddenText or Q.Get("healerBuffHidden"), lookup, true) or {}, {}
  local extra = H.HiddenSpellIDs(extraText or Q.Get("healerBuffExtra"), lookup, true) or {}
  for _, id in ipairs(H.WATCHED_BUFFS or {}) do
    if not hidden[id] and not extra[id] then ids[id] = true end
  end
  return { key = "OFAE_HealerBuffs", filter = "HELPFUL|PLAYER", candidateFilters = { includeSpellIDs = ids } }
end

-- The "shown buffs" list: these buffs show from any caster (nil when the list is empty).
function H.ExtraBuffGroup(extraText, hiddenText, lookup)
  -- Register manually added ranks before expanding exclusions, so hidden always wins.
  local extra = H.HiddenSpellIDs(extraText or Q.Get("healerBuffExtra"), lookup, true)
  if not extra then return nil end
  local hidden, ids = H.HiddenSpellIDs(hiddenText or Q.Get("healerBuffHidden"), lookup, true) or {}, {}
  for id in pairs(extra) do
    if not hidden[id] then ids[id] = true end
  end
  if not next(ids) then return nil end
  return { key = "OFAE_HealerBuffsShown", filter = "HELPFUL", candidateFilters = { includeSpellIDs = ids } }
end

-- Spell lists are stored as text, IDs (or older names) separated by commas. Adds the ID, or removes it when the list
-- holds it already (as ID or as a name that `lookup` resolves to it).
function H.ListToggle(text, id, lookup, helpful, addOnly)
  local kept, found = {}, false
  local ranks = helpful and H.BuffRanks(id)
  for word in tostring(text or ""):gmatch("[^,]+") do
    word = word:match("^%s*(.-)%s*$")
    if word ~= "" then
      local ids = H.HiddenSpellIDs(word, lookup)
      if ids and (ids[id] or (ranks and ranks == H.BuffRanks(next(ids)))) then
        if addOnly then return text end
        found = true
      else
        kept[#kept + 1] = word
      end
    end
  end
  if not found then kept[#kept + 1] = tostring(id) end
  return table.concat(kept, ", ")
end

-- The entries of a stored list in order: { id = number or nil, word = text as stored }.
function H.ListEntries(text, lookup, helpful)
  local list, seen = {}, {}
  for word in tostring(text or ""):gmatch("[^,]+") do
    word = word:match("^%s*(.-)%s*$")
    if word ~= "" then
      local ids = H.HiddenSpellIDs(word, lookup)
      local id = ids and next(ids)
      local ranks = helpful and id and H.BuffRanks(id)
      if not ranks or not seen[ranks] then
        list[#list + 1] = { id = id, word = word }
        if ranks then seen[ranks] = true end
      end
    end
  end
  return list
end

-- Colour steps of a duration text over the remaining seconds: hidden above `show` seconds, white down to `warn`,
-- then the warning colour (red on debuffs; buffs stay white). A shown number is floor(remaining - 0.5), so a step for
-- n seconds starts at n + 1.5. Returns { seconds, r, g, b, a } from 0 upwards.
function H.DurationSteps(show, warn, helpful)
  local rest = helpful and 1 or 0
  local steps = { { 0, 1, rest, rest, 1 } }
  if warn < show then steps[#steps + 1] = { warn + 1.5, 1, 1, 1, 1 } end
  steps[#steps + 1] = { show + 1.5, 1, 1, 1, 0 }
  return steps
end

-- Buffs to watch for: names separated by commas. Out of combat, returns the first watched buff the unit lacks.
function H.MissingBuff(unit, text, api)
  api = api or _G
  if not (api.C_UnitAuras and api.C_UnitAuras.GetAuraDataBySpellName) then return nil end
  if api.C_Secrets and api.C_Secrets.ShouldAurasBeSecret and api.C_Secrets.ShouldAurasBeSecret() ~= false then return nil end
  for word in tostring(text or ""):gmatch("[^,]+") do
    local name = word:match("^%s*(.-)%s*$")
    if name ~= "" and not api.C_UnitAuras.GetAuraDataBySpellName(unit, name, "HELPFUL") then return name end
  end
end

-- Out of combat only: whether the unit carries a debuff the player's class removes (nil while auras are secret).
function H.HasRemovableDebuff(unit, class, api)
  api = api or _G
  local auras = api.C_UnitAuras
  if not (auras and auras.GetAuraDataByIndex) then return nil end
  if api.C_Secrets and api.C_Secrets.ShouldAurasBeSecret and api.C_Secrets.ShouldAurasBeSecret() ~= false then return nil end
  local types = H.DISPELS[class or ""]
  if not types then return false end
  for index = 1, 40 do
    local aura = auras.GetAuraDataByIndex(unit, index, "HARMFUL")
    if not aura then return false end
    if aura.dispelName and types[aura.dispelName] then return true end
  end
  return false
end

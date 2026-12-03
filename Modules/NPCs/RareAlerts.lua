local _, enhancer = ...
local FLT = enhancer.OneForAll
local view = enhancer.RareAlertView
if not (FLT and view) then return end

-- Detection follows RareScanner's defaults: same sources, five-minute lock per entity, silent in instances.
-- Kinds: "npc" (rare creatures), "container" (treasure chests), "event"; each has its own alert switch.
local Q = FLT.QoL
local isSecret = FLT.IsSecret
local rareIDs = enhancer.RareNpcIDs
local key, lootKey, historyKey = "nearbyRareAlerts", "nearbyRareLootFound", "nearbyRareHistory"
local LOCK_SECONDS, WORLD_MAP_DELAY = 300, 10
local IGNORED = { [471] = true } -- RareScanner's IGNORED_VIGNETTES_NPCS
local alertKeys = { npc = "rareAlertNpcs", container = "rareAlertContainers", event = "rareAlertEvents" }
local lockPrefix = { npc = "", container = "o", event = "e" }
local lootSources = { npc = enhancer.RareLoot, container = enhancer.RareContainerLoot }
local spawns = enhancer.RareSpawns or {}
-- RareScanner's NPC, container and event atlases that exist in Classic
local vignetteKinds = {
  VignetteKill = "npc", VignetteKillElite = "npc",
  VignetteLoot = "container", VignetteLootElite = "container", ["vignetteloot-locked"] = "container",
  ["vignettelootelite-locked"] = "container", ["loreobject-32x32"] = "container",
  VignetteEvent = "event", VignetteEventElite = "event",
}
enhancer.RareVignetteKinds = vignetteKinds
local events = CreateFrame("Frame")
local seen, nextWorldMapScan = {}, 0

local function guidID(guid)
  if type(guid) ~= "string" or isSecret(guid) then return end
  local kind, id = guid:match("^([^-]+)%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)%-")
  return kind, tonumber(id)
end
local function creatureID(guid)
  local kind, id = guidID(guid)
  if kind == "Creature" or kind == "Vehicle" then return id end
end
local function objectID(guid)
  local kind, id = guidID(guid)
  if kind == "GameObject" then return id end
end

-- RareScanner ignores chests whose hidden quest is done (ignoreCompletedEntities); NPCs have no quests here.
local function isDone(kind, id)
  local spawn = kind == "container" and id and spawns.container and spawns.container[id]
  if not (spawn and spawn.quests and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) then return false end
  for _, quest in ipairs(spawn.quests) do
    if C_QuestLog.IsQuestFlaggedCompleted(quest) then return true end
  end
  return false
end
enhancer.RareIsDone = isDone

-- RareScanner's order: its loot list first, then what you looted yourself.
local function foundKey(kind, id)
  if kind == "container" then return "c" .. id end
  return kind == "npc" and id or nil
end

local function lootFor(kind, id)
  local loot, known = {}, {}
  local source = lootSources[kind]
  local listed = id and source and source[id]
  if listed then
    for i = 1, #listed, 2 do
      loot[#loot + 1] = { listed[i], listed[i + 1] }
      known[listed[i]] = true
    end
  end
  for _, item in ipairs(id and foundKey(kind, id) and Q.Get(lootKey)[foundKey(kind, id)] or {}) do
    if not known[item] then loot[#loot + 1] = { item, 0.1 } end -- RareScanner's default drop chance
  end
  return loot
end

enhancer.RareLootFor = lootFor

-- For the map tooltip, like RareScanner: history[kind .. id] = { seen = time(), done = time() (killed or opened) }.
local function remember(kind, id, field)
  local copy = {} -- the saved table may be the shared default, so changes go into a copy
  for entity, info in pairs(Q.Get(historyKey)) do copy[entity] = info end
  local entry = {}
  for name, value in pairs(copy[kind .. id] or {}) do entry[name] = value end
  entry[field] = time()
  copy[kind .. id] = entry
  Q.Set(historyKey, copy)
end
function enhancer.RareHistory(kind, id)
  return id and Q.Get(historyKey)[kind .. id]
end

local function contains(list, value)
  for _, entry in ipairs(list) do if entry == value then return true end end
end

local function recordLoot()
  if not (GetNumLootItems and GetLootSourceInfo) then return end
  local found = Q.Get(lootKey)
  local copy, opened -- the saved table may be the shared default, so changes go into a copy
  for slot = 1, GetNumLootItems() or 0 do
    local source = LootSlotHasItem(slot) and GetLootSourceInfo(slot)
    local id, chest = creatureID(source), objectID(source)
    if chest and spawns.container and spawns.container[chest] then opened = chest end
    id = (id and rareIDs[id] and id) or (chest and spawns.container and spawns.container[chest] and foundKey("container", chest))
    local link = id and GetLootSlotLink(slot)
    local item = type(link) == "string" and not isSecret(link) and tonumber(link:match("item:(%d+)"))
    local list = item and (copy or found)[id] or {}
    if item and not contains(list, item) then
      if not copy then
        copy = {}
        for npc, items in pairs(found) do copy[npc] = items end
      end
      list = { unpack(list) }
      list[#list + 1] = item
      copy[id] = list
    end
  end
  if copy then Q.Set(lootKey, copy) end
  if opened then remember("container", opened, "done") end
end

local function alert(kind, alertKey, id, name, fromTarget)
  if not Q.Get(alertKeys[kind]) or (kind == "npc" and IGNORED[id]) then return end
  if type(name) ~= "string" or isSecret(name) or name == "" or name == UNKNOWNOBJECT then return end
  local last = seen[alertKey]
  if last and GetTime() - last < LOCK_SECONDS then return end
  if IsInInstance() or (InCinematic and InCinematic()) then return end
  if kind == "npc" and id and not fromTarget and creatureID(UnitGUID("target")) == id then return end
  if isDone(kind, id) then return end
  seen[alertKey] = GetTime()
  if id then remember(kind, id, "seen") end
  view.Show(kind, id, name, lootFor(kind, id))
end

local function checkUnit(unit, fromTarget)
  if type(unit) ~= "string" or isSecret(unit) then return end
  local id = creatureID(UnitGUID(unit))
  if not id then return end
  local dead = UnitIsDeadOrGhost(unit)
  if isSecret(dead) or dead then return end
  if not rareIDs[id] then
    local classification = UnitClassification(unit)
    if isSecret(classification) or (classification ~= "rare" and classification ~= "rareelite") then return end
  end
  alert("npc", id, id, UnitName(unit), fromTarget)
end

local vignetteAPI = C_VignetteInfo
local function checkVignette(guid)
  if type(guid) ~= "string" or isSecret(guid) then return end
  local info = vignetteAPI.GetVignetteInfo(guid)
  if not info or isSecret(info.onMinimap, info.onWorldMap, info.atlasName, info.objectGUID) then return end
  local kind = vignetteKinds[info.atlasName]
  if not kind or not (info.onMinimap or (info.onWorldMap and Q.Get("rareScanWorldMap"))) then return end
  local id, objectGUID = nil, info.objectGUID
  if objectGUID and objectGUID ~= "" then
    id = creatureID(objectGUID) or (kind ~= "npc" and objectID(objectGUID))
    if not id then return end
  end
  alert(kind, kind == "npc" and (id or guid) or lockPrefix[kind] .. (id or guid), id, info.name)
end

local function scanVignettes()
  if not (vignetteAPI and vignetteAPI.GetVignettes and vignetteAPI.GetVignetteInfo) then return end
  for _, guid in ipairs(vignetteAPI.GetVignettes() or {}) do checkVignette(guid) end
end

local function scanVisible()
  scanVignettes()
  if C_NamePlate and C_NamePlate.GetNamePlates then
    for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
      if not plate:IsForbidden() then
        local unit = plate.namePlateUnitToken
        if not isSecret(unit) and not unit and plate.UnitFrame then unit = plate.UnitFrame.unit end
        checkUnit(unit)
      end
    end
  end
end

local chatEvents = { CHAT_MSG_MONSTER_YELL = true, CHAT_MSG_MONSTER_EMOTE = true, CHAT_MSG_MONSTER_SAY = true }
local scanEvents = { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "NAME_PLATE_UNIT_ADDED", "UPDATE_MOUSEOVER_UNIT",
  "PLAYER_TARGET_CHANGED", "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_EMOTE", "CHAT_MSG_MONSTER_SAY", "LOOT_OPENED" }
if CombatLogGetCurrentEventInfo then scanEvents[#scanEvents + 1] = "COMBAT_LOG_EVENT_UNFILTERED" end
if vignetteAPI and vignetteAPI.GetVignetteInfo then
  scanEvents[#scanEvents + 1] = "VIGNETTE_MINIMAP_UPDATED"
  if vignetteAPI.GetVignettes then scanEvents[#scanEvents + 1] = "VIGNETTES_UPDATED" end
end

local function apply(scan)
  local enabled = Q.Get(key)
  for _, event in ipairs(scanEvents) do
    if enabled then events:RegisterEvent(event) else events:UnregisterEvent(event) end
  end
  if enabled then
    if scan then scanVisible() end
  else
    wipe(seen)
    view.Hide()
  end
  if enhancer.RareMapPins then enhancer.RareMapPins.Apply() end
end

events:SetScript("OnEvent", function(self, event, ...)
  if event == "PLAYER_LOGIN" then
    self:UnregisterEvent(event)
    apply()
  elseif not Q.Get(key) then
    return
  elseif event == "NAME_PLATE_UNIT_ADDED" then
    checkUnit((...))
  elseif event == "UPDATE_MOUSEOVER_UNIT" then
    checkUnit("mouseover")
  elseif event == "PLAYER_TARGET_CHANGED" then
    checkUnit("target", true)
  elseif event == "VIGNETTE_MINIMAP_UPDATED" then
    checkVignette((...))
  elseif event == "VIGNETTES_UPDATED" then
    if Q.Get("rareScanWorldMap") and GetTime() >= nextWorldMapScan then
      nextWorldMapScan = GetTime() + WORLD_MAP_DELAY
      scanVignettes()
    end
  elseif event == "LOOT_OPENED" then
    recordLoot()
  elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
    local _, action, _, _, _, _, _, target = CombatLogGetCurrentEventInfo()
    if isSecret(action) or (action ~= "UNIT_DIED" and action ~= "PARTY_KILL") then return end
    local id = creatureID(target)
    if id and rareIDs[id] then remember("npc", id, "done") end
  elseif chatEvents[event] then
    -- shortcut: no name lookup when the GUID is missing; RareScanner falls back to its name table.
    local id = creatureID((select(12, ...)))
    if id and rareIDs[id] then alert("npc", id, id, (select(2, ...))) end
  else
    scanVisible()
  end
end)
Q.On(key, function() apply(true) end)
events:RegisterEvent("PLAYER_LOGIN")

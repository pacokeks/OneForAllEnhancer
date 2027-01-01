local _, enhancer = ...
local FLT = enhancer.OneForAll
local view = enhancer.RareAlertView
if not (FLT and view) then return end

-- Detection: every source reports, a five-minute lock per entity.
-- Kinds: "npc" (rare creatures), "container" (treasure chests), "event"; each has its own alert switch.
local Q, L = FLT.QoL, FLT.L
local isSecret = FLT.IsSecret
local rareIDs = enhancer.RareNpcIDs
local key, lootKey, historyKey = "nearbyRareAlerts", "nearbyRareLootFound", "nearbyRareHistory"
local LOCK_SECONDS, WORLD_MAP_DELAY = 300, 1
local IGNORED = { [471] = true } -- never alerts
local alertKeys = { npc = "rareAlertNpcs", container = "rareAlertContainers", event = "rareAlertEvents" }
local lockPrefix = { npc = "", container = "o", event = "e" }
local lootSources = { npc = enhancer.RareLoot, container = enhancer.RareContainerLoot }
local spawns = enhancer.RareSpawns or {}
-- NPC, container and event vignette atlases that exist in Classic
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
  if kind == "GameObject" or kind == "Object" then return id end
end

-- A chest counts as done once one of its hidden quests is completed; NPCs have no quests here.
local function isDone(kind, id)
  local spawn = kind == "container" and id and spawns.container and spawns.container[id]
  if not (spawn and spawn.quests and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) then return false end
  for _, quest in ipairs(spawn.quests) do
    if C_QuestLog.IsQuestFlaggedCompleted(quest) then return true end
  end
  return false
end
enhancer.RareIsDone = isDone

-- Loot order: the shipped loot list first, then what you looted yourself.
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
    if not known[item] then loot[#loot + 1] = { item, 0.1 } end -- assumed drop chance for loot only you have seen
  end
  return loot
end

enhancer.RareLootFor = lootFor

-- For the map tooltip: history[kind .. id] = { seen = time(), done = time() (killed or opened) }.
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

local function chestKey(id, guid)
  local spawn = spawns.container and spawns.container[id]
  return spawn and spawn.repeatable and guid or lockPrefix.container .. id
end

function enhancer.RareWanted(id)
  local loot=lootFor("npc",id)
  if #loot==0 then return nil end
  local favorites={}
  for item in (Q.Get("rareFavorites") or ""):gmatch("%d+") do favorites[tonumber(item)]=true end
  local own=FLT.Chars and FLT.Chars.Wishlist and FLT.CharKey and FLT.Chars.Wishlist(FLT.CharKey())
  for _,entry in ipairs(loot) do
    local item=entry[1]
    if favorites[item] or (own and own[item]) or (not own and FLT.IsOnWishlist and FLT.IsOnWishlist(item)) then
      local count=C_Item and C_Item.GetItemCount or GetItemCount
      if count and count(item,true)==0 then return true end
      if not count then return nil end
    end
  end
  return false
end

local function alert(kind, alertKey, id, name, fromTarget)
  if not Q.Get(alertKeys[kind]) or (kind == "npc" and IGNORED[id]) then return end
  if isSecret(name) then return end
  local last = seen[alertKey]
  if last and GetTime() - last < LOCK_SECONDS then return end
  local inside, instanceType = IsInInstance()
  if inside and not (instanceType == "party" and kind == "npc" and Q.Get("rareDungeonNpcs")) then return end
  if InCinematic and InCinematic() then return end
  if kind == "npc" and id and not fromTarget and creatureID(UnitGUID("target")) == id then return end
  if isDone(kind, id) then return end
  if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT then
    if kind ~= "npc" or not rareIDs[id] then return end
    name = enhancer.RareNpcName(id, rareIDs[id])
  end
  if kind=="npc" and Q.Get("rareWishlist") then
    local wanted=enhancer.RareWanted(id)
    if wanted==false then return end
    if wanted==nil then name=name.." · "..FLT.L["Unknown loot"] end
  end
  seen[alertKey] = GetTime()
  if id then remember(kind, id, "seen") end
  view.Show(kind, id, name, lootFor(kind, id))
end

local function validName(name)
  return type(name) == "string" and not isSecret(name) and name ~= "" and name ~= UNKNOWNOBJECT and name or nil
end

-- A known chest under the mouse, targeted or with a nameplate alerts even without a map marker.
local function checkObject(chest, unit, guid)
  local known = spawns.container and spawns.container[chest]
  if not (known or enhancer.RareHistory("container", chest)) then return end
  local name = validName(UnitName(unit)) or (known and known.name) or L["Treasure"]
  alert("container", chestKey(chest, guid), chest, name)
end

local function checkUnit(unit, fromTarget)
  if type(unit) ~= "string" or isSecret(unit) then return end
  local guid = UnitGUID(unit)
  local chest = objectID(guid)
  if chest then return checkObject(chest, unit, guid) end
  local id = creatureID(guid)
  if not id then
    -- In dungeons a public name and classification can still be available without a readable GUID.
    if not isSecret(guid) or not Q.Get("rareDungeonNpcs") then return end
    local inside, instanceType = IsInInstance()
    if not inside or instanceType ~= "party" then return end
  end
  local dead = UnitIsDeadOrGhost(unit)
  if isSecret(dead) or dead then return end
  if not rareIDs[id] then
    local classification = UnitClassification(unit)
    if isSecret(classification) or (classification ~= "rare" and classification ~= "rareelite") then return end
  end
  local name = UnitName(unit)
  if not id and not validName(name) then return end
  alert("npc", id or ("dungeon:" .. name), id, name, fromTarget)
end

local vignetteAPI = C_VignetteInfo
-- fromMinimap: every VIGNETTE_MINIMAP_UPDATED marker alerts, whatever its onMinimap/onWorldMap flags.
local function checkVignette(guid, fromMinimap)
  if type(guid) ~= "string" or isSecret(guid) then return end
  local info = vignetteAPI.GetVignetteInfo(guid)
  if not info or isSecret(info.onMinimap, info.onWorldMap, info.atlasName, info.objectGUID) then return end
  local id, objectGUID, name = nil, info.objectGUID, info.name
  -- A known chest is a chest whatever its marker icon, and keeps its listed name.
  local guidKind, entity = guidID(objectGUID)
  local chest = (guidKind == "GameObject" or guidKind == "Object") and entity
  local known = chest and spawns.container and spawns.container[chest]
  local kind = known and "container" or vignetteKinds[info.atlasName]
  if not kind or not (fromMinimap or info.onMinimap or (info.onWorldMap and Q.Get("rareScanWorldMap"))) then return end
  if known then
    id = chest
  elseif objectGUID and objectGUID ~= "" then
    -- the ID may come from any GUID type; only an NPC marker needs a creature.
    id = creatureID(objectGUID) or (kind ~= "npc" and entity)
    if not id then return end
  end
  if kind == "container" then name = validName(name) or (known and known.name) or L["Treasure"] end
  local alertKey = kind == "npc" and (id or guid) or lockPrefix[kind] .. (id or guid)
  if known then alertKey = chestKey(id, objectGUID) end
  alert(kind, alertKey, id, name)
end

local function scanVignettes()
  if not (vignetteAPI and vignetteAPI.GetVignettes and vignetteAPI.GetVignetteInfo) then return end
  for _, guid in ipairs(vignetteAPI.GetVignettes() or {}) do checkVignette(guid) end
end

-- One trailing scan catches markers that arrive during the cooldown.
local pendingScan
local function worldMapChanged()
  if pendingScan or not Q.Get("rareScanWorldMap") then return end
  local now = GetTime()
  if now >= nextWorldMapScan then
    nextWorldMapScan = now + WORLD_MAP_DELAY
    scanVignettes()
  elseif C_Timer and C_Timer.After then
    pendingScan = true
    C_Timer.After(nextWorldMapScan - now, function()
      pendingScan = nil
      if Q.Get(key) then worldMapChanged() end
    end)
  end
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
local scanEvents = { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS",
  "NAME_PLATE_UNIT_ADDED", "UPDATE_MOUSEOVER_UNIT",
  "PLAYER_TARGET_CHANGED", "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_EMOTE", "CHAT_MSG_MONSTER_SAY", "LOOT_OPENED" }
if CombatLogGetCurrentEventInfo then scanEvents[#scanEvents + 1] = "COMBAT_LOG_EVENT_UNFILTERED" end
if vignetteAPI and vignetteAPI.GetVignetteInfo then
  scanEvents[#scanEvents + 1] = "VIGNETTE_MINIMAP_UPDATED"
  if vignetteAPI.GetVignettes then scanEvents[#scanEvents + 1] = "VIGNETTES_UPDATED" end
end

-- Soft interact: the game picks an interaction target in front of you (chests without a nameplate too).
-- These settings widen it; the player's own values come back when the scan stops or on logout.
local softEvents = { "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_LOGOUT", "CVAR_UPDATE" }
local softCVars = { SoftTargetInteract = "3", SoftTargetInteractArc = "2", SoftTargetInteractRange = "30" }
local cvars, ownValues = C_CVar or {}, {}
local function softInteract(on)
  if not (cvars.GetCVar and cvars.SetCVar) then return end
  if InCombatLockdown and InCombatLockdown() then
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    return
  end
  for name, value in pairs(softCVars) do
    local current = cvars.GetCVar(name)
    if on and current ~= value then
      ownValues[name] = ownValues[name] or current
      cvars.SetCVar(name, value)
    elseif not on and ownValues[name] then
      if current == value then cvars.SetCVar(name, ownValues[name]) end -- unless the player changed it since
      ownValues[name] = nil
    end
  end
end

local function apply(scan)
  local enabled = Q.Get(key)
  for _, event in ipairs(scanEvents) do
    if enabled then events:RegisterEvent(event) else events:UnregisterEvent(event) end
  end
  local soft = enabled and Q.Get("rareScanSoftInteract")
  for _, event in ipairs(softEvents) do
    if soft then events:RegisterEvent(event) else events:UnregisterEvent(event) end
  end
  softInteract(soft)
  if enabled then
    if scan then scanVisible() end
  else
    wipe(seen)
    view.Hide()
  end
  if enhancer.RareMapPins then enhancer.RareMapPins.Apply() end
  if enhancer.RareScanMacro then enhancer.RareScanMacro.Apply() end
end

events:SetScript("OnEvent", function(self, event, ...)
  if event == "PLAYER_LOGIN" then
    self:UnregisterEvent(event)
    apply()
  elseif event == "PLAYER_REGEN_ENABLED" then
    self:UnregisterEvent(event)
    softInteract(Q.Get(key) and Q.Get("rareScanSoftInteract"))
  elseif event == "CVAR_UPDATE" then
    local changed, value = ...
    if not isSecret(changed, value) and type(changed) == "string" and changed:lower() == "softtargetinteractrange"
        and tonumber(value) == 15 and Q.Get("nodeGlow") and cvars.GetCVar and cvars.SetCVar
        and tonumber(cvars.GetCVar("SoftTargetInteractRange")) == 15 then
      ownValues.SoftTargetInteractRange = "15"
      if InCombatLockdown and InCombatLockdown() then
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
      else
        cvars.SetCVar("SoftTargetInteractRange", "30")
      end
    end
  elseif event == "PLAYER_LOGOUT" then
    self:UnregisterEvent("CVAR_UPDATE")
    softInteract(false)
  elseif not Q.Get(key) then
    return
  elseif event == "NAME_PLATE_UNIT_ADDED" then
    checkUnit((...))
  elseif event == "UPDATE_MOUSEOVER_UNIT" then
    checkUnit("mouseover")
  elseif event == "PLAYER_SOFT_INTERACT_CHANGED" then
    checkUnit("softinteract")
  elseif event == "PLAYER_TARGET_CHANGED" then
    checkUnit("target", true)
  elseif event == "VIGNETTE_MINIMAP_UPDATED" then
    checkVignette((...), true)
  elseif event == "VIGNETTES_UPDATED" then
    worldMapChanged()
  elseif event == "LOOT_OPENED" then
    recordLoot()
  elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
    local _, action, _, _, _, _, _, target = CombatLogGetCurrentEventInfo()
    if isSecret(action) or (action ~= "UNIT_DIED" and action ~= "PARTY_KILL") then return end
    local id = creatureID(target)
    if id and rareIDs[id] then remember("npc", id, "done") end
  elseif chatEvents[event] then
    local sender, name = select(12, ...), select(2, ...)
    if isSecret(sender, name) or not Q.Get("rareAlertNpcs") then return end
    local id = creatureID(sender)
    if not sender or sender == "" then id = enhancer.RareChatID(name) end
    if id and rareIDs[id] then alert("npc", id, id, name) end
  else
    scanVisible()
  end
end)
Q.On(key, function() apply(true) end)
Q.On("rareScanSoftInteract", function() apply() end)
events:RegisterEvent("PLAYER_LOGIN")

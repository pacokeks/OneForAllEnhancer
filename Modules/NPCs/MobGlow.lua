-- Mob glow: decides which nameplates glow (quest enemies, lootable corpses, quest objects, herbs); MobGlowView.lua draws it.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q = FLT and FLT.QoL
local show = enhancer.SetMobGlow
enhancer.SetMobGlow = nil
if not (Q and Q.Get and Q.On and show and C_NamePlate and C_NamePlate.GetNamePlates
    and C_NamePlate.GetNamePlateForUnit and UnitGUID and UnitIsDead and UnitCanAttack
    and CreateFrame and InCombatLockdown and C_Timer and C_Timer.After) then return end

local soft = "softinteract"
local function read(fn, ...)
  if not fn then return end
  local ok, value = pcall(fn, ...)
  if ok and not (issecretvalue and issecretvalue(value)) then return value end
end

-- A grouped tooltip can also contain another player's unfinished objectives.
local function questTarget(unit, guid)
  local types = Enum and Enum.TooltipDataLineType
  local data = read(C_TooltipInfo and C_TooltipInfo.GetUnit, unit)
  local own, seen = true, false
  if types and types.QuestObjective and data and data.lines then
    for _, line in ipairs(data.lines) do
      if TooltipUtil and TooltipUtil.SurfaceArgs and not line.leftText then pcall(TooltipUtil.SurfaceArgs, line) end
      local text = line.leftText
      if issecretvalue and issecretvalue(text) then text = nil end
      if types.QuestTitle and line.type == types.QuestTitle then own = true
      elseif types.QuestPlayer and line.type == types.QuestPlayer then own = text and text == read(UnitName, "player")
      elseif line.type == types.QuestObjective then
        if not own then seen = true
        elseif type(text) == "string" then
          local have, need = text:match("(%d+)%s*/%s*(%d+)")
          if have then
            if tonumber(have) < tonumber(need) then return true end
            seen = true
          end
        end
      end
    end
  end

  local log = C_QuestLog
  local id = guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)")
  local drops = id and FLT.QUEST_DROPS and FLT.QUEST_DROPS[tonumber(id)]
  if drops and log then
    for qid, item in drops:gmatch("(%d+):(%d+)") do
      qid = tonumber(qid)
      if (read(log.GetLogIndexForQuestID or GetQuestLogIndexByID, qid) or 0) > 0 then
        local name = read(C_Item and C_Item.GetItemNameByID, tonumber(item))
        for _, obj in ipairs(read(log.GetQuestObjectives, qid) or {}) do
          if obj.type == "item" and not obj.finished and (obj.itemID == tonumber(item)
              or (name and obj.text and obj.text:find(name, 1, true))) then return true end
        end
      end
    end
  end
  return not seen and read(log and log.UnitIsRelatedToActiveQuest, unit)
end

-- Whether the game shows one of the cursors `names` over the unit.
local probe
local function hasCursor(unit, names)
  if not (SetUnitCursorTexture and UIParent) then return false end
  if not probe then
    probe = UIParent:CreateTexture(nil, "BACKGROUND")
    probe:Hide()
  end
  probe:SetTexture(nil)
  if not pcall(SetUnitCursorTexture, probe, unit, nil, true) then return false end
  local icon = read(probe.GetTexture, probe)
  if not icon then return false end
  for _, name in ipairs(names) do
    if icon == read(GetFileIDFromPath, "Interface\\Cursor\\" .. name)
        or (type(icon) == "string" and icon:lower():match("\\" .. name:lower() .. "$")) then return true end
  end
  return false
end

local LOOT, HERB = { "Loot" }, { "GatherHerbs", "UnableGatherHerbs" }
local function lootable(unit, guid)
  if not CanLootUnit then return hasCursor(unit, LOOT) end
  local ok, loot, allowed = pcall(CanLootUnit, guid)
  if not ok or (issecretvalue and (issecretvalue(loot) or issecretvalue(allowed))) then return false end
  return loot and allowed ~= false
end

local function skinnable(unit)
  local data = read(C_TooltipInfo and C_TooltipInfo.GetUnit, unit)
  if not (UNIT_SKINNABLE_LEATHER and data and data.lines) then return false end
  for _, line in ipairs(data.lines) do
    if TooltipUtil and TooltipUtil.SurfaceArgs and not line.leftText then pcall(TooltipUtil.SurfaceArgs, line) end
    if line.leftText == UNIT_SKINNABLE_LEATHER then return true end
  end
  return false
end

-- Skinning ranks Apprentice to Artisan; the skill-line scan below is the fallback for old clients.
local function knowsSkinning()
  local known = IsPlayerSpell or (C_SpellBook and C_SpellBook.IsSpellKnown) or IsSpellKnown
  for _, id in ipairs({ 8613, 8617, 8618, 10768 }) do
    if read(known, id) then return true end
  end
  -- The spell name is the client's own translation of the Skinning skill line.
  local name = read(C_Spell and C_Spell.GetSpellName or GetSpellInfo, 8613)
  if not (name and GetNumSkillLines and GetSkillLineInfo) then return false end
  for i = 1, read(GetNumSkillLines) or 0 do
    if read(GetSkillLineInfo, i) == name then return true end
  end
  return false
end

-- OneForAll's own sparkle covers herbs only while it is on and Find Herbs is known (the same check as there).
local function herb()
  local known = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsPlayerSpell or IsSpellKnown
  if Q.Get("nodeGlow") and (not known or read(known, 2383) or read(known, 8387)) then return false end
  return hasCursor(soft, HERB)
end

-- Game objects often lack a unit quest tooltip. Cache only the sources of
-- unfinished objectives in our quest log, never the entire object database.
local db, objects
local function indexObjects()
  local log = C_QuestLog
  if not (GetLibQuestieDB and log and log.GetQuestObjectives and log.GetInfo and log.GetNumQuestLogEntries) then return end
  db = db or read(GetLibQuestieDB, 6, "OneForAllEnhancer")
  if not (db and db.Quest and db.Item and db.Object) then return end
  local index = {}
  local function add(id)
    if not id then return end
    index[id] = true
    local name = read(db.Object.Get, id, "name")
    if name and name ~= "" then index[name] = true end
  end
  local function sources(row, entries, item)
    for _, entry in ipairs(entries or {}) do
      local id = type(entry) == "table" and entry[1] or entry
      local name = read(item and db.Item.Get or db.Object.Get, id, "name")
      if item and not name then name = read(C_Item and C_Item.GetItemNameByID, id) end
      local target = row.itemID or row.objectID
      if target == id or (not target and (#entries == 1 or
          (name and row.text and row.text:find(name, 1, true)))) then
        if item then
          for _, source in ipairs(read(db.Item.Get, id, "objectDrops") or {}) do add(source) end
        else
          add(id)
        end
      end
    end
  end
  for i = 1, read(log.GetNumQuestLogEntries) or 0 do
    local info = read(log.GetInfo, i)
    if info and info.questID and not info.isHeader and not info.isComplete then
      local groups = read(db.Quest.Get, info.questID, "objectives")
      if groups then
        for _, row in ipairs(read(log.GetQuestObjectives, info.questID) or {}) do
          if not row.finished then
            if row.type == "item" then sources(row, groups[3], true)
            elseif row.type == "object" then sources(row, groups[2], false) end
          end
        end
      end
    end
  end
  return index
end

local function questObject(guid)
  if questTarget(soft, guid or soft) then return true end
  objects = objects or indexObjects()
  if not objects then return false end
  local id = guid and tonumber(guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
  if id and id > 0 then return objects[id] end
  local data = read(C_TooltipInfo and C_TooltipInfo.GetUnit, soft)
  local title = data and data.lines and data.lines[1]
  local text = title and title.leftText
  if type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
    if objects[text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")] then return true end
  end
  return objects[read(UnitName, soft)]
end

-- Reading a tooltip is the expensive part, and a fight sends unit events all the time: remember the answers for a
-- second. Quest progress and a new plate are read at once.
local quests, questsUntil = {}, 0
local function questEnemy(unit, guid)
  local now = GetTime()
  if now >= questsUntil then quests, questsUntil = {}, now + 1 end
  if quests[guid] == nil then quests[guid] = questTarget(unit, guid) and true or false end
  return quests[guid]
end

local function match(unit)
  local guid = read(UnitGUID, unit)
  if unit == soft and (read(UnitIsGameObject, unit) or (guid and guid:match("^GameObject%-"))) then
    if (Q.Get("questObjectGlow") and questObject(guid)) or (Q.Get("herbGlow") and herb()) then return guid or soft end
  elseif type(guid) == "string" and guid:match("^Creature%-") and not read(UnitPlayerControlled, unit) then
    local dead = read(UnitIsDead, unit)
    if dead then
      if Q.Get("corpseGlow") and (unit == soft or Q.Get("corpseGlowAll")) and lootable(unit, guid) then return guid, true end
      if Q.Get("skinGlow") and skinnable(unit) and (not Q.Get("skinGlowKnownOnly") or knowsSkinning()) then
        return guid, true
      end
    elseif unit ~= soft and dead == false and Q.Get("enemyGlow") and read(UnitCanAttack, "player", unit)
        and (not Q.Get("enemyGlowQuestOnly") or questEnemy(unit, guid)) then
      return guid
    end
  end
end

-- Remember only the interaction settings we actually change.
local cv = C_CVar or {}
local original, written = {}, {}
local gate = "SoftTargetNameplateInteract"
local function set(key, value)
  local current = read(cv.GetCVar or GetCVar, key)
  if current and current ~= value and not InCombatLockdown() then
    original[key] = original[key] or current
    if pcall(cv.SetCVar or SetCVar, key, value) then written[key] = value end
  end
end
local function restore(only)
  if InCombatLockdown() then return end
  for key, value in pairs(original) do
    if not only or only == key then
      if read(cv.GetCVar or GetCVar, key) == written[key] then pcall(cv.SetCVar or SetCVar, key, value) end
      original[key], written[key] = nil, nil
    end
  end
end

local active, activeDead, interacting, borrowedGate = {}, {}, false, false
local function drop(dead) return dead and (Q.Get("corpseGlowDrop") or 0) or 0 end
local function refresh()
  local nextActive, dead = {}, {}
  local guid, softDead
  if interacting then guid, softDead = match(soft) end
  local nodes = Q.Get("nodeGlow")
  if interacting and guid then
    if nodes then
      if read(cv.GetCVar or GetCVar, gate) == "0" and not InCombatLockdown() then
        borrowedGate = pcall(cv.SetCVar or SetCVar, gate, "1")
      end
    else
      set(gate, "1")
    end
    local plate = read(C_NamePlate.GetNamePlateForUnit, soft)
    if plate then nextActive[plate], dead[plate] = guid, softDead end
  elseif borrowedGate and nodes and not InCombatLockdown() then
    -- NodeGlow caches its gate. Re-evaluate the current object before handing the plate back.
    borrowedGate = false
    if read(UnitIsGameObject, soft) and FLT.NodeGlow and FLT.NodeGlow.Apply then
      FLT.NodeGlow.Apply()
    else
      pcall(cv.SetCVar or SetCVar, gate, "0")
    end
  elseif interacting and not nodes then
    set(gate, "0")
  end
  if Q.Get("enemyGlow") or Q.Get("skinGlow") or (Q.Get("corpseGlow") and Q.Get("corpseGlowAll")) then
    for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
      local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
      if unit and unit ~= soft and not nextActive[plate] then nextActive[plate], dead[plate] = match(unit) end
    end
  end
  for plate in pairs(active) do if not nextActive[plate] then show(plate, nil) end end
  for plate, id in pairs(nextActive) do
    if active[plate] ~= id or activeDead[plate] ~= dead[plate] then show(plate, id, drop(dead[plate])) end
  end
  active, activeDead = nextActive, dead
end

local frame = CreateFrame("Frame")
local events = { "PLAYER_ENTERING_WORLD", "PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED",
  "NAME_PLATE_UNIT_REMOVED", "LOOT_CLOSED", "LOOT_SLOT_CLEARED", "UNIT_FLAGS", "UNIT_HEALTH",
  "UNIT_FACTION", "QUEST_LOG_UPDATE", "GET_ITEM_INFO_RECEIVED", "PLAYER_REGEN_ENABLED", "PLAYER_LOGOUT",
  "SKILL_LINES_CHANGED", "SPELLS_CHANGED" }
local enabled, queued
local function schedule()
  if queued or not enabled then return end
  queued = true
  C_Timer.After(0.05, function()
    queued = false
    if enabled then refresh() end
  end)
end
local function apply()
  objects, quests = nil, {}
  local wasEnabled = enabled
  local onObjects = Q.Get("questObjectGlow") or Q.Get("herbGlow")
  enabled = Q.Get("corpseGlow") or Q.Get("enemyGlow") or onObjects or Q.Get("skinGlow")
  if not enabled and not wasEnabled then return end
  if enabled ~= wasEnabled then
    for _, event in ipairs(events) do
      if enabled then frame:RegisterEvent(event) else frame:UnregisterEvent(event) end
    end
  end
  local pads = enabled and read(C_GamePad and C_GamePad.GetAllDeviceIDs)
  interacting = (Q.Get("corpseGlow") or onObjects)
      and not (read(cv.GetCVar or GetCVar, "GamePadEnable") == "1" and pads and #pads > 0)
  if Q.Get("nodeGlow") then
    -- NodeGlow only enables these on first setup. Repair missing prerequisites
    -- while object sparkles are on, leaving its range and profession checks alone.
    if interacting and onObjects then
      local mode = read(cv.GetCVar or GetCVar, "SoftTargetInteract")
      if mode == "0" or mode == "1" then set("SoftTargetInteract", "3") end
      set("SoftTargetIconGameObject", "1")
    else
      restore()
    end
  else
    if not interacting then restore() end
    borrowedGate = false
    if interacting then
      set("SoftTargetInteract", "3")
      set("SoftTargetInteractRange", "15")
      set("SoftTargetInteractArc", "2")
      set("SoftTargetInteractOnlyInRange", "0")
      if onObjects then set("SoftTargetIconGameObject", "1")
      else restore("SoftTargetIconGameObject") end
    end
  end
  refresh()
end
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, unit)
  if event == "PLAYER_LOGIN" then
    frame:UnregisterEvent(event)
    for _, key in ipairs({ "corpseGlow", "corpseGlowAll", "enemyGlow", "enemyGlowQuestOnly", "questObjectGlow",
        "skinGlow", "skinGlowKnownOnly", "herbGlow" }) do
      Q.On(key, apply)
    end
    Q.On("corpseGlowDrop", function()
      for plate, id in pairs(active) do if activeDead[plate] then show(plate, id, drop(true)) end end
    end)
    -- OnOptionChanged runs before NodeGlow snapshots or restores the player's CVars.
    if FLT.API and FLT.API.OnOptionChanged then
      FLT.API.OnOptionChanged("nodeGlow", function()
        if not enabled then return end
        -- Restore our overrides before NodeGlow snapshots or restores its own.
      restore()
        if not InCombatLockdown() then C_Timer.After(0, apply) end
      end)
    end
    apply()
  elseif event == "PLAYER_LOGOUT" then restore()
  elseif event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD" then apply()
  elseif event == "NAME_PLATE_UNIT_REMOVED" then
    local plate = read(C_NamePlate.GetNamePlateForUnit, unit)
    if plate and active[plate] then show(plate, nil); active[plate] = nil end
    schedule()
  elseif event == "UNIT_HEALTH" then
    if unit and unit:match("^nameplate") and read(UnitIsDead, unit) then schedule() end
  elseif event == "QUEST_LOG_UPDATE" or event == "GET_ITEM_INFO_RECEIVED" then
    objects, quests = nil, {}
    if Q.Get("questObjectGlow") or (Q.Get("enemyGlow") and Q.Get("enemyGlowQuestOnly")) then schedule() end
  elseif event == "UNIT_FLAGS" and unit
      and (unit == "player" or unit == "pet" or unit:match("^party") or unit:match("^raid")) then
    return -- group members never glow
  else
    if event == "NAME_PLATE_UNIT_ADDED" and next(quests) then
      local guid = read(UnitGUID, unit)
      if guid then quests[guid] = nil end
    end
    schedule()
  end
end)

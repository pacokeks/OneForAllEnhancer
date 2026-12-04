local _, enhancer = ...
local FLT = enhancer.OneForAll
local guide = FLT and FLT.GATHER_GUIDE
local tooltip = GameTooltip
local objectType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Object
if not (FLT and FLT.L and FLT.QoL and FLT.QoL.Get
    and guide and guide.Herbalism and guide.Herbalism.nodes and guide.Mining and guide.Mining.nodes
    and tooltip and tooltip.GetPrimaryTooltipData
    and objectType and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then return end

local L, Q = FLT.L, FLT.QoL
local skillLines = { Herbalism = 182, Mining = 186, Skinning = 393 }
local miningRanks = {}
for _, node in ipairs(guide.Mining.nodes) do miningRanks[node[1]] = node[2] end
local veins = {
  ["Copper Vein"] = miningRanks[2770],
  ["Poor Copper Vein"] = miningRanks[2770],
  ["Tin Vein"] = miningRanks[2771],
  ["Incendicite Mineral Vein"] = miningRanks[3340],
  ["Silver Vein"] = miningRanks[2775],
  ["Ooze Covered Silver Vein"] = miningRanks[2775],
  ["Lesser Bloodstone Deposit"] = miningRanks[4278],
  ["Iron Deposit"] = miningRanks[2772],
  ["Indurium Mineral Vein"] = miningRanks[5833],
  ["Gold Vein"] = miningRanks[2776],
  ["Ooze Covered Gold Vein"] = miningRanks[2776],
  ["Mithril Deposit"] = miningRanks[3858],
  ["Ooze Covered Mithril Deposit"] = miningRanks[3858],
  ["Truesilver Deposit"] = miningRanks[7911],
  ["Ooze Covered Truesilver Deposit"] = miningRanks[7911],
  ["Dark Iron Deposit"] = miningRanks[11370],
  ["Small Thorium Vein"] = miningRanks[10620],
  ["Ooze Covered Thorium Vein"] = miningRanks[10620],
  ["Rich Thorium Vein"] = 275,
  ["Ooze Covered Rich Thorium Vein"] = 275,
  ["Hakkari Thorium Vein"] = 275,
}

local function isPublic(value)
  return not (issecretvalue and issecretvalue(value))
end

local function isPublicTable(value)
  return isPublic(value) and type(value) == "table" and not (issecrettable and issecrettable(value))
end

local herbRanks, herbNames = {}, {}
local function herbRank(name)
  if herbRanks[name] then return herbRanks[name] end
  if not (C_Item and C_Item.GetItemNameByID) then return end
  for _, node in ipairs(guide.Herbalism.nodes) do
    local itemID, rank = node[1], node[2]
    if not herbNames[itemID] then
      local herb = C_Item.GetItemNameByID(itemID)
      if isPublic(herb) and type(herb) == "string" and herb ~= "" then
        herbRanks[herb] = rank
        herbNames[itemID] = herb
      elseif herbNames[itemID] == nil and C_Item.RequestLoadItemDataByID then
        herbNames[itemID] = false
        C_Item.RequestLoadItemDataByID(itemID)
      end
    end
  end
  return herbRanks[name]
end

local function requirement(name)
  -- shortcut: exact known node names only, expand when more client names are verified.
  if veins[name] then return "Mining", veins[name] end
  for vein, rank in pairs(veins) do
    if FLT.Name and name == FLT.Name(vein) then return "Mining", rank end
  end
  local rank = herbRank(name)
  if rank then return "Herbalism", rank end
end

local function playerSkill(profession)
  if not (GetProfessions and GetProfessionInfo) then return end
  local professions = { GetProfessions() }
  local complete = true
  for slot = 1, 6 do
    local index = professions[slot]
    if not isPublic(index) then
      complete = false
    elseif index then
      local name, _, rank, _, _, _, skillLine, modifier = GetProfessionInfo(index)
      local matches
      if isPublic(skillLine) and type(skillLine) == "number" and skillLine > 0 then
        matches = skillLine == skillLines[profession]
      elseif profession == "Herbalism" and FLT.SkillKey and isPublic(name) and type(name) == "string" then
        matches = FLT.SkillKey(name) == profession
      else
        complete = false
      end
      if matches then
        if isPublic(rank) and type(rank) == "number" and isPublic(modifier)
            and (modifier == nil or type(modifier) == "number") then
          return rank + (modifier or 0)
        end
        return
      end
    end
  end
  if complete then return nil, true end
end

local added = false
local function addRequirement(frame, profession, rank)
  local skill, unlearned = playerSkill(profession)
  local label = L[profession]
  added = true
  if unlearned then
    frame:AddLine(L["%s %d required (not learned)"]:format(label, rank), 1, 0.3, 0.3)
  elseif not skill then
    frame:AddLine(L["%s %d required"]:format(label, rank))
  elseif skill < rank then
    frame:AddLine(L["%s %d / %d required (%d short)"]:format(label, skill, rank, rank - skill), 1, 0.3, 0.3)
  else
    frame:AddLine(L["%s %d / %d required"]:format(label, skill, rank))
  end
end

tooltip:HookScript("OnTooltipCleared", function() added = false end)

-- Returns the tooltip's lines when it is safe to add one, else nil.
local function primaryLines(frame, data, key)
  if frame ~= tooltip or added or frame:IsForbidden() or frame.ShownAsMapIcon
      or not Q.Get(key) or not isPublicTable(data) then return end
  local primary = frame:GetPrimaryTooltipData()
  if not isPublicTable(primary) or data ~= primary or not isPublicTable(data.lines) then return end
  return data.lines
end

TooltipDataProcessor.AddTooltipPostCall(objectType, function(frame, data)
  local lines = primaryLines(frame, data, "gatheringSkillRequirements")
  local title = lines and lines[1]
  if not isPublicTable(title) then return end
  local name = title.leftText
  if not isPublic(name) or type(name) ~= "string" then return end

  local profession, rank = requirement(name)
  if not profession then return end
  addRequirement(frame, profession, rank)
end)

-- Classic rule: 1 up to level 10, 10 per level up to 20, then five times the level.
local function skinningRank(level)
  if not isPublic(level) or type(level) ~= "number" or level < 1 then return end
  if level <= 10 then return 1 end
  if level <= 20 then return (level - 10) * 10 end
  return level * 5
end

local skinnableTypes = { [1] = true, [2] = true } -- Beast, Dragonkin
local function isSkinnableType(unit)
  local name, id = UnitCreatureType(unit)
  if not (isPublic(name) and isPublic(id)) then return end
  if type(id) == "number" then return skinnableTypes[id] end
  -- shortcut: older clients only return a localized name, matched via C_CreatureInfo; skip if absent.
  local info = C_CreatureInfo and C_CreatureInfo.GetCreatureTypeInfo
  if not (info and name) then return end
  for typeID in pairs(skinnableTypes) do
    local entry = info(typeID)
    if isPublicTable(entry) and entry.name == name then return true end
  end
end

local function hasLine(lines, text)
  for _, line in ipairs(lines) do
    if isPublicTable(line) and isPublic(line.leftText) and line.leftText == text then return true end
  end
end

local unitType = Enum.TooltipDataType.Unit
if unitType and UnitLevel and UnitIsDead and UnitCreatureType and UnitPlayerControlled and UnitIsFriend then
  TooltipDataProcessor.AddTooltipPostCall(unitType, function(frame, data)
    local lines = primaryLines(frame, data, "skinningSkillRequirements")
    if not lines then return end
    local _, unit = frame:GetUnit()
    if not isPublic(unit) or not unit or UnitPlayerControlled(unit) or UnitIsFriend("player", unit) then return end
    -- Corpses: trust Blizzard's "Skinnable" line (covers looted and non-beast corpses).
    if UnitIsDead(unit) then
      if not (UNIT_SKINNABLE_LEATHER and hasLine(lines, UNIT_SKINNABLE_LEATHER)) then return end
    elseif not isSkinnableType(unit) then
      return
    end
    local rank = skinningRank(UnitLevel(unit))
    if rank then addRequirement(frame, "Skinning", rank) end
  end)
end

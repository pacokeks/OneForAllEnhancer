local _, enhancer = ...
local FLT = enhancer.OneForAll
local traits = C_Traits
local tooltip = GameTooltip
if not (FLT and FLT.TALENT_DATA and traits and C_ClassTalents and tooltip
    and TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit) then return end
local function N(s) return s end -- marks a text that is translated where it is shown

local L = FLT.L
local inspectConfig = Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID or -1

local function talentSummary(configID, classID, inspecting)
  local class = FLT.TALENT_DATA[classID]
  local config = configID and traits.GetConfigInfo(configID)
  if not (class and config and config.treeIDs) then return end

  local columns, positions, gaps = {}, {}, {}
  local purchased = 0
  for _, treeID in ipairs(config.treeIDs) do
    for _, nodeID in ipairs(traits.GetTreeNodes(treeID) or {}) do
      local node = traits.GetNodeInfo(configID, nodeID)
      if node and node.posX then
        local x = node.posX
        if not columns[x] then
          columns[x] = {0, 0}
          positions[#positions + 1] = x
        end
        local ranks = node.ranksPurchased or 0
        columns[x][1] = columns[x][1] + ranks
        columns[x][2] = columns[x][2] + (node.activeRank or 0)
        purchased = purchased + ranks
      end
    end
  end
  table.sort(positions)
  for i = 2, #positions do gaps[i - 1] = positions[i] - positions[i - 1] end
  table.sort(gaps)
  local columnGap = gaps[math.ceil(#gaps / 2)]
  if not columnGap then return end

  -- Forever puts all three trees in one layout, with wider gaps between trees.
  local points, tree = {0, 0, 0}, 1
  local rankField = inspecting and purchased == 0 and 2 or 1
  for i, x in ipairs(positions) do
    if i > 1 and x - positions[i - 1] > columnGap * 1.5 then tree = tree + 1 end
    if tree > 3 then return end
    points[tree] = points[tree] + columns[x][rankField]
  end
  if tree ~= 3 then return end

  local main = 1
  for i = 2, 3 do if points[i] > points[main] then main = i end end
  local name = points[main] > 0 and class.trees[main] or N"No talents"
  return string.format("%s %d || %d || %d", L[name], unpack(points)), points[main]
end

local function plain(value)
  if not issecretvalue or not issecretvalue(value) then return value end
end

local function displayedPlayer()
  local _, unit
  if TooltipUtil and TooltipUtil.GetDisplayedUnit then
    _, unit = TooltipUtil.GetDisplayedUnit(tooltip)
    unit = plain(unit)
  end
  if not unit and tooltip.GetUnit then
    _, unit = tooltip:GetUnit()
    unit = plain(unit)
  end
  if unit and plain(UnitIsPlayer(unit)) then return unit, plain(UnitGUID(unit)) end
end

local function readTalents(classID, inspecting)
  local configID = inspecting and inspectConfig or C_ClassTalents.GetActiveConfigID()
  local ok, line, mainPoints = pcall(talentSummary, configID, classID, inspecting)
  if ok then return line, mainPoints end
end

local cache = {}
local hoverGUID, attempts = nil, 0
local requests, reply = {}, nil
local nextInspect = 0
local inspectTimer
local inspectGap = 1.5

hooksecurefunc("NotifyInspect", function(unit)
  nextInspect = GetTime() + inspectGap
  unit = plain(unit)
  local guid = unit and plain(UnitGUID(unit))
  if reply and reply.guid ~= guid then reply = nil end
  if not guid or not FLT.QoL.Get("playerTooltipTalents") then return end
  local request = {guid = guid, classID = plain(select(3, UnitClass(unit)))}
  requests[guid] = request
  C_Timer.After(10, function()
    if requests[guid] == request then requests[guid] = nil end
  end)
end)

local function queueInspect(delay)
  if inspectTimer or attempts >= 3 then return end
  inspectTimer = C_Timer.NewTimer(math.max(delay or 0.05, nextInspect - GetTime()), function()
    inspectTimer = nil
    if not tooltip:IsShown() or not FLT.QoL.Get("playerTooltipTalents") then return end
    local unit, guid = displayedPlayer()
    if not guid or guid ~= hoverGUID or cache[guid] or plain(UnitIsUnit(unit, "player")) then return end
    if reply and reply.guid == guid then
      queueInspect(0.3)
      return
    end
    if GetTime() < nextInspect then
      queueInspect()
      return
    end
    attempts = attempts + 1
    if not InCombatLockdown() and not (InspectFrame and InspectFrame:IsShown()) and plain(CanInspect(unit)) then
      pcall(NotifyInspect, unit)
    end
    queueInspect(inspectGap * attempts)
  end)
end

local function finishInspect(result, attempt)
  if reply ~= result then return end
  if not FLT.QoL.Get("playerTooltipTalents") then
    reply = nil
    return
  end
  local line, mainPoints = readTalents(result.classID, true)
  if attempt < 3 and (not line or mainPoints == 0) then
    C_Timer.After(attempt == 1 and 0.3 or 0.7, function() finishInspect(result, attempt + 1) end)
    return
  end
  reply = nil
  if not line then return end
  local guid = result.guid
  cache[guid] = line
  C_Timer.After(30, function() cache[guid] = nil end)
  local _, currentGUID = displayedPlayer()
  if tooltip:IsShown() and guid == currentGUID then
    tooltip:AddLine(line, 1, 0.82, 0)
    tooltip:Show()
  end
end

local events = CreateFrame("Frame")
events:RegisterEvent("INSPECT_READY")
events:SetScript("OnEvent", function(_, _, readyGUID)
  reply = nil
  readyGUID = plain(readyGUID)
  if not readyGUID or cache[readyGUID] or not FLT.QoL.Get("playerTooltipTalents") then return end
  local unit, guid = displayedPlayer()
  if requests[readyGUID] then
    reply = requests[readyGUID]
    requests[readyGUID] = nil
  elseif readyGUID == guid and not plain(UnitIsUnit(unit, "player")) then
    reply = {guid = guid, classID = plain(select(3, UnitClass(unit)))}
  end
  if reply then finishInspect(reply, 1) end
end)

local function setHover(guid)
  if inspectTimer then
    inspectTimer:Cancel()
    inspectTimer = nil
  end
  hoverGUID, attempts = guid, 0
end

tooltip:HookScript("OnHide", function() setHover(nil) end)

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(frame)
  if frame ~= tooltip then return end
  if not FLT.QoL.Get("playerTooltipTalents") then setHover(nil); return end
  local unit, guid = displayedPlayer()
  if unit and GameTooltipTextLeft1 and RAID_CLASS_COLORS then
    local class = plain(select(2, UnitClass(unit)))
    local color = class and RAID_CLASS_COLORS[class]
    if color then GameTooltipTextLeft1:SetTextColor(color.r, color.g, color.b) end
  end
  if hoverGUID ~= guid then setHover(guid) end
  if not guid then return end
  local line
  if plain(UnitIsUnit(unit, "player")) then
    line = readTalents(plain(select(3, UnitClass(unit))), false)
  else
    line = cache[guid]
    if not line then queueInspect() end
  end
  if line then tooltip:AddLine(line, 1, 0.82, 0) end
end)

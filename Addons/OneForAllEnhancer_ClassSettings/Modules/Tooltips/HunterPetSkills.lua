-- Hunter pet skills: which skills and ranks a beast teaches and whether you know them, on its tooltip.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and UnitClass) then return end
local _, class = UnitClass("player")
if class ~= "HUNTER" then return end

local tooltip = GameTooltip
local unitType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
if not (FLT.PET_ABILITIES and FLT.HasPetRank and FLT.IsSecret and FLT.L and FLT.QoL and FLT.QoL.Get
    and tooltip and tooltip.GetPrimaryTooltipData and tooltip.GetOwner
    and tooltip.IsForbidden and tooltip.AddLine and tooltip.HookScript
    and unitType and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall
    and UnitGUID and UnitIsDead and UnitPlayerControlled) then return end

local L, Q = FLT.L, FLT.QoL
local isSecret = FLT.IsSecret
local teachers, seen = {}, {}
for _, ability in ipairs(FLT.PET_ABILITIES) do
  for _, rank in ipairs(ability.ranks or {}) do
    local key = ability.name .. ":" .. rank.rank
    for _, beast in ipairs(rank.learnFrom or {}) do
      local id = beast.npcID
      if id then
        if not teachers[id] then
          teachers[id], seen[id] = {}, {}
        end
        if not seen[id][key] then
          seen[id][key] = true
          table.insert(teachers[id], { name = ability.name, rank = rank.rank })
        end
      end
    end
  end
end

local added = false
tooltip:HookScript("OnTooltipCleared", function() added = false end)
TooltipDataProcessor.AddTooltipPostCall(unitType, function(frame, data)
  if frame ~= tooltip or added or frame:IsForbidden() or not Q.Get("hunterPetSkills")
      or isSecret(data) or type(data) ~= "table" or (issecrettable and issecrettable(data)) then return end
  local primary = frame:GetPrimaryTooltipData()
  if isSecret(primary) or type(primary) ~= "table" or (issecrettable and issecrettable(primary))
      or data ~= primary then return end
  local owner = frame:GetOwner()
  if isSecret(owner) or not owner or (owner ~= WorldFrame and owner ~= UIParent) then return end
  local guid, mouseoverGUID = data.guid, UnitGUID("mouseover")
  -- The tooltip's unit token may resolve to "target" when the same beast is selected.
  if isSecret(guid, mouseoverGUID) or type(guid) ~= "string" or guid ~= mouseoverGUID then return end
  local id = tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
  local skills = teachers[id]
  if not skills then return end
  local dead, controlled = UnitIsDead("mouseover"), UnitPlayerControlled("mouseover")
  if isSecret(dead, controlled) or dead or controlled then return end

  added = true
  frame:AddLine(L["Hunter pet skills"], 1, 0.82, 0)
  for _, skill in ipairs(skills) do
    local known = FLT:HasPetRank(skill.name, skill.rank)
    local status = known and L["Learned"] or L["Not recorded as learned"]
    frame:AddLine(L["%s (Rank %d) - %s"]:format(L[skill.name], skill.rank, status),
      known and 0.45 or 1, 1, known and 0.55 or 1)
  end
end)

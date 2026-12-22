local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.L and FLT.Msg and CreateFrame and C_Timer and C_Timer.After
    and GetProfessions and GetProfessionInfo) then return end

local gathering = {
  [2366] = 182, [2368] = 182, [3570] = 182, [11993] = 182, -- Herbalism
  [2575] = 186, [2576] = 186, [3564] = 186, [10248] = 186, -- Mining
  [8613] = 393, [8617] = 393, [8618] = 393, [10768] = 393, -- Skinning
}
local warned = {}

local function check(line)
  if not FLT.QoL.Get("gatheringWarning") then return end
  local professions = { GetProfessions() }
  for slot = 1, 6 do
    local index = professions[slot]
    if not (issecretvalue and issecretvalue(index)) and index then
      local name, _, rank, cap, _, _, skill = GetProfessionInfo(index)
      if issecretvalue and (issecretvalue(skill) or issecretvalue(name)
          or issecretvalue(rank) or issecretvalue(cap)) then return end
      if line == 182 and (not skill or skill == 0) and name and FLT.SkillKey and FLT.SkillKey(name) == "Herbalism" then
        skill = 182
      end
      if skill == line then
        if (cap ~= 75 and cap ~= 150 and cap ~= 225) or warned[line] == cap
            or not rank or rank < FLT.QoL.Get("gatheringWarning" .. cap) or rank > cap or not name then return end
        warned[line] = cap
        local message = FLT.L["%s %d/%d - Visit a trainer to raise your skill cap."]:format(name, rank, cap)
        FLT.Msg(message)
        if RaidWarningFrame and RaidWarningFrame.AddMessage and ChatTypeInfo then
          RaidWarningFrame:AddMessage(message, ChatTypeInfo.RAID_WARNING, 5)
        end
        return
      end
    end
  end
end

local events = CreateFrame("Frame")
events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
events:SetScript("OnEvent", function(_, _, _, _, spell)
  if issecretvalue and issecretvalue(spell) then return end
  local line = gathering[spell]
  if line and FLT.QoL.Get("gatheringWarning") then
    -- Give the profession API time to reflect this skill gain.
    C_Timer.After(0.3, function() check(line) end)
  end
end)

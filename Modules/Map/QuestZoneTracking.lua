local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and hooksecurefunc and QuestLogQuests_Update and QuestScrollFrame and C_QuestLog
    and C_QuestLog.AddQuestWatch and C_QuestLog.GetInfo) then return end
local L, Q = FLT.L, FLT.QoL

-- A checkbox on every zone line of the quest log: tracks all quests of that zone, or none of them.
local function quests(header)
  local ids, tracked = {}, 0
  for index = header + 1, C_QuestLog.GetNumQuestLogEntries() do
    local info = C_QuestLog.GetInfo(index)
    if not info or info.isHeader then break end
    if info.questID and not (info.isHidden or info.isTask or info.isBounty) then
      ids[#ids + 1] = info.questID
      if C_QuestLog.GetQuestWatchType(info.questID) ~= nil then tracked = tracked + 1 end
    end
  end
  return ids, tracked
end

local checks = {} -- [Blizzard's zone line] = our checkbox; the lines are reused
local update

local function click(self)
  local ids, tracked = quests(self:GetParent().questLogIndex)
  local remove = tracked == #ids
  local limit = Constants and Constants.QuestWatchConsts and Constants.QuestWatchConsts.MAX_QUEST_WATCHES or 25
  for _, id in ipairs(ids) do
    local watched = C_QuestLog.GetQuestWatchType(id) ~= nil
    if remove then
      C_QuestLog.RemoveQuestWatch(id)
    elseif not watched then
      if C_QuestLog.GetNumQuestWatches() >= limit then
        UIErrorsFrame:AddMessage(OBJECTIVES_WATCH_TOO_MANY, 1, 0.1, 0.1)
        break
      end
      C_QuestLog.AddQuestWatch(id)
    end
  end
  update()
end

local function create(header)
  local check = FLT.SkinBlizz(CreateFrame("CheckButton", nil, header, "UICheckButtonTemplate"))
  check:SetSize(20, 20)
  if header.CollapseButton then check:SetPoint("RIGHT", header.CollapseButton, "LEFT", -2, 0)
  else check:SetPoint("RIGHT", -24, 0) end
  check:SetScript("OnClick", click)
  check:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(L["Track all quests of this zone"], 1, 0.82, 0)
    GameTooltip:Show()
  end)
  check:SetScript("OnLeave", function() GameTooltip:Hide() end)
  checks[header] = check
  return check
end

function update()
  local on = Q.Get("questZoneTracking")
  if not on then
    for _, check in pairs(checks) do check:Hide() end
    return
  end
  if not QuestScrollFrame.headerFramePool then return end
  for header in QuestScrollFrame.headerFramePool:EnumerateActive() do
    local ids, tracked = {}, 0
    if header.questLogIndex then ids, tracked = quests(header.questLogIndex) end
    local check = checks[header] or create(header)
    check:SetShown(#ids > 0)
    check:SetChecked(#ids > 0 and tracked == #ids)
  end
end
hooksecurefunc("QuestLogQuests_Update", update)
Q.On("questZoneTracking", update)

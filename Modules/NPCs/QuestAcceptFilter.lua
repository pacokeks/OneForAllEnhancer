local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.IsQuestGrey and FLT.QoL.QuestPaused and C_QuestLog and CreateFrame)
    or enhancer.Standalone then return end
local Q = FLT.QoL

-- OneForAll's "Accept quests automatically" always leaves grey quests alone and asks only FLT.IsQuestGrey, which nothing
-- else uses. Here the player chooses for grey and for green quests.
local isGrey = FLT.IsQuestGrey

local function questLevel(id)
  local level = C_QuestLog.GetQuestDifficultyLevel and C_QuestLog.GetQuestDifficultyLevel(id)
  if type(level) == "number" and level > 0 then return level end
  for _, pins in pairs(FLT.QUEST_PINS or {}) do -- "\n<quest>|<level>|..."
    level = tonumber(pins:match("\n" .. id .. "|(%d+)|"))
    if level then return level end
  end
end

local function except(key,id)
  if not Q.Get("questExceptions") then return false end
  local guid=UnitGUID and UnitGUID("npc")
  local npc=not (issecretvalue and issecretvalue(guid)) and type(guid)=="string" and guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  for token in (Q.Get(key) or ""):lower():gmatch("[^,%s]+") do
    if (id and tonumber(token)==id) or (npc and token=="npc:"..npc) then return true end
  end
  return false
end

-- OFA checks this again inside its delayed reward callback.
local paused=Q.QuestPaused
function Q.QuestPaused(...)
  if paused(...) then return true end
  if not Q.Get("questExceptions") or not GetQuestID then return false end
  local id=GetQuestID()
  if (issecretvalue and issecretvalue(id)) or not id or id<=0 then return false end
  if (C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(id))
    or (C_QuestLog.GetLogIndexForQuestID and (C_QuestLog.GetLogIndexForQuestID(id) or 0)>0)
    or (IsQuestCompletable and IsQuestCompletable()) then
    return except("questTurnExcept",id)
  end
  return false
end

function FLT.IsQuestGrey(id, level)
  if except("questAcceptExcept",id) then return true end
  if not (level and level > 0) then level = id and id > 0 and questLevel(id) or nil end
  if isGrey(id, level) then return Q.Get("questSkipGrey") end
  -- green: three or more levels below the player and not grey
  return Q.Get("questSkipGreen") and level ~= nil and level <= UnitLevel("player") - 3 or false
end

-- In a list of several quests OneForAll also skips everything the game calls trivial. With grey quests allowed, take
-- the first of those once OneForAll finds nothing else to do in that list.
local function first(quests)
  local grey
  for _, quest in ipairs(quests) do
    if not quest.repeatable then
      local skip = FLT.IsQuestGrey(quest.id, quest.level)
      if not quest.trivial and not skip then return end -- OneForAll takes this one
      if quest.trivial and not skip then grey = grey or quest end
    end
  end
  return grey
end

local function turnsIn(id, title, complete, repeatable)
  return Q.Get("autoTurnIn") and not except("questTurnExcept",id) and complete and not repeatable
    and not (Q.RepeatableID and Q.RepeatableID(id)) and not (Q.JustTurnedIn and Q.JustTurnedIn(title))
end

local events = CreateFrame("Frame")
events:RegisterEvent("GOSSIP_SHOW")
events:RegisterEvent("QUEST_GREETING")
events:SetScript("OnEvent", function(_, event)
  if Q.Get("questSkipGrey") or not Q.Get("autoAccept") or Q.QuestPaused() then return end
  local quests = {}
  if event == "GOSSIP_SHOW" then
    if not (C_GossipInfo and C_GossipInfo.GetAvailableQuests) then return end
    for _, q in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
      if turnsIn(q.questID, q.title, q.isComplete, q.repeatable or (q.frequency or 0) ~= 0) then return end
    end
    for _, q in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
      quests[#quests + 1] = { id = q.questID, level = q.questLevel, trivial = q.isTrivial,
        repeatable = q.repeatable or (q.frequency or 0) ~= 0 }
    end
    local quest = first(quests)
    if quest then C_GossipInfo.SelectAvailableQuest(quest.id) end
  elseif GetNumAvailableQuests and GetAvailableQuestInfo then
    for i = 1, GetNumActiveQuests() or 0 do
      local title, complete = GetActiveTitle(i)
      if turnsIn(GetActiveQuestID and GetActiveQuestID(i), title, complete) then return end
    end
    for i = 1, GetNumAvailableQuests() or 0 do
      local trivial, _, repeatable, _, id = GetAvailableQuestInfo(i)
      quests[i] = { index = i, id = id, trivial = trivial, repeatable = repeatable }
    end
    local quest = first(quests)
    if quest then SelectAvailableQuest(quest.index) end
  end
end)

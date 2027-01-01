local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q, RT = FLT and FLT.QoL, enhancer.RollTracker
if not (Q and RT and C_Timer and CreateFrame) then return end

local function available()
  return C_LootHistory and C_LootHistory.GetAllEncounterInfos and C_LootHistory.GetSortedDropsForEncounter
    and GroupLootHistoryFrame and not (GroupLootHistoryFrame.IsForbidden and GroupLootHistoryFrame:IsForbidden())
end
RT.HasLootHistory = available

local function complete(id)
  if not id or (issecretvalue and issecretvalue(id)) then return false end
  local found
  for _, encounter in ipairs(C_LootHistory.GetAllEncounterInfos() or {}) do
    if issecretvalue and issecretvalue(encounter.encounterID) then return false end
    local drops = C_LootHistory.GetSortedDropsForEncounter(encounter.encounterID)
    if not drops then return false end
    for _, drop in ipairs(drops) do
      if (issecretvalue and (issecretvalue(drop.winner) or issecretvalue(drop.allPassed)))
        or (type(drop.winner) ~= "table" and drop.allPassed ~= true) then return false end
      if encounter.encounterID == id then found = true end
    end
  end
  return found
end
local listener = CreateFrame("Frame")
local pending, waiting
local function cancel()
  if pending then pending:Cancel(); pending = nil end
  if waiting then listener:UnregisterEvent("PLAYER_REGEN_ENABLED"); waiting = nil end
end
local function eligible(id)
  return RT.Enabled() and Q.Get("rollCloseHistory") and available() and complete(id)
end
local function close(id)
  if not eligible(id) or not GroupLootHistoryFrame:IsShown() then return end
  if InCombatLockdown() then
    waiting = id
    listener:RegisterEvent("PLAYER_REGEN_ENABLED")
  else
    GroupLootHistoryFrame:Hide()
  end
end
listener:SetScript("OnEvent", function(_, event, id)
  local deferred = waiting
  cancel()
  if event == "PLAYER_REGEN_ENABLED" then
    close(deferred)
  elseif eligible(id) then
    pending = C_Timer.NewTimer(5, function() pending = nil; close(id) end)
  end
end)
Q.On("rollCloseHistory", cancel)
if C_LootHistory and C_LootHistory.GetAllEncounterInfos then listener:RegisterEvent("LOOT_HISTORY_UPDATE_DROP") end

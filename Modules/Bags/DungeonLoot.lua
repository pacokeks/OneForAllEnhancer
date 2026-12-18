local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CreateFrame and IsInInstance and IsInGroup and IsInRaid
    and UnitIsGroupLeader and InCombatLockdown) then return end
local Q = FLT.QoL
local getMethod = C_PartyInfo and C_PartyInfo.GetLootMethod or GetLootMethod
local setMethod = C_PartyInfo and C_PartyInfo.SetLootMethod or SetLootMethod
if not (getMethod and setMethod) then return end

local GROUP = Enum and Enum.LootMethod and Enum.LootMethod.Group or 3
local handled = false
local function update(_, event)
  local inside, kind = IsInInstance()
  if not Q.Get("dungeonGroupLoot") or not inside or kind ~= "party"
      or not IsInGroup() or IsInRaid() or not UnitIsGroupLeader("player") then
    handled = false
    return
  end
  -- Respect manual loot changes until the next entry or leadership change.
  if event == "PLAYER_ENTERING_WORLD" then handled = false end
  if handled or InCombatLockdown() then return end
  local method = getMethod()
  if method == nil then return end
  handled = true
  if method ~= GROUP and method ~= "group" then
    setMethod(C_PartyInfo and C_PartyInfo.SetLootMethod and GROUP or "group")
  end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("PARTY_LEADER_CHANGED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", update)
Q.On("dungeonGroupLoot", update)

local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.Msg and FLT.L and CreateFrame and C_Timer and C_Timer.After
    and GetInventoryItemID and C_Item and C_Item.GetItemInfoInstant and UnitAffectingCombat) then return end

local function poleEquipped()
  local id = GetInventoryItemID("player", 16)
  if not id then return false end
  local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(id)
  return class == 2 and subclass == 20
end

local pending
local function warn()
  pending = false
  if not (FLT.QoL.Get("fishingPoleWarning") and UnitAffectingCombat("player") and poleEquipped()) then return end
  local message = FLT.L["You're fighting with a fishing pole! Switch to your weapon."]
  FLT.Msg(message)
  if RaidWarningFrame and RaidWarningFrame.AddMessage and ChatTypeInfo then
    RaidWarningFrame:AddMessage(message, ChatTypeInfo.RAID_WARNING, 5)
  end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function()
  if pending or not FLT.QoL.Get("fishingPoleWarning") or not poleEquipped() then return end
  -- Give Fishing's automatic weapon swap time to finish.
  pending = true
  C_Timer.After(0.5, warn)
end)

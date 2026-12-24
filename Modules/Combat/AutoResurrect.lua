local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CreateFrame and AcceptResurrect) then return end
local Q = FLT.QoL

-- Standing up mid-wipe can mean dying again, so combat requires a second opt-in.
local frame = CreateFrame("Frame")
frame:RegisterEvent("RESURRECT_REQUEST")
frame:SetScript("OnEvent", function(_, _, caster)
  if not Q.Get("autoAcceptResurrect") then return end
  if not Q.Get("acceptCombatRes") then
    if InCombatLockdown and InCombatLockdown() then return end
    if UnitAffectingCombat and caster then
      local ok, combat = pcall(UnitAffectingCombat, caster)
      if not ok or FLT.IsSecret and FLT.IsSecret(combat) or combat then return end
    end
  end
  AcceptResurrect()
  if StaticPopup_Hide then
    StaticPopup_Hide("RESURRECT")
    StaticPopup_Hide("RESURRECT_NO_SICKNESS")
    StaticPopup_Hide("RESURRECT_NO_TIMER")
  end
end)

local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CreateFrame and AcceptResurrect) then return end
local Q = FLT.QoL

-- Accepts a resurrection at once. Not while the caster fights: standing up mid-wipe usually means dying again.
local frame = CreateFrame("Frame")
frame:RegisterEvent("RESURRECT_REQUEST")
frame:SetScript("OnEvent", function(_, _, caster)
  if not Q.Get("autoAcceptResurrect") or (UnitAffectingCombat and caster and UnitAffectingCombat(caster)) then return end
  AcceptResurrect()
  if StaticPopup_Hide then
    StaticPopup_Hide("RESURRECT")
    StaticPopup_Hide("RESURRECT_NO_SICKNESS")
    StaticPopup_Hide("RESURRECT_NO_TIMER")
  end
end)

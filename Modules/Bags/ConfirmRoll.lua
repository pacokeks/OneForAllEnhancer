local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and ConfirmLootRoll and C_Timer and enhancer.OptionEvents) then return end
local Q = FLT.QoL
-- Confirm only a roll already chosen by the player. Never disable Blizzard's popup handler.
enhancer.OptionEvents("confirmRoll", "CONFIRM_LOOT_ROLL", function(_, _, id, roll)
  if roll ~= 1 and roll ~= 2 then return end
  C_Timer.After(0, function()
    if not Q.Get("confirmRoll") or InCombatLockdown() then return end
    local popup = StaticPopup_FindVisible and StaticPopup_FindVisible("CONFIRM_LOOT_ROLL", id)
    if popup and popup.data == id and popup.data2 == roll then
      local ok = popup.GetButton1 and popup:GetButton1() or popup.button1
      if ok then ok:Click(); return end
    end
    ConfirmLootRoll(id, roll)
  end)
end)

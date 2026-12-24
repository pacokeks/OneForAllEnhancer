local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.OptionEvents and C_Timer and ConfirmLootSlot and IsInGroup) then return end
local Q = FLT.QoL

-- Looting alone: nobody else could want the item, so the "will be bound to you" question is answered with yes.
enhancer.OptionEvents("confirmLootBind", "LOOT_BIND_CONFIRM", function(_, _, slot)
  C_Timer.After(0, function() -- after Blizzard has opened its dialog
    if not Q.Get("confirmLootBind") or IsInGroup() then return end
    ConfirmLootSlot(slot)
    if StaticPopup_Hide then StaticPopup_Hide("LOOT_BIND") end
  end)
end)

local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.OptionEvents and C_Timer and RollOnLoot and GetLootRollItemInfo) then return end
local Q = FLT.QoL
local UNCOMMON, GREED = 2, 2

enhancer.OptionEvents("greedGreens", "START_LOOT_ROLL", function(_, _, id)
  C_Timer.After(0, function() -- after the roll windows have opened
    if not Q.Get("greedGreens") then return end
    local _, name, _, quality, bindOnPickUp, _, canGreed = GetLootRollItemInfo(id)
    if name and quality == UNCOMMON and not bindOnPickUp and canGreed then RollOnLoot(id, GREED) end
  end)
end)

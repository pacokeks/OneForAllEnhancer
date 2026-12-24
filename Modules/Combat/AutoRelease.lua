local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.OptionEvents and C_Timer and RepopMe and IsInInstance) then return end
local Q = FLT.QoL

-- Battlegrounds only: anywhere else a resurrection may still come. A soulstone or Reincarnation stays the player's choice.
enhancer.OptionEvents("releaseInBattleground", "PLAYER_DEAD", function()
  C_Timer.After(0.5, function() -- the self-resurrection options arrive shortly after the death
    if not Q.Get("releaseInBattleground") or UnitIsGhost("player") or not UnitIsDeadOrGhost("player") then return end
    local _, kind = IsInInstance()
    if kind ~= "pvp" then return end
    local own = C_DeathInfo and C_DeathInfo.GetSelfResurrectOptions and C_DeathInfo.GetSelfResurrectOptions()
    if own and #own > 0 then return end
    RepopMe()
  end)
end)

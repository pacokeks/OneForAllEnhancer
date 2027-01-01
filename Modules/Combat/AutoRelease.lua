local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.OptionEvents and C_Timer and RepopMe and IsInInstance) then return end
local Q = FLT.QoL

-- Battlegrounds only: anywhere else a resurrection may still come. A soulstone or Reincarnation stays the player's choice.
local generation=0
local function zone()
  return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
end
enhancer.OptionEvents("releaseInBattleground", "PLAYER_DEAD PLAYER_ALIVE PLAYER_UNGHOST PLAYER_LEAVING_WORLD", function(_,event)
  generation=generation+1
  if event~="PLAYER_DEAD" or select(2,IsInInstance())~="pvp" then return end
  local key,map=generation,zone()
  local instance=GetInstanceInfo and select(8,GetInstanceInfo())
  C_Timer.After(math.max(0,math.min(3000,tonumber(Q.Get("releaseDelay")) or 500))/1000, function() -- the self-resurrection options arrive shortly after the death
    if not Q.Get("releaseInBattleground") or UnitIsGhost("player") or not UnitIsDeadOrGhost("player") then return end
    local inside, kind = IsInInstance()
    if not inside or kind ~= "pvp" then return end
    if key~=generation or (IsShiftKeyDown and IsShiftKeyDown()) or map~=zone()
      or (instance and select(8,GetInstanceInfo())~=instance) then return end
    for id in (Q.Get("releaseExcept") or ""):gmatch("%d+") do
      if not map or tonumber(id)==map then return end
    end
    local own = C_DeathInfo and C_DeathInfo.GetSelfResurrectOptions and C_DeathInfo.GetSelfResurrectOptions()
    if own and #own > 0 then return end
    RepopMe()
  end)
end,function() generation=generation+1 end)

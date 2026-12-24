local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.OptionEvents and C_Timer and Screenshot) then return end

-- A moment later the level-up banner or the falling boss is on screen.
local function shoot() C_Timer.After(1, function() Screenshot() end) end

enhancer.OptionEvents("screenshotLevel", "PLAYER_LEVEL_UP", shoot)

-- The client may send both events for one kill.
local last
enhancer.OptionEvents("screenshotBoss", "BOSS_KILL ENCOUNTER_END", function(_, event, _, _, _, _, success)
  if event == "ENCOUNTER_END" and success ~= 1 then return end
  local now = GetTime()
  if last and now - last < 10 then return end
  last = now
  shoot()
end)

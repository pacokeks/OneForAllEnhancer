local _, enhancer = ...
local FLT, D = enhancer.OneForAll, enhancer.Decurse
if not (D and D.NewSquare) then return end
local Q = FLT.QoL

-- Decurse beside HealBot: a clickable Decurse square right of every HealBot bar, for that bar's member. HealBot
-- keeps its unit bars inside the heal frames f1_HealBot_Action to f10_HealBot_Action; any button there with a
-- "unit" attribute counts. The square lives on the bar, so it shows, hides and moves with it. HealBot's bars are
-- protected: squares are created and rebound only out of combat, and only painted in combat.
local squares = {} -- squares[healBotBar] = our square beside it
local ticker

local function walk(parent, depth)
  for _, child in ipairs({ parent:GetChildren() }) do
    if child:IsObjectType("Button") and child:GetAttribute("unit") then
      squares[child] = squares[child] or D.NewSquare(child, child:GetAttribute("unit"))
    elseif depth > 1 then
      walk(child, depth - 1)
    end
  end
end

local function refresh()
  if InCombatLockdown() then
    D.OutOfCombat(D.RefreshHealBot)
    return
  end
  local on = Q.Get("decurseHealBot") and #D.actions > 0
  if on then
    for index = 1, 10 do
      local group = _G["f" .. index .. "_HealBot_Action"]
      if group then walk(group, 3) end
    end
  end
  for bar, square in pairs(squares) do
    local unit = on and bar:GetAttribute("unit") or nil
    local size = Q.Get("decurseHealBotSize") or 24
    if unit and (unit ~= square.ofaeUnit or size ~= square.ofaeSize) then
      square.ofaeSize = size
      D.BindSquare(square, unit, size, function(button) button:SetPoint("LEFT", bar, "RIGHT", 2, 0) end)
    elseif not unit and square.ofaeUnit then
      square:Hide()
      square:SetAttribute("unit", nil)
      square.ofaeUnit = nil
    end
  end
  D.PaintSquares()
  if on and not ticker then
    ticker = C_Timer.NewTicker(0.5, function()
      FLT.SafeCall("DecurseHealBot", InCombatLockdown() and D.PaintSquares or refresh)
    end)
  elseif not on and ticker then
    ticker:Cancel()
    ticker = nil
  end
end

D.RefreshHealBot = function() FLT.SafeCall("DecurseHealBot", refresh) end
Q.On("decurseHealBot", D.RefreshHealBot)
Q.On("decurseHealBotSize", D.RefreshHealBot)

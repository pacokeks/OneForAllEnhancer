local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local OFA = S.OFA

-- 8. Minimap button bar --------------------------------------------------------
-- OneForAll's bar of collected minimap buttons (MinimapCollector.lua: the bar OneForAllMinimapCollectorBar, opened
-- by the button OneForAllMinimapCollector) closes as soon as the mouse is on neither of them (Larry 2026-12-02).
-- OneForAll's own "Bar closes after" setting counts whole seconds, from its own choice list. 0.4 s of grace lets
-- the mouse cross the 4 px gap between the button and the bar. The bar is made late (when the collector is
-- switched on), so it is looked for after each of OneForAll's refreshes of it.
local function closeWhenLeft()
  local bar = _G.OneForAllMinimapCollectorBar
  if not bar or bar._closesWhenLeft then return end
  bar._closesWhenLeft = true
  -- On a frame of its own inside the bar: Enhancer's collector sets and clears the bar's own OnUpdate script for
  -- its button dragging and bar sizing (Modules/Map/MinimapCollector.lua), which drops a hook on it. A child's
  -- OnUpdate runs only while the bar is shown. The bar stays open while the left button is held: a drag or a
  -- resize can take the mouse off the bar, and both end only while it is shown.
  local away = 0
  local watch = CreateFrame("Frame", nil, bar)
  watch:SetScript("OnShow", function() away = 0 end)
  watch:SetScript("OnUpdate", function(_, elapsed)
    local button = _G.OneForAllMinimapCollector
    if bar:IsMouseOver() or (button and button:IsMouseOver())
      or (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then away = 0; return end
    away = away + (elapsed or 0)
    if away >= 0.4 then bar:Hide() end
  end)
end
if type(OFA.MinimapCollectorRefresh) == "function" and hooksecurefunc then
  hooksecurefunc(OFA, "MinimapCollectorRefresh", closeWhenLeft)
end
closeWhenLeft()

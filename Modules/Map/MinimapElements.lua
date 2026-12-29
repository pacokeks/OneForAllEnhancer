local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CreateFrame and C_Timer and C_Timer.NewTicker and MinimapCluster and Minimap) then return end
local Q = FLT.QoL

-- Hides single parts of Blizzard's minimap, always or until the mouse is over the minimap. Only transparency and mouse
-- are changed: the game shows and hides these frames itself.
local elements = {
  { key = "hideMinimapClock", frame = function() return TimeManagerClockButton end },
  { key = "hideMinimapCalendar", frame = function() return GameTimeFrame end },
  { key = "hideMinimapTracking", frame = function() return MinimapCluster.Tracking end,
    mouse = function() return MinimapCluster.Tracking.Button end },
  { key = "hideMinimapZone", frame = function() return MinimapCluster.ZoneTextButton end },
}

local ticker
local function paint()
  local over = MinimapCluster:IsMouseOver() or Minimap:IsMouseOver()
  for _, element in ipairs(elements) do
    local frame = element.frame()
    if frame then
      local hide = Q.Get(element.key)
      if hide and Q.Get(element.key .. "Mode") == "hover" then hide = not (over or frame:IsMouseOver()) end
      hide = hide and true or false
      if (element.hidden or false) ~= hide then
        element.hidden = hide
        frame:SetAlpha(hide and 0 or 1)
        local mouse = element.mouse and element.mouse() or frame
        mouse:EnableMouse(not hide)
      end
    end
  end
end

local function apply()
  -- EllesmereUI's minimap hides these parts for good and draws its own, with its own options
  if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUIMinimap") then return end
  local hover = false
  for _, element in ipairs(elements) do
    if Q.Get(element.key) and Q.Get(element.key .. "Mode") == "hover" then hover = true end
  end
  if hover and not ticker then ticker = C_Timer.NewTicker(0.1, paint)
  elseif not hover and ticker then ticker:Cancel(); ticker = nil end
  paint()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ADDON_LOADED") -- the clock comes with Blizzard_TimeManager
events:SetScript("OnEvent", function(_, event, name)
  if event ~= "ADDON_LOADED" or name == "Blizzard_TimeManager" then apply() end
end)
for _, element in ipairs(elements) do
  Q.On(element.key, apply)
  Q.On(element.key .. "Mode", apply)
end

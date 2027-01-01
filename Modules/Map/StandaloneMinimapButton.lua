-- Without OneForAll: a button at the minimap that opens Enhancer's own settings window. With OneForAll its minimap
-- button and Quality of Life tab do that, so this file does nothing.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (enhancer.Standalone and FLT and FLT.QoL and Minimap and CreateFrame) then return end
local Q, L = FLT.QoL, FLT.L
local shownKey, angleKey = "standaloneMinimapButton", "standaloneMinimapAngle"

local button = CreateFrame("Button", "OneForAllEnhancerMinimapButton", Minimap)
button:SetSize(31, 31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:RegisterForClicks("LeftButtonUp")
button:RegisterForDrag("LeftButton")
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
local background = button:CreateTexture(nil, "BACKGROUND")
background:SetSize(20, 20)
background:SetPoint("TOPLEFT", 7, -5)
background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetSize(18, 18)
icon:SetPoint("TOPLEFT", 7, -6)
icon:SetTexture("Interface\\AddOns\\OneForAllEnhancer\\Assets\\Icon")
local border = button:CreateTexture(nil, "OVERLAY")
border:SetSize(53, 53)
border:SetPoint("TOPLEFT")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

-- the button sits on the minimap's rim, at angle degrees (0 = right, counter-clockwise)
local function place(angle)
  local radians = math.rad(tonumber(angle) or 225)
  local radius = (Minimap:GetWidth() or 140) / 2 + 5
  button:ClearAllPoints()
  local x,y=math.cos(radians),math.sin(radians)
  if enhancer.SquareRim then x,y=enhancer.SquareRim(x,y) end
  button:SetPoint("CENTER", Minimap, "CENTER", x*radius, y*radius)
end

local function cursorAngle()
  local x, y = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale()
  local cx, cy = Minimap:GetCenter()
  return math.deg(math.atan2(y / scale - cy, x / scale - cx))
end

button:SetScript("OnDragStart", function(self)
  self:SetScript("OnUpdate", function() place(cursorAngle()) end)
end)
button:SetScript("OnDragStop", function(self)
  self:SetScript("OnUpdate", nil)
  Q.Set(angleKey, math.floor(cursorAngle() + 0.5))
end)
button:SetScript("OnClick", function() if enhancer.ToggleSettings then enhancer.ToggleSettings() end end)
button:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:AddLine("OneForAll Enhancer", 1, 0.82, 0)
  GameTooltip:AddLine(L["Click to open the settings. Drag to move the button."], 1, 1, 1, true)
  GameTooltip:Show()
end)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- the saved values arrive after this file loaded: the store calls both listeners then (Core/Standalone.lua)
enhancer.PlaceMapButton=function() place(Q.Get(angleKey)) end
Q.On(angleKey, place)
Q.On(shownKey, function(shown) button:SetShown(shown and true or false) end)
place(Q.Get(angleKey))
button:SetShown(Q.Get(shownKey) and true or false)

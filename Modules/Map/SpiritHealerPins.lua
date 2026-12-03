local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q, L, LM = FLT and FLT.QoL, FLT and FLT.L, FLT and FLT.MapLandmarks
local locations = enhancer.SpiritHealerLocations
local map = WorldMapFrame
if not (Q and Q.Get and Q.On and L and LM and LM.Canvas and locations and map
    and map.HookScript and map.IsShown and map.GetMapID and CreateFrame and hooksecurefunc and GameTooltip) then return end

local key = "mapSpiritHealers"
local pool, used = {}, 0

local function closeTooltip(pin)
  if GameTooltip:IsOwned(pin) then GameTooltip:Hide() end
end

local function clear()
  for i = 1, used do
    closeTooltip(pool[i])
    pool[i]:Hide()
  end
  used = 0
end

local function acquire(child)
  used = used + 1
  local pin = pool[used]
  if pin then return pin end
  pin = CreateFrame("Frame", nil, child)
  pin:SetSize(16, 16)
  pin:EnableMouse(true)
  local icon = pin:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  icon:SetAtlas("Vehicle-TempleofKotmogu-GreenBall")
  pin:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(L["Spirit Healer"])
    GameTooltip:Show()
  end)
  pin:SetScript("OnLeave", closeTooltip)
  pool[used] = pin
  return pin
end

local function refresh()
  clear()
  if not (Q.Get(key) and map:IsShown()) then return end
  local coords = locations[map:GetMapID()]
  if not coords then return end
  local child, width, height, scale, level = LM.Canvas()
  if not child then return end
  for i = 1, #coords, 2 do
    local pin = acquire(child)
    pin:SetScale(scale)
    pin:SetFrameLevel(level)
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", child, "TOPLEFT", coords[i] / 100 * width / scale, -coords[i + 1] / 100 * height / scale)
    pin:Show()
  end
end

map:HookScript("OnShow", refresh)
map:HookScript("OnHide", clear)
if map.OnMapChanged then hooksecurefunc(map, "OnMapChanged", refresh) end
if map.OnCanvasScaleChanged then hooksecurefunc(map, "OnCanvasScaleChanged", refresh) end
Q.On(key, refresh)

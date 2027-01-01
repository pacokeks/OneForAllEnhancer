local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q, L, LM = FLT and FLT.QoL, FLT and FLT.L, FLT and FLT.MapLandmarks
local map = WorldMapFrame
if not (Q and Q.Get and Q.On and L and map and map.GetMapID and map.IsShown
  and map.HookScript and hooksecurefunc and CreateFrame and GameTooltip and C_Item and C_Item.GetItemIconByID
  and C_Spell and C_Spell.GetSpellTexture) then return end

-- FelwoodSongflowerFruits location data, in tenths of a map percent.
local plants = {
  { key = "felwoodSong", name = L["Songflower"], spell = 15366,
    639,61, 558,104, 506,139, 633,226, 402,444, 344,522, 401,565, 483,757, 459,852, 529,878 },
  { key = "felwoodBerries", name = L["Windblossom Berries"], item = 11950,
    558,70, 454,183, 388,219, 552,235, 575,200, 448,417, 344,487, 390,591, 366,620, 500,800 },
  { key = "felwoodRoots", name = L["Whipper Root Tuber"], item = 11951,
    494,122, 407,191, 506,183, 431,470, 341,602, 401,852 },
  { key = "felwoodBreath", name = L["Night Dragon's Breath"], item = 11952,
    425,139, 506,304, 351,589, 407,783 },
}

local function leave(pin)
  if GameTooltip:IsOwned(pin) then GameTooltip:Hide() end
end

local function makePin(canvas, plant, i)
  local pin = CreateFrame("Frame", nil, canvas)
  pin:EnableMouse(true)
  pin.back = pin:CreateTexture(nil, "BACKGROUND")
  pin.back:SetAllPoints()
  pin.back:SetColorTexture(0, 0, 0, 1)
  pin.icon = pin:CreateTexture(nil, "ARTWORK")
  pin.icon:SetAllPoints()
  pin.icon:SetTexCoord(.08, .92, .08, .92)
  pin.mask = pin:CreateMaskTexture()
  pin.mask:SetAllPoints()
  pin.mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  pin.round = false
  pin:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(plant.name)
    GameTooltip:AddLine(("%.1f, %.1f"):format(plant[i] / 10, plant[i + 1] / 10))
    if Q.Get("felwoodHarvest") then
      local when, estimate = enhancer.FelwoodHarvest(plant, i)
      GameTooltip:AddLine(when)
      if estimate then GameTooltip:AddLine(estimate) end
    end
    GameTooltip:Show()
  end)
  pin:SetScript("OnMouseUp", function(self, button)
    if Q.Get("felwoodHarvest") and (button == "LeftButton" or button == "RightButton") and self:IsMouseOver() then
      enhancer.FelwoodHarvest(plant, i, button)
      self:GetScript("OnEnter")(self)
    end
  end)
  pin:SetScript("OnLeave", leave)
  pin:SetScript("OnHide", leave)
  return pin
end

local function setRound(pin, round)
  if pin.round == round then return end -- a mask must not be added twice
  pin.round = round
  local method = round and "AddMaskTexture" or "RemoveMaskTexture"
  pin.icon[method](pin.icon, pin.mask)
  pin.back[method](pin.back, pin.mask)
end

-- Without OneForAll: the same values as its LM.Canvas, read from Blizzard's map.
local function ownCanvas()
  local scroll = map.ScrollContainer
  local child = scroll and scroll.Child
  if not child then return end
  local w, h = child:GetWidth(), child:GetHeight()
  if w <= 0 or h <= 0 then return end
  local zoom = scroll.GetCanvasScale and scroll:GetCanvasScale() or 1
  -- the map's own pins start near level 2000; asking its level manager would taint them
  return child, w, h, 1 / math.max(.1, zoom), math.min(child:GetFrameLevel() + 3000, 9000)
end
local getCanvas = LM and LM.Canvas or ownCanvas

local function clear()
  for _, plant in ipairs(plants) do
    if plant.pins then
      for _, pin in pairs(plant.pins) do pin:Hide() end
    end
  end
end

local function refresh()
  if not (Q.Get("mapFelwood") and map:IsShown() and map:GetMapID() == 1448) then return clear() end
  local canvas, w, h, scale, level = getCanvas()
  if not canvas then return clear() end
  local size = math.max(2, math.min(20, Q.Get("felwoodSize")))
  local black, round, alpha = Q.Get("felwoodBlack"), Q.Get("felwoodRound"), Q.Get("felwoodAlpha") / 100
  for _, plant in ipairs(plants) do
    plant.pins = plant.pins or {}
    if Q.Get(plant.key) then
      local texture
      if plant.item then texture = C_Item.GetItemIconByID(plant.item)
      else texture = C_Spell.GetSpellTexture(plant.spell) end
      for i = 1, #plant, 2 do
        local pin = plant.pins[i] or makePin(canvas, plant, i)
        plant.pins[i] = pin
        pin:SetSize(size, size)
        pin:SetScale(scale)
        pin:SetAlpha(alpha)
        setRound(pin, round)
        pin:SetFrameLevel(level + 6)
        pin:ClearAllPoints()
        pin:SetPoint("CENTER", canvas, "TOPLEFT", plant[i] * w / (1000 * scale), -plant[i + 1] * h / (1000 * scale))
        pin.back:SetShown(black)
        pin.icon:SetTexture(texture or 134400)
        -- ADD hides an icon's dark parts, and with them the rim of the circle
        pin.icon:SetBlendMode((black or round) and "BLEND" or "ADD")
        pin:Show()
        if enhancer.QuestPinPriority then enhancer.QuestPinPriority(pin, nil, 6) end
      end
    else
      for _, pin in pairs(plant.pins) do pin:Hide() end
    end
  end
end

map:HookScript("OnShow", refresh)
map:HookScript("OnHide", clear)
if map.OnMapChanged then hooksecurefunc(map, "OnMapChanged", refresh) end
if map.OnCanvasScaleChanged then hooksecurefunc(map, "OnCanvasScaleChanged", refresh) end
for _, plant in ipairs(plants) do Q.On(plant.key, refresh) end
Q.On("mapFelwood", refresh)
Q.On("felwoodSize", refresh)
Q.On("felwoodBlack", refresh)
Q.On("felwoodRound", refresh)
Q.On("felwoodAlpha", refresh)

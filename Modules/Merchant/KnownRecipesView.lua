local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q = FLT and FLT.QoL
if not (Q and Q.Get and Q.On) then return end

local view = { merchant = {}, bags = {} }
enhancer.KnownRecipesView = view

local function styleCross(cross)
  local font = cross:GetFont()
  cross:SetFont(font, Q.Get("recipeXSize"), Q.Get("recipeXOutline") and "THICKOUTLINE" or "")
end

local function refreshStyle()
  for _, mark in pairs(view.merchant) do styleCross(mark.cross) end
  for _, mark in pairs(view.bags) do styleCross(mark.cross) end
end
Q.On("recipeXSize", refreshStyle)
Q.On("recipeXOutline", refreshStyle)

function view.Show(markers, button, required)
  local mark = markers[button]
  if not mark then
    local level = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    level:SetTextColor(1, 1, 1)
    local cross = button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    styleCross(cross)
    cross:SetTextColor(1, 0.12, 0.12)
    mark = { level = level, cross = cross }
    markers[button] = mark
  end
  local swap = not not Q.Get("recipeSwapSides")
  if mark.swap ~= swap then
    mark.swap = swap
    mark.level:ClearAllPoints()
    mark.cross:ClearAllPoints()
    mark.level:SetPoint(swap and "TOPRIGHT" or "TOPLEFT", swap and -1 or 1, -1)
    mark.cross:SetPoint(swap and "TOPLEFT" or "TOPRIGHT", swap and 1 or -1, -1)
  end
  mark.level:SetText(required)
  mark.cross:SetText("X")
end

function view.Clear(markers)
  for _, mark in pairs(markers) do
    mark.level:SetText("")
    mark.cross:SetText("")
  end
end

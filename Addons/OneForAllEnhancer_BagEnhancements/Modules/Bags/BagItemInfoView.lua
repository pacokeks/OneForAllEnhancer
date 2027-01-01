local _, enhancer = ...
local info = enhancer.BagItemInfo
if not info then return end

local palette = { [0]="9d9d9d", "f0f0f0", "1ec600", "0070dd", "a335ee", "e16000", "e5cc7f", "4fc4e1", "4fc4e1" }
for quality, hex in pairs(palette) do
  palette[quality] = { tonumber(hex:sub(1,2),16)/255, tonumber(hex:sub(3,4),16)/255, tonumber(hex:sub(5),16)/255 }
end

function info.paintMark(view, link)
  local mark = info.mark(link)
  if mark and not view.mark then
    view.mark = view.frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    view.mark:SetPoint("TOPRIGHT", -2, -2)
  end
  if view.mark then view.mark:SetText(mark == "keep" and "|cff70ff80+|r" or mark == "review" and "|cffffcc00?|r" or "") end
end

function info.label(view, key, text, quality)
  local font = view[key]
  if not text then
    if font then font:SetText("") end
    return
  end
  local binding = key == "bind"
  if not font then
    font = view.frame:CreateFontString()
    view[key] = font
    font:SetDrawLayer("ARTWORK", 1)
    font:SetFontObject(NumberFont_Outline_Med or NumberFontNormal)
    font:SetShadowOffset(1, -1)
    font:SetShadowColor(0, 0, 0, .5)
    font:SetPoint(binding and "BOTTOMLEFT" or "TOPLEFT", 2, binding and 2 or -2)
    if binding then font:SetFont(font:GetFont(), 12, "OUTLINE") end
  end
  font:SetText(text)
  local rgb = quality and palette[binding and quality == 0 and 1 or quality]
  if rgb then
    local scale = binding and (quality == 2 or quality > 4) and .7 or 1
    font:SetTextColor(rgb[1]*scale, rgb[2]*scale, rgb[3]*scale)
  else
    font:SetTextColor(.94, .94, .94)
  end
end

function info.shade(view, parent, anchor, layer, intensity)
  if intensity then
    if not view.shade then
      local shade = parent:CreateTexture()
      shade:SetDrawLayer(layer)
      shade:SetAllPoints(anchor or parent)
      shade:SetColorTexture(.04, .013333333, .004705882, .6)
      view.shade = shade
    end
    view.shade:SetAlpha(.35 + .0065 * intensity)
    view.shade:Show()
  elseif view.shade then
    view.shade:Hide()
  end
end

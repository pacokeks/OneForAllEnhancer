local _, enhancer = ...
local FLT, bar = enhancer.OneForAll, enhancer.ChatBar
if not (bar and FLT and FLT.L and FLT.QoL and UIParent and enhancer.DragWindow and ChatTypeInfo) then return end
local L, Q = FLT.L, FLT.QoL
local frame, buttons = nil, {}

local function hint(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:SetText(self.entry.title)
  if self.entry.kind == "WHISPER" then
    GameTooltip:AddLine(L["Right-click to reply. Shift-click to whisper the last recipient."], 1, 1, 1, true)
  end
  GameTooltip:Show()
end

-- Each row contains the tinted base, raised face, pressed face and glow.
local ART = "Interface\\AddOns\\OneForAllEnhancer\\Assets\\Chat"
local function tile(tex, col, row)
  tex:SetTexCoord(col / 4, (col + 1) / 4, row / 2, (row + 1) / 2)
end

local function release(b)
  if b.surfaceRow then tile(b.face, 1, b.surfaceRow) end
end

local function appearance(b, design, c, brightness)
  b.round = design == "bubble"
  local row = b.round and 0 or design ~= "line" and 1 or nil
  if b.design ~= design then
    b.design, b.surfaceRow = design, row
    b.glow:SetBlendMode(row and "ADD" or "BLEND")
    b.hover:SetBlendMode(row and "ADD" or "BLEND")
    b.face:ClearAllPoints()
    b.face:SetShown(design ~= "line")
    if row then
      b.face:SetAllPoints()
      b.fill:SetTexture(ART .. "Buttons")
      b.face:SetTexture(ART .. "Buttons")
      tile(b.fill, 0, row)
      release(b)
      b.glow:SetTexture(ART .. "Buttons")
      b.hover:SetTexture(ART .. "Buttons")
      tile(b.glow, 3, row)
      tile(b.hover, 3, row)
    else
      b.fill:SetColorTexture(1, 1, 1)
      b.hover:SetColorTexture(1, 1, 1, 0.22)
      b.glow:SetColorTexture(1, 1, 1, 0.65)
    end
  end
  local r, g, blue = c.r * brightness, c.g * brightness, c.b * brightness
  b.fill:SetVertexColor(r, g, blue)
  b.face:SetVertexColor(brightness, brightness, brightness)
  if not row then r, g, blue = brightness, brightness, brightness end
  b.hover:SetVertexColor(r, g, blue, row and 0.75 or 1)
  b.glow:SetVertexColor(r, g, blue, row and 0.85 or 1)
  if row then
    b.label:SetTextColor(1, 0.82, 0)
  else
    b.label:SetTextColor(c.r, c.g, c.b)
  end
end

local function makeButton()
  local b = CreateFrame("Button", nil, frame)
  b.fill = b:CreateTexture(nil, "BACKGROUND")
  b.fill:SetAllPoints()
  b.face = b:CreateTexture(nil, "ARTWORK")
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.label:SetShadowColor(0, 0, 0, 1)
  b.label:SetShadowOffset(1, -1)
  b.glow = b:CreateTexture(nil, "OVERLAY")
  b.glow:SetAllPoints()
  b.glow:Hide()
  b.hover = b:CreateTexture(nil, "HIGHLIGHT")
  b.hover:SetAllPoints()
  b:SetScript("OnMouseDown", function(self)
    if self.surfaceRow then tile(self.face, 2, self.surfaceRow) end
  end)
  b:SetScript("OnMouseUp", release)
  b:SetScript("OnHide", release)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetScript("OnEnter", hint)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function(self, mouse) bar.Click(self.entry, mouse) end)
  b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
  b:SetScript("OnDragStop", function() if not Q.Get("chatBarLocked") then frame:GetScript("OnDragStop")(frame) end end)
  buttons[#buttons + 1] = b
  return b
end

function bar.Flash(kind, id)
  for _, b in ipairs(buttons) do
    local entry = b.entry
    if entry and entry.kind == kind and (not entry.id or id == entry.id) then
      b.glow:Show()
      C_Timer.After(0.25, function() b.glow:Hide() end)
      return
    end
  end
end

function bar.Refresh()
  if not Q.Get("chatBar") then
    if frame then frame:Hide() end
    return
  end
  if not frame then
    frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    frame:SetClampedToScreen(true)
    enhancer.DragWindow(frame, "chatBarPosition")
    frame:SetScript("OnDragStart", function(self) if not Q.Get("chatBarLocked") then self:StartMoving() end end)
    frame.back = frame:CreateTexture(nil, "BACKGROUND")
    frame.back:SetAllPoints()
    frame.back:SetColorTexture(0.025, 0.035, 0.055, 0.85)
  end
  local list = bar.Entries()
  local vertical, size = Q.Get("chatBarVertical"), Q.Get("chatBarSize")
  local design, gap = Q.Get("chatBarDesign"), Q.Get("chatBarSpacing")
  local line = design == "line"
  local outside = Q.Get("chatBarLabels") and not Q.Get("chatBarInside")
  local inside = Q.Get("chatBarLabels") and not outside and not line
  local leading = outside and not line
  local w, h = size, size
  if design == "rectangle" then w = math.floor(size * 1.4) end
  if line then
    if vertical then w = Q.Get("chatBarThickness") else h = Q.Get("chatBarThickness") end
  end
  local step = (vertical and h or w) + gap
  local padding = line and 4 or 10
  local length = math.max(1, #list * step - gap) + 2 * padding
  local width = (vertical and w or h) + (line and (outside and 25 or 8) or 0)
  if not line then width = math.max(16, width) end
  frame:SetSize(vertical and width or length, vertical and length or width)
  frame:SetMovable(not Q.Get("chatBarLocked"))
  local border = Q.Get("chatBarBorder")
  local edge = border and not line and (design == "bubble" and "Brass" or "Silver")
  if frame.edge ~= edge then
    frame.edge = edge
    frame:SetBackdrop(edge and {
      edgeFile = ART .. edge, edgeSize = 8, bgFile = "Interface\\Buttons\\WHITE8X8",
      insets = { left = 8, right = 8, top = 8, bottom = 8 },
    } or nil)
    if edge then frame:SetBackdropColor(0, 0, 0, 0.76) end
  end
  local brightness = enhancer.ChatBarBrightness() / 100
  if edge then frame:SetBackdropBorderColor(brightness, brightness, brightness) end
  frame.back:SetShown(line and border)
  frame:EnableMouse(Q.Get("chatBarBorder") and not Q.Get("chatBarLocked"))
  frame:ClearAllPoints()
  local pos, x, y = Q.Get("chatBarPosition"), Q.Get("chatBarX"), Q.Get("chatBarY")
  if pos[1] then frame:SetPoint("CENTER", UIParent, "CENTER", pos[1] + x, pos[2] + y)
  else frame:SetPoint("BOTTOMLEFT", ChatFrame1, "TOPLEFT", x, (line and 32 or 30) + y) end
  for i, entry in ipairs(list) do
    local b = buttons[i] or makeButton()
    b.entry = entry
    local index = Q.Get("chatBarReverse") and #list - i or i - 1
    local offset = padding + index * step
    b:SetSize(w, h)
    b:ClearAllPoints()
    local inset = line and 4 or (width - size) / 2
    b:SetPoint("TOPLEFT", vertical and inset or offset, vertical and -offset or -inset)
    local c = ChatTypeInfo[entry.id and "CHANNEL" .. entry.id or entry.kind] or ChatTypeInfo.SAY
    appearance(b, design, c, brightness)
    b.label:ClearAllPoints()
    if not outside then b.label:SetPoint("CENTER")
    elseif leading and vertical then b.label:SetPoint("RIGHT", b, "LEFT", 0, 0)
    elseif leading then b.label:SetPoint("BOTTOM", b, "TOP", 0, 0)
    elseif vertical then b.label:SetPoint("LEFT", b, "RIGHT", 3, 0)
    else b.label:SetPoint("TOP", b, "BOTTOM", 0, -2) end
    b.label:SetText((inside or outside) and entry.label or "")
    b.glow:Hide()
    b:Show()
  end
  for i = #list + 1, #buttons do
    buttons[i].entry = nil
    buttons[i]:Hide()
  end
  frame:SetShown(#list > 0)
end

bar.Start()

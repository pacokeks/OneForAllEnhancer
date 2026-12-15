-- Without OneForAll: plain widgets on Blizzard templates, with the calls and methods Enhancer uses of OneForAll's
-- (UI.GoldButton, UI.FramedPanel, UI.OpenDropDown, ...). With OneForAll this file does nothing.
local _, enhancer = ...
local FLT = enhancer.OneForAllShim
if not FLT then return end
local UI = FLT.UI

UI.ASSET_ROOT = "Interface\\AddOns\\OneForAllEnhancer\\Assets\\"
UI.NAV = { x = -6, w = 164, entryX = 4, entryW = 156, entryH = 27, step = 32 }
UI.panels = {}
local GOLD = { 1, 0.82, 0.2 }

-- a dark fill; :SetColor changes it (WindowOpacity), like OneForAll's background
local function fill(frame, r, g, b, a, layer)
  local texture = frame:CreateTexture(nil, layer or "BACKGROUND")
  texture:SetAllPoints()
  texture:SetColorTexture(r, g, b, a)
  function texture:SetColor(...) self:SetColorTexture(...) end
  return texture
end

local function edges(frame, r, g, b, a)
  for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
    { "TOPLEFT", "BOTTOMLEFT", 1, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 1, nil } }) do
    local line = frame:CreateTexture(nil, "BORDER")
    line:SetColorTexture(r, g, b, a)
    line:SetPoint(side[1]); line:SetPoint(side[2])
    if side[3] then line:SetWidth(side[3]) else line:SetHeight(side[4]) end
  end
end

function UI.FramedPanel(frame)
  local background = fill(frame, 0.045, 0.045, 0.055, 0.96)
  edges(frame, 0.5, 0.42, 0.3, 0.85)
  return background
end

function UI.GoldButton(parent, text, w, h, icon, fontSize)
  local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  button:SetSize(w or 120, h or 22)
  button:SetText(text or "")
  local label = button:GetFontString()
  if label and fontSize then
    local font, _, flags = label:GetFont()
    if font then label:SetFont(font, fontSize, flags) end
  end
  button._label = label
  if icon then
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize((h or 22) - 8, (h or 22) - 8)
    button.icon:SetPoint("CENTER")
    button.icon:SetTexture(icon)
  end
  function button:SetLabel(value) self:SetText(value or "") end
  function button:SetActive(on) if on then self:LockHighlight() else self:UnlockHighlight() end end
  return button
end
UI.TabButton = UI.GoldButton

function UI.CloseButton(parent, onClick)
  local button = CreateFrame("Button", nil, parent, "UIPanelCloseButton")
  button:SetSize(24, 24)
  button:SetScript("OnClick", onClick or function() parent:Hide() end)
  return button
end

function UI.CardRow(row)
  local card = fill(row, 0.06, 0.062, 0.074, 0.97)
  local highlight = row:CreateTexture(nil, "HIGHLIGHT")
  highlight:SetAllPoints()
  highlight:SetColorTexture(0.9, 0.66, 0.22, 0.07)
  function card:SetSelected(on)
    if on then self:SetColorTexture(0.22, 0.155, 0.055, 0.98) else self:SetColorTexture(0.06, 0.062, 0.074, 0.97) end
  end
  return card
end

function UI.SectionTitle(parent, text, x, y, right)
  local title = FLT.NewFS(parent, nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", x, y)
  title:SetText(text)
  do local font, _, flags = title:GetFont(); if font then title:SetFont(font, 14, flags) end end
  title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
  local line = parent:CreateTexture(nil, "ARTWORK")
  line:SetColorTexture(0.5, 0.38, 0.19, 0.55)
  line:SetHeight(1)
  line:SetPoint("LEFT", title, "RIGHT", 12, 0)
  line:SetPoint("RIGHT", parent, "RIGHT", right or -20, 0)
  title.divider = line
  return title
end

local TRACK, KNOB = UI.ASSET_ROOT .. "ToggleTrack", UI.ASSET_ROOT .. "ToggleKnob"
local ON, OFF = { 0.85, 0.64, 0.24 }, { 0.16, 0.16, 0.18 }

-- Checkboxes become a switch: a rounded track, gold while on, with a knob that sits left (off) or right (on). The
-- button keeps its CheckButton calls (Click, GetChecked, SetChecked, SetEnabled); only its look changes.
local function toggle(check)
  if check.switchTrack then return check end
  for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetCheckedTexture",
    "GetDisabledCheckedTexture" }) do
    local texture = check[get] and check[get](check)
    if texture then texture:SetAlpha(0) end
  end
  local track = check:CreateTexture(nil, "ARTWORK")
  track:SetSize(34, 18)
  track:SetPoint("LEFT", 0, 0)
  track:SetTexture(TRACK)
  local knob = check:CreateTexture(nil, "OVERLAY")
  knob:SetSize(14, 14)
  knob:SetTexture(KNOB)
  check.switchTrack = track
  local function show()
    local on = check:GetChecked() and true or false
    local color = on and ON or OFF
    track:SetVertexColor(color[1], color[2], color[3])
    knob:ClearAllPoints()
    knob:SetPoint("CENTER", track, on and "RIGHT" or "LEFT", on and -9 or 9, 0)
    local enabled = not check.IsEnabled or check:IsEnabled()
    knob:SetVertexColor(enabled and 1 or 0.5, enabled and 0.95 or 0.5, enabled and 0.88 or 0.5)
    track:SetAlpha(enabled and 1 or 0.5)
  end
  hooksecurefunc(check, "SetChecked", show)
  if check.SetEnabled then hooksecurefunc(check, "SetEnabled", show) end
  check:HookScript("OnClick", show)
  show()
  return check
end
-- Scroll bars of UIPanelScrollFrameTemplate: no arrow buttons or template art, a thin dark track and a gold thumb.
local function slim(bar)
  if type(bar) ~= "table" or bar.slimTrack or not bar.GetRegions then return end
  local thumb = bar.GetThumbTexture and bar:GetThumbTexture()
  for _, region in ipairs({ bar:GetRegions() }) do
    if region ~= thumb and region.GetObjectType and region:GetObjectType() == "Texture" then region:SetAlpha(0) end
  end
  for _, key in ipairs({ "ScrollUpButton", "ScrollDownButton" }) do
    local arrow = bar[key]
    if type(arrow) == "table" and arrow.SetAlpha then arrow:SetAlpha(0); arrow:EnableMouse(false) end
  end
  local track = bar:CreateTexture(nil, "BACKGROUND")
  track:SetColorTexture(0.07, 0.08, 0.1, 1)
  track:SetPoint("TOP")
  track:SetPoint("BOTTOM")
  track:SetWidth(4)
  bar.slimTrack = track
  if thumb and thumb.SetColorTexture then thumb:SetColorTexture(0.55, 0.42, 0.2, 1); thumb:SetWidth(4) end
end

function FLT.SkinBlizz(frame)
  local kind = frame and frame.GetObjectType and frame:GetObjectType()
  if kind == "CheckButton" then return toggle(frame) end
  if kind == "ScrollFrame" then slim(frame.ScrollBar) end
  return frame
end

-- A thin dark track that fills gold up to a round knob; the mouse wheel steps it. onChange(value) on every change.
function UI.Slider(parent, w, lo, hi, step, onChange)
  local slider = CreateFrame("Slider", nil, parent)
  slider:SetOrientation("HORIZONTAL")
  slider:SetSize(w, 18)
  slider:SetMinMaxValues(lo, hi)
  slider:SetValueStep(step)
  if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
  slider:EnableMouse(true)
  slider:EnableMouseWheel(true)
  local track = CreateFrame("Frame", nil, slider)
  track:SetHeight(6)
  track:SetPoint("LEFT")
  track:SetPoint("RIGHT")
  fill(track, 0.04, 0.04, 0.05, 0.95)
  edges(track, 0.55, 0.42, 0.2, 0.95)
  local bar = track:CreateTexture(nil, "ARTWORK")
  bar:SetColorTexture(ON[1], ON[2], ON[3], 0.8)
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("BOTTOMLEFT", 1, 1)
  bar:SetWidth(1)
  local thumb = slider:CreateTexture(nil, "OVERLAY")
  thumb:SetSize(14, 14)
  thumb:SetTexture(KNOB)
  thumb:SetVertexColor(1, 0.95, 0.88)
  slider:SetThumbTexture(thumb)
  local function showFill(value)
    local share = hi > lo and (value - lo) / (hi - lo) or 0
    bar:SetWidth(math.max(1, 7 + share * ((slider:GetWidth() or w) - 14) - 1)) -- up to the knob's middle
  end
  slider:SetScript("OnValueChanged", function(_, value)
    value = math.max(lo, math.min(hi, math.floor(value / step + 0.5) * step))
    showFill(value)
    if onChange then onChange(value) end
  end)
  slider:SetScript("OnMouseWheel", function(self, delta)
    self:SetValue(math.max(lo, math.min(hi, (self:GetValue() or lo) + delta * step)))
  end)
  return slider
end

-- scroll frames: Blizzard's template places its own bar; the wheel moves by step
-- the bar is shown only while there is something to scroll
function UI.AutoHideScrollBar(scroll)
  local bar = scroll and scroll.ScrollBar
  if type(bar) ~= "table" or not bar.SetShown then return end
  local function update() bar:SetShown((scroll:GetVerticalScrollRange() or 0) > 0.5) end
  scroll:HookScript("OnScrollRangeChanged", update)
  scroll:HookScript("OnShow", update)
  update()
end
-- the bar just right of the scroll frame, a little shorter than it
function UI.PlaceScrollBar(scroll)
  local bar = scroll and scroll.ScrollBar
  if type(bar) ~= "table" or not bar.ClearAllPoints then return end
  bar:ClearAllPoints()
  bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 1, -16)
  bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 1, 16)
  UI.AutoHideScrollBar(scroll)
end
function UI.WheelStep(scroll, step)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta)
    local range = self:GetVerticalScrollRange() or 0
    self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * step)))
  end)
end

function UI.SideNav(panel, top)
  local nav = CreateFrame("Frame", nil, panel)
  nav:SetPoint("TOPLEFT", UI.NAV.x, top)
  nav:SetSize(UI.NAV.w, 560)
  return nav, -12
end

function UI.NavEntry(nav, y, label, icon, h)
  h = h or UI.NAV.entryH
  local entry = CreateFrame("Button", nil, nav)
  entry:SetSize(UI.NAV.entryW, h)
  entry:SetPoint("TOPLEFT", UI.NAV.entryX, y)
  local highlight = entry:CreateTexture(nil, "HIGHLIGHT")
  highlight:SetAllPoints()
  highlight:SetColorTexture(0.9, 0.66, 0.22, 0.1)
  local selected = fill(entry, 0.9, 0.66, 0.22, 0.2, "BACKGROUND")
  selected:Hide()
  local left = 6
  if icon then
    local texture = entry:CreateTexture(nil, "ARTWORK")
    texture:SetSize(h - 6, h - 6)
    texture:SetPoint("LEFT", 4, 0)
    texture:SetTexture(icon)
    texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    left = h + 2
  end
  local text = FLT.NewFS(entry, nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("LEFT", left, 0)
  text:SetPoint("RIGHT", -4, 0)
  text:SetJustifyH("LEFT")
  text:SetText(label)
  entry._label = text
  function entry:SetActive(on) selected:SetShown(on and true or false) end
  return entry, y - h - (UI.NAV.step - UI.NAV.entryH)
end

-- icon, title and a line of text on top of a page, with a search box at the right; h.box is the box
function UI.PageHeader(parent, opts)
  local header = {}
  local icon = parent:CreateTexture(nil, "ARTWORK")
  icon:SetSize(30, 30)
  icon:SetPoint("TOPLEFT", 16, -12)
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local title = FLT.NewFS(parent, nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 56, -12)
  local line = FLT.NewFS(parent, nil, "OVERLAY", "GameFontHighlightSmall")
  line:SetPoint("TOPLEFT", 56, -32)
  local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
  box:SetSize(200, 20)
  box:SetPoint("TOPRIGHT", -46, -18)
  box:SetAutoFocus(false)
  local hint = FLT.NewFS(box, nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("LEFT", 4, 0)
  hint:SetText(opts and opts.placeholder or "")
  box:SetScript("OnTextChanged", function(self)
    local text = (self:GetText() or ""):lower()
    hint:SetShown(text == "")
    if opts and opts.onSearch then opts.onSearch(text) end
  end)
  box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  header.icon, header.title, header.sub, header.box = icon, title, line, box
  function header:Set(texture, text, sub)
    icon:SetTexture(texture)
    title:SetText(text or "")
    line:SetText(sub or "")
  end
  return header
end

-- A list of choices under owner: options = { { key, label, header?, checked? } }; onPick(key) after a click.
local menu, catcher
function UI.OpenDropDown(owner, options, current, onPick, width)
  if not menu then
    catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:Hide()
    menu = CreateFrame("Frame", nil, UIParent)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetFrameLevel(catcher:GetFrameLevel() + 10)
    menu:EnableMouse(true)
    menu:Hide()
    UI.FramedPanel(menu)
    menu.rows = {}
    catcher:SetScript("OnClick", function() menu:Hide() end)
    menu:SetScript("OnHide", function() catcher:Hide() end)
  end
  if menu:IsShown() and menu.owner == owner then menu:Hide(); return end
  width = width or owner:GetWidth() or 170
  for _, row in ipairs(menu.rows) do row:Hide() end
  for i, option in ipairs(options) do
    local row = menu.rows[i]
    if not row then
      row = CreateFrame("Button", nil, menu)
      row:SetHeight(22)
      local highlight = row:CreateTexture(nil, "HIGHLIGHT")
      highlight:SetAllPoints()
      highlight:SetColorTexture(0.9, 0.66, 0.22, 0.18)
      row.check = row:CreateTexture(nil, "OVERLAY")
      row.check:SetSize(14, 14)
      row.check:SetPoint("LEFT", 5, 0)
      row.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
      row.text = FLT.NewFS(row, nil, "OVERLAY", "GameFontHighlight")
      row.text:SetPoint("LEFT", 22, 0)
      menu.rows[i] = row
    end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 22)
    row.text:SetText(option.label)
    width = math.max(width, math.ceil((row.text:GetStringWidth() or 0) + 40))
    local chosen = not option.header and option.key == current
    if option.checked ~= nil then chosen = option.checked end
    row.check:SetShown(chosen and true or false)
    row:SetEnabled(not option.header)
    if option.header then row.text:SetTextColor(0.9, 0.66, 0.22) else row.text:SetTextColor(0.92, 0.9, 0.84) end
    row:SetScript("OnClick", function() menu:Hide(); onPick(option.key) end)
    row:Show()
  end
  for i = 1, #options do menu.rows[i]:SetWidth(width - 8) end
  menu:SetSize(width, #options * 22 + 8)
  menu:ClearAllPoints()
  menu:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -2)
  menu.owner = owner
  catcher:Show()
  menu:Show()
end
function UI.CloseDropDown() if menu then menu:Hide() end end

-- Yes / No question. A "/reload" macro reloads on Yes (the click is the player's own).
function UI.Confirm(text, onYes, yesLabel, secureMacro)
  StaticPopupDialogs.ONEFORALL_ENHANCER_CONFIRM = {
    text = "%s", button1 = yesLabel or YES or "Yes", button2 = CANCEL or "Cancel",
    OnAccept = function()
      if onYes then onYes() end
      if secureMacro == "/reload" then ReloadUI() end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
  }
  StaticPopup_Show("ONEFORALL_ENHANCER_CONFIRM", text)
end

-- Blizzard's colour picker; onPick(r, g, b) on every change, the old colour again on Cancel
function UI.PickColor(old, onPick)
  old = old or { 1, 1, 1 }
  local function picked() onPick(ColorPickerFrame:GetColorRGB()) end
  local function cancel() onPick(old[1], old[2], old[3]) end
  if ColorPickerFrame.SetupColorPickerAndShow then
    ColorPickerFrame:SetupColorPickerAndShow({ r = old[1], g = old[2], b = old[3], swatchFunc = picked, cancelFunc = cancel })
  else
    ColorPickerFrame.func, ColorPickerFrame.cancelFunc, ColorPickerFrame.hasOpacity = picked, cancel, false
    ColorPickerFrame:SetColorRGB(old[1], old[2], old[3])
    ColorPickerFrame:Hide()
    ColorPickerFrame:Show()
  end
end

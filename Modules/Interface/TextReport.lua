local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.UI and CreateFrame and UIParent) then return end
local UI = FLT.UI

-- A scrollable, selectable report. Edits to the displayed copy never affect the data.
function enhancer.TextReport(title, fields, submit, actionLabel)
  local f = CreateFrame("Frame", nil, UIParent)
  f:Hide()
  f:SetSize(540, 334)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  enhancer.DragWindow(f)
  UI.FramedPanel(f)
  UI.CloseButton(f, function() f:Hide() end):SetPoint("TOPRIGHT", -4, -4)
  local caption = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  caption:SetPoint("TOPLEFT", 14, -12)
  caption:SetText(title)
  local scroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate"))
  scroll:SetPoint("TOPLEFT", 16, fields and -99 or -44)
  scroll:SetPoint("BOTTOMRIGHT", -38, 48)
  local box = CreateFrame("EditBox", nil, scroll)
  box:SetMultiLine(true)
  box:SetWidth(480)
  box:SetFontObject(ChatFontNormal)
  box:SetAutoFocus(false)
  local displayed
  box:SetScript("OnTextChanged", function(self, user)
    if user then self:SetText(displayed or "") end
  end)
  box:SetScript("OnEscapePressed", function() f:Hide() end)
  scroll:SetScrollChild(box)
  function f:Display(text)
    displayed = text
    box:SetText(text)
    box:SetCursorPosition(0)
    scroll:SetVerticalScroll(0)
    self:Show()
  end
  if fields then
    local inputs = {}
    local function search()
      f:Display(submit(inputs[1]:GetText(), inputs[2]:GetText(), inputs[3]:GetText()))
    end
    for i, label in ipairs(fields) do
      local x = 18+(i-1)*172
      local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      text:SetPoint("TOPLEFT", x, -40)
      text:SetText(label)
      local input = FLT.SkinBlizz(CreateFrame("EditBox", nil, f, "InputBoxTemplate"))
      inputs[i] = input
      input:SetSize(148, 22)
      input:SetPoint("TOPLEFT", x+4, -60)
      input:SetAutoFocus(false)
      input:SetScript("OnEnterPressed", search)
      input:SetScript("OnEscapePressed", function() f:Hide() end)
    end
    local button = UI.GoldButton(f, FLT.L["Search"], 110, 24)
    button:SetPoint("BOTTOMLEFT", 14, 12)
    button:SetScript("OnClick", search)
    f:SetScript("OnShow", function() inputs[1]:SetFocus() end)
  end
  local action = UI.GoldButton(f, submit and not fields and (actionLabel or FLT.L["Buy"]) or FLT.L["Select all"], 148, 24)
  action:SetPoint("BOTTOMRIGHT", -14, 12)
  action:SetScript("OnClick", function()
    if submit and not fields then f:Hide(); submit()
    else box:SetFocus(); box:HighlightText() end
  end)
  return f
end

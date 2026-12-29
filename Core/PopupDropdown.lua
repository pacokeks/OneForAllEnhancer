-- enhancer.PopupDropdown: a gold button that opens a framed list of choices below it.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local UI = FLT and FLT.UI
if not (UI and UI.GoldButton and UI.FramedPanel and FLT.SetTex) then return end

-- options: a list, or a function that returns the current list each time the menu opens.
function enhancer.PopupDropdown(frame, width, options, get, choose, content, help)
  local button = UI.GoldButton(frame, "", width, 22, nil, 11)
  if help then enhancer.Settings.Hint(button, nil, help) end
  local arrow = button:CreateTexture(nil, "OVERLAY")
  arrow:SetSize(14, 14)
  arrow:SetPoint("RIGHT", -8, 0)
  FLT.SetTex(arrow, UI.ASSET_ROOT .. "chevron")
  arrow:SetTexCoord(0, .5, 0, 1)

  local dismiss = CreateFrame("Button", nil, frame)
  dismiss:SetAllPoints(UIParent)
  dismiss:RegisterForClicks("AnyUp")
  dismiss:Hide()
  local menu = CreateFrame("Frame", nil, frame)
  -- under the Native UI skin's dropdown box, which reaches past the button, like its other menus
  if button._nativeDropdown then menu:SetPoint("TOPLEFT", button, "BOTTOMLEFT", -5, -8)
  else menu:SetPoint("TOPLEFT", button, "BOTTOMLEFT", 0, -2) end
  local menuWidth = math.max(132, width)
  local list = type(options) == "function" and {} or options
  menu:SetSize(menuWidth, 10 + #list * 24)
  menu:EnableMouse(true)
  UI.FramedPanel(menu)
  menu:Hide()
  local function close() menu:Hide(); dismiss:Hide() end
  menu:SetScript("OnHide", function() dismiss:Hide() end)
  dismiss:SetScript("OnClick", close)
  frame:HookScript("OnHide", close)

  -- get() may return a set ({ [key] = true }): then several entries are checked and a click toggles one, menu open
  local checks, entries = {}, {}
  local function paint()
    local current = get()
    for index, option in ipairs(list) do
      if type(current) == "table" then checks[index]:SetShown(current[option.key] and true or false)
      else checks[index]:SetShown(option.key == current) end
    end
  end
  local function add(index, option)
    local entry = UI.GoldButton(menu, option.label, menuWidth - 12, 22, nil, 11)
    if help then enhancer.Settings.Hint(entry, list == options and option.label or nil, help) end
    entry:SetPoint("TOPLEFT", 6, -6 - (index - 1) * 24)
    entry:SetScript("OnClick", function()
      local multi = type(get()) == "table"
      if not multi then close() end
      choose(list[index].key)
      if multi then paint() end
    end)
    local check = entry:CreateTexture(nil, "OVERLAY")
    check:SetSize(14, 14)
    check:SetPoint("LEFT", 6, 0)
    check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    checks[index], entries[index] = check, entry
  end
  for index, option in ipairs(list) do add(index, option) end
  local function rebuild()
    list = options()
    for index, option in ipairs(list) do
      if entries[index] then entries[index]:SetLabel(option.label) else add(index, option) end
      entries[index]:Show()
    end
    for index = #list + 1, #entries do entries[index]:Hide() end
    menu:SetHeight(10 + #list * 24)
  end
  button:SetScript("OnClick", function()
    if menu:IsShown() then close(); return end
    local level = math.max(frame:GetFrameLevel(), content():GetFrameLevel(), button:GetFrameLevel())
    dismiss:SetFrameLevel(level + 10)
    menu:SetFrameLevel(level + 20)
    if list ~= options then rebuild() end
    paint()
    dismiss:Show()
    menu:Show()
  end)
  return button, close
end

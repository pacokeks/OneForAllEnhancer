-- The setup window (pages and logic: Setup.lua): an intro, one page of switches per topic and a closing page.
-- Built on the first show with OneForAll's own widgets, so it looks like OneForAll's welcome setup.
local _, enhancer = ...
local FLT, Setup = enhancer.OneForAll, enhancer.SetupCore
enhancer.SetupCore = nil
if not (FLT and Setup and FLT.UI and FLT.UI.GoldButton and FLT.NewFS and FLT.SkinBlizz) then return end
local UI, L = FLT.UI, FLT.L

local W, H = 620, 480
local GOLD = "|cffd9a63a"
local frame, views, current, refresh

local function text(parent, template, value)
  local fs = FLT.NewFS(parent, nil, "OVERLAY", template)
  fs:SetText(value)
  return fs
end

-- One switch: label, the settings page's description below it and a green tag on recommended rows. Returns its
-- refresh function and its height.
local function switchRow(parent, row, y)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetPoint("TOPLEFT", 20, y)
  holder:SetPoint("TOPRIGHT", -20, y)
  holder:EnableMouseMotion(true)
  local check = FLT.SkinBlizz(CreateFrame("CheckButton", nil, holder, "UICheckButtonTemplate"))
  check:SetSize(24, 24)
  check:SetPoint("TOPLEFT")
  check:SetScript("OnClick", function(self) Setup.Set(row, self:GetChecked() and true or false) end)
  local label = text(holder, "GameFontHighlight", L[row[2]])
  label:SetPoint("TOPLEFT", check, "TOPRIGHT", 4, -1)
  local about = text(holder, "GameFontDisableSmall", L[row[3]])
  about:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -2)
  about:SetWidth(W - 100)
  about:SetJustifyH("LEFT")
  if row.rec then
    local tag = text(holder, "GameFontNormalSmall", L["Recommended"])
    tag:SetPoint("LEFT", label, "RIGHT", 8, 0)
    tag:SetTextColor(0.45, 0.85, 0.40)
  end
  local height = 30 + (about:GetStringHeight() or 11)
  holder:SetHeight(height - 2)
  holder.title, holder.subtitle = label, about
  holder.helpText = L[row.tip or enhancer.Settings.setupTips[row[1]] or row[3]]
  local builder = enhancer.Settings.Builder
  builder:shareHelp(holder, holder)
  builder:shareHelp(holder, check)
  return function() check:SetChecked(Setup.Get(row)) end, height
end

local function optionPage(parent, page, rows)
  local view = CreateFrame("Frame", nil, parent)
  view:SetAllPoints()
  view:Hide()
  UI.SectionTitle(view, L[page[1]], 16, -6)
  local y, updates = -40, {}
  for _, row in ipairs(rows) do
    local update, height = switchRow(view, row, y)
    updates[#updates + 1] = update
    y = y - height
  end
  view.update = function() for _, update in ipairs(updates) do update() end end
  return view
end

local function textPage(parent, heading, body)
  local view = CreateFrame("Frame", nil, parent)
  view:SetAllPoints()
  view:Hide()
  local icon = view:CreateTexture(nil, "ARTWORK")
  icon:SetSize(96, 96)
  icon:SetPoint("TOP", 0, -24)
  icon:SetTexture("Interface\\AddOns\\OneForAllEnhancer\\Assets\\Icon")
  local title = text(view, "GameFontNormalLarge", heading)
  title:SetPoint("TOP", icon, "BOTTOM", 0, -18)
  local about = text(view, "GameFontHighlight", body)
  about:SetPoint("TOP", title, "BOTTOM", 0, -12)
  about:SetWidth(W - 140)
  about:SetJustifyH("CENTER")
  about:SetSpacing(3)
  return view
end

local function create()
  local f = CreateFrame("Frame", "OneForAllEnhancerSetup", UIParent)
  f:Hide()
  f:SetSize(W, H)
  f:SetPoint("CENTER", 0, 40)
  f:SetFrameStrata("FULLSCREEN_DIALOG")
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if UISpecialFrames then table.insert(UISpecialFrames, "OneForAllEnhancerSetup") end -- Esc closes it
  if UI.FramedPanel then UI.FramedPanel(f) end
  local logo = f:CreateTexture(nil, "OVERLAY")
  logo:SetSize(28, 28)
  logo:SetPoint("TOPLEFT", 14, -10)
  logo:SetTexture("Interface\\AddOns\\OneForAllEnhancer\\Assets\\Icon")
  local title = text(f, "GameFontNormalLarge", L["OneForAll Enhancer - Setup"])
  title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
  local close = UI.CloseButton(f, function() f:Hide() end)
  close:SetPoint("TOPRIGHT", -12, -12)
  local counter = text(f, "GameFontDisableSmall", "")
  counter:SetPoint("BOTTOMRIGHT", -20, 44)

  local body = CreateFrame("Frame", nil, f)
  body:SetPoint("TOPLEFT", 10, -48)
  body:SetPoint("BOTTOMRIGHT", -10, 52)
  views = { textPage(body, L["Welcome to OneForAll Enhancer"],
    L["A short tour through the most notable Enhancer options, one topic per page."] .. "\n\n"
      .. L["Changes are saved immediately. %s turns on the marked options. You can skip setup and return with /ofae setup."]
        :format(GOLD .. L["Recommended settings"] .. "|r")) }
  for _, page in ipairs(Setup.pages) do
    local rows = Setup.Rows(page)
    if #rows > 0 then views[#views + 1] = optionPage(body, page, rows) end -- a page whose sub-addons are all off is left out
  end
  views[#views + 1] = textPage(body, L["All set!"],
    (enhancer.Standalone and L["Open Enhancer settings with /ofae. Some options need a UI reload (/reload)."]
      or L["Everything here and much more is in OneForAll > Quality of Life > Enhancer and the (Enh.) pages below it. Some options need a UI reload (/reload)."])
      .. "\n\n" .. L["Open this setup again with /ofae setup or on the Enhancer page."])

  local back = UI.GoldButton(f, L["Back"], 160, 26, nil, 13)
  back:SetPoint("BOTTOMLEFT", 16, 14)
  local skip = UI.GoldButton(f, L["Skip"], 160, 26, nil, 13)
  skip:SetPoint("BOTTOMLEFT", 16, 14)
  local recommended = UI.GoldButton(f, L["Recommended settings"], 190, 26, nil, 13)
  recommended:SetPoint("BOTTOM", 0, 14)
  local settings = UI.GoldButton(f, L["Open Enhancer settings"], 190, 26, nil, 13)
  settings:SetPoint("BOTTOM", 0, 14)
  local nextButton = UI.GoldButton(f, L["Next"], 160, 26, nil, 13)
  nextButton:SetPoint("BOTTOMRIGHT", -16, 14)
  recommended:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(L["Recommended settings"], 1, 0.82, 0)
    GameTooltip:AddLine(L["Switches on everything marked \"Recommended\". Nothing else is switched off."], 1, 1, 1, true)
    GameTooltip:Show()
  end)
  recommended:SetScript("OnLeave", function() GameTooltip:Hide() end)

  refresh = function()
    for index, view in ipairs(views) do
      view:SetShown(index == current)
      if index == current and view.update then view.update() end
    end
    local first, last = current == 1, current == #views
    counter:SetText(last and "" or ("%d / %d"):format(current, #views - 1))
    back:SetShown(not first and not last)
    skip:SetShown(first)
    recommended:SetShown(not last)
    settings:SetShown(last)
    nextButton:SetLabel(last and L["Done"] or L["Next"])
  end
  enhancer.Settings.Hint(back, nil, L["Move between setup pages. Changes to checkboxes apply immediately and are kept when you close setup."])
  back:SetScript("OnClick", function() current = math.max(1, current - 1); refresh() end)
  enhancer.Settings.Hint(nextButton, nil, L["Move between setup pages. Changes to checkboxes apply immediately and are kept when you close setup."])
  nextButton:SetScript("OnClick", function()
    if current == #views then f:Hide() else current = current + 1; refresh() end
  end)
  enhancer.Settings.Hint(skip, nil, L["Close setup without applying the recommended settings."])
  skip:SetScript("OnClick", function() f:Hide() end)
  recommended:SetScript("OnClick", function()
    Setup.Recommended()
    if current == 1 then current = #views end -- straight to the closing page
    refresh()
  end)
  enhancer.Settings.Hint(settings, nil, L["Open the full settings window to search for options and customize individual modules."])
  settings:SetScript("OnClick", function()
    f:Hide()
    Setup.OpenSettings()
  end)
  return f
end

function Setup.Show()
  if not frame then frame = create() end
  current = 1
  frame:Show()
  refresh()
end

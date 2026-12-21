-- Without OneForAll: Enhancer's own settings window, built like OneForAll's Quality of Life tab (side list, pages,
-- search; Settings/Pages.lua). Opens with /ofae and from Options > AddOns.
local addon, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (enhancer.Standalone and FLT and Settings and Settings.PageSet) then return end
local UI, L = FLT.UI, FLT.L
local WIDTH, HEIGHT, PAGE_WIDTH = 1040, 690, 770 -- the size of OneForAll's window and its pages

local window, set
local function build()
  window = CreateFrame("Frame", "OneForAllEnhancerSettings", UIParent)
  window:SetSize(WIDTH, HEIGHT)
  window:SetPoint("CENTER")
  window:SetFrameStrata("HIGH")
  window:SetToplevel(true)
  window:EnableMouse(true)
  window:SetMovable(true)
  window:SetClampedToScreen(true)
  window:RegisterForDrag("LeftButton")
  window:SetScript("OnDragStart", window.StartMoving)
  window:SetScript("OnDragStop", window.StopMovingOrSizing)
  window:Hide()
  UISpecialFrames[#UISpecialFrames + 1] = "OneForAllEnhancerSettings" -- Escape closes it
  UI.FramedPanel(window)

  local icon = window:CreateTexture(nil, "OVERLAY")
  icon:SetSize(24, 24)
  icon:SetPoint("TOPLEFT", 14, -10)
  icon:SetTexture("Interface\\AddOns\\OneForAllEnhancer\\Assets\\Icon")
  local title = FLT.NewFS(window, nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
  local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addon, "Version")
  title:SetText("OneForAll Enhancer " .. (version or ""))
  UI.CloseButton(window):SetPoint("TOPRIGHT", -6, -6)

  -- the side list scrolls when the pages do not fit
  local navScroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, window, "UIPanelScrollFrameTemplate"))
  navScroll:SetPoint("TOPLEFT", 8, -44)
  navScroll:SetPoint("BOTTOMLEFT", 8, 10)
  navScroll:SetWidth(UI.NAV.w)
  local tabList = CreateFrame("Frame", nil, navScroll)
  tabList:SetWidth(UI.NAV.w)
  navScroll:SetScrollChild(tabList)
  UI.PlaceScrollBar(navScroll)

  -- the pages fill the rest; content only tells them their width
  local body = CreateFrame("Frame", nil, window)
  body:SetPoint("TOPLEFT", WIDTH - PAGE_WIDTH - 52, -36) -- the page and its scroll bar take PAGE_WIDTH + 44
  body:SetPoint("BOTTOMRIGHT", -8, 8)
  local content = CreateFrame("Frame", nil, body)
  content:SetSize(PAGE_WIDTH, 1)

  set = Settings.PageSet(window, body, content)
  set.AddEntries(tabList, -4, {})
  local last = set.pages[#set.pages].entry
  local _, _, _, _, lastY = last:GetPoint()
  tabList:SetHeight(-lastY + last:GetHeight() + 4)
  UI.WheelStep(navScroll, UI.NAV.step)
  set.pages[1].entry:Click()
end

-- Shows the window, on the page key when given.
function enhancer.OpenSettings(key)
  if not window then build() end
  local page = key and set.extra[key]
  if page then page.entry:Click() end
  window:Show()
end

-- Shows or hides the window; true when it is now shown.
function enhancer.ToggleSettings()
  if window and window:IsShown() then window:Hide(); return false end
  enhancer.OpenSettings()
  return true
end

-- Options > AddOns: a short line and a button that opens the window (only where the game has this settings list).
local blizzard = _G.Settings
if type(blizzard) == "table" and blizzard.RegisterCanvasLayoutCategory and blizzard.RegisterAddOnCategory then
  local canvas = CreateFrame("Frame")
  local text = FLT.NewFS(canvas, nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("TOPLEFT", 16, -16)
  text:SetPoint("RIGHT", -16, 0)
  text:SetJustifyH("LEFT")
  text:SetText(L["Without OneForAll, Enhancer's settings open in their own window. Also with /ofae."])
  local open = UI.GoldButton(canvas, L["Open Enhancer settings"], 200, 26)
  Settings.Hint(open, L["Open Enhancer settings"], L["Without OneForAll, Enhancer's settings open in their own window. Also with /ofae."])
  open:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -12)
  open:SetScript("OnClick", function()
    if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then HideUIPanel(SettingsPanel) end
    enhancer.OpenSettings()
  end)
  blizzard.RegisterAddOnCategory(blizzard.RegisterCanvasLayoutCategory(canvas, "OneForAll Enhancer"))
end

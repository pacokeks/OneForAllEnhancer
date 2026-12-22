local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.UI and H and H.SettingsTabs and enhancer.Settings and enhancer.WindowBackground) then return end
local UI, L = FLT.UI, FLT.L

-- The Healer settings window: tab buttons on the left, the chosen tab's rows in a scroll area on the right.
-- Opened by /healer, the frame's options button and the Healer settings page.

local Tabs = H.SettingsTabs
local window

local function create()
  local f = CreateFrame("Frame", "OFAEnhancerHealerSettings", UIParent)
  f:SetSize(808, 566)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  enhancer.WindowBackground(f, "healerBgAlpha")
  table.insert(UISpecialFrames, f:GetName())
  UI.CloseButton(f, function() f:Hide() end):SetPoint("TOPRIGHT", -8, -8)
  local title = FLT.NewFS(f, nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 18, -16)
  title:SetText(L["Healer"])
  local scroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate"))
  scroll:SetPoint("TOPLEFT", 200, -50)
  scroll:SetPoint("BOTTOMRIGHT", -38, 16)
  UI.PlaceScrollBar(scroll)
  UI.WheelStep(scroll, 36)
  local pages, buttons, selected = {}, {}, 1
  local function refresh()
    local page = pages[selected]
    if page then page.refreshAll() end
  end
  local function getPage(id)
    if not pages[id] then
      local holder = CreateFrame("Frame", nil, scroll)
      holder:Hide()
      holder:SetWidth(570)
      local page = enhancer.Settings.Builder.New(holder)
      page.content:SetPoint("TOPLEFT")
      Tabs.Build(page, id, f)
      if page.refreshLayout then page.refreshLayout() else page:resize(-page.y + 8) end -- collapsible blocks size themselves
      pages[id] = page
    end
    return pages[id]
  end
  local function choose(id)
    if pages[selected] then pages[selected].parent:Hide() end
    selected = id
    getPage(id)
    scroll:SetScrollChild(pages[id].parent)
    pages[id].parent:Show()
    scroll:SetVerticalScroll(0)
    for i, button in ipairs(buttons) do button:SetAlpha(i == id and 1 or .65) end
    refresh()
  end
  for i, tab in ipairs(Tabs) do
    local b = UI.GoldButton(f, L[tab.label], 176, 26, nil, 11)
    enhancer.Settings.Hint(b, L[tab.label], L[tab.hint])
    b:SetPoint("TOPLEFT", 14, -52 - 30 * (i - 1))
    b:SetScript("OnClick", function() choose(i) end)
    b.searchLabel = tab.label
    buttons[i] = b
  end
  enhancer.Settings.WindowSearch(f, buttons, getPage, choose, scroll):SetPoint("TOPRIGHT", -52, -12)
  choose(1)
  f:SetScript("OnShow", refresh)
  return f
end

function H.ToggleSettings(force)
  if window and window:IsShown() and not force then window:Hide(); return end
  window = window or create()
  window:Show()
  window:Raise()
end

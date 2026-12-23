local _, enhancer = ...
local FLT, Settings = enhancer.OneForAll, enhancer.Settings
if not (FLT and FLT.UI and Settings and Settings.Builder and Settings.WindowSearch) then return end
local UI, L = FLT.UI, FLT.L

-- Each tab builds its rows once and supplies page.refreshAll for subsequent visits.
function Settings.TabbedWindow(name, opacity, titleText, tabs, build, header)
  local f = CreateFrame("Frame", name, UIParent)
  f:SetSize(808, 566)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  enhancer.DragWindow(f)
  enhancer.WindowBackground(f, opacity)
  table.insert(UISpecialFrames, f:GetName())
  UI.CloseButton(f, function() f:Hide() end):SetPoint("TOPRIGHT", -8, -8)
  local title = FLT.NewFS(f, nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 18, -16)
  title:SetText(titleText)
  local headerHeight = header and header(f) or 0
  local scroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate"))
  scroll:SetPoint("TOPLEFT", 200, -50 - headerHeight)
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
      local page = Settings.Builder.New(holder)
      page.content:SetPoint("TOPLEFT")
      build(page, id, f)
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
  for i, tab in ipairs(tabs) do
    local b = UI.GoldButton(f, L[tab.label], 176, 26, nil, 11)
    Settings.Hint(b, L[tab.label], L[tab.hint])
    b:SetPoint("TOPLEFT", 14, -52 - 30 * (i - 1))
    b:SetScript("OnClick", function() choose(i) end)
    b.searchLabel = tab.label
    buttons[i] = b
  end
  Settings.WindowSearch(f, buttons, getPage, choose, scroll):SetPoint("TOPRIGHT", -52, -12)
  choose(1)
  f:SetScript("OnShow", refresh)
  return f, refresh
end

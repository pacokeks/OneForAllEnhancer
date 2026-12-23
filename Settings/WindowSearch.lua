local _, enhancer = ...
local FLT, Settings = enhancer.OneForAll, enhancer.Settings
if not (FLT and Settings) then return end
local UI, L = FLT.UI, FLT.L

function Settings.SearchBox(parent, width, changed)
  local box = FLT.SkinBlizz(CreateFrame("EditBox", nil, parent, "InputBoxTemplate"))
  box:SetSize(width, 22)
  box:SetAutoFocus(false)
  local hint = FLT.NewFS(box, nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("LEFT", 4, 0)
  hint:SetText(L["Search"])
  box:SetScript("OnTextChanged", function(self)
    local text = self:GetText():lower():match("^%s*(.-)%s*$")
    hint:SetShown(self:GetText() == "")
    changed(text)
  end)
  box:SetScript("OnEnterPressed", box.ClearFocus)
  box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
  box:HookScript("OnHide", function(self) self:SetText(""); self:ClearFocus() end)
  return box
end

local function matches(row, words)
  for _, word in ipairs(words) do
    if not row.find:find(word, 1, true) then return false end
  end
  return true
end

local function shown(holder, content)
  while holder and holder ~= content do
    if not holder:IsShown() then return false end
    holder = holder:GetParent()
  end
  return true
end

function Settings.WindowSearch(parent, tabs, getPage, choose, scroll)
  local panel = CreateFrame("Frame", nil, parent)
  panel:SetFrameStrata("FULLSCREEN_DIALOG")
  panel:EnableMouse(true)
  panel:Hide()
  UI.FramedPanel(panel)
  local view = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate"))
  view:SetPoint("TOPLEFT", 8, -8)
  view:SetPoint("BOTTOMRIGHT", -34, 8)
  UI.PlaceScrollBar(view)
  UI.WheelStep(view, 28)
  local list = CreateFrame("Frame", nil, view)
  list:SetWidth(420)
  view:SetScrollChild(list)
  local empty = FLT.NewFS(list, nil, "OVERLAY", "GameFontHighlight")
  empty:SetPoint("TOPLEFT", 6, -6)
  empty:SetText(L["No setting matches your search."])
  local buttons, box = {}
  local function open(button)
    local page = getPage(button.tab)
    box:SetText("")
    box:ClearFocus()
    if not page then return end
    choose(button.tab)
    local row = button.row.holder
    if scroll then
      local top, y = page.parent:GetTop(), row:GetTop()
      if top and y then scroll:SetVerticalScroll(math.max(0, top - y - 6)) end
    end
    row:LockHighlight()
    C_Timer.After(2, function() row:UnlockHighlight() end)
  end
  box = Settings.SearchBox(parent, 190, function(text)
    if text == "" then panel:Hide(); return end
    local n, seen = 0, {}
    for i, tab in ipairs(tabs) do
      local id, label = scroll and i or tab.id, tab.searchLabel
      local page = getPage(id)
      if page then
        if not seen[page] then
          if page.refreshLayout then page.refreshLayout() end
          seen[page] = true
        end
        -- A word matched by the tab applies to every row in that tab.
        local path = (label .. " " .. L[label]):lower()
        local words = {}
        for word in text:gmatch("%S+") do
          if not path:find(word, 1, true) then words[#words + 1] = word end
        end
        for _, row in ipairs(page.rows) do
          if matches(row, words) and shown(row.holder, page.content) then
            n = n + 1
            local b = buttons[n]
            if not b then
              b = UI.GoldButton(list, "", 418, 26, nil, 11)
              b:SetPoint("TOPLEFT", 0, -(n - 1) * 28)
              b:SetScript("OnClick", open)
              buttons[n] = b
            end
            b.tab, b.row = id, row
            b:SetLabel(L[label] .. " / " .. (row.section and L[row.section] .. " / " or "") .. L[row.label])
            b:Show()
          end
        end
      end
    end
    for i = n + 1, #buttons do buttons[i]:Hide() end
    empty:SetShown(n == 0)
    list:SetHeight(math.max(1, n) * 28)
    panel:SetSize(462, math.max(1, math.min(8, n)) * 28 + 16)
    panel:Show()
    view:SetVerticalScroll(0)
  end)
  panel:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, -4)
  box:SetScript("OnEnterPressed", function()
    if panel:IsShown() and buttons[1] and buttons[1]:IsShown() then open(buttons[1]) end
  end)
  return box
end

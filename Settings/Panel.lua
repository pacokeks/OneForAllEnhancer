local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end
local function N(s) return s end -- marks a text that is translated where it is shown
local UI, L = FLT.UI, FLT.L

local function createSettings(parent, category)
  local b = Settings.Builder.New(parent)
  local fill = Settings.pages[category] or Settings.pages.enhancer
  fill(b)
  local content = b.content
  if b.refreshLayout then b.refreshLayout() else b:resize(-b.y + 8) end
  content:SetScript("OnShow", function()
    for _, refresh in ipairs(b.refreshers) do refresh() end
    if b.refreshLayout then b.refreshLayout() end
  end)
  content:Hide()
  return content, b
end

-- Adds the Enhancer pages to the navigation of OneForAll's Quality of Life panel.
for _, spec in ipairs(UI.panels) do
  if spec.key == "qol" then
    local create = spec.create
    spec.create = function(parent)
      local nav, body, search, scroll
      local sideNav, pageHeader, placeScroll = UI.SideNav, UI.PageHeader, UI.PlaceScrollBar
      UI.SideNav = function(...)
        local frame, y = sideNav(...)
        nav = nav or frame
        return frame, y
      end
      UI.PageHeader = function(frame, ...)
        local header = pageHeader(frame, ...)
        if not body then body, search = frame, header.box end
        return header
      end
      UI.PlaceScrollBar = function(frame, ...)
        if frame:GetParent() == body and not scroll then scroll = frame end
        return placeScroll(frame, ...)
      end
      local ok, panel = pcall(create, parent)
      UI.SideNav, UI.PageHeader, UI.PlaceScrollBar = sideNav, pageHeader, placeScroll
      if not ok then error(panel, 0) end
      local content = scroll and scroll:GetScrollChild()
      if not (nav and body and content and search) then
        FLT.Msg(L["OneForAll Enhancer could not attach to the Quality of Life panel."])
        return panel
      end
      local entries, bottom = {}, nil
      for _, entry in ipairs({nav:GetChildren()}) do
        if entry.key and entry.SetActive then
          local _, _, _, _, y = entry:GetPoint()
          bottom = bottom and math.min(bottom, y) or y
          entries[#entries + 1] = entry
        end
      end
      if not bottom then return panel end

      local pages = {
        { key = "enhancer", label = N"Enhancer", icon = "Interface\\Icons\\INV_Misc_Gear_01",
          description = N"Additional settings and features for OneForAll." },
        { key = "restocking", label = N"Restock (Enhancer)", icon = "Interface\\Icons\\INV_Misc_Food_15",
          description = N"Keep supplies in your bags." },
      }
      local extra, active = {}, nil
      local function hideExtra()
        if not active then return end
        UI.CloseDropDown()
        active.entry:SetActive(false)
        active.body:Hide()
        active = nil
        body:Show()
      end

      -- Builds a page when the panel is made, not on the first click, so its button in the side list can show how
      -- many of its options are on, like OneForAll's own groups.
      local function build(page)
        page.body = CreateFrame("Frame", nil, panel)
        page.body:SetAllPoints(body)
        local header = UI.PageHeader(page.body, {})
        header:Set(page.icon, L[page.label], L[page.description])
        header.box:Hide()
        local pageScroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, page.body, "UIPanelScrollFrameTemplate"))
        pageScroll:SetPoint("TOPLEFT", 10, -60)
        pageScroll:SetPoint("BOTTOMRIGHT", -28, 8)
        UI.PlaceScrollBar(pageScroll)
        local holder = CreateFrame("Frame", nil, pageScroll)
        holder:SetSize(content:GetWidth(), 1)
        pageScroll:SetScrollChild(holder)
        local settings, b = createSettings(holder, page.key)
        settings:SetPoint("TOPLEFT", 4, -4)
        settings:Show()
        local count = FLT.NewFS(page.entry, nil, "OVERLAY", "GameFontDisableSmall")
        count:SetPoint("RIGHT", -5, 0)
        do local font, _, flags = count:GetFont(); if font then count:SetFont(font, 10, flags) end end
        local function showCount()
          local on = 0
          for _, get in ipairs(b.checks) do if get() then on = on + 1 end end
          count:SetText(on .. "/" .. #b.checks)
        end
        b.onChange = showCount
        panel:HookScript("OnShow", showCount)
        showCount()
      end

      for _, entry in ipairs(entries) do entry:HookScript("OnClick", hideExtra) end
      local y = bottom - UI.NAV.step
      for _, page in ipairs(pages) do
        page.entry, y = UI.NavEntry(nav, y, L[page.label], page.icon)
        extra[page.key] = page
        build(page)
        page.body:Hide()
        page.entry:SetScript("OnClick", function()
          if active == page then return end
          if search:GetText() ~= "" then search:SetText("") end
          hideExtra()
          active = page
          for _, entry in ipairs(entries) do entry:SetActive(false) end
          page.entry:SetActive(true)
          body:Hide()
          page.body:Show()
        end)
      end

      local select = UI.QoLSelect
      UI.QoLSelect = function(key)
        local page = extra[key]
        if page then
          page.entry:Click()
        else
          hideExtra()
          select(key)
        end
      end
      enhancer.settingsAttached = true
      return panel
    end
    break
  end
end

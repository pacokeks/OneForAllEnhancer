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

      -- Search over the options of all Enhancer pages. One result list moves into the page whose box is typed in.
      local results, list, noMatch, buttons, findOptions
      local function visible(frame, stop) -- false when the row sits in a collapsed block
        while frame and frame ~= stop do
          if not frame:IsShown() then return false end
          frame = frame:GetParent()
        end
        return true
      end
      local function open(target, row)
        active.header.box:SetText("")
        if active ~= target then target.entry:Click() end
        local top, rowTop = target.settings:GetTop(), row.holder:GetTop()
        if top and rowTop then target.scroll:SetVerticalScroll(math.max(0, top - rowTop - 4)) end
      end
      local function button(i)
        local b = CreateFrame("Button", nil, list)
        b:SetHeight(34)
        b:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 36)
        b:SetPoint("TOPRIGHT", 0, -4 - (i - 1) * 36)
        local highlight = b:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(FLT.SkinC(0.90, 0.66, 0.22, 0.06))
        b.label = FLT.NewFS(b, nil, "OVERLAY", "GameFontHighlight")
        b.label:SetPoint("TOPLEFT", 60, -3) -- room for the switch, like the rows on the pages
        b.path = FLT.NewFS(b, nil, "OVERLAY", "GameFontDisableSmall")
        b.path:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, -3)
        b:SetScript("OnClick", function(self) open(self.target, self.row) end)
        b.switch = FLT.SkinBlizz(CreateFrame("CheckButton", nil, b, "UICheckButtonTemplate"))
        b.switch:SetSize(24, 24)
        b.switch:SetPoint("LEFT", 8, 0)
        b.switch:SetScript("OnClick", function(self)
          b.row.toggle(self:GetChecked() and true or false)
          -- switching can open or close a block of options: list again
          findOptions(active, active.header.box:GetText():lower())
        end)
        buttons[i] = b
        return b
      end
      findOptions = function(page, text)
        if text == "" then
          if results and results:GetParent() == page.body then results:Hide() end
          page.scroll:Show()
          page.header:Set(page.icon, L[page.label], L[page.description])
          return
        end
        if not results then
          results = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, page.body, "UIPanelScrollFrameTemplate"))
          UI.PlaceScrollBar(results)
          list = CreateFrame("Frame", nil, results)
          list:SetSize(content:GetWidth(), 1)
          results:SetScrollChild(list)
          noMatch = FLT.NewFS(list, nil, "OVERLAY", "GameFontDisable")
          noMatch:SetPoint("TOPLEFT", 12, -12)
          noMatch:SetText(L["No setting matches your search."])
          buttons = {}
        end
        results:SetParent(page.body)
        results:ClearAllPoints()
        results:SetPoint("TOPLEFT", 10, -60)
        results:SetPoint("BOTTOMRIGHT", -28, 8)
        page.scroll:Hide()
        results:Show()
        local n = 0
        for _, target in ipairs(pages) do
          for _, row in ipairs(target.builder.rows) do
            if row.find:find(text, 1, true) and visible(row.holder, target.settings) then
              n = n + 1
              local b = buttons[n] or button(n)
              b.target, b.row = target, row
              b.check = row.toggle and b.switch or nil
              b.switch:SetShown(row.toggle ~= nil)
              if row.get then b.switch:SetChecked(row.get() and true or false) end
              b.label:SetText(L[row.label])
              b.path:SetText(L[target.label] .. (row.section and " - " .. L[row.section] or ""))
              b:Show()
            end
          end
        end
        for i = n + 1, #buttons do buttons[i]:Hide() end
        noMatch:SetShown(n == 0)
        list:SetHeight(math.max(40, n * 36 + 8))
        results:SetVerticalScroll(0)
        page.header:Set("Interface\\Icons\\INV_Misc_Spyglass_02", L["Search"],
          n == 1 and L["1 Enhancer setting found."] or string.format(L["%d Enhancer settings found."], n))
      end

      local function hideExtra()
        if not active then return end
        if active.header.box:GetText() ~= "" then active.header.box:SetText("") end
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
        page.header = UI.PageHeader(page.body, { placeholder = L["Search Enhancer settings..."],
          onSearch = function(text) findOptions(page, text) end })
        page.header:Set(page.icon, L[page.label], L[page.description])
        local pageScroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, page.body, "UIPanelScrollFrameTemplate"))
        pageScroll:SetPoint("TOPLEFT", 10, -60)
        pageScroll:SetPoint("BOTTOMRIGHT", -28, 8)
        UI.PlaceScrollBar(pageScroll)
        page.scroll = pageScroll
        local holder = CreateFrame("Frame", nil, pageScroll)
        holder:SetSize(content:GetWidth(), 1)
        pageScroll:SetScrollChild(holder)
        local settings, b = createSettings(holder, page.key)
        settings:SetPoint("TOPLEFT", 4, -4)
        settings:Show()
        page.settings, page.builder = settings, b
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

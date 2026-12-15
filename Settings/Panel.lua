-- Attaches the Enhancer pages (Settings.pages.*) to OneForAll's Quality of Life panel: side-list buttons
-- with an on/total count, one option search across all pages, and pages built when the panel is made.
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

-- OneForAll sizes a tab's name to the whole button, so a long one ran under our "on/total" count: end the name left
-- of the count, shrink it like OneForAll does (12, 11, 10) and cut it with "..." only if it still doesn't fit.
local function fitLabel(entry, count)
  local label = entry._label
  if not (label and label.GetStringWidth) then return end
  label:SetPoint("RIGHT", count, "LEFT", -4, 0)
  label:SetWordWrap(false)
  local font, _, flags = label:GetFont()
  if not font then return end
  for _, size in ipairs({ 12, 11, 10 }) do
    label:SetFont(font, size, flags)
    local width = label:GetWidth() or 0
    if width <= 0 or (label:GetStringWidth() or 0) <= width then break end
  end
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
      local entries, top, bottom = {}, nil, nil
      for _, entry in ipairs({nav:GetChildren()}) do
        if entry.key and entry.SetActive then
          local _, _, _, _, y = entry:GetPoint()
          top = top and math.max(top, y) or y
          bottom = bottom and math.min(bottom, y) or y
          entries[#entries + 1] = entry
        end
      end
      if not bottom then return panel end

      local pages = {
        { key = "enhancer", label = N"Enhancer", icon = "Interface\\Icons\\INV_Misc_Gear_01",
          description = N"Additional settings and features for OneForAll." },
        { key = "bars", label = N"Action Bars (Enh.)", icon = "Interface\\Icons\\INV_Misc_Book_09",
          description = N"Movable action bars that snap together, with profiles." },
        { key = "restocking", label = N"Restock (Enh.)", icon = "Interface\\Icons\\INV_Misc_Food_15",
          description = N"Keep supplies in your bags." },
        { key = "buffer", label = N"Buffer (Enh.)", icon = "Interface\\Icons\\Spell_Holy_WordFortitude",
          description = N"Buff yourself and your group with the mouse wheel." },
        { key = "layers", label = N"Layer Swap (Enh.)", icon = "Interface\\Icons\\Spell_Arcane_PortalStormWind",
          description = N"Find or host a layer swap." },
        { key = "rolls", label = N"RollTracker (Enh.)", icon = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
          description = N"Track /roll results, loot and Need or Greed rolls of your group." },
        { key = "kicks", label = N"KickTracker (Enh.)", icon = "Interface\\Icons\\Ability_Kick",
          description = N"Counts kicks, dispels and removed debuffs of your group." },
        { key = "hunter", label = N"Hunter (Enh.)", icon = "Interface\\Icons\\INV_Weapon_Bow_07",
          description = N"Range indicator and pet skill tooltips for Hunters." },
        { key = "shieldboard", label = N"ShieldBoard (Enh.)", icon = "Interface\\Icons\\Spell_Holy_PowerWordShield",
          description = N"Show absorb shields and class timers near the center of the screen." },
        { key = "pvp", label = N"PvP (Enh.)", icon = "Interface\\Icons\\INV_BannerPVP_02",
          description = N"Warns when your PvP flag changes and shows when it will expire." },
        { key = "meter", label = N"DamageMeter (Enh.)", icon = "Interface\\Icons\\Ability_Warrior_BattleShout",
          description = N"A small damage and healing meter." },
        { key = "survival", label = N"Will to Survive (Enh.)", icon = "Interface\\Icons\\INV_Potion_54",
          description = N"Use a key or action-bar macro for your emergency abilities and consumables." },
        { key = "rares", label = N"Rares (Enh.)", icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01",
          description = N"Alerts for rare creatures, treasure chests and events nearby." },
        { key = "transport", label = N"Transport (Enh.)", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01",
          description = N"Boat, zeppelin, tram and lift timers." },
        { key = "bagnon", label = N"Bagnon (Enh.)", icon = "Interface\\Icons\\INV_Misc_Bag_08",
          description = N"Blizzard-style sorting and slot locks for Bagnon." },
        { key = "skins", label = N"Skins (Enh.)", icon = "Interface\\Icons\\INV_Fabric_Wool_01",
          description = N"Changes the look of OneForAll's windows. Requires a UI reload." },
      }
      -- a page whose module did not load gets no button (instead of a second copy of the Enhancer page)
      for index = #pages, 2, -1 do
        if not Settings.pages[pages[index].key] then table.remove(pages, index) end
      end
      local extra, active = {}, nil

      -- Search over the options of all Enhancer pages. One result list moves into the page whose box is typed in.
      local results, noMatch, findOptions
      local own = { buttons = {} } -- the result list on the Enhancer pages; OneForAll's own search gets a second one
      local function visible(frame, stop) -- false when the row sits in a collapsed block
        while frame and frame ~= stop do
          if not frame:IsShown() then return false end
          frame = frame:GetParent()
        end
        return true
      end
      local function open(target, row)
        if active then active.header.box:SetText("") end
        if active ~= target then target.entry:Click() end
        local top, rowTop = target.settings:GetTop(), row.holder:GetTop()
        if top and rowTop then target.scroll:SetVerticalScroll(math.max(0, top - rowTop - 4)) end
      end
      local function button(owner, i)
        local b = CreateFrame("Button", nil, owner.list)
        b:SetHeight(34)
        local highlight = b:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(FLT.SkinC(0.90, 0.66, 0.22, 0.06))
        b.title = FLT.NewFS(b, nil, "OVERLAY", "GameFontHighlight")
        b.title:SetPoint("TOPLEFT", 60, -3) -- room for the switch, like the rows on the pages
        b.path = FLT.NewFS(b, nil, "OVERLAY", "GameFontDisableSmall")
        b.path:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -3)
        b:SetScript("OnClick", function(self) open(self.target, self.row) end)
        b.switch = FLT.SkinBlizz(CreateFrame("CheckButton", nil, b, "UICheckButtonTemplate"))
        b.switch:SetSize(24, 24)
        b.switch:SetPoint("LEFT", 8, 0)
        b.switch:SetScript("OnClick", function(self)
          b.row.toggle(self:GetChecked() and true or false)
          -- switching can open or close a block of options: list again
          owner.refresh()
        end)
        owner.buttons[i] = b
        return b
      end
      -- Lists the matching options of all Enhancer pages in owner.list, from top downwards; returns how many.
      local function fill(owner, text, top)
        local n = 0
        for _, target in ipairs(pages) do
          for _, row in ipairs(target.builder.rows) do
            if row.find:find(text, 1, true) and visible(row.holder, target.settings) then
              n = n + 1
              local b = owner.buttons[n] or button(owner, n)
              b:ClearAllPoints()
              b:SetPoint("TOPLEFT", 4, top - (n - 1) * 36)
              b:SetPoint("TOPRIGHT", 0, top - (n - 1) * 36)
              b.target, b.row = target, row
              b.check = row.toggle and b.switch or nil
              b.switch:SetShown(row.toggle ~= nil)
              if row.get then b.switch:SetChecked(row.get() and true or false) end
              b.title:SetText(L[row.label])
              local show, tip = row.holder.previewShow, row.holder.previewTip
              if b.previewButton then
                b.previewTip = tip
                b.previewButton:SetScript("OnClick", show)
                b.previewButton:SetShown(show ~= nil)
              elseif show then
                b.previewButton = target.builder:preview(b, show, tip)
              end
              b.path:SetText(L[target.label] .. (row.section and " - " .. L[row.section] or ""))
              b:Show()
            end
          end
        end
        for i = n + 1, #owner.buttons do owner.buttons[i]:Hide() end
        return n
      end
      own.refresh = function() findOptions(active, active.header.box:GetText():lower()) end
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
          own.list = CreateFrame("Frame", nil, results)
          own.list:SetSize(content:GetWidth(), 1)
          results:SetScrollChild(own.list)
          noMatch = FLT.NewFS(own.list, nil, "OVERLAY", "GameFontDisable")
          noMatch:SetPoint("TOPLEFT", 12, -12)
          noMatch:SetText(L["No setting matches your search."])
        end
        results:SetParent(page.body)
        results:ClearAllPoints()
        results:SetPoint("TOPLEFT", 10, -60)
        results:SetPoint("BOTTOMRIGHT", -28, 8)
        page.scroll:Hide()
        results:Show()
        local n = fill(own, text, -4)
        noMatch:SetShown(n == 0)
        own.list:SetHeight(math.max(40, n * 36 + 8))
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
          fitLabel(page.entry, count)
        end
        b.onChange = showCount
        panel:HookScript("OnShow", showCount)
        showCount()
      end

      local tabScroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate"))
      tabScroll:SetPoint("TOPLEFT", nav, "TOPLEFT", 0, top)
      tabScroll:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", UI.NAV.x, 4)
      tabScroll:SetWidth(nav:GetWidth())
      local tabList = CreateFrame("Frame", nil, tabScroll)
      tabList:SetWidth(nav:GetWidth())
      tabScroll:SetScrollChild(tabList)
      for _, entry in ipairs(entries) do
        local _, _, _, x, y = entry:GetPoint()
        entry:SetParent(tabList)
        entry:ClearAllPoints()
        entry:SetPoint("TOPLEFT", tabList, "TOPLEFT", x, y - top)
        entry:HookScript("OnClick", hideExtra)
      end
      local y = bottom - top - UI.NAV.step
      for _, page in ipairs(pages) do
        page.entry, y = UI.NavEntry(tabList, y, L[page.label], page.icon)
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
      local lastTab = pages[#pages].entry
      local _, _, _, _, lastY = lastTab:GetPoint()
      tabList:SetHeight(-lastY + lastTab:GetHeight() + 4)
      UI.PlaceScrollBar(tabScroll)
      UI.WheelStep(tabScroll, UI.NAV.step)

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

      -- OneForAll's own search ("Search all settings...") lists the Enhancer options below its own results.
      -- shortcut: placed after OneForAll's layout on each typed text; if OneForAll lays out again while a search is
      -- typed, the list sits at the old height until the next key.
      local mine, base = { buttons = {} }, 0
      mine.list = CreateFrame("Frame", nil, content)
      local heading = FLT.NewFS(mine.list, nil, "OVERLAY", "GameFontNormalLarge")
      heading:SetPoint("TOPLEFT", 8, -4)
      heading:SetText(L["Enhancer"])
      mine.list:Hide()
      mine.refresh = function()
        local text = (search:GetText() or ""):lower()
        local n = text ~= "" and fill(mine, text, -30) or 0
        mine.list:SetShown(n > 0)
        if n == 0 then return end
        mine.list:ClearAllPoints()
        mine.list:SetPoint("TOPLEFT", 0, -base)
        mine.list:SetPoint("TOPRIGHT", 0, -base)
        mine.list:SetHeight(30 + n * 36)
        content:SetHeight(base + 30 + n * 36 + 8)
        -- OneForAll's "no match" line is wrong once Enhancer options are listed
        for _, region in ipairs({ content:GetRegions() }) do
          if region.GetText and region:GetText() == L["No setting matches your search."] then region:Hide() end
        end
      end
      search:HookScript("OnTextChanged", function()
        base = content:GetHeight() - 8 -- OneForAll just sized its results: child:SetHeight(-y + 8)
        mine.refresh()
      end)

      -- OneForAll's global search (the magnifier in its main window) lists the options from UI.QoLOptions and opens
      -- one with UI.QoLShow(name). The Enhancer rows join that list, named by their row table.
      if UI.QoLOptions and UI.QoLShow then
        local options, show, owner = UI.QoLOptions, UI.QoLShow, {}
        UI.QoLOptions = function(...)
          local out = options(...)
          for _, target in ipairs(pages) do
            for _, row in ipairs(target.builder.rows) do
              owner[row] = target
              out[#out + 1] = { name = row, label = L[row.label], find = row.find,
                cat = L[target.label] .. (row.section and " - " .. L[row.section] or "") }
            end
          end
          return out
        end
        UI.QoLShow = function(name, ...)
          local target = owner[name]
          if not target then return show(name, ...) end
          open(target, name)
          -- the page was just shown: its rows have positions one frame later, then scroll again
          if C_Timer and C_Timer.After then C_Timer.After(0, function() open(target, name) end) end
          return true
        end
      end
      enhancer.settingsAttached = true
      return panel
    end
    break
  end
end

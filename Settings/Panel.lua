-- Attaches the Enhancer pages (Settings.PageSet in Settings/Pages.lua) to OneForAll's Quality of Life panel: its side
-- list scrolls, its search and the addon-wide search also list the Enhancer options.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings and Settings.PageSet) then return end
local UI, L = FLT.UI, FLT.L

-- Adds the Enhancer pages to the navigation of OneForAll's Quality of Life panel.
for _, spec in ipairs(UI.panels) do
  if spec.key == "qol" then
    local create = spec.create
    spec.create = function(parent)
      local nav, body, search, found, scroll
      local sideNav, pageHeader, placeScroll = UI.SideNav, UI.PageHeader, UI.PlaceScrollBar
      UI.SideNav = function(...)
        local frame, y = sideNav(...)
        nav = nav or frame
        return frame, y
      end
      UI.PageHeader = function(frame, ...)
        local header = pageHeader(frame, ...)
        if not body then body, search, found = frame, header.box, header.sub end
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

      local set = Settings.PageSet(panel, body, content, search)
      local pages, extra, open, fill, hideExtra = set.pages, set.extra, set.open, set.fill, set.hideExtra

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
      set.AddEntries(tabList, y, entries)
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

      -- OneForAll's own search ("Search all settings...") lists the Enhancer options below its own results,
      -- laid out the same way.
      -- shortcut: placed after OneForAll's layout on each typed text; if OneForAll lays out again while a search is
      -- typed, the list sits at the old height until the next key.
      local mine, base, native = { buttons = {}, headings = {} }, 0, 0 -- native: how many matches are OneForAll's own
      mine.list = CreateFrame("Frame", nil, content)
      mine.list:Hide()
      mine.refresh = function()
        local text = (search:GetText() or ""):lower()
        local n, y = 0, 0
        if text ~= "" then n, y = fill(mine, text, 0) else set.giveBack() end
        mine.list:SetShown(n > 0)
        if n == 0 then return end
        mine.list:ClearAllPoints()
        mine.list:SetPoint("TOPLEFT", 0, -base)
        mine.list:SetPoint("TOPRIGHT", 0, -base)
        mine.list:SetHeight(-y)
        content:SetHeight(base - y + 8)
        if found then
          local all = native + n
          found:SetText(all == 1 and L["1 setting found in all groups."]
            or string.format(L["%d settings found in all groups."], all))
        end
        -- OneForAll's "no match" line is wrong once Enhancer options are listed
        for _, region in ipairs({ content:GetRegions() }) do
          if region.GetText and region:GetText() == L["No setting matches your search."] then region:Hide() end
        end
      end
      search:HookScript("OnTextChanged", function()
        base = content:GetHeight() - 8 -- OneForAll just sized its results: child:SetHeight(-y + 8)
        native = found and tonumber((found:GetText() or ""):match("%d+")) or 0
        if search:GetText() ~= "" then hideExtra() end -- text from the addon-wide search while an Enhancer page shows
        mine.refresh()
      end)

      -- OneForAll's global search (the magnifier in its main window) lists the options from UI.QoLOptions and opens
      -- one with UI.QoLShow(name). The Enhancer rows join that list, named by their row table.
      if UI.QoLOptions and UI.QoLShow then
        local options, show, owner = UI.QoLOptions, UI.QoLShow, {}
        UI.QoLOptions = function(...)
          local out = options(...)
          set.buildAll()
          for _, target in ipairs(pages) do
            for _, row in ipairs(target.builder.rows) do
              owner[row] = target
              out[#out + 1] = { name = row, label = L[row.label],
                find = row.find .. " " .. target.label:lower() .. " " .. L[target.label]:lower(),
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

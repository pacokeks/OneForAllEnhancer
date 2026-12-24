-- The Enhancer pages (Settings.pages.*) as side-list entries of a settings window: an on/total count on each button,
-- one option search across all pages, and pages built one per frame after the window opened. Settings/Panel.lua puts them into
-- OneForAll's Quality of Life panel, Settings/StandaloneWindow.lua into Enhancer's own window.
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

-- panel: the window; body: its own page, hidden while an Enhancer page shows; content: a scroll child whose width the
-- pages take; search: the window's own search box, cleared when an Enhancer page opens (optional).
function Settings.PageSet(panel, body, content, search)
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
      { key = "decurse", label = N"Decurse (Enh.)", icon = "Interface\\Icons\\Spell_Holy_RemoveCurse",
        description = N"Shows group members with debuffs you can remove; click to cure." },
      { key = "healer", label = N"Healer (Enh.)", icon = "Interface\\Icons\\Spell_Holy_FlashHeal",
        description = N"Healing frames for your group: click to cast, debuffs, buffs and power." },
      { key = "fishing", label = N"Fishing (Enh.)", icon = "Interface\\Icons\\Trade_Fishing",
        description = N"Cast with a double right-click or a key, auto loot, lures and gear swapping." },
      { key = "classSettings", label = N"Class Settings (Enh.)", icon = "Interface\\Icons\\INV_Misc_Book_09",
        description = N"Configure Hunter and Priest abilities. Your class appears first." },
      { key = "shieldboard", label = N"ShieldBoard (Enh.)", icon = "Interface\\Icons\\Spell_Holy_PowerWordShield",
        description = N"Show absorb shields and class timers near the center of the screen." },
      { key = "pvp", label = N"PvP (Enh.)", icon = "Interface\\Icons\\INV_BannerPVP_02",
        description = N"Warns when your PvP flag changes and shows when it will expire." },
      { key = "gearscore", label = N"GearScore (Enh.)", icon = "Interface\\Icons\\INV_Helmet_03",
        description = N"Item level and GearScore in item tooltips and the character window." },
      { key = "macros", label = N"Macros (Enh.)", icon = "Interface\\Icons\\INV_Misc_Note_01",
        description = N"Ready-made macros for every class, a burst macro builder and macro transfer." },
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
    -- Enhancer stays on top; the other pages follow in alphabetical order of their shown (translated) names
    local enhancerPage = table.remove(pages, 1)
    table.sort(pages, function(a, b) return L[a.label]:lower() < L[b.label]:lower() end)
    table.insert(pages, 1, enhancerPage)
    local extra, active, entries = {}, nil, {}

    -- Capture the native index before Panel adds Enhancer rows to global search.
    local nativeOptions = search and UI.QoLShow and UI.QoLOptions and UI.QoLOptions()
    -- QoLOptions omits the tooltip. Match the original row by its full search text, which includes the group.
  local nativeHelp = {}
  if nativeOptions then
    for _, source in ipairs({ content:GetChildren() }) do
      if type(source.find) == "string" and type(source.name) == "string" then
        local text = source.tip and L[source.tip] or (source.desc and source.desc:GetText())
        if text and text ~= "" then nativeHelp[source.find] = text end
      end
    end
  end
  local results, noMatch, findOptions, buildAll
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
      if not target then return UI.QoLShow(row.name) end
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
      Settings.Builder:shareHelp(b, b)
      Settings.Builder:shareHelp(b, b.switch)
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
    local function fill(owner, text, top)
      buildAll()
      local n = 0
      local function add(target, row, label, path)
        n = n + 1
        local b = owner.buttons[n] or button(owner, n)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 4, top - (n - 1) * 36)
        b:SetPoint("TOPRIGHT", 0, top - (n - 1) * 36)
        b.target, b.row = target, row
        if target then
          b.helpText = row.holder.helpText
          b.helpInstruction = L["Click the title to jump to this option. A checkbox here changes it directly."]
        else
          b.helpText = nativeHelp[row.find] or path
          b.helpInstruction = nil
        end
        b.check = row.toggle and b.switch or nil
        b.switch:SetShown(row.toggle ~= nil)
        if row.get then b.switch:SetChecked(row.get() and true or false) end
        b.title:SetText(label)
        local show, tip = row.holder and row.holder.previewShow, row.holder and row.holder.previewTip
        if b.previewButton then
          b.previewTip = tip
          b.previewButton:SetScript("OnClick", show)
          b.previewButton:SetShown(show ~= nil)
        elseif show then
          b.previewButton = target.builder:preview(b, show, tip)
        end
        b.path:SetText(path)
        b:Show()
      end
      local name, term = text:match("^([^:]+):%s*(.*)$")
      local pageName = name or text
      for _, target in ipairs(pages) do
        local byPage = target.key:lower() == pageName or L[target.label]:lower():gsub(" %([^)]*%)$", "") == pageName
          or target.label:lower():gsub(" %([^)]*%)$", "") == pageName
        for _, row in ipairs(target.builder.rows) do
          if (row.find:find(text, 1, true) or (byPage and row.find:find(term or "", 1, true)))
              and visible(row.holder, target.settings) then
            add(target, row, L[row.label], L[target.label] .. (row.section and " - " .. L[row.section] or ""))
          end
        end
      end
      if owner == own and nativeOptions then
        for _, option in ipairs(nativeOptions) do
          if (option.find or option.label:lower()):find(text, 1, true) then
            add(nil, option, option.label, "OneForAll - " .. option.cat)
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
        n == 1 and L["1 setting found."] or string.format(L["%d settings found."], n))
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

    -- Builds a page once: on its first click, for a search, or in its turn after the panel opened, so its button in the
    -- side list can show how many of its options are on, like OneForAll's own groups.
    local function build(page)
      if page.body then return end
      page.body = CreateFrame("Frame", nil, panel)
      page.body:SetAllPoints(body)
      page.body:Hide()
      page.header = UI.PageHeader(page.body, { placeholder = L["Search settings..."],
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
    Settings.Hint(page.header.box, L["Search"], L["Search all pages by option, section or help text. Hidden options appear once you enable their parent setting."])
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
    function buildAll() for _, page in ipairs(pages) do build(page) end end
    -- All pages together are thousands of widgets: in one frame the game would stand still.
    local function buildLater(index)
      if not pages[index] then return end
      C_Timer.After(0, function()
        buildLater(index + 1)
        build(pages[index])
      end)
    end
    local set = { pages = pages, extra = extra, open = open, fill = fill, hideExtra = hideExtra, buildAll = buildAll }
  -- Adds a side-list button for each page to tabList from y down; the window's own buttons (others) are switched off
  -- while an Enhancer page shows. Returns nothing; pages[#pages].entry is the last button.
  function set.AddEntries(tabList, y, others)
    entries = others
    for _, page in ipairs(pages) do
      page.entry, y = UI.NavEntry(tabList, y, L[page.label], page.icon)
      Settings.Hint(page.entry, L[page.label], L[page.description])
      extra[page.key] = page
      page.entry:SetScript("OnClick", function()
        if active == page then return end
        if search and search:GetText() ~= "" then search:SetText("") end
        hideExtra()
        active = page
        build(page)
        for _, entry in ipairs(entries) do entry:SetActive(false) end
        page.entry:SetActive(true)
        body:Hide()
        page.body:Show()
      end)
    end
    if C_Timer and C_Timer.After then buildLater(1) else buildAll() end
  end
  return set
end

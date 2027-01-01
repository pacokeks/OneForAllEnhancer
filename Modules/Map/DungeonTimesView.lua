-- Run history pane for the dungeon times recorded in DungeonTimes.lua.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local history = enhancer.DungeonTimes
local UI = FLT and FLT.UI
local RT = FLT and FLT.RunTracker
local L = FLT and FLT.L
if not (history and L and UI and UI.CreateRunHistory and UI.GoldButton and UI.NavButton
  and UI.PlaceScrollBar and FLT.NewFS and FLT.SkinBlizz and RT.Clock) then return end

local PAGE_SIZE, ROW_HEIGHT, DUNGEON_WIDTH = 15, 22, 204
local function button(parent, text, width, click)
  local widget = UI.GoldButton(parent, text, width, 24)
  widget:SetScript("OnClick", click)
  return widget
end

local function scroll(parent, x, y, bottom)
  local frame = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate"))
  frame:SetPoint("TOPLEFT", x, y)
  frame:SetPoint("BOTTOMLEFT", x, bottom)
  UI.PlaceScrollBar(frame)
  local child = CreateFrame("Frame", nil, frame)
  child:SetSize(1, 1)
  frame:SetScrollChild(child)
  return frame, child
end

local function build(pane)
  local currentOnly, selected, page = true, nil, 1
  local dungeonButtons, runRows = {}, {}
  local list, listChild = scroll(pane, 4, -34, 6)
  list:SetWidth(DUNGEON_WIDTH)
  listChild:SetWidth(DUNGEON_WIDTH)
  local times, timesChild = scroll(pane, DUNGEON_WIDTH + 30, -62, 34)
  times:SetPoint("TOPRIGHT", -24, -62)
  times:SetScript("OnSizeChanged", function(_, width) timesChild:SetWidth(math.max(1, width)) end)
  local summary = FLT.NewFS(pane, nil, "OVERLAY", "GameFontHighlight")
  summary:SetPoint("TOPLEFT", times, "TOPLEFT", 0, 23)
  local pageLabel = FLT.NewFS(pane, nil, "OVERLAY", "GameFontHighlightSmall")
  local refreshDungeons, drawPage
  local mine = button(pane, L["This character"], 154, function()
    currentOnly, page = true, 1
    list:SetVerticalScroll(0)
    times:SetVerticalScroll(0)
    refreshDungeons()
  end)
  enhancer.Settings.Hint(mine, nil, L["Filter the archive by character. Changing the filter returns to the first page."])
  mine:SetPoint("TOPLEFT", 4, -2)
  local all = button(pane, L["All characters"], 154, function()
    currentOnly, page = false, 1
    list:SetVerticalScroll(0)
    times:SetVerticalScroll(0)
    refreshDungeons()
  end)
  enhancer.Settings.Hint(all, nil, L["Filter the archive by character. Changing the filter returns to the first page."])
  all:SetPoint("LEFT", mine, "RIGHT", 6, 0)
  local previous = button(pane, L["Previous page"], 116, function()
    page = page - 1
    drawPage(true)
  end)
  enhancer.Settings.Hint(previous, nil, L["Browse another page of runs for the selected dungeon and character filter."])
  previous:SetPoint("BOTTOMLEFT", DUNGEON_WIDTH + 30, 4)
  pageLabel:SetPoint("LEFT", previous, "RIGHT", 8, 0)
  local nextPage = button(pane, L["Next page"], 116, function()
    page = page + 1
    drawPage(true)
  end)
  enhancer.Settings.Hint(nextPage, nil, L["Browse another page of runs for the selected dungeon and character filter."])
  nextPage:SetPoint("LEFT", pageLabel, "RIGHT", 8, 0)

  local report
  local function showSplits(row)
    if not (currentOnly and row.run and row.run.splits and FLT.QoL.Get("dungeonSplits")) then return end
    report=report or enhancer.TextReport(L["Boss splits"])
    report:Display(history.SplitReport(selected,row.run))
  end
  local runs, average
  drawPage = function(resetScroll)
    if resetScroll then times:SetVerticalScroll(0) end
    local pages = math.max(1, math.ceil(#runs / PAGE_SIZE))
    page = math.max(1, math.min(page, pages))
    if average then
      summary:SetText(L["Completed runs: %d | Average: %s"]:format(#runs, RT.Clock(average)))
    else
      summary:SetText(L["No completed dungeon times yet."])
    end
    previous:SetShown(pages > 1)
    nextPage:SetShown(pages > 1)
    pageLabel:SetShown(pages > 1)
    previous:SetEnabled(page > 1)
    nextPage:SetEnabled(page < pages)
    pageLabel:SetText(("%d / %d"):format(page, pages))
    local count = math.min(PAGE_SIZE, #runs - (page - 1) * PAGE_SIZE)
    for i = 1, count do
      local row = runRows[i]
      if not row then
        row = CreateFrame("Button",nil,timesChild)
        row:SetHeight(ROW_HEIGHT)
        row:SetScript("OnClick",showSplits)
        row.label=FLT.NewFS(row,nil,"OVERLAY","GameFontHighlight")
        row.label:SetAllPoints()
        row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_HEIGHT)
        row:SetPoint("TOPRIGHT", 0, -(i - 1) * ROW_HEIGHT)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        runRows[i] = row
      end
      local run = runs[(page - 1) * PAGE_SIZE + i]
      row.run=run
      local show=currentOnly and run.splits and FLT.QoL.Get("dungeonSplits")
      row:EnableMouse(show and true or false)
      row.label:SetText(("%s   %s   %s"):format(RT.Clock(run.duration), date("%x %H:%M", run.finished), run.name)
        ..(show and "   |cffffcc00"..L["Boss splits"].."|r" or ""))
      row:Show()
    end
    for i = count + 1, #runRows do runRows[i]:Hide() end
    timesChild:SetHeight(math.max(1, count * ROW_HEIGHT))
  end

  refreshDungeons = function()
    mine:SetEnabled(not currentOnly)
    all:SetEnabled(currentOnly)
    local keys, names = history.Dungeons(currentOnly), {}
    for _, key in ipairs(keys) do
      local dungeon = RT.DungeonByKey(key)
      names[key] = dungeon and (FLT.DungeonName and FLT.DungeonName(dungeon.name) or dungeon.name) or key
    end
    table.sort(keys, function(a, b)
      local first, second = names[a]:lower(), names[b]:lower()
      if first == second then return a < b end
      return first < second
    end)
    local changed = not names[selected]
    if changed then
      selected, page = keys[1], 1
      list:SetVerticalScroll(0)
    end
    for i, key in ipairs(keys) do
      local widget = dungeonButtons[i]
      if not widget then
        widget = UI.NavButton(listChild, names[key], DUNGEON_WIDTH, 24)
        widget:SetPoint("TOPLEFT", 0, -(i - 1) * 24)
        widget._label:SetPoint("RIGHT", -4, 0)
        widget._label:SetWordWrap(false)
        enhancer.Settings.Hint(widget, nil, L["Switch between the original history and the times archive. Choose a dungeon to browse its runs."])
        widget:SetScript("OnClick", function(self)
          selected, page = self.dungeonKey, 1
          times:SetVerticalScroll(0)
          refreshDungeons()
        end)
        dungeonButtons[i] = widget
      end
      widget.dungeonKey = key
      widget._label:SetText(names[key])
      widget:SetActive(key == selected)
      widget:Show()
    end
    for i = #keys + 1, #dungeonButtons do dungeonButtons[i]:Hide() end
    listChild:SetHeight(math.max(1, #keys * 24))
    runs, average = history.Runs(selected, currentOnly)
    drawPage(changed)
  end
  return refreshDungeons
end

local createHistory = UI.CreateRunHistory
function UI.CreateRunHistory(parent)
  local host = CreateFrame("Frame", nil, parent)
  local original = createHistory(host)
  original:SetPoint("TOPLEFT", 0, -30)
  original:SetPoint("BOTTOMRIGHT")
  original:Hide()
  local times = CreateFrame("Frame", nil, host)
  times:SetPoint("TOPLEFT", 0, -30)
  times:SetPoint("BOTTOMRIGHT")
  times:Hide()
  local show
  local originalButton = button(host, L["History"], 116, function() show(false) end)
  enhancer.Settings.Hint(originalButton, nil, L["Switch between the original history and the times archive. Choose a dungeon to browse its runs."])
  originalButton:SetPoint("TOPLEFT", 4, -2)
  local timesButton = button(host, L["Times archive"], 144, function() show(true) end)
  enhancer.Settings.Hint(timesButton, nil, L["Switch between the original history and the times archive. Choose a dungeon to browse its runs."])
  timesButton:SetPoint("LEFT", originalButton, "RIGHT", 6, 0)
  local refresh
  show = function(archive)
    if archive and not refresh then refresh = build(times) end
    originalButton:SetEnabled(archive)
    timesButton:SetEnabled(not archive)
    original:SetShown(not archive)
    times:SetShown(archive)
    if archive then refresh() end
  end
  host:HookScript("OnShow", function()
    if times:IsShown() then refresh() end
  end)
  history.OnChange = function()
    if times:IsVisible() then refresh() end
  end
  show(false)
  return host
end

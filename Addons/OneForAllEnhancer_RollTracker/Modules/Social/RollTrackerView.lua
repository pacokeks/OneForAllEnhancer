local _, enhancer = ...
local FLT = enhancer.OneForAll
local RT, LT = enhancer.RollTracker, enhancer.RollTrackerLoot
local UI = FLT and FLT.UI
if not (RT and LT and UI and UI.FramedPanel and UI.CloseButton and UI.GoldButton and UI.AutoHideScrollBar
  and FLT.NewFS and FLT.SkinBlizz) then return end
local L, Q = FLT.L, FLT.QoL
local function N(s) return s end

-- The Roll Tracker window: title, tabs, and the Rolls tab. RollTrackerLootView.lua adds the Loot, Loot Rolls and CSV tabs
-- through this shared table and removes it again.
local V = { panes = {}, tabs = {} }
enhancer.RollTrackerUI = V
local MIN_W, MIN_H, ROW_H = 240, 220, 16
local CLASS_ICONS = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local frame, current, search

function V.Icon(path) return "|T" .. path .. ":0|t" end
function V.ClassColor(class)
  local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if not color then return nil end
  return ("|cff%02x%02x%02x"):format(math.floor(color.r * 255), math.floor(color.g * 255), math.floor(color.b * 255))
end
function V.ClassIcon(class)
  local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
  if not coords then return "" end
  return ("|T%s:14:14:0:0:256:256:%d:%d:%d:%d|t "):format(CLASS_ICONS, coords[1] * 256, coords[2] * 256, coords[3] * 256, coords[4] * 256)
end

-- Note popup (click a name).
local noteName
StaticPopupDialogs["OFAENHANCER_ROLL_NOTE"] = {
  text = L["Note for %s"], button1 = ACCEPT, button2 = CANCEL, hasEditBox = 1, maxLetters = 48, editBoxWidth = 300,
  OnShow = function(self) local box = self.editBox or self.EditBox; box:SetText(LT.Note(noteName) or ""); box:SetFocus() end,
  OnAccept = function(self) LT.SetNote(noteName, (self.editBox or self.EditBox):GetText()) end,
  EditBoxOnEnterPressed = function(self) LT.SetNote(noteName, self:GetText()); self:GetParent():Hide() end,
  EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
  timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
}
function V.EditNote(name)
  if not name then return end
  noteName = name
  StaticPopup_Show("OFAENHANCER_ROLL_NOTE", name)
end
-- Hover over a name: the note and the player's last loots.
function V.PlayerTooltip(owner, name)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddLine(name)
  local note = LT.Note(name)
  if note then GameTooltip:AddLine(note, 1, 0.82, 0, true) end
  if LT.Enabled() then
    local past = LT.PastLoot(name, 10)
    if #past > 0 then GameTooltip:AddLine(" "); GameTooltip:AddLine(L["Past loot:"]) end
    for _, entry in ipairs(past) do GameTooltip:AddLine(date("%y-%m-%d %H:%M", entry.time) .. " " .. entry.link, 0.8, 0.8, 0.8) end
  end
  GameTooltip:AddLine(L["Click to edit the note."], 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

function V.Button(parent, text, click)
  local button = UI.GoldButton(parent, text, 60, 20, nil, 11)
  button:SetScript("OnClick", click)
  return button
end
function V.Scroll(parent)
  local scroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate"))
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(1, 1)
  scroll:SetScrollChild(child)
  scroll:SetScript("OnSizeChanged", function(_, width) child:SetWidth(math.max(1, width)) end)
  UI.AutoHideScrollBar(scroll)
  return scroll, child
end
-- Buttons side by side over the full width of their row.
function V.Spread(row, buttons)
  local shown = {}
  for _, button in ipairs(buttons) do if button:IsShown() then shown[#shown + 1] = button end end
  local width = math.max(1, (row:GetWidth() - 4 * (#shown - 1)) / math.max(1, #shown))
  for index, button in ipairs(shown) do
    button:ClearAllPoints()
    button:SetWidth(width)
    button:SetPoint("LEFT", row, "LEFT", (index - 1) * (width + 4), 0)
  end
end

-- Rolls tab -----------------------------------------------------------------------------------------------------------------
local rolls = {}
local function rollRow(child, index)
  local row = rolls.rows[index]
  if row then return row end
  row = CreateFrame("Button", nil, child)
  row:SetHeight(ROW_H)
  row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_H)
  row:SetPoint("TOPRIGHT", 0, -(index - 1) * ROW_H)
  row.text = FLT.NewFS(row, nil, "OVERLAY", "GameFontHighlightSmall")
  row.text:SetPoint("LEFT", 2, 0)
  row.text:SetPoint("RIGHT", -2, 0)
  row.text:SetJustifyH("LEFT")
  local highlight = row:CreateTexture(nil, "HIGHLIGHT")
  highlight:SetAllPoints()
  highlight:SetColorTexture(1, 1, 1, 0.08)
  row:SetScript("OnClick", function(self) V.EditNote(self.name) end)
  row:SetScript("OnEnter", function(self) if self.name then V.PlayerTooltip(self, self.name) end end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rolls.rows[index] = row
  return row
end

local function rollText(roll, members)
  local member = members[roll.name]
  local odd = roll.low ~= 1 or roll.high ~= 100 or roll.count > 1
  local plain = odd and "|cffffcccc" or "|cffffffff"
  local name = Q.Get("rollClassColors") and member and V.ClassColor(member.class) or plain
  local icon = Q.Get("rollClassIcons") and member and V.ClassIcon(member.class) or ""
  local rank = Q.Get("rollGuildRank") and member and member.rank ~= "" and " |cff33ff33" .. member.rank .. "|r" or ""
  local range = (roll.low ~= 1 or roll.high ~= 100) and (" (%d-%d)"):format(roll.low, roll.high) or ""
  local repeated = roll.count > 1 and (" [%d]"):format(roll.count) or ""
  local note = LT.Note(roll.name) and " |cffaaaaaa*|r" or ""
  return ("|cffffffff%3d|r: %s%s%s|r%s%s%s%s|r%s"):format(roll.roll, icon, name, roll.name, rank, plain, range, repeated, note)
end

local function refreshRolls()
  local lines = {} -- { text, name }
  local _, members = RT.GroupList()
  local heading
  local function add(text, name)
    if V.query and not name then heading = text; return end
    if V.query and not name:lower():find(V.query, 1, true) then return end
    if heading then lines[#lines + 1] = { heading }; heading = nil end
    lines[#lines + 1] = { text, name }
  end
  local sorted = RT.Sorted(true)
  if Q.Get("rollMainOff") then
    add("|cff999999" .. L["Main Spec"] .. "|r")
    for _, roll in ipairs(sorted) do if not RT.IsOffSpec(roll) then add(rollText(roll, members), roll.name) end end
    add("|cff999999" .. L["Off Spec"] .. "|r")
    for _, roll in ipairs(sorted) do if RT.IsOffSpec(roll) then add(rollText(roll, members), roll.name) end end
  else
    for _, roll in ipairs(sorted) do add(rollText(roll, members), roll.name) end
  end
  local missing = RT.Missing()
  if #missing > 0 then
    add("|cff999999" .. L["Not rolled yet:"] .. "|r")
    for _, member in ipairs(missing) do
      local icon = Q.Get("rollClassIcons") and V.ClassIcon(member.class) or ""
      add("|cff999999" .. icon .. member.name .. (Q.Get("rollGuildRank") and member.rank ~= "" and " " .. member.rank or "") .. "|r", member.name)
    end
  end
  for index, line in ipairs(lines) do
    local row = rollRow(rolls.child, index)
    row.text:SetText(line[1])
    row.name = line[2]
    row:EnableMouse(line[2] ~= nil)
    row:Show()
  end
  for index = #lines + 1, #rolls.rows do rolls.rows[index]:Hide() end
  rolls.child:SetHeight(math.max(1, #lines * ROW_H))
  rolls.status:SetText(L["%d roll(s)"]:format(#RT.rolls) .. (RT.countdown and "  |cffffd200" .. L["Countdown running"] .. "|r" or ""))
  rolls.clear:SetLabel(RT.CanUndo() and L["Undo"] or L["Clear"])
  rolls.offSpec:SetShown(Q.Get("rollMainOff") and true or false)
  rolls.notRolled:SetShown(Q.Get("rollShowNotRolled") and true or false)
  V.Spread(rolls.lower, { rolls.roll, rolls.offSpec, rolls.pass })
  V.Spread(rolls.upper, { rolls.announce, rolls.notRolled, rolls.clear })
end

local function buildRolls(pane)
  rolls.rows = {}
  rolls.status = FLT.NewFS(pane, nil, "OVERLAY", "GameFontNormalSmall")
  rolls.status:SetPoint("BOTTOMLEFT", 2, 2)
  rolls.status:SetPoint("BOTTOMRIGHT", -2, 2)
  rolls.status:SetJustifyH("LEFT")
  rolls.lower = CreateFrame("Frame", nil, pane)
  rolls.lower:SetHeight(20)
  rolls.lower:SetPoint("BOTTOMLEFT", 0, 16)
  rolls.lower:SetPoint("BOTTOMRIGHT", 0, 16)
  rolls.upper = CreateFrame("Frame", nil, pane)
  rolls.upper:SetHeight(20)
  rolls.upper:SetPoint("BOTTOMLEFT", rolls.lower, "TOPLEFT", 0, 4)
  rolls.upper:SetPoint("BOTTOMRIGHT", rolls.lower, "TOPRIGHT", 0, 4)
  rolls.roll = V.Button(rolls.lower, V.Icon(RT.ICON_DICE) .. " " .. L["Roll"], RT.Roll)
  enhancer.Settings.Hint(rolls.roll, nil, L["Rolls from 1 to 100. In main and off spec mode this is a main spec roll."])
  rolls.offSpec = V.Button(rolls.lower, V.Icon("Interface\\Buttons\\UI-GroupLoot-Coin-Up") .. " " .. L["Off Spec"], RT.OffSpec)
  enhancer.Settings.Hint(rolls.offSpec, nil, L["Rolls from 1 to 99 for your secondary specialization."])
  rolls.pass = V.Button(rolls.lower, V.Icon("Interface\\Buttons\\UI-GroupLoot-Pass-Up") .. " " .. L["Pass"], RT.Pass)
  enhancer.Settings.Hint(rolls.pass, nil, L["Tells the group in chat that you pass on this roll."])
  rolls.announce = V.Button(rolls.upper, L["Announce"], function(_, button)
    if button == "RightButton" then RT.StartCountdown() else RT.AnnounceButton() end
  end)
  rolls.announce:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  rolls.announce:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(L["Announce"])
    GameTooltip:AddLine(L["Right-click starts a countdown."], 1, 1, 1, true)
    GameTooltip:Show()
  end)
  rolls.announce:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rolls.notRolled = V.Button(rolls.upper, L["Not rolled"], RT.NotRolled)
  enhancer.Settings.Hint(rolls.notRolled, nil, L["A button that posts in chat who still has to roll or pass."])
  rolls.clear = V.Button(rolls.upper, L["Clear"], RT.ClearButton)
  enhancer.Settings.Hint(rolls.clear, nil, L["Clears the current rolls. You can undo this while the list is empty."])
  local scroll
  scroll, rolls.child = V.Scroll(pane)
  pane.searchScroll = scroll
  scroll:SetPoint("TOPLEFT", 0, 0)
  scroll:SetPoint("BOTTOMRIGHT", rolls.upper, "TOPRIGHT", -22, 4)
  pane:SetScript("OnSizeChanged", function() if pane:IsVisible() then refreshRolls() end end)
end

-- Window --------------------------------------------------------------------------------------------------------------------
-- tabs: { key, label, build(pane), refresh(), shown() }; RollTrackerLootView.lua puts Loot Rolls, Loot and CSV in front
V.specs = { { key = "rolls", label = N"Rolls", build = buildRolls, refresh = refreshRolls, shown = function() return true end } }
local function firstShown() for index, spec in ipairs(V.specs) do if spec.shown() then return index end end end
local function indexOf(key) for index, spec in ipairs(V.specs) do if spec.key == key then return index end end end

-- The shown tabs fill the row, like UI.ButtonRow: a smaller text while the row is wider than the window.
local TAB_GAP, TAB_SIZES = 2, { 12, 11, 10 }
local function placeTabs()
  local shown = {}
  for index, spec in ipairs(V.specs) do
    local tab = V.tabs[index]
    tab:SetShown(spec.shown() and true or false)
    tab:SetActive(index == current)
    if tab:IsShown() then shown[#shown + 1] = tab end
  end
  local avail, total = frame:GetWidth() - 20, 0
  for _, size in ipairs(TAB_SIZES) do
    total = 0
    for _, tab in ipairs(shown) do
      local font, _, flags = tab._label:GetFont()
      if font then tab._label:SetFont(font, size, flags) end
      tab:SetWidth(1)
      tab:SetLabel(tab._label:GetText()) -- grows the tab to its text
      total = total + tab:GetWidth() + TAB_GAP
    end
    if total - TAB_GAP <= avail then break end
  end
  local extra = math.max(0, (avail - (total - TAB_GAP)) / #shown)
  for index, tab in ipairs(shown) do
    tab:SetWidth(tab:GetWidth() + extra)
    tab:ClearAllPoints()
    if index == 1 then tab:SetPoint("TOPLEFT", 10, -32) else tab:SetPoint("LEFT", shown[index - 1], "RIGHT", TAB_GAP, 0) end
  end
end

function V.Refresh()
  if not (frame and frame:IsShown()) then return end
  if not (current and V.specs[current].shown()) then current = firstShown() end
  placeTabs()
  for index, pane in pairs(V.panes) do pane:SetShown(index == current) end
  search:SetShown(V.specs[current].key ~= "csv")
  V.specs[current].refresh()
end

local function selectTab(index)
  current = index
  if not V.panes[index] then
    local pane = CreateFrame("Frame", nil, frame)
    pane:SetPoint("TOPLEFT", 10, -58)
    pane:SetPoint("BOTTOMRIGHT", -10, 10)
    V.panes[index] = pane
    V.specs[index].build(pane)
  end
  V.Refresh()
end

local function saveSize(self)
  local x, y = self:GetCenter()
  local px, py = UIParent:GetCenter()
  Q.Set("rollTrackerPos", { math.floor(x - px), math.floor(y - py) })
  Q.Set("rollTrackerSize", { math.floor(self:GetWidth()), math.floor(self:GetHeight()) })
end

local function create()
  frame = CreateFrame("Frame", "OFAEnhancerRollTracker", UIParent)
  local size, pos = Q.Get("rollTrackerSize") or { 260, 280 }, Q.Get("rollTrackerPos") or { 0, 0 }
  frame:SetSize(math.max(MIN_W, size[1]), math.max(MIN_H, size[2]))
  frame:SetPoint("CENTER", UIParent, "CENTER", pos[1], pos[2])
  frame:SetFrameStrata("HIGH")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:SetResizable(true)
  if frame.SetResizeBounds then frame:SetResizeBounds(MIN_W, MIN_H) elseif frame.SetMinResize then frame:SetMinResize(MIN_W, MIN_H) end
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); saveSize(self) end)
  if enhancer.WindowBackground then enhancer.WindowBackground(frame, "rollBgAlpha") else UI.FramedPanel(frame) end
  local title = FLT.NewFS(frame, nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 12, -11)
  title:SetText(V.Icon(RT.ICON_DICE) .. " " .. L["Roll Tracker"])
  search = enhancer.Settings.SearchBox(frame, 94, function(text)
    V.query = text ~= "" and text or nil
    if current and frame:IsShown() then
      local pane = V.panes[current]
      if pane.searchScroll then pane.searchScroll:SetVerticalScroll(0) end
      V.specs[current].refresh()
    end
  end)
  search:SetPoint("TOPRIGHT", -40, -6)
  title:SetPoint("RIGHT", search, "LEFT", -8, 0)
  title:SetWordWrap(false)
  title:SetJustifyH("LEFT")
  UI.CloseButton(frame, RT.CloseButton):SetPoint("TOPRIGHT", -8, -8)
  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -2, 2)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnMouseUp", function() frame:StopMovingOrSizing(); saveSize(frame) end)
  local hints = {
    rolls = L["Collects the group's /roll results in a window, sorts them and announces the winner. Open it with /rt or /rolltracker."],
    lootRolls = L["Lists every Need and Greed roll of your group with its winner, also outside dungeons."],
    loot = L["Records who looted what and adds the Loot tab."],
    csv = L["Adds a tab with the tracked loot as CSV text to copy."],
  }
  for index, spec in ipairs(V.specs) do
    local tab = (UI.TabButton or UI.GoldButton)(frame, L[spec.label], 70, 22) -- the Native UI skin removes UI.TabButton
    enhancer.Settings.Hint(tab, L[spec.label], hints[spec.key])
    tab:SetLabel(L[spec.label])
    tab:SetScript("OnClick", function() selectTab(index) end)
    V.tabs[index] = tab
  end
  local line = frame:CreateTexture(nil, "ARTWORK") -- the line the tabs stand on, as in OneForAll's pages
  line:SetColorTexture(unpack(enhancer.NativeSkin and enhancer.NativeSkin.LINE or { 0.36, 0.28, 0.16, 1 }))
  line:SetHeight(1)
  line:SetPoint("TOPLEFT", 10, -54)
  line:SetPoint("TOPRIGHT", -10, -54)
  frame:SetScript("OnSizeChanged", function() if frame:IsShown() then placeTabs() end end)
end

-- key: "lootRolls", "loot", "csv" or "rolls"; none (or a hidden tab) keeps the current tab, else the first shown one
function RT.Show(key)
  if not RT.Enabled() then return end
  if not frame then create() end
  frame:Show()
  local index = key and indexOf(key)
  local wanted = index and V.specs[index].shown() and index or current or firstShown()
  if wanted ~= current or not V.panes[wanted] then selectTab(wanted) else V.Refresh() end
end
function RT.Hide() if frame then frame:Hide() end end
function RT.Toggle() if frame and frame:IsShown() then RT.Hide() else RT.Show() end end
function RT.ResetWindow()
  Q.Set("rollTrackerPos", { 0, 0 })
  Q.Set("rollTrackerSize", { 260, 280 })
  if frame then
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetSize(260, 280)
  end
  RT.Show()
end
RT.Refresh = V.Refresh
LT.OnChange = V.Refresh
RT.appliers[#RT.appliers + 1] = V.Refresh

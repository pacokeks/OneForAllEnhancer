local _, enhancer = ...
local FLT = enhancer.OneForAll
local Meter, core = enhancer.Meter, enhancer.MeterCore
if not (FLT and FLT.QoL and FLT.UI and Meter and core and CreateFrame) then return end
local Q, L = FLT.QoL, FLT.L

-- One meter window, minimal by design: no title bar, the display name and timer just
-- above the window (outside its size), 13 px BantoBar rows with 1 px gap, class colours, spec icons
-- and "1. Name" / "total (per second)". Its toolbar and hover controls are in MeterToolbar.lua.
local ASSETS = "Interface\\AddOns\\OneForAllEnhancer\\Assets\\Meter\\"
local FONT, BAR = ASSETS .. "AccidentalPresidency.ttf", ASSETS .. "BantoBar"
local ROW_H, GAP, TITLE_H = 13, 1, 16
core.ROW_H, core.TITLE_H = ROW_H, TITLE_H
local CLASS_ICONS = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"

local function setFont(fs, size)
  if not fs:SetFont(FONT, size, "") then fs:SetFont(STANDARD_TEXT_FONT, size - 2, "") end
  fs:SetShadowColor(0, 0, 0, 1)
  fs:SetShadowOffset(1, -1)
end
core.SetFont = setFont

-- The user's size and colour for player rows ("Row") or the title and timer ("Title"); white by default.
local function style(fs, part, size)
  setFont(fs, Q.Get("meter" .. part .. "FontSize") or size)
  local c = Q.Get("meter" .. part .. "Color")
  if type(c) ~= "table" then c = { 1, 1, 1 } end
  fs:SetTextColor(c[1], c[2], c[3])
end

local function classColor(class)
  if not core.secret(class) and class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] then
    local c = RAID_CLASS_COLORS[class]
    return c.r, c.g, c.b
  end
  return 0.6, 0.6, 0.6
end

local function setIcon(texture, row)
  local icon, class = row.icon, row.class
  if not core.secret(icon) and icon and icon ~= 0 then
    texture:SetTexture(icon)
    texture:SetTexCoord(0, 1, 0, 1)
  elseif not core.secret(class) and class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class] then
    texture:SetTexture(CLASS_ICONS)
    texture:SetTexCoord(unpack(CLASS_ICON_TCOORDS[class]))
  else
    texture:SetTexture(nil)
  end
end

local function iconText(icon)
  if not icon then return "" end
  return "|T" .. icon .. ":14:14:0:0:64:64:5:59:5:59|t "
end

-- The tooltip of a row: the player's spells in this display, or the events before a death.
local function spellTooltip(win, row, mode)
  local spells, total, mobs = Meter.Spells(mode.key, win.cfg.segment, row.guid, row.creatureID)
  local function amount(value)
    local text = Meter.Short(value)
    if core.secret(total) or core.secret(value) or not (total and value and total > 0) then return text end
    return ("%s (%.1f%%)"):format(text, value / total * 100)
  end
  local named = {} -- an enemy's list may name only its attackers, no spells
  for _, s in ipairs(spells) do
    if s.name or not s.unit then named[#named + 1] = s end
  end
  for i = 1, math.min(#named, 12) do
    local s = named[i]
    local name = tostring(s.name or s.id)
    if s.unit and not s.share then name = ("%s (%s)"):format(name, Meter.DisplayName(s.unit)) end
    GameTooltip:AddDoubleLine(iconText(s.icon) .. name, amount(s.total), 1, 1, 1, 1, 1, 1)
    for id, count in pairs(s.casts or {}) do
      local name = core.SpellInfo(id)
      GameTooltip:AddDoubleLine("   → " .. (name or tostring(id)), count .. "x", 0.75, 0.75, 0.75, 0.75, 0.75, 0.75)
    end
  end
  if #spells == 0 then GameTooltip:AddLine(L["No spells recorded."], 0.7, 0.7, 0.7) end
  local units = mode.units and Meter.Units(spells) or {}
  if #units > 0 then
    if #named > 0 then GameTooltip:AddLine(" ") end
    GameTooltip:AddLine(L[mode.units], 1, 0.82, 0)
    for i = 1, math.min(#units, 12) do
      GameTooltip:AddDoubleLine(Meter.DisplayName(units[i].name), amount(units[i].total), 1, 1, 1, 1, 1, 1)
    end
  end
  if mode.targets and Q.Get("meterTargets") and not core.secret(row.guid) then
    local held, key = core.KeyHeld("meterTargetsKey")
    GameTooltip:AddLine(" ")
    if not held then
      GameTooltip:AddLine(L["Hold %s to see the enemies hit."]:format(key), 0.6, 0.6, 0.6)
    else
      GameTooltip:AddLine(L["Enemies hit"], 1, 0.82, 0)
      local targets = Meter.Targets(win.cfg.segment, row.name)
      for i = 1, math.min(#targets, 12) do
        GameTooltip:AddDoubleLine(targets[i].name, amount(targets[i].total), 1, 1, 1, 1, 1, 1)
        for n = 1, math.min(#targets[i].spells, 5) do
          local s = targets[i].spells[n]
          GameTooltip:AddDoubleLine("   " .. iconText(s.icon) .. s.name, amount(s.total), 0.75, 0.75, 0.75, 0.75, 0.75, 0.75)
        end
      end
      if #targets == 0 then GameTooltip:AddLine(L["No enemies recorded."], 0.7, 0.7, 0.7) end
    end
  end
  if mobs and #mobs > 0 then
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L["Enemies killed"], 1, 0.82, 0)
    for i = 1, math.min(#mobs, 12) do
      GameTooltip:AddDoubleLine(mobs[i].name, mobs[i].total .. "x", 1, 1, 1, 1, 1, 1)
    end
  end
end

local function deathTooltip(row)
  local events = not core.secret(row.deathRecapID) and row.deathRecapID and C_DeathRecap and C_DeathRecap.GetRecapEvents
    and C_DeathRecap.GetRecapEvents(row.deathRecapID)
  if type(events) ~= "table" or #events == 0 then
    GameTooltip:AddLine(L["No death recap available."], 0.7, 0.7, 0.7)
    return
  end
  for i = 1, math.min(#events, 12) do
    local e = events[i]
    local name = e.spellName or (e.spellId and core.SpellInfo(e.spellId)) or L["Melee"]
    local source = e.sourceName and (" (" .. e.sourceName .. ")") or ""
    GameTooltip:AddDoubleLine(name .. source, "-" .. Meter.Short(e.amount or 0), 1, 1, 1, 1, 0.3, 0.3)
  end
end

local function rowEnter(bar)
  local win, row = bar.win, bar.data
  if not row then return end
  local mode = core.Mode(win.cfg)
  if mode.key == "kicktracker" then return enhancer.KickTracker.ShowTooltip(bar, row) end
  GameTooltip:SetOwner(bar, "ANCHOR_NONE")
  GameTooltip:ClearAllPoints()
  GameTooltip:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 2)
  local name = mode.kind == "threat" and not row.rank and row.name or Meter.DisplayName(row.name)
  GameTooltip:AddLine(name, classColor(row.class))
  if mode.kind == "death" then deathTooltip(row)
  elseif mode.type or mode.spells then spellTooltip(win, row, mode)
  else GameTooltip:AddDoubleLine(L[mode.label], Meter.RightText(mode, row), 1, 1, 1, 1, 1, 1) end
  GameTooltip:Show()
end

core.ShowRowTooltip = rowEnter

local function dragScripts(frame, win)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function() core.DragStart(win) end)
  frame:SetScript("OnDragStop", function() core.DragStop(win) end)
end

local function newRow(win, index)
  local bar = CreateFrame("StatusBar", nil, win.frame)
  bar:SetHeight(ROW_H)
  bar:SetPoint("TOPLEFT", 0, -(index - 1) * (ROW_H + GAP))
  bar:SetPoint("TOPRIGHT", 0, -(index - 1) * (ROW_H + GAP))
  bar:SetStatusBarTexture(BAR)
  local back = bar:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(0, 0, 0, 0.15)
  bar.icon = bar:CreateTexture(nil, "OVERLAY")
  bar.icon:SetSize(ROW_H, ROW_H)
  bar.icon:SetPoint("LEFT", 0, 0)
  bar.right = bar:CreateFontString(nil, "OVERLAY")
  style(bar.right, "Row", 14)
  bar.right:SetPoint("RIGHT", -2, 0)
  bar.right:SetJustifyH("RIGHT")
  bar.left = bar:CreateFontString(nil, "OVERLAY")
  style(bar.left, "Row", 14)
  bar.left:SetPoint("LEFT", bar.icon, "RIGHT", 2, 0)
  bar.left:SetPoint("RIGHT", bar.right, "LEFT", -4, 0)
  bar.left:SetJustifyH("LEFT")
  bar.left:SetWordWrap(false)
  bar.win = win
  bar:EnableMouse(true)
  bar:SetScript("OnEnter", rowEnter)
  bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
  if Meter.Pick then
    bar:SetScript("OnMouseUp",function(self,key)
      if key=="RightButton" then Meter.Pick(win,core.Mode(win.cfg).key,self.data) end
    end)
  end
  dragScripts(bar, win)
  return bar
end

local Window = {}
Window.__index = Window

function core.NewWindow(cfg)
  local win = setmetatable({ cfg = cfg, rows = {} }, Window)
  local frame = CreateFrame("Frame", nil, UIParent)
  win.frame = frame
  frame:SetFrameStrata("LOW")
  frame:SetMovable(true)
  frame:EnableMouse(true)
  dragScripts(frame, win)
  win.bg = frame:CreateTexture(nil, "BACKGROUND")
  win.bg:SetAllPoints()
  local title = CreateFrame("Button", nil, frame)
  win.title = title
  title:SetHeight(TITLE_H)
  title:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 0)
  title:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 0, 0)
  title:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  title:SetScript("OnClick", function() core.OpenMenu(win, "all", title) end)
  dragScripts(title, win)
  win.titleText = title:CreateFontString(nil, "OVERLAY")
  win.titleText:SetPoint("LEFT", 3, 0)
  win.titleText:SetJustifyH("LEFT")
  -- one line only: a long title ends in "..." and the fight timer beside it always stays whole
  win.titleText:SetWordWrap(false)
  if win.titleText.SetMaxLines then win.titleText:SetMaxLines(1) end
  win.clockText = title:CreateFontString(nil, "OVERLAY")
  win.clockText:SetJustifyH("RIGHT")
  frame:SetScript("OnSizeChanged", function() win:Refresh() end)
  core.BuildScroll(win)
  core.BuildToolbar(win)
  core.BuildControls(win)
  win:ApplyLook()
  return win
end

function Window:ApplyLook()
  local c = Q.Get("meterBgColor")
  if type(c) ~= "table" then c = { 0.094, 0.094, 0.094 } end
  self.bg:SetColorTexture(c[1], c[2], c[3], (Q.Get("meterBgAlpha") or 0) / 100)
  core.UpdateControls(self)
  core.ApplyClamp(self)
  style(self.titleText, "Title", 12)
  style(self.clockText, "Title", 12)
  for _, bar in ipairs(self.rows) do
    style(bar.left, "Row", 14)
    style(bar.right, "Row", 14)
    for _, count in pairs(bar.counts or {}) do style(count, "Row", 14) end
  end
end

-- Rows that fit into the window's height (the title sits above it).
function core.RowsThatFit(height)
  return math.max(0, math.floor((height + GAP) / (ROW_H + GAP)))
end

-- Reserve a row for the tracker icons without changing the saved window size.
local function trackerHeader(win, fit, width)
  if win.headerWidth == width and win.headerVisible == (fit > 1) then return end
  win.headerWidth, win.headerVisible = width, fit > 1
  win.heads = win.heads or {}
  for i, column in ipairs(enhancer.KickTracker.Columns) do
    local head = win.heads[i]
    if not head then
      head = CreateFrame("Frame", nil, win.frame)
      win.heads[i] = head
      head:SetSize(ROW_H, ROW_H)
      local icon = head:CreateTexture(nil, "ARTWORK")
      icon:SetAllPoints()
      icon:SetTexture(column.icon)
      head:EnableMouse(true)
      dragScripts(head, win)
      head:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L[column.label])
        GameTooltip:Show()
      end)
      head:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    head:SetPoint("TOP", win.frame, "TOPRIGHT", -(i - 0.5) * width, 0)
    head:SetShown(fit > 1)
  end
end

local function layoutCounts(bar, width)
  bar.right:Hide()
  bar.counts = bar.counts or {}
  for i, column in ipairs(enhancer.KickTracker.Columns) do
    local count = bar.counts[column.kind]
    if not count then
      count = bar:CreateFontString(nil, "OVERLAY")
      bar.counts[column.kind] = count
      style(count, "Row", 14)
      count:SetWordWrap(false)
      count:SetJustifyH("CENTER")
    end
    count:SetWidth(width)
    count:SetPoint("RIGHT", -(i - 1) * width, 0)
    count:Show()
  end
  bar.left:SetPoint("RIGHT", bar, "RIGHT", -3 * width, 0)
end

function core.ThreatColor(row)
  if row.mine and Q.Get("meterThreatHighlight") then
    local c = Q.Get("meterThreatColor")
    if type(c) == "table" then return c[1], c[2], c[3] end
  end
  if row.rank and Q.Get("meterThreatClasses") then return classColor(row.class) end
  if row.risk then
    local risk = row.risk / 100
    return math.min(1, risk), math.min(1, math.abs(1 - risk)), 0
  end
  local danger = math.min(2, row.total / 50)
  return math.min(1, danger), math.min(1, 2 - danger), 0
end

function Window:Refresh()
  local cfg = self.cfg
  local mode = core.Mode(cfg)
  if not mode then return end
  local threat = mode.key == "threat"
  local fit = core.RowsThatFit(self.frame:GetHeight())
  local rows, top, duration = Meter.Rows(mode.key, cfg.segment)
  local title = L[mode.label]
  local tracker = mode.key == "kicktracker"
  if tracker ~= (self.tracker or false) or threat ~= (self.threat or false) then
    self.threat = threat
    self.tracker = tracker
    core.ModeToolbar(self, tracker, threat)
    if not tracker and self.heads then
      self.headerWidth = nil
      for _, head in ipairs(self.heads) do head:Hide() end
    end
  end
  if not threat and not tracker and cfg.segment == "overall" then title = title .. " - " .. L["Overall"] end
  local clock = Meter.Clock(duration)
  self.titleText:SetText(title)
  self.clockText:SetText(clock ~= "" and ("[" .. clock .. "]") or "")
  local width, offset = nil, 0
  if tracker then
    width = math.min(40, math.floor((self.frame:GetWidth() - 32) / 4))
    width = math.max(12, width)
    trackerHeader(self, fit, width)
    if fit > 1 then fit, offset = fit - 1, ROW_H + GAP end
  end
  local scroll = core.Scroll(self, mode.key .. tostring(cfg.segment), #rows, fit)
  -- unscrolled, the threat list keeps your own row in sight
  if threat and scroll == 0 then rows, top = Meter.Rows(mode.key, cfg.segment, fit) end
  if not core.secret(top) and (type(top) ~= "number" or top <= 0) then top = 1 end
  for i = 1, math.max(fit, #self.rows) do
    local row = rows[i + scroll]
    local bar = self.rows[i]
    if row and i <= fit then
      bar = bar or newRow(self, i)
      self.rows[i] = bar
      bar.data = row
      bar:SetMinMaxValues(0, top)
      bar:SetValue(row.fill or row.total)
      if threat then bar:SetStatusBarColor(core.ThreatColor(row)) else bar:SetStatusBarColor(classColor(row.class)) end
      setIcon(bar.icon, row)
      if threat and not row.rank then
        bar.left:SetText(row.name)
      else
        local name = Meter.DisplayName(row.name)
        if row.pet then name = L["%s (pet)"]:format(name) end
        bar.left:SetText(("%d. %s"):format(row.rank or i + scroll, name))
      end
      if bar.countWidth ~= width or (bar.offset or 0) ~= offset then
        bar.countWidth, bar.offset = width, offset
        local y = -(i - 1) * (ROW_H + GAP) - offset
        bar:SetPoint("TOPLEFT", 0, y)
        bar:SetPoint("TOPRIGHT", 0, y)
        if tracker then
          layoutCounts(bar, width)
        else
          for _, count in pairs(bar.counts) do count:Hide() end
          bar.left:SetPoint("RIGHT", bar.right, "LEFT", -4, 0)
          bar.right:Show()
        end
      end
      if tracker then
        enhancer.KickTracker.SetCounts(bar.counts, row)
      else
        bar.right:SetText(Meter.RightText(mode, row))
      end
      bar:Show()
    elseif bar then
      bar.data = nil
      bar:Hide()
    end
  end
end

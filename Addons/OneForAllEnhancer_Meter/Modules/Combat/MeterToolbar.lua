local _, enhancer = ...
local FLT = enhancer.OneForAll
local Meter, core = enhancer.Meter, enhancer.MeterCore
if not (FLT and FLT.QoL and FLT.UI and Meter and core and core.NewWindow) then return end
local L, UI = FLT.L, FLT.UI
local function N(text) return text end

-- The controls of a meter window: four toolbar icons right of the title (window menu, segment, display,
-- reset; icons from Assets/Meter), and on hover two resize grips, a lock button and, for grouped windows, "Ungroup".
local ICONS = "Interface\\AddOns\\OneForAllEnhancer\\Assets\\Meter\\ToolbarIcons"
local GRIP = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-"
local SIZE = 14
local TOOLS = { -- left to right; coords are pixel columns of the 256 px wide icon sheet
  { menu = "window", label = N"Window menu", from = 0, to = 32 },
  { menu = "segment", label = N"Segment", from = 32, to = 64 },
  { menu = "display", label = N"Display", from = 66, to = 93 },
  { label = N"Reset meter", from = 128, to = 160 },
}

local function tip(frame, text)
  frame:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(text, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- which: "display", "segment", "window" (one icon's list) or "all" (a click on the title).
function core.OpenMenu(win, which, owner)
  local cfg, choices, all = win.cfg, {}, which == "all"
  local function header(label) if all then choices[#choices + 1] = { header = true, label = label } end end
  local function add(key, label, checked) choices[#choices + 1] = { key = key, label = label, checked = checked or false } end
  local modeKey = core.Mode(cfg).key
  if all or which == "display" then
    header(L["Display"])
    for _, mode in ipairs(Meter.MODES) do
      if Meter.Shown(mode.key) then add("mode:" .. mode.key, L[mode.label], modeKey == mode.key) end
    end
    if core.TrackerActive() then add("mode:kicktracker", L["KickTracker"], modeKey == "kicktracker") end
  end
  if modeKey ~= "threat" and modeKey ~= "kicktracker" and (all or which == "segment") then
    header(L["Segment"])
    for _, segment in ipairs(Meter.SEGMENTS) do add("seg:" .. segment.key, L[segment.label], cfg.segment == segment.key) end
  end
  if all or which == "window" then
    header(L["Window"])
    add("add", L["Add window"])
    if core.IsGrouped(win) then add("ungroup", L["Ungroup"]) end
    add("lock", cfg.locked and L["Unlock"] or L["Lock"])
    if #core.list > 1 then add("close", L["Close window"]) end
    add("settings", L["Open settings"])
    if all and modeKey ~= "threat" then add("reset", modeKey == "kicktracker" and L["Clear all counts"] or L["Reset meter"]) end
  end
  UI.OpenDropDown(owner, choices, nil, function(key) core.MenuPick(win, key) end, 190)
end

local function iconTexture(button, layer, tool)
  local t = button:CreateTexture(nil, layer)
  t:SetAllPoints()
  t:SetTexture(ICONS)
  t:SetTexCoord(tool.from / 256, tool.to / 256, 0, 1)
  return t
end

function core.BuildToolbar(win)
  local previous
  for i = #TOOLS, 1, -1 do
    local tool = TOOLS[i]
    local b = CreateFrame("Button", nil, win.title)
    b:SetSize(SIZE, SIZE)
    if previous then b:SetPoint("RIGHT", previous, "LEFT", 2, 0) else b:SetPoint("RIGHT", win.title, "RIGHT", -2, 0) end
    iconTexture(b, "ARTWORK", tool)
    iconTexture(b, "HIGHLIGHT", tool):SetBlendMode("ADD")
    b:SetAlpha(0.92)
    b:SetScript("OnClick", function(self)
      if tool.menu then core.OpenMenu(win, tool.menu, self) else core.MenuPick(win, "reset") end
    end)
    if tool.menu == "segment" then win.segmentButton = b end
    if not tool.menu then win.resetButton = b end
    tip(b, L[tool.label])
    previous = b
  end
  win.clockText:SetPoint("RIGHT", previous, "LEFT", -2, 0)
  win.titleText:SetPoint("RIGHT", win.clockText, "LEFT", -3, 0)
end

function core.ModeToolbar(win, active, threat)
  win.segmentButton:SetShown(not active and not threat)
  win.resetButton:SetShown(not threat)
  tip(win.resetButton, active and L["Clear all counts"] or L["Reset meter"])
end

local function textButton(win, width)
  local b = CreateFrame("Button", nil, win.frame)
  b:SetSize(width, 12)
  b:SetFrameLevel(win.frame:GetFrameLevel() + 10)
  local back = b:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(0, 0, 0, 0.7)
  b.text = b:CreateFontString(nil, "OVERLAY")
  core.SetFont(b.text, 11)
  b.text:SetPoint("CENTER")
  return b
end

local function grip(win, corner)
  local g = CreateFrame("Button", nil, win.frame)
  g:SetSize(12, 12)
  g:SetFrameLevel(win.frame:GetFrameLevel() + 10)
  g:SetPoint("BOTTOM" .. corner)
  for _, look in ipairs({ { "ARTWORK", "Up" }, { "HIGHLIGHT", "Highlight" } }) do
    local t = g:CreateTexture(nil, look[1])
    t:SetAllPoints()
    t:SetTexture(GRIP .. look[2])
    if corner == "LEFT" then t:SetTexCoord(1, 0, 0, 1) end -- the same grip, mirrored
  end
  g:SetScript("OnMouseDown", function() core.SizeStart(win, corner) end)
  g:SetScript("OnMouseUp", function() core.SizeStop() end)
  tip(g, L["Drag to resize. Shift: width only. Alt: height only."])
  return g
end

function core.UpdateControls(win)
  local c = win.controls
  if not c then return end
  local hover, locked = win.hover and true or false, win.cfg.locked and true or false
  for _, g in ipairs(c.grips) do g:SetShown(hover and not locked) end
  c.lock.text:SetText(locked and L["Unlock"] or L["Lock"])
  c.lock:SetShown(hover)
  c.ungroup:SetShown(hover and not locked and core.IsGrouped(win))
end

function core.BuildControls(win)
  local lock, ungroup = textButton(win, 44), textButton(win, 52)
  lock:SetPoint("BOTTOM", -26, 1)
  lock:SetScript("OnClick", function() core.MenuPick(win, "lock") end)
  ungroup:SetPoint("LEFT", lock, "RIGHT", 4, 0)
  ungroup.text:SetText(L["Ungroup"])
  ungroup:SetScript("OnClick", function() core.MenuPick(win, "ungroup") end)
  win.controls = { grips = { grip(win, "LEFT"), grip(win, "RIGHT") }, lock = lock, ungroup = ungroup }
  win.hover = false
  -- rows and buttons take the mouse, so hovering is checked by position, ten times a second
  local elapsed = 0
  win.frame:SetScript("OnUpdate", function(frame, delta)
    elapsed = elapsed + delta
    if elapsed < 0.1 then return end
    elapsed = 0
    local over = core.IsResizing(win) or frame:IsMouseOver(core.TITLE_H, 0, 0, 0)
    over = over and true or false
    if over ~= win.hover then
      win.hover = over
      core.UpdateControls(win)
    end
  end)
end

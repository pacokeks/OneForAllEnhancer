-- ShieldBoard frames: the draggable arcs and their segments; ShieldBoard.lua decides what they show.
local _, enhancer = ...
local SB = enhancer.ShieldBoard
if not SB then return end
local L = enhancer.OneForAll.L
local get = SB.Get
local main, secondary
local warning = { 1, 0.30, 0.10 }
local white = { 1, 1, 1 }
local shadow = { 0.69, 0.45, 0.93 }
local segmentTexture = "Interface\\AddOns\\OneForAllEnhancer\\Assets\\ShieldSegment"

local function placeSegment(texture, frame, x, y, width, height, angle)
  texture:SetTexture(segmentTexture)
  texture:SetSize(width, height)
  texture:ClearAllPoints()
  texture:SetPoint("CENTER", frame, "CENTER", x, y)
  texture:SetRotation(angle)
end

local function makeArc(draggable)
  local frame = CreateFrame("Frame", nil, UIParent)
  frame:SetSize(48, 190)
  frame:SetFrameStrata("MEDIUM")
  frame:Hide()
  local arc = { frame = frame, segments = {}, seen = { gates = {}, segments = {}, number = {}, time = {} } }
  arc.textFrame = CreateFrame("Frame", nil, frame)
  arc.textFrame:SetAllPoints()
  arc.number = arc.textFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  arc.time = arc.textFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  arc.time:SetPoint("TOP", arc.number, "BOTTOM", 0, -3)
  if draggable then
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
      if not get("ifUnlock") then return end
      arc.dragX, arc.dragY = self:GetCenter()
      self:StartMoving()
    end)
    local function stop(self)
      if not arc.dragX then return end
      self:StopMovingOrSizing()
      local x, y = self:GetCenter()
      local offset = get("secondaryPosition")
      local scale = self:GetScale()
      local position = { offset[1] + (x - arc.dragX) * scale, offset[2] + (y - arc.dragY) * scale }
      arc.dragX, arc.layout = nil, nil
      SB.Set("secondaryPosition", position)
    end
    frame:SetScript("OnDragStop", stop)
    frame:SetScript("OnHide", stop)
  end
  return arc
end

local function layout(arc, left)
  local n, curve, rotation = get("segmentCount"), get("curveAngle"), get("rotationOffset")
  local clockwise = get("direction")
  local scale = get(left and "ifScale" or "mainScale") / 100
  local x, y = get("mainX"), get("mainY")
  if left then
    local offset = get("secondaryPosition")
    x, y = offset[1], offset[2]
  end
  local font, size = get("numFont"), left and get("ifChargesSize") or get("numSize")
  local tx, ty = left and 0 or get("numX"), left and 0 or get("numY")
  local key = table.concat({ n, curve, rotation, tostring(clockwise), scale, x, y, font, size, tx, ty }, "|")
  if arc.layout == key or arc.dragX then return end
  arc.layout = key
  local frame = arc.frame
  frame:SetScale(scale)
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER",
    ((left and -100 or 100) + x) / scale, (30 + y) / scale)
  local face = SB.Media("font", font) or (font:find("[/\\]") and font)
  local ok, applied
  if face then ok, applied = pcall(arc.number.SetFont, arc.number, face, size, "OUTLINE") end
  if not ok or not applied then
    arc.number:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
  end
  arc.time:SetFont(arc.number:GetFont(), math.max(8, math.floor(size * 0.65)), "OUTLINE")

  -- The reference's default curve bows about 14 pixels over the 170-pixel stack.
  local sweep = math.rad(math.min(curve * 2.4, 360))
  local radius = 180 / sweep
  local turn = math.rad(rotation)
  local height = math.min(44, 180 / n * 3.4)
  local width = 28
  local bottomX, bottomY = 0, math.huge
  arc.points = {}
  for i = 1, n do
    local segment = arc.segments[i]
    if not segment then
      segment = frame:CreateTexture(nil, "ARTWORK")
      arc.segments[i] = segment
    end
    local theta = ((i - 0.5) / n - 0.5) * sweep
    if clockwise then theta = -theta end
    local side = left and -1 or 1
    local dx, dy = (math.cos(theta) - 1) * radius * side, math.sin(theta) * radius
    local x = dx * math.cos(turn) - dy * math.sin(turn)
    local y = dx * math.sin(turn) + dy * math.cos(turn)
    local angle = theta * side + turn
    placeSegment(segment, frame, x, y, width, height, angle)
    arc.points[i] = { x, y, width, height, angle }
    if y < bottomY then bottomX, bottomY = x, y end
  end
  arc.number:ClearAllPoints()
  arc.number:SetPoint("TOP", frame, "CENTER", bottomX + tx, bottomY - 10 + ty)
  for i = n + 1, #arc.segments do arc.segments[i]:Hide() end
end

-- Blizzard renders opaque combat values. A zero-width fill clips its children away.
local function gate(parent, x, y, width, height)
  local bar = CreateFrame("StatusBar", nil, parent)
  bar:SetPoint("CENTER", parent, "CENTER", x, y)
  bar:SetSize(width, height)
  bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  bar:SetStatusBarColor(0, 0, 0, 0)
  local clip = CreateFrame("Frame", nil, bar)
  clip:SetClipsChildren(true)
  clip:SetAllPoints(bar:GetStatusBarTexture())
  return bar, clip
end

local function setGate(bar, threshold, value)
  bar:SetMinMaxValues(threshold - 0.01, threshold)
  bar:SetValue(value)
end

local function gateIsOpen(bar)
  local width = bar:GetStatusBarTexture():GetWidth()
  if (not issecretvalue or not issecretvalue(width)) and type(width) == "number" then
    return width > 0.5
  end
end

local function opaqueLayout(arc)
  if not arc.gate then
    arc.gate, arc.clip = gate(arc.frame, 0, 0, 900, 850)
    arc.opaque = {}
  end
  if arc.opaquePoints == arc.points then return end
  arc.opaquePoints = arc.points
  for i, p in ipairs(arc.points) do
    local item = arc.opaque[i]
    if not item then
      local bar, clip = gate(arc.clip, 0, 0, 1, 1)
      item = { bar = bar, texture = clip:CreateTexture(nil, "ARTWORK") }
      arc.opaque[i] = item
    end
    local x, y, width, height, angle = unpack(p)
    item.bar:ClearAllPoints()
    item.bar:SetPoint("CENTER", arc.frame, "CENTER", x, y)
    local extent = math.sqrt(width * width + height * height) + 2
    item.bar:SetSize(extent, extent)
    placeSegment(item.texture, arc.frame, x, y, width, height, angle)
    item.bar:Show()
  end
  for i = #arc.points + 1, #arc.opaque do arc.opaque[i].bar:Hide() end
end

-- SB.Tick draws 20 times a second while a timer runs: only what differs from the last draw is painted.
local function changed(seen, ...)
  local different = false
  for i = 1, select("#", ...) do
    local value = select(i, ...)
    if seen[i] ~= value then seen[i], different = value, true end
  end
  return different
end

local function draw(arc, left, kind, fraction, low, flash, value, time, restricted)
  layout(arc, left)
  local n = get("segmentCount")
  local color = get(kind .. "Color") or get("shieldColor")
  local gradient = get(kind .. "Grad") and get(kind .. "GradColor") or color
  if kind == "shadow" and not get("ownColor") then
    color, gradient = shadow, shadow
  end
  local limit = math.ceil(n * fraction)
  local seen = arc.seen
  local up, almostGone
  if restricted then
    opaqueLayout(arc)
    local threshold = math.max(1, get("minShield"))
    local reading = restricted.reading
    local fresh = changed(seen.gates, arc.points, threshold, restricted.capacity, reading) or not reading
    if fresh then setGate(arc.gate, threshold, restricted.restrictedTotal) end
    arc.gate:Show()
    if arc.textFrame:GetParent() ~= arc.clip then arc.textFrame:SetParent(arc.clip) end
    for i = 1, fresh and n or 0 do
      setGate(arc.opaque[i].bar, math.floor((i - 1) * restricted.capacity / n) + 1, restricted.restrictedTotal)
    end
    up = gateIsOpen(arc.gate)
    local aboveQuarter = gateIsOpen(arc.opaque[math.ceil(n / 4) + 1].bar)
    if aboveQuarter ~= nil then almostGone = not aboveQuarter end
    if almostGone ~= nil then low = restricted.canWarn and almostGone end
  elseif arc.gate then
    if arc.textFrame:GetParent() ~= arc.frame then arc.textFrame:SetParent(arc.frame) end
    arc.gate:Hide()
  end
  local pulse = low and kind == "if" and 0.8 + 0.2 * math.cos(GetTime() * 8) or 1
  local repaint = changed(seen.segments, arc.points, kind, limit, low, flash, color, gradient, pulse, restricted and true)
  for i = 1, repaint and n or 0 do
    local segment = arc.segments[i]
    local t = (i - 1) / (n - 1)
    local override = flash and white or (low and (kind == "if" or i <= math.ceil(n / 4)) and warning)
    local r, g, b
    if override then
      r, g, b = unpack(override)
    else
      r, g, b = color[1] + (gradient[1] - color[1]) * t,
        color[2] + (gradient[2] - color[2]) * t, color[3] + (gradient[3] - color[3]) * t
    end
    if restricted then
      local item = arc.opaque[i]
      item.texture:SetVertexColor(r, g, b, 1)
      segment:Hide()
    else
      segment:SetVertexColor(r, g, b, kind == "mana" and 0.78 or pulse)
      segment:SetShown(i <= limit)
    end
  end
  local opaque = restricted and get("showNumber") and true or false
  local number = changed(seen.number, opaque, value, opaque and restricted.reading) or (opaque and not restricted.reading)
  if number and opaque then
    local format = (C_StringUtil and C_StringUtil.TruncateWhenZero) or AbbreviateNumbers
    if format then arc.number:SetText(format(restricted.restrictedTotal))
    else arc.number:SetText(restricted.restrictedTotal) end
  elseif number then
    arc.number:SetText(value or "")
  end
  local seconds = time and math.ceil(time)
  local below, red = (opaque or value) and true or false, time and get("redSeconds") and time <= 5 or false
  if changed(seen.time, seconds, below, red) then
    local countdown = seconds and (seconds >= 60 and ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
      or ("%ds"):format(seconds))
    arc.time:ClearAllPoints()
    if below then
      arc.time:SetPoint("TOP", arc.number, "BOTTOM", 0, -3)
    else
      arc.time:SetPoint("TOP", arc.number, "TOP")
    end
    arc.time:SetText(countdown or "")
    if red then arc.time:SetTextColor(unpack(warning)) else arc.time:SetTextColor(1, 1, 1) end
  end
  arc.frame:Show()
  return up, almostGone
end

function SB.Render(view)
  if not view then
    if secondary then secondary.frame:Hide() end
    if main then
      main.frame:Hide()
      if main.ws then main.ws:SetText("") end
    end
    return
  end
  local unlock = get("ifUnlock")
  local inner, mana = view.inner, view.mana
  local showInner = inner and get("showIF") and (not get("ifCombatOnly") or view.inCombat)
  if not main and not (view.amount or view.restricted or mana or view.ws or showInner or unlock) then return end
  main = main or makeArc()
  secondary = secondary or makeArc(true)
  secondary.frame:EnableMouse(unlock)

  local up, low
  if view.amount or view.restricted then
    local kind = view.kind
    if kind ~= "ice" and kind ~= "fire" and kind ~= "frost" and kind ~= "shadow" then kind = "shield" end
    view.canWarn = get("warnLow") and kind ~= "ice" and kind ~= "fire" and kind ~= "frost"
    up, low = draw(main, false, kind, view.fraction, view.low and view.canWarn, get("flashHit") and view.flash,
      get("showNumber") and view.amount and math.floor(view.amount + 0.5), get("showTime") and view.time,
      view.restricted and view)
  elseif mana then
    draw(main, false, "mana", mana.fraction, false, get("flashHit") and view.flash, nil, get("showTime") and mana.time)
  else
    main.frame:Hide()
  end
  if mana and (view.amount or view.restricted) and not unlock then
    draw(secondary, true, "mana", mana.fraction, false, get("flashHit") and view.flash, nil, get("showTime") and mana.time)
  elseif showInner or unlock then
    local maximum = get("innerMax")
    local charges = (inner and inner.charges) or maximum
    local low = not unlock and inner.low and get("ifWarn")
    draw(secondary, true, "if", unlock and 1 or math.min(1, charges / maximum), low, inner and inner.flash and get("flashIF"),
      get("ifShowCharges") and charges, inner and get("ifShowTime") and inner.time <= 60 and inner.time)
  else
    secondary.frame:Hide()
  end

  if not main.ws then
    main.ws = UIParent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    main.ws:SetPoint("CENTER", UIParent, "CENTER", 61, -4)
    main.ws:SetTextColor(1, 0.72, 0.32)
  end
  main.ws:SetText(view.ws and get("wsTimer") and L["Weakened Soul  %ds"]:format(math.ceil(view.ws)) or "")
  return up, low
end

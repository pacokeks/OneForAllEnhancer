local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL.Get("enhancedMinimapCollector")) then return end
local L = FLT.L or setmetatable({}, { __index = function(_, k) return k end }) -- (tests without Locales)
local UI = FLT.UI
local unpack = unpack or table.unpack

-- Quality of Life "Collect minimap buttons": the minimap buttons of other addons
-- move into one bar that opens from a free floating "1" button. The button is
-- not tied to the minimap and can be dragged anywhere. Switching it off puts
-- every button back where it was. Blizzard's own minimap elements (tracking,
-- mail, calendar, zoom ...) and map pins are left alone.
-- Setting: QoL "mmCollect"; position: OneForAllDB.qol.mmCollectPos.

local collector, bar, viewport, canvas, grip, marker
local visible, columns, vertical, maxScroll = {}, 1, false, 0
local drag, sizing
local collected = {}   -- frame -> saved state while it sits in the bar
local hooked = {}      -- frames that already have our OnShow/OnHide hooks
local PER_ROW = 8
local SLOT = 34
local PAD = 6      -- left / right
local PADY = 4     -- top / bottom: one row is exactly as high as the 42 px button
local SCALE = 0.9  -- button and bar 10 % smaller than designed (user 16.10.)

-- the real methods, taken from a plain frame (collected buttons get no-op
-- SetPoint/ClearAllPoints so their own addon cannot pull them back)
local probe = CreateFrame("Frame")
local realSetPoint, realClearAllPoints = probe.SetPoint, probe.ClearAllPoints
-- also parent, strata and level (6.2.11-beta23, Discord chezzo 17.11.: WIM's own button calls SetParent(Minimap),
-- SetFrameStrata and SetFrameLevel in its UpdatePosition - on start and on every drag - and left the bar)
local realSetParent, realSetStrata, realSetLevel = probe.SetParent, probe.SetFrameStrata, probe.SetFrameLevel
local function noop() end

-- names of Blizzard minimap parts and of map pins, never collected
local SKIP_PREFIX = {
  "MiniMap", "Minimap", "GameTimeFrame", "TimeManager", "QueueStatus", "GarrisonLandingPage",
  "ExpansionLandingPage", "LFGMinimap", "BattlefieldMinimap", "AddonCompartment", "HelpOpenWeb",
  "FeedbackUIButton", "OneForAll",
}
-- "^TTMinimapButton": TomTom's waypoint pins on the minimap (6.2.5, Discord franknol 10.11.: a waypoint landed in our bar)
local SKIP_WORD = { "Pin", "Questie", "HandyNotes", "GatherMate", "TomTom", "^TTMinimapButton", "Arrow", "Ping", "Blip", "Node",
  "Icon%d+$" }

local function qol() return FLT.QoL end
local function enabled() return qol() and qol().Get("mmCollect") and true or false end
local function db()
  if type(OneForAllDB) ~= "table" then return nil end
  OneForAllDB.qol = OneForAllDB.qol or {}
  return OneForAllDB.qol
end

local function isCandidate(f)
  if not f or collected[f] or f == collector or f == bar then return false end
  if f.IsForbidden and f:IsForbidden() then return false end
  local name = f.GetName and f:GetName()
  if type(name) ~= "string" or name == "" then return false end
  if name == "LibDBIcon10_OneForAll" then return false end -- our own (Minimap.lua, with Leatrix Plus)
  if name:find("^LibDBIcon10_") then return true end
  -- D4Lib buttons (MapUtils, ImproveAny ... by D4KiR): "MinimapButton_D4Lib_LibDBIcon_<name>"; they start with
  -- "Minimap" and fell through SKIP_PREFIX (user 25.10.)
  if name:find("^MinimapButton_") and name:find("LibDBIcon", 1, true) then return true end
  for _, p in ipairs(SKIP_PREFIX) do if name:sub(1, #p) == p then return false end end
  for _, w in ipairs(SKIP_WORD) do if name:find(w) then return false end end
  local clickable = (f.IsObjectType and f:IsObjectType("Button"))
    or (f.HasScript and f:HasScript("OnMouseUp") and f:GetScript("OnMouseUp"))
  if not clickable then return false end
  local w, h = f:GetWidth() or 0, f:GetHeight() or 0
  if w < 18 or w > 48 or h < 18 or h > 48 or math.abs(w - h) > 10 then return false end
  return true
end

local function sortedFrames()
  local list = {}
  local d = db()
  local ranks = {}
  for i, name in ipairs(d and d.mmCollectOrder or {}) do ranks[name] = i end
  for f in pairs(collected) do list[#list + 1] = f end
  table.sort(list, function(a, b)
    local an, bn = a:GetName(), b:GetName()
    local ai, bi = ranks[an] or math.huge, ranks[bn] or math.huge
    if ai ~= bi then return ai < bi end
    return an < bn
  end)
  return list
end

local function rememberOrder()
  local d = db()
  if not d then return end
  local order, known = d.mmCollectOrder or {}, {}
  for _, name in ipairs(order) do known[name] = true end
  for _, button in ipairs(sortedFrames()) do
    local name = button:GetName()
    if not known[name] then order[#order + 1] = name; known[name] = true end
  end
  d.mmCollectOrder = order
end

local layout, startDrag, finishDrag -- below

local function hookFrame(f)
  if hooked[f] or not f.HookScript then return end
  hooked[f] = true
  f:HookScript("OnShow", function() if collected[f] then layout() end end)
  f:HookScript("OnHide", function() if collected[f] then layout() end end)
end

local function interceptDrag(f, saved)
  saved.scripts = {}
  local function intercept(script, handler)
    if not f:HasScript(script) then return end
    local original = f:GetScript(script)
    local wrapper = function(self, ...) handler(original, self, ...) end
    saved.scripts[script] = { original = original, wrapper = wrapper }
    f:SetScript(script, wrapper)
  end
  intercept("OnMouseDown", function(original, self, button, ...)
    if button == "LeftButton" then saved.suppress = false; startDrag(self) end
    if original then original(self, button, ...) end
  end)
  intercept("OnMouseUp", function(original, self, button, ...)
    if button == "LeftButton" then
      if drag and drag.button == self then finishDrag(true) end
      if saved.suppress then return end
    end
    if original then original(self, button, ...) end
  end)
  intercept("OnClick", function(original, self, button, down, ...)
    if not original then return end
    if button == "LeftButton" then
      if saved.suppress then return end
      if down and drag and drag.button == self then drag.clickDown = original; return end
      if not down and drag and drag.button == self then finishDrag(true) end
      if saved.suppress then return end
    end
    original(self, button, down, ...)
  end)
  for _, script in ipairs({ "OnDragStart", "OnDragStop" }) do
    if f:GetScript(script) then
      intercept(script, function(original, self, button, ...)
        if button == "LeftButton" or (not button and (drag or saved.suppress)) then return end
        original(self, button, ...)
        layout()
      end)
    end
  end
end

local function collect(f)
  local s = { parent = f:GetParent(), scale = f:GetScale(), strata = f:GetFrameStrata(), level = f:GetFrameLevel(), points = {} }
  -- many buttons (LibDBIcon) fix strata and level; unfix them while they sit in the bar
  if f.IsFrameStrataFixed and f.SetFixedFrameStrata then s.fixedStrata = f:IsFrameStrataFixed(); f:SetFixedFrameStrata(false) end
  if f.IsFrameLevelFixed and f.SetFixedFrameLevel then s.fixedLevel = f:IsFrameLevelFixed(); f:SetFixedFrameLevel(false) end
  for i = 1, (f:GetNumPoints() or 0) do s.points[i] = { f:GetPoint(i) } end
  collected[f] = s
  f.SetPoint, f.ClearAllPoints = noop, noop
  f.SetParent, f.SetFrameStrata, f.SetFrameLevel = noop, noop, noop
  realSetParent(f, canvas)
  realSetStrata(f, "MEDIUM"); realSetLevel(f, math.max(bar:GetFrameLevel() + 5, f:GetFrameLevel() or 0))
  if f.SetAlpha then f:SetAlpha(1) end
  local size = math.max(f:GetWidth() or 31, f:GetHeight() or 31)
  f:SetScale(size > 0 and math.min(1, 31 / size) or 1)
  hookFrame(f)
  interceptDrag(f, s)
end

local function release(f)
  local s = collected[f]; if not s then return end
  if drag and drag.button == f then finishDrag(false) end
  collected[f] = nil
  for script, handler in pairs(s.scripts) do
    if f:GetScript(script) == handler.wrapper then f:SetScript(script, handler.original) end
  end
  f.SetPoint, f.ClearAllPoints = nil, nil
  f.SetParent, f.SetFrameStrata, f.SetFrameLevel = nil, nil, nil
  f:SetParent(s.parent or Minimap)
  f:SetScale(s.scale or 1)
  if s.strata then f:SetFrameStrata(s.strata) end
  if s.level then f:SetFrameLevel(s.level) end
  if s.fixedStrata then f:SetFixedFrameStrata(true) end
  if s.fixedLevel then f:SetFixedFrameLevel(true) end
  f:ClearAllPoints()
  for _, p in ipairs(s.points) do pcall(f.SetPoint, f, unpack(p)) end
end

local function eachCandidate(visit)
  for _, parent in pairs({ Minimap, MinimapBackdrop, MinimapCluster }) do
    if type(parent) == "table" and parent.GetChildren then
      for _, f in ipairs({ parent:GetChildren() }) do
        if isCandidate(f) then visit(f) end
      end
    end
  end
end

local function exclusions()
  local list = qol() and qol().Get("mmExcludedButtons")
  return type(list) == "table" and list or {}
end

-- The picture of a minimap button for the exclusions list, as |T...|t text.
-- Its icon is the button's .icon / .Icon, else its normal texture, else the first picture it draws on its ARTWORK
-- layer: buttons built by hand (background, icon, ring as three unnamed textures) name none of them and showed a
-- question mark. A picture that is one cell of a sheet keeps that cell (its texture coordinates).
local function usable(texture)
  return type(texture) == "number" or (type(texture) == "string" and texture ~= "" and not texture:find("[|:]"))
end
local function iconMarkup(f)
  local icon
  if f ~= true then
    icon = f.icon or f.Icon
    if type(icon) ~= "table" and type(icon) ~= "userdata" then icon = nil end
    icon = icon or (f.GetNormalTexture and f:GetNormalTexture())
    if not (icon and icon.GetTexture and usable(icon:GetTexture())) then
      icon = nil
      for _, region in ipairs({ f:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "Texture" and region:GetDrawLayer() == "ARTWORK"
          and usable(region:GetTexture()) then icon = region; break end
      end
    end
  end
  if not icon then return "|TInterface\\Icons\\INV_Misc_QuestionMark:16:16|t" end
  local texture = icon:GetTexture()
  local l, t, _, b, r = 0, 0, 0, 1, 1
  if icon.GetTexCoord then l, t, _, b, r = icon:GetTexCoord() end -- UL x, UL y, LL x, LL y, UR x
  if type(l) ~= "number" or type(r) ~= "number" or type(t) ~= "number" or type(b) ~= "number"
    or (l == 0 and r == 1 and t == 0 and b == 1) or l >= r or t >= b then
    return ("|T%s:16:16|t"):format(texture)
  end
  -- the cell as pixels of a 1024 x 1024 sheet: only the proportions count
  return ("|T%s:16:16:0:0:1024:1024:%d:%d:%d:%d|t"):format(texture, l * 1024 + 0.5, r * 1024 + 0.5, t * 1024 + 0.5, b * 1024 + 0.5)
end

function FLT.MinimapCollectorOptions()
  local excluded, names = exclusions(), {}
  for name, checked in pairs(excluded) do
    if type(name) == "string" and checked == true then names[name] = true end
  end
  for f in pairs(collected) do names[f:GetName()] = f end
  eachCandidate(function(f) names[f:GetName()] = f end)

  local options = {}
  for name, f in pairs(names) do
    local label = name:match("^LibDBIcon10_(.+)") or name:match("^MinimapButton_.*LibDBIcon_(.+)") or name
    options[#options + 1] = {
      key = name, label = ("%s %s"):format(iconMarkup(f), (label:gsub("|", "||"))),
      checked = excluded[name] == true, sortName = label:lower(),
    }
  end
  table.sort(options, function(a, b)
    if a.sortName == b.sortName then return a.key < b.key end
    return a.sortName < b.sortName
  end)
  return options
end

local function scan()
  if not enabled() or not bar then return end
  local excluded, changed = exclusions(), false
  for f in pairs(collected) do
    if excluded[f:GetName()] then release(f); changed = true end
  end
  eachCandidate(function(f)
    if not excluded[f:GetName()] then collect(f); changed = true end
  end)
  if changed then rememberOrder(); layout() end
end

local function clamp(value, lo, hi)
  return math.max(lo, math.min(hi, value))
end

function enhancer.CollectorButtonSize(value)
  return clamp(math.floor((tonumber(value) or 100) + 0.5), 25, 300)
end

-- Colour of the bar's rim (QoL "mmCollectBorderColor", {r, g, b}); the gold it always had when nothing usable is saved.
local rim
local function borderColor()
  local c = qol().Get("mmCollectBorderColor")
  if type(c) ~= "table" or type(c[1]) ~= "number" or type(c[2]) ~= "number" or type(c[3]) ~= "number" then
    return 0.95, 0.76, 0.32, 1
  end
  return c[1], c[2], c[3], type(c[4]) == "number" and c[4] or 1 -- {r, g, b, opacity}
end
-- Colour of the bar's inside (QoL "mmCollectBackColor", {r, g, b}); the dark brown it always had otherwise.
local inside
local function backColor()
  local c = qol().Get("mmCollectBackColor")
  if type(c) ~= "table" or type(c[1]) ~= "number" or type(c[2]) ~= "number" or type(c[3]) ~= "number" then
    return 0.06, 0.05, 0.04, 0.97
  end
  return c[1], c[2], c[3], type(c[4]) == "number" and c[4] or 0.97 -- {r, g, b, opacity}
end
-- The rim is a line only, with nothing behind the inside. It was a whole gold box with the dark inside drawn over
-- it, so a see-through inside showed solid gold and never the game behind the bar.
-- Without the Native UI skin both are OneForAll's rounded art (the skin squares that art; roundedArt tells it to
-- leave these pieces alone, should the two ever be used together).
-- The outline art's line is 4 of the 16 px of a corner piece (Assets/rr_ring_w, measured): 2.5 px at a 10 px
-- corner. The inside starts where that line ends, so neither shows through the other.
local RIM_CORNER, RIM_LINE = 10, 2.5
local function roundedArt(...)
  FLT._nativeSkinKeepArt = true
  local ok, piece = pcall(UI.RoundRect, ...)
  FLT._nativeSkinKeepArt = nil
  if not ok then error(piece, 0) end
  return piece
end
-- Native UI skin: the bar is Blizzard's tooltip frame - its rounded
-- border and a flat fill inside it - on one backdrop frame under the buttons. The border and the fill are tinted
-- and hidden through that backdrop's two colours, so each still has its own colour, opacity and on/off.
local nativeBox
local function nativePart(method)
  if not nativeBox then
    nativeBox = CreateFrame("Frame", nil, bar, "BackdropTemplate")
    nativeBox:SetAllPoints()
    nativeBox:SetFrameLevel(bar:GetFrameLevel())
    nativeBox:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
  end
  local part = { 1, 1, 1, 1, shown = true }
  local function apply() nativeBox[method](nativeBox, part[1], part[2], part[3], part.shown and part[4] or 0) end
  function part:SetColor(r, g, b, a) self[1], self[2], self[3], self[4] = r, g, b, a or 1; apply() end
  function part:SetShown(shown) self.shown = shown and true or false; apply() end
  return part
end
local function nativeLook() return enhancer.Skins and enhancer.Skins.IsNative() and BackdropTemplateMixin and true or false end
local function makeRim()
  if nativeLook() then return nativePart("SetBackdropBorderColor") end
  return roundedArt(bar, bar, "BACKGROUND", 0, RIM_CORNER, 0, 1, 1, 1, 1, UI.ASSET_ROOT .. "rr_ring_w")
end
local function makeInside()
  if nativeLook() then return nativePart("SetBackdropColor") end
  return roundedArt(bar, bar, "BACKGROUND", 1, RIM_CORNER - RIM_LINE, RIM_LINE, 1, 1, 1, 1)
end

-- QoL "mmCollectBorder" / "mmCollectBack": the rim and the inside can each be switched off (shown unless false)
local function applyBarParts()
  if rim then rim:SetShown(qol().Get("mmCollectBorder") ~= false) end
  if inside then inside:SetShown(qol().Get("mmCollectBack") ~= false) end
end

local function applyButtonSize()
  if not collector then return end
  local scale = enhancer.CollectorButtonSize(qol().Get("mmCollectButtonSize")) / 100
  local width, height = 34 * scale, 42 * scale
  local currentWidth, currentHeight = collector:GetSize()
  if math.abs(currentWidth - width) > 0.01 or math.abs(currentHeight - height) > 0.01 then
    collector:SetSize(width, height)
  end
end

local function slot(index)
  local perLine = vertical and PER_ROW or columns
  local col, row = (index - 1) % perLine, math.floor((index - 1) / perLine)
  if vertical then col, row = row, col end
  return PAD + (col + 0.5) * SLOT, PADY + (row + 0.5) * SLOT
end

local function scrollTo(offset)
  viewport:SetVerticalScroll(clamp(offset, 0, maxScroll))
end

layout = function()
  if not bar then return end
  visible = {}
  for _, f in ipairs(sortedFrames()) do if f:IsShown() then visible[#visible + 1] = f end end
  local n = #visible
  local dir = qol().Get("mmDir") or "auto"
  local cx, cy = collector:GetCenter()
  local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
  local d = db()
  local custom = sizing or (d and d.mmCollectSize)
  local maxWidth = math.max(2 * PAD + SLOT, sw / SCALE - 20)
  local maxHeight = math.max(2 * PADY + SLOT, sh / SCALE - 20)
  local fitColumns = math.max(1, math.floor((maxWidth - 2 * PAD) / SLOT))
  local fitRows = math.max(1, math.floor((maxHeight - 2 * PADY) / SLOT))
  local minColumns = clamp(math.ceil(n / fitRows), 1, fitColumns)
  vertical = not custom and (dir == "top" or dir == "bottom")
    and math.min(n, PER_ROW) <= fitRows and n <= fitColumns * PER_ROW
  local perLine = vertical and PER_ROW or clamp(PER_ROW, minColumns, fitColumns)
  local cols, rows = math.max(1, math.min(perLine, n)), math.max(1, math.ceil(n / perLine))
  if vertical then cols, rows = rows, cols end
  local width = n == 0 and math.min(220, maxWidth) or cols * SLOT + PAD * 2
  -- A bar sized by its grip: the width picks how many buttons go in a row, and the bar then fits its buttons
  -- exactly. It kept the dragged size, so a bar pulled wide or tall stood far larger than its buttons.
  if custom and n > 0 then
    width = clamp(custom[1], 2 * PAD + minColumns * SLOT, maxWidth)
    cols = math.min(n, math.max(1, math.floor((width - 2 * PAD) / SLOT)))
    rows = math.max(1, math.ceil(n / cols))
    width = cols * SLOT + PAD * 2
  end
  columns = cols
  local contentHeight = rows * SLOT + PADY * 2
  local height = math.min(contentHeight, maxHeight)
  bar:SetSize(width, height)
  canvas:SetSize(width, math.max(height, contentHeight))
  maxScroll = math.max(0, contentHeight - height)
  if viewport.UpdateScrollChildRect then viewport:UpdateScrollChildRect() end
  scrollTo(viewport:GetVerticalScroll())
  bar.empty:SetShown(n == 0)

  local left = dir == "left" or (dir ~= "right" and cx and cx > sw / 2)
  local down = cy and cy > sh / 2
  local side, edge = "RIGHT", "BOTTOM"
  realClearAllPoints(bar)
  if dir == "top" then
    realSetPoint(bar, "BOTTOM", collector, "TOP", 0, 4)
    edge = "TOP"
  elseif dir == "bottom" then
    realSetPoint(bar, "TOP", collector, "BOTTOM", 0, -4)
  else
    local prefix = down and "TOP" or "BOTTOM"
    side, edge = left and "LEFT" or "RIGHT", down and "BOTTOM" or "TOP"
    local anchor = left and "RIGHT" or "LEFT"
    realSetPoint(bar, prefix .. anchor, collector, prefix .. side, left and -4 or 4, 0)
  end
  grip.side, grip.edge = side, edge
  grip:ClearAllPoints()
  grip:SetPoint(edge .. side)
  for _, texture in ipairs({ grip:GetNormalTexture(), grip:GetHighlightTexture() }) do
    texture:SetTexCoord(side == "LEFT" and 1 or 0, side == "LEFT" and 0 or 1,
      edge == "TOP" and 1 or 0, edge == "TOP" and 0 or 1)
  end

  for i, f in ipairs(visible) do
    local x, y = slot(i)
    local sc = f:GetScale() or 1
    realClearAllPoints(f)
    realSetPoint(f, "CENTER", canvas, "TOPLEFT", x / sc, -y / sc)
  end
end

local function dropSlot()
  local left, top = viewport:GetLeft(), viewport:GetTop()
  if not left or not top then return end
  local x, y = GetCursorPosition()
  local scale = viewport:GetEffectiveScale()
  x, y = x / scale - left, top - y / scale
  if x < 0 or y < 0 or x >= viewport:GetWidth() or y >= viewport:GetHeight() then return end
  local col = clamp(math.floor((x - PAD) / SLOT), 0, columns - 1)
  local row = math.max(0, math.floor((y + viewport:GetVerticalScroll() - PADY) / SLOT))
  local index = vertical and (col * PER_ROW + math.min(row, PER_ROW - 1)) or (row * columns + col)
  return math.min(#visible, index + 1), y
end

local function moveButton(button, target)
  local from
  for i, f in ipairs(visible) do if f == button then from = i; break end end
  local d = db()
  if not d or not from or from == target or target < 1 then return end
  rememberOrder()
  local shown = {}
  for _, f in ipairs(visible) do shown[f:GetName()] = true end
  table.remove(visible, from)
  table.insert(visible, target, button)
  local i = 1
  for index, name in ipairs(d.mmCollectOrder) do
    if shown[name] then d.mmCollectOrder[index] = visible[i]:GetName(); i = i + 1 end
  end
  layout()
end

local function updateDragDistance()
  local x, y = GetCursorPosition()
  if math.abs(x - drag.x) > 5 or math.abs(y - drag.y) > 5 then drag.moved = true end
end

finishDrag = function(drop)
  if not drag then return end
  updateDragDistance()
  local active = drag
  drag = nil
  bar:SetScript("OnUpdate", nil)
  marker:Hide()
  local saved = collected[active.button]
  if saved then saved.suppress = active.moved end
  if active.moved then
    local index = drop and dropSlot()
    if index then moveButton(active.button, index) end
  elseif drop and active.clickDown and active.button:IsMouseOver() then
    active.clickDown(active.button, "LeftButton", true)
  end
end

startDrag = function(button)
  if sizing or not bar:IsShown() then return end
  local x, y = GetCursorPosition()
  drag = { button = button, x = x, y = y }
  bar:SetScript("OnUpdate", function(_, elapsed)
    if not button:IsShown() then finishDrag(false); return end
    if not IsMouseButtonDown("LeftButton") then finishDrag(true); return end
    updateDragDistance()
    if not drag.moved then return end
    local index, yInView = dropSlot()
    marker:SetShown(index ~= nil and index > 0)
    if not index or index == 0 then return end
    local height = viewport:GetHeight()
    if yInView < 12 then scrollTo(viewport:GetVerticalScroll() - 150 * elapsed)
    elseif yInView > height - 12 then scrollTo(viewport:GetVerticalScroll() + 150 * elapsed) end
    index = dropSlot()
    local x, y = slot(index)
    marker:ClearAllPoints()
    marker:SetPoint("CENTER", canvas, "TOPLEFT", x, -y)
  end)
end

local function savePos()
  local d = db(); if not d or not collector then return end
  local p, _, rp, x, y = collector:GetPoint(1)
  d.mmCollectPos = { p, rp, x, y, SCALE } -- offsets are in the button's scale
end

local function placeCollector()
  local d = db()
  local pos = d and d.mmCollectPos
  collector:ClearAllPoints()
  -- positions saved before 5.6.2 were taken at scale 1: same place on screen at the new scale
  local k = (pos and pos[5]) and 1 or (1 / SCALE)
  if pos and pos[1] then collector:SetPoint(pos[1], UIParent, pos[2] or pos[1], (pos[3] or 0) * k, (pos[4] or 0) * k)
  else collector:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -232, -36) end
end

local function toggleBar()
  if bar:IsShown() then bar:Hide(); return end
  scan(); layout(); scrollTo(0); bar:Show()
end

local function stopSizing()
  if not sizing then return end
  if sizing.changed then
    local d = db()
    if d then d.mmCollectSize = { bar:GetWidth(), bar:GetHeight() } end
  end
  sizing = nil
  bar:SetScript("OnUpdate", nil)
  if not grip:IsMouseOver() then grip:GetNormalTexture():SetAlpha(0) end
  layout()
end

local function startSizing(_, button)
  if button ~= "LeftButton" then return end
  finishDrag(false)
  local x, y = GetCursorPosition()
  local width, height = bar:GetSize()
  local scale = bar:GetEffectiveScale()
  local dir = qol().Get("mmDir")
  local dx = (grip.side == "LEFT" and -1 or 1) / scale
  local dy = (grip.edge == "TOP" and 1 or -1) / scale
  if dir == "top" or dir == "bottom" then dx = dx * 2 end
  sizing = { width, height }
  bar:SetScript("OnUpdate", function()
    if not IsMouseButtonDown("LeftButton") then stopSizing(); return end
    local mx, my = GetCursorPosition()
    local w, h = width + (mx - x) * dx, height + (my - y) * dy
    if math.abs(w - sizing[1]) < 1 and math.abs(h - sizing[2]) < 1 then return end
    sizing[1], sizing[2], sizing.changed = w, h, true
    layout()
  end)
end

local function create()
  if collector then return end
  collector = CreateFrame("Button", "OneForAllMinimapCollector", UIParent)
  collector:SetScale(SCALE)
  applyButtonSize()
  -- The shared logo setting still sizes the regular minimap logo.
  hooksecurefunc(collector, "SetSize", applyButtonSize)
  collector:SetFrameStrata("MEDIUM"); collector:SetFrameLevel(20)
  collector:SetMovable(true); collector:SetClampedToScreen(true)
  collector:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  collector:RegisterForDrag("LeftButton")
  -- soft round shadow around the gold ring
  -- the card logo in the chosen color (QoL "logoColor"); the picture sits in the middle 46 of 64 pixels
  local icon = collector:CreateTexture(nil, "ARTWORK"); icon:SetAllPoints()
  icon:SetTexture(FLT.LogoTexture and FLT.LogoTexture("card") or (UI.ASSET_ROOT .. "logo_card_teal")); icon:SetTexCoord(9 / 64, 55 / 64, 0, 1)
  if FLT.TintLogo then FLT.TintLogo(icon) end
  FLT.collectorIcon = icon
  local hi = collector:CreateTexture(nil, "HIGHLIGHT"); hi:SetAllPoints()
  hi:SetTexture(icon:GetTexture() or (UI.ASSET_ROOT .. "logo_card_teal")); hi:SetTexCoord(9 / 64, 55 / 64, 0, 1); hi:SetBlendMode("ADD"); hi:SetAlpha(0.3)
  if FLT.TintLogo then FLT.TintLogo(hi) end
  FLT.collectorHi = hi

  bar = CreateFrame("Frame", "OneForAllMinimapCollectorBar", UIParent)
  -- MEDIUM like LibDBIcon buttons (their strata/level may be fixed), low level so they draw on top
  bar:SetFrameStrata("MEDIUM"); bar:SetFrameLevel(2); bar:SetClampedToScreen(true); bar:EnableMouse(true); bar:Hide()
  bar:SetScale(SCALE)
  -- smooth gold rim like the ring of the OneForAll button, dark inside
  if UI.RoundRect then
    rim = makeRim() -- thin rim, gold unless QoL "mmCollectBorderColor" says otherwise
    inside = makeInside(); inside:SetColor(backColor()) -- inside, dark unless QoL "mmCollectBackColor" says otherwise
    rim:SetColor(borderColor())
    applyBarParts()
  else
    UI.FramedPanel(bar)
  end
  bar.empty = FLT.NewFS(bar, nil, "OVERLAY", "GameFontDisableSmall"); bar.empty:SetPoint("CENTER")
  bar.empty:SetText(L["No minimap buttons of other addons found."])
  bar.empty:SetPoint("LEFT", PAD, 0)
  bar.empty:SetPoint("RIGHT", -PAD, 0)

  viewport = CreateFrame("ScrollFrame", nil, bar)
  viewport:SetAllPoints()
  viewport:EnableMouseWheel(true)
  viewport:SetScript("OnMouseWheel", function(self, delta) scrollTo(self:GetVerticalScroll() - delta * SLOT) end)
  canvas = CreateFrame("Frame", nil, viewport)
  canvas:SetSize(1, 1)
  viewport:SetScrollChild(canvas)

  marker = canvas:CreateTexture(nil, "BACKGROUND")
  marker:SetSize(SLOT, SLOT)
  marker:SetColorTexture(0.95, 0.76, 0.32, 0.45)
  marker:Hide()

  grip = CreateFrame("Button", nil, bar)
  grip:SetSize(12, 12)
  grip:SetFrameLevel(bar:GetFrameLevel() + 30)
  local texture = UI.ASSET_ROOT .. "grip_resize"
  grip:SetNormalTexture(texture)
  grip:SetHighlightTexture(texture, "ADD")
  -- the grip's lines show only under the mouse and while the bar is being sized
  grip:GetNormalTexture():SetAlpha(0)
  grip:SetScript("OnMouseDown", startSizing)
  grip:SetScript("OnMouseUp", function(_, mouse) if mouse == "LeftButton" then stopSizing() end end)
  grip:SetScript("OnEnter", function(self)
    self:GetNormalTexture():SetAlpha(1)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(L["Resize window"], 1, 0.82, 0)
    GameTooltip:Show()
  end)
  grip:SetScript("OnLeave", function(self)
    if not sizing then self:GetNormalTexture():SetAlpha(0) end
    GameTooltip:Hide()
  end)
  bar:SetScript("OnHide", function() finishDrag(false); stopSizing() end)

  collector:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" then
      if IsShiftKeyDown and IsShiftKeyDown() then if FLT.CraftList then FLT.CraftList.Toggle() end -- user 24.10.
      elseif IsAltKeyDown and IsAltKeyDown() then if FLT.SkillUp and FLT.SkillUp.ToggleLastGuide then FLT.SkillUp.ToggleLastGuide() end
      elseif FLT.ToggleUI then FLT:ToggleUI() end
      return
    end
    toggleBar()
  end)
  collector:SetScript("OnDragStart", function(self) if bar:IsShown() then bar:Hide() end; self:StartMoving() end)
  collector:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); savePos() end)
  collector:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(FLT.DISPLAY_NAME or "OneForAll", 1, 0.82, 0)
    GameTooltip:AddLine(L["Left-click: Minimap buttons"], 1, 1, 1)
    GameTooltip:AddLine(L["Right-click: Open / close OneForAll"], 1, 1, 1)
    GameTooltip:AddLine(L["Shift-right-click: Crafting List"], 1, 1, 1)
    GameTooltip:AddLine(L["Alt-right-click: last Skill-Up guide"], 1, 1, 1)
    GameTooltip:AddLine(L["Drag: Move"], 0.75, 0.75, 0.75)
    GameTooltip:AddLine(L["Drag icons in the collector to reorder them."], 0.75, 0.75, 0.75)
    GameTooltip:Show()
  end)
  collector:SetScript("OnLeave", function() GameTooltip:Hide() end)
  placeCollector()
end

-- switch on / off (also called after login and when our own minimap button is made)
function FLT.MinimapCollectorRefresh()
  local own = FLT.minimapButton
  local ldbi = FLT.ldbIcon -- the LibDBIcon button for Leatrix Plus (Minimap.lua): replaces ours
  if enabled() then
    create()
    collector:Show()
    if own then own:Hide() end
    if ldbi then pcall(ldbi.Hide, ldbi, "OneForAll") end
    scan()
  else
    if bar then bar:Hide() end
    if collector then collector:Hide() end
    for _, f in ipairs(sortedFrames()) do release(f) end
    -- QoL "mmHide" (5.7.3, user 23.10., off by default): no button of ours at the minimap; OneForAll stays
    -- reachable from the game's AddOns list at the minimap and /ofa. With the collector on, its button stays.
    local show = not (qol() and qol().Get("mmHide"))
    if ldbi then
      if own then own:Hide() end
      pcall(show and ldbi.Show or ldbi.Hide, ldbi, "OneForAll")
    elseif own then own:SetShown(show) end
  end
end

-- /ofa buttons: what the collector found (for bug reports)
function FLT.PrintMinimapCollector()
  local say = FLT.Msg or print
  if not bar then say(L["Minimap button collector is off."]); return end
  say(("Collector bar: strata %s, level %d, shown %s"):format(bar:GetFrameStrata(), bar:GetFrameLevel(), tostring(bar:IsShown())))
  for _, f in ipairs(sortedFrames()) do
    local p, _, _, x, y = f:GetPoint(1)
    say(("  %s: shown %s, alpha %.2f, strata %s, level %d, scale %.2f, point %s %.0f %.0f, parent ok %s"):format(
      f:GetName() or "?", tostring(f:IsShown()), f:GetAlpha() or 0, f:GetFrameStrata() or "?", f:GetFrameLevel() or 0,
      f:GetScale() or 0, tostring(p), x or 0, y or 0, tostring(f:GetParent() == canvas)))
  end
end

function FLT.ResetMinimapCollector()
  local d = db(); if d then d.mmCollectPos = nil end
  if collector then placeCollector(); if bar:IsShown() then layout() end end
end

-- buttons of other addons appear at different times after login: look again a few times
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("DISPLAY_SIZE_CHANGED")
local pending = false
local function onEventSafe(_, event)
  if event == "PLAYER_LOGIN" then
    if C_Timer and C_Timer.After then
      C_Timer.After(1, FLT.MinimapCollectorRefresh)
      C_Timer.After(5, scan)
      C_Timer.After(15, scan)
    else
      FLT.MinimapCollectorRefresh()
    end
  elseif event == "DISPLAY_SIZE_CHANGED" then
    if bar and bar:IsShown() then layout() end
  elseif event == "ADDON_LOADED" and enabled() and collector and not pending and C_Timer and C_Timer.After then
    pending = true
    C_Timer.After(2, function() pending = false; scan() end)
  end
end
ev:SetScript("OnEvent", function(...) FLT.SafeCall("OneForAllEnhancer.Collector", onEventSafe, ...) end)

if FLT.QoL and FLT.QoL.On then
  FLT.QoL.On("mmCollect", FLT.MinimapCollectorRefresh); FLT.QoL.On("mmHide", FLT.MinimapCollectorRefresh)
  FLT.QoL.On("mmExcludedButtons", scan)
  FLT.QoL.On("mmCollectButtonSize", function()
    applyButtonSize()
    if bar and bar:IsShown() then layout() end
  end)
  FLT.QoL.On("mmDir", function() if bar and bar:IsShown() then layout() end end)
  FLT.QoL.On("mmCollectBorderColor", function() if rim then rim:SetColor(borderColor()) end end)
  FLT.QoL.On("mmCollectBackColor", function() if inside then inside:SetColor(backColor()) end end)
  FLT.QoL.On("mmCollectBorder", applyBarParts); FLT.QoL.On("mmCollectBack", applyBarParts)
end

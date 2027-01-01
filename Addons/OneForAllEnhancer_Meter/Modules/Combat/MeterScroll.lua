local _, enhancer = ...
local FLT = enhancer.OneForAll
local Meter, core = enhancer.Meter, enhancer.MeterCore
if not (FLT and FLT.QoL and Meter and core and CreateFrame) then return end
local Q = FLT.QoL

-- Scrolls a meter window with the mouse wheel when more players are listed than fit. The window takes the wheel only
-- while it can scroll (and the chosen key is held, if one is required), so otherwise it still zooms the camera.
local KEY_NAMES = { SHIFT = "Shift", ALT = "Alt", CTRL = "Ctrl" }
-- Whether the key chosen in a setting is held, and its name.
function core.KeyHeld(setting)
  local key = Q.Get(setting)
  local name = FLT.L[KEY_NAMES[key] or KEY_NAMES.SHIFT]
  if key == "ALT" then return IsAltKeyDown(), name end
  if key == "CTRL" then return IsControlKeyDown(), name end
  return IsShiftKeyDown(), name
end

local function ready()
  return not Q.Get("meterScrollModifier") or core.KeyHeld("meterScrollKey")
end

-- Draws the tooltip again if it belongs to one of the window's rows.
local function redrawTooltip(win)
  for _, bar in ipairs(win.rows) do
    if bar.data and GameTooltip:IsOwned(bar) then
      GameTooltip:ClearLines()
      return core.ShowRowTooltip(bar)
    end
  end
end

local function updateWheel(win)
  local on = (win.maxScroll or 0) > 0 and ready() and true or false
  if on == win.wheel then return end
  win.wheel = on
  win.frame:EnableMouseWheel(on)
end

-- The number of rows scrolled past, for `count` rows of which `fit` are visible. Another display starts at the top.
function core.Scroll(win, view, count, fit)
  if win.view ~= view then win.view, win.scroll = view, 0 end
  win.maxScroll = Q.Get("meterScroll") and fit > 0 and math.max(0, count - fit) or 0
  win.scroll = math.min(win.scroll, win.maxScroll)
  updateWheel(win)
  return win.scroll
end

function core.BuildScroll(win)
  win.scroll, win.wheel = 0, false
  win.frame:EnableMouseWheel(false)
  win.frame:SetScript("OnMouseWheel", function(_, delta)
    win.scroll = math.max(0, win.scroll - delta)
    win:Refresh()
    redrawTooltip(win)
  end)
end

local keys = CreateFrame("Frame")
keys:RegisterEvent("MODIFIER_STATE_CHANGED")
local function modifiersChanged(self)
  self:SetScript("OnUpdate", nil)
  for _, win in pairs(core.windows) do
    updateWheel(win)
    if Q.Get("meterTargets") then redrawTooltip(win) end -- the key may add the enemies hit
  end
end
keys:SetScript("OnEvent", function(self)
  -- The key queries can still report the previous state during the event.
  self:SetScript("OnUpdate", modifiersChanged)
end)
for _, key in ipairs({ "meterScroll", "meterScrollModifier", "meterScrollKey" }) do
  Q.On(key, function() Meter.Refresh() end)
end

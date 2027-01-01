-- Settings page of the damage meter sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings, Meter = enhancer.Settings, enhancer.Meter
if not (FLT and Settings and Meter and Meter.SetEnabled) then return end

local Q, L, UI = FLT.QoL, FLT.L, FLT.UI
local function N(text) return text end -- texts passed on to page:row

local KEYS = { { key = "SHIFT", label = N"Shift" }, { key = "ALT", label = N"Alt" }, { key = "CTRL", label = N"Ctrl" } }

local function button(holder, label, width, onClick, anchor)
  local b = UI.GoldButton(holder, L[label], width, 22, nil, 11)
  if anchor then b:SetPoint("RIGHT", anchor, "LEFT", -8, 0) else b:SetPoint("RIGHT", -10, 0) end
  b:SetScript("OnClick", onClick)
  return b
end

-- A row with a colour swatch for a saved { r, g, b } setting.
local function colourSwatch(page, label, description, key, default)
  local holder = page:row(label, description, nil, not description and N"Your personal highlight overrides class colors on your own bar. Click the swatch to change it." or nil)
  page:swatch(holder, function()
    local c = Q.Get(key)
    if type(c) ~= "table" then c = default end
    return { c[1], c[2], c[3], 1 }
  end, function(colour) Q.Set(key, colour); Meter.ApplyLook() end)
end

-- The "DamageMeter (Enh.)" tab.
function Settings.pages.meter(page)
  page:heading("DamageMeter")
  page:option("meterCompare","Compare players","Right-click two damage or healing rows after combat.")
  local function enabled() return Q.Get("meterEnabled") end
  page:checkbox("DamageMeter", "A small damage and healing meter.", nil, enabled, function(value)
    Meter.SetEnabled(value)
    page.refreshLayout()
  end)
  local finishTracker = page:collapsible(Meter.CanTrack)
  page:option("meterKickTracker", "Integrate KickTracker",
    "Adds KickTracker to the display menu. Both windows share counts and reset together.")
  page:option("meterKickTrackerSkipConfirm", "Clear integrated KickTracker without confirmation",
    "Clears shared KickTracker counts immediately from the meter’s KickTracker display.")
  finishTracker()
  local finish = page:collapsible(enabled)

  page:heading("Meter windows")
  page:checkbox("Lock all meter windows", "Hover a window for its own lock button, the resize grips and Ungroup.", nil,
    Meter.AllLocked, Meter.SetAllLocked)
  page:checkbox("Show first names only", "Shows \"Anna\" instead of \"Anna Smith\".", nil,
    function() return Q.Get("meterFirstName") end, function(value) Q.Set("meterFirstName", value); Meter.Refresh() end)
  page:checkbox("Keep meter windows on screen", "Windows and their groups stop at the edge of the game window.", nil,
    function() return Q.Get("meterClampToScreen") end, function(value) Q.Set("meterClampToScreen", value); Meter.ApplyLook() end)
  -- collapsible blocks follow each other; the builder cannot nest them
  local function toggle(label, description, key, tip)
    page:checkbox(label, description, nil, function() return Q.Get(key) end,
      function(value) Q.Set(key, value); page.refreshLayout() end, tip)
  end
  toggle(N"Scroll with the mouse wheel", N"When more players are listed than the window shows.", "meterScroll",
    N"The wheel only scrolls while the mouse is over a window with more players. Otherwise it zooms the camera as usual.")
  finish()
  local function scrolls() return enabled() and Q.Get("meterScroll") end
  finish = page:collapsible(scrolls)
  toggle(N"Scroll only with a key held", N"Without the key, the mouse wheel zooms the camera.", "meterScrollModifier")
  finish()
  finish = page:collapsible(function() return scrolls() and Q.Get("meterScrollModifier") end)
  page:picker(page:row(N"Scroll key", N"Hold this key to scroll."), 110, KEYS, "meterScrollKey")
  finish()
  finish = page:collapsible(enabled)
  toggle(N"Enemies hit in the tooltip", N"Hold a key over a player in Damage or DPS.", "meterTargets",
    N"Lists the enemies the player damaged and how much each one took. Only outside combat, because WoW hides these details during a fight.")
  finish()
  finish = page:collapsible(function() return enabled() and Q.Get("meterTargets") end)
  page:picker(page:row(N"Key for the enemies hit", N"Hold this key while the tooltip is open."), 110, KEYS, "meterTargetsKey")
  finish()
  finish = page:collapsible(enabled)
  local speed = page:row("Update interval", "Seconds between updates.", nil, "Lower values update the numbers more often in combat. Out of combat, the windows update when something changes, otherwise about every two seconds. Threat has its own interval.")
  page:slider(speed, 0.2, 3, function() return Q.Get("meterUpdateSpeed") or 0.5 end,
    function(value) Q.Set("meterUpdateSpeed", value) end, 0.1)
  local opacity = page:row("Background opacity", "0 is see-through; higher values give a grey background.")
  page:slider(opacity, 0, 100, function() return Q.Get("meterBgAlpha") or 0 end,
    function(value) Q.Set("meterBgAlpha", value); Meter.ApplyLook() end, 5)
  colourSwatch(page, N"Background colour", N"Colour of the window background.", "meterBgColor", { 0.094, 0.094, 0.094 })
  page:heading("Meter displays")
  for _, mode in ipairs(Meter.MODES) do
    page:checkbox(mode.label, N"Shows this display in the windows' display menu.", nil,
      function() return Meter.Shown(mode.key) end, function(value) Meter.SetShown(mode.key, value) end)
  end
  page:heading("Meter text")
  local rowSize = page:row("Player font size", "Text size of the names and numbers in each row.")
  page:slider(rowSize, 8, 24, function() return Q.Get("meterRowFontSize") or 14 end,
    function(value) Q.Set("meterRowFontSize", value); Meter.ApplyLook() end)
  colourSwatch(page, N"Player text colour", N"Colour of the names and numbers in each row.", "meterRowColor", { 1, 1, 1 })
  local titleSize = page:row("Title font size", "Text size of the display name and the fight timer.")
  page:slider(titleSize, 8, 24, function() return Q.Get("meterTitleFontSize") or 12 end,
    function(value) Q.Set("meterTitleFontSize", value); Meter.ApplyLook() end)
  colourSwatch(page, N"Title text colour", N"Colour of the display name and the fight timer.", "meterTitleColor", { 1, 1, 1 })
  local windows = page:row("Meter windows", "Use a window's icons to change its display or segment. Drag a window next to another one to attach it.")
  button(windows, "Add window", 110, function() Meter.AddWindow() end)

  page:heading("Meter resets")
  page:option("meterSkipConfirm", "Reset meter without confirmation",
    "Resets all meter data immediately, including Details.")
  page:option("meterResetLogout", "Reset on logout", "Clears all meter data when you log out.")
  page:option("meterResetLogin", "Reset on login", "Clears all meter data when you log in.")
  page:option("meterResetReload", "Reset on reload", "Clears all meter data after a /reload.")
  page:option("meterResetDungeon", "Reset on entering a new dungeon",
    "Only when the dungeon or raid differs from the last one: dying and running back in keeps the numbers.")
  local now = page:row("Reset meter", "Clears all meter data. This also clears Details.")
  button(now, "Reset meter", 110, function() Meter.ConfirmReset() end)
  if Meter.MODE.threat then
    page:heading("Threat")
    local speed = page:row("Threat update interval", "Seconds between updates.", nil, "Lower values refresh threat more often while the threat window is visible in combat. 0.2 seconds means five updates per second.")
    page:slider(speed, 0.2, 3, function() return Q.Get("meterThreatSpeed") or 1 end,
      function(value) Q.Set("meterThreatSpeed", value) end, 0.2)
    page:option("meterThreatFocus", "Prefer focus over target", nil, nil, "Tracks threat against your focus while it exists. Clear focus to follow your target again.")
    page:option("meterThreatAbsolute", "Absolute threat", "Rank by amount and compare with the tank.")
    page:option("meterThreatPull", "Show aggro thresholds", nil, nil, "Absolute mode shows melee and ranged limits at 110% and 130%. Relative mode can show how much threat you have left before pulling.")
    page:option("meterThreatPets", "Show party pets", nil, nil, "Includes party pets in the threat list. Raid pets are excluded.")
    page:option("meterThreatSubgroup", "Only my raid subgroup", nil, nil, "Filters the raid list to your numbered group. It has no effect in a normal party.")
    page:option("meterThreatGouge", "Gouge mode", "Show the off-tank threshold on bosses that disable the tank.")
    page:option("meterThreatSound", "High threat warning", "Play a sound at 90% threat unless you are tanking.")
    page:option("meterThreatClasses", "Use class colors for threat", nil, nil, "Your personal highlight overrides class colors on your own bar. Click the swatch to change it.")
    page:option("meterThreatHighlight", "Highlight my threat bar", nil, nil, "Your personal highlight overrides class colors on your own bar. Click the swatch to change it.")
    colourSwatch(page, N"My threat color", nil, "meterThreatColor", { 1, 1, 1 })
  end
  finish()
end

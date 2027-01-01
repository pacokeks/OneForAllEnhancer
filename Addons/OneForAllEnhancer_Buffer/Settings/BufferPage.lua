local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL

-- The "Buffer (Enh.)" tab: the on/off switch, then (collapsed while off) the general options, the template
-- and a button for the buff window (Modules/Buffer/BufferListView.lua). Paladin blessings and auras are set in the assignment window.
local function dropdown(holder, width)
  local picker = FLT.SkinBlizz(CreateFrame("DropdownButton", nil, holder, "WowStyle1DropdownTemplate"))
  picker:SetSize(width, 22)
  picker:SetPoint("RIGHT", -10, 0)
  return picker
end

-- An own key besides the wheel: click the button, then press the key (with Shift, Ctrl or Alt if you like).
-- Escape cancels, right-click clears.
local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true }
local function keyRow(page)
  local holder = page:row("Own key", "Casts like the mouse wheel. Click and press a key; right-click clears it.")
  local button = UI.GoldButton(holder, "", 120, 22, nil, 11)
  button:SetPoint("RIGHT", -10, 0)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  local function show()
    local key = Q.Get("bufferKey")
    button:SetText((key and key ~= "") and key or L["None"])
  end
  local function stop()
    button:EnableKeyboard(false)
    button:SetScript("OnKeyDown", nil)
    show()
  end
  button:SetScript("OnClick", function(self, mouse)
    if mouse == "RightButton" then Q.Set("bufferKey", ""); stop(); return end
    self:SetText(L["Press a key..."])
    self:EnableKeyboard(true)
    self:SetScript("OnKeyDown", function(_, key)
      if MODIFIERS[key] then return end
      if key ~= "ESCAPE" then
        local prefix = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
          .. (IsShiftKeyDown() and "SHIFT-" or "")
        Q.Set("bufferKey", prefix .. key)
      end
      stop()
    end)
  end)
  button:SetScript("OnHide", stop)
  page:addRefresher(show)
end

function Settings.pages.buffer(page)
  local B, PA = enhancer.Buffer, enhancer.PaladinAssign
  page:heading("Buffer")
  page:row("Works with SmartBuff and PallyPower", "Paladin blessings and auras are synced with players who use SmartBuff or PallyPower.")
  page:checkbox("Enable Buffer", "Turning the mouse wheel out of combat casts the next missing buff. When nothing is missing, the wheel zooms as usual.", nil,
    function() return Q.Get("buffer") end, function(value)
      Q.Set("buffer", value)
      page.refreshLayout()
    end)
  local finish = page:collapsible(function() return Q.Get("buffer") end)
  if not B then finish(); return end

  page:heading("General")
  page:option("bufferReadyCheck", "Missing buffs", "Show template buffs, food and flasks at the ready check. Unknown if out of range.")
  page:option("bufferWheelUp", "Mouse wheel up", "Scrolling up casts the next missing buff.")
  page:option("bufferWheelDown", "Mouse wheel down", "Scrolling down casts the next missing buff.")
  keyRow(page)
  page:option("bufferSkipCities", "Don't buff in cities", "Also in inns and other rest areas.")
  page:option("bufferSleepingBag", "But buff in a sleeping bag", "A sleeping bag also counts as a rest area.", 16)
  page:option("bufferSleepMounted", "Sleep while mounted", "No buffs and no reminder while you ride, and the mouse wheel zooms as usual.")
  page:option("bufferTarget", "Buff your target first", "A friendly player you target is buffed before your group.")
  page:option("bufferGroupOnly", "Buff group only", "Players outside your group are not buffed, even when you target them.")
  page:option("bufferSaveReagents", "Save reagents", "Party buffs with a reagent only when two or more need them.")
  page:option("bufferOwnGroupFirst", "Own group first", "Buff your raid subgroup before other groups and outside targets.")
  if select(2, UnitClass("player")) == "PRIEST" then
    local size = page:row("Prayer in groups from", "Players per party or raid subgroup, including you.", nil, "At the selected group size, Prayer of Fortitude overrides Save reagents even if only one buff is missing. Uses candles.")
    page:slider(size, 2, 5,
      function() return Q.Get("bufferPrayerSize") end, function(value) Q.Set("bufferPrayerSize", value) end)
  end
  local rebuff = page:row("Rebuff time", "Seconds left on a buff before it is cast again.")
  page:slider(rebuff, 0, 600,
    function() return Q.Get("bufferRebuffTime") end, function(value) Q.Set("bufferRebuffTime", value) end, 5)
  page:heading("Reminder")
  page:option("bufferReminder", "Reminder in the middle of the screen", "Every 5 seconds shows who needs which buff.")
  page:option("bufferIgnoreMana", "Show buffs even when low on mana", "Shows missing buffs even when you do not have enough mana to cast them.")
  page:option("bufferReminderSound", "Play a sound with the reminder", "Plays a sound while someone is missing a buff.")
  local soundEvery = page:row("Sound interval", "Seconds between two sounds.")
  page:slider(soundEvery, 5, 300,
    function() return Q.Get("bufferSoundEvery") end, function(value) Q.Set("bufferSoundEvery", value) end, 5)
  local soundMax = page:row("Sound limit", "Plays at most this many times until everyone is buffed. 0 = no limit.")
  page:slider(soundMax, 0, 10,
    function() return Q.Get("bufferSoundMax") end, function(value) Q.Set("bufferSoundMax", value) end)
  local moveRow = page:row("Reminder position", "Unlock the reminder and drag it where you want it.")
  local move = UI.GoldButton(moveRow, L["Move"], 90, 22, nil, 11)
  move:SetPoint("RIGHT", -10, 0)
  move:SetScript("OnClick", function(self) self:SetText(B.MoveReminder() and L["Lock"] or L["Move"]) end)
  if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("SmartBuff") then
    page:row("Another buff addon is active", "It also uses the mouse wheel. Turn one of them off.")
  end

  page:heading("Template")
  page:option("bufferAutoTemplate", "Switch template automatically", "Solo, party or raid, depending on your group and your role in it.")
  local templateRow = page:row("Template", "The buffs below belong to this template.")
  local picker = dropdown(templateRow, 150)
  local function showTemplate()
    for _, template in ipairs(B.TEMPLATES) do
      if template.key == Q.Get("bufferTemplate") then picker:OverrideText(L[template.label]) end
    end
  end
  picker:SetupMenu(function(_, menu)
    for _, template in ipairs(B.TEMPLATES) do
      menu:CreateRadio(L[template.label], function(key) return Q.Get("bufferTemplate") == key end, function(key)
        Q.Set("bufferTemplate", key)
        for _, refresh in ipairs(page.refreshers) do refresh() end
      end, template.key)
    end
  end)
  page:addRefresher(showTemplate)

  if PA and PA.Active() then
    page:heading("Paladin")
    local holder = page:row("Blessing assignment", "Choose a blessing for each class and your aura. Synced with the other paladins in your group.")
    local open = UI.GoldButton(holder, L["Open"], 90, 22, nil, 11)
    open:SetPoint("RIGHT", -10, 0)
    open:SetScript("OnClick", function() if PA.Toggle then PA.Toggle() end end)
    page:option("bufferPaladinAutoOpen", "Open when joining a group", "Opens the blessing assignment when you join a group.")
    page:option("bufferPallyPower", "Sync with PallyPower", "Paladins with PallyPower see your blessings and can change them, and you theirs, if they allow it.")
  end

  page:heading("Buffs")
  local listRow = page:row("Buffs", "Choose which buffs are cast and on whom.")
  local edit = UI.GoldButton(listRow, L["Edit"], 90, 22, nil, 11)
  edit:SetPoint("RIGHT", -10, 0)
  edit:SetScript("OnClick", function() if B.ToggleList then B.ToggleList() end end)
  page:macro("Buffer OFAE", "/buffer", "Spell_Holy_WordFortitude")
  page:opacity("bufferBgAlpha")
  finish()
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL
local SB = enhancer.ShieldBoard
local function N(s) return s end -- marks a text that is translated where it is shown

-- The "ShieldBoard (Enh.)" tab. Its rows collapse (page:collapsible) when ShieldBoard is off.
local help = {
  minShield = N"Hides small remaining absorbs below this amount. Lower it if shields disappear too soon.",
  flashHit = N"The affected arc flashes for a quarter of a second when the event occurs.",
  warnLow = N"Warns at a quarter of the shield remaining. Ice Barrier, Fire Ward and Frost Ward skip this visual warning.",
  showNumber = N"Amount and duration are independent. Enable the timer to see the last five seconds in red.",
  numSize = N"Adjusts the number on the main arc. Positive offsets move it right or up.",
  mainScale = N"100 uses the original arc size. Each arc has its own scale.",
  curveAngle = N"Curve reaches a full circle at 150. Rotation turns the arc in degrees without changing its span.",
  segmentCount = N"The segments follow the chosen direction. More segments give finer steps along the same arc.",
  mainX = N"Positive offsets move the main arc right or up. Negative offsets move it left or down.",
  wsTimer = N"Shows how many seconds of Weakened Soul remain, separately from the shield duration.",
  showIF = N"The secondary arc tracks Inner Fire charges. The combat filter hides it outside combat. Time appears only in the final minute.",
  ifWarn = N"Triggers at or below the selected charge count. The sound alert has its own switch.",
  ifUnlock = N"Shows a full secondary arc for positioning. Drag it into place and lock it again to resume tracking.",
  ifDebug = N"Writes diagnostic messages to chat. Turn off after testing to avoid repeated messages in combat.",
  fixRemoveAura = N"Checks auras again after 0.1 seconds. Try this if a removed shield stays visible.",
}
help.flashIF = help.flashHit
help.showTime = help.showNumber
help.redSeconds = help.showNumber
help.numX = help.numSize
help.numY = help.numSize
help.ifScale = help.mainScale
help.rotationOffset = help.curveAngle
help.direction = help.segmentCount
help.mainY = help.mainX
help.ifCombatOnly = help.showIF
help.ifShowCharges = help.showIF
help.ifChargesSize = help.showIF
help.ifShowTime = help.showIF
help.ifWarnAt = help.ifWarn
help.debugEnabled = help.ifDebug

function Settings.pages.shieldboard(page)
  local function toggle(key, label, tip)
    page:checkbox(label, nil, nil, function() return SB.Get(key) end,
      function(value) SB.Set(key, value) end, tip or help[key])
  end
  local function edit(key, label, minimum, maximum, step, description)
    local holder = page:row(label, description, nil, help[key])
    if minimum then
      page:slider(holder, minimum, maximum, function() return SB.Get(key) end, function(value) SB.Set(key, value) end, step)
      return
    end
    local field = FLT.SkinBlizz(CreateFrame("EditBox", nil, holder, "InputBoxTemplate"))
    field:SetSize(165, 22)
    field:SetPoint("RIGHT", -10, 0)
    field:SetAutoFocus(false)
    field:SetMaxLetters(200)
    local function refresh() field:SetText(tostring(SB.Get(key))) end
    field:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    field:SetScript("OnEscapePressed", function(self) refresh(); self:ClearFocus() end)
    field:SetScript("OnEditFocusLost", function(self)
      local value = self:GetText()
      if value ~= SB.Get(key) then SB.Set(key, value) end
      refresh()
    end)
    page:addRefresher(refresh)
  end
  local function chooseColor(key, label)
    local holder = page:row(label, nil, nil, "Click the swatch to choose a color. Gradient colors apply only when the corresponding gradient is enabled.")
    local button = UI.GoldButton(holder, "", 50, 22, nil, 11)
    page:shareHelp(holder, button)
    button:SetPoint("RIGHT", -10, 0)
    local swatch = button:CreateTexture(nil, "OVERLAY")
    swatch:SetSize(30, 12)
    swatch:SetPoint("CENTER")
    local function refresh() swatch:SetColorTexture(unpack(SB.Get(key))) end
    button:SetScript("OnClick", function()
      UI.PickColor(SB.Get(key), function(r, g, b)
        SB.Set(key, { r, g, b })
        refresh()
      end)
    end)
    page:addRefresher(refresh)
  end
  page:heading("ShieldBoard")
  page:checkbox("Enable ShieldBoard", "Show absorb shields and class timers near the center of the screen.", nil,
    function() return Q.Get("shieldBoard") end, function(value)
      SB.SetEnabled(value)
      page.refreshLayout()
    end)
  local finish = page:collapsible(function() return Q.Get("shieldBoard") end)
  for _, group in ipairs(SB.options) do
    page:heading(group[1])
    for i = 2, #group do
      local key, label, value, minimum, maximum, step = unpack(group[i])
      if type(value) == "boolean" then
        toggle(key, label)
      else
        local hint = minimum and (L["Range"] .. " " .. minimum .. "–" .. maximum)
          or L["SharedMedia name or font file path."]
        edit(key, label, minimum, maximum, step or 1, hint)
      end
    end
  end
  page:heading("Colors and gradients")
  toggle("ownColor", N"Use the configured shield color", N"Uses the regular shield color for Shadow Ward instead of its default purple.")
  for _, color in ipairs(SB.colors) do
    local key, label = color[1], L[color[2]]
    chooseColor(key .. "Color", label .. " " .. L["color"])
    toggle(key .. "Grad", label .. " " .. L["gradient"], N"Blends this arc’s base color with its gradient color. Choose both using the adjacent swatches.")
    chooseColor(key .. "GradColor", label .. " " .. L["gradient color"])
  end
  page:heading("Sound alerts")
  for _, alert in ipairs(SB.alerts) do
    local key = alert[1]
    toggle(key, alert[2], N"Plays the sound selected below when this event occurs. Use Preview to check it before combat.")
    local holder = page:row("Sound", nil, nil, "Choose a sound for this alert, then click Preview to hear it.")
    local preview = UI.GoldButton(holder, L["Preview"], 68, 22, nil, 11)
    page:shareHelp(holder, preview)
    preview:SetPoint("RIGHT", -10, 0)
    preview:SetScript("OnClick", function() SB.Preview(key) end)
    local picker = FLT.SkinBlizz(CreateFrame("DropdownButton", nil, holder, "WowStyle1DropdownTemplate"))
    picker:SetSize(152, 22)
    picker:SetPoint("RIGHT", preview, "LEFT", -6, 0)
    local function refresh()
      local sound = SB.sounds[SB.Get(key .. "Sound")]
      picker:OverrideText(L[(sound or SB.sounds[alert[3]])[1]])
    end
    picker:SetupMenu(function(_, menu)
      menu:SetScrollMode(240)
      for index, sound in ipairs(SB.sounds) do
        menu:CreateRadio(L[sound[1]], function(id) return SB.Get(key .. "Sound") == id end, function(id)
          SB.Set(key .. "Sound", id)
          refresh()
          if SB.Get(key) then SB.Preview(key) end
        end, index)
      end
    end)
    page:addRefresher(refresh)
    edit(key .. "Custom", N"Custom sound", nil, nil, nil, L["SharedMedia name, sound file path, or sound kit ID."])
  end
  finish()
end

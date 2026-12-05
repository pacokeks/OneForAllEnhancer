local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL
local SB = enhancer.ShieldBoard
local function N(s) return s end -- marks a text that is translated where it is shown

-- ShieldBoard options. Its rows live in their own frame so they can collapse
-- when ShieldBoard is off; page.refreshLayout resizes the page accordingly.
function Settings.ShieldBoardSection(page)
  local function toggle(key, label, description)
    page:checkbox(label, description, nil, function() return SB.Get(key) end,
      function(value) SB.Set(key, value) end)
  end
  local function edit(key, label, minimum, maximum, step, description)
    local holder = page:row(label, description)
    local field = FLT.SkinBlizz(CreateFrame("EditBox", nil, holder, "InputBoxTemplate"))
    field:SetSize(minimum and 65 or 165, 22)
    field:SetPoint("RIGHT", -10, 0)
    field:SetAutoFocus(false)
    field:SetMaxLetters(minimum and 6 or 200)
    local function refresh() field:SetText(tostring(SB.Get(key))) end
    field:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    field:SetScript("OnEscapePressed", function(self) refresh(); self:ClearFocus() end)
    field:SetScript("OnEditFocusLost", function(self)
      local value = self:GetText()
      if minimum then
        value = tonumber(value)
        if value then
          value = math.max(minimum, math.min(maximum, math.floor(value / step + 0.5) * step))
        end
      end
      if value ~= nil and value ~= SB.Get(key) then SB.Set(key, value) end
      refresh()
    end)
    page:addRefresher(refresh)
  end
  local function chooseColor(key, label)
    local holder = page:row(label)
    local button = UI.GoldButton(holder, "", 50, 22, nil, 11)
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
  local shieldTop = -page.y
  local shieldSettings = CreateFrame("Frame", nil, page.content)
  shieldSettings:SetPoint("TOPLEFT", 16, page.y)
  shieldSettings:SetPoint("TOPRIGHT", 0, page.y)
  page.rowParent, page.y = shieldSettings, 0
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
  toggle("ownColor", N"Use the configured shield color")
  for _, color in ipairs(SB.colors) do
    local key, label = color[1], L[color[2]]
    chooseColor(key .. "Color", label .. " " .. L["color"])
    toggle(key .. "Grad", label .. " " .. L["gradient"])
    chooseColor(key .. "GradColor", label .. " " .. L["gradient color"])
  end
  page:heading("Sound alerts")
  for _, alert in ipairs(SB.alerts) do
    local key = alert[1]
    toggle(key, alert[2])
    local holder = page:row("Sound")
    local preview = UI.GoldButton(holder, L["Preview"], 68, 22, nil, 11)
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
  page:row("Based on ShieldBoard by Billie Jeanne and nanShield.")
  local shieldHeight = -page.y
  shieldSettings:SetHeight(shieldHeight)
  -- Rows added after ShieldBoard live in a frame of their own that hangs under ShieldBoard's rows, or under its
  -- checkbox while ShieldBoard is off. ShieldBoard is the last section today, so it stays empty.
  local tail = CreateFrame("Frame", nil, page.content)
  tail:SetHeight(1)
  page.rowParent, page.y = tail, 0
  page.refreshLayout = function()
    local enabled = Q.Get("shieldBoard") and true or false
    shieldSettings:SetShown(enabled)
    local top = shieldTop + (enabled and shieldHeight or 0)
    tail:ClearAllPoints()
    tail:SetPoint("TOPLEFT", 0, -top); tail:SetPoint("TOPRIGHT", 0, -top)
    page:resize(top - page.y + 8) -- page.y: how far the rows after ShieldBoard run down
  end
end

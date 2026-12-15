-- Settings page of the Will to Survive sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local W, Settings = enhancer.WillToSurvive, enhancer.Settings
if not (FLT and W and W.Start and W.ToggleEditor and Settings) then return end

local Q, L, UI = FLT.QoL, FLT.L, FLT.UI
local function N(text) return text end
local modifiers = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true }

local function dropdown(page, label, key, values, description)
  local holder = page:row(label, description)
  local button = UI.GoldButton(holder, "", 148, 22, nil, 11)
  button:SetPoint("RIGHT", -10, 0)
  local arrow = button:CreateTexture(nil, "OVERLAY") -- the dropdown arrow, as on the other pickers
  arrow:SetSize(14, 14)
  arrow:SetPoint("RIGHT", -8, 0)
  FLT.SetTex(arrow, UI.ASSET_ROOT .. "chevron")
  arrow:SetTexCoord(0, 0.5, 0, 1)
  local choices, labels = {}, {}
  for _, value in ipairs(values) do
    labels[value[1]] = L[value[2]]
    choices[#choices + 1] = { key = value[1], label = labels[value[1]] }
  end
  local function refresh() button:SetLabel(labels[Q.Get(key)] or choices[1].label) end
  button:SetScript("OnClick", function(self)
    UI.OpenDropDown(self, choices, Q.Get(key), function(value) Q.Set(key, value); refresh() end, 150)
  end)
  page:addRefresher(refresh)
end

-- The "Will to Survive (Enh.)" tab.
function Settings.pages.survival(page)
  page:heading("Will to Survive")
  local function enabled() return Q.Get("willToSurvive") end
  page:checkbox("Will to Survive", "Use a key or action-bar macro for your emergency abilities and consumables.", nil,
    enabled, function(value) Q.Set("willToSurvive", value); page.refreshLayout() end)
  local finish = page:collapsible(enabled)
  local editorRow = page:row("Survival steps", "Choose and reorder spells, potions, and healthstones.")
  local edit = UI.GoldButton(editorRow, L["Edit"], 110, 22, nil, 11)
  edit:SetPoint("RIGHT", -10, 0)
  edit:SetScript("OnClick", W.ToggleEditor)

  local keyRow = page:row("Survival key", "Click and press a key. Right-click clears it. Shift is reserved for consumables.")
  local key = UI.GoldButton(keyRow, "", 130, 22, nil, 11)
  key:SetPoint("RIGHT", -10, 0)
  key:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  local capture
  local function refreshKey()
    local value = W.Character().key
    key:SetLabel(capture and L["Press a key..."] or value and value ~= "" and value or L["None"])
  end
  local function stop()
    capture = nil
    key:EnableKeyboard(false)
    key:SetScript("OnKeyDown", nil)
    refreshKey()
  end
  key:SetScript("OnHide", stop)
  key:SetScript("OnClick", function(self, mouse)
    if InCombatLockdown() then stop(); return end
    if mouse == "RightButton" then W.SetKey(""); stop(); return end
    capture = true
    refreshKey()
    self:EnableKeyboard(true)
    self:SetScript("OnKeyDown", function(_, input)
      if modifiers[input] then return end
      if input ~= "ESCAPE" and not IsShiftKeyDown() then
        local prefix = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
        W.SetKey(prefix .. input)
      end
      stop()
    end)
  end)

  local macro = page:row("Survival macro", "Place this macro on your action bar for another way to activate it.")
  local place = UI.GoldButton(macro, L["Put macro on cursor"], 158, 22, nil, 11)
  place:SetPoint("RIGHT", -10, 0)
  place:SetScript("OnClick", W.PlaceMacro)
  local status = page:row("Survival action status", "Shows a problem with the key or the macro, if there is one.")
  local detail = FLT.NewFS(status, nil, "OVERLAY", "GameFontHighlightSmall")
  detail:SetPoint("RIGHT", -10, 0)
  local function refresh()
    refreshKey()
    detail:SetText(W.ActionStatus() or "")
  end
  W.RefreshSettings = refresh
  page:addRefresher(refresh)
  dropdown(page, N"Shift action", "willToSurviveShift", {
    {"off", N"Off"}, {"stone", N"Healthstone"}, {"potion", N"Potion"}, {"both", N"Both"},
  }, N"While you hold Shift, the key uses only these.")
  dropdown(page, N"Discolored healing potions", "willToSurviveDiscolored", {
    {"off", N"Off"}, {"before", N"Before regular potions"}, {"after", N"After regular potions"},
  }, N"Whether discolored healing potions are used, and in which order.")
  page:option("willToSurviveBanner", "Show survival activation banner", "Shows a short banner when you press the key or macro.")
  page:option("willToSurviveNotices", "Show confirmed survival actions", "Lists what was really used, with the number left or the cooldown.")
  finish()
end

W.Start()

-- Settings page of the Will to Survive sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local W, Settings = enhancer.WillToSurvive, enhancer.Settings
if not (FLT and W and W.Start and W.ToggleEditor and Settings) then return end

local Q, L, UI = FLT.QoL, FLT.L, FLT.UI
local function N(text) return text end
local modifiers = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true }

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
  local shiftRow = page:row("Shift action", "While you hold Shift, the key uses only these.")
  page:picker(shiftRow, 148, {
    { key = "off", label = N"Off" }, { key = "stone", label = N"Healthstone" }, { key = "potion", label = N"Potion" },
    { key = "both", label = N"Both" },
  }, "willToSurviveShift", 150)
  local discoloredRow = page:row("Discolored healing potions", "Whether discolored healing potions are used, and in which order.")
  page:picker(discoloredRow, 148, {
    { key = "off", label = N"Off" }, { key = "before", label = N"Before regular potions" },
    { key = "after", label = N"After regular potions" },
  }, "willToSurviveDiscolored", 150)
  page:option("willToSurviveBanner", "Show survival activation banner", "Shows a short banner when you press the key or macro.")
  page:option("willToSurviveNotices", "Show confirmed survival actions", "Lists what was really used, with the number left or the cooldown.")
  finish()
end

W.Start()

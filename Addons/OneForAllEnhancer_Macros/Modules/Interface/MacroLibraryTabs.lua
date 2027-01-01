local _, enhancer = ...
local M = enhancer.MacroLibrary
local V = M and M.View
if not (V and M.Burst and M.Transfer) then return end
local FLT = enhancer.OneForAll
local UI, L = FLT.UI, FLT.L
local function N(s) return s end

-- Burst macro: tick cooldowns at the left, read the finished macro at the right.
local function buildBurst(page)
  local B, checks = M.Burst, {}
  local scope = "character"
  V.Text(page, "GameFontHighlight", 0, 0, 700):SetText(L["Tick what the macro should use. It contains one line per choice and never picks spells by itself."])
  V.Text(page, "GameFontNormal", 0, -40):SetText(L["Cooldowns and trinkets"])
  V.Text(page, "GameFontNormal", 350, -40):SetText(L["Finishing spell"])
  V.Picker(page, 260, 350, -60, function()
    local list = { { key = false, label = L["None"] } }
    for _, id in ipairs(M.Burst.Finishers()) do list[#list + 1] = { key = id, label = M.SpellName(id) } end
    return list
  end, function() return B.Finish() or false end, function(id) B.SetFinish(id); V.Refresh() end)
  local code = CreateFrame("Frame", nil, page)
  code:SetPoint("TOPLEFT", 350, -96)
  code:SetSize(370, 150)
  UI.FramedPanel(code)
  local body = V.Text(code, nil, 10, -9, 350)
  body:SetTextColor(1, 0.82, 0.35)
  local size = V.Text(page, "GameFontDisableSmall", 350, -252)
  V.Text(page, nil, 350, -272, 370):SetText(L["Spells that share the global cooldown need another key press each."])
  V.Picker(page, 200, 350, -310, V.ScopeOptions, function() return scope end, function(key) scope = key end)
  local create = V.Button(page, L["Create macro"], 170, 350, -344,
    L["Adds the macro to the game's macro list. It asks before it replaces another macro of the same name."], function()
      local text = B.Body()
      if text then
        V.Write(B.NAME, function(replace) return M.Write(B.NAME, text, scope == "character", replace) end)
      end
    end)
  local pickup = V.Button(page, L["Put on cursor"], 170, 528, -344,
    L["Puts the finished macro on your cursor: drop it on an action bar."], function() M.Pickup(B.NAME, B.Body()) end)

  local function check(index)
    if checks[index] then return checks[index] end
    local button = FLT.SkinBlizz(CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate"))
    button:SetSize(24, 24)
    button:SetPoint("TOPLEFT", 0, -62 - (index - 1) * 30)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(22, 22)
    button.icon:SetPoint("LEFT", 44, 0)
    button.label = FLT.NewFS(button, nil, "OVERLAY", "GameFontHighlight")
    button.label:SetPoint("LEFT", 74, 0)
    button:SetScript("OnClick", function(self) B.Toggle(self.key); V.Refresh() end)
    checks[index] = button
    return button
  end
  return function()
    local options = B.Options()
    for index = 1, math.max(#options, #checks) do
      local button, key = check(index), options[index]
      button:SetShown(key ~= nil)
      button.key = key
      if key then
        button:SetChecked(B.IsOn(key))
        button.icon:SetTexture(type(key) == "number" and M.SpellIcon(key) or "Interface\\Icons\\INV_Jewelry_Talisman_07")
        button.label:SetText(key == "trinket1" and L["Upper trinket"] or key == "trinket2" and L["Lower trinket"] or M.SpellName(key))
      end
    end
    local text = B.Body()
    body:SetText(text or L["Nothing ticked yet."])
    size:SetText(L["Macro: %d / 255 bytes"]:format(text and #text or 0))
    local same = text and select(2, M.Find(B.NAME, text))
    create:SetEnabled(text ~= nil and not InCombatLockdown())
    pickup:SetEnabled(same == true and not InCombatLockdown())
  end
end

-- Character macros: save them here, load them on another character.
local SETS = 10 -- rows on the page; shortcut: more saved characters are not listed, add a scroll frame when needed
local function buildTransfer(page)
  local T, rows = M.Transfer, {}
  V.Text(page, "GameFontHighlight", 0, 0, 700):SetText(
    L["1. Log in to the character that has the macros and save them.|n2. Log in to the other character and load them. Macros with a name that already exists stay unchanged."])
  local save = V.Button(page, L["Save this character's macros"], 280, 0, -56,
    L["Remembers the character-specific macros. Saving again replaces the earlier copy."], function()
      V.Say(L["%d macros saved."]:format(T.Save()), true)
      V.Refresh()
    end)
  local slots = V.Text(page, "GameFontDisableSmall", 292, -62)
  V.Text(page, "GameFontNormal", 0, -100):SetText(L["Saved characters"])
  local none = V.Text(page, "GameFontDisable", 0, -126)
  none:SetText(L["Nothing saved yet."])
  local function row(index)
    if rows[index] then return rows[index] end
    local line = CreateFrame("Frame", nil, page)
    line:SetSize(700, 30)
    line:SetPoint("TOPLEFT", 0, -122 - (index - 1) * 32)
    UI.CardRow(line)
    line.label = FLT.NewFS(line, nil, "OVERLAY", "GameFontHighlight")
    line.label:SetPoint("LEFT", 10, 0)
    line.delete = V.Button(line, DELETE or "Delete", 100, 592, -3, nil, function()
      UI.Confirm(L["Delete the saved macros of %s?"]:format(line.set.name), function() T.Delete(line.set.key); V.Refresh() end)
    end)
    line.load = V.Button(line, L["Load on this character"], 200, 384, -3, nil, function()
      local key=line.set.key
    T.Preview(key,function()
      local created, skipped = T.Load(key)
      if created then V.Say(L["%d macros created, %d skipped."]:format(created, skipped), true)
      else V.Say(L[M.REASONS[skipped]]) end
      V.Refresh()
    end)
    end)
    rows[index] = line
    return line
  end
  return function()
    local sets = T.List()
    none:SetShown(#sets == 0)
    slots:SetText(V.SlotText())
    for index = 1, SETS do
      local set = sets[index]
      if set or rows[index] then
        local line = row(index)
        line.set = set
        line:SetShown(set ~= nil)
        if set then
          line.label:SetText(set.name .. "  -  " .. L["%d macros"]:format(set.count))
          line.load:SetEnabled(not set.own and not InCombatLockdown())
        end
      end
    end
  end
end

V.tabs[2] = { label = N"Burst macro", build = buildBurst }
V.tabs[3] = { label = N"Transfer character macros", build = buildTransfer }
M.View = nil

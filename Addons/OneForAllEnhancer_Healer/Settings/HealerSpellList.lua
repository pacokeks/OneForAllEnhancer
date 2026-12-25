local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.UI and FLT.UI.GoldButton and FLT.UI.FramedPanel and H and H.ListToggle) then return end
local Q, L, UI = FLT.QoL, FLT.L, FLT.UI

-- A settings row for a spell list (always / never show a buff or debuff): type a spell ID or name and add it, or pick
-- one of the auras on your target and yourself; the picker also removes entries.

local MAX_LINES = 20

local function spellInfo(id)
  local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(id)
  if info then return info.name, info.iconID, info.spellID end
  if GetSpellInfo then
    local name, _, icon, _, _, _, spellID = GetSpellInfo(id)
    return name, icon, spellID
  end
end

-- the spell ID for typed text: a number as it is, a name only when the game knows it
local function resolve(text)
  text = (text or ""):match("^%s*(.-)%s*$")
  if text == "" then return nil end
  if tonumber(text) then return tonumber(text) end
  local _, _, id = spellInfo(text)
  return id
end

local function label(id)
  local name, icon = spellInfo(id)
  local shown = (name or "?") .. " (" .. id .. ")"
  return icon and ("|T" .. icon .. ":14:14|t " .. shown) or shown
end

-- Auras on the target and the player (out of combat; in combat the game hides them from addons).
local function currentAuras(helpful)
  local list, seen = {}, {}
  local auras = C_UnitAuras
  if not (auras and auras.GetAuraDataByIndex) then return list end
  if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() ~= false then return list end
  for _, unit in ipairs({ "target", "player" }) do
    if UnitExists(unit) then
      for index = 1, 40 do
        local aura = auras.GetAuraDataByIndex(unit, index, helpful and "HELPFUL" or "HARMFUL")
        if not aura then break end
        local id = aura.spellId
        if id and not seen[id] then seen[id] = true; list[#list + 1] = id end
      end
    end
  end
  return list
end

local function picker(row, key, helpful, content, refresh)
  local dismiss = CreateFrame("Button", nil, row)
  dismiss:SetAllPoints(UIParent)
  dismiss:RegisterForClicks("AnyUp")
  dismiss:Hide()
  local menu = CreateFrame("Frame", nil, row)
  menu:EnableMouse(true)
  UI.FramedPanel(menu)
  menu:Hide()
  local note = FLT.NewFS(menu, nil, "OVERLAY", "GameFontDisableSmall")
  note:SetPoint("TOPLEFT", 10, -8)
  note:SetPoint("TOPRIGHT", -10, -8)
  note:SetJustifyH("LEFT")
  local lines = {}
  local function close() menu:Hide(); dismiss:Hide() end
  dismiss:SetScript("OnClick", close)
  row:HookScript("OnHide", close)
  local fill
  local function line(index)
    if lines[index] then return lines[index] end
    local entry = UI.GoldButton(menu, "", 300, 22, nil, 11)
    local check = entry:CreateTexture(nil, "OVERLAY")
    check:SetSize(14, 14)
    check:SetPoint("LEFT", 6, 0)
    check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    entry.check = check
    entry:SetScript("OnClick", function(self)
      Q.Set(key, H.ListToggle(Q.Get(key), self.id, nil, helpful))
      refresh()
      fill()
    end)
    lines[index] = entry
    return entry
  end
  fill = function()
    local shown, used = {}, {}
    for _, entry in ipairs(H.ListEntries(Q.Get(key), nil, helpful)) do
      local key = helpful and entry.id and H.BuffRanks(entry.id) or entry.id
      if key and not used[key] then used[key] = true; shown[#shown + 1] = { id = entry.id, on = true } end
    end
    local current = currentAuras(helpful)
    for _, id in ipairs(current) do
      local key = helpful and H.BuffRanks(id) or id
      if not used[key] then used[key] = true; shown[#shown + 1] = { id = id, on = false } end
    end
    local text = L["Click to add or remove. Auras come from your target and yourself."]
    if #current == 0 then
      text = InCombatLockdown() and L["In combat the game hides auras; pick them after the fight."]
        or (helpful and L["No buffs on your target or yourself right now."] or L["No debuffs on your target or yourself right now."])
    end
    note:SetText(text)
    local count = math.min(#shown, MAX_LINES)
    for index = 1, count do
      local entry = line(index)
      entry.id = shown[index].id
      entry:SetLabel(label(shown[index].id))
      entry.check:SetShown(shown[index].on)
      entry:ClearAllPoints()
      entry:SetPoint("TOPLEFT", 6, -26 - (index - 1) * 24)
      entry:Show()
    end
    for index = count + 1, #lines do lines[index]:Hide() end
    menu:SetSize(312, 32 + count * 24)
  end
  return function(anchor)
    if menu:IsShown() then close(); return end
    local level = math.max(row:GetFrameLevel(), content():GetFrameLevel())
    dismiss:SetFrameLevel(level + 10)
    menu:SetFrameLevel(level + 20)
    menu:ClearAllPoints()
    menu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
    fill()
    dismiss:Show()
    menu:Show()
  end
end

-- One list row; `content` returns the window (for the menu's frame level).
function H.SpellListRow(page, key, title, tip, helpful, content)
  local row = page:row(title, nil, nil, tip)
  row.title:ClearAllPoints() -- title above, the list's contents below it
  row.title:SetPoint("TOPLEFT", 60, -3)
  local pick = UI.GoldButton(row, L["Pick"], 64, 22, nil, 11)
  pick:SetPoint("RIGHT", -10, 0)
  local add = UI.GoldButton(row, L["Add"], 64, 22, nil, 11)
  add:SetPoint("RIGHT", pick, "LEFT", -6, 0)
  local box = FLT.SkinBlizz(CreateFrame("EditBox", nil, row, "InputBoxTemplate"))
  box:SetSize(130, 20)
  box:SetPoint("RIGHT", add, "LEFT", -10, 0)
  box:SetAutoFocus(false)
  for _, control in ipairs({ pick, add, box }) do page:shareHelp(row, control) end
  row.subtitle:SetPoint("RIGHT", box, "LEFT", -10, 0)
  row.subtitle:SetWordWrap(false)
  row.subtitle:SetJustifyH("LEFT")
  local function refresh()
    local names = {}
    for _, entry in ipairs(H.ListEntries(Q.Get(key), nil, helpful)) do names[#names + 1] = spellInfo(entry.id or entry.word) or entry.word end
    row.subtitle:SetTextColor(0.6, 0.6, 0.6)
    row.subtitle:SetText(#names > 0 and table.concat(names, ", ") or L["Empty"])
  end
  local function addTyped()
    local id = resolve(box:GetText())
    if not id then
      row.subtitle:SetTextColor(1, 0.3, 0.3)
      row.subtitle:SetText(L["Spell not found: enter its ID or use Pick."])
      return
    end
    local old = Q.Get(key)
    local updated = H.ListToggle(old, id, nil, helpful, true)
    if updated ~= old then Q.Set(key, updated) end
    box:SetText("")
    box:ClearFocus()
    refresh()
  end
  add:SetScript("OnClick", addTyped)
  box:SetScript("OnEnterPressed", addTyped)
  box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
  local open = picker(row, key, helpful, content, refresh)
  pick:SetScript("OnClick", function() open(pick) end)
  page:addRefresher(refresh)
end

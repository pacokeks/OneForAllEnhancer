local _, enhancer = ...
local FLT, B = enhancer.OneForAll, enhancer.Buffer
if not (FLT and FLT.UI and B and B.SaveCustom and enhancer.PopupDropdown) then return end
local UI, L = FLT.UI, FLT.L
local dialog, original, template, done, aura, spell, mode, suggested
local modes = {
  { key = 1, label = L["Reminder only"] },
  { key = 2, label = L["Item"] },
  { key = 3, label = L["Self-cast spell"] },
}

local function label(parent, x, y, width)
  local text = FLT.NewFS(parent, nil, "OVERLAY", "GameFontHighlightSmall")
  text:SetPoint("TOPLEFT", x, -y)
  text:SetWidth(width)
  text:SetJustifyH("LEFT")
  return text
end

local function field(x, y, width)
  local box = FLT.SkinBlizz(CreateFrame("EditBox", nil, dialog, "InputBoxTemplate"))
  box:SetPoint("TOPLEFT", x, -y)
  box:SetSize(width, 22)
  box:SetAutoFocus(false)
  box:SetScript("OnEnterPressed", box.ClearFocus)
  box:SetScript("OnEscapePressed", box.ClearFocus)
  return box
end

local function tooltip(row)
  GameTooltip:SetOwner(row, "ANCHOR_CURSOR")
  GameTooltip:SetSpellByID(row.id)
  GameTooltip:Show()
end

local function picker(x, choose)
  local search = field(x + 4, 116, 225)
  local scroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, dialog, "UIPanelScrollFrameTemplate"))
  scroll:SetSize(212, 192)
  scroll:SetPoint("TOPLEFT", x, -145)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(212, 1)
  scroll:SetScrollChild(child)
  UI.AutoHideScrollBar(scroll)
  local rows, values = {}, {}
  local function render()
    local query, list = search:GetText():lower(), {}
    for id, data in pairs(values) do
      if data.name and (data.name:lower():find(query, 1, true) or tostring(id):find(query, 1, true)) then
        list[#list + 1] = id
      end
    end
    table.sort(list, function(a, b) return values[a].name < values[b].name end)
    for i, id in ipairs(list) do
      local row, data = rows[i], values[id]
      if not row then
        row = CreateFrame("Button", nil, child)
        rows[i] = row
        row:SetSize(210, 24)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * 24)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
        row.icon:SetPoint("LEFT")
        row.text = label(row, 23, 6, 141)
        row.text:SetWordWrap(false)
        row.time = label(row, 166, 6, 44)
        row:SetScript("OnClick", function(self) choose(self.id, values[self.id]) end)
        row:SetScript("OnEnter", tooltip)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
      end
      row.id = id
      row.icon:SetTexture(data.icon)
      row.text:SetText(data.name)
      local left = (data.expirationTime or 0) - GetTime()
      row.time:SetText(left > 0 and SecondsToTime(left, true, false, 1) or "")
      row:Show()
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    child:SetHeight(math.max(1, #list * 24))
  end
  search:SetScript("OnTextChanged", function() scroll:SetVerticalScroll(0); render() end)
  return {
    show = function(on) scroll:SetShown(on); search:SetShown(on) end,
    fill = function(data, keepSearch)
      values = data
      if not keepSearch then search:SetText(""); scroll:SetVerticalScroll(0) end
      render()
    end,
  }
end

local function refresh()
  local d = dialog
  d.mode:SetLabel(modes[mode].label)
  d.spells.show(mode == 3)
  d.source:SetText(mode == 3 and L["Search"] or L["Drop an item or enter its ID"])
  d.item:SetShown(mode ~= 3)
  d.drop:SetShown(mode ~= 3)
  d.warning:SetShown(mode == 2)
  local valid, name = true, nil
  if mode == 2 then
    local id = tonumber(d.item:GetText())
    local useID, useName
    name, useID, useName = B.CustomItem(id)
    valid = name ~= nil
    if not aura or suggested then
      aura = useID and d.buffs[useID]
      if not aura and useName then
        for _, buff in pairs(d.buffs) do if buff.name == useName then aura = buff; break end end
      end
      suggested = aura ~= nil
    end
    d.icon:SetTexture(valid and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or nil)
  elseif mode == 3 then
    name = spell and d.known[spell]
    valid = name ~= nil
  end
  d.icon:SetShown(mode == 2)
  d.selection:SetText(aura and aura.name or L["Select an active buff"])
  d.link:SetText(name or (mode == 2 and L["Enter a usable item ID."] or ""))
  local duplicate = false
  for _, other in ipairs(B.Settings().custom or {}) do
    if aura and other ~= original and other[1] == aura.spellId then duplicate = true end
  end
  d.error:SetText(duplicate and L["Already in your buff list."] or "")
  d.save:SetEnabled(valid and aura ~= nil and not duplicate)
end

local function updateBuffs(keepSearch)
  local ok, buffs = pcall(B.PlayerBuffs)
  dialog.buffs = ok and buffs or {}
  dialog.auras.fill(dialog.buffs, keepSearch)
end

local function create(parent)
  local d = CreateFrame("Frame", "OFAEnhancerBufferCustom", parent)
  dialog = d
  d:SetAllPoints(parent)
  d:SetFrameLevel(parent:GetFrameLevel() + 40)
  d:EnableMouse(true)
  d:EnableMouseWheel(true)
  local bg = d:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.04, 0.04, 0.05, 1)
  UI.FramedPanel(d)
  UI.CloseButton(d, function() d:Hide() end):SetPoint("TOPRIGHT", -10, -10)
  table.insert(UISpecialFrames, "OFAEnhancerBufferCustom")
  label(d, 24, 21, 240):SetText(L["Active buff"])
  d.selection = label(d, 24, 51, 246)
  d.search = label(d, 24, 95, 220)
  d.search:SetText(L["Search"])
  d.auras = picker(24, function(_, data) aura, suggested = data, false; refresh() end)
  label(d, 305, 21, 220):SetText(L["Reapply using"])
  d.mode = enhancer.PopupDropdown(d, 240, modes, function() return mode end,
    function(key) mode = key; refresh() end, function() return d end, L["Choose a reminder, an item or a spell to reapply the selected buff. Check the item before saving, as Buffer may consume it."])
  d.mode:SetPoint("TOPLEFT", 305, -46)
  d.source = label(d, 305, 95, 260)
  d.spells = picker(305, function(id) spell = id; refresh() end)
  d.item = field(310, 116, 186)
  d.item:SetNumeric(true)
  d.item:SetMaxLetters(10)
  d.icon = d:CreateTexture(nil, "ARTWORK")
  d.icon:SetPoint("TOPLEFT", 510, -110)
  d.icon:SetSize(32, 32)
  local drop = CreateFrame("Button", nil, d)
  drop:SetAllPoints(d.icon)
  local function receive()
    local kind, id = GetCursorInfo()
    if kind ~= "item" or not id then return end
    ClearCursor()
    d.item:SetText(tostring(id))
    mode = 2
    refresh()
  end
  d.item:SetScript("OnReceiveDrag", receive)
  d.item:SetScript("OnMouseUp", function() if GetCursorInfo() == "item" then receive() end end)
  drop:SetScript("OnReceiveDrag", receive)
  drop:SetScript("OnClick", receive)
  drop:SetScript("OnEnter", function(self)
    local id = tonumber(d.item:GetText())
    if mode == 2 and B.CustomItem(id) then
      GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
      GameTooltip:SetItemByID(id)
      GameTooltip:Show()
    end
  end)
  drop:SetScript("OnLeave", function() GameTooltip:Hide() end)
  d.drop = drop
  d.item:SetScript("OnTextChanged", function(self)
    if d.loading then return end
    mode = 2
    local id = tonumber(self:GetText())
    if id and id > 0 and id <= 2147483647 and C_Item and C_Item.RequestLoadItemDataByID then
      C_Item.RequestLoadItemDataByID(id)
    end
    refresh()
  end)
  d.warning = label(d, 305, 204, 245)
  d.warning:SetTextColor(1, 0.75, 0.2)
  d.warning:SetText(L["Your Buffer wheel or key may consume this item. Check that it grants the selected buff before saving."])
  d.link = label(d, 305, 352, 255)
  d.error = label(d, 24, 352, 250)
  d.save = UI.GoldButton(d, L["Save"], 120, 24, nil, 11)
  d.save:SetPoint("BOTTOMRIGHT", -24, 20)
  enhancer.Settings.Hint(d.save, nil, L["Add or edit a custom buff. Save to keep the changes or cancel to discard them."])
  d.save:SetScript("OnClick", function()
    if not aura or (mode == 2 and not tonumber(d.item:GetText())) or (mode == 3 and not spell) then return end
    local entry = B.SaveCustom(original, aura, mode == 2 and tonumber(d.item:GetText()) or nil,
      mode == 3 and spell or nil, template)
    if entry then d:Hide(); done(entry) end
  end)
  local cancel = UI.GoldButton(d, L["Cancel"], 120, 24, nil, 11)
  cancel:SetPoint("RIGHT", d.save, "LEFT", -10, 0)
  enhancer.Settings.Hint(cancel, nil, L["Add or edit a custom buff. Save to keep the changes or cancel to discard them."])
  cancel:SetScript("OnClick", function() d:Hide() end)
  d:SetScript("OnEvent", function(_, event, id)
    if event == "UNIT_AURA" then
      updateBuffs(true)
      if not aura or suggested then refresh() end
    elseif mode == 2 and id == tonumber(d.item:GetText()) then
      refresh()
    end
  end)
  d:HookScript("OnHide", function(self) self:UnregisterAllEvents() end)
  parent:HookScript("OnHide", function() d:Hide() end)
end

function B.EditCustom(parent, entry, current, callback)
  if not dialog then create(parent) end
  local d = dialog
  original, template, done, suggested = entry, current, callback, false
  aura = entry and { spellId = entry[1], name = B.Label(entry), icon = entry.icon }
  spell = entry and entry.spell
  mode = spell and 3 or entry and entry.item and 2 or 1
  d:UnregisterAllEvents()
  d.loading = true
  d.item:SetText(entry and entry.item and tostring(entry.item) or "")
  d.loading = false
  if not entry then
    updateBuffs(false)
    d:RegisterUnitEvent("UNIT_AURA", "player")
  end
  d.auras.show(not entry)
  d.search:SetShown(not entry)
  d.known = B.CustomSpells()
  local spells = {}
  for id, name in pairs(d.known) do
    spells[id] = { name = name, icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id) }
  end
  d.spells.fill(spells)
  d:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  if entry and entry.item and C_Item and C_Item.RequestLoadItemDataByID then
    C_Item.RequestLoadItemDataByID(entry.item)
  end
  d:Show()
  refresh()
end

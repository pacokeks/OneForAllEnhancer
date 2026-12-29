local _, enhancer = ...
local FLT = enhancer.OneForAll
local B = enhancer.Buffer
if not (FLT and B and FLT.UI and FLT.UI.FramedPanel and FLT.UI.CloseButton and FLT.UI.CardRow
  and FLT.UI.AutoHideScrollBar and FLT.UI.GoldButton and enhancer.PopupDropdown) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL
local function N(s) return s end

-- The buff window: a compact list on the left (on/off, icon, name) and, for
-- selected buff, who gets it on the right. The template picker on top chooses which template is edited.
-- OneForAll draws checkboxes as switches (about 42 px wide), so icons and labels hang off the switch's right edge
-- instead of fixed offsets; COLUMN fits switch + class icon + the longest class name
local WIDTH, HEIGHT, LIST_WIDTH, ROW, COLUMN = 590, 460, 250, 24, 140
local CLASS_ICONS = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local frame, child, rows, detail, selected, template = nil, nil, {}, nil, nil, nil
local shown, reorderable, dragging, editing = {}, 0, nil, nil

local function className(class)
  return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
end
local function options(entry) return B.Options(entry, template) end
local function checkbox(parent, size)
  local box = FLT.SkinBlizz(CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate"))
  box:SetSize(size, size)
  return box
end

local query, showRemoved = "", false
local function listed()
  local list = {}
  for _, entry in ipairs(showRemoved and B.Removed() or B.List()) do
    local name = B.Label(entry)
    if name and not (enhancer.PaladinAssign and entry.aura)
        and (query == "" or name:lower():find(query, 1, true)) then
      list[#list + 1] = entry
    end
  end
  return list, showRemoved and 0 or #list
end

local function showRebuffTime(field, entry)
  local time = entry and B.GetRebuffTime(entry)
  field:SetText(time ~= nil and tostring(time) or "")
end

local function showTooltip(owner)
  local entry = owner.entry
  if dragging or not entry then return end
  GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
  if entry.custom then
    GameTooltip:SetSpellByID(entry[1])
  elseif entry.items then
    GameTooltip:SetItemByID(B.BestItem(entry) or entry.items[1])
  elseif entry.food and B.FoodItem(template) then
    GameTooltip:SetItemByID(B.FoodItem(template))
  else
    GameTooltip:SetSpellByID(B.Rank(entry) or entry[1])
  end
  GameTooltip:Show()
end

local function hideTooltip(owner)
  if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

local function attachTooltip(owner)
  owner:SetScript("OnEnter", showTooltip)
  owner:SetScript("OnLeave", hideTooltip)
  owner:SetScript("OnHide", hideTooltip)
end

-- Right side: a header, then the target checkboxes of the selected buff.
local function changed(entry)
  selected = entry
  B.RefreshList()
  if B.Refresh then B.Refresh() end
end

-- Well Fed: the food to eat, chosen from the bags or dropped in.
local function foodLabel(id)
  local icon = C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
  local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(id) or ("item:" .. id)
  return (icon and ("|T" .. icon .. ":14|t ") or "") .. name .. " (" .. B.ItemCount(id) .. ")"
end

local function makeFood()
  local food = CreateFrame("Frame", nil, detail)
  food:SetSize(280, 100)
  food:SetPoint("TOPLEFT", 12, -95)
  detail.food = food
  local label = FLT.NewFS(food, nil, "OVERLAY", "GameFontHighlightSmall")
  label:SetPoint("TOPLEFT")
  label:SetText(L["Food"])
  local function choices()
    local list = { { key = "auto", label = L["Automatic"] } }
    for _, id in ipairs(B.FoodChoices(template)) do list[#list + 1] = { key = id, label = foodLabel(id) } end
    return list
  end
  food.picker = enhancer.PopupDropdown(food, 268, choices, function() return selected and options(selected).foodItem or "auto" end,
    function(key)
      B.ChooseFood(key ~= "auto" and key or nil, template)
      changed(selected)
    end, function() return detail end,
    L["Automatic eats the best food in your bags for your class and role. A food you choose is never replaced by another one."])
  food.picker:SetPoint("TOPLEFT", 0, -16)
  food.drop = CreateFrame("Button", nil, food)
  food.drop:SetSize(32, 32)
  food.drop:SetPoint("TOPLEFT", 0, -48)
  local slot = food.drop:CreateTexture(nil, "BACKGROUND")
  slot:SetAllPoints()
  slot:SetColorTexture(0, 0, 0, 0.5)
  food.icon = food.drop:CreateTexture(nil, "ARTWORK")
  food.icon:SetAllPoints()
  food.text = FLT.NewFS(food, nil, "OVERLAY", "GameFontDisableSmall")
  food.text:SetPoint("LEFT", food.drop, "RIGHT", 8, 0)
  food.text:SetWidth(228)
  food.text:SetJustifyH("LEFT")
  local function receive()
    local kind, id = GetCursorInfo()
    if kind ~= "item" or not id then return end
    if B.AddFood(id, template) then
      ClearCursor()
      changed(selected)
    else
      food.text:SetText(L["This item is not food."])
    end
  end
  food.drop:SetScript("OnReceiveDrag", receive)
  food.drop:SetScript("OnClick", receive)
  food.drop:SetScript("OnEnter", function(self)
    local id = B.FoodItem(template)
    if not id then return end
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    GameTooltip:SetItemByID(id)
    GameTooltip:Show()
  end)
  food.drop:SetScript("OnLeave", hideTooltip)
end

local function makeDetail()
  detail = CreateFrame("Frame", nil, frame)
  detail:SetPoint("TOPLEFT", LIST_WIDTH + 30, -78)
  detail:SetPoint("BOTTOMRIGHT", -14, 48)
  UI.CardRow(detail)
  detail.icon = detail:CreateTexture(nil, "ARTWORK")
  detail.icon:SetSize(32, 32); detail.icon:SetPoint("TOPLEFT", 10, -10)
  detail.name = FLT.NewFS(detail, nil, "OVERLAY", "GameFontNormal")
  detail.name:SetPoint("LEFT", detail.icon, "RIGHT", 8, 0); detail.name:SetPoint("RIGHT", -8, 0)
  detail.name:SetJustifyH("LEFT")
  detail.header = CreateFrame("Frame", nil, detail)
  detail.header:SetPoint("TOPLEFT", detail.icon, "TOPLEFT")
  detail.header:SetPoint("BOTTOMRIGHT", detail, "TOPRIGHT", -8, -42)
  detail.header:EnableMouse(true)
  attachTooltip(detail.header)
  detail.head = FLT.NewFS(detail, nil, "OVERLAY", "GameFontDisableSmall")
  detail.head:SetPoint("TOPLEFT", 12, -52); detail.head:SetText(L["Who gets it"])
  detail.hint = FLT.NewFS(detail, nil, "OVERLAY", "GameFontDisableSmall")
  detail.hint:SetPoint("TOPLEFT", 12, -70); detail.hint:SetText(L["Only on you."])
  local timer = CreateFrame("Frame", nil, detail)
  timer:SetHeight(49)
  timer:SetPoint("BOTTOMLEFT", 12, 8)
  timer:SetPoint("BOTTOMRIGHT", -12, 8)
  detail.timer = timer
  local label = FLT.NewFS(timer, nil, "OVERLAY", "GameFontHighlightSmall")
  label:SetPoint("LEFT", 0, 10)
  label:SetText(L["Rebuff time"])
  local field = FLT.SkinBlizz(CreateFrame("EditBox", nil, timer, "InputBoxTemplate"))
  field:SetSize(55, 22)
  field:SetPoint("RIGHT", -2, 10)
  field:SetAutoFocus(false)
  enhancer.Settings.Hint(field, L["Rebuff time"], L["Seconds. Leave blank for the global setting."])
  field:SetNumeric(true)
  detail.rebuffTime = field
  local hint = FLT.NewFS(timer, nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -6)
  hint:SetText(L["Seconds. Leave blank for the global setting."])
  field:SetScript("OnEditFocusGained", function() editing = selected end)
  field:SetScript("OnEditFocusLost", function(self)
    if editing then
      local input = self:GetText()
      if input == "" then
        B.SetRebuffTime(editing, nil)
      elseif input:match("^%d+$") then
        B.SetRebuffTime(editing, tonumber(input))
      end
    end
    editing = nil
    showRebuffTime(self, selected)
  end)
  field:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  field:SetScript("OnEscapePressed", function(self)
    editing = nil
    self:ClearFocus()
  end)
  detail.custom = CreateFrame("Frame", nil, detail)
  detail.custom:SetSize(280, 100)
  detail.custom:SetPoint("TOPLEFT", 12, -105)
  detail.source = FLT.NewFS(detail.custom, nil, "OVERLAY", "GameFontHighlightSmall")
  detail.source:SetPoint("TOPLEFT")
  detail.source:SetWidth(270)
  local edit = UI.GoldButton(detail.custom, L["Edit"], 110, 22, nil, 11)
  edit:SetPoint("TOPLEFT", 0, -46)
  enhancer.Settings.Hint(edit, nil, L["Add or edit a custom buff. Save to keep the changes or cancel to discard them."])
  edit:SetScript("OnClick", function() B.EditCustom(frame, selected, template, changed) end)
  local remove = UI.GoldButton(detail.custom, L["Delete"], 150, 22, nil, 11)
  remove:SetPoint("LEFT", edit, "RIGHT", 8, 0)
  enhancer.Settings.Hint(remove, nil, L["Click twice to remove the selected custom buff from the list."])
  remove:SetScript("OnClick", function()
    if detail.confirm == selected then
      B.RemoveCustom(selected)
      changed(nil)
    else
      detail.confirm = selected
      remove:SetLabel(L["Delete buff?"])
    end
  end)
  detail.remove = remove
  if B.FoodChoices then makeFood() end
  detail.boxes = {}
  -- one checkbox with an optional class icon; read and write get the selected buff's options
  local function add(key, text, x, y, read, write, coords)
    local box = checkbox(detail, 20)
    box:SetPoint("TOPLEFT", x, y)
    local offset = 2
    if coords then
      local icon = box:CreateTexture(nil, "ARTWORK")
      icon:SetSize(14, 14); icon:SetPoint("LEFT", box, "RIGHT", 4, 0)
      icon:SetTexture(CLASS_ICONS); icon:SetTexCoord(unpack(coords))
      offset = 22
    end
    box.label = FLT.NewFS(box, nil, "OVERLAY", "GameFontHighlightSmall")
    box.label:SetPoint("LEFT", box, "RIGHT", offset, 0); box.label:SetText(text)
    box.read = read
    box:SetScript("OnClick", function(self)
      if selected then write(options(selected), self:GetChecked() and true or false) end
      B.RefreshList()
    end)
    local hint = (key == "mh" or key == "oh") and L["Choose which weapon should receive this effect. Both hands can be selected."]
      or key == "combat" and L["At the start of combat, the wheel can cast the first missing buff marked for combat once. It then returns to zooming."]
      or (key == "raidOnly" or key == "threeClass") and L["Both conditions apply when selected. The first enabled blessing that fits the class assignment and conditions wins."]
      or key == "prayer" and L["At the selected group size, Prayer of Fortitude overrides Save reagents even if only one buff is missing. Uses candles."]
      or L["Only me overrides class and role filters. Enable By role to choose individual roles."]
    enhancer.Settings.Hint(box, text, hint)
    detail.boxes[key] = box
  end
  if enhancer.PaladinAssign and enhancer.PaladinAssign.Active() then
    add("raidOnly", L[N"Only in raids"], 10, -66, function(o) return o.raidOnly end, function(o, v) o.raidOnly = v end)
    add("threeClass", L[N"At least 3 of the same class"], 10, -90, function(o) return o.threeClass end, function(o, v) o.threeClass = v end)
  end
  add("self", L[N"Only me"], 10, -66, function(o) return o.selfOnly end, function(o, v) o.selfOnly = v end)
  add("prayer", L[N"Prayer in groups"], 10 + COLUMN, -66, function(o) return o.prayer end, function(o, v) o.prayer = v end)
  for i, class in ipairs(B.CLASSES) do
    local column, line = (i - 1) % 2, math.floor((i - 1) / 2)
    add(class, className(class), 10 + column * COLUMN, -90 - line * 22,
      function(o) return o.classes[class] end, function(o, v) o.classes[class] = v end,
      CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class])
  end
  add("PET", L[N"Pets"], 10 + (#B.CLASSES % 2) * COLUMN, -90 - math.floor(#B.CLASSES / 2) * 22,
    function(o) return o.classes.PET end, function(o, v) o.classes.PET = v end)
  -- party role filter below the classes; players without a role count as damage
  local roleTop = -90 - (math.floor(#B.CLASSES / 2) + 1) * 22
  add("roleOnly", L[N"By role"], 10, roleTop, function(o) return o.roleOnly end, function(o, v) o.roleOnly = v end)
  for i, role in ipairs({ { "TANK", N"Tank" }, { "HEALER", N"Heal" }, { "DAMAGER", N"DD" } }) do
    add(role[1], L[role[2]], 10 + (i - 1) * 95, roleTop - 22,
      function(o) return o.roles[role[1]] end, function(o, v) o.roles[role[1]] = v end)
  end
  add("mh", L[N"Main hand"], 10, -66, function(o) return o.mh end, function(o, v) o.mh = v end)
  add("oh", L[N"Off hand"], 10, -88, function(o) return o.oh end, function(o, v) o.oh = v end)
  -- for every buff; placed below whatever else the buff shows (refreshDetail)
  add("combat", L[N"Buff only in fight"], 10, -92, function(o) return o.combatOnly end, function(o, v) o.combatOnly = v end)
  detail.combatTop = { group = roleTop - 48, items = -114, other = -92 }
end

local function refreshDetail()
  detail.header.entry = selected
  local field = detail.rebuffTime
  if editing and editing ~= selected then field:ClearFocus() end
  detail.timer:SetShown(selected and B.CanSetRebuffTime(selected) or false)
  if not editing then showRebuffTime(field, selected) end
  detail.custom:SetShown(selected and selected.custom or false)
  if B.FoodChoices then
    detail.food:SetShown(selected and selected.food or false)
    if selected and selected.food then
      local chosen, item = options(selected).foodItem, B.FoodItem(template)
      detail.food.picker:SetLabel(chosen and foodLabel(chosen) or L["Automatic"])
      detail.food.icon:SetTexture(item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item) or nil)
      detail.food.text:SetText(L["Drop food from your bags here if it is not in the list."])
    end
  end
  detail.confirm = nil
  detail.remove:SetLabel(L["Delete"])
  if selected and selected.custom then
    detail.source:SetText(selected.item and (B.CustomItem(selected.item) or ("item:" .. selected.item))
      or selected.spell and (B.SpellName(selected.spell) or selected.name) or L["Reminder only"])
  end
  if not selected then
    detail.icon:SetTexture(nil)
    detail.name:SetText(L["Select a buff on the left."])
    detail.head:Hide(); detail.hint:Hide()
    for _, box in pairs(detail.boxes) do box:Hide() end
    return
  end
  local assigned = enhancer.PaladinAssign and selected.bless
  local o, kind = options(selected), B.Kind(selected)
  detail.icon:SetTexture(B.Icon(selected))
  detail.name:SetText(B.Label(selected))
  local items, group = selected.items ~= nil, not assigned and kind == "group"
  detail.head:SetShown(items or group)
  detail.hint:SetShown(not (assigned or items or group))
  local combatBox = detail.boxes.combat
  combatBox:ClearAllPoints()
  combatBox:SetPoint("TOPLEFT", 10, detail.combatTop[group and "group" or items and "items" or "other"])
  for key, box in pairs(detail.boxes) do
    local hand = key == "mh" or key == "oh"
    local show
    if key == "raidOnly" or key == "threeClass" then
      show = selected.greater == true
    elseif key == "combat" then
      show = not assigned and not selected.custom and not selected.item and not selected.food
    else
      show = (items and hand) or (group and not hand and (key ~= "prayer" or selected.party))
    end
    box:SetShown(show or false)
    if show then
      box:SetChecked(box.read(o) and true or false)
      -- classes and roles don't matter while "Only me" is on, roles not while "By role" is off
      local isRole = key == "TANK" or key == "HEALER" or key == "DAMAGER"
      local idle = group and key ~= "self" and key ~= "combat" and (o.selfOnly or (isRole and not o.roleOnly))
      box:SetAlpha(idle and 0.4 or 1)
    end
  end
end

-- Dragging: the gap under the cursor (1 = above the first row, #shown + 1 = below the last).
local function gapAtCursor()
  local _, y = GetCursorPosition()
  y = y / child:GetEffectiveScale()
  local gap = math.floor(((child:GetTop() or y) - y) / ROW + 0.5) + 1
  return math.max(1, math.min(gap, reorderable + 1))
end

local function fullIndex(entry)
  for index, other in ipairs(B.List()) do if other == entry then return index end end
end

function B.DropAt(entry, gap)
  if query ~= "" or reorderable == 0 then return end
  local target = gap <= reorderable and shown[gap]
  local index = target and fullIndex(target) or (fullIndex(shown[reorderable]) + 1)
  if index > fullIndex(entry) then index = index - 1 end
  B.Move(entry, index)
  B.RefreshList()
end

local function startDrag(row)
  if query ~= "" or row.assigned then return end
  dragging = row
  hideTooltip(row)
  row:SetAlpha(0.5)
  frame.marker:Show()
  frame:SetScript("OnUpdate", function()
    frame.marker:ClearAllPoints()
    frame.marker:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -(gapAtCursor() - 1) * ROW + 1)
    frame.marker:SetPoint("RIGHT", child, "RIGHT")
  end)
end

local function stopDrag(row)
  if dragging ~= row then return end
  dragging = nil
  frame:SetScript("OnUpdate", nil)
  frame.marker:Hide()
  B.DropAt(row.entry, gapAtCursor())
end

-- "-" takes a buff off the list, "+" brings it back. A custom buff is deleted instead, after a second click.
local function removeClicked(row)
  local entry = row.entry
  if showRemoved then
    B.SetRemoved(entry, false)
    showRemoved = #B.Removed() > 0
  elseif not entry.custom then
    B.SetRemoved(entry, true)
  elseif detail.confirm == entry then
    B.RemoveCustom(entry)
  else
    changed(entry)
    detail.confirm = entry
    detail.remove:SetLabel(L["Delete buff?"])
    row.remove:SetLabel("?")
    return
  end
  changed(selected ~= entry and selected or nil)
end

local function makeRow(index)
  local row = CreateFrame("Button", nil, child)
  row:SetHeight(ROW - 2)
  row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW)
  row:SetPoint("RIGHT")
  row.card = UI.CardRow(row)
  row.assigned = false
  row.check = checkbox(row, 20)
  local hint = L["Select a buff to edit its targets. The checkbox enables it for the selected template."]
  enhancer.Settings.Hint(row.check, L["Buffs"], hint)
  row.check:SetPoint("LEFT", 2, 0)
  row.check:SetScript("OnClick", function(self)
    options(row.entry).on = self:GetChecked() and true or false
    selected = row.entry
    B.RefreshList()
  end)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(18, 18); row.icon:SetPoint("LEFT", row.check, "RIGHT", 4, 0)
  row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  row.name = FLT.NewFS(row, nil, "OVERLAY", "GameFontHighlightSmall")
  row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0); row.name:SetPoint("RIGHT", -30, 0)
  row.name:SetJustifyH("LEFT"); row.name:SetWordWrap(false)
  row.remove = UI.GoldButton(row, "-", 20, 18, nil, 11)
  row.remove:SetPoint("RIGHT", -4, 0)
  enhancer.Settings.Hint(row.remove, L["Remove or restore"], L["- takes the buff off the list for all templates, + brings it back. Custom buffs are deleted after a second click."])
  row.remove:SetScript("OnClick", function() removeClicked(row) end)
  row:SetScript("OnClick", function() selected = row.entry; B.RefreshList() end)
  row:RegisterForDrag("LeftButton")
  attachTooltip(row)
  row:SetScript("OnDragStart", startDrag)
  row:SetScript("OnDragStop", stopDrag)
  rows[index] = row
  return row
end

function B.RefreshList()
  if not (frame and frame:IsShown()) then return end
  shown, reorderable = listed()
  if selected and selected.item and not fullIndex(selected) and not showRemoved then selected = nil end
  for index, entry in ipairs(shown) do
    local row = rows[index] or makeRow(index)
    row.entry = entry
    local assigned = index > reorderable
    if assigned ~= row.assigned then
      row.assigned = assigned
      row.check:SetShown(not assigned)
    end
    if not row.assigned then row.check:SetChecked(options(entry).on and true or false) end
    row.remove:SetLabel(showRemoved and "+" or "-")
    row.remove:SetShown(showRemoved or not entry.bless)
    row.icon:SetTexture(B.Icon(entry))
    row.name:SetText(B.Label(entry))
    row:SetAlpha(B.Known(entry) and 1 or 0.45) -- not learned yet
    row.card:SetSelected(entry == selected)
    row:Show()
  end
  for index = #shown + 1, #rows do rows[index]:Hide() end
  child:SetHeight(math.max(1, #shown * ROW))
  local count = #B.Removed()
  frame.removed:SetShown(showRemoved or count > 0)
  frame.removed:SetLabel(showRemoved and L["Back to the list"] or L["Removed buffs (%d)"]:format(count))
  for _, t in ipairs(B.TEMPLATES) do
    if t.key == template then frame.picker:SetLabel(L[t.label]) end
  end
  refreshDetail()
end

-- The row of a buff, for tests and for opening the window on a buff.
function B.ListRow(spellID)
  for _, row in ipairs(rows) do
    if row:IsShown() and row.entry and row.entry[1] == spellID then return row end
  end
end
function B.ListDetail() return detail end
function B.RemovedButton() return frame.removed end

local function create()
  frame = CreateFrame("Frame", "OFAEnhancerBufferList", UIParent)
  frame:SetSize(WIDTH, HEIGHT)
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:SetToplevel(true)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  enhancer.DragWindow(frame, "bufferListPos")
  local pos = Q.Get("bufferListPos") or { 0, 0 }
  frame:SetPoint("CENTER", UIParent, "CENTER", pos[1], pos[2])
  if enhancer.WindowBackground then enhancer.WindowBackground(frame, "bufferBgAlpha") else UI.FramedPanel(frame) end
  local title = FLT.NewFS(frame, nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 14, -14)
  title:SetText(L["Buffs"])
  UI.CloseButton(frame, function() frame:Hide() end):SetPoint("TOPRIGHT", -10, -10)

  local label = FLT.NewFS(frame, nil, "OVERLAY", "GameFontHighlightSmall")
  label:SetPoint("TOPLEFT", 16, -50); label:SetText(L["Edit template"])
  local options = {}
  for i, t in ipairs(B.TEMPLATES) do options[i] = { key = t.key, label = L[t.label] } end
  frame.picker = enhancer.PopupDropdown(frame, 140, options, function() return template end, function(key)
    template = key
    B.RefreshList()
  end, function() return child end, L["Select a buff to edit its targets. The checkbox enables it for the selected template."])
  frame.picker:SetPoint("LEFT", label, "RIGHT", 10, 0)

  local add = UI.GoldButton(frame, L["+ Add buff"], 165, 22, nil, 11)
  add:SetPoint("TOPRIGHT", -16, -45)
  enhancer.Settings.Hint(add, nil, L["Add or edit a custom buff. Save to keep the changes or cancel to discard them."])
  add:SetScript("OnClick", function() B.EditCustom(frame, nil, template, changed) end)
  local scroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate"))
  scroll:SetPoint("TOPLEFT", 12, -78)
  scroll:SetPoint("BOTTOMLEFT", 12, 48)
  scroll:SetWidth(LIST_WIDTH)
  child = CreateFrame("Frame", nil, scroll)
  child:SetSize(LIST_WIDTH, 1)
  scroll:SetScrollChild(child)
  enhancer.Settings.SearchBox(frame, 190, function(text)
    query, selected = text, nil
    scroll:SetVerticalScroll(0)
    B.RefreshList()
  end):SetPoint("TOPRIGHT", -54, -10)
  UI.AutoHideScrollBar(scroll)
  -- where a dragged buff will land
  frame.marker = child:CreateTexture(nil, "OVERLAY")
  frame.marker:SetHeight(2)
  frame.marker:SetColorTexture(1, 0.8, 0.34, 1)
  frame.marker:Hide()
  local hint = FLT.NewFS(frame, nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("BOTTOMRIGHT", -16, 20)
  hint:SetText(L["Drag a buff to change the order."])
  makeDetail()

  frame.removed = UI.GoldButton(frame, "", 150, 22, nil, 11)
  frame.removed:SetPoint("BOTTOMLEFT", 14, 14)
  enhancer.Settings.Hint(frame.removed, nil, L["Shows the buffs you took off the list, to bring them back."])
  frame.removed:SetScript("OnClick", function()
    showRemoved, selected = not showRemoved, nil
    scroll:SetVerticalScroll(0)
    B.RefreshList()
  end)
  local PA = enhancer.PaladinAssign
  if PA and PA.Active() and PA.Toggle then
    local blessings = UI.GoldButton(frame, L["Blessings..."], 120, 22, nil, 11)
    blessings:SetPoint("BOTTOMLEFT", 14, 14)
    frame.removed:SetPoint("BOTTOMLEFT", 142, 14)
    enhancer.Settings.Hint(blessings, nil, L["Choose a blessing for each class and your aura. Synced with the other paladins in your group."])
    blessings:SetScript("OnClick", PA.Toggle)
  end
  frame:SetScript("OnShow", B.RefreshList)
  table.insert(UISpecialFrames, "OFAEnhancerBufferList") -- Escape closes it
end

function B.ShowList()
  template, showRemoved = Q.Get("bufferTemplate"), false
  if not frame then create() end
  frame:Show()
  frame:Raise()
  B.RefreshList()
end

function B.ToggleList()
  if frame and frame:IsShown() then frame:Hide() else B.ShowList() end
end

-- /buffer (or /ofabuffer, /ofae buffer) opens or closes the buff list, like the page's Edit button.
SLASH_ONEFORALL_ENHANCER_BUFFER1 = "/buffer"
SLASH_ONEFORALL_ENHANCER_BUFFER2 = "/ofabuffer"
SlashCmdList.ONEFORALL_ENHANCER_BUFFER = function() B.ToggleList() end

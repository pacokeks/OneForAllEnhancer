local _, enhancer = ...
local FLT = enhancer.OneForAll
local swap = enhancer.WeaponSwap
if not (FLT and FLT.UI and swap and GetCursorInfo and PickupMacro) then return end
local UI, L = FLT.UI, FLT.L

-- The set editor on the Enhancer page: one row per set with its macro (drag it to a bar), the two hands (drag a weapon
-- on, right-click to clear), "Use equipped" and "Clear"; below them create the missing macros, add or remove a set.
local ROW, GAP, SLOT, FOOT = 40, 6, 34, 34
local EMPTY_ICON = 134400

local function tip(owner, title, text, r, g, b)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddLine(title, 1, 0.82, 0)
  if text then GameTooltip:AddLine(text, r or 1, g or 1, b or 1, true) end
  GameTooltip:Show()
end
local function hideTip() GameTooltip:Hide() end

-- A square icon button with a 1px border, the look of OneForAll's item slots.
local function square(parent)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(SLOT, SLOT)
  local border = button:CreateTexture(nil, "BACKGROUND")
  border:SetAllPoints()
  local back = button:CreateTexture(nil, "BORDER")
  back:SetPoint("TOPLEFT", 1, -1); back:SetPoint("BOTTOMRIGHT", -1, 1)
  back:SetColorTexture(0, 0, 0, 0.6)
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetPoint("TOPLEFT", 2, -2); icon:SetPoint("BOTTOMRIGHT", -2, 2)
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  button.icon = icon
  function button:SetBorder(r, g, b, a) border:SetColorTexture(r, g, b, a or 1) end
  return button
end

local function show(icon, texture, filled)
  icon:SetTexture(texture or EMPTY_ICON)
  if icon.SetDesaturated then icon:SetDesaturated(not filled) end
  icon:SetAlpha(filled and 1 or 0.5)
end

local function slotButton(parent, n, hand)
  local button = square(parent)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  local function drop()
    local kind, id, link = GetCursorInfo()
    if kind ~= "item" or not id then return end
    ClearCursor()
    local ok, why = swap.assign(n, hand, { id = id, link = link })
    if not ok then UIErrorsFrame:AddMessage(why, 1, 0.1, 0.1) end
  end
  button:SetScript("OnReceiveDrag", drop)
  button:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" then swap.clear(n, hand) else drop() end
  end)
  button:SetScript("OnEnter", function(self)
    local item = swap.store().sets[n][hand]
    if item and item.link then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetHyperlink(item.link)
      if not swap.owned(item) then GameTooltip:AddLine(L["No longer in your bags or equipped: the macro can't equip it."], 1, 0.4, 0.4, true) end
      GameTooltip:AddLine(L["Drag a weapon here. Right-click to clear."], 0.6, 0.6, 0.6, true)
      GameTooltip:Show()
    else
      tip(self, hand == "main" and L["Main Hand"] or L["Off Hand"], L["Drag a weapon here. Right-click to clear."])
    end
  end)
  button:SetScript("OnLeave", hideTip)
  local emptyTexture = select(2, GetInventorySlotInfo(hand == "main" and "MAINHANDSLOT" or "SECONDARYHANDSLOT"))
  function button:Refresh()
    local item = swap.store().sets[n] and swap.store().sets[n][hand]
    if not item then
      show(self.icon, emptyTexture, false)
      self:SetBorder(0.3, 0.3, 0.3, 0.8)
      return
    end
    show(self.icon, C_Item.GetItemIconByID and C_Item.GetItemIconByID(item.id), true)
    if not swap.owned(item) then self:SetBorder(1, 0.3, 0.3) return end
    local quality = C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(item.id)
    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if color then self:SetBorder(color.r, color.g, color.b, 0.9) else self:SetBorder(0.5, 0.5, 0.5) end
  end
  return button
end

local function macroButton(parent, n)
  local button = square(parent)
  button:RegisterForDrag("LeftButton")
  local function pick() if button.index then PickupMacro(button.index) end end
  button:SetScript("OnDragStart", pick)
  button:SetScript("OnClick", pick)
  button:SetScript("OnEnter", function(self)
    if self.index then
      tip(self, self.name, L["Drag this macro onto an action bar."])
    else
      tip(self, L["No %s macro yet"]:format(swap.marker(n)),
        L["Add a line %s to any macro, or click \"Create swap macros\"."]:format(swap.marker(n)))
    end
  end)
  button:SetScript("OnLeave", hideTip)
  function button:SetMacro(macro)
    self.index, self.name = macro and macro.index, macro and macro.name
    local texture = macro and select(2, GetMacroInfo(macro.index))
    show(self.icon, texture, macro ~= nil)
    self:SetBorder(FLT.SkinC(0.90, 0.66, 0.22, macro and 0.7 or 0.25))
  end
  return button
end

local function setRow(parent, n)
  local row = CreateFrame("Frame", nil, parent)
  row:SetHeight(ROW)
  local macro = macroButton(row, n)
  macro:SetPoint("LEFT", 8, 0)
  local title = FLT.NewFS(row, nil, "OVERLAY", "GameFontHighlight")
  title:SetPoint("TOPLEFT", macro, "TOPRIGHT", 10, -2)
  title:SetText(L["Set %d"]:format(n))
  local subtitle = FLT.NewFS(row, nil, "OVERLAY", "GameFontDisableSmall")
  subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
  subtitle:SetWidth(110)
  subtitle:SetJustifyH("LEFT")
  subtitle:SetWordWrap(false)
  local main, off = slotButton(row, n, "main"), slotButton(row, n, "off")
  main:SetPoint("LEFT", macro, "RIGHT", 130, 0)
  off:SetPoint("LEFT", main, "RIGHT", 6, 0)
  local clear = UI.GoldButton(row, L["Clear"], 70, 22, nil, 11)
  clear:SetPoint("RIGHT", -10, 0)
  clear:SetScript("OnClick", function() swap.clearSet(n) end)
  clear:SetScript("OnEnter", function(self) tip(self, L["Clear"], L["Empties this set. Its macro stops swapping weapons until you fill the set again."]) end)
  clear:SetScript("OnLeave", hideTip)
  local use = UI.GoldButton(row, L["Use equipped"], 110, 22, nil, 11)
  use:SetPoint("RIGHT", clear, "LEFT", -6, 0)
  enhancer.Settings.Hint(use, L["Use equipped"], L["Copies your equipped weapons into this set, replacing its previous selection."])
  use:SetScript("OnClick", function() swap.useEquipped(n) end)
  function row:Refresh(macros)
    local mine
    for _, m in ipairs(macros) do if m.set == n and not mine then mine = m end end
    macro:SetMacro(mine)
    subtitle:SetText(mine and mine.name or L["no %s macro"]:format(swap.marker(n)))
    main:Refresh(); off:Refresh()
    local set = swap.store().sets[n]
    local filled = set and (set.main or set.off) and true or false
    clear:SetEnabled(filled); clear:SetLook(filled)
  end
  return row
end

-- Returns the editor frame (anchor its TOPLEFT and TOPRIGHT) and a function giving its current height.
function enhancer.WeaponSwapEditor(parent, onResize)
  local box = CreateFrame("Frame", nil, parent)
  local rows = {}
  for n = 1, swap.MAX_SETS do
    local row = setRow(box, n)
    row:SetPoint("TOPLEFT", 0, -(n - 1) * (ROW + GAP))
    row:SetPoint("TOPRIGHT", 0, -(n - 1) * (ROW + GAP))
    rows[n] = row
  end
  local create = UI.GoldButton(box, L["Create swap macros"], 150, 22, nil, 11)
  create:SetScript("OnClick", swap.createMacros)
  create:SetScript("OnEnter", function(self)
    tip(self, L["Create swap macros"], swap.charMacrosFull() and L["Your character macros are full. Delete one to make room."]
      or L["Creates the missing \"Set N OFAE\" macros as character macros."])
  end)
  create:SetScript("OnLeave", hideTip)
  local add = UI.GoldButton(box, L["Add set"], 90, 22, nil, 11)
  add:SetScript("OnClick", swap.addSet)
  add:SetScript("OnEnter", function(self) tip(self, L["Add set"], L["Up to five sets, each with its own #set macro."]) end)
  add:SetScript("OnLeave", hideTip)
  local remove = UI.GoldButton(box, "", 110, 22, nil, 11)
  remove:SetScript("OnClick", swap.removeSet)
  remove:SetScript("OnEnter", function(self) tip(self, self._label:GetText(), L["Its \"Set N OFAE\" macro is deleted with it."]) end)
  remove:SetScript("OnLeave", hideTip)
  local footer = { create, add, remove }

  local height = 0
  local function refresh()
    local macros = swap.macros()
    local count = swap.store().count
    local have = {}
    for _, m in ipairs(macros) do have[m.set] = true end
    local missing = false
    for n, row in ipairs(rows) do
      row:SetShown(n <= count)
      if n <= count then
        row:Refresh(macros)
        if not have[n] then missing = true end
      end
    end
    create:SetShown(missing)
    local full = swap.charMacrosFull()
    create:SetEnabled(not full); create:SetLook(not full)
    add:SetShown(count < swap.MAX_SETS)
    remove:SetShown(count > swap.MIN_SETS)
    remove:SetLabel(L["Remove set %d"]:format(count))
    local last
    for _, button in ipairs(footer) do
      if button:IsShown() then
        button:ClearAllPoints()
        if last then button:SetPoint("LEFT", last, "RIGHT", 8, 0)
        else button:SetPoint("TOPLEFT", rows[count], "BOTTOMLEFT", 8, -8) end
        last = button
      end
    end
    height = count * ROW + (count - 1) * GAP + (last and FOOT or 0)
    box:SetHeight(height)
    if onResize then onResize(height) end
  end
  swap.onChange(function() if box:IsVisible() then refresh() end end)
  return box, refresh
end

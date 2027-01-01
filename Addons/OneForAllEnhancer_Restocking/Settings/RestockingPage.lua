local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end
local UI, L, R = FLT.UI, FLT.L, FLT.Restocking
local function N(s) return s end -- marks a text that is translated where it is shown

local INDENT = 16 -- the category rows hang under "Restock at merchants" like any sub-option

-- The amount box of Blizzard's stack split window for the Native UI skin: the gold box is the part x 27-147,
-- y 14-45 of Interface\MoneyFrame\UI-MoneyFrame (256 x 128). Both ends are drawn round (the right half mirrors the
-- left), row by row from where the rim starts, so nothing outside the rim shows.
local function nativeBox(box, art)
  local function strip(y0, y1, x0)
    for _, right in ipairs({ false, true }) do
      local t = box:CreateTexture(nil, "BACKGROUND")
      t:SetSize(87 - x0, y1 - y0)
      t:SetPoint(right and "TOPRIGHT" or "TOPLEFT", right and 27 - x0 or x0 - 27, 14 - y0)
      t:SetTexture("Interface\\MoneyFrame\\UI-MoneyFrame")
      t:SetTexCoord((right and 87 or x0) / 256, (right and x0 or 87) / 256, y0 / 128, y1 / 128)
      art[#art + 1] = t
      if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end -- no hairlines between rows
    end
  end
  for i, x0 in ipairs({ 38, 37, 35, 34, 33, 32, 31, 30, 29, 29, 28 }) do strip(13 + i, 14 + i, x0) end -- rows 14-24
  strip(25, 36, 27)
  for i, x0 in ipairs({ 29, 29, 30, 31, 32, 33, 37 }) do strip(35 + i, 36 + i, x0) end -- rows 36-42
  local quantity = CreateFrame("EditBox", nil, box)
  quantity:SetPoint("TOPLEFT", 10, -4); quantity:SetPoint("BOTTOMRIGHT", -25, 6)
  quantity:SetFontObject(GameFontHighlight)
  quantity:SetJustifyH("RIGHT")
  return quantity
end

-- One category row: its icon as on/off switch, the amount box after the text, the item dropdown at the right end.
-- Returns the function that greys the row out.
local function categoryRow(page, entry, native, index, remove)
  local kind, label = entry[1], entry[2]
  local itemKey, offKey = kind .. "Item", kind .. "Off"
  local function values(create)
    if not index then return R.Settings(create) end
    return R.Settings().extra[kind][index]
  end
  local holder = page:row(label, index and N"Target in bags for this item." or N"Minimum in bags. 0 disables this category.", INDENT,
    index and N"Visit merchants to learn items. This target overrides Automatic for the selected item." or entry[3] or
    N"Automatic uses the highest usable tier and prefers supplies you already carry in that tier. Ammo matches your ranged weapon. Visit merchants to add items to the list.")
  -- the icon stands where a checkbox would; off is saved as <kind>Off and the number stays as it is
  local toggle = CreateFrame("Button", nil, holder)
  Settings.Hint(toggle, L[label], L["Click this icon to pause or resume purchases without losing the target quantity."])
  toggle:SetSize(24, 24); toggle:SetPoint("LEFT", 8 + INDENT, 0)
  local icon = toggle:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  icon:SetTexture("Interface\\Icons\\" .. entry[4])
  local glow = toggle:CreateTexture(nil, "HIGHLIGHT")
  glow:SetAllPoints(); glow:SetTexture("Interface\\Buttons\\ButtonHilight-Square"); glow:SetBlendMode("ADD")

  local box, art = CreateFrame("Frame", nil, holder), {}
  local scale = native and 0.8 or 1
  box:SetScale(scale)
  -- right after the row's text: past its longer line
  local textEnd = 60 + INDENT + (holder.title:GetStringWidth() or 0)
  for _, region in ipairs({ holder:GetRegions() }) do
    if region ~= holder.title and region.GetObjectType and region:GetObjectType() == "FontString" then
      textEnd = math.max(textEnd, 60 + INDENT + (region:GetStringWidth() or 0))
    end
  end
  local quantity
  if native then
    box:SetSize(120, 31)
    box:SetPoint("LEFT", (textEnd + 14) / scale + 16, 0) -- the left arrow (16 px) comes first
    quantity = nativeBox(box, art)
  else
    box:SetSize(58, 20)
    box:SetPoint("LEFT", textEnd + 20, 0)
    quantity = FLT.SkinBlizz(CreateFrame("EditBox", nil, box, "InputBoxTemplate"))
    quantity:SetAllPoints()
  end
  holder.helpInstruction = L["Use the mouse wheel to change the target by one. Hold Shift for steps of ten. Enter saves the typed amount and Esc cancels."]
  page:shareHelp(holder, quantity)
  quantity:SetAutoFocus(false)
  quantity:SetNumeric(true)
  quantity:SetMaxLetters(5)
  local function showQuantity()
    quantity:SetText(tostring(values()[kind] or 0))
  end
  local function setQuantity(value)
    value = math.max(0, math.min(99999, math.floor(tonumber(value) or 0)))
    if value ~= (values()[kind] or 0) then values(true)[kind] = value end
    showQuantity()
  end
  local function step(direction) -- arrows and mouse wheel: 1, with Shift 10
    setQuantity((values()[kind] or 0) + direction * (IsShiftKeyDown() and 10 or 1))
  end
  for _, side in ipairs(native and { { "Left", -1 }, { "Right", 1 } } or {}) do
    local arrow = CreateFrame("Button", nil, box)
    page:shareHelp(holder, arrow)
    arrow:SetSize(16, 16)
    if side[2] < 0 then arrow:SetPoint("RIGHT", box, "LEFT", 0, 0) else arrow:SetPoint("LEFT", box, "RIGHT", 3, 0) end
    arrow:SetNormalTexture("Interface\\MoneyFrame\\Arrow-" .. side[1] .. "-Up")
    arrow:SetPushedTexture("Interface\\MoneyFrame\\Arrow-" .. side[1] .. "-Down")
    arrow:SetDisabledTexture("Interface\\MoneyFrame\\Arrow-" .. side[1] .. "-Disabled")
    arrow:SetScript("OnClick", function() quantity:ClearFocus(); step(side[2]) end)
    art[#art + 1] = arrow:GetNormalTexture()
  end
  box:EnableMouseWheel(true)
  box:SetScript("OnMouseWheel", function(_, delta) quantity:ClearFocus(); step(delta > 0 and 1 or -1) end)
  quantity:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  quantity:SetScript("OnEscapePressed", function(self) showQuantity(); self:ClearFocus() end)
  quantity:SetScript("OnEditFocusLost", function(self) setQuantity(self:GetText()) end)

  local dropdown = FLT.SkinBlizz(CreateFrame("DropdownButton", nil, holder, "WowStyle1DropdownTemplate"))
  dropdown:SetSize(index and 202 or 232, 22)
  dropdown:SetPoint("RIGHT", index and -40 or -10, 0)
  local function showSelection()
    local settings = R.Settings()
    local selected = settings.items[values()[itemKey]]
    dropdown:OverrideText(selected and selected.name or (index and L["Select item"] or L["Automatic"]))
  end
  dropdown:SetupMenu(function(_, menu)
    local settings = R.Settings()
    local function selected(id) return values()[itemKey] == id end
    local function choose(id) values(true)[itemKey] = id; showSelection() end
    if not index then menu:CreateRadio(L["Automatic"], selected, choose) end
    local used = {}
    if index and settings[itemKey] then used[settings[itemKey]] = true end
    for i, other in ipairs(settings.extra and settings.extra[kind] or {}) do
      if i ~= index and other[itemKey] then used[other[itemKey]] = true end
    end
    local choices, level = {}, UnitLevel("player")
    for id, item in pairs(settings.items) do
      if item.kind == kind and not used[id] and (item.level <= level or selected(id)) then choices[#choices + 1] = id end
    end
    table.sort(choices, function(a, b)
      local left, right = settings.items[a], settings.items[b]
      if left.level ~= right.level then return left.level > right.level end
      return left.name < right.name
    end)
    if index and #choices == 0 then menu:CreateTitle(L["Visit merchants to learn more items."]) end
    if #choices > 10 then menu:SetScrollMode(220) end
    for _, id in ipairs(choices) do
      local item = settings.items[id]
      menu:CreateRadio(("%s (%d)"):format(item.name, item.level), selected, choose, id)
    end
  end)

  -- off by its own icon, or with "Restock at merchants" unticked: icon, texts, box and dropdown go grey
  local titleR, titleG, titleB = holder.title:GetTextColor()
  local function showToggle()
    local settings = R.Settings()
    local off = (values()[offKey] or not settings.enabled) and true or false
    icon:SetDesaturated(off)
    icon:SetAlpha(off and 0.5 or 1)
    if off then holder.title:SetTextColor(0.5, 0.5, 0.5) else holder.title:SetTextColor(titleR, titleG, titleB) end
    for _, region in ipairs({ holder:GetRegions() }) do
      if region ~= holder.title and region.GetObjectType and region:GetObjectType() == "FontString" then
        region:SetAlpha(off and 0.5 or 1)
      end
    end
    box:SetAlpha(off and 0.5 or 1)
    dropdown:SetAlpha(off and 0.5 or 1)
    for _, t in ipairs(art) do t:SetDesaturated(off) end
  end
  toggle:SetScript("OnClick", function()
    local settings = values(true)
    settings[offKey] = not settings[offKey] or nil
    showToggle()
  end)
  local function refresh() showQuantity(); showSelection(); showToggle() end
  if index then
    local minus = CreateFrame("Button", nil, holder, "UIPanelButtonTemplate")
    Settings.Hint(minus, L[label], L["Removes this item target immediately. Items in your bags are unaffected."])
    minus:SetSize(24, 22)
    minus:SetPoint("RIGHT", -10, 0)
    minus:SetText("-")
    minus:SetScript("OnClick", function() quantity:ClearFocus(); remove(kind, index) end)
    return {holder = holder, refresh = refresh}
  end
  page:addRefresher(refresh)
  return showToggle
end

-- Per-character merchant restocking targets.
function Settings.pages.restocking(page)
  local native = enhancer.Skins and enhancer.Skins.IsNative()
  local showRows = {}
  page:heading("Merchants")
  page:checkbox("Restock at merchants", "Settings are per character. Hold Shift when opening a merchant to skip purchases.", nil,
    function() return R.Settings().enabled end,
    function(value)
      R.Settings(true).enabled = value
      for _, show in ipairs(showRows) do show() end
      if R.Settings().extra then page.refreshLayout() end
    end)
  local categories = {
    {"food", N"Food", nil, "INV_Misc_Food_15"}, {"drink", N"Drinks", nil, "INV_Drink_07"},
    {"ammo", N"Ammo", nil, "INV_Ammo_Arrow_02"},
    {"bandage", N"Bandages", N"Automatic chooses the highest usable bandage the merchant sells.", "INV_Misc_Bandage_15"},
    {"poison", N"Poisons", N"Automatic tops up each usable poison family the merchant sells.", "Trade_BrewPoison"},
    {"reagent", N"Spell reagents", N"Automatic tops up each spell reagent sold for your class and level.", "INV_Misc_Rune_06"},
  }
  for _, entry in ipairs(categories) do
    -- a category this class cannot use (ammo, poisons, reagents) is not shown
    if R.ClassUses(entry[1]) then showRows[#showRows + 1] = categoryRow(page, entry, native) end
  end
  page:checkbox("Keep food and drinks in one stack", "When you already carry at least 85% of the target in food or drinks of the right level, only those items are topped up. A different item of the same level is not bought, so it takes no extra bag slot.", INDENT,
    function() return R.Settings().keepStacks end,
    function(value) R.Settings(true).keepStacks = value end)

  page:checkbox("Preview purchases", "Confirm the list before buying. The gold reserve applies only with preview on.", INDENT,
    function() return R.Settings().preview or false end, function(on) R.Settings(true).preview = on end)
  page:slider(page:row(N"Minimum gold", nil, INDENT, "Confirm the list before buying. The gold reserve applies only with preview on."), 0, 10000,
    function() return R.Settings().reserve or 0 end, function(value) R.Settings(true).reserve = value end)
  local add = page:row(N"Add item", N"Choose a category, then select an item and set its target.", INDENT)
  local plus = FLT.SkinBlizz(CreateFrame("DropdownButton", nil, add, "WowStyle1DropdownTemplate"))
  plus:SetSize(60, 22)
  plus:SetPoint("RIGHT", -10, 0)
  plus:OverrideText("+")
  local pool, top = {}, page.y
  local function remove(kind, index)
    table.remove(R.Settings().extra[kind], index)
    page.refreshLayout()
  end
  function page.refreshLayout()
    local extra = R.Settings().extra or {}
    page.y = top
    for _, entry in ipairs(categories) do
      local kind = entry[1]
      local rows, entries = pool[kind] or {}, extra[kind] or {}
      pool[kind] = rows
      for i = 1, math.max(#rows, #entries) do
        local row = rows[i]
        if not entries[i] then
          row.holder:Hide()
        else
          if not row then
            row = categoryRow(page, entry, native, i, remove)
            rows[i] = row
            table.remove(page.rows) -- Only the permanent category rows belong in settings search.
          else
            row.holder:ClearAllPoints()
            row.holder:SetPoint("TOPLEFT", 0, page.y)
            row.holder:SetPoint("TOPRIGHT", 0, page.y)
            page.y = page.y - 36
            row.holder:Show()
          end
          row.refresh()
        end
      end
    end
    page:resize(-page.y + 8)
  end
  local function append(kind)
    local settings = R.Settings(true)
    settings.extra = settings.extra or {}
    local entries = settings.extra[kind] or {}
    settings.extra[kind] = entries
    entries[#entries + 1] = {}
    page.refreshLayout()
  end
  plus:SetupMenu(function(_, menu)
    for _, entry in ipairs(categories) do
      if R.ClassUses(entry[1]) then menu:CreateButton(L[entry[2]], append, entry[1]) end
    end
  end)
end

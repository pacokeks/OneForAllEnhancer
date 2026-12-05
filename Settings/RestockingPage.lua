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
local function categoryRow(page, entry, native)
  local kind, label = entry[1], entry[2]
  local itemKey, offKey = kind .. "Item", kind .. "Off"
  local holder = page:row(label, "Minimum in bags. 0 disables this category.", INDENT, entry[3] or
    N"Automatic uses the highest usable tier and prefers supplies you already carry in that tier. Ammo matches your ranged weapon. Visit merchants to add items to the list.")
  -- the icon stands where a checkbox would; off is saved as <kind>Off and the number stays as it is
  local toggle = CreateFrame("Button", nil, holder)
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
  quantity:SetAutoFocus(false)
  quantity:SetNumeric(true)
  quantity:SetMaxLetters(5)
  local function showQuantity()
    quantity:SetText(tostring(R.Settings()[kind] or 0))
  end
  local function setQuantity(value)
    value = math.max(0, math.min(99999, math.floor(tonumber(value) or 0)))
    if value ~= (R.Settings()[kind] or 0) then R.Settings(true)[kind] = value end
    showQuantity()
  end
  local function step(direction) -- arrows and mouse wheel: 1, with Shift 10
    setQuantity((R.Settings()[kind] or 0) + direction * (IsShiftKeyDown() and 10 or 1))
  end
  for _, side in ipairs(native and { { "Left", -1 }, { "Right", 1 } } or {}) do
    local arrow = CreateFrame("Button", nil, box)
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
  dropdown:SetSize(232, 22)
  dropdown:SetPoint("RIGHT", -10, 0)
  local function showSelection()
    local settings = R.Settings()
    local selected = settings.items[settings[itemKey]]
    dropdown:OverrideText(selected and selected.name or L["Automatic"])
  end
  dropdown:SetupMenu(function(_, menu)
    local settings = R.Settings()
    local function selected(id) return R.Settings()[itemKey] == id end
    local function choose(id) R.Settings(true)[itemKey] = id; showSelection() end
    menu:CreateRadio(L["Automatic"], selected, choose)
    local choices, level = {}, UnitLevel("player")
    for id, item in pairs(settings.items) do
      if item.kind == kind and (item.level <= level or id == settings[itemKey]) then choices[#choices + 1] = id end
    end
    table.sort(choices, function(a, b)
      local left, right = settings.items[a], settings.items[b]
      if left.level ~= right.level then return left.level > right.level end
      return left.name < right.name
    end)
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
    local off = (settings[offKey] or not settings.enabled) and true or false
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
    local settings = R.Settings(true)
    settings[offKey] = not settings[offKey] or nil
    showToggle()
  end)
  page:addRefresher(function() showQuantity(); showSelection(); showToggle() end)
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
    end)
  for _, entry in ipairs({
    {"food", N"Food", nil, "INV_Misc_Food_15"}, {"drink", N"Drinks", nil, "INV_Drink_07"},
    {"ammo", N"Ammo", nil, "INV_Ammo_Arrow_02"},
    {"bandage", N"Bandages", N"Automatic chooses the highest usable bandage the merchant sells.", "INV_Misc_Bandage_15"},
    {"poison", N"Poisons", N"Automatic tops up each usable poison family the merchant sells.", "Trade_BrewPoison"},
    {"reagent", N"Spell reagents", N"Automatic tops up each spell reagent sold for your class and level.", "INV_Misc_Rune_06"},
  }) do
    -- a category this class cannot use (ammo, poisons, reagents) is not shown
    if R.ClassUses(entry[1]) then showRows[#showRows + 1] = categoryRow(page, entry, native) end
  end
end

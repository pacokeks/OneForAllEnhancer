local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end
local UI, L, R = FLT.UI, FLT.L, FLT.Restocking
local function N(s) return s end -- marks a text that is translated where it is shown

-- Per-character merchant restocking targets.
function Settings.pages.restocking(page)
  page:heading("Merchants")
  page:checkbox("Restock at merchants", "Settings are per character. Hold Shift when opening a merchant to skip purchases.", nil,
    function() return R.Settings().enabled end,
    function(value) R.Settings(true).enabled = value end)
  for _, entry in ipairs({
    {"food", N"Food"}, {"drink", N"Drinks"}, {"ammo", N"Ammo"},
    {"bandage", N"Bandages", N"Automatic chooses the highest usable bandage the merchant sells."},
    {"poison", N"Poisons", N"Automatic tops up each usable poison family the merchant sells."},
    {"reagent", N"Spell reagents", N"Automatic tops up each spell reagent sold for your class and level."},
  }) do
    local kind, label = entry[1], entry[2]
    local itemKey = kind .. "Item"
    local holder = page:row(label, "Minimum in bags. 0 disables this category.", nil, entry[3] or
      N"Automatic uses the highest usable tier and prefers supplies you already carry in that tier. Ammo matches your ranged weapon. Visit merchants to add items to the list.")
    local quantity = FLT.SkinBlizz(CreateFrame("EditBox", nil, holder, "InputBoxTemplate"))
    quantity:SetSize(58, 20)
    quantity:SetPoint("RIGHT", -254, 0)
    quantity:SetAutoFocus(false)
    quantity:SetNumeric(true)
    quantity:SetMaxLetters(5)
    local function showQuantity()
      quantity:SetText(tostring(R.Settings()[kind] or 0))
    end
    quantity:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    quantity:SetScript("OnEscapePressed", function(self) showQuantity(); self:ClearFocus() end)
    quantity:SetScript("OnEditFocusLost", function(self)
      local value = tonumber(self:GetText())
      if value then R.Settings(true)[kind] = value end
      showQuantity()
    end)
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
    page:addRefresher(function() showQuantity(); showSelection() end)
  end
end

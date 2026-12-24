local _, enhancer = ...
local FLT, Settings = enhancer.OneForAll, enhancer.Settings
if not (FLT and Settings and enhancer.MakeItemMacro) then return end
local L, Q = FLT.L, FLT.QoL

function Settings.ItemMacros(page)
  local buttons = {}
  local function update()
    for _, button in ipairs(buttons) do button:SetEnabled(Q.Get("macroFactory")) end
  end
  page:checkbox("Enable item and class macro buttons", "Click a button to put a macro on your cursor.", nil,
    function() return Q.Get("macroFactory") end, function(on) Q.Set("macroFactory", on); update() end)
  local function N(s) return s end
  local tip = N"Uses a matching item from your bags or equipped trinkets."
  local function button(row, key, label, offset)
    local b = FLT.UI.GoldButton(row, label, 115, 22, nil, 11)
    b:SetPoint("RIGHT", -10 - offset, 0)
    b:SetScript("OnClick", function() enhancer.MakeItemMacro(key) end)
    buttons[#buttons + 1] = b
  end
  local meal = page:row("Food and drink macros", nil, 16, tip)
  button(meal, "Food", L["Food"], 120)
  button(meal, "Drink", L["Drink"], 0)
  local potion = page:row("Potion macros", nil, 16, tip)
  button(potion, "Heal", HEALTH, 120)
  button(potion, "Mana", MANA, 0)
  local gear = page:row("Healthstone and trinkets", nil, 16, tip)
  button(gear, "Stone", L["Healthstone"], 120)
  button(gear, "Trinkets", TRINKET0SLOT, 0)
  local _, class = UnitClass("player")
  if class == "MAGE" or class == "WARLOCK" then
    button(page:row("Class consumables", nil, 16, tip), class == "MAGE" and "Gem" or "Soul", L["Copy Macro"], 0)
  end
  page:addRefresher(update)
end

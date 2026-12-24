local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.CopyMacro and UnitClass) then return end
local L = FLT.L

-- Resolve the best carried rank on click, never on a bag update or during combat.
local function carried(ids)
  local count = C_Item and C_Item.GetItemCount or GetItemCount
  for _, id in ipairs(ids) do
    if count and count(id) > 0 then return "/use item:" .. id end
  end
end

local recipes = {
  Food = { 8952, 8950, 8932, 4599, 3927, 3771, 1707, 3770, 422, 2287, 414, 117, 2070 },
  Drink = { 8079, 8766, 8078, 1645, 8077, 1708, 2136, 1205, 2288, 1179, 5350, 159 },
  Heal = { 13446, 3928, 1710, 929, 858, 118 },
  Mana = { 13444, 6149, 3827, 3385, 2455 },
  Stone = { 9421, 5510, 5509, 5511, 5512 },
  Trinkets = "/use 13\n/use 14",
}
local _, class = UnitClass("player")
if class == "MAGE" then recipes.Gem = { 8008, 8007, 5513, 5514 }
elseif class == "WARLOCK" then recipes.Soul = { 16896, 16895, 16893, 16892, 5232 } end

function enhancer.MakeItemMacro(key)
  if not FLT.QoL.Get("macroFactory") or InCombatLockdown() then return end
  local recipe = recipes[key]
  if not recipe then return end
  local action = type(recipe) == "string" and recipe or carried(recipe)
  if not action then print(L["No matching item in your bags."]); return end
  local name = "OFAE " .. key
  local body = "#showtooltip\n" .. action
  local index = GetMacroIndexByName(name)
  if index and index > 0 and select(3, GetMacroInfo(index)) ~= body then
    print(L["Macro name already in use. Rename it first."]); return
  end
  enhancer.CopyMacro(name, body, "INV_Misc_QuestionMark")
end

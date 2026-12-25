-- Fishing food: WoW Forever's cooked fish give a fishing bonus (Well Fed) after about ten seconds of eating. With the
-- option on, a press of the fishing key or a double-click eats first, before the lure and the cast (FishingCast.lua).
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
local readAura = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
if not (F and FLT.IsSecret and readAura and C_Item and C_Item.GetItemSpell and UnitLevel) then return end
local L, Q = FLT.L, FLT.QoL
local GetItemInfo = C_Item.GetItemInfo or GetItemInfo
local WELL_FED = 1249521
-- What using the food casts: the fishing bonus, and the aura that shows while eating.
local MEALS = {
  [1249502] = { bonus = 3, eating = 433 }, [1249505] = { bonus = 5, eating = 434 },
  [1249508] = { bonus = 8, eating = 435 }, [1249511] = { bonus = 12, eating = 1127 },
  [1249514] = { bonus = 18, eating = 1129 }, [1249517] = { bonus = 25, eating = 1131 },
}
local AURA_DELAY = 1.5 -- until the eating aura shows after a press
local RETRY = 15 -- a meal that gave no buff: cast for this long before trying the next one
local ateAt = -RETRY

-- on, seconds left. An aura that cannot be read counts as on, so nothing is eaten by mistake.
local function aura(id)
  local ok, data = pcall(readAura, id)
  if not ok or FLT.IsSecret(data) then return true end
  if data == nil then return false end
  local ends = data.expirationTime
  if type(ends) ~= "number" or FLT.IsSecret(ends) or ends == 0 then return true end
  return ends > GetTime(), ends - GetTime()
end

function F.FoodBuff() return aura(WELL_FED) end

local function eating()
  for _, meal in pairs(MEALS) do if aura(meal.eating) then return true end end
  return false
end

-- The food in the bags with the highest bonus that the character may eat.
local function bestFood()
  local best, bonus
  F.FindInBags(function(id)
    local meal = MEALS[select(2, C_Item.GetItemSpell(id)) or 0]
    if meal and (not best or meal.bonus > bonus) and (select(5, GetItemInfo(id)) or 0) <= UnitLevel("player") then
      best, bonus = id, meal.bonus
    end
  end)
  return best
end

-- What a press does about food: an item id to eat, "wait" while eating, or nil to go on with the lure and the cast.
function F.FoodStep()
  if not Q.Get("fishingFood") or F.FoodBuff() then return nil end
  local since = GetTime() - ateAt
  if since < AURA_DELAY or eating() then return "wait" end
  if since < RETRY then return nil end
  local id = bestFood()
  if id then
    ateAt = GetTime()
    F.Say(L["Eating %s. Cast again in about ten seconds."]:format(F.ItemName(id)))
  end
  return id
end

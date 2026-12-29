local _, enhancer = ...
local FLT, B, D = enhancer.OneForAll, enhancer.Buffer, enhancer.BufferData
if not (FLT and B and B.PlayerBuffs and D and D.foods) then return end

-- Well Fed: which food the Buffer eats once no food buff is up. Each template keeps the player's choice in
-- options.foodItem; without one the best food in the bags for class and role is used.
local WELL_FED = { 19705, 1249519 } -- the client's names for it, so food we don't list counts, too
local MAX_TRIES = 3 -- meals in a row without a food buff: that food gives none we know

-- What a point of each stat is worth.
local TANK = { sta = 1, str = 0.5, agi = 0.5, ap = 0.25 }
local HEALER = { heal = 0.5, int = 0.8, spi = 0.6, sta = 0.3 }
local CASTER = { sp = 1, int = 0.6, spi = 0.3, sta = 0.3 }
local AGILITY = { agi = 1, ap = 0.5, str = 0.5, sta = 0.3 }
local HYBRID = { str = 1, ap = 0.5, agi = 0.6, sp = 0.5, int = 0.4, sta = 0.3 }
local DAMAGE = { WARRIOR = { str = 1, ap = 0.5, agi = 0.6, sta = 0.3 }, ROGUE = AGILITY, HUNTER = AGILITY,
  MAGE = CASTER, WARLOCK = CASTER, PRIEST = CASTER }

local function score(id)
  local role = B.PlayerRole()
  local weights = role == "TANK" and TANK or role == "HEALER" and HEALER
    or DAMAGE[select(2, UnitClass("player"))] or HYBRID
  local sum = 0
  for stat, amount in pairs(D.foods[id] or {}) do sum = sum + amount * (weights[stat] or 0) end
  return sum
end

local tries, eaten = {}, nil
local function edible(id) return (tries[id] or 0) < MAX_TRIES and B.ItemAvailable(id) end

local function bestFood()
  local best, bestScore
  for id in pairs(D.foods) do
    if edible(id) then
      local value = score(id)
      if value > 0 and (not best or value > bestScore or (value == bestScore and id < best)) then
        best, bestScore = id, value
      end
    end
  end
  return best
end

-- The food the template eats next: the player's choice, else the best one carried (nil without any).
function B.FoodItem(template) return B.Options(D.wellFed, template).foodItem or bestFood() end

-- The foods to choose from: every buff food in the bags and the template's current choice, best first.
function B.FoodChoices(template)
  local list, seen, chosen = {}, {}, B.Options(D.wellFed, template).foodItem
  local function add(id)
    if not seen[id] and (id == chosen or B.ItemCount(id) > 0) then
      seen[id] = true
      list[#list + 1] = id
    end
  end
  for id in pairs(D.foods) do add(id) end
  for _, id in ipairs(B.Settings().foods or {}) do add(id) end
  if chosen then add(chosen) end
  table.sort(list, function(a, b)
    local first, second = score(a), score(b)
    if first ~= second then return first > second end
    return a < b
  end)
  return list
end

-- Chooses a food for the template; nil is automatic.
function B.ChooseFood(id, template)
  B.Options(D.wellFed, template).foodItem = id
  tries, eaten = {}, nil
end

-- Adds a food we don't list and chooses it. Returns nil for anything that is not food.
function B.AddFood(id, template)
  local info = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
  if not (info and B.CustomItem(id)) then return end
  local class, subclass = select(6, info(id))
  -- consumables: food and drink, or "other", as some buff food is filed there
  if not D.foods[id] and not (class == 0 and (subclass == 5 or subclass == 8)) then return end
  local settings = B.Settings()
  settings.foods = settings.foods or {}
  local known = D.foods[id] ~= nil
  for _, other in ipairs(settings.foods) do known = known or other == id end
  if not known then table.insert(settings.foods, id) end
  B.ChooseFood(id, template)
  return id
end

local function fed(buffs)
  for id, aura in pairs(buffs) do
    if D.fed[id] then return aura end
    for _, spell in ipairs(WELL_FED) do
      local name = B.SpellName(spell)
      if name and aura.name == name then return aura end
    end
  end
end

local function moving()
  local speed = GetUnitSpeed and GetUnitSpeed("player") or 0
  if issecretvalue and issecretvalue(speed) then return false end
  return speed > 0 or (IsSwimming and IsSwimming()) or false
end

function B.FoodAttempt(cast) eaten = { item = cast.item, count = B.ItemCount(cast.item) } end

-- The meal that is due; the second result is true when only the reminder may show it.
function B.FoodNext(entry, scan, remaining)
  if scan.buffs == nil then scan.buffs = B.PlayerBuffs() or false end
  if not scan.buffs then return end
  if eaten and B.ItemCount(eaten.item) < eaten.count then -- the bags may update a moment after the press
    tries[eaten.item] = (tries[eaten.item] or 0) + 1
    eaten = nil
  end
  local due, left = remaining(fed(scan.buffs), entry)
  if not due then tries = {}; return end
  local item = B.FoodItem()
  if not item or not edible(item) then return end
  return { unit = "player", kind = "self", food = true, item = item, key = B.Key(entry), name = B.Label(entry),
    spell = entry[1], left = left }, moving()
end

-- GearScore: an item's score from its item level, quality and slot, and the total of a unit's gear.
-- The numbers are GearScore's published formula (GearScoreLite), so scores match what other GearScore users see.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
if not (FLT and getInfo and GetInventoryItemLink and UnitClass and ITEM_QUALITY_COLORS) then return end

local GS = {}
enhancer.GearScore = GS

-- How much each slot counts; shirts and tabards are left out.
local SLOT_WEIGHT = {
  INVTYPE_HEAD = 1, INVTYPE_CHEST = 1, INVTYPE_ROBE = 1, INVTYPE_LEGS = 1,
  INVTYPE_SHOULDER = 0.75, INVTYPE_WAIST = 0.75, INVTYPE_FEET = 0.75, INVTYPE_HAND = 0.75,
  INVTYPE_NECK = 0.5625, INVTYPE_WRIST = 0.5625, INVTYPE_FINGER = 0.5625, INVTYPE_CLOAK = 0.5625, INVTYPE_TRINKET = 0.5625,
  INVTYPE_2HWEAPON = 2, INVTYPE_WEAPON = 1, INVTYPE_WEAPONMAINHAND = 1, INVTYPE_WEAPONOFFHAND = 1,
  INVTYPE_SHIELD = 1, INVTYPE_HOLDABLE = 1,
  INVTYPE_RANGED = 0.3164, INVTYPE_RANGEDRIGHT = 0.3164, INVTYPE_THROWN = 0.3164, INVTYPE_RELIC = 0.3164,
}
-- { offset, divisor } per quality (2 green, 3 blue, 4 purple): one pair below the item level in LOW_BELOW, one above
local LOW = { [2] = { 8, 2 }, [3] = { 0.75, 1.8 }, [4] = { 26, 1.2 } }
local HIGH = { [2] = { 73, 1 }, [3] = { 81.375, 0.8125 }, [4] = { 91.45, 0.65 } }
local LOW_BELOW = { [2] = 138, [3] = 148, [4] = 168 }
local OLD_EPIC = { 0.25, 1.6275 } -- purple items below item level 100
local HUNTER = { [16] = 0.3164, [17] = 0.3164, [18] = 5.3224 } -- hunters: melee weapons count little, the ranged one a lot
GS.TIER = 200 -- total score per colour step: grey, white, green, blue, purple, orange

-- Score of an item with this item level, quality and equip location; nil for things that are not gear.
function GS.Score(level, quality, equipLoc)
  local weight = SLOT_WEIGHT[equipLoc]
  if not (weight and level and quality) then return nil end
  local scale = 1
  if quality == 5 or quality == 6 then quality, scale = 4, 1.3 -- legendary and artifact
  elseif quality == 7 then quality = 3 -- heirloom counts as blue
  elseif quality <= 1 then quality, scale = 2, 0.005 end -- grey and white count almost nothing
  if not LOW_BELOW[quality] then return 0 end
  local f = (quality == 4 and level < 100) and OLD_EPIC or (level < LOW_BELOW[quality] and LOW or HIGH)[quality]
  return math.max(0, math.floor((level - f[1]) / f[2] * 1.8618 * weight * scale))
end

-- score, item level, quality of an item link; nil while the item is not cached or is not gear.
function GS.Item(link)
  if not link then return nil end
  local _, _, quality, level, _, _, _, _, equipLoc = getInfo(link)
  local detailed = C_Item and C_Item.GetDetailedItemLevelInfo
  level = level and detailed and detailed(link) or level
  local score = GS.Score(level, quality, equipLoc)
  if score then return score, level, quality end
end

-- Total GearScore and average item level of a unit's equipped gear; third value true while an item is not cached yet.
function GS.Unit(unit)
  local hunter = select(2, UnitClass(unit)) == "HUNTER"
  local total, levels, count, loading = 0, 0, 0, false
  for slot = 1, 18 do
    local link = GetInventoryItemLink(unit, slot)
    local score, level = GS.Item(link)
    if score then
      total = total + score * (hunter and HUNTER[slot] or 1)
      levels, count = levels + level, count + 1
    elseif link and not getInfo(link) then
      loading = true
    end
  end
  return math.floor(total), count > 0 and math.floor(levels / count) or 0, loading
end

-- The enchant of an equipped item as its tooltip shows it ("Stamina +4 and Armor +32"): the line the game itself
-- marks as the permanent enchant, without an "Enchanted:" in front. nil without an enchant or while the item loads.
local isSecret = FLT.IsSecret or function() return false end
local enchantLine = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemEnchantmentPermanent
local enchantedPrefix = ENCHANTED_TOOLTIP_LINE and ENCHANTED_TOOLTIP_LINE:match("^(.-)%%s") or ""
function GS.Enchant(unit, slot)
  if not (enchantLine and C_TooltipInfo and C_TooltipInfo.GetInventoryItem) then return nil end
  local ok, data = pcall(C_TooltipInfo.GetInventoryItem, unit, slot)
  if not (ok and type(data) == "table" and type(data.lines) == "table") or isSecret(data.lines) then return nil end
  for _, line in ipairs(data.lines) do
    local text = line.type == enchantLine and line.leftText
    if type(text) == "string" and not isSecret(text) then
      if enchantedPrefix ~= "" and text:sub(1, #enchantedPrefix) == enchantedPrefix then text = text:sub(#enchantedPrefix + 1) end
      return text
    end
  end
end

-- r, g, b of a total score: the item quality colours, one step per GS.TIER points.
function GS.Color(score)
  local c = ITEM_QUALITY_COLORS[math.min(5, math.floor(score / GS.TIER))]
  return c.r, c.g, c.b
end

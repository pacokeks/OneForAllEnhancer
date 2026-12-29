-- GearScore: an item's score from its item level, quality and slot, and the total of a unit's gear.
-- The numbers are GearScore's published formula (GearScoreLite), so scores match what other GearScore users see.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
if not (FLT and FLT.QoL and getInfo and GetInventoryItemLink and UnitClass and ITEM_QUALITY_COLORS) then return end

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

-- TacoTip Extras' rule: 5% more for an enchanted item
local function withEnchant(score, link)
  return link:find("item:%d+:[1-9]") and math.floor(score * 1.05) or score
end

-- score, item level, quality of an item link; nil while the item is not cached or is not gear.
local function item(link)
  if not link then return nil end
  local _, _, quality, level, _, _, _, _, equipLoc, _, _, _, subclass = getInfo(link)
  local detailed = C_Item and C_Item.GetDetailedItemLevelInfo
  level = level and detailed and detailed(link) or level
  local score = GS.Score(level, quality, equipLoc)
  if score then return score, level, quality, equipLoc, subclass end
end

-- The same with the score as the player wants it shown: with or without its enchant.
function GS.Item(link)
  local score, level, quality, equipLoc, subclass = item(link)
  if score and FLT.QoL.Get("gsEnchanted") then score = withEnchant(score, link) end
  return score, level, quality, equipLoc, subclass
end

-- Total GearScore and average item level of gear, links by slot; third value true while an item is not cached yet.
-- Fourth: the total with enchants. Other players always get the plain one, whatever is shown here.
function GS.Gear(links, hunter)
  local total, levels, count, loading, enchanted = 0, 0, 0, false, 0
  for slot = 1, 18 do
    local link = links[slot]
    local score, level = item(link)
    if score then
      score = score * (hunter and HUNTER[slot] or 1)
      total = total + score
      enchanted = enchanted + withEnchant(score, link)
      levels, count = levels + level, count + 1
    elseif link and not getInfo(link) then
      loading = true
    end
  end
  return math.floor(total), count > 0 and math.floor(levels / count) or 0, loading, math.floor(enchanted)
end

-- The same for a unit's equipped gear.
local isSecret = FLT.IsSecret or function() return false end
function GS.Unit(unit, replaceSlot, replacement, clearOtherHand)
  local links = {}
  for slot = 1, 18 do
    local link = GetInventoryItemLink(unit, slot)
    if isSecret(link) then return 0, 0, true end
    if slot == replaceSlot then link = replacement
    elseif clearOtherHand and (slot == 16 or slot == 17) then link = nil end
    links[slot] = link
  end
  return GS.Gear(links, select(2, UnitClass(unit)) == "HUNTER")
end

-- GS.Unit with the total as the player wants it shown.
function GS.Total(...)
  local score, level, loading, enchanted = GS.Unit(...)
  return FLT.QoL.Get("gsEnchanted") and enchanted or score, level, loading
end

-- The enchant of an equipped item as its tooltip shows it ("Stamina +4 and Armor +32"): the line the game itself
-- marks as the permanent enchant, without an "Enchanted:" in front. nil without an enchant or while the item loads.
local enchantLine = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.ItemEnchantmentPermanent
local enchantedPrefix = ENCHANTED_TOOLTIP_LINE and ENCHANTED_TOOLTIP_LINE:match("^(.-)%%s") or ""
function GS.Enchant(unit, slot)
  if not (enchantLine and C_TooltipInfo and C_TooltipInfo.GetInventoryItem) then return nil end
  local ok, data = pcall(C_TooltipInfo.GetInventoryItem, unit, slot)
  if not (ok and type(data) == "table" and type(data.lines) == "table") or isSecret(data.lines) then return nil end
  for _, line in ipairs(data.lines) do
    if isSecret(line.type) then return nil end
    local text = line.type == enchantLine and line.leftText
    if type(text) == "string" and not isSecret(text) then
      if enchantedPrefix ~= "" and text:sub(1, #enchantedPrefix) == enchantedPrefix then text = text:sub(#enchantedPrefix + 1) end
      return text, true
    end
    if line.type == enchantLine then return nil end
  end
  return nil, #data.lines > 0
end

local slots = {
  HEAD = {1}, NECK = {2}, SHOULDER = {3}, CHEST = {5}, ROBE = {5}, WAIST = {6}, LEGS = {7},
  FEET = {8}, WRIST = {9}, HAND = {10}, FINGER = {11,12}, TRINKET = {13,14}, CLOAK = {15},
  WEAPONMAINHAND = {16}, WEAPONOFFHAND = {17}, WEAPON = {16,17}, ["2HWEAPON"] = {16},
  SHIELD = {17}, HOLDABLE = {17}, RANGED = {18}, RANGEDRIGHT = {18}, THROWN = {18}, RELIC = {18},
}
local names = { HEADSLOT, NECKSLOT, SHOULDERSLOT, SHIRTSLOT, CHESTSLOT, WAISTSLOT, LEGSSLOT,
  FEETSLOT, WRISTSLOT, HANDSSLOT, FINGER0SLOT, FINGER1SLOT, TRINKET0SLOT, TRINKET1SLOT,
  BACKSLOT, MAINHANDSLOT, SECONDARYHANDSLOT, RANGEDSLOT }

function GS.Difference(delta)
  local colour = delta > 0 and "55ee88" or delta < 0 and "ff6666" or "aaaaaa"
  return "|cff" .. colour .. (delta > 0 and "+" or "") .. delta .. "|r"
end

-- Recalculate the total so weapon weights and rounding match the character sheet.
function GS.Comparisons(link, loc)
  local options = slots[loc:sub(9)]
  local equippable = C_Item and C_Item.IsEquippableItem or IsEquippableItem
  if not options or (equippable and not equippable(link)) then return end
  local current, _, loading = GS.Total("player")
  if loading then return end
  local _, _, _, main = GS.Item(GetInventoryItemLink("player", 16))
  local result = {}
  for _, slot in ipairs(options) do
    if slot ~= 17 or loc ~= "INVTYPE_WEAPON" or (CanDualWield and CanDualWield()) then
      local both = loc == "INVTYPE_2HWEAPON" or (slot == 17 and main == "INVTYPE_2HWEAPON")
      local total, _, pending = GS.Total("player", slot, link, both)
      local label = both and FLT.L["Both hands"] or names[slot] or _G[loc]
      if label and not pending then
        if #options == 2 and slot < 15 then label = label .. " " .. (slot == options[1] and 1 or 2) end
        result[#result + 1] = {label, GS.Difference(total - current)}
      end
    end
  end
  return result
end

-- Require both a resolved inventory tooltip and an empty or zero enchant field.
function GS.Missing(unit)
  local missing = {}
  for _, slot in ipairs({1,3,5,7,8,9,10,15,16,17,18}) do
    local link = GetInventoryItemLink(unit, slot)
    if isSecret(link) then return end
    if link then
      local _, _, _, loc, subclass = GS.Item(link)
      if not loc then return end
      if (slot ~= 18 or subclass == 2 or subclass == 3 or subclass == 18)
          and loc ~= "INVTYPE_HOLDABLE" and loc ~= "INVTYPE_RELIC" and loc ~= "INVTYPE_THROWN"
          and names[slot] and link:match("item:%d+:0?:") then
        local enchant, known = GS.Enchant(unit, slot)
        if not known then return end
        if not enchant then missing[#missing + 1] = names[slot] end
      end
    end
  end
  return table.concat(missing, ", ")
end

-- r, g, b of a total score: the item quality colours, one step per GS.TIER points.
function GS.Color(score)
  local c = ITEM_QUALITY_COLORS[math.min(5, math.floor(score / GS.TIER))]
  return c.r, c.g, c.b
end

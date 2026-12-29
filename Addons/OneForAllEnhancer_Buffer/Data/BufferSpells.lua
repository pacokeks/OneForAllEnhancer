local _, enhancer = ...

-- Buffs the Buffer can cast on the Forever client, with their spell IDs and the level each rank needs.
-- Entry: { spellID, kind, levels = target level needed per rank, skip = classes off by default,
--          link = group whose members count as this buff, chain = group of which one enabled member is enough }
-- kind: group (any friendly unit), self, stance, track (minimap), imbue (weapon spell), item (weapon item family)
-- bless/aura: paladin assignment keys, greater = Greater Blessing.
-- single: the one-target version of a party buff that costs a reagent (Save reagents).
-- party: the party version a one-target buff may switch to (Prayer in groups).
local NOT_MELEE = "WARRIOR;ROGUE;PET"
local ALL = "WARRIOR;DRUID;SHAMAN;HUNTER;ROGUE;MAGE;PRIEST;PALADIN;WARLOCK;PET"

local D = {}
enhancer.BufferData = D

D.wellFed = { 19705, "self", food = true } -- any food buff; BufferFood.lua picks the food
D.awareness = { 1297774, "self", item = 275730, icon = 4638533 }

-- Groups by spell ID; the scan compares spell names, so every rank and the Greater version match.
D.groups = {
  PaladinAura = { 465, 7294, 19891, 19888, 19876, 20218 },
  PaladinSeal = { 20375, 20164, 21084, 20166, 20165, 21082, 1311649 },
  PaladinHand = { 1044, 1022, 6940 },
  Might = { 19740, 25782 }, Kings = { 20217, 25898 }, Wisdom = { 19742, 25894 },
  Sanctuary = { 20911, 25899 }, Salvation = { 1038, 25895 }, Light = { 19977, 25890 },
  MageArmor = { 7302, 168, 6117 },
  Intellect = { 1459, 23028 },
  Wild = { 1126, 21849 },
  Fortitude = { 1243, 21562 }, Spirit = { 14752, 27681 }, ShadowProt = { 976, 27683 },
  Stance = { 2457, 71, 2458 },
  ShamanShield = { 324, 408510 },
  Aspect = { 13165, 13163, 20043, 13161, 5118, 13159 },
  Tracking = { 2580, 2383, 2481, 19883, 1494, 19884, 19885, 19880, 19878, 19882, 19879, 5225 },
}

D.classes = {
  PALADIN = {
    { 25782, "group", levels = { 52, 60 }, bless = "might", greater = true, link = "Might" },
    { 25898, "group", levels = { 60 }, bless = "kings", greater = true, link = "Kings" },
    { 25894, "group", levels = { 54, 60 }, bless = "wisdom", greater = true, link = "Wisdom" },
    { 19740, "group", levels = { 4, 12, 22, 32, 42, 52, 60 }, bless = "might", link = "Might" },
    { 20217, "group", levels = { 20 }, bless = "kings", link = "Kings" },
    { 19742, "group", levels = { 14, 24, 34, 44, 54, 60 }, bless = "wisdom", link = "Wisdom" },
    { 25899, "group", levels = { 60 }, bless = "sanctuary", greater = true, link = "Sanctuary" },
    { 25895, "group", levels = { 60 }, bless = "salvation", greater = true, link = "Salvation" },
    { 25890, "group", levels = { 60 }, bless = "light", greater = true, link = "Light" },
    { 20911, "group", levels = { 30, 40, 50, 60 }, bless = "sanctuary", link = "Sanctuary" },
    { 1038, "group", levels = { 26 }, bless = "salvation", link = "Salvation" },
    { 19977, "group", levels = { 40, 50, 60 }, bless = "light", link = "Light" },
    { 1044, "group", levels = { 18 }, skip = ALL, chain = "PaladinHand" },
    { 1022, "group", levels = { 10, 24, 38 }, skip = ALL, chain = "PaladinHand" },
    { 6940, "group", levels = { 46 }, skip = ALL, chain = "PaladinHand" },
    { 20375, "self", chain = "PaladinSeal" },
    { 20164, "self", chain = "PaladinSeal" },
    { 21084, "self", chain = "PaladinSeal" },
    { 20166, "self", chain = "PaladinSeal" },
    { 20165, "self", chain = "PaladinSeal" },
    { 21082, "self", chain = "PaladinSeal" },
    { 1311649, "self", chain = "PaladinSeal" },
    { 465, "self", aura = "devotion" },
    { 7294, "self", aura = "retribution" },
    { 19891, "self", aura = "fire" },
    { 19888, "self", aura = "frost" },
    { 19876, "self", aura = "shadow" },
    { 20218, "self", aura = "sanctity" },
    { 25780, "self" },
    { 20925, "self" },
  },
  MAGE = {
    { 1459, "group", levels = { 1, 14, 28, 42, 56 }, skip = NOT_MELEE, link = "Intellect", chain = "Intellect" },
    { 23028, "group", single = 1459, levels = { 56 }, skip = NOT_MELEE, link = "Intellect", chain = "Intellect" },
    { 7302, "self", chain = "MageArmor" },
    { 168, "self", chain = "MageArmor" },
    { 6117, "self", chain = "MageArmor" },
    { 1463, "self" }, { 11426, "self" }, { 543, "self" }, { 6143, "self" },
    { 1008, "group", levels = { 18, 30, 42, 54 }, skip = NOT_MELEE },
    { 604, "group", levels = { 12, 24, 36, 48, 60 }, skip = NOT_MELEE },
    { 12042, "self" }, { 12043, "self" }, { 12472, "self" },
    { 587, "self", conjure = { 5349, 1113, 1114, 1487, 8075, 8076, 22895 } },
    { 5504, "self", conjure = { 5350, 2288, 2136, 3772, 8077, 8078, 8079 } },
    { 759, "self", conjure = { 5514 } },
    { 3552, "self", conjure = { 5513 } },
    { 10053, "self", conjure = { 8007 } },
    { 10054, "self", conjure = { 8008 } },
  },
  DRUID = {
    { 1126, "group", levels = { 1, 10, 20, 30, 40, 50, 60 }, skip = "PET", link = "Wild", chain = "Wild" },
    { 21849, "group", single = 1126, levels = { 50, 60 }, skip = "PET", link = "Wild", chain = "Wild" },
    { 467, "group", levels = { 6, 14, 24, 34, 44, 54 }, skip = "PET" },
    { 22812, "self" }, { 16689, "self" },
    { 768, "self" }, { 24858, "self" }, { 5487, "self" }, { 9634, "self" },
    { 5225, "track", needs = 768, chain = "Tracking" },
    { 16864, "self" },
  },
  PRIEST = {
    { 1243, "group", party = 21562, levels = { 1, 12, 24, 36, 48, 60 }, skip = "PET", link = "Fortitude", chain = "Fortitude" },
    { 21562, "group", single = 1243, levels = { 48, 60 }, skip = "PET", link = "Fortitude", chain = "Fortitude" },
    { 14752, "group", levels = { 30, 40, 50, 60 }, skip = NOT_MELEE, link = "Spirit", chain = "Spirit" },
    { 27681, "group", single = 14752, levels = { 60 }, skip = NOT_MELEE, link = "Spirit", chain = "Spirit" },
    { 976, "group", levels = { 30, 42, 56 }, skip = "PET", link = "ShadowProt", chain = "ShadowProt" },
    { 27683, "group", single = 976, levels = { 56 }, skip = "PET", link = "ShadowProt", chain = "ShadowProt" },
    { 6346, "group", levels = { 20 }, skip = "PET" },
    { 14751, "self" }, { 588, "self" }, { 15286, "self" }, { 15473, "self" },
    { 17, "group", levels = { 6, 12, 18, 24, 30, 36, 42, 48, 54, 60 }, skip = ALL },
    { 2651, "self" }, { 13896, "self" }, { 18137, "self" }, { 2652, "self" },
  },
  WARRIOR = {
    { 2457, "stance", chain = "Stance" },
    { 71, "stance", chain = "Stance" },
    { 2458, "stance", chain = "Stance" },
    { 5242, "self" }, { 18499, "self" }, { 2565, "self" }, { 2687, "self" },
  },
  SHAMAN = {
    { 324, "self", chain = "ShamanShield" },
    { 408510, "self", chain = "ShamanShield" },
    { 8232, "imbue" }, { 8024, "imbue" }, { 8033, "imbue" }, { 8017, "imbue" },
    { 131, "group", levels = { 22 } },
    { 546, "group", levels = { 28 } },
  },
  HUNTER = {
    { 19506, "self" }, { 3045, "self" },
    { 13165, "self", chain = "Aspect" }, { 13163, "self", chain = "Aspect" }, { 20043, "self", chain = "Aspect" },
    { 13161, "self", chain = "Aspect" }, { 5118, "self", chain = "Aspect" }, { 13159, "self", chain = "Aspect" },
    { 982, "self", pet = "revive" },
    { 883, "self", pet = "summon" },
  },
  WARLOCK = {
    { 706, "self" }, { 687, "self" }, { 19028, "self" }, { 5500, "self" },
    { 5697, "group", levels = { 16 }, skip = "PET" },
    { 6512, "group", levels = { 26 }, skip = "PET" },
    { 132, "group", levels = { 26 }, skip = "PET" },
    { 1122, "self", pet = "summon" }, { 691, "self", pet = "summon" }, { 688, "self", pet = "summon" },
    { 712, "self", pet = "summon" }, { 713, "self", pet = "summon" }, { 697, "self", pet = "summon" },
    { 6201, "self", shard = true, conjure = { 5512, 5511, 5509, 5510, 9421 } },
    { 693, "self", shard = true, conjure = { 5232, 16892, 16893, 16895, 16896 } },
    { 2362, "self", shard = true, conjure = { 5522, 13602, 13603 } },
    { 6366, "self", shard = true, conjure = { 1254, 13699, 13700, 13701 } },
  },
  ROGUE = {
    { 1784, "self" }, { 13877, "self" }, { 5171, "self" }, { 5277, "self" },
  },
}

-- Racials: listed only when the character knows them.
D.racial = {
  { 20594, "self" }, { 20572, "self" }, { 26297, "self" }, { 7744, "self" }, { 20549, "self" },
  { 1259416, "self" }, { 1259705, "self" }, { 1259686, "self" },
}

D.tracking = {
  { 2580, "track", chain = "Tracking" }, { 2383, "track", chain = "Tracking" }, { 2481, "track", chain = "Tracking" },
  { 19883, "track", chain = "Tracking" }, { 1494, "track", chain = "Tracking" }, { 19884, "track", chain = "Tracking" },
  { 19885, "track", chain = "Tracking" }, { 19880, "track", chain = "Tracking" }, { 19878, "track", chain = "Tracking" },
  { 19882, "track", chain = "Tracking" }, { 19879, "track", chain = "Tracking" },
}

-- Weapon items, one row per family; the best one in the bags is used (items listed weakest first).
D.weapon = {
  { items = { 2862, 2863, 2871, 7964, 12404, 18262 } },
  { items = { 3239, 3240, 3241, 7965, 12643 } },
  { items = { 3824 } },
  { items = { 3829 } },
  { items = { 20745, 20747, 20748 } },
  { items = { 20744, 20746, 20750, 20749 } },
  { items = { 1254, 13699, 13700, 13701 }, class = "WARLOCK" },
  { items = { 5522, 13602, 13603 }, class = "WARLOCK" },
  { items = { 6947, 6949, 6950, 8926, 8927, 8928 }, class = "ROGUE" },
  { items = { 10918, 10920, 10921, 10922 }, class = "ROGUE" },
  { items = { 5237, 6951, 9186 }, class = "ROGUE" },
  { items = { 2892, 2893, 8984, 8985, 20844 }, class = "ROGUE" },
  { items = { 3775, 3776 }, class = "ROGUE" },
}
-- Forever: Mage Comprehension imbue scrolls.
for _, id in ipairs({ 277502, 277500, 277501, 277494, 277497, 277495, 277496, 277498, 277486, 277485, 277487,
  277488, 277489, 274947, 275067 }) do
  D.weapon[#D.weapon + 1] = { items = { id }, class = "MAGE" }
end
for _, family in ipairs(D.weapon) do family.kind = "item" end

D.SHARD = 6265
D.FOOD, D.DRINK = 433, 430 -- every food and drink in Classic uses these aura names
D.SLEEPING_BAG = 1331671 -- "Resting": only up while lying in a sleeping bag, not in inns or cities

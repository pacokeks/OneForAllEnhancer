local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL) then return end

-- Static data of the Healer frames: class, power and debuff colours, debuff priorities, unit sections, click keys.
local H = {}
enhancer.Healer = H

H.CLASS_COLOURS = {
  WARRIOR = { 0.78, 0.61, 0.43 }, PALADIN = { 0.96, 0.55, 0.73 }, HUNTER = { 0.67, 0.83, 0.45 },
  ROGUE = { 1, 0.96, 0.41 }, PRIEST = { 1, 1, 1 }, SHAMAN = { 0.14, 0.35, 1 }, MAGE = { 0.41, 0.8, 0.94 },
  WARLOCK = { 0.58, 0.51, 0.79 }, DRUID = { 1, 0.49, 0.04 }, DEATHKNIGHT = { 0.78, 0.04, 0.04 },
}
H.FALLBACK_CLASS = "WARRIOR" -- an unknown class (or a pet) gets this colour

-- by UnitPowerType index
H.POWER_COLOURS = { [0] = { 0, 0, 1 }, [1] = { 1, 0, 0 }, [2] = { 1, 0.5, 0.25 }, [3] = { 1, 1, 0 } }

-- Debuff types: lower priority wins; colour tints the bar and the icon border.
H.DEBUFFS = {
  Magic = { priority = 5, colour = { 0.26, 0.33, 0.83 } },
  Curse = { priority = 6, colour = { 0.83, 0.43, 0.09 } },
  Disease = { priority = 7, colour = { 0.55, 0.19, 0.7 } },
  Poison = { priority = 8, colour = { 0.12, 0.46, 0.24 } },
  Bleed = { priority = 9, colour = { 0.58, 0.02, 0.02 } },
}
H.OTHER_DEBUFF_PRIORITY = 15 -- a debuff without a type, or one this class cannot remove

-- Debuff types each class can remove (Classic spells).
H.DISPELS = {
  PRIEST = { Magic = true, Disease = true }, PALADIN = { Magic = true, Poison = true, Disease = true },
  DRUID = { Curse = true, Poison = true }, MAGE = { Curse = true }, SHAMAN = { Poison = true, Disease = true },
}

-- Unit sections in display order. A member is shown in the first enabled section that holds them.
local function N(s) return s end
H.SECTIONS = {
  { key = "healerSelf", label = N"Myself" },
  { key = "healerTanks", label = N"Main tanks" },
  { key = "healerHealers", label = N"Healers" },
  { key = "healerGroup", label = N"My group" },
  { key = "healerRaid", label = N"Raid" },
  { key = "healerPets", label = N"Pets" },
  { key = "healerTarget", label = N"Target" },
  { key = "healerTargetTarget", label = N"Target of target" },
  { key = "healerFocus", label = N"Focus" },
  { key = "healerFocusTarget", label = N"Target of focus" },
}

-- Click binding keys: modifier .. button, e.g. "ShiftLeft".
H.MODIFIERS = { "", "Shift", "Ctrl", "Alt", "Alt-Shift", "Ctrl-Shift", "Alt-Ctrl", "Alt-Ctrl-Shift" }
H.BUTTONS = { "Left", "Right", "Middle", "Button4", "Button5" }
-- Commands are stored as "C:<letter>".
H.COMMANDS = {
  A = { kind = "target", label = N"Target" },
  B = { kind = "assist", label = N"Assist" },
  C = { kind = "focus", label = N"Focus" },
  D = { kind = "menu", label = N"Menu" },
  F = { kind = "stop", label = N"Stop casting" },
}

-- Status texts of a bar; the healerStatusHidden setting lists the keys switched off.
H.STATUSES = {
  { key = "OOR", label = N"OOR: out of range" }, { key = "DC", label = N"DC: offline" },
  { key = "RIP", label = N"RIP, GHOST: dead" }, { key = "RES", label = N"RES: being resurrected" },
  { key = "SUM", label = N"SUM: summon waiting" },
}

-- Roles with an icon on the bar; the healerRoleIconsHidden setting lists the keys switched off.
H.ROLES = {
  { key = "TANK", label = N"Tanks", atlas = "UI-LFG-RoleIcon-Tank-Micro-GroupFinder" },
  { key = "HEALER", label = N"Healers", atlas = "UI-LFG-RoleIcon-Healer-Micro-GroupFinder" },
  { key = "DAMAGER", label = N"Damage dealers", atlas = "UI-LFG-RoleIcon-DPS-Micro-GroupFinder" },
}

-- The parts of a bar's tooltip, in their order; the healerTooltipHidden setting lists the keys switched off.
H.TOOLTIP_PARTS = {
  { key = "heading", label = N"Name, level and class" }, { key = "health", label = N"Zone and health" },
  { key = "power", label = N"Power" }, { key = "mana", label = N"Your mana" },
  { key = "debuffs", label = N"Debuffs you can remove" }, { key = "buff", label = N"Missing watched buff" },
  { key = "clicks", label = N"Click spells" }, { key = "costs", label = N"Spell costs" },
}

-- Bar textures and fonts (Blizzard files only).
H.TEXTURES = {
  smooth = "Interface\\AddOns\\OneForAllEnhancer\\Assets\\HealerBar",
  raid = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill",
  blizzard = "Interface\\TargetingFrame\\UI-StatusBar",
  flat = "Interface\\Buttons\\WHITE8X8",
}
H.FONTS = {
  roboto = "Interface\\AddOns\\OneForAllEnhancer\\Assets\\Fonts\\Roboto-Medium.ttf", -- Apache 2.0, see its LICENSE
  arial = "Fonts\\ARIALN.TTF",
  friz = "Fonts\\FRIZQT__.TTF",
}

-- The buffs the buff row shows when you cast them: heals over time, shields, class buffs and defensive cooldowns,
-- with every rank. Other buffs you cast (food, scrolls, elixirs) stay off the bars.
H.WATCHED_BUFFS = {
  -- Priest: Renew, Power Word: Shield, Power Word: Fortitude, Inner Fire, Shadow Protection, Divine Spirit, Fade
  139, 6074, 6075, 6076, 6077, 6078, 10927, 10928, 10929, 25315,
  17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901,
  1243, 1244, 1245, 2791, 10937, 10938, 588, 602, 1006, 7128, 10951, 10952, 976, 10957, 10958,
  14752, 14818, 14819, 27841, 586, 9578, 9579, 9592, 10941, 10942,
  -- Priest: Fear Ward, Inner Focus, Power Infusion, Abolish Disease, Inspiration, Vampiric Embrace, Spirit of Redemption
  6346, 14751, 10060, 552, 14893, 15357, 15359, 15286, 27827,
  -- Druid: Rejuvenation, Regrowth, Frenzied Regeneration, Barkskin, Innervate
  774, 1058, 1430, 2090, 2091, 3627, 8910, 9839, 9840, 9841, 25299,
  8936, 8938, 8939, 8940, 8941, 9750, 9856, 9857, 9858, 22842, 22895, 22896, 22812, 29166,
  -- Paladin: Flash of Light, Divine Shield, Divine Protection, Blessing of Freedom and Sacrifice, Divine Favor and
  -- Intervention
  19750, 19939, 19940, 19941, 19942, 19943, 642, 1020, 498, 5573, 1044, 6940, 20729, 20216, 19752,
  -- Mage: armors, Ice Barrier, Mana Shield, Dampen Magic, Slow Fall, Evocation, Arcane Power
  168, 7300, 7301, 7302, 7320, 10219, 10220, 6117, 22782, 22783, 11426, 13031, 13032, 13033,
  1463, 8494, 8495, 10191, 10192, 10193, 604, 8450, 8451, 10173, 10174, 130, 12051, 12042,
  -- Hunter: Mend Pet, Deterrence; Warrior: Shield Wall, Last Stand; Rogue: Vanish, Evasion, Feint; Stoneform
  136, 3111, 3661, 3662, 13542, 13543, 13544, 19263, 871, 12975, 12976,
  1856, 1857, 11327, 11329, 5277, 1966, 6768, 8637, 11303, 25302, 7020, 20594,
  -- Other spells with the same names: the buff on the target often has another ID than the cast (WoW Forever client data)
  890, 8362, 11640, 22168, 23895, 25058, 27606, 28807, 425268, 425269, 425270, 425271, 425272, 425273, 425274,
  425275, 425276, 425277, 438341, 450658, 1232734, 1236151, 1289450, 11647, 11835, 11974, 17139, 20697, 22187,
  27607, 437930, 1226566, 1236154, 10939, 10940, 13864, 23947, 23948, 624, 1254, 977, 1279, 7235, 7241, 7242,
  7243, 7244, 16874, 17548, 16875, 12685, 20672, 1292765, 459699, 14892, 15290, 461966, 1237618, 20711, 27792,
  27795, 8070, 9842, 9843, 12160, 15981, 20664, 20701, 25972, 27532, 28716, 28722, 28723, 28724, 417057, 417058,
  417059, 417060, 417061, 417062, 417063, 417064, 417065, 417066, 417068, 1219706, 1219707, 1219708, 1236307,
  1242979, 1280564, 1308568, 1310499, 1310502, 1317516, 16561, 20665, 22373, 22695, 27637, 28744, 436937, 436938,
  436939, 436940, 436942, 436943, 436944, 436945, 436946, 1306482, 22845, 428708, 20655, 428713, 1289128, 456195,
  19993, 25514, 412020, 1313342, 1313343, 1313344, 1313345, 1313346, 659, 13874, 13007, 27778, 27779, 458312,
  458371, 1213300, 19753, 1200, 12544, 12556, 15784, 18100, 506, 1213278, 17740, 17741, 412116, 412118, 412120,
  412121, 412122, 412123, 12438, 1317675, 28763, 456397, 1303599, 430952, 1117, 15062, 29061, 1277424, 24223,
  24228, 24229, 24230, 24231, 24232, 24233, 24699, 24700, 27617, 457437, 1231389, 1234595, 1285372, 4086, 15087,
  25976,
}

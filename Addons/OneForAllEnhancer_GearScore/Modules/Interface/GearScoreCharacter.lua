-- GearScore in the character window (C): item level and score on each equipped slot, its enchant beside it, the
-- total next to the main hand slot. Only adds font strings to Blizzard's slot buttons; their scripts stay untouched.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local GS = enhancer.GearScore
if not (GS and FLT and FLT.QoL and FLT.QoL.On and FLT.L and CreateFrame and WrapTextInColorCode) then return end

local Q, L = FLT.QoL, FLT.L
-- slot name and where its enchant goes: right of the left column, left of the right column, above the weapons
local SLOTS = { { "Head", "L" }, { "Neck", "L" }, { "Shoulder", "L" }, { "Back", "L" }, { "Chest", "L" }, { "Wrist", "L" },
  { "Hands", "R" }, { "Waist", "R" }, { "Legs", "R" }, { "Feet", "R" }, { "Finger0", "R" }, { "Finger1", "R" },
  { "Trinket0", "R" }, { "Trinket1", "R" }, { "MainHand", "W" }, { "SecondaryHand", "W" }, { "Ranged", "W" } }
local ENCHANT_WIDTH = 90
local LABEL_COLOR = "ffa3afbf" -- grey-blue labels in front of the numbers
local labels, total = {}, nil -- [slot button] = { level, score, enchant }; total = { score, level }

local function text(parent, font, point, relPoint, x, y)
  local fs = parent:CreateFontString(nil, "OVERLAY", font)
  fs:SetPoint(point, parent, relPoint, x, y)
  return fs
end

local function enchantText(button, side)
  local fs = side == "L" and text(button, nil, "LEFT", "RIGHT", 6, 0)
    or side == "R" and text(button, nil, "RIGHT", "LEFT", -6, 0) or text(button, nil, "BOTTOM", "TOP", 0, 2)
  fs:SetFont(STANDARD_TEXT_FONT, 10, "")
  fs:SetTextColor(0.5, 0.85, 0.5)
  fs:SetWidth(side == "W" and button:GetWidth() or ENCHANT_WIDTH)
  fs:SetJustifyH(side == "L" and "LEFT" or side == "R" and "RIGHT" or "CENTER")
  fs:SetWordWrap(true)
  return fs
end

local function refresh()
  if not (CharacterFrame and CharacterFrame:IsShown()) then return end
  local onSlots, onEnchants = Q.Get("gearScoreSlots"), Q.Get("gearScoreEnchants")
  local showLevel = onSlots and Q.Get("gsSlotLevel")
  local showScore = onSlots and Q.Get("gsSlotScore")
  for _, slot in ipairs(SLOTS) do
    local button = _G["Character" .. slot[1] .. "Slot"]
    if button then
      local l = labels[button]
      if not l then
        l = { level = text(button, "NumberFontNormal", "BOTTOMRIGHT", "BOTTOMRIGHT", -1, 2),
          score = text(button, "NumberFontNormal", "TOPLEFT", "TOPLEFT", 1, -2), enchant = enchantText(button, slot[2]) }
        labels[button] = l
      end
      local link = GetInventoryItemLink("player", button:GetID())
      l.enchant:SetText(onEnchants and GS.Enchant("player", button:GetID()) or "")
      local score, level, quality
      if showLevel or showScore then score, level, quality = GS.Item(link) end
      local c = score and ITEM_QUALITY_COLORS[quality] or ITEM_QUALITY_COLORS[1]
      l.level:SetText(showLevel and score and level or "")
      l.score:SetText(showScore and score or "")
      l.score:SetTextColor(c.r, c.g, c.b)
    end
  end
  local mainHand = CharacterMainHandSlot
  if not mainHand then return end
  if not total then
    total = { score = mainHand:CreateFontString(nil, "OVERLAY"), level = mainHand:CreateFontString(nil, "OVERLAY") }
    total.score:SetFont(STANDARD_TEXT_FONT, 15, "")
    total.level:SetFont(STANDARD_TEXT_FONT, 15, "")
    total.level:SetTextColor(0.89, 0.91, 0.94)
  end
  -- centred in the gap between the left slot column and the main hand, a little to the left; the two lines 16 apart
  local wrist, left = CharacterWristSlot, mainHand:GetLeft()
  local x = wrist and wrist:GetRight() and left and (wrist:GetRight() - left) / 2 - 30 or -60
  total.score:ClearAllPoints(); total.score:SetPoint("CENTER", mainHand, "LEFT", x, -8)
  total.level:ClearAllPoints(); total.level:SetPoint("CENTER", mainHand, "LEFT", x, -24)
  local on = Q.Get("gearScoreTotal")
  local score, level = GS.Unit("player")
  total.score:SetText(on and Q.Get("gsTotalScore") and WrapTextInColorCode(L["GS"], LABEL_COLOR) .. "  " .. score or "") -- the label keeps its own colour, the number takes the tier's
  total.score:SetTextColor(GS.Color(score))
  total.level:SetText(on and Q.Get("gsTotalLevel") and WrapTextInColorCode(L["iLvl"], LABEL_COLOR) .. "  " .. level or "")
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED") -- gear that was not cached yet
events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" and CharacterFrame then CharacterFrame:HookScript("OnShow", refresh) end
  refresh()
end)
Q.On("gearScoreSlots", refresh)
Q.On("gsSlotLevel", refresh)
Q.On("gsSlotScore", refresh)
Q.On("gearScoreTotal", refresh)
Q.On("gsTotalLevel", refresh)
Q.On("gsTotalScore", refresh)
Q.On("gearScoreEnchants", refresh)

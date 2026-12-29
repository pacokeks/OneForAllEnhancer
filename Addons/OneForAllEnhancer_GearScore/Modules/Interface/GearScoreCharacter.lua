-- GearScore in the character and inspect windows: item level and score on each equipped slot, its enchant beside it, the
-- total next to the main hand slot. Only adds font strings to Blizzard's slot buttons; their scripts stay untouched.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local GS = enhancer.GearScore
if not (GS and FLT and FLT.QoL and FLT.QoL.On and FLT.L and CreateFrame and WrapTextInColorCode) then return end

local Q, L = FLT.QoL, FLT.L
local isSecret = FLT.IsSecret or function() return false end
-- slot name and where its enchant goes: right of the left column, left of the right column, above the weapons
local SLOTS = { { "Head", "L" }, { "Neck", "L" }, { "Shoulder", "L" }, { "Back", "L" }, { "Chest", "L" }, { "Wrist", "L" },
  { "Hands", "R" }, { "Waist", "R" }, { "Legs", "R" }, { "Feet", "R" }, { "Finger0", "R" }, { "Finger1", "R" },
  { "Trinket0", "R" }, { "Trinket1", "R" }, { "MainHand", "W" }, { "SecondaryHand", "W" }, { "Ranged", "W" } }
local ENCHANT_WIDTH = 90
local LABEL_COLOR = "ffa3afbf" -- grey-blue labels in front of the numbers
local labels, totals = {}, {} -- [slot button] = { level, score, enchant }; total = { score, level }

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

local character = { slots = "gearScoreSlots", level = "gsSlotLevel", score = "gsSlotScore", enchants = "gearScoreEnchants",
  total = "gearScoreTotal", average = "gsTotalLevel", sum = "gsTotalScore" }
local inspect = { enabled = "gsInspect", slots = "gsInspectSlots", level = "gsInspectSlotLevel", score = "gsInspectSlotScore",
  enchants = "gsInspectEnchants", total = "gsInspectTotal", average = "gsInspectTotalLevel", sum = "gsInspectTotalScore" }

-- EllesmereUI's character and inspect windows keep Blizzard's slots but write their own texts beside them.
-- Returns whether they are in use and whether they show the enchants. Everything is on unless its option is false.
local function ellesmere(prefix)
  local EUI, db = EllesmereUI, EllesmereUIDB or {}
  if not (EUI and EUI.IS_FOREVER and EUI.BlizzWindowSkinsKilled) or EUI.BlizzWindowSkinsKilled() then return false, false end
  local own = prefix == "Character"
  if db[own and "themedCharacterSheet" or "themedInspectSheet"] == false then return false, false end
  return true, db[own and "showEnchants" or "inspectShowEnchants"] ~= false
end

local function draw(prefix, unit, keys)
  local themed, theirEnchants = ellesmere(prefix)
  local showLevel = unit and Q.Get(keys.slots) and Q.Get(keys.level)
  local showScore = unit and Q.Get(keys.slots) and Q.Get(keys.score)
  local onEnchants = unit and Q.Get(keys.enchants) and not theirEnchants
  for _, slot in ipairs(SLOTS) do
    local button = _G[prefix .. slot[1] .. "Slot"]
    if button then
      local l = labels[button]
      if not l then
        l = { level = text(button, "NumberFontNormal", "BOTTOMRIGHT", "BOTTOMRIGHT", -1, 2),
          score = text(button, "NumberFontNormal", "TOPLEFT", "TOPLEFT", 1, -2), enchant = enchantText(button, slot[2]) }
        labels[button] = l
      end
      local link = unit and GetInventoryItemLink(unit, button:GetID())
      if isSecret(link) then link = nil end
      l.enchant:SetText(onEnchants and link and GS.Enchant(unit, button:GetID()) or "")
      local score, level, quality
      if showLevel or showScore then score, level, quality = GS.Item(link) end
      local c = score and ITEM_QUALITY_COLORS[quality] or ITEM_QUALITY_COLORS[1]
      l.level:SetText(showLevel and score and level or "")
      l.score:SetText(showScore and score or "")
      l.score:SetTextColor(c.r, c.g, c.b)
    end
  end
  local mainHand = _G[prefix .. "MainHandSlot"]
  if not mainHand then return end
  local total = totals[mainHand]
  if not total then
    total = { score = mainHand:CreateFontString(nil, "OVERLAY"), level = mainHand:CreateFontString(nil, "OVERLAY") }
    totals[mainHand] = total
    total.score:SetFont(STANDARD_TEXT_FONT, 15, "")
    total.level:SetFont(STANDARD_TEXT_FONT, 15, "")
    total.level:SetTextColor(0.89, 0.91, 0.94)
  end
  total.score:ClearAllPoints()
  total.level:ClearAllPoints()
  if themed then -- its weapon texts fill that gap: one line below the slot
    total.level:SetPoint("TOPRIGHT", mainHand, "BOTTOMRIGHT", 0, -9)
    total.score:SetPoint("RIGHT", total.level, "LEFT", -10, 0)
  else
    -- centred in the gap between the left slot column and the main hand, a little to the left; the two lines 16 apart
    local wrist, left = _G[prefix .. "WristSlot"], mainHand:GetLeft()
    local x = wrist and wrist:GetRight() and left and (wrist:GetRight() - left) / 2 - 30 or -60
    total.score:SetPoint("CENTER", mainHand, "LEFT", x, -8)
    total.level:SetPoint("CENTER", mainHand, "LEFT", x, -24)
  end
  local score, level, loading
  if unit and Q.Get(keys.total) then score, level, loading = GS.Total(unit) end
  local on = score and (keys == character or (not loading and level > 0))
  total.score:SetText(on and Q.Get(keys.sum) and WrapTextInColorCode(L["GS"], LABEL_COLOR) .. "  " .. score or "") -- the label keeps its own colour, the number takes the tier's
  if on then total.score:SetTextColor(GS.Color(score)) end
  total.level:SetText(on and Q.Get(keys.average) and WrapTextInColorCode(L["iLvl"], LABEL_COLOR) .. "  " .. level or "")
end

local function refresh()
  if CharacterFrame and CharacterFrame:IsShown() then draw("Character", "player", character) end
end

local generation = 0
local function inspectGUID()
  if not (InspectFrame and InspectFrame:IsShown() and InspectFrame.unit) then return end
  local guid = UnitGUID(InspectFrame.unit)
  if not isSecret(guid) then return guid end
end

local function refreshInspect()
  if not (InspectFrame and InspectFrame:IsShown()) then return end
  local unit = Q.Get("gsInspect") and inspectGUID() and InspectFrame.unit
  if unit or labels[InspectMainHandSlot] then draw("Inspect", unit, inspect) end
end

-- Inspect links and enchant tooltips can arrive after INSPECT_READY.
local function inspectReady()
  generation = generation + 1
  local current, guid = generation, inspectGUID()
  refreshInspect()
  if not (guid and Q.Get("gsInspect") and C_Timer and C_Timer.After) then return end
  for i = 1, 3 do
    C_Timer.After(i * 0.4, function()
      if generation == current and inspectGUID() == guid then refreshInspect() end
    end)
  end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:RegisterEvent("INSPECT_READY")
events:SetScript("OnEvent", function(_, event, arg)
  if event == "PLAYER_LOGIN" or event == "ADDON_LOADED" then
    if InspectFrame then
      if event == "ADDON_LOADED" then events:UnregisterEvent("ADDON_LOADED") end
      InspectFrame:HookScript("OnShow", inspectReady)
      if InspectFrame:IsShown() then inspectReady() end
    elseif event == "PLAYER_LOGIN" then
      events:RegisterEvent("ADDON_LOADED")
    end
    if event == "ADDON_LOADED" then return end
    if CharacterFrame then CharacterFrame:HookScript("OnShow", refresh) end
  elseif event == "INSPECT_READY" then
    if not isSecret(arg) and arg and arg == inspectGUID() then inspectReady() end
    return
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    refreshInspect()
  end
  refresh()
end)
for _, key in pairs(character) do Q.On(key, refresh) end
for _, key in pairs(inspect) do Q.On(key, refreshInspect) end
Q.On("gsEnchanted", function()
  refresh()
  refreshInspect()
  if GS.Finder and GS.Finder.refresh then GS.Finder.refresh() end
end)

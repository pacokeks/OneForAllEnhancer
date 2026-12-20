-- Hunter range bar: melee, dead zone, shooting range or too far, from spell range checks.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CreateFrame and UIParent) then return end

local Q, L = FLT.QoL, FLT.L
local setting, position = "hunterRangeBar", "hunterRangePos"
local AUTO_SHOT, RAPTOR_STRIKE = 75, 2973
local function N(s) return s end -- marks a text that is translated where it is shown
local names = { melee = N"MELEE", dead = N"DEAD ZONE", range = N"IN RANGE", far = N"TOO FAR" }
local colors = {
  melee = { 0.2, 0.45, 1 }, dead = { 0.85, 0.12, 0.12 }, range = { 0.15, 0.7, 0.2 }, far = { 0.45, 0.45, 0.45 },
}
local HR = {}
enhancer.HunterRange = HR

-- WoW Forever gives no exact distance, so zones come from spell range checks and are shown as brackets.
function HR.Classify(melee, ranged, near10, near28, max, last)
  if melee then return "melee", "0–5" end
  if ranged then
    if near28 == true and max > 28 then return "range", "8–28" end
    if near28 == false then return "range", "28–" .. max end
    return "range", "8–" .. max
  end
  if melee == nil and ranged == nil then return end
  local dead = near10
  if dead == nil then dead = last == "melee" or last == "dead" end
  if dead then return "dead", "5–8" end
  return "far", max .. "+"
end

local function flag(value)
  if issecretvalue and issecretvalue(value) then return end
  if value == true or value == 1 then return true end
  if value == false or value == 0 then return false end
end

local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  return GetSpellInfo and (GetSpellInfo(id))
end

local function inRange(id)
  local name = spellName(id)
  if not name then return end
  local check = (C_Spell and C_Spell.IsSpellInRange) or IsSpellInRange
  return check and flag(check(name, "target"))
end

local function near(index)
  return CheckInteractDistance and flag(CheckInteractDistance("target", index))
end

local function maxRange()
  local max
  if C_Spell and C_Spell.GetSpellInfo then
    local info = C_Spell.GetSpellInfo(AUTO_SHOT)
    max = type(info) == "table" and info.maxRange
  elseif GetSpellInfo then
    max = select(6, GetSpellInfo(AUTO_SHOT))
  end
  if type(max) ~= "number" or (issecretvalue and issecretvalue(max)) or max <= 8 then return 35 end
  return math.floor(max + 0.5)
end

local bar, last, elapsed = nil, nil, 0

local function place()
  local offset = Q.Get(position) or { 0, -180 }
  bar:ClearAllPoints()
  bar:SetPoint("CENTER", UIParent, "CENTER", offset[1], offset[2])
end

local update
local function build()
  bar = CreateFrame("Frame", nil, UIParent)
  bar:SetSize(150, 22)
  bar:SetFrameStrata("MEDIUM")
  bar:SetClampedToScreen(true)
  bar:SetMovable(true)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar.fill = bar:CreateTexture(nil, "BACKGROUND")
  bar.fill:SetAllPoints()
  bar.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
  bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  bar.text:SetPoint("CENTER")
  bar:SetScript("OnDragStart", function(self)
    if IsShiftKeyDown() then self.moving = true; self:StartMoving() end
  end)
  bar:SetScript("OnDragStop", function(self)
    if not self.moving then return end
    self.moving = nil
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    local cx, cy = UIParent:GetCenter()
    Q.Set(position, { math.floor(x - cx + 0.5), math.floor(y - cy + 0.5) })
    place()
  end)
  bar:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed >= 0.1 then elapsed = 0; FLT.SafeCall("HunterRange", update) end
  end)
  place()
end

function update()
  local _, class = UnitClass("player")
  if not (Q.Get(setting) and class == "HUNTER" and UnitExists("target") and UnitCanAttack("player", "target")
    and not UnitIsDeadOrGhost("target")) then
    last = nil
    if bar then bar:Hide() end
    return
  end
  if not bar then build() end
  local zone, yards = HR.Classify(inRange(RAPTOR_STRIKE), inRange(AUTO_SHOT), near(3), near(4), maxRange(), last)
  last = zone
  -- Keep the bar shown while the target is valid so OnUpdate keeps polling.
  bar:SetAlpha(zone and 1 or 0)
  if zone then
    local color = colors[zone]
    bar.fill:SetVertexColor(color[1], color[2], color[3], 0.75)
    bar.text:SetText(L["%s  %s yd"]:format(L[names[zone]], yards))
  end
  bar:Show()
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function() last = nil; FLT.SafeCall("HunterRange", update) end)
Q.On(setting, function() FLT.SafeCall("HunterRange", update) end)

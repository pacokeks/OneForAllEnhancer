local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and H) then return end

-- Texts and colours of a bar. Health values may be secret on WoW Forever (in combat): they only go into native sinks
-- (AbbreviateNumbers, format, StatusBar) and are never compared here.

H.DEAD_TAG, H.OFFLINE_TAG = "RIP", "DC"

-- decimals for the "healerNumbers" setting; "auto" picks 0-2 by size (123K, 12.3K, 1.23K), "full" shows 12345
local PLACES = { auto = 9, ["0"] = 0, ["1"] = 1, ["2"] = 2, ["3"] = 3, full = -1 }

local formats = {}
-- The breakpoint table AbbreviateNumbers takes for a number of decimals.
function H.NumberOptions(places)
  if formats[places] then return formats[places] end
  local data = {}
  for i, magnitude in ipairs({ 1e12, 1e9, 1e6, 1e3 }) do
    local suffix = ({ "T", "B", "M", "K" })[i]
    local steps = places > 3 and { { 100, 0 }, { 10, 1 }, { 1, 2 } } or { { 1, places } }
    for _, step in ipairs(steps) do
      local fraction = 10 ^ step[2]
      data[#data + 1] = { breakpoint = magnitude * step[1], abbreviation = suffix, abbreviationIsGlobal = false,
        significandDivisor = magnitude / fraction, fractionDivisor = fraction }
    end
  end
  formats[places] = { breakpointData = data }
  return formats[places]
end

function H.Number(amount, setting, api)
  api = api or _G
  local places = PLACES[setting] or 9
  if places < 0 or not api.AbbreviateNumbers then return string.format("%d", amount) end
  return api.AbbreviateNumbers(amount, H.NumberOptions(places))
end

-- 0-1 scaled to 0-100, for the client's percent functions
local percentCurve
local function scaleCurve(api)
  if not percentCurve and api.C_CurveUtil and api.Enum then
    percentCurve = api.C_CurveUtil.CreateCurve()
    percentCurve:SetType(api.Enum.LuaCurveType.Linear)
    percentCurve:AddPoint(0, 0)
    percentCurve:AddPoint(1, 100)
  end
  return percentCurve
end

local function percent(unit, api)
  if api.UnitHealthPercent and scaleCurve(api) then return api.UnitHealthPercent(unit, true, percentCurve) end
  local max = api.UnitHealthMax(unit)
  return max > 0 and math.floor(api.UnitHealth(unit) / max * 100) or 0
end
H.HealthPercent = percent

-- Power share in percent (0-100) of a power type; from the client while power is secret.
function H.PowerPercent(unit, kind, api)
  api = api or _G
  if api.UnitPowerPercent and scaleCurve(api) then return api.UnitPowerPercent(unit, kind, true, percentCurve) end
  local max = api.UnitPowerMax(unit, kind)
  return max > 0 and math.floor(api.UnitPower(unit, kind) / max * 100) or 0
end

-- Health colour from the client (red, yellow at 35%, green from 70%): works while health is secret.
local healthCurve
function H.NativeHealthColour(unit)
  if not (UnitHealthPercent and C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor) then return 0, 1, 0 end
  if not healthCurve then
    healthCurve = C_CurveUtil.CreateColorCurve()
    healthCurve:SetType(Enum.LuaCurveType.Linear)
    healthCurve:AddPoint(0, CreateColor(1, 0, 0))
    healthCurve:AddPoint(0.35, CreateColor(1, 1, 0))
    healthCurve:AddPoint(0.7, CreateColor(0, 1, 0))
  end
  return UnitHealthPercent(unit, true, healthCurve):GetRGB()
end

-- The health text of a unit. kind: "current", "missing", "percent" or "none".
function H.HealthText(unit, kind, numbers, api)
  api = api or _G
  local secret = FLT.IsSecret or function() return false end -- a secret flag may not even be compared
  local online, dead = api.UnitIsConnected and api.UnitIsConnected(unit), api.UnitIsDeadOrGhost and api.UnitIsDeadOrGhost(unit)
  if not secret(online) and online == false then return kind == "none" and "" or H.OFFLINE_TAG end
  -- Return death separately so the view never compares potentially secret health text.
  if not secret(dead) and dead == true then return kind == "none" and "" or H.DEAD_TAG, true end
  if kind == "none" then return "" end
  if kind == "current" then return (H.Number(api.UnitHealth(unit), numbers, api)) end
  if kind == "missing" and api.UnitHealthMissing then
    return "-" .. H.Number(api.UnitHealthMissing(unit, false), numbers, api)
  end
  local places = PLACES[numbers] or 9
  local pattern = (places == 1 or places == 2) and ("%." .. places .. "f%%") or "%i%%"
  return string.format(pattern, percent(unit, api))
end

-- A name cut to at most `chars` letters (0 = no limit); UTF-8 safe.
function H.ShortName(name, chars)
  if type(name) ~= "string" or (FLT.IsSecret and FLT.IsSecret(name)) or not chars or chars <= 0 then return name end
  local out, count = {}, 0
  for letter in name:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    count = count + 1
    if count > chars then break end
    out[count] = letter
  end
  return table.concat(out)
end

-- Health colour from red (empty) over yellow (35%) to green (70% and more).
function H.HealthColour(pct)
  if pct >= 0.7 then return 0, 1, 0 end
  if pct >= 0.35 then return (0.7 - pct) / 0.35, 1, 0 end
  return 1, pct / 0.35, 0
end

-- Bar colour. mode: "class", "health", "custom" or "mix" (class colour, fading to white between 89% and 64% health,
-- then the health colour). pct is 0..1, or nil while health is secret: then the class colour is used.
function H.BarColour(mode, class, pct, custom)
  if mode == "custom" then return custom[1], custom[2], custom[3] end
  if mode == "class" or pct == nil then return class[1], class[2], class[3] end
  if mode == "health" then return H.HealthColour(pct) end
  local tenths = pct * 1000 -- per mille, not rounded: the client scales health to 0-1000 without rounding
  if tenths > 890 then return class[1], class[2], class[3] end
  if tenths > 640 then
    local white = (250 - (tenths - 640)) / 250
    return class[1] + (1 - class[1]) * white, class[2] + (1 - class[2]) * white, class[3] * pct
  end
  return H.HealthColour(pct)
end

function H.ClassColour(class)
  return H.CLASS_COLOURS[class or ""] or H.CLASS_COLOURS[H.FALLBACK_CLASS]
end

-- Aggro dots per top corner for a threat situation (UnitThreatSituation): 2 = about to pull or insecure tanking,
-- 3 = securely tanking; lower or unknown threat shows none.
function H.AggroDots(threat)
  return (threat or 0) >= 2 and math.min(threat, 3) or 0
end

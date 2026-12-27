local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and H) then return end

local function plain(value)
  if FLT.IsSecret and FLT.IsSecret(value) then return nil end
  return value
end

-- Whether a unit is in range: true, false or a secret boolean.
function H.RangeOf(unit)
  if plain(UnitIsUnit(unit, "player")) then return true end
  local inRange, checked = UnitInRange(unit)
  if FLT.IsSecret and FLT.IsSecret(inRange, checked) then return inRange end
  if checked == false or inRange == nil then return UnitIsVisible(unit) end -- may be secret too; H.FadeRange copes
  return inRange
end

-- Out-of-range and "healthy" dimming. Range may be secret in combat: the client then picks the alpha itself.
-- Far units fade their bars to the out-of-range alpha but keep names, numbers and icons readable (at least 75%):
-- the button gets the text alpha, its bars the rest.
local TEXT_FAR = 0.75
-- `value` may be a secret boolean in combat: it must not be compared or tested, only handed to SetAlphaFromBoolean.
local function fade(part, value, secret, alpha)
  if not secret then part:SetAlpha(value and 1 or alpha)
  elseif part.SetAlphaFromBoolean then part:SetAlphaFromBoolean(value, 1, alpha)
  else part:SetAlpha(1) end
end
-- Runs for every bar five times a second: no temporary tables.
function H.FadeRange(button, value, far)
  local text = math.max(far, TEXT_FAR)
  local secret = FLT.IsSecret and FLT.IsSecret(value)
  fade(button, value, secret, text)
  fade(button.health, value, secret, far / text)
  fade(button.power, value, secret, far / text)
  fade(button.edge, value, secret, far / text)
end

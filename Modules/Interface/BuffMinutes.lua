local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q = FLT and FLT.QoL
if not (Q and Q.Get and Q.On and FLT.L and hooksecurefunc and C_Timer and C_Timer.After) then return end

local L = FLT.L
local enabled, short, hookedFrame
local attached = {}
-- UpdateDuration runs every frame. Only inspect the tooltip of the hovered buff,
-- and remember the exact line we edited so a Blizzard refresh always wins.
local hours = { Stunde = true, Stunden = true, Std = true, hour = true, hours = true,
  hr = true, hrs = true, h = true, heure = true, heures = true, hora = true, horas = true,
  ["ч"] = true, ["час"] = true, ["часа"] = true, ["часов"] = true }
-- the word some languages put before the time ("Noch 2 Stunden"); a description line never matches as a whole
local lead = { [""] = true, Noch = true, Quedan = true, Queda = true, Restam = true, Resta = true,
  ["Осталось:"] = true, ["Осталось"] = true }
local owner, line, original, rendered, lastMinutes
local minuteUnits = { min = true, Min = true, ["мин"] = true }
local function secret(value)
  return issecretvalue and issecretvalue(value)
end
local function clear()
  if line then
    local text = line:GetText()
    if not secret(text) and text == rendered then line:SetText(original) end
  end
  owner, line, original, rendered, lastMinutes = nil, nil, nil, nil, nil
end
local function updateTooltip(button, minutes)
  if not GameTooltip or not GameTooltip.GetOwner or GameTooltip:GetOwner() ~= button then
    if owner == button then clear() end
    return
  end
  if line then
    local text = line:GetText()
    if owner == button and not secret(text) and text == rendered and minutes == lastMinutes then return end
    clear()
  end
  for i = GameTooltip:NumLines(), 2, -1 do
    local label = _G["GameTooltipTextLeft" .. i]
    local text = label and label:GetText()
    if not secret(text) and type(text) == "string" then
      local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\194\160", " "):gsub("\226\128\175", " ")
      local before, unit, rest = plain:match("^%s*([^%d]-)%s*%d+%s*([^%s%.]+)%.?%s*(.-)%s*$")
      if (minutes > 0 and hours[unit] or short and minuteUnits[unit]) and lead[before] and (rest == "" or rest == "remaining" or rest == "verbleibend"
          or rest == "restantes" or rest == "restante" or rest == "restants") then
        owner, line, original, lastMinutes = button, label, text, minutes
        if minuteUnits[unit] then
          rendered = text:gsub("%d+[%s\194\160\226\128\175]*" .. unit .. "%.?", L["%d m"]:format(plain:match("%d+")), 1)
        else
          rendered = text .. " " .. (short and L["(%d m)"] or L["(%d min)"]):format(minutes)
        end
        line:SetText(rendered)
        return
      end
    end
  end
end

local minutesFor = {} -- buff button -> minutes it shows (the pool is fixed, so nothing piles up)
local function showMinutes(button, seconds)
  if not enabled or button.isExample or button.auraType ~= "Buff" or button.unit ~= "player"
      or secret(seconds) or type(seconds) ~= "number" or seconds < (short and 60 or 3600) or seconds >= math.huge then
    minutesFor[button] = nil
    if owner == button then clear() end
    return
  end
  -- Zero keeps Blizzard's minute count and rounding for buffs under an hour.
  local minutes = seconds >= 3600 and math.ceil(seconds / 60) or 0
  minutesFor[button] = minutes
  updateTooltip(button, minutes)
  local label = button.Duration
  if minutes > 0 and label and label:IsShown() then
    label:SetFormattedText(short and L["%d m"] or L["%d min"], minutes)
  end
end

-- Duration can be rewritten after UpdateDuration. Keep Blizzard's displayed count.
local function watchLabel(button, label)
  local function shorten()
    if not enabled or not short or button.isExample or button.auraType ~= "Buff" or button.unit ~= "player" then return end
    local text = label:GetText()
    if secret(text) or type(text) ~= "string" then return end
    local count, unit = text:match("^%s*(%d+)[%s\194\160\226\128\175]*([^%s%.]+)%.?%s*$")
    if minuteUnits[unit] then label:SetText(L["%d m"]:format(tonumber(count))) end
  end
  hooksecurefunc(label, "SetText", shorten)
  hooksecurefunc(label, "SetFormattedText", shorten)
  shorten()
end

local function attach()
  if not enabled or not BuffFrame or not BuffFrame.auraFrames then return end
  for _, button in ipairs(BuffFrame.auraFrames) do
    if button.UpdateDuration and button.Duration then
      if not attached[button] then hooksecurefunc(button, "UpdateDuration", showMinutes) end
      if attached[button] ~= button.Duration then
        attached[button] = button.Duration
        watchLabel(button, button.Duration)
      end
    end
  end
end

local function apply()
  enabled = Q.Get("buffMinutes")
  short = Q.Get("buffMinutesShort")
  clear()
  if not enabled or not BuffFrame then return end
  if hookedFrame ~= BuffFrame and BuffFrame.UpdateAuraButtons then
    hookedFrame = BuffFrame
    hooksecurefunc(BuffFrame, "UpdateAuraButtons", attach)
  end
  attach()
end
-- The buff button rebuilds its tooltip after UpdateDuration, which put Blizzard's line back every time:
-- add the minutes again once the tooltip is built.
local function afterTooltip(tooltip)
  if not enabled or tooltip ~= GameTooltip then return end
  local button = tooltip:GetOwner()
  if minutesFor[button] then updateTooltip(button, minutesFor[button]) end
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
    and Enum.TooltipDataType.UnitAura then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.UnitAura, afterTooltip)
elseif GameTooltip then
  for _, method in ipairs({ "SetUnitAura", "SetUnitBuff" }) do
    if GameTooltip[method] then hooksecurefunc(GameTooltip, method, afterTooltip) end
  end
end

Q.On("buffMinutes", apply)
Q.On("buffMinutesShort", apply)
C_Timer.After(0, apply)

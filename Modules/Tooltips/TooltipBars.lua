local _, enhancer = ...
local T, tip = enhancer.TooltipView, GameTooltip
enhancer.TooltipView = nil
if not (T and UnitHealth and UnitHealthMax and UnitPower and UnitPowerMax and UnitPowerType) then return end
local Q, plain = enhancer.OneForAll.QoL, T.Plain
local holder, health, power, originalAlpha, unit, guid, colour, elapsed

local function bar()
  local b = CreateFrame("StatusBar", nil, holder)
  b:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  b:SetMinMaxValues(0, 1)
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0.03, 0.03, 0.03, 0.95)
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.label:SetPoint("CENTER")
  b.label:SetShadowOffset(1, -1)
  return b
end

local function update(b, key, value, max, rgb, offset)
  value, max = plain(value), plain(max)
  if not value or not max or max <= 0 then b:Hide(); b.current = nil; return offset end
  local ratio = math.max(0, math.min(1, value / max))
  local height = Q.Get(key .. "Height")
  b:SetHeight(height)
  b:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -offset)
  b:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, -offset)
  if key == "tipHealth" and Q.Get("tipHealthAlt") then
    if Q.Get("tipHealthMode") == "gradient" then
      rgb = {r = math.min(1, 2 - 2*ratio), g = math.min(1, 2*ratio), b = 0.1}
    else rgb = colour end
  end
  if rgb then b:SetStatusBarColor(rgb.r, rgb.g, rgb.b)
  elseif key == "tipHealth" then b:SetStatusBarColor(0.15, 0.7, 0.25)
  else b:SetStatusBarColor(0.2, 0.5, 1) end
  local text = Q.Get(key .. "Text") and (value .. " / " .. max) or ""
  if Q.Get(key .. "Pct") then text = text .. (text ~= "" and "  " or "") .. math.floor(100*ratio + 0.5) .. "%" end
  b.label:SetText(text)
  b.label:SetScale(math.min(1, height / 12))
  if not b.current or not Q.Get("tipSmooth") then
    b.current = ratio
    b:SetValue(ratio)
  end
  if b.target ~= ratio then
    b.start, b.target, b.time = b.current, ratio, 0
  end
  b:Show()
  return offset + height + 1
end

local function animate(b, dt)
  if not b.current or b.current == b.target then return end
  b.time = b.time + dt
  local fraction = math.min(1, b.time * 1000 / Q.Get("tipDuration"))
  b.current = fraction == 1 and b.target or b.start + (b.target - b.start) * fraction
  b:SetValue(b.current)
end

function T.HideBars()
  if not holder then return end
  holder:Hide()
  health:Hide()
  power:Hide()
  health.current, power.current = nil, nil
  if originalAlpha then GameTooltipStatusBar:SetAlpha(originalAlpha); originalAlpha = nil end
end

local function refresh()
  if not plain(UnitExists(unit)) or plain(UnitGUID(unit)) ~= guid then T.HideBars(); return end
  local height = 0
  if Q.Get("tipHealth") then
    height = update(health, "tipHealth", UnitHealth(unit), UnitHealthMax(unit), nil, height)
  else health:Hide() end
  if GameTooltipStatusBar then
    if height > 0 and not originalAlpha then
      originalAlpha = GameTooltipStatusBar:GetAlpha()
      GameTooltipStatusBar:SetAlpha(0)
    elseif height == 0 and originalAlpha then
      GameTooltipStatusBar:SetAlpha(originalAlpha)
      originalAlpha = nil
    end
  end
  local gap = height == 0 and GameTooltipStatusBar and GameTooltipStatusBar:IsShown() and 12 or 1
  if Q.Get("tipPower") then
    local id, token = UnitPowerType(unit)
    id, token = plain(id), plain(token)
    if id then
      local rgb = PowerBarColor and (PowerBarColor[token] or PowerBarColor[id])
      height = update(power, "tipPower", UnitPower(unit, id), UnitPowerMax(unit, id), rgb, height)
    else power:Hide(); power.current = nil end
  else power:Hide() end
  holder:SetHeight(math.max(1, height))
  local above = (plain(tip:GetBottom()) or 100) < height + gap
  holder:ClearAllPoints()
  holder:SetPoint(above and "BOTTOMLEFT" or "TOPLEFT", tip, above and "TOPLEFT" or "BOTTOMLEFT", 2, above and 1 or -gap)
  holder:SetPoint(above and "BOTTOMRIGHT" or "TOPRIGHT", tip, above and "TOPRIGHT" or "BOTTOMRIGHT", -2, above and 1 or -gap)
end

function T.Bars(token, rgb)
  if not holder then
    holder = CreateFrame("Frame", nil, tip)
    health, power = bar(), bar()
    holder:SetScript("OnUpdate", function(_, dt)
      elapsed = elapsed + dt
      if elapsed >= 0.1 then elapsed = 0; refresh() end
      animate(health, dt)
      animate(power, dt)
    end)
  end
  elapsed, unit, guid, colour = 0, token, plain(UnitGUID(token)), rgb
  holder:Show()
  refresh()
end

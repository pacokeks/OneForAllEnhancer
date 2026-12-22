local _, enhancer = ...
local FLT, P = enhancer.OneForAll, enhancer.Priest
if not (FLT and P and FLT.QoL) then return end
local get = FLT.QoL.Get
local white = "Interface\\Buttons\\WHITE8X8"

local function layer(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints()
  return f
end

local function meter(parent)
  local bar = CreateFrame("StatusBar", nil, parent)
  bar:SetAllPoints()
  bar:SetStatusBarTexture(white)
  bar.tick = bar:CreateTexture(nil, "OVERLAY")
  bar.tick:SetPoint("TOP", bar:GetStatusBarTexture(), "TOPRIGHT")
  bar.tick:SetPoint("BOTTOM", bar:GetStatusBarTexture(), "BOTTOMRIGHT")
  return bar
end

local function badge(parent)
  local f = layer(parent)
  f.glow = f:CreateTexture(nil, "BACKGROUND")
  f.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  f.glow:SetBlendMode("ADD")
  f.glow:SetPoint("CENTER")
  f.image = f:CreateTexture(nil, "ARTWORK")
  f.image:SetAllPoints()
  f.image:SetTexCoord(.07, .93, .07, .93)
  f.pulse = f.glow:CreateAnimationGroup()
  f.pulse:SetLooping("BOUNCE")
  f.fade = f.pulse:CreateAnimation("Alpha")
  return f
end

function P.NewOverlay(host)
  local root = layer(host)
  local v = { root = root }
  v.outer = meter(root)
  v.normal = meter(root)
  v.normal:SetFrameLevel(v.outer:GetFrameLevel() + 1)
  v.band = v.outer:CreateTexture(nil, "ARTWORK")
  v.band:SetPoint("TOPLEFT", v.normal:GetStatusBarTexture(), "TOPRIGHT")
  v.band:SetPoint("BOTTOMRIGHT", v.outer:GetStatusBarTexture(), "BOTTOMRIGHT")
  v.demise = root:CreateTexture(nil, "OVERLAY")
  v.demise:SetColorTexture(1, .35, .15, 1)
  v.demise:SetWidth(2)
  v.border = CreateFrame("Frame", nil, root, "BackdropTemplate")
  v.border:SetAllPoints()
  v.icon = CreateFrame("Frame", nil, root)
  v.hit, v.crit = badge(v.icon), badge(v.icon)
  v.cd = CreateFrame("Cooldown", nil, v.icon, "CooldownFrameTemplate")
  v.cd:SetAllPoints()
  v.cd:SetFrameLevel(v.hit:GetFrameLevel() + 3)
  return v
end

-- Let the client evaluate a step function on protected HP and pass the result straight to SetAlpha.
local function visibility(low, high)
  if not (C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType) then return end
  local c = C_CurveUtil.CreateCurve()
  c:SetType(Enum.LuaCurveType.Step)
  c:AddPoint(0, 0)
  c:AddPoint(low + 1, 1)
  c:AddPoint(high + 1, 0)
  return c
end

local function rangeAlpha(frame, hp, low, high, state, key)
  if issecretvalue and issecretvalue(hp) then
    frame:SetAlpha(0)
    state[key] = state[key] or visibility(low, high)
    local curve = state[key]
    if curve and curve.Evaluate then
      local ok, alpha = pcall(curve.Evaluate, curve, hp)
      if ok then frame:SetAlpha(alpha) end
    end
  else
    frame:SetAlpha(hp > low and hp <= high and 1 or 0)
  end
end

local function tint(bar, max, value, color, alpha)
  bar:SetMinMaxValues(0, max)
  bar:SetValue(value)
  bar:SetStatusBarColor(color[1], color[2], color[3], alpha / 100)
end

local function style(f, size, texture, color, crit)
  f.image:SetTexture(texture)
  if crit then f.image:SetVertexColor(unpack(color)) end
  f.glow:SetSize(size * 1.9, size * 1.9)
  f.glow:SetVertexColor(unpack(color))
  f.glow:SetShown(get("priestGlow"))
  local intensity = get("priestIntensity") / 100
  f.pulse:Stop()
  f.glow:SetAlpha(intensity)
  if get("priestGlow") and get("priestPulse") then
    f.fade:SetFromAlpha(intensity * .35)
    f.fade:SetToAlpha(intensity)
    f.fade:SetDuration(get("priestPulseSpeed") / 10)
    f.pulse:Play()
  end
end

local function setup(v, state, target)
  local zone = get(target and "priestTargetZone" or "priestZone")
  local line = get(target and "priestTargetLine" or "priestLine")
  local icon = get(target and "priestTargetIcon" or "priestIcon")
  local crit = get("priestCritColor")
  v.normal:SetShown(zone or line or get("priestCrit"))
  v.normal.tick:SetShown(line)
  v.normal.tick:SetWidth(get("priestLineWidth"))
  v.normal.tick:SetColorTexture(unpack(get("priestLineColor")))
  v.outer:SetShown(get("priestCrit"))
  v.band:SetColorTexture(crit[1], crit[2], crit[3], get("priestCritAlpha") / 100)
  v.outer.tick:Hide()
  v.demise:SetShown(get("priestDemise"))
  v.border:SetShown(not target and get("priestHighlight"))
  v.border:SetBackdrop({edgeFile = white, edgeSize = get("priestThickness")})
  v.border:SetBackdropBorderColor(unpack(get("priestGlowColor")))
  v.icon:SetShown(icon)
  if not icon then return end
  local size = get(target and "priestTargetSize" or "priestSize")
  v.icon:SetSize(size, size)
  v.icon:ClearAllPoints()
  v.icon:SetPoint("LEFT", v.root, "RIGHT", get(target and "priestTargetX" or "priestX"),
    get(target and "priestTargetY" or "priestY"))
  local texture = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(state.id)
  if (issecretvalue and issecretvalue(texture)) or not texture then
    texture = "Interface\\Icons\\Spell_Shadow_DemonicFortitude"
  end
  style(v.hit, size, texture, get("priestGlowColor"))
  style(v.crit, size, texture, crit, true)
  v.crit:SetShown(get("priestCritIcon"))
end

local function cooldown(v, state)
  v.icon:SetAlpha(1)
  v.cd:Hide()
  if get("priestHideCooldown") then
    if state.simulate then v.icon:SetAlpha(0)
    elseif state.duration and state.duration.IsZero and v.icon.SetAlphaFromBoolean then
      v.icon:SetAlphaFromBoolean(state.duration:IsZero(), 1, 0)
    end
  elseif get("priestCooldown") then
    if state.simulate then
      v.cd:SetCooldown(GetTime() - 3, 10)
      v.cd:Show()
    elseif state.duration and v.cd.SetCooldownFromDurationObject then
      v.cd:Show()
      v.cd:SetCooldownFromDurationObject(state.duration)
    end
  end
end

function P.Render(v, state, target, hp, max)
  v.root:Show()
  if v.state ~= state or v.target ~= target then
    if not state.revision or not v.state or v.state.revision ~= state.revision
        or v.state.id ~= state.id or v.target ~= target then
      setup(v, state, target)
    end
    if v.icon:IsShown() then cooldown(v, state) end
    v.state, v.target = state, target
  end
  local zone = get(target and "priestTargetZone" or "priestZone")
  tint(v.normal, max, state.hit, get("priestZoneColor"), zone and get("priestZoneAlpha") or 0)
  tint(v.outer, max, state.crit, get("priestCritColor"), 0)
  if v.demise:IsShown() then
    local x = v.root:GetWidth() * .2
    v.demise:SetPoint("TOP", v.root, "TOPLEFT", x, 0)
    v.demise:SetPoint("BOTTOM", v.root, "BOTTOMLEFT", x, 0)
  end
  if v.border:IsShown() then rangeAlpha(v.border, hp, 0, state.hit, state, "normalCurve") end
  if v.icon:IsShown() then
    rangeAlpha(v.hit, hp, 0, state.hit, state, "normalCurve")
    if v.crit:IsShown() then rangeAlpha(v.crit, hp, state.hit, state.crit, state, "critCurve") end
    if v.cd:IsShown() then
      rangeAlpha(v.cd, hp, 0, v.crit:IsShown() and state.crit or state.hit, state, "cooldownCurve")
    end
  end
end

local function hostFor(unit)
  if unit == "target" then
    if not get("priestTarget") then return end
    if EllesmereUIUnitFrames_Target and EllesmereUIUnitFrames_Target.Health then
      return EllesmereUIUnitFrames_Target.Health
    end
    local content = TargetFrame and TargetFrame.TargetFrameContent
    local main = content and content.TargetFrameContentMain
    return main and (main.HealthBarsContainer and main.HealthBarsContainer.HealthBar or main.HealthBar)
      or TargetFrameHealthBar or TargetFrame and TargetFrame.healthbar
  end
  if not (get("priestPlates") and C_NamePlate) then return end
  local plate = C_NamePlate.GetNamePlateForUnit(unit)
  if not plate or plate:IsForbidden() then return end
  if plate.PlateCanvasView then return plate.PlateCanvasView.health end
  local plates = EllesmereNameplates_NS and EllesmereNameplates_NS.plates
  local enemy = plates and plates[unit]
  if enemy and enemy.nameplate == plate and enemy.health then return enemy.health end
  local plater = plate.unitFrame and plate.unitFrame.healthBar
  if plater and plater:IsShown() then return plater end
  local frame = plate.UnitFrame
  return frame and (frame.healthBar or frame.HealthBarsContainer and frame.HealthBarsContainer.healthBar)
end

local pooled, live = {}, {}
function P.Remove(unit)
  local v = live[unit]
  if v then v.root:Hide(); v.unit = nil; live[unit] = nil end
end

function P.Draw(unit, state)
  if not state then return P.Remove(unit) end
  local attackable, dead = UnitCanAttack("player", unit), UnitIsDeadOrGhost(unit)
  if issecretvalue and (issecretvalue(attackable) or issecretvalue(dead)) then return P.Remove(unit) end
  local host = attackable and not dead and hostFor(unit)
  if not host or host:IsForbidden() or not host:IsShown() then return P.Remove(unit) end
  local v = pooled[host]
  if not v then v = P.NewOverlay(host); pooled[host] = v end
  if live[unit] ~= v then
    P.Remove(unit)
    if v.unit then P.Remove(v.unit) end
    live[unit], v.unit = v, unit
  end
  P.Render(v, state, unit == "target", UnitHealth(unit), UnitHealthMax(unit))
end

function P.DrawAll(state)
  for unit in pairs(live) do
    if not state or (unit ~= "target" and not get("priestPlates")) then P.Remove(unit) end
  end
  if not state then return end
  P.Draw("target", state)
  if get("priestPlates") and C_NamePlate then
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
      if not plate:IsForbidden() then
        local unit = plate.GetUnit and plate:GetUnit()
        if issecretvalue and issecretvalue(unit) then unit = nil end
        unit = unit or plate.namePlateUnitToken or plate.UnitFrame and plate.UnitFrame.unit
        if not (issecretvalue and issecretvalue(unit)) and unit then P.Draw(unit, state) end
      end
    end
  end
end

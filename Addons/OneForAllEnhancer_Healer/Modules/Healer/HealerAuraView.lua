local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
local STYLE = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
if not (FLT and FLT.QoL and H and H.DebuffGroups and STYLE and C_CurveUtil and C_CurveUtil.CreateColorCurve
  and CreateColor and Enum.LuaCurveType) then return end
local Q = FLT.QoL

-- The aura rows of a button, drawn by Blizzard's AuraContainer so they keep working in combat, when addons may not
-- read auras: a debuff-type tint over the health bar, the debuff icons (bottom left) and the player's own buffs and
-- HoTs (bottom right). Containers may only be built and enabled out of combat; they are rebuilt when a setting that
-- shapes them changes.

local function stepCurve() local c = C_CurveUtil.CreateColorCurve(); c:SetType(Enum.LuaCurveType.Step); return c end

-- debuff type index -> its colour; index 0 (no type) stays clear
local tintCurve = stepCurve()
tintCurve:AddPoint(0, CreateColor(0, 0, 0, 0))
for kind, index in pairs(H.DISPEL_INDEX) do
  local c = H.DEBUFFS[kind].colour
  tintCurve:AddPoint(index, CreateColor(c[1], c[2], c[3], 1))
end
local TINT = { showIcon = false, showWhenHarmful = true, showWhenHelpful = false, showWithoutDispelType = false,
  style = STYLE.PreserveAsset, customDispelColorCurve = tintCurve }

local durationCurves = {}
local function durationCurve(helpful)
  local show, warn = Q.Get(helpful and "healerBuffDurationShow" or "healerDurationShow"), Q.Get("healerDurationWarn")
  local key = (helpful and "b" or "d") .. show .. ":" .. warn
  if not durationCurves[key] then
    local curve = stepCurve()
    for _, step in ipairs(H.DurationSteps(show, warn, helpful)) do
      curve:AddPoint(step[1], CreateColor(step[2], step[3], step[4], step[5]))
    end
    durationCurves[key] = curve
  end
  return durationCurves[key]
end

local function iconInit(size, helpful)
  local prefix = helpful and "healerBuff" or "healerDebuff"
  local showTime, showStacks = Q.Get(prefix .. "Duration"), Q.Get(prefix .. "Stacks")
  local textSize = Q.Get(prefix .. "TextSize")
  local font = H.FONTS[Q.Get("healerFont")] or H.FONTS.roboto
  return function(aura)
    pcall(function()
      aura:SetSize(size, size)
      if aura.SetMouseClickEnabled then aura:SetMouseClickEnabled(false) else aura:EnableMouse(false) end
      if aura.SetMouseMotionEnabled then aura:SetMouseMotionEnabled(false) end
      if not aura.ofaeIcon then
        local icon = aura:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints()
        icon:SetTexCoord(0.05, 0.95, 0.05, 0.95)
        aura:SetIcon(icon)
        aura.ofaeIcon = icon
      end
      if aura.SetDurationCooldown and not aura.ofaeSwirl then
        local swirl = CreateFrame("Cooldown", nil, aura, "CooldownFrameTemplate")
        swirl:SetAllPoints()
        swirl:SetReverse(true)
        swirl:SetDrawEdge(false)
        if swirl.SetHideCountdownNumbers then swirl:SetHideCountdownNumbers(true) end
        aura:SetDurationCooldown(swirl)
        aura.ofaeSwirl = swirl
      end
      if showTime and aura.SetDurationText and not aura.ofaeTime then
        local text = aura:CreateFontString(nil, "OVERLAY")
        text:SetFont(font, textSize, "OUTLINE")
        text:SetPoint("BOTTOMRIGHT", aura, "BOTTOMRIGHT", 1, -1)
        aura:SetDurationText(text, { textColor = { curve = durationCurve(helpful),
          property = Enum.DurationTextBindingProperty and Enum.DurationTextBindingProperty.RemainingDuration } })
        aura.ofaeTime = text
      end
      if showStacks and aura.SetApplicationCount and not aura.ofaeStacks then
        local text = aura:CreateFontString(nil, "OVERLAY")
        text:SetFont(font, textSize, "OUTLINE")
        text:SetPoint("TOPLEFT", aura, "TOPLEFT", -1, 1)
        aura:SetApplicationCount(text, {})
        aura.ofaeStacks = text
      end
    end)
  end
end

local function container(button, point, count, size)
  local box = CreateFrame("AuraContainer", nil, button, "CustomAuraContainerTemplate")
  box:SetFrameLevel(button:GetFrameLevel() + 4)
  box:SetSize(math.max(1, count) * (size + 1), size)
  box:SetPoint(point, button.health, point, point == "BOTTOMLEFT" and 1 or -1, 1)
  box:SetUnit(button.unit)
  return box
end

local function layout(size)
  return { elementWidth = size, elementHeight = size, elementSpacing = 1, lineSpacing = 0, groupSpacing = 0,
    elementSpacingX = 1, elementSpacingY = 0, gapX = 0 }
end

local function build(button)
  local rows = {}
  local h = Q.Get("healerHeight")
  local edge = Q.Get("healerBorderSize")
  local radius = Q.Get("healerRounded") and H.CornerRadius(Q.Get("healerRoundRadius"), Q.Get("healerWidth"), h) or 0
  if Q.Get("healerDebuffColour") then
    local tint = CreateFrame("AuraContainer", nil, button, "CustomAuraContainerTemplate")
    tint:SetFrameLevel(button:GetFrameLevel() + 3)
    tint:SetAllPoints(button.health)
    tint:SetUnit(button.unit)
    -- one slot per type, the most important on top
    local kinds = H.Removable(H.playerClass)
    for index = #kinds, 1, -1 do
      tint:AddAuraSlot("OFAE_HealerTint" .. kinds[index], "HARMFUL", {
        sortMethod = 0, sortDirection = 0, candidateFilters = { includeDispelTypes = { [kinds[index]] = true } },
        initializeFrame = function(aura)
          aura:EnableMouse(false)
          aura:ClearAllPoints()
          aura:SetAllPoints(tint)
          aura:SetFrameLevel(tint:GetFrameLevel() + #kinds - index + 1)
          local fill = aura:CreateTexture(nil, "ARTWORK")
          fill:SetAllPoints(button.health:GetStatusBarTexture())
          fill:SetColorTexture(1, 1, 1, 1)
          if H.RoundCorners then H.RoundCorners(aura, { fill }, button, edge, radius) end -- the tint follows round bars
          aura:ClearDispelTypeTextures()
          aura:AddDispelTypeTexture(fill, TINT)
        end,
      })
    end
    rows[#rows + 1] = tint
  end
  if Q.Get("healerDebuffs") then
    local size, max = H.IconSize(h, Q.Get("healerDebuffScale")), Q.Get("healerDebuffMax")
    local box = container(button, "BOTTOMLEFT", max, size)
    local shown, hidden = H.HiddenSpellIDs(Q.Get("healerDebuffExtra")), H.HiddenSpellIDs(Q.Get("healerDebuffHidden"))
    for _, group in ipairs(H.DebuffGroups(H.playerClass, Q.Get("healerDebuffAll"), shown, hidden)) do
      box:AddAuraGroup(group.key, group.filter, { maxFrameCount = max, initializeFrame = iconInit(size, false),
        layout = layout(size), candidateFilters = group.candidateFilters })
    end
    rows[#rows + 1] = box
  end
  if Q.Get("healerBuffs") then
    local size, max = H.IconSize(h, Q.Get("healerBuffScale")), Q.Get("healerBuffMax")
    local box = container(button, "BOTTOMRIGHT", max, size)
    local groups = { H.BuffGroup() }
    local extra = H.ExtraBuffGroup()
    if extra then table.insert(groups, 1, extra) end -- the lists come first
    for _, group in ipairs(groups) do
      box:AddAuraGroup(group.key, group.filter, { maxFrameCount = max, initializeFrame = iconInit(size, true),
        layout = layout(size), candidateFilters = group.candidateFilters })
    end
    rows[#rows + 1] = box
  end
  for _, row in ipairs(rows) do row:SetEnabled(true) end
  return rows
end

-- What the rows depend on; a change rebuilds them.
local SHAPE = { "healerDebuffColour", "healerDebuffs", "healerDebuffScale", "healerDebuffMax", "healerDebuffAll",
  "healerDebuffDuration", "healerDebuffStacks", "healerDebuffTextSize", "healerBuffs", "healerBuffScale",
  "healerBuffMax", "healerBuffDuration", "healerBuffStacks", "healerBuffTextSize", "healerBuffHidden", "healerBuffExtra", "healerDebuffExtra", "healerDebuffHidden",
  "healerDurationShow", "healerBuffDurationShow", "healerDurationWarn", "healerHeight", "healerFont", "healerRounded",
  "healerRoundRadius", "healerWidth", "healerBorderSize" }
H.AURA_SHAPE = SHAPE

-- Builds or updates the rows of a button; out of combat only. A new unit only rebinds them.
function H.AuraRows(button)
  local parts = {}
  for _, key in ipairs(SHAPE) do parts[#parts + 1] = tostring(Q.Get(key)) end
  local shape = table.concat(parts, "|")
  if button.auraShape == shape then
    if button.auraUnit ~= button.unit then
      for _, row in ipairs(button.auraRows) do pcall(row.SetUnit, row, button.unit) end
      button.auraUnit = button.unit
    end
    return
  end
  for _, row in ipairs(button.auraRows or {}) do pcall(row.SetEnabled, row, false); row:Hide() end
  local ok, rows = pcall(build, button)
  button.auraRows = ok and rows or {}
  button.auraShape, button.auraUnit = ok and shape or nil, button.unit
end

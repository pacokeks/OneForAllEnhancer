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

-- Bare seconds: the client's own format adds a unit, which runs out of the small icon and reads like a second timer.
local secondsFormat
if C_StringUtil and C_StringUtil.CreateNumericRuleFormatter and Enum.NumericRuleFormatRounding then
  local formatter = C_StringUtil.CreateNumericRuleFormatter()
  if pcall(formatter.AddBreakpoint, formatter, { threshold = 0, step = 1, min = 0, format = "%d",
    rounding = Enum.NumericRuleFormatRounding.Down }) then secondsFormat = formatter end
end

-- Time and stacks on the icons: "Debuff icon text" and "Buff icon text" on the Text tab.
local function iconFont(text, prefix)
  local font = H.FONTS[Q.Get(prefix .. "Font")] or H.FONTS[Q.Get("healerFont")] or H.FONTS.roboto -- "same": as the names
  local outlined = Q.Get(prefix .. "Outline")
  text:SetFont(font, Q.Get(prefix .. "TextSize"),
    outlined and (prefix == "healerBuff" and "THICKOUTLINE" or "OUTLINE") or "")
  if not outlined then
    text:SetShadowColor(0, 0, 0, 1)
    text:SetShadowOffset(1, -1)
  end
end

local initFailed
local function iconInit(size, helpful)
  local prefix = helpful and "healerBuff" or "healerDebuff"
  local showTime, showStacks = Q.Get(prefix .. "Duration"), Q.Get(prefix .. "Stacks")
  return function(aura)
    local ok, err = pcall(function()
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
        swirl.noCooldownCount = true
        aura:SetDurationCooldown(swirl)
        if swirl.SetHideCountdownNumbers then swirl:SetHideCountdownNumbers(true) end
        local countdown = swirl.GetCountdownFontString and swirl:GetCountdownFontString()
        if countdown then countdown:SetAlpha(0) end
        aura.ofaeSwirl = swirl
      end
      if showTime and aura.SetDurationText and not aura.ofaeTime then
        local top = CreateFrame("Frame", nil, aura) -- above the swipe, which would darken the number
        top:SetAllPoints()
        if aura.ofaeSwirl then top:SetFrameLevel(aura.ofaeSwirl:GetFrameLevel() + 1) end
        local text = top:CreateFontString(nil, "OVERLAY")
        iconFont(text, prefix)
        text:SetPoint("BOTTOMRIGHT", aura, "BOTTOMRIGHT", 1, -1)
        local colour = { curve = durationCurve(helpful),
          property = Enum.DurationTextBindingProperty and Enum.DurationTextBindingProperty.RemainingDuration }
        if not pcall(aura.SetDurationText, aura, text, { textFormatter = secondsFormat, textColor = colour }) then
          aura:SetDurationText(text, { textColor = colour })
        end
        aura.ofaeTime = text
      end
      if showStacks and aura.SetApplicationCount and not aura.ofaeStacks then
        local text = aura:CreateFontString(nil, "OVERLAY")
        iconFont(text, prefix)
        text:SetPoint("TOPLEFT", aura, "TOPLEFT", -1, 1)
        aura:SetApplicationCount(text, {})
        aura.ofaeStacks = text
      end
    end)
    if not ok and not initFailed then
      initFailed = true -- once: the client makes ten icons per group and bar
      FLT.SafeCall("Healer", error, err, 0)
    end
  end
end

-- Frame levels above the button. The opaque tint takes +3 to +6 (one level per debuff type); the texts are at +11.
local ICONS, SOUL = 7, 8

local function container(button, point, count, size)
  local box = CreateFrame("AuraContainer", nil, button, "CustomAuraContainerTemplate")
  box:SetFrameLevel(button:GetFrameLevel() + ICONS)
  box:SetSize(math.max(1, count) * (size + 1), size)
  box:SetPoint(point, button.health, point, point == "BOTTOMLEFT" and 1 or -1, 1)
  box:SetUnit(button.unit)
  return box
end

local function layout(size)
  return { elementWidth = size, elementHeight = size, elementSpacing = 1, lineSpacing = 0, groupSpacing = 0,
    elementSpacingX = 1, elementSpacingY = 0, gapX = 0 }
end

local function refreshDebuffs(row)
  if row and row.UpdateAllAuras then row:UpdateAllAuras() end
end

-- Keep the shield lockout separate from the flowing icons. The client owns the
-- restricted slot, while a readable aura supplies its own texture and actual cooldown.
local function addSoul(button, row, size, group)
  local slot
  if group.candidateFilters then
    slot = CreateFrame("AuraContainer", nil, button, "CustomAuraContainerTemplate")
    slot:SetFrameLevel(button:GetFrameLevel() + SOUL)
    slot:SetSize(size, size)
    slot:SetPoint("BOTTOMLEFT", button.health, "BOTTOMLEFT", 1, 1)
    slot:SetUnit(button.unit)
    local init = iconInit(size, false)
    local ok = pcall(slot.AddAuraSlot, slot, group.key, group.filter, { candidateFilters = group.candidateFilters,
      initializeFrame = function(aura)
        aura:ClearAllPoints()
        aura:SetPoint("BOTTOMLEFT", slot, "BOTTOMLEFT")
        init(aura)
      end })
    if not ok then slot:Hide(); slot = nil end
  end
  local art = CreateFrame("Frame", nil, button)
  art:SetFrameLevel(button:GetFrameLevel() + SOUL)
  art:SetSize(size, size)
  art:SetPoint("BOTTOMLEFT", button.health, "BOTTOMLEFT", 1, 1)
  art.icon = art:CreateTexture(nil, "ARTWORK")
  art.icon:SetAllPoints()
  art.cooldown = CreateFrame("Cooldown", nil, art, "CooldownFrameTemplate")
  art.cooldown:SetAllPoints()
  art.cooldown:SetReverse(true)
  art.cooldown:SetDrawEdge(false)
  if art.cooldown.SetHideCountdownNumbers then art.cooldown:SetHideCountdownNumbers(not Q.Get("healerDebuffDuration")) end
  local countdown = art.cooldown.GetCountdownFontString and art.cooldown:GetCountdownFontString()
  if countdown then iconFont(countdown, "healerDebuff") end
  art:Hide()
  row.soul = { slot = slot, art = art, size = size }
  return slot
end

function H.RefreshSoul(button)
  local row = button.debuffRow
  local soul = row and row.soul
  if not soul or not button.unit then return end
  local aura = H.ReadWeakenedSoul(button.unit) or (H.ShieldAura and H.ShieldAura(button.unit))
  local art = soul.art
  local native = soul.slot and not aura and (InCombatLockdown() or H.AurasRestricted())
  if aura then
    local duration, expires = aura.duration, aura.expirationTime
    local icon = aura.icon
    if FLT.IsSecret(icon) or not icon then icon = C_Spell.GetSpellTexture(6788) end
    art.icon:SetTexture(icon)
    if not FLT.IsSecret(duration, expires) and duration and duration > 0 and expires and expires > 0 then
      art.cooldown:SetCooldown(expires - duration, duration)
    else
      art.cooldown:Clear()
    end
  end
  art:SetShown(aura ~= nil)
  if soul.slot then soul.slot:SetShown(native) end
  if native then refreshDebuffs(soul.slot) end
  local offset = (aura or native) and soul.size + 1 or 0
  if soul.offset ~= offset then
    soul.offset = offset
    row:SetPoint("BOTTOMLEFT", button.health, "BOTTOMLEFT", 1 + offset, 1)
  end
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
    button.debuffRow = box
    local shown, hidden = H.HiddenSpellIDs(Q.Get("healerDebuffExtra")), H.HiddenSpellIDs(Q.Get("healerDebuffHidden"))
    rows[#rows + 1] = box
    for _, group in ipairs(H.DebuffGroups(H.playerClass, Q.Get("healerDebuffAll"), shown, hidden)) do
      if group.shield then
        rows[#rows + 1] = addSoul(button, box, size, group)
        -- Hook our button, never a container: the client forbids that and refreshes containers on show by itself.
        if not button.soulHook then
          button:HookScript("OnShow", H.RefreshSoul)
          button.soulHook = true
        end
      else
        box:AddAuraGroup(group.key, group.filter, { maxFrameCount = group.limit or max, initializeFrame = iconInit(size, false),
          layout = layout(size), candidateFilters = group.candidateFilters })
      end
    end
  end
  if Q.Get("healerBuffs") then
    local size, max = H.IconSize(h, Q.Get("healerBuffScale")), Q.Get("healerBuffMax")
    local box = container(button, "BOTTOMRIGHT", max, size)
    button.buffRow = box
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
  "healerDebuffDuration", "healerDebuffStacks", "healerDebuffTextSize", "healerDebuffFont", "healerDebuffOutline", "healerBuffs", "healerBuffScale",
  "healerBuffMax", "healerBuffDuration", "healerBuffStacks", "healerBuffTextSize", "healerBuffFont", "healerBuffOutline", "healerBuffHidden", "healerBuffExtra", "healerDebuffExtra", "healerDebuffHidden",
  "healerDurationShow", "healerBuffDurationShow", "healerDurationWarn", "healerHeight", "healerFont", "healerRounded",
  "healerRoundRadius", "healerWidth", "healerBorderSize" }
H.AURA_SHAPE = SHAPE

-- Builds or updates the rows of a button; out of combat only. A new unit only rebinds them.
function H.AuraRows(button)
  if H.playerClass == "PRIEST" and H.ShieldClick and not button.shieldHook then
    button:HookScript("PreClick", H.ShieldClick)
    button.shieldHook = true
  end
  local parts = { H.playerClass or "" }
  for _, key in ipairs(SHAPE) do parts[#parts + 1] = tostring(Q.Get(key)) end
  local shape = table.concat(parts, "|")
  if button.auraShape == shape then
    if button.auraUnit ~= button.unit then
      for _, row in ipairs(button.auraRows) do pcall(row.SetUnit, row, button.unit) end
      refreshDebuffs(button.debuffRow)
      button.auraUnit = button.unit
    end
    H.RefreshSoul(button)
    return
  end
  for _, row in ipairs(button.auraRows or {}) do pcall(row.SetEnabled, row, false); row:Hide() end
  if button.debuffRow and button.debuffRow.soul then button.debuffRow.soul.art:Hide() end
  button.debuffRow, button.buffRow = nil, nil
  local rows
  FLT.SafeCall("Healer", function() rows = build(button) end) -- reports a failed build
  button.auraRows = rows or {}
  button.auraShape, button.auraUnit = rows and shape, button.unit
  if rows then H.RefreshSoul(button) end
end

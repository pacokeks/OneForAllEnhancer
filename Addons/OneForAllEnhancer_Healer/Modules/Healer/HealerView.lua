local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.QoL and H and H.Layout) then return end
local Q, L = FLT.QoL, FLT.L

-- The Healer frame: a window with one secure click-casting button per unit. Each button is its health bar plus an
-- outline of the border size on every side (the border, shown on aggro or when turned on). The bar shows incoming
-- heals and absorbs from the server's heal prediction, which every client shares, the name and health text, an
-- optional power bar under it and the aura rows (HealerAuraView.lua). Layout changes run only out of combat
-- (HealerFrames.lua); painting runs any time.

local WHITE = "Interface\\Buttons\\WHITE8X8"
local DOT = 4 -- edge length of an aggro dot
local INCOMING, ABSORB = { 0.2, 1, 0.2, 0.5 }, { 0, 0.48, 0.65, 0.7 }
H.buttons = {} -- every button made so far, reused by index

local function texture() return H.TEXTURES[Q.Get("healerTexture")] or H.TEXTURES.raid end
local function font() return H.FONTS[Q.Get("healerFont")] or H.FONTS.roboto end
local function outline() return Q.Get("healerOutline") and "OUTLINE" or "" end

-- Position: the frame's top left corner in percent of the screen (from the left, from the bottom).
local function place(frame)
  local pos = Q.Get("healerPos")
  local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
  frame:ClearAllPoints()
  frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", UIParent:GetWidth() * pos[1] / 100 / scale,
    UIParent:GetHeight() * pos[2] / 100 / scale)
end

local function savePosition(frame)
  local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local left, top = frame:GetLeft() * scale, frame:GetTop() * scale
  Q.Set("healerPos", { left / UIParent:GetWidth() * 100, top / UIParent:GetHeight() * 100 })
end

function H.Frame()
  if H.frame then return H.frame end
  local frame = CreateFrame("Frame", "OFAEnhancerHealer", UIParent, "BackdropTemplate")
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:SetSize(100, 40)
  -- The look lives on its own child: no secure button is anchored to it, so it may grow in combat when a player
  -- joins and a reserve button shows up (H.FitArt). The frame itself, which the buttons hang on, keeps its size.
  local art = CreateFrame("Frame", nil, frame, "BackdropTemplate")
  art:SetPoint("TOPLEFT")
  art:SetFrameLevel(frame:GetFrameLevel())
  frame.art = art
  -- the edge line sits 1 pixel inside, under the bars
  art.edge = CreateFrame("Frame", nil, art, "BackdropTemplate")
  art.edge:SetPoint("TOPLEFT", 1, -1)
  art.edge:SetPoint("BOTTOMRIGHT", -1, 1)
  -- while unlocked the background drags the frame; a drag still running when combat starts ends after combat
  frame:EnableMouse(true)
  frame:SetScript("OnMouseDown", function(_, button)
    if button == "LeftButton" and not Q.Get("healerLocked") and not InCombatLockdown() then
      frame:StartMoving()
      frame.moving = true
    end
  end)
  local function stop()
    if not frame.moving then return end
    if InCombatLockdown() then frame:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
    frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
    frame.moving = nil
    frame:StopMovingOrSizing()
    savePosition(frame)
  end
  frame:SetScript("OnMouseUp", stop)
  frame:SetScript("OnEvent", stop)
  -- options under the bars: plain yellow text, no button art
  local options = CreateFrame("Button", nil, frame)
  options:SetSize(80, 20)
  options:SetPoint("BOTTOM", art, "BOTTOM", 0, 10)
  local text = FLT.NewFS(options, nil, "OVERLAY", "GameFontNormal")
  text:SetPoint("CENTER", 0, -2)
  text:SetFont(font(), 12, "")
  text:SetShadowColor(0, 0, 0, 1)
  text:SetShadowOffset(1, -1)
  text:SetTextColor(0.8, 0.8, 0.2, 0.85)
  text:SetText(L["Options"])
  options:SetScript("OnClick", function() if H.ToggleSettings then H.ToggleSettings() end end)
  frame.options = options
  H.frame = frame
  return frame
end

-- Frame look and position; out of combat only.
function H.StyleFrame()
  local frame = H.Frame()
  local back, edge = Q.Get("healerFrameColour"), Q.Get("healerFrameBorderColour")
  -- the background starts where the 2 pixel edge line (1 pixel in) ends
  frame.art:SetBackdrop({ bgFile = WHITE, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  frame.art:SetBackdropColor(back[1], back[2], back[3], back[4])
  frame.art.edge:SetBackdrop(not Q.Get("healerRounded") and { edgeFile = WHITE, edgeSize = 2 } or nil)
  frame.art.edge:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4])
  frame:SetScale(Q.Get("healerScale") / 100)
  frame.options:SetShown(Q.Get("healerOptionsButton"))
  place(frame)
end

-- Sizes the look to the frame plus every shown button outside it (reserves, target and focus bars); safe in combat.
function H.FitArt()
  local frame = H.frame
  if not (frame and frame.base) then return end
  local width, height = frame.base[1], frame.base[2]
  local edge = Q.Get("healerPadding")
  local below = Q.Get("healerOptionsButton") and H.OPTIONS_HEIGHT or 0
  for _, button in ipairs(H.buttons) do
    if button.reserve and button:IsShown() and not button.selfHidden then
      width = math.max(width, button.cell.x + button:GetWidth() + edge)
      height = math.max(height, -button.cell.y + button:GetHeight() + edge + below)
    end
  end
  frame.art:SetSize(width, height)
  -- rounded: the frame's corners stay concentric with the bars' (bar radius plus the margin)
  local art = frame.art
  local radius = Q.Get("healerRounded") and H.CornerRadius(Q.Get("healerRoundRadius") + edge, width, height) or 0
  -- the background texture of the backdrop (BackdropTemplate keeps it as .Center)
  if type(art.Center) == "table" then H.RoundCorners(art, { art.Center }, art, 3, math.max(radius - 3, 0)) end
  H.RoundRing(art.edge, 0, 2, math.max(radius - 1, 0), Q.Get("healerFrameBorderColour"))
end
local fitQueued
local function queueFit()
  if fitQueued then return end
  fitQueued = true
  C_Timer.After(0, function() fitQueued = nil; H.FitArt() end)
end

local function statusBar(parent, level)
  local bar = CreateFrame("StatusBar", nil, parent)
  bar:SetFrameLevel(parent:GetFrameLevel() + (level or 0))
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0)
  return bar
end

local function newButton(index)
  local frame = H.Frame()
  -- not SecureUnitButtonTemplate: it drops target and menu on every click that has no Blizzard click binding
  local button = CreateFrame("Button", "OFAEnhancerHealerButton" .. index, frame,
    "SecureActionButtonTemplate,SecureHandlerEnterLeaveTemplate,SecureHandlerShowHideTemplate") -- the handlers: HealerKeys.lua
  -- above the frame's edge line, so with no margin the bars cover it instead of the line running over them
  button:SetFrameLevel(frame.art.edge:GetFrameLevel() + 1)
  -- the border is a ring around the bar, so the missing health stays clear
  button.edge = CreateFrame("Frame", nil, button, "BackdropTemplate")
  button.edge:SetAllPoints()
  button.edge:SetFrameLevel(button:GetFrameLevel())
  -- the line around a player being resurrected: over the bar and its icons, under the texts
  button.raise = CreateFrame("Frame", nil, button, "BackdropTemplate")
  button.raise:SetAllPoints()
  button.raise:SetFrameLevel(button:GetFrameLevel() + 10)
  button.raise:Hide()
  button:HookScript("OnShow", queueFit)
  button:HookScript("OnHide", queueFit)
  if H.HookTooltip then H.HookTooltip(button) end
  button.health = statusBar(button, 1)
  button.health:SetClipsChildren(true) -- incoming heals and absorbs end at the bar's right edge
  -- optional dark fill behind the bar of an offline or dead unit
  button.back = button.health:CreateTexture(nil, "BACKGROUND")
  button.back:SetAllPoints()
  button.back:SetColorTexture(0.1, 0.1, 0.1, 0.75)
  button.back:Hide()
  button.incoming = statusBar(button.health, 1)
  button.absorb = statusBar(button.health, 2)
  button.power = statusBar(button, 1)
  local top = CreateFrame("Frame", nil, button)
  top:SetAllPoints()
  top:SetFrameLevel(button:GetFrameLevel() + 11) -- above the debuff tint and the icons (HealerAuraView.lua)
  button.name = top:CreateFontString(nil, "OVERLAY")
  button.name:SetPoint("CENTER", button.health, "CENTER", 0, 5)
  button.value = top:CreateFontString(nil, "OVERLAY")
  button.value:SetPoint("CENTER", button.health, "CENTER", 0, -7)
  H.NewRole(button, top)
  H.NewFarText(button, top)
  button.watch = top:CreateTexture(nil, "OVERLAY")
  button.watch:SetPoint("TOPRIGHT", button.health, "TOPRIGHT", -1, -1)
  button.watch:Hide()
  -- aggro dots, three in each top corner of the bar
  button.dots = {}
  for i = 1, 6 do
    local dot = top:CreateTexture(nil, "OVERLAY")
    local left = i <= 3
    local step = (left and i or i - 3) - 1
    dot:SetPoint(left and "TOPLEFT" or "TOPRIGHT", button.health, left and "TOPLEFT" or "TOPRIGHT",
      (left and 1 or -1) * (1 + step * DOT), DOT / 2)
    dot:SetSize(DOT, DOT)
    dot:SetTexture("Interface\\COMMON\\Indicator-Gray")
    dot:Hide()
    button.dots[i] = dot
  end
  if CreateUnitHealPredictionCalculator then button.prediction = CreateUnitHealPredictionCalculator() end
  return button
end

-- The look every button shares (size, textures, fonts, border); out of combat only.
local function styleButton(button)
  local w, h = Q.Get("healerWidth"), Q.Get("healerHeight")
  local edge = Q.Get("healerBorderSize")
  local colour = Q.Get("healerBorderColour")
  button:SetSize(w + 2 * edge, h + 2 * edge)
  local onDown = Q.Get("healerCastOnDown") and true or false
  button:RegisterForClicks(onDown and "AnyDown" or "AnyUp")
  button:SetAttribute("useOnKeyDown", onDown) -- the template acts only on this edge; unset, a game setting picks it
  local radius = Q.Get("healerRounded") and H.CornerRadius(Q.Get("healerRoundRadius"), w, h) or 0
  local alpha = Q.Get("healerBorder") and 1 or 0
  -- 0: no ring at all (clearing the backdrop alone may leave the pieces of an earlier width on screen)
  button.edge:SetShown(edge > 0)
  button.edge:SetBackdrop(edge > 0 and radius == 0 and { edgeFile = WHITE, edgeSize = edge } or nil)
  button.edge:SetBackdropBorderColor(colour[1], colour[2], colour[3], alpha)
  -- rounded: a rounded line around the bar, its curve concentric with the bar's corners
  H.RoundRing(button.edge, 0, edge, radius > 0 and radius + edge or 0, { colour[1], colour[2], colour[3], alpha })
  -- at least 2 pixels, so it also shows without a normal border
  local raise, width = Q.Get("healerRaiseColour"), math.max(edge, 2)
  button.raise:SetBackdrop(radius == 0 and { edgeFile = WHITE, edgeSize = width } or nil)
  button.raise:SetBackdropBorderColor(raise[1], raise[2], raise[3], 1)
  H.RoundRing(button.raise, 0, width, radius > 0 and radius + edge or 0, raise)
  button.health:ClearAllPoints()
  button.health:SetPoint("TOPLEFT", edge, -edge)
  button.health:SetPoint("TOPRIGHT", -edge, -edge)
  button.inner = { w = w, h = h, edge = edge }
  for _, bar in ipairs({ button.health, button.incoming, button.absorb, button.power }) do
    bar:SetStatusBarTexture(texture())
    -- the corners of the area inside the border: the power bar, when shown, takes the lower two
    H.RoundCorners(bar, { bar:GetStatusBarTexture(), bar == button.health and button.back or nil }, button, edge, radius)
  end
  button.incoming:SetStatusBarColor(INCOMING[1], INCOMING[2], INCOMING[3], INCOMING[4])
  button.absorb:SetStatusBarColor(ABSORB[1], ABSORB[2], ABSORB[3], ABSORB[4])
  for _, pair in ipairs({ { button.incoming, button.health }, { button.absorb, button.incoming } }) do
    pair[1]:ClearAllPoints()
    pair[1]:SetPoint("TOPLEFT", pair[2]:GetStatusBarTexture(), "TOPRIGHT")
    pair[1]:SetPoint("BOTTOMLEFT", pair[2]:GetStatusBarTexture(), "BOTTOMRIGHT")
    pair[1]:SetWidth(button.inner.w)
  end
  button.name:SetFont(font(), Q.Get("healerNameSize"), outline())
  button.value:SetFont(font(), Q.Get("healerHealthSize"), outline())
  button.far:SetFont(font(), Q.Get("healerHealthSize"), outline())
  for _, text in ipairs({ button.name, button.value, button.far }) do
    text:SetShadowColor(0, 0, 0, 1)
    text:SetShadowOffset(1, -1)
  end
  local size = H.IconSize(h, Q.Get("healerBuffScale"))
  button.watch:SetSize(size, size)
  H.StyleRole(button)
end

-- The headings above the columns of a raid (from H.Layout).
local function N(s) return s end
local TITLES = { tanks = N"Tanks", healers = N"Healers", pets = N"Pets" }
local function showTitles(frame, titles, o)
  frame.titles = frame.titles or {}
  for i, title in ipairs(titles) do
    local text = frame.titles[i]
    if not text then
      text = FLT.NewFS(frame, nil, "OVERLAY", "GameFontNormal")
      text:SetWordWrap(false)
      frame.titles[i] = text
    end
    text:SetFont(font(), Q.Get("healerNameSize"), outline())
    text:SetSize(o.width, o.titleHeight)
    text:ClearAllPoints()
    text:SetPoint("TOPLEFT", frame, "TOPLEFT", title.x, title.y)
    text:SetText(title.group and L["Group %d"]:format(title.group) or L[TITLES[title.kind]])
    text:Show()
  end
  for i = #titles + 1, #frame.titles do frame.titles[i]:Hide() end
end

-- Places the buttons for `roster` (H.Roster) and gives each its unit; out of combat only.
function H.ApplyLayout(roster)
  local frame = H.Frame()
  H.StyleFrame()
  local edge = 2 * Q.Get("healerBorderSize")
  local o = { width = Q.Get("healerWidth") + edge, height = Q.Get("healerHeight") + edge,
    beside = Q.Get("healerPetPosition") == "beside",
    colGap = H.ColumnGap(Q.Get("healerColGap")), rowGap = Q.Get("healerRowGap"), padding = Q.Get("healerPadding"),
    columns = Q.Get("healerColumns"), groupColumns = Q.Get("healerGroupColumns"), inRaid = IsInRaid(),
    options = Q.Get("healerOptionsButton"), titleHeight = Q.Get("healerNameSize") + 6,
    stackHealers = Q.Get("healerStackHealers"),
    titles = { tanks = Q.Get("healerTanksTitle"), healers = Q.Get("healerHealersTitle"), groups = Q.Get("healerGroupTitles") } }
  -- the target and focus bars come last in the roster and keep out of the frame's size (see H.FollowerCells)
  local players = {}
  for _, entry in ipairs(roster) do if entry.group ~= 0 then players[#players + 1] = entry end end
  local cells, width, height, titles = H.Layout(players, o)
  showTitles(frame, titles, o)
  for i, cell in ipairs(H.FollowerCells(cells, #roster - #players, o)) do cells[#players + i] = cell end
  frame:SetSize(width, height)
  frame.colGap = nil
  frame.base = { width, height }
  -- hidden buttons for the free group slots follow the real ones
  local reserves, count = H.Reserves(roster), #roster
  roster = { unpack(roster) }
  for i, cell in ipairs(H.ReserveCells(cells, #reserves, o)) do
    roster[count + i], cells[count + i] = reserves[i], cell
  end
  H.byUnit = {}
  for index, entry in ipairs(roster) do
    local button = H.buttons[index] or newButton(index)
    H.buttons[index] = button
    styleButton(button)
    button:ClearAllPoints()
    local cell = cells[index]
    if cell.column > 1 then frame.colGap = o.colGap end
    if cell.owner then
      local window = button.petWindow or CreateFrame("Frame", nil, frame)
      button.petWindow = window
      window:ClearAllPoints()
      window:SetSize(o.width, o.height)
      window:SetPoint("TOPLEFT", H.buttons[cell.owner], "TOPRIGHT", o.colGap, 0)
      button:SetParent(window)
      button:SetPoint("TOPLEFT", window, "TOPLEFT")
      window:Show()
    else
      if button.petWindow then
        button:SetParent(frame)
        button.petWindow:Hide()
        button.petWindow:ClearAllPoints()
      end
      button:SetPoint("TOPLEFT", frame, "TOPLEFT", cell.x, cell.y)
    end
    button.unit, button.entry, button.reserve, button.cell = entry.unit, entry, entry.reserve or entry.group == 0, cells[index]
    button:SetAttribute("unit", entry.unit)
    H.ApplyBinds(button, entry.unit)
    if H.AuraRows then H.AuraRows(button) end
    RegisterUnitWatch(button)
    H.byUnit[entry.unit] = button
  end
  for index = #roster + 1, #H.buttons do
    local button = H.buttons[index]
    UnregisterUnitWatch(button)
    button:Hide()
    if button.petWindow then button.petWindow:Hide() end
    button.unit, button.reserve = nil, nil
  end
  frame:SetShown(count > 0 or not Q.Get("healerLocked"))
  H.FitArt()
end

local function plain(value)
  if FLT.IsSecret and FLT.IsSecret(value) then return nil end
  return value
end

-- 0..1, or nil while health is secret
local function healthShare(unit)
  local hp, max = plain(UnitHealth(unit)), plain(UnitHealthMax(unit))
  if not (hp and max) then return nil end
  return max > 0 and math.min(hp / max, 1) or 0
end

local function paintPower(button, unit)
  local kind = plain(UnitPowerType(unit))
  local wanted = Q.Get("healerPower") and (not Q.Get("healerPowerManaOnly") or kind == 0)
    and (not Q.Get("healerPowerHealersOnly") or plain(UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)) == "HEALER")
  local inner = button.inner
  local height = wanted and math.min(Q.Get("healerPowerHeight"), inner.h - 4) or 0
  button.health:SetHeight(inner.h - height)
  button.power:SetShown(wanted)
  if not wanted then return end
  button.power:ClearAllPoints()
  button.power:SetPoint("BOTTOMLEFT", inner.edge, inner.edge)
  button.power:SetPoint("BOTTOMRIGHT", -inner.edge, inner.edge)
  button.power:SetHeight(height)
  button.power:SetMinMaxValues(0, UnitPowerMax(unit))
  button.power:SetValue(UnitPower(unit))
  local colour = H.POWER_COLOURS[kind or 0] or H.POWER_COLOURS[0]
  button.power:SetStatusBarColor(colour[1], colour[2], colour[3])
end

-- Incoming heals of everyone (the server shares every caster's heals with all clients) and absorb shields.
local function paintPrediction(button, unit)
  local heal, absorb, max = 0, 0, UnitHealthMax(unit)
  local calc = button.prediction
  if calc and UnitGetDetailedHealPrediction then
    UnitGetDetailedHealPrediction(unit, "player", calc)
    heal, absorb, max = calc:GetIncomingHeals(), calc.GetDamageAbsorbs and calc:GetDamageAbsorbs() or 0, calc:GetMaximumHealth()
  else
    heal = UnitGetIncomingHeals and UnitGetIncomingHeals(unit) or 0
    absorb = UnitGetTotalAbsorbs and UnitGetTotalAbsorbs(unit) or 0
  end
  button.incoming:SetMinMaxValues(0, max)
  button.incoming:SetValue(heal)
  button.incoming:SetShown(Q.Get("healerIncomingHeals"))
  button.absorb:SetMinMaxValues(0, max)
  button.absorb:SetValue(absorb)
  button.absorb:SetShown(Q.Get("healerAbsorbs"))
end

-- The target and target-of-target bars while you target yourself: your own bar already shows you. The secure button
-- may not be hidden in combat, so it turns invisible instead and the frame does not grow for it.
local SELF_HIDDEN = { target = true, targettarget = true }
local function hideSelf(button)
  local hidden = SELF_HIDDEN[button.unit] and plain(UnitIsUnit("target", "player")) == true or false
  if hidden ~= (button.selfHidden or false) then
    button.selfHidden = hidden
    queueFit()
  end
  if hidden then button:SetAlpha(0) end
  return hidden
end

-- A secret aura cannot raise the health alarm. Keep the icons readable even on a fully faded bar.
local function keepRowBright(row, bright)
  if row and (row.independent or false) ~= bright then
    row:SetIgnoreParentAlpha(bright)
    if row.soul then
      row.soul.art:SetIgnoreParentAlpha(bright)
      if row.soul.slot then row.soul.slot:SetIgnoreParentAlpha(bright) end
    end
    row.independent = bright
  end
end
local function keepIconsBright(button, bright)
  keepRowBright(button.debuffRow, bright)
  keepRowBright(button.buffRow, bright)
end

function H.PaintAlpha(button)
  local unit = button.unit
  if not unit or hideSelf(button) then
    keepIconsBright(button, false)
    H.PaintRange(button, nil)
    return
  end
  local inRange = H.RangeOf(unit)
  H.PaintRange(button, inRange)
  local far = Q.Get("healerOORAlpha") / 100
  local share = healthShare(unit)
  local alert = (InCombatLockdown() and Q.Get("healerAlertIC") or Q.Get("healerAlertOOC")) / 100
  if Q.Get("healerDimHealthy") and share and share > alert and not button.alarmed then
    keepIconsBright(button, true)
    H.FadeRange(button, true, far)
    button:SetAlpha(Q.Get("healerDimAlpha") / 100)
    return
  end
  keepIconsBright(button, false)
  H.FadeRange(button, inRange, far)
end

local WHITE_TEXT = { 1, 1, 1 }
local DEAD_TEXT = { 1, 0.2, 0.2 }
-- Health, power, texts and colours of one button; safe in combat.
function H.Paint(button)
  local unit = button.unit
  if not (unit and UnitExists(unit)) then return end
  local _, class = UnitClass(unit)
  local classColour = H.ClassColour(plain(class))
  local share = healthShare(unit)
  local mode = Q.Get("healerBarColour")
  local r, g, b
  if mode == "health" and share == nil then r, g, b = H.NativeHealthColour(unit)
  else r, g, b = H.BarColour(mode, classColour, share, Q.Get("healerCustomColour")) end
  button.health:SetStatusBarColor(r, g, b)
  button.health:SetMinMaxValues(0, UnitHealthMax(unit))
  local online = plain(UnitIsConnected(unit)) ~= false -- unknown (secret) counts as online
  button.health:SetValue(online and UnitHealth(unit) or 0)
  button.offline = not online
  local healthText, dead = H.HealthText(unit, Q.Get("healerHealthText"), Q.Get("healerNumbers"))
  button.back:SetShown(Q.Get("healerDarkBack") and (not online or dead) or false)
  button.raise:SetShown(Q.Get("healerRaiseBorder") and H.BeingRaised(unit) or false)
  local deadColour = dead and Q.Get("healerRedDead") and DEAD_TEXT
  paintPower(button, unit)
  paintPrediction(button, unit)
  local name=H.ShortName(UnitName(unit), Q.Get("healerNameChars"))
  local prefix=not dead and plain(name) and H.ReadyPrefix and H.ReadyPrefix(unit)
  button.name:SetText(prefix and prefix~="" and prefix..name or name)
  local nameColour = deadColour or Q.Get("healerNameColour") == "class" and classColour or WHITE_TEXT
  button.name:SetTextColor(nameColour[1], nameColour[2], nameColour[3], 0.95)
  button.value:SetText(healthText)
  H.SetFarText(button, healthText)
  local valueColour = deadColour or Q.Get("healerHealthColour") == "class" and classColour or WHITE_TEXT
  button.value:SetTextColor(valueColour[1], valueColour[2], valueColour[3], 0.95)
  button.far:SetTextColor(valueColour[1], valueColour[2], valueColour[3], 0.95)
  H.PaintRole(button, unit)
  -- aggro dots (threat may be secret in combat; then the dots stay as they are)
  local threat = Q.Get("healerAggro") and plain(UnitThreatSituation(unit))
  local dots, dotColour = H.AggroDots(threat), Q.Get("healerAggroColour")
  for i, dot in ipairs(button.dots) do
    dot:SetVertexColor(dotColour[1], dotColour[2], dotColour[3])
    dot:SetShown((i <= 3 and i or i - 3) <= dots)
  end
  -- missing buffs and removable debuffs can only be read out of combat
  button.alarmed = threat and threat >= 2 or (H.HasRemovableDebuff and H.HasRemovableDebuff(unit, H.playerClass))
  local missing = H.MissingBuff(unit, Q.Get("healerBuffWatch"))
  button.watch:SetShown(missing ~= nil)
  if missing then button.watch:SetTexture(C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(missing) or 134400) end
  H.PaintAlpha(button)
end

-- One part of a bar, for the events that change nothing else.
function H.PaintPower(button)
  local unit = button.unit
  if unit and UnitExists(unit) then paintPower(button, unit) end
end
function H.PaintPrediction(button)
  local unit = button.unit
  if unit and UnitExists(unit) then paintPrediction(button, unit) end
end

function H.PaintAll()
  for _, button in ipairs(H.buttons) do
    if button.unit then H.Paint(button) end
  end
end

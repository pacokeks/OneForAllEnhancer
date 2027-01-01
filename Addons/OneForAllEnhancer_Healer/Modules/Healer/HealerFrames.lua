local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.QoL and FLT.SafeCall and H and H.ApplyLayout) then return end
local Q = FLT.QoL

-- Healer's events: rebuilds the bars when the group changes (out of combat; the change waits for combat to end),
-- repaints a bar when its unit's health, power, heals or threat change, and checks range a few times a second.

-- Secure buttons change only out of combat: runs fn now, or once when combat ends.
local waiting = {}
local function outOfCombat(fn)
  if InCombatLockdown() then waiting[fn] = true else FLT.SafeCall("Healer", fn) end
end

local function rebuild()
  if not Q.Get("healer") then
    if H.frame then
      for _, button in ipairs(H.buttons) do UnregisterUnitWatch(button); button:Hide(); button.unit = nil end
      H.frame:Hide()
    end
    return
  end
  H.ApplyLayout(H.Roster())
  H.PaintAll()
end
function H.Rebuild() outOfCombat(rebuild) end
H.Refresh = H.Rebuild

function H.RefreshBinds()
  outOfCombat(function()
    for _, button in ipairs(H.buttons) do
      if button.unit then H.ApplyBinds(button, button.unit) end
    end
  end)
end

-- "raid" for "raid7", "raidpet" for "raidpet7"; false for tokens without a number
local slotKinds = {}
local function slotKind(token)
  local kind = slotKinds[token]
  if kind == nil then
    kind = token:match("^(%a+)%d+$") or false
    slotKinds[token] = kind
  end
  return kind
end

-- whether two different tokens are one unit; a secret answer counts as no (it may not be compared)
local function same(a, b)
  local kind = slotKind(a)
  if kind and kind == slotKind(b) then return false end -- raid3 is never raid5: saves 39 questions per event in a raid
  local is = UnitIsUnit(a, b)
  return not (FLT.IsSecret and FLT.IsSecret(is)) and is == true
end

-- The buttons showing a unit token. Events name a unit by any of its tokens ("raid3" is also "player").
local function buttonsOf(unit)
  local list = {}
  for _, button in ipairs(H.buttons) do
    if button.unit and (button.unit == unit or same(button.unit, unit)) then list[#list + 1] = button end
  end
  return list
end

local function paintUnit(unit, refreshAuras, paint)
  if not (unit and H.frame and H.frame:IsShown()) then return end
  -- each bar on its own: one that fails must not leave the others (e.g. the target of target) unpainted
  for _, button in ipairs(buttonsOf(unit)) do
    local row = button.debuffRow
    if refreshAuras and row and row.UpdateAllAuras then FLT.SafeCall("Healer", row.UpdateAllAuras, row) end
    if row and row.soul and refreshAuras then FLT.SafeCall("Healer", H.RefreshSoul, button) end
    FLT.SafeCall("Healer", paint or H.Paint, button)
  end
end

-- The game sends no unit events for these tokens, so the ticker repaints their bars.
local FOLLOWER_UNITS = { targettarget = true, focustarget = true }

local UNIT_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
  "UNIT_CONNECTION", "UNIT_HEAL_PREDICTION", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_THREAT_SITUATION_UPDATE",
  "UNIT_NAME_UPDATE", "UNIT_AURA", "UNIT_FLAGS", "INCOMING_RESURRECT_CHANGED", "INCOMING_SUMMON_CHANGED" }
-- In combat these events come many times a second and change only one part of a bar. Out of combat the whole bar is
-- painted: missing buffs and removable debuffs become readable again without an event of their own.
local PART = { UNIT_POWER_UPDATE = "PaintPower", UNIT_MAXPOWER = "PaintPower", UNIT_DISPLAYPOWER = "PaintPower",
  UNIT_HEAL_PREDICTION = "PaintPrediction", UNIT_ABSORB_AMOUNT_CHANGED = "PaintPrediction" }
local events = CreateFrame("Frame")
for _, event in ipairs(UNIT_EVENTS) do pcall(events.RegisterEvent, events, event) end
for _, event in ipairs({ "PLAYER_LOGIN", "GROUP_ROSTER_UPDATE", "UNIT_PET", "PLAYER_TARGET_CHANGED",
  "PLAYER_FOCUS_CHANGED", "UNIT_TARGET", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "PARTY_LEADER_CHANGED",
  "PLAYER_ROLES_ASSIGNED" }) do
  pcall(events.RegisterEvent, events, event)
end

local function refreshSouls()
  if not H.frame or not Q.Get("healer") then return end
  for _, button in ipairs(H.buttons) do
    if button.unit and button.debuffRow and button.debuffRow.soul then
      FLT.SafeCall("Healer", H.RefreshSoul, button)
    end
  end
end

local ticker, waitingForAuras
function H.AurasRestricted()
  local check = C_Secrets and C_Secrets.ShouldAurasBeSecret
  if not check then return false end
  local value = check()
  return (FLT.IsSecret and FLT.IsSecret(value)) or value ~= false
end

events:SetScript("OnEvent", function(_, event, unit, ...)
  if event == "PLAYER_LOGIN" then
    H.playerClass = select(2, UnitClass("player"))
    if H.playerClass == "PRIEST" and H.ShieldCast then
      for _, name in ipairs({ "SENT", "SUCCEEDED", "FAILED", "FAILED_QUIET", "INTERRUPTED" }) do
        events:RegisterUnitEvent("UNIT_SPELLCAST_" .. name, "player")
      end
    end
    H.Rebuild()
    events:RegisterEvent("UPDATE_MACROS")
    ticker = ticker or C_Timer.NewTicker(0.2, function()
      if H.frame and H.frame:IsShown() then
        if waitingForAuras and not H.AurasRestricted() then
          waitingForAuras = nil
          refreshSouls()
        end
        for _, button in ipairs(H.buttons) do
          if FOLLOWER_UNITS[button.unit] then FLT.SafeCall("Healer", H.Paint, button)
          elseif button.unit then H.PaintAlpha(button) end
        end
      end
    end)
  elseif event == "UPDATE_MACROS" then
    if Q.Get("healer") then FLT.SafeCall("Healer", H.MacrosChanged) end
  elseif event:match("^UNIT_SPELLCAST_") then
    if unit == "player" and Q.Get("healer") then FLT.SafeCall("Healer", H.ShieldCast, event, ...) end
  elseif event == "PLAYER_REGEN_ENABLED" then
    local queue = waiting
    waiting = {}
    for fn in pairs(queue) do FLT.SafeCall("Healer", fn) end
    H.PaintAll()
    refreshSouls()
    -- Aura restrictions can clear after the combat event without another UNIT_AURA.
    if H.frame then
      waitingForAuras = H.AurasRestricted()
      C_Timer.After(0.3, refreshSouls)
    end
  elseif event == "PLAYER_REGEN_DISABLED" then
    waitingForAuras = nil
    refreshSouls()
    H.PaintAll() -- the "healthy" dimming uses another level in combat
  elseif event == "GROUP_ROSTER_UPDATE" or event == "UNIT_PET" or event == "PARTY_LEADER_CHANGED"
    or event == "PLAYER_ROLES_ASSIGNED" then
    H.Rebuild()
    -- in combat the layout waits, but a player who joined already has a reserve button to paint
    if InCombatLockdown() and H.frame then H.PaintAll() end
  elseif event == "PLAYER_TARGET_CHANGED" then
    paintUnit("target", true); paintUnit("targettarget", true)
  elseif event == "PLAYER_FOCUS_CHANGED" then
    paintUnit("focus", true); paintUnit("focustarget", true)
  elseif event == "UNIT_TARGET" then
    if unit == "target" then paintUnit("targettarget", true) elseif unit == "focus" then paintUnit("focustarget", true) end
  else
    paintUnit(unit, event == "UNIT_AURA", PART[event] and InCombatLockdown() and H[PART[event]])
  end
end)

-- Settings that change the layout rebuild it; the others only repaint. QoL runs listeners after combat by itself.
local LAYOUT = { "healer", "healerLocked", "healerPos", "healerOptionsButton", "healerScale", "healerSelf",
  "healerTanks", "healerHealers", "healerGroup", "healerRaid", "healerPets", "healerPetPosition", "healerTarget", "healerTargetTarget",
  "healerFocus", "healerFocusTarget", "healerSort", "healerPlayerFirst", "healerGroupColumns", "healerColumns",
  "healerTanksTitle", "healerHealersTitle", "healerGroupTitles", "healerStackHealers", "healerRoleIconSize",
  "healerRoleIconX", "healerRoleIconY",
  "healerSolo", "healerWidth", "healerHeight", "healerColGap", "healerRowGap", "healerPadding", "healerTexture",
  "healerBorder", "healerBorderSize", "healerBorderColour", "healerRaiseColour", "healerFrameColour", "healerFrameBorderColour",
  "healerFont", "healerNameSize", "healerHealthSize", "healerOutline", "healerCastOnDown", "healerRounded",
  "healerRoundRadius" }
for _, key in ipairs(LAYOUT) do Q.On(key, H.Rebuild) end
for _, key in ipairs(H.AURA_SHAPE or {}) do Q.On(key, H.Rebuild) end
Q.On("healer", function()
  if H.TakeOver then H.TakeOver() end
  H.Rebuild()
end)
for _, key in ipairs({ "healerBarColour", "healerCustomColour", "healerOORAlpha", "healerDimHealthy",
  "healerDimAlpha", "healerAlertOOC", "healerAlertIC", "healerNameChars", "healerNameColour", "healerHealthColour",
  "healerHealthText", "healerNumbers", "healerPower", "healerPowerHeight", "healerPowerManaOnly",
  "healerPowerHealersOnly", "healerIncomingHeals", "healerAbsorbs", "healerAggro", "healerAggroColour", "healerRoleIcons", "healerRoleIconsHidden",
  "healerStatus", "healerStatusHidden", "healerDarkBack", "healerRedDead", "healerRaiseBorder",
  "healerBuffWatch" }) do
  Q.On(key, function() if H.frame then H.PaintAll() end end)
end

SLASH_ONEFORALL_ENHANCER_HEALER1 = "/healer"
-- "/healer debug": the state of the target and focus bars, with the error a repaint raises (for bug reports).
local function debugFollowers()
  for index, button in ipairs(H.buttons) do
    if button.entry and button.entry.group == 0 then
      local ok, err = pcall(H.Paint, button)
      print(("Healer %d %s: shown=%s exists=%s bar=%.0fx%.0f alpha=%.2f paint=%s"):format(index, tostring(button.unit),
        tostring(button:IsShown()), tostring(UnitExists(button.unit)), button.health:GetWidth(), button.health:GetHeight(),
        button:GetAlpha(), ok and "ok" or tostring(err)))
    end
  end
end
SlashCmdList.ONEFORALL_ENHANCER_HEALER = function(message)
  local command = strtrim(message or ""):lower()
  if command == "debug" then debugFollowers()
  elseif command == "compare" and H.Compare then H.Compare() -- HealerCompare.lua
  elseif H.ToggleSettings then H.ToggleSettings() end
end

if enhancer.WatchReady and GetReadyCheckStatus then
  local active
  function H.ReadyPrefix(unit)
    if not active or not Q.Get("healerReady") or not (unit=="player" or unit:match("^party%d+$") or unit:match("^raid%d+$")) then return "" end
    local status=GetReadyCheckStatus(unit)
    if issecretvalue and issecretvalue(status) then return "" end
    if status=="ready" then return "|cff40ff60+|r " end
    if status=="notready" then return "|cffff5050-|r " end
    return "|cffffcc00?|r "
  end
  enhancer.WatchReady(function(_,event)
    if event~="READY_CHECK_CONFIRM" then active=event=="READY_CHECK" end
    if H.frame and Q.Get("healerReady") then H.PaintAll() end
  end,true)
  Q.On("healerReady",function() if H.frame then H.PaintAll() end end)
end

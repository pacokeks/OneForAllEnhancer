local _, enhancer = ...
local FLT = enhancer.OneForAll
local B = enhancer.Buffer
if not (FLT and B and SetOverrideBindingClick and ClearOverrideBindings) then return end
local Q = FLT.QoL

-- Casts B.Next() with the mouse wheel. The wheel is bound to a hidden secure button only while a buff is due and
-- you are out of combat; otherwise it zooms as usual. Bindings and attributes change only outside combat.
-- Exception: the pull primes the first missing "Buff only in fight" buff, which the wheel casts once in combat.
local BUTTON = "OFAEnhancerBufferButton"
local GLOBAL_COOLDOWN = 1.6
local owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
local button = CreateFrame("Button", BUTTON, UIParent, "SecureActionButtonTemplate")
button:RegisterForClicks("AnyUp", "AnyDown")
button:SetAttribute("useOnKeyDown", true) -- one wheel notch casts once, on its down half
-- in combat only restricted code may unbind: after the primed cast the wheel zooms again
local canPrime = SecureHandlerWrapScript ~= nil
if canPrime then
  SecureHandlerWrapScript(button, "OnClick", owner, [[ if PlayerInCombat() then return nil, "unbind" end ]],
    [[ owner:ClearBindings() ]])
end

local bound, lastCast, acted, pending = false, -10, nil, nil
local ATTRIBUTES = { "type", "spell", "unit", "macrotext" }
local function clear() for _, key in ipairs(ATTRIBUTES) do button:SetAttribute(key, nil) end end

local function bind(want)
  if InCombatLockdown() then return end
  ClearOverrideBindings(owner)
  bound = want
  if not want then return end
  if Q.Get("bufferWheelUp") then SetOverrideBindingClick(owner, false, "MOUSEWHEELUP", BUTTON, "MOUSEWHEELUP") end
  if Q.Get("bufferWheelDown") then SetOverrideBindingClick(owner, false, "MOUSEWHEELDOWN", BUTTON, "MOUSEWHEELDOWN") end
  -- an own key works like the wheel: bound only while a buff is due, otherwise it keeps its normal action
  local key = Q.Get("bufferKey")
  if type(key) == "string" and key ~= "" then SetOverrideBindingClick(owner, false, key, BUTTON) end
end

function B.Refresh()
  if InCombatLockdown() then return end
  local cast, reminder = B.Next(true, Q.Get("bufferIgnoreMana"))
  if (cast ~= nil) ~= bound then bind(cast ~= nil) end
  if B.Remind then B.Remind(cast or reminder) end
end
B.IsBound = function() return bound end

local function setMacro(text)
  button:SetAttribute("type", "macro")
  button:SetAttribute("macrotext", text)
end

local function prepare(cast)
  if cast.kind == "track" then
    local set = C_Minimap and C_Minimap.SetTracking or SetTracking
    if set then pcall(set, cast.track, true) end
  elseif cast.customItem then
    setMacro("/use [@player] item:" .. cast.item)
    B.ItemAttempt(cast)
  elseif cast.food then
    setMacro("/use [@player] item:" .. cast.item)
    B.FoodAttempt(cast)
  elseif cast.kind == "item" then
    -- the popup asks before an enchant replaces another one
    setMacro("/use item:" .. cast.item .. "\n/use " .. cast.slot .. "\n/click StaticPopup1Button1")
  elseif cast.unit == "player" then
    -- self buffs must not follow the target; the rank keeps the spell the scan picked
    local rank = C_Spell and C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(cast.spell)
    setMacro("/cast [@player] " .. cast.name .. ((type(rank) == "string" and rank ~= "") and ("(" .. rank .. ")") or ""))
  else
    button:SetAttribute("type", "spell")
    button:SetAttribute("spell", cast.spell)
    button:SetAttribute("unit", cast.unit)
  end
end

button:SetScript("PreClick", function(_, _, down)
  acted = nil
  if InCombatLockdown() then return end
  clear()
  if down == false then acted = "up"; return end
  local now = GetTime()
  if now - lastCast < GLOBAL_COOLDOWN then acted = "wait"; return end -- the aura may not show yet
  local cast = B.Next(true)
  if not cast then return end
  acted, lastCast = "cast", now
  pending = { guid = UnitGUID(cast.unit), unit = cast.unit, key = cast.key, time = now }
  prepare(cast)
end)

button:SetScript("PostClick", function(_, mouse)
  if InCombatLockdown() then return end
  clear()
  if not acted then
    -- nothing to cast after all: the notch zooms as it would without the Buffer
    if mouse == "MOUSEWHEELUP" then CameraZoomIn(1) elseif mouse == "MOUSEWHEELDOWN" then CameraZoomOut(1) end
  end
end)

local ticker
local function start()
  if Q.Get("buffer") then
    ticker = ticker or C_Timer.NewTicker(1, B.Refresh)
    B.UpdateTemplate()
    B.Refresh()
  else
    if ticker then ticker:Cancel(); ticker = nil end
    bind(false)
  end
end

-- Camp buffs last an hour; ten minutes keeps the reminder quiet without missing the buff for long once it is gone.
local BOUNCE_PAUSE = 600

owner:SetScript("OnEvent", function(_, event, unit, message)
  if event == "UI_ERROR_MESSAGE" then
    -- "A more powerful spell is already active": stop asking for this buff on this unit (also on yourself)
    if message == SPELL_FAILED_AURA_BOUNCED and pending and pending.key and GetTime() - pending.time < 2 then
      B.Bounced(pending.guid, pending.key, BOUNCE_PAUSE)
      B.Refresh()
    end
  elseif event == "PLAYER_REGEN_DISABLED" then
    -- last moment before the lockdown: give the wheel back for combat, or keep it for one "only in fight" buff
    ClearOverrideBindings(owner)
    bound = false
    clear()
    local cast = canPrime and Q.Get("buffer") and B.Next(true, false, true)
    if cast then
      pending = { guid = UnitGUID(cast.unit), unit = cast.unit, key = cast.key, time = GetTime() }
      prepare(cast)
      bind(true)
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    -- drop what the pull primed, cast or not, then scan as usual
    clear()
    bind(false)
    if Q.Get("buffer") then
      B.UpdateTemplate()
      B.Refresh()
    end
  elseif event == "BAG_UPDATE_DELAYED" then
    B.BagsChanged()
  elseif event == "SPELLS_CHANGED" then
    B.Invalidate()
  elseif event == "UNIT_SPELLCAST_FAILED" then
    -- out of range or line of sight: skip that player for a few seconds
    if unit == "player" and pending and pending.unit ~= "player" and GetTime() - pending.time < 2 then
      B.Block(pending.guid, 5)
    end
  elseif event == "PLAYER_LOGIN" then
    start()
  elseif Q.Get("buffer") then
    B.UpdateTemplate()
    B.Refresh()
  end
end)
for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
  "GROUP_ROSTER_UPDATE", "ZONE_CHANGED_NEW_AREA", "SPELLS_CHANGED", "UNIT_SPELLCAST_FAILED",
  "UI_ERROR_MESSAGE", "BAG_UPDATE_DELAYED" }) do
  owner:RegisterEvent(event)
end
-- role changes switch the template, mounting frees the wheel at once instead of on the next tick;
-- pcall because a client without these events throws on registering them
for _, event in ipairs({ "PLAYER_ROLES_ASSIGNED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_MOUNT_DISPLAY_CHANGED" }) do
  pcall(owner.RegisterEvent, owner, event)
end

Q.On("buffer", start)
local function rebind() if bound then bind(true) end end
Q.On("bufferWheelUp", rebind)
Q.On("bufferWheelDown", rebind)
Q.On("bufferKey", rebind)

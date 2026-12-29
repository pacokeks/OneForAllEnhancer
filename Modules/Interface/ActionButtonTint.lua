local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.QoL.On and hooksecurefunc and ActionBarButtonEventsFrame and ActionBarButtonEventsFrame.frames
  and IsUsableAction and IsActionInRange and HasAction and C_Timer and C_Timer.After) then return end
local Q = FLT.QoL

-- Action button icons: red while the target is out of range, blue without enough mana. Blizzard colours the icon itself
-- on its own updates, so the tint is laid over again after each of them. Covers Blizzard's bars and the Bars sub-addon's
-- buttons, which use the same template.
local OUT_OF_RANGE, NO_MANA = { 0.9, 0.2, 0.2 }, { 0.25, 0.4, 1 }

local function secret(v) return issecretvalue and issecretvalue(v) end

-- tinted: our colours; otherwise the plain game colours (to undo the tint when the option is turned off)
local function paint(button, tinted)
  local icon, slot = button.icon, button.action
  if not (icon and icon.SetVertexColor and type(slot) == "number") or secret(slot) or not HasAction(slot) then return end
  local usable, noMana = IsUsableAction(slot)
  local inRange = IsActionInRange(slot)
  if secret(usable) or secret(noMana) or secret(inRange) then return end
  if tinted and inRange == false then icon:SetVertexColor(unpack(OUT_OF_RANGE))
  elseif tinted and noMana then icon:SetVertexColor(unpack(NO_MANA))
  elseif usable then icon:SetVertexColor(1, 1, 1)
  elseif noMana then icon:SetVertexColor(0.5, 0.5, 1)
  else icon:SetVertexColor(0.4, 0.4, 0.4) end
end

local function paintAll(tinted)
  for _, button in pairs(ActionBarButtonEventsFrame.frames) do paint(button, tinted) end
  -- EllesmereUI takes its own buttons out of that list
  if EllesmereUI then
    for slot = 1, 180 do
      local button = _G["EABButton" .. slot]
      if button then paint(button, tinted) end
    end
  end
end

local queued
local function repaintSoon()
  if queued or not Q.Get("actionButtonTint") then return end
  queued = true
  -- next frame: Blizzard's own handler for the same event colours the icon first
  C_Timer.After(0, function()
    queued = false
    if Q.Get("actionButtonTint") then FLT.SafeCall("OneForAllEnhancer.ActionButtonTint", paintAll, true) end
  end)
end

if type(ActionButton_UpdateRangeIndicator) == "function" then
  hooksecurefunc("ActionButton_UpdateRangeIndicator", function(button)
    if Q.Get("actionButtonTint") then FLT.SafeCall("OneForAllEnhancer.ActionButtonTint", paint, button, true) end
  end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ACTION_USABLE_CHANGED", "ACTIONBAR_UPDATE_USABLE", "ACTIONBAR_SLOT_CHANGED",
  "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "PLAYER_TARGET_CHANGED" }) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", repaintSoon)

Q.On("actionButtonTint", function(on) FLT.SafeCall("OneForAllEnhancer.ActionButtonTint", paintAll, on) end)

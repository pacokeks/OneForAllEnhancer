-- Key binding mode: hover a button of an action bar and press a key (or mouse button / wheel) to bind it.
-- Escape or a right click clears the button's keys. The keys go into WoW's own bindings (SetBinding), so they
-- show up in WoW's key binding menu and BarsBindings.lua picks them up through UPDATE_BINDINGS.
local _, enhancer = ...
local FLT, Bars = enhancer.OneForAll, enhancer.Bars
if not (FLT and Bars and Bars.bars and CreateFrame and SetBinding and SaveBindings and GetBindingKey) then return end
local L = FLT.L
local active = false

-- modifier keys alone never become a binding
local MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, UNKNOWN = true }
local MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

-- WoW writes modifiers in the order ALT-CTRL-SHIFT-
function Bars.KeyName(key)
  if not key or MODIFIERS[key] then return end
  return (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
    .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
end

local catcher = CreateFrame("Frame", nil, UIParent)
catcher:SetFrameStrata("TOOLTIP")
catcher:EnableMouse(true)
catcher:EnableMouseWheel(true)
catcher:EnableKeyboard(true)
catcher:Hide()
local glow = catcher:CreateTexture(nil, "OVERLAY")
glow:SetAllPoints()
glow:SetColorTexture(0.2, 0.6, 1, 0.35)

local function keysOf(command)
  local list = {}
  for _, key in ipairs({ GetBindingKey(command) }) do if key ~= "" then list[#list + 1] = key end end
  return list
end

local function tooltip()
  local button = catcher.button
  if not (button and GameTooltip) then return end
  GameTooltip:SetOwner(catcher, "ANCHOR_RIGHT")
  GameTooltip:SetText(button:GetName())
  local keys = keysOf(button.commandName)
  GameTooltip:AddLine(#keys > 0 and table.concat(keys, ", ") or L["Not bound"], 1, 1, 1)
  GameTooltip:AddLine(L["Press a key to bind it. Escape or right click clears."], 0.6, 0.6, 0.6, true)
  GameTooltip:Show()
end

local function save()
  SaveBindings(GetCurrentBindingSet and GetCurrentBindingSet() or 1)
  tooltip()
end

local function bind(key)
  local command = catcher.button and catcher.button.commandName
  if not (key and command) or InCombatLockdown() then return end
  SetBinding(key, command)
  save()
end

local function clear()
  local command = catcher.button and catcher.button.commandName
  if not command or InCombatLockdown() then return end
  for _, key in ipairs(keysOf(command)) do SetBinding(key) end
  save()
end

catcher:SetScript("OnKeyDown", function(_, key)
  if key == "ESCAPE" then return clear() end
  bind(Bars.KeyName(key))
end)
catcher:SetScript("OnMouseDown", function(_, button)
  if button == "RightButton" then return clear() end
  bind(Bars.KeyName(MOUSE[button]))
end)
catcher:SetScript("OnMouseWheel", function(_, delta) bind(Bars.KeyName(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")) end)
-- The button's own OnLeave hides the tooltip as soon as the catcher covers it, so show ours on the catcher's enter.
catcher:SetScript("OnEnter", tooltip)
catcher:SetScript("OnLeave", function()
  catcher:Hide()
  if GameTooltip then GameTooltip:Hide() end
end)

local function hover(button)
  if not active or InCombatLockdown() or not button.commandName then return end
  catcher.button = button
  catcher:ClearAllPoints()
  catcher:SetAllPoints(button)
  catcher:Show()
end

-- shortcut: only the numbered bars' buttons; pet and stance buttons are Blizzard's, bind them in WoW's menu.
local hooked = {}
local function hookButtons()
  for id, bar in pairs(Bars.bars) do
    if type(id) == "number" then
      for _, button in ipairs(bar.buttons) do
        if not hooked[button] then
          hooked[button] = true
          button:HookScript("OnEnter", hover)
        end
      end
    end
  end
end

function Bars.IsKeybinding() return active end

function Bars.SetKeybinding(on)
  if on and not Bars.IsActive() then print(L["The Enhancer action bars are off."]); return end
  if on and InCombatLockdown() then print(L["Keys cannot be bound in combat."]); return end
  active = on and true or false
  if active then
    if Bars.IsUnlocked() then Bars.SetUnlocked(false) end
    hookButtons()
  else
    catcher:Hide()
  end
  if Bars.UpdateWindow then Bars.UpdateWindow() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function() if active then Bars.SetKeybinding(false) end end)

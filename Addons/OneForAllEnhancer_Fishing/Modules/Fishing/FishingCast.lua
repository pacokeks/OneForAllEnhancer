-- Casting: a hidden secure button that equips the pole, eats, applies a lure or casts. A double right-click into the world or
-- our own key clicks it. While the line is out, the key and a double right-click reel in through WoW's interact key.
-- The key only takes over while a pole is in hand (if wanted), so Space can stay the jump key otherwise.
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
if not (F and SetOverrideBinding and SetOverrideBindingClick and ClearOverrideBindings and InCombatLockdown) then return end
local Q = FLT.QoL
local BUTTON = "OneForAllEnhancerFishingButton"
F.BUTTON = BUTTON

local button = CreateFrame("Button", BUTTON, UIParent, "SecureActionButtonTemplate")
button:SetSize(1, 1)
button:Hide()
button:RegisterForClicks("AnyDown", "AnyUp") -- the client acts on the down or the up, as ActionButtonUseKeyDown says

local ATTRIBUTES = { "type", "spell", "macrotext" }
local function setAction(action)
  for _, name in ipairs(ATTRIBUTES) do button:SetAttribute(name, action and action[name]) end
end

-- What a press does: food, a lure or the cast with the pole in hand; nil while eating, when fishing is off or the pole is put on first.
local function decide()
  if not Q.Get("fishing") then return nil end
  if F.PoleEquipped() then
    local food = F.FoodStep and F.FoodStep()
    if food == "wait" then return nil end -- anything else would interrupt the meal
    if food then return { type = "macro", macrotext = "/use item:" .. food } end
    local lure = F.LureToApply()
    if lure then return { type = "macro", macrotext = ("/use item:%d\n/use %d"):format(lure, F.MAIN) } end
    local spell = F.SpellName()
    return spell and { type = "spell", spell = spell } or nil
  end
  if Q.Get("fishingAutoEquip") then F.EquipGear() else F.Say(FLT.L["Put on a fishing pole to cast."]) end
end

-- A press reaches the button as a down and an up, and the client acts on one of them: the action is decided once per
-- press. A press whose up never arrived is forgotten after two seconds.
local press
button:SetScript("PreClick", function()
  if InCombatLockdown() then return end -- attributes are locked in combat
  local now = GetTime()
  if not press or now - press.at > 2 then press = { action = decide(), at = now } end
  setAction(press.action)
end)

-- Binds key on owner: "cast" clicks our button, "reel" uses WoW's interact key on the bobber.
local function bind(owner, key, mode)
  if mode == "cast" then
    SetOverrideBindingClick(owner, true, key, BUTTON)
  elseif mode == "reel" then
    SetOverrideBinding(owner, true, key, "INTERACTTARGET")
  end
end

-- Double right-click ----------------------------------------------------------------------------------------------------
-- Casting: the second down binds the right button to our button for a moment, so its up casts. Reeling in: while the
-- line is out, the first down binds it to the interact key, so the second click reels in wherever the mouse is.
local mouseOwner = CreateFrame("Frame")
local armed, armedAt -- armedAt: a fresh table per arming, so an older timer cannot disarm a newer one

local function stopTurning()
  if IsMouselooking and IsMouselooking() and MouselookStop then MouselookStop() end
end

local function disarm()
  if not armed or InCombatLockdown() then return end
  ClearOverrideBindings(mouseOwner)
  armed = nil
end

local function arm(mode, seconds)
  local modifier = Q.Get("fishingModifier") or "NONE"
  local keys = { "BUTTON2" }
  -- with a modifier, the plain button too: the modifier may be let go before the mouse button
  if modifier ~= "NONE" then table.insert(keys, 1, modifier .. "-BUTTON2") end
  for _, key in ipairs(keys) do bind(mouseOwner, key, mode) end
  local stamp = {}
  armed, armedAt = mode, stamp
  C_Timer.After(seconds, function() if armedAt == stamp then disarm() end end)
end

button:SetScript("PostClick", function(_, _, down)
  if down then return end
  press = nil
  if not InCombatLockdown() then setAction(nil) end
  if armed ~= "cast" then return end
  disarm()
  stopTurning()
  C_Timer.After(0.1, stopTurning)
end)

-- The single modifier held ("NONE" without one), or nil while several are held.
local function heldModifier()
  local held = {}
  if IsShiftKeyDown() then held[#held + 1] = "SHIFT" end
  if IsAltKeyDown() then held[#held + 1] = "ALT" end
  if IsControlKeyDown() then held[#held + 1] = "CTRL" end
  if #held > 1 then return nil end
  return held[1] or "NONE"
end

local function frameUnderMouse()
  if GetMouseFoci then return GetMouseFoci()[1] end
  if GetMouseFocus then return GetMouseFocus() end
end

-- clicks on windows are not ours
local function overWorld()
  local focus = frameUnderMouse()
  return focus == nil or focus == WorldFrame
end

-- True when this down completes a double-click. Two downs within 0.03 s are one click; a third click starts anew.
local lastDown = 0
local function secondClick(window)
  local now = GetTime()
  local gap = now - lastDown
  if gap > 0.03 and gap <= window then
    lastDown = 0
    return true
  end
  lastDown = now
  return false
end

local function onMouseDown(mouseButton)
  if mouseButton ~= "RightButton" or not (Q.Get("fishing") and Q.Get("fishingDoubleClick")) then return end
  if heldModifier() ~= (Q.Get("fishingModifier") or "NONE") then return end
  if InCombatLockdown() or F.Swapping() or not overWorld() then return end
  local window = (Q.Get("fishingDoubleClickTime") or 400) / 1000
  if F.Channeling() then -- the line is out: this click arms reeling in
    lastDown = 0
    if armed ~= "reel" then arm("reel", window) end
    return
  end
  if not secondClick(window) or UnitExists("mouseover") then return end -- NPCs and players stay clickable
  if not F.PoleEquipped() and not (Q.Get("fishingWithoutPole") and Q.Get("fishingAutoEquip")) then return end
  press = nil
  arm("cast", 1)
  stopTurning() -- the up belongs to our button now, not to the camera
end

local mouse = CreateFrame("Frame")
if pcall(mouse.RegisterEvent, mouse, "GLOBAL_MOUSE_DOWN") then
  mouse:SetScript("OnEvent", function(_, _, mouseButton) onMouseDown(mouseButton) end)
elseif WorldFrame then
  WorldFrame:HookScript("OnMouseDown", function(_, mouseButton) onMouseDown(mouseButton) end)
end

-- The key -------------------------------------------------------------------------------------------------------------
local keyOwner = CreateFrame("Frame")
local boundKey, boundMode, pending

function F.Key()
  local key = Q.Get("fishingKey")
  return key ~= "" and key or nil
end

local function wantedMode()
  if not (Q.Get("fishing") and F.Key()) then return nil end
  if F.fishing and Q.Get("fishingReelWithKey") then return "reel" end
  if Q.Get("fishingKeyOnlyWithPole") and not F.PoleEquipped() then return nil end
  return "cast"
end

local function bindKey()
  local key, mode = F.Key(), wantedMode()
  if key == boundKey and mode == boundMode then return end
  ClearOverrideBindings(keyOwner)
  bind(keyOwner, key, mode)
  boundKey, boundMode = key, mode
end

-- Reeling in needs the game's soft interact on the bobber; these CVars change only while the line is out.
-- a CVar below lowest is raised to value; otherwise it stays as the player set it
local function atLeast(lowest, value)
  return function(current) return (tonumber(current) or 0) < lowest and value or nil end
end
local REEL = {
  SoftTargetInteract = atLeast(2, "3"), -- 2 and 3 include mouse and keyboard
  SoftTargetInteractRange = atLeast(25, "25"), -- the bobber lands up to ~20 yards out
  SoftTargetInteractOnlyInRange = function() return "0" end,
}

local function update()
  if InCombatLockdown() then pending = true; return end
  pending = false
  local reel = F.fishing and Q.Get("fishing")
    and ((Q.Get("fishingReelWithKey") and F.Key()) or Q.Get("fishingDoubleClick"))
  F.Override("reel", reel and REEL or nil)
  if armed == "reel" and not F.fishing then disarm() end
  bindKey()
end
F.OnChange(update)
F.Watch({ "fishing", "fishingKey", "fishingKeyOnlyWithPole", "fishingReelWithKey", "fishingDoubleClick" })

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
  disarm()
  if event == "PLAYER_REGEN_DISABLED" then
    -- still allowed here, just before the lockdown: in combat the key is the player's own again (jump)
    ClearOverrideBindings(keyOwner)
    boundKey, boundMode, pending = nil, nil, true
  elseif pending then
    update()
  end
end)

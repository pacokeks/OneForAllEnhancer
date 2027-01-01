local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.OptionEvents and C_Timer) then return end
local Q = FLT.QoL

local openedFPS
enhancer.OptionEvents("showFPS", "", nil, function(on)
  if not FramerateFrame then return end
  if on and not FramerateFrame:IsShown() then
    FramerateFrame:Show()
    openedFPS = true
  elseif not on and openedFPS then
    FramerateFrame:Hide()
    openedFPS = false
  end
end)

-- Restore the player's value, including after a reload. Leave later external changes alone.
local function switch(cvar, value, on)
    if not (GetCVar and SetCVar) then return end
    local db = OneForAllEnhancerDB
    if type(db) ~= "table" then
      if not on then return end
      db = {}
      OneForAllEnhancerDB = db
    end
    local saved = cvar .. "Previous"
    if on then
      db[saved] = db[saved] or GetCVar(cvar)
      if db[saved] then SetCVar(cvar, value) end
    elseif db[saved] then
      if GetCVar(cvar) == value then SetCVar(cvar, db[saved]) end
      db[saved] = nil
    end
end
enhancer.OptionEvents("muteLuaErrors", "", nil, function(on) switch("scriptErrors", "0", on) end)
enhancer.OptionEvents("disableDrunkGlow", "", nil, function(on) switch("ffxGlow", "0", on) end)
enhancer.OptionEvents("muteErrorSpeech", "", nil, function(on) switch("Sound_EnableErrorSpeech", "0", on) end)
enhancer.OptionEvents("disableDeathEffects", "", nil, function(on)
  switch("ffxDeath", "0", on)
  switch("ffxNether", "0", on)
end)
enhancer.OptionEvents("muteEmotes", "", nil, function(on) switch("Sound_EnableEmoteSounds", "0", on) end)
enhancer.OptionEvents("muteAmbience", "", nil, function(on) switch("Sound_EnableAmbience", "0", on) end)
enhancer.OptionEvents("chatTimestamps", "", nil, function(on) switch("showTimestamps", "%H:%M ", on) end)
enhancer.OptionEvents("classicChatInput", "", nil, function(on) switch("chatStyle", "classic", on) end)
enhancer.OptionEvents("hideTutorials", "", nil, function(on)
  switch("showTutorials", "0", on)
  switch("hideHelptips", "1", on)
end)
if hooksecurefunc then
  local function dismiss()
    if Q.Get("hideTutorials") and HelpTip and HelpTip.HideAll and not InCombatLockdown() then HelpTip:HideAll() end
  end
  if HelpTip and HelpTip.Show then hooksecurefunc(HelpTip, "Show", dismiss) end
end
enhancer.OptionEvents("hideScreenshot", "SCREENSHOT_SUCCEEDED", function()
  C_Timer.After(0, function()
    if Q.Get("hideScreenshot") and ActionStatus then ActionStatus:Hide() end
  end)
end)

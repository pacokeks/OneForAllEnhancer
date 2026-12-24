local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CinematicFrame and CinematicFrame.HookScript) then return end
local Q = FLT.QoL

local function automatic()
  return Q.Get("quickCinematicSkip") and Q.Get("autoCinematicSkip") and not (InCombatLockdown and InCombatLockdown())
end
CinematicFrame:HookScript("OnShow", function(self)
  if automatic() and self.isRealCinematic and StopCinematic then StopCinematic() end
end)
if MovieFrame and MovieFrame.HookScript then
  MovieFrame:HookScript("OnShow", function(self)
    if automatic() then self:Hide() end
  end)
end

-- One key press skips a cinematic or movie: we press Blizzard's own "skip?" confirm button for the player.
-- Click works while the question is still hidden, so Space and Enter skip without Escape first.
local SKIP_KEYS = { SPACE = true, ESCAPE = true, ENTER = true }

local function skipOn(frame, confirmButton)
  frame:HookScript("OnKeyUp", function(_, key)
    if not (SKIP_KEYS[key] and Q.Get("quickCinematicSkip")) then return end
    local button = confirmButton()
    if button then button:Click() end
  end)
end

skipOn(CinematicFrame, function() return CinematicFrameCloseDialogConfirmButton end)
if MovieFrame and MovieFrame.HookScript then
  skipOn(MovieFrame, function()
    local dialog = MovieFrame.CloseDialog
    return dialog and (dialog.ConfirmButton or (dialog.Buttons and dialog.Buttons.ConfirmButton))
  end)
end

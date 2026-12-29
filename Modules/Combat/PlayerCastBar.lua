-- The bar that shows the player's casts. EllesmereUI hides Blizzard's while one of its modules draws its own; those are
-- built after login, so the cast bar modules ask again for each cast. CraftCastTime.lua takes the function off again.
local _, enhancer = ...

function enhancer.PlayerCastBar()
  local owners = EllesmereUI and EllesmereUI._playerCastBarSuppressors
  local unitFrame = EllesmereUIUnitFrames_Player
  return owners and (owners.ResourceBars and ERB_CastBar or owners.UnitFrames and unitFrame and unitFrame.Castbar)
    or PlayerCastingBarFrame or CastingBarFrame
end

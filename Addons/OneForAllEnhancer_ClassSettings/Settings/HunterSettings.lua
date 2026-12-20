local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end

function Settings.HunterSettings(page)
  page:option("hunterPetSkills", "Hunter pet skills on hover", "Shows which pet skills and ranks a beast teaches and whether you have learned them. Hunters only.")
  page:option("hunterRangeBar", "Hunter range indicator", "Shows whether your target is in melee, the dead zone, shooting range, or too far. Shift-drag to move. Hunters only.")
end

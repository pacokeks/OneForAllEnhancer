local _, enhancer = ...
local FLT, Settings = enhancer.OneForAll, enhancer.Settings
if not (FLT and Settings and Settings.HunterSettings and Settings.PriestSettings) then return end

local L = FLT.L
local function N(s) return s end
local classes = {
  { token = "HUNTER", label = N"Hunter", build = Settings.HunterSettings },
  { token = "PRIEST", label = N"Priest", build = Settings.PriestSettings },
}

function Settings.pages.classSettings(page)
  local _, player = UnitClass("player")
  table.sort(classes, function(a, b)
    if a.token == player or b.token == player then return a.token == player and b.token ~= player end
    return L[a.label]:lower() < L[b.label]:lower()
  end)
  for _, class in ipairs(classes) do
    page:heading(class.label)
    class.build(page)
  end
end

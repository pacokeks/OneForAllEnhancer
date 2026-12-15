-- Static data of the Bars sub-addon: which bars exist, which Blizzard key bindings they take over, the settings of a
-- bar nobody changed, and the built-in profiles.
local _, enhancer = ...

-- Bar n shows the action slots (n-1)*12+1 .. n*12, so a bar id is the number of the action page it shows.
-- Bars 11 and 12 are left out: their pages belong to vehicles and possess, which bar 1 shows by itself.
enhancer.BarsData = {
  ids = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 13, 14, 15 },
  -- the bar takes the keys bound to these Blizzard commands (plus the button number); the others get their own
  -- entries in WoW's key binding menu (Bindings.xml)
  command = {
    [1] = "ACTIONBUTTON", [3] = "MULTIACTIONBAR3BUTTON", [4] = "MULTIACTIONBAR4BUTTON", [5] = "MULTIACTIONBAR2BUTTON",
    [6] = "MULTIACTIONBAR1BUTTON", [13] = "MULTIACTIONBAR5BUTTON", [14] = "MULTIACTIONBAR6BUTTON",
    [15] = "MULTIACTIONBAR7BUTTON",
  },
  -- point = the UIParent point the bar's top left corner is anchored to; x, y in UIParent units
  defaults = { grid = false, hotkeys = true, macros = true, enabled = false, buttons = 12, rows = 1, padding = 2, scale = 1, alpha = 1 },
  -- Leveling: fixed coordinates of a measured layout, six bars of twelve without gaps, in two columns of three.
  presets = {
    Default = {
      [1] = { enabled = true, grid = true, gryphons = true, point = "BOTTOM", x = -600, y = 47 },
      [6] = { point = "BOTTOM", x = -565, y = 115 },
      [5] = { point = "BOTTOM", x = 9, y = 115 },
      [3] = { rows = 12, point = "RIGHT", x = -91, y = 197 },
      [4] = { rows = 12, point = "RIGHT", x = -44, y = 197 },
      micro = { point = "BOTTOM", x = -33, y = 43, art = true, padding = 3, strip = true },
      bags = { point = "BOTTOM", x = 271, y = 47, strip = true, oneBag = false },
      xp = { point = "BOTTOM", x = -607, y = 84, width = 1192 },
      pet = { point = "BOTTOM", x = -130, y = 144 },
      stance = { point = "BOTTOM", x = -280, y = 144 },
      vehicle = { point = "BOTTOM", x = 225, y = 144 },
      extra = { point = "BOTTOM", x = -30, y = 220 },
      queue = { point = "TOPRIGHT", x = -225, y = -210 },
    },
    Leveling = {
      [1] = { enabled = true, padding = 0, point = "BOTTOMLEFT", x = 471.8409423828125, y = 60.53364181518555 },
      [2] = { enabled = true, padding = 0, point = "BOTTOM", x = -54.32550048828125, y = 60.53364181518555 },
      [3] = { enabled = true, padding = 0, point = "BOTTOM", x = -54.32550048828125, y = 150.3081512451172 },
      [4] = { enabled = true, padding = 0, point = "BOTTOMLEFT", x = 471.8409729003906, y = 150.5336303710938 },
      [5] = { enabled = true, padding = 0, point = "BOTTOM", x = -54.35546875, y = 105.5336456298828 },
      [6] = { enabled = true, padding = 0, point = "BOTTOMLEFT", x = 471.8409729003906, y = 105.5336456298828 },
      [7] = { point = "BOTTOM", x = -73.3742980957031, y = 207.187118530273 },
      [8] = { point = "BOTTOM", x = -50.97412109375, y = 228.747741699219 },
    },
  },
  defaultProfile = "Default",
}

local function N(s) return s end
local data = enhancer.BarsData
-- Forever uses a centred 570 x 53 frame for unplaced bars. Store the first button's top left.
for _, id in ipairs({ 2, 7, 8, 9, 10, 13, 14, 15 }) do
  data.presets.Default[id] = { point = "CENTER", x = -280, y = -226.5 + (id - 1) * 38 }
end

data.elements = { "micro", "bags", "xp", "pet", "stance", "vehicle", "extra", "queue" }
data.labels = {
  micro = N"Micro menu", bags = N"Bag bar", xp = N"XP and reputation", pet = N"Pet bar",
  stance = N"Stance bar", vehicle = N"Leave vehicle", extra = N"Extra action", queue = N"Queue status",
}
-- Coordinates are the visible content origins, including the inset of the reference layout.
data.positions = {
  micro = { point = "BOTTOMLEFT", x = 1.02125835418701, y = 37.3314895629883, art = false, padding = -2 },
  bags = { point = "BOTTOM", x = 485.5771484375, y = 70.82212829589844, oneBag = true },
  xp = { point = "BOTTOMLEFT", x = 426.7203674316406, y = 29.92104530334473, width = 1192 },
  pet = { point = "BOTTOMLEFT", x = 471.8409729003906, y = 182.5336608886719 },
  stance = { point = "BOTTOM", x = 296.8739013671875, y = 198.2549591064453 },
  vehicle = { point = "BOTTOM", x = 485.6748046875, y = 98.5839767456055 },
  extra = { point = "CENTER", x = -109.2351989746094, y = -267.0360870361328 },
  queue = { point = "TOPRIGHT", x = -222.988525390625, y = -248.6184692382813 },
}

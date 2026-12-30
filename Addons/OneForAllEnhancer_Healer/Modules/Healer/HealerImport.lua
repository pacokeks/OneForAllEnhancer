local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.QoL and H) then return end
local Q, L = FLT.QoL, FLT.L

-- One-time takeover of the click bindings and look the player set up in their previous healing frames addon, read
-- from that addon's saved variables (their global names are the only thing taken from it).

-- the other addon's name and saved variables: interface names we have to read, nothing else is taken from it
local SOURCE = { addon = "HealBot", spells = "HealBot_Config_Spells", skins = "Healbot_Config_Skins" }
local ADDON = SOURCE.addon
local COMMANDS = { A = "A", B = "B", C = "C", D = "D", E = "D", F = "F" } -- its own menu becomes the unit menu

local function bind(value)
  if type(value) ~= "string" or value == "" then return nil end
  local code, rest = value:match("^(%u):(.*)$")
  if code == "C" then return COMMANDS[rest] and ("C:" .. COMMANDS[rest]) or nil end
  if code == "S" or code == "I" or code == "E" then return value end
  return value:sub(1, 1) == "/" and H.MacroUnits(value) or value
end

local function first(tree, skin, ...)
  local node = type(tree) == "table" and tree[skin]
  for _, key in ipairs({ ... }) do node = type(node) == "table" and node[key] or nil end
  return type(node) == "table" and node or {}
end

local HEALTH_TEXT = { [1] = "current", [2] = "missing", [3] = "percent" }
local TOOLTIP_PLACE = { "corner", "left", "right", "above", "below", "cursor" }
local function percent(value) return type(value) == "number" and math.floor(value * 100 + 0.5) or nil end

-- Healer settings and bindings from the saved tables (spells: the per-character spell table, skins: the skins
-- table), and the clicks that also use a trinket. Skins keep only what differs from their defaults, so only those values come across.
function H.ImportValues(spells, skins)
  local binds = {}
  for key, value in pairs(type(spells) == "table" and type(spells.EnabledKeyCombo) == "table" and spells.EnabledKeyCombo or {}) do
    if H.SplitKey(key) then binds[key] = bind(value) end
  end
  local trinkets = {}
  for slot, name in pairs({ [13] = "EnabledSpellTrinket1", [14] = "EnabledSpellTrinket2" }) do
    trinkets[slot] = {}
    for key, on in pairs(type(spells) == "table" and type(spells[name]) == "table" and spells[name] or {}) do
      if on and type(key) == "string" and H.SplitKey(key) then trinkets[slot][key] = true end
    end
  end
  if next(binds) then binds.Right = H.DEFAULT_BINDS.Right end -- a plain right click stays the unit menu
  local settings = {}
  local skin = type(skins) == "table" and skins.Current_Skin
  if skin then
    local bar, text = first(skins.HealBar, skin, 1), first(skins.BarText, skin, 1)
    local icons, iconText = first(skins.IconSets, skin, 1, 1), first(skins.IconSetsText, skin, 1, 1)
    local colours, anchor = first(skins.BarCol, skin, 1), first(skins.Anchors, skin, 1)
    local function take(key, value) if value ~= nil then settings[key] = value end end
    take("healerWidth", bar.WIDTH); take("healerHeight", bar.HEIGHT); take("healerColumns", bar.NUMCOLS)
    take("healerColGap", bar.CMARGIN); take("healerRowGap", bar.RMARGIN)
    if bar.GRPCOLS ~= nil then settings.healerGroupColumns = bar.GRPCOLS and true or false end
    take("healerNameSize", text.HEIGHT); take("healerHealthSize", text.HHEIGHT)
    take("healerHealthText", HEALTH_TEXT[text.HLTHTYPE])
    take("healerOORAlpha", percent(colours.ORA))
    take("healerDebuffScale", percent(icons.DSCALE)); take("healerBuffScale", percent(icons.BSCALE))
    take("healerDebuffMax", icons.MAXDICONS); take("healerBuffMax", icons.MAXBICONS)
    take("healerDebuffTextSize", iconText.DBHEIGHT); take("healerBuffTextSize", iconText.BUFFHEIGHT)
    take("healerDebuffDuration", iconText.DBSDUR); take("healerBuffDuration", iconText.BUFFSDUR)
    take("healerDebuffStacks", iconText.DBSCNT); take("healerBuffStacks", iconText.BUFFSCNT)
    take("healerDurationShow", iconText.DBDURTHRH); take("healerBuffDurationShow", iconText.BUFFDURTHRH)
    take("healerDurationWarn", iconText.DBDURWARN)
    take("healerTooltipPosition", TOOLTIP_PLACE[first(skins.Frame, skin, 1).TIPLOC])
    if type(anchor.X) == "number" and type(anchor.Y) == "number" then settings.healerPos = { anchor.X, anchor.Y } end
  end
  return settings, binds, trinkets
end

local function say(text) DEFAULT_CHAT_FRAME:AddMessage("OneForAll Enhancer: " .. text, 1, 1, 1) end

local function loaded()
  return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(ADDON)
end

-- Copies the values over; returns false when there is nothing to read.
function H.Import()
  local spells, skins = _G[SOURCE.spells], _G[SOURCE.skins]
  if type(spells) ~= "table" and type(skins) ~= "table" then return false end
  local settings, binds, trinkets = H.ImportValues(spells, skins)
  for key, value in pairs(settings) do Q.Set(key, value) end
  if next(binds) then
    local _, data = H.Binds()
    data.binds, data.trinkets = binds, trinkets
  end
  if H.RefreshBinds then H.RefreshBinds() end
  if H.Refresh then H.Refresh() end
  return true
end

-- once per character, the first time Healer runs while the other addon is loaded
function H.TakeOver()
  if not Q.Get("healer") then return end
  local _, data = H.Binds()
  if not data.imported and loaded() and H.Import() then
    data.imported = true
    say(L["Healer took over your click bindings and frame layout from %s."]:format(ADDON))
  end
  -- earlier imports also replaced the right click: back to the menu once, later choices stay
  if data.imported and not data.rightMenu then
    data.rightMenu = true
    data.binds.Right = H.DEFAULT_BINDS.Right
    if H.RefreshBinds then H.RefreshBinds() end
  end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function()
  H.TakeOver()
  if Q.Get("healer") and loaded() then
    say(L["%s is running too. Turn it off in the AddOn list if you use Healer instead."]:format(ADDON))
  end
end)

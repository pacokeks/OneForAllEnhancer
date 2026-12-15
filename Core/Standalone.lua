-- Without OneForAll: a small stand-in for the parts of OneForAll that Enhancer builds on (settings store, texts and
-- helpers here; widgets in StandaloneWidgets.lua). Core.lua takes it as FLT when OneForAll is missing. With OneForAll
-- this file does nothing.
local addon, enhancer = ...
if OneForAll then return end
enhancer.Standalone = true
local FLT = { UI = {} }
enhancer.OneForAllShim = FLT

-- Settings: OneForAllEnhancerDB[key], else the default. Like OneForAll's store, each key has one listener (Q.On
-- replaces it), and a change in combat is saved at once but only reported after combat.
local Q, listeners, waiting = { DEFAULTS = {} }, {}, nil
local store = {} -- until our saved variables arrive (ADDON_LOADED)
FLT.QoL = Q
function Q.Get(key)
  local value = store[key]
  if value == nil then value = Q.DEFAULTS[key] end
  return value
end
function Q.Set(key, value)
  store[key] = value
  local fn = listeners[key]
  if not fn then return end
  if InCombatLockdown and InCombatLockdown() then
    waiting = waiting or {}
    waiting[key] = true
    return
  end
  fn(value)
end
function Q.On(key, fn) listeners[key] = fn end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event, name)
  if event == "PLAYER_REGEN_ENABLED" then
    local keys = waiting
    waiting = nil
    for key in pairs(keys or {}) do if listeners[key] then listeners[key](Q.Get(key)) end end
    return
  end
  if name ~= addon then return end
  if type(OneForAllEnhancerDB) ~= "table" then OneForAllEnhancerDB = {} end
  if type(OneForAllEnhancerCharDB) ~= "table" then OneForAllEnhancerCharDB = {} end
  store = OneForAllEnhancerDB
  -- some modules applied their switches while loading, before the saved values were known: tell them now
  for key, fn in pairs(listeners) do
    local value = store[key]
    if value ~= nil and type(value) ~= "table" and value ~= Q.DEFAULTS[key] then fn(value) end
  end
end)

-- Texts: Enhancer's translations (Locales/Locales.lua) in the client's language, else the English key itself.
FLT.L = setmetatable({}, { __index = function(_, key) return key end })
FLT.LANGUAGES = { { key = "enUS", label = "English" }, { key = "deDE", label = "Deutsch" },
  { key = "frFR", label = "Français" }, { key = "esES", label = "Español" },
  { key = "ptBR", label = "Português (Brasil)" }, { key = "ruRU", label = "Русский" } }
local ALIAS = { esMX = "esES", enGB = "enUS" }
function FLT.ClientLocale()
  local code = GetLocale and GetLocale() or "enUS"
  return ALIAS[code] or code
end
function FLT.Language()
  local code = FLT.ClientLocale()
  for _, language in ipairs(FLT.LANGUAGES) do if language.key == code then return code end end
  return "enUS"
end

-- Helpers
local reported = false
function FLT.Msg(text) print("|cffe6a838OneForAll Enhancer|r: " .. tostring(text)) end
function FLT.SafeCall(tag, fn, ...)
  if type(fn) ~= "function" then return false end
  local ok, err = pcall(fn, ...)
  if not ok and not reported then
    reported = true -- one line is enough; later errors of the session stay quiet
    FLT.Msg(tostring(tag) .. ": " .. tostring(err))
  end
  return ok
end
function FLT.IsSecret(...)
  if not issecretvalue then return false end
  for i = 1, select("#", ...) do
    if issecretvalue((select(i, ...))) then return true end
  end
  return false
end
function FLT.Str(value)
  if type(value) ~= "string" or FLT.IsSecret(value) then return nil end
  return value
end
function FLT.CharKey() return UnitGUID and UnitGUID("player") end
function FLT.Name(text) return text end
function FLT.SkinC(...) return ... end
function FLT.TextC(...) return ... end
function FLT.SkinBlizz(frame) return frame end
function FLT.NewFS(owner, name, layer, template)
  return owner:CreateFontString(name, layer or "OVERLAY", template or "GameFontNormal")
end
function FLT.SetTex(texture, path) texture:SetTexture(path) end

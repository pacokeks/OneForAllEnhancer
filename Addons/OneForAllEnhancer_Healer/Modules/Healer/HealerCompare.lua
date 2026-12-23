local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.QoL and H and H.DebuffGroups) then return end
local Q = FLT.QoL

-- /healer compare: for every bar, the auras the client lists, what Healer wants to show and draws, and what HealBot
-- draws for the same unit when it is loaded. The chat gets one line per unit and kind; the full report is saved in
-- OneForAllEnhancerCharDB.healerCompare (on disk after /reload).

local KEPT = 10 -- reports
local KINDS = { { name = "debuffs", filter = "HARMFUL" }, { name = "buffs", filter = "HELPFUL" } }

local function secret(value) return FLT.IsSecret and FLT.IsSecret(value) or false end
local function text(value)
  if secret(value) then return "<secret>" end
  if type(value) == "number" and value % 1 ~= 0 then return ("%.2f"):format(value) end
  return tostring(value)
end
-- object:method(...), or "closed" when the client refuses to answer
local function ask(object, method, ...)
  local ok, value = pcall(function(...) return object[method](object, ...) end, ...)
  if not ok then return "closed" end
  return value
end
local function call(fn, ...)
  if type(fn) ~= "function" then return "missing" end
  local ok, value = pcall(fn, ...)
  if ok then return value end
  return "error"
end

-- Harmful auras on friends may only be matched by spell ID when Blizzard marks the spell as never secret.
local function publicID(id)
  local level = Enum and Enum.SecrecyLevel and Enum.SecrecyLevel.NeverSecret
  if level == nil or not (C_Secrets and C_Secrets.GetSpellAuraSecrecy) then return true end
  local ok, value = pcall(C_Secrets.GetSpellAuraSecrecy, id)
  return ok and not secret(value) and value == level
end

-- Whether a readable aura passes the filters we hand to Blizzard's container; nil when a needed field is secret.
function H.FilterPasses(filter, aura, harmful)
  if not filter then return true end
  if secret(aura.spellId) or secret(aura.dispelName) or secret(aura.isBossAura) or secret(aura.duration)
    or secret(aura.isFromPlayerOrPlayerPet) then return nil end
  local id, kind = aura.spellId, aura.dispelName or ""
  local matchable = not harmful or publicID(id)
  if filter.includeSpellIDs and not (matchable and filter.includeSpellIDs[id]) then return false end
  if matchable and filter.excludeSpellIDs and filter.excludeSpellIDs[id] then return false end
  if filter.includeDispelTypes and not filter.includeDispelTypes[kind] then return false end
  if filter.excludeDispelTypes and filter.excludeDispelTypes[kind] then return false end
  if filter.isBossOrRoleAura ~= nil and (aura.isBossAura or false) ~= filter.isBossOrRoleAura then return false end
  if filter.isFromPlayerOrPlayerPet ~= nil
    and (aura.isFromPlayerOrPlayerPet or false) ~= filter.isFromPlayerOrPlayerPet then return false end
  if filter.maxDuration and (aura.duration == 0 or aura.duration > filter.maxDuration) then return false end
  return true
end

-- Whether a group shows the aura. The shield lockout is no filter match: Healer reads and draws it itself.
function H.GroupTakes(group, aura, harmful)
  if not group.shield then return H.FilterPasses(group.candidateFilters, aura, harmful) end
  if secret(aura.spellId) then return nil end
  return aura.spellId == 6788
end

local function groupsOf(kind)
  if kind.filter == "HELPFUL" then
    if not Q.Get("healerBuffs") then return {} end
    return { H.BuffGroup(), H.ExtraBuffGroup() }
  end
  if not Q.Get("healerDebuffs") then return {} end
  return H.DebuffGroups(H.playerClass, Q.Get("healerDebuffAll"), H.HiddenSpellIDs(Q.Get("healerDebuffExtra")),
    H.HiddenSpellIDs(Q.Get("healerDebuffHidden")))
end
-- The key of the first group that takes the aura, false for none, nil when that cannot be told.
local function wantedBy(groups, aura, kind)
  local answer = false
  for _, group in ipairs(groups) do
    local passes = H.GroupTakes(group, aura, kind.filter == "HARMFUL")
    if passes and group.filter:find("PLAYER", 1, true) then
      if secret(aura.sourceUnit) then passes = nil else passes = aura.sourceUnit == "player" end
    end
    if passes then return group.key end
    if passes == nil then answer = nil end
  end
  return answer
end

local function auras(unit, filter)
  local list = call(C_UnitAuras and C_UnitAuras.GetUnitAuras, unit, filter)
  if secret(list) or type(list) ~= "table" or (canaccesstable and not canaccesstable(list)) then return nil, text(list) end
  return list
end

-- One of Blizzard's containers: its own state, then every aura button on screen. Returns the number shown, or nil.
local function container(say, label, box)
  local shown, total = 0, 0
  local lines = {}
  local ok, children = pcall(function() return { box:GetChildren() } end)
  for _, child in ipairs(ok and children or {}) do
    total = total + 1
    local isShown = ask(child, "IsShown")
    if secret(isShown) or isShown == "closed" then shown = nil
    elseif isShown then
      if shown then shown = shown + 1 end
      lines[#lines + 1] = ("      icon: visible=%s alpha=%s level=%s size=%sx%s texture=%s"):format(text(ask(child, "IsVisible")),
        text(ask(child, "GetEffectiveAlpha")), text(ask(child, "GetFrameLevel")), text(ask(child, "GetWidth")),
        text(ask(child, "GetHeight")), text(child.ofaeIcon and ask(child.ofaeIcon, "GetTexture")))
    end
  end
  say(("    %s: unit=%s enabled=%s shown=%s visible=%s alpha=%s level=%s size=%sx%s, %s of %d aura buttons shown"):format(label,
    text(ask(box, "GetUnit")), text(ask(box, "IsEnabled")), text(ask(box, "IsShown")), text(ask(box, "IsVisible")),
    text(ask(box, "GetEffectiveAlpha")), text(ask(box, "GetFrameLevel")), text(ask(box, "GetWidth")),
    text(ask(box, "GetHeight")), shown and tostring(shown) or "unknown", total))
  for _, line in ipairs(lines) do say(line) end
  return shown
end

local function healBotButton(unit)
  for _, button in pairs(type(HealBot_Buttons) == "table" and HealBot_Buttons or {}) do
    if button.unit == unit and button.status and button.status.events then return button end
  end
end
-- HealBot's own icons: 1-50 are buffs, 51-89 debuffs; a removed icon stays there with alpha 0.
local function healBotIcons(say, button, kind)
  local count = 0
  for index = kind.filter == "HARMFUL" and 51 or 1, kind.filter == "HARMFUL" and 89 or 50 do
    local icon = button.gref and button.gref.icon and button.gref.icon[index]
    local alpha = icon and ask(icon, "GetAlpha")
    if icon and (secret(alpha) or alpha ~= 0) and ask(icon, "GetTexture") then
      count = count + 1
      say(("    HealBot icon %d: visible=%s alpha=%s texture=%s"):format(index, text(ask(icon, "IsVisible")), text(alpha),
        text(ask(icon, "GetTexture"))))
    end
  end
  return count
end

local function compareUnit(say, brief, button)
  local unit = button.unit
  say(("%s: shown=%s alpha=%s level=%s, aura rows %s"):format(unit, text(ask(button, "IsVisible")), text(ask(button, "GetEffectiveAlpha")),
    text(ask(button, "GetFrameLevel")), button.auraShape and "built" or "NOT BUILT"))
  local theirs = healBotButton(unit)
  for _, kind in ipairs(KINDS) do
    local list, why = auras(unit, kind.filter)
    local groups, wanted = groupsOf(kind), 0
    say(("  %s: client lists %s"):format(kind.name, list and #list or why))
    for _, aura in ipairs(list or {}) do
      if secret(aura) or (canaccesstable and not canaccesstable(aura)) then
        say("    <secret aura>")
        wanted = nil
      else
        local key = wantedBy(groups, aura, kind)
        if key == nil then wanted = nil elseif key and wanted then wanted = wanted + 1 end
        say(("    %s %s: type=%s boss=%s duration=%s source=%s icon=%s -> Healer %s"):format(text(aura.spellId), text(aura.name),
          text(aura.dispelName), text(aura.isBossAura), text(aura.duration), text(aura.sourceUnit), text(aura.icon),
          key or (key == nil and "cannot tell" or "does not want it")))
      end
    end
    local row = kind.filter == "HARMFUL" and button.debuffRow or kind.filter == "HELPFUL" and button.buffRow or nil
    local drawn = row and container(say, "Healer row", row) or (not row and 0 or nil)
    if row and row.soul then
      if row.soul.slot then container(say, "Healer Weakened Soul slot", row.soul.slot) end
      local soul = ask(row.soul.art, "IsShown")
      if drawn and soul == true then drawn = drawn + 1 end
      say("    Healer Weakened Soul icon: shown=" .. text(soul))
    end
    local other = theirs and healBotIcons(say, theirs, kind)
    -- in combat HealBot draws with containers of its own, which are only in the report
    local most = Q.Get(kind.filter == "HARMFUL" and "healerDebuffMax" or "healerBuffMax")
    -- the client may keep secret which icons its containers show; then what Healer wants has to do
    local mine = drawn or wanted and math.min(wanted, most)
    -- HealBot may be paused, e.g. while mounted (its default)
    local paused = theirs and call(kind.filter == "HARMFUL" and HealBot_Forever_DebuffsEnabled or HealBot_Forever_BuffsEnabled) == false
    local differs = mine and (theirs and not paused and not InCombatLockdown() and mine ~= other or wanted and mine < math.min(wanted, most))
    brief(("%s %s: client %s, Healer wants %s, draws %s, HealBot %s%s"):format(unit, kind.name, list and #list or why,
      wanted or "?", drawn or "?", paused and "paused" or theirs and other or "-", differs and "  <-- DIFFERENT" or ""))
  end
  if theirs then
    local ok, children = pcall(function() return { theirs:GetChildren() } end)
    for _, child in ipairs(ok and children or {}) do
      if ask(child, "GetObjectType") == "AuraContainer" then container(say, "HealBot combat row", child) end
    end
  end
end

local function settings(say)
  local parts = {}
  for _, key in ipairs({ "healerDebuffs", "healerDebuffAll", "healerDebuffExtra", "healerDebuffHidden", "healerDebuffMax",
    "healerDebuffScale", "healerDebuffColour", "healerBuffs", "healerBuffExtra", "healerBuffHidden", "healerDimHealthy", "healerDimAlpha" }) do
    parts[#parts + 1] = key .. "=" .. text(Q.Get(key))
  end
  say("Healer settings: " .. table.concat(parts, " "))
  if type(HealBot_Config_Cures) ~= "table" then return end
  parts = {}
  local _, _, types = pcall(HealBot_Forever_GetDebuffTypes) -- types, their names as text, scoped
  parts[1] = "types to remove=" .. (text(types) == "" and "none" or text(types))
  parts[2] = "debuffs on=" .. text(call(HealBot_Forever_DebuffsEnabled))
  parts[3] = "buffs on=" .. text(call(HealBot_Forever_BuffsEnabled))
  for _, key in ipairs({ "AlwaysShowBoss", "AlwaysShowTimed", "ShowTimeMaxDuration", "IgnoreFastDurDebuffs", "IgnoreFriendDebuffs", "IgnoreCannotDispell" }) do
    parts[#parts + 1] = key .. "=" .. text(HealBot_Config_Cures[key])
  end
  for kind, on in pairs(HealBot_Config_Cures.HealBot_Custom_Debuffs_All or {}) do parts[#parts + 1] = "all " .. text(kind) .. "=" .. text(on) end
  for id, priority in pairs(HealBot_Globals and HealBot_Globals.CustomDebuffs or {}) do
    parts[#parts + 1] = "own " .. text(id) .. "=" .. text(priority)
  end
  say("HealBot settings: " .. table.concat(parts, " "))
end

function H.Compare()
  local lines = {}
  local function say(line) lines[#lines + 1] = line end
  local function brief(line) say("  = " .. line); print("Healer: " .. line) end
  say(("%s class=%s combat=%s auras secret=%s HealBot=%s"):format(date("%Y-%m-%d %H:%M:%S"), text(H.playerClass),
    text(InCombatLockdown()), text(call(C_Secrets and C_Secrets.ShouldAurasBeSecret)),
    type(HealBot_Buttons) == "table" and "loaded" or "NOT LOADED"))
  if type(HealBot_Buttons) ~= "table" then print("Healer: HealBot is not loaded. Turn it on in the AddOn list to compare both.") end
  FLT.SafeCall("Healer", settings, say)
  local units = 0
  for _, button in ipairs(H.buttons or {}) do
    if button.unit and UnitExists(button.unit) then
      units = units + 1
      -- a unit that fails must not cost the report of the others
      if not FLT.SafeCall("Healer", compareUnit, say, brief, button) then say("  report failed, see /ofa errors") end
    end
  end
  if units == 0 then brief("no bars on screen") end
  OneForAllEnhancerCharDB = OneForAllEnhancerCharDB or {}
  local saved = OneForAllEnhancerCharDB.healerCompare or {}
  OneForAllEnhancerCharDB.healerCompare = saved
  table.insert(saved, 1, lines)
  saved[KEPT + 1] = nil
  print("Healer: full report saved. Type /reload to write it to disk.")
end

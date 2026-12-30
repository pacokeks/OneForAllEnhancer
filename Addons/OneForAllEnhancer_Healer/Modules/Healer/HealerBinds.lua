local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.QoL and H) then return end

-- Click casting: one action per modifier and mouse button, kept per character. Stored values:
--   "S:<spellID>^<name>"  a spell (the name may carry a rank, "Flash Heal(Rank 6)")
--   "I:<itemID>"          an item
--   "C:<letter>"          a command from H.COMMANDS (target, assist, focus, menu, stop casting)
--   "/..."                macro text; {unit} stands for the bar's unit ({unit}target, {unit}targettarget)
--   "M:<name>"            one of the player's own WoW macros; same {unit}, and its text is read anew on every change
--   anything else         a spell name, or such a macro's name from an import

H.DEFAULT_BINDS = { Left = "C:A", Right = "C:D" } -- target, menu

local scratch
function H.Binds()
  local db = enhancer.Standalone and OneForAllEnhancerCharDB or OneForAllCharDB
  local data = enhancer.CharData and enhancer.CharData(db, "enhancerHealer")
  if not data then scratch = scratch or {}; data = scratch end
  if type(data.binds) ~= "table" then
    data.binds = {}
    for key, value in pairs(H.DEFAULT_BINDS) do data.binds[key] = value end
  end
  return data.binds, data
end

local function spellName(id, api)
  api = api or _G
  if api.C_Spell and api.C_Spell.GetSpellName then return api.C_Spell.GetSpellName(id) end
  return api.GetSpellInfo and (api.GetSpellInfo(id))
end

-- Unit words that macros written for the previous healing frames addon contain, longest first, as our {unit} forms.
local UNIT_WORDS = { { "hbtargettargettarget", "{unit}targettarget" }, { "hbtargettarget", "{unit}target" },
  { "hbtargetpet", "{unit}pet" }, { "hbtarget", "{unit}" } }
function H.MacroUnits(text)
  for _, pair in ipairs(UNIT_WORDS) do text = text:gsub(pair[1], pair[2]) end
  return text
end

-- The text of the player's own WoW macro `name`, nil without one.
function H.MacroBody(name, api)
  api = api or _G
  local index = api.GetMacroIndexByName and api.GetMacroIndexByName(name) or 0
  if index == 0 then return nil end
  return H.MacroUnits(select(3, api.GetMacroInfo(index)) or "")
end

-- The macros the click picker offers, general ones first. Clicks find them by name, so of two with the same name only
-- the first is listed.
function H.MacroList()
  local list, seen = {}, {}
  if not (GetNumMacros and GetMacroInfo) then return list end
  local general, character = GetNumMacros()
  local function add(first, count)
    for index = first + 1, first + (count or 0) do
      local name, icon = GetMacroInfo(index)
      if name and name:find("%S") and not seen[name] then
        seen[name] = true
        list[#list + 1] = { text = name, icon = icon }
      end
    end
  end
  add(0, general)
  add(MAX_ACCOUNT_MACROS or 120, character)
  return list
end

-- A stored value as { kind = "spell"|"item"|"macro"|<command kind>, value }; an own WoW macro also has its name.
function H.ParseBind(stored, api)
  if type(stored) ~= "string" or stored == "" then return nil end
  local code, rest = stored:match("^(%u):(.*)$")
  if code == "S" then
    local id, name = rest:match("^(%d*)%^?(.*)$")
    if name == "" then name = tonumber(id) and spellName(tonumber(id), api) end
    return name and name ~= "" and { kind = "spell", value = name } or nil
  elseif code == "I" then
    return tonumber(rest) and { kind = "item", value = "item:" .. rest } or nil
  elseif code == "C" then
    local command = H.COMMANDS[rest]
    return command and { kind = command.kind } or nil
  elseif code == "E" then
    return rest ~= "" and { kind = "macro", value = "/" .. rest:lower() } or nil
  elseif code == "M" then
    return rest ~= "" and { kind = "macro", value = H.MacroBody(rest, api) or "", name = rest } or nil
  elseif stored:sub(1, 1) == "/" then
    return { kind = "macro", value = stored }
  end
  local body = H.MacroBody(stored, api)
  if body then return { kind = "macro", value = body, name = stored } end
  return { kind = "spell", value = stored }
end

-- Attribute prefix and suffix of a key such as "Alt-ShiftRight": "alt-shift-", "2".
local SUFFIX = { Left = "1", Right = "2", Middle = "3" }
function H.SplitKey(key)
  for _, button in ipairs(H.BUTTONS) do
    local mod = key:sub(1, -#button - 1)
    if key:sub(-#button) == button then
      local valid = false
      for _, known in ipairs(H.MODIFIERS) do if known == mod then valid = true end end
      if valid then return mod == "" and "" or (mod:lower() .. "-"), SUFFIX[button] or button:match("%d+") end
    end
  end
end

local NAMES = { "type", "spell", "item", "macrotext" }

-- The clicks that also use a trinket: { [13] = { [key] = true }, [14] = ... }, by inventory slot.
function H.Trinkets()
  local _, data = H.Binds()
  data.trinkets = data.trinkets or {}
  return data.trinkets
end

local MACRO_LIMIT = 255 -- the client's limit for macro text

-- The macro for `action` with the trinkets ticked for `key` in front, nil without any or when it gets too long.
local function trinketMacro(trinkets, key, action, unit)
  local use = ""
  for slot = 13, 14 do
    if trinkets and trinkets[slot] and trinkets[slot][key] then use = use .. "/use " .. slot .. "\n" end
  end
  if use == "" or action.value == "" then return nil end
  local cast
  if action.kind == "spell" then cast = ("/cast [@%s] %s"):format(unit, action.value)
  elseif action.kind == "item" then cast = ("/use [@%s] %s"):format(unit, action.value)
  elseif action.kind == "macro" then cast = action.value:gsub("{unit}", unit)
  else return nil end
  return #use + #cast <= MACRO_LIMIT and use .. cast or nil
end

-- Every click attribute of a bar for `binds` on `unit`. Unbound clicks map to false, so applying the table also
-- clears what an earlier binding set.
function H.ClickAttributes(binds, unit, api, trinkets)
  local attributes = {}
  for _, mod in ipairs(H.MODIFIERS) do
    for _, button in ipairs(H.BUTTONS) do
      local prefix, suffix = H.SplitKey(mod .. button)
      for _, name in ipairs(NAMES) do attributes[prefix .. name .. suffix] = false end
      local action = H.ParseBind(binds[mod .. button], api)
      if action then
        local kind = action.kind
        local withTrinket = trinketMacro(trinkets, mod .. button, action, unit)
        if withTrinket then
          attributes[prefix .. "type" .. suffix] = "macro"
          attributes[prefix .. "macrotext" .. suffix] = withTrinket
        elseif kind == "spell" or kind == "item" then
          attributes[prefix .. "type" .. suffix] = kind
          attributes[prefix .. kind .. suffix] = action.value
        elseif kind == "macro" or kind == "stop" then
          attributes[prefix .. "type" .. suffix] = "macro"
          attributes[prefix .. "macrotext" .. suffix] = kind == "stop" and "/stopcasting"
            or (action.value:gsub("{unit}", unit))
        else
          attributes[prefix .. "type" .. suffix] = kind == "menu" and "togglemenu" or kind
        end
      end
    end
  end
  return attributes
end

-- /click sends a left click to a secure action button, independent of the original mouse button.
local function menuMacro(button)
  if not button.ofaeMenuMacro then
    local name = button:GetName() .. "Menu"
    local menu = CreateFrame("Button", name, button, "SecureActionButtonTemplate")
    menu:SetAllPoints(button)
    menu:EnableMouse(false)
    menu:RegisterForClicks("AnyUp")
    menu:SetAttribute("useOnKeyDown", false)
    menu:SetAttribute("useparent-unit", true)
    menu:SetAttribute("type1", "togglemenu")
    menu:SetAttribute("*type1", "togglemenu")
    button.ofaeMenuMacro = "/click " .. name
  end
  return button.ofaeMenuMacro
end

function H.FullMenu(unit)
  local Q = FLT.QoL
  if not Q.Get("healerFullMenu") or InCombatLockdown() or not unit then return false end
  local _, zone = IsInInstance()
  if not ((zone == "none" and Q.Get("healerFullMenuWorld"))
      or (zone == "party" and Q.Get("healerFullMenuDungeon"))) then return false end
  local hp, max = UnitHealth(unit), UnitHealthMax(unit)
  return not FLT.IsSecret(hp) and not FLT.IsSecret(max) and max and max > 0 and hp == max
end

-- Change only this click, so entering combat never leaves a full-health binding on the bar.
function H.BeforeMenuClick(button, mouse)
  if mouse ~= "RightButton" or IsModifierKeyDown() or not H.FullMenu(button.unit) then return end
  local macro = menuMacro(button)
  button.ofaeRight = button:GetAttribute("type2") or false
  button.ofaeRightMacro = button:GetAttribute("macrotext2")
  button:SetAttribute("macrotext2", macro)
  button:SetAttribute("type2", "macro")
end

function H.AfterMenuClick(button)
  if button.ofaeRight == nil then return end
  button:SetAttribute("type2", button.ofaeRight or nil)
  button:SetAttribute("macrotext2", button.ofaeRightMacro)
  button.ofaeRight, button.ofaeRightMacro = nil, nil
end

-- Sets a bar's click attributes. Secure buttons accept them only out of combat; HealerFrames calls this then.
function H.ApplyBinds(button, unit)
  local attributes, names = H.ClickAttributes(H.Binds(), unit, nil, H.Trinkets()), {}
  for name in pairs(attributes) do names[#names + 1] = name end
  table.sort(names) -- a fixed order keeps the golden trace stable
  for _, name in ipairs(names) do
    local value = attributes[name]
    -- SecureUnitButton can drop modified menus without a matching Blizzard click binding.
    if value == "togglemenu" and name:find("-type") then
      button:SetAttribute(name:gsub("type", "macrotext"), menuMacro(button))
      value = "macro"
    end
    button:SetAttribute(name, value or nil)
  end
  if H.ApplyResurrect then H.ApplyResurrect(button, unit, attributes) end
end

-- Changes one binding (value nil or "" clears it) and reapplies them to every bar once out of combat.
function H.SetBind(key, value)
  local binds = H.Binds()
  binds[key] = value ~= "" and value or nil
  if H.RefreshBinds then H.RefreshBinds() end
end

-- Whether the click `key` also uses the trinket in inventory slot 13 or 14.
function H.SetTrinket(slot, key, on)
  local trinkets = H.Trinkets()
  trinkets[slot] = trinkets[slot] or {}
  trinkets[slot][key] = on or nil
  if H.RefreshBinds then H.RefreshBinds() end
end

-- UPDATE_MACROS: reapplies the clicks, but only when a macro they use changed (other modules edit theirs often).
local applied = ""
function H.MacrosChanged()
  local texts = {}
  for key, stored in pairs(H.Binds()) do
    local action = H.ParseBind(stored)
    if action and action.name then texts[#texts + 1] = key .. stored .. action.value end
  end
  table.sort(texts)
  local now = table.concat(texts, "\n")
  if now == applied then return end
  applied = now
  if H.RefreshBinds then H.RefreshBinds() end
end

-- What the binding window shows for a stored value.
function H.DescribeBind(stored)
  local action = H.ParseBind(stored)
  if not action then return "" end
  if action.kind == "spell" or action.kind == "macro" then return action.name or action.value end
  if action.kind == "item" then
    local id = tonumber(action.value:match("%d+"))
    local name = id and C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
    return name or action.value
  end
  for _, command in pairs(H.COMMANDS) do
    if command.kind == action.kind then return FLT.L[command.label] end
  end
  return stored
end

-- The spells the click picker offers: every castable spell of the spellbook with each rank (Forever gives every rank
-- its own spell ID), sorted by name and rank. Passive spells and those not learned yet stay out; with `noAttacks`
-- also spells that only harm (Smite), not those that can do both (Holy Shock).
function H.SpellbookSpells(api, noAttacks)
  api = api or _G
  local book, list = api.C_SpellBook, {}
  local bank = api.Enum and api.Enum.SpellBookSpellBank and api.Enum.SpellBookSpellBank.Player
  if not (book and book.GetSpellBookItemName and book.GetSpellBookItemType and bank) then return list end
  local types, spell = api.Enum.SpellBookItemType or {}, api.C_Spell or {}
  local passive = spell.IsSpellPassive or api.IsPassiveSpell
  local function attack(id)
    return noAttacks and spell.IsSpellHarmful and spell.IsSpellHarmful(id) == true
      and not (spell.IsSpellHelpful and spell.IsSpellHelpful(id) == true)
  end
  for index = 1, 1000 do
    local name, sub = book.GetSpellBookItemName(index, bank)
    if not name then break end
    local kind, id = book.GetSpellBookItemType(index, bank)
    local future = kind == "FUTURESPELL" or kind == "FLYOUT" or (kind ~= nil and (kind == types.FutureSpell or kind == types.Flyout))
    if id and type(name) == "string" and not future and not (passive and passive(id)) and not attack(id) then
      sub = type(sub) == "string" and sub or ""
      list[#list + 1] = { id = id, name = name, rank = tonumber(sub:match("(%d+)")) or 0,
        text = sub ~= "" and (name .. "(" .. sub .. ")") or name, icon = spell.GetSpellTexture and spell.GetSpellTexture(id) }
    end
  end
  table.sort(list, function(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return a.rank < b.rank
  end)
  return list
end

-- The stored value for a picked spell (see the formats at the top).
function H.SpellBind(spell) return "S:" .. spell.id .. "^" .. spell.text end

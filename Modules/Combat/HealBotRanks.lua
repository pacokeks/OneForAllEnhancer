-- HealBot spell ranks: finds HealBot click bindings below the highest known rank and offers to raise them.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end

local Q, L = FLT.QoL, FLT.L
local function charDB() return enhancer.Standalone and OneForAllEnhancerCharDB or OneForAllCharDB end
local setting, dialog = "healBotLowRank", "OFA_ENHANCER_HEALBOT_RANK"
local combos = { {"ENABLED", "EnabledKeyCombo"}, {"ENEMY", "EnemyKeyCombo"}, {"EMERG", "EmergKeyCombo"} }
local active, trainerOpen, pending, later
local ticket = 0

local function profile()
  if HEALBOT_FOREVER and type(HealBot_Globals) == "table" and not HealBot_Globals.NoRanks
    and type(HealBot_Config_Spells) == "table" and type(HealBot_Config) == "table"
    and type(HealBot_Spell_Names) == "table" and type(HEALBOT_RANK) == "table"
    and type(HealBot_Action_GetSpecProf) == "function" and type(HealBot_Action_SetSpell) == "function"
    and type(HealBot_Spells_KnownByName) == "function" and type(HealBot_Timers_Set) == "function"
    and type(HealBot_Options_SaveSpellsProfile) == "function" then
    local id = HealBot_Action_GetSpecProf()
    if id and id == HealBot_Config.SpecProfAtSave then return id, HealBot_Config_Spells end
  end
end

local function rank(label)
  local name, suffix = label:match("^(.-)%s*(%([^()]+%))$")
  local number = suffix and tonumber(suffix:match("%d+"))
  if number and HEALBOT_RANK[number] == suffix then return name, number end
end

local function bindingRank(value)
  if type(value) ~= "string" then return end
  local id, label = value:match("^S:(%d+)%^(.+)$")
  if id then
    local mapped = HealBot_Spell_Names[label]
    if mapped and mapped ~= tonumber(id) then return end
  elseif value:find(":", 1, true) then
    return
  end
  label = label or value
  local name, number = rank(label)
  if name and not id and GetMacroIndexByName(value) > 0 then return end
  return name, number, label
end

local function scan(id, config)
  local isKnown = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsSpellKnown
  if not isKnown then return end
  local best = {}
  for label, spellID in pairs(HealBot_Spell_Names) do
    local name, number = rank(label)
    if name and type(spellID) == "number" and (not best[name] or best[name].rank < number)
      and isKnown(spellID) and HealBot_Spells_KnownByName(label) == spellID then
      best[name] = {label = label, rank = number, spellID = spellID}
    end
  end
  local kept = charDB() and charDB().healBotKeptRanks
  kept = kept and kept[id] or {}
  local offers = {}
  for _, combo in ipairs(combos) do
    local bindings = config[combo[2]]
    for key, value in pairs(type(bindings) == "table" and bindings or {}) do
      local name, number, label = bindingRank(value)
      local upgrade = name and best[name]
      if upgrade and upgrade.rank > number then
        local rankKey = name .. "(" .. number .. ")"
        if not kept[rankKey] then
          local offer = offers[rankKey]
          if not offer then
            offer = {profile = id, config = config, key = rankKey, oldLabel = label, new = upgrade, bindings = {}}
            offers[rankKey] = offer
          end
          offer.bindings[#offer.bindings + 1] = {combo = combo, key = key, value = value}
        end
      end
    end
  end
  return offers
end

local function hide()
  if not active then return end
  active = nil
  StaticPopup_Hide(dialog)
end

local function check()
  if not Q.Get(setting) or later then return end
  if trainerOpen or InCombatLockdown() then pending = true; return end
  pending = false
  if active then return end
  local id, config = profile()
  if not id then return end
  local first
  for key, offer in pairs(scan(id, config) or {}) do
    if not first or key < first.key then first = offer end
  end
  if first then active = StaticPopup_Show(dialog, first.oldLabel, first.new.label, first) and first end
end

local function schedule(delay)
  ticket = ticket + 1
  local mine = ticket
  C_Timer.After(delay, function()
    if mine == ticket then FLT.SafeCall("HealBotRanks", check) end
  end)
end

local function confirm(offer, keep)
  if active ~= offer then return end
  active = nil
  if not Q.Get(setting) then return end
  if trainerOpen or InCombatLockdown() then pending = true; return end
  local id, config = profile()
  if id == offer.profile and config == offer.config then
    local offers = scan(id, config)
    local current = offers and offers[offer.key]
    if current and current.new.spellID == offer.new.spellID and current.new.label == offer.new.label then
      local changed = false
      for _, binding in ipairs(offer.bindings) do
        local bindings = config[binding.combo[2]]
        if type(bindings) == "table" and bindings[binding.key] == binding.value then
          if keep then
            local db = charDB()
            db.healBotKeptRanks = db.healBotKeptRanks or {}
            local kept = db.healBotKeptRanks
            kept[id] = kept[id] or {}
            kept[id][offer.key] = true
            break
          end
          HealBot_Action_SetSpell(binding.combo[1], binding.key, offer.new.label)
          changed = true
        end
      end
      if changed then
        HealBot_Options_SaveSpellsProfile("SPELLS")
        HealBot_Timers_Set("INIT", "PrepSetAllAttribs", true)
        HealBot_Timers_Set("INIT", "SpellsTabText", true)
        HealBot_Timers_Set("PLAYER", "SetRangeSpells", true)
      end
    end
  end
  schedule(0)
end

StaticPopupDialogs[dialog] = {
  text = L["Update HealBot bindings from %s to %s?"],
  button1 = L["Update rank"],
  button2 = L["Later"],
  button3 = L["Keep rank"],
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  OnAccept = function(_, offer) FLT.SafeCall("HealBotRanks", confirm, offer, false) end,
  OnAlt = function(_, offer) FLT.SafeCall("HealBotRanks", confirm, offer, true) end,
  OnCancel = function(_, offer, reason)
    if offer and offer == active then
      active = nil
      if reason == "clicked" then later = true end
    end
  end,
}

Q.On(setting, function(enabled)
  if enabled then schedule(0) else hide() end
end)

if FLT.LowRank and type(FLT.LowRank.Check) == "function" then
  hooksecurefunc(FLT.LowRank, "Check", function(reason)
    if reason ~= "button" or not Q.Get(setting) then return end
    later = nil
    FLT.SafeCall("HealBotRanks", check)
  end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "ADDON_LOADED", "TRAINER_SHOW", "TRAINER_CLOSED", "SPELLS_CHANGED",
  "LEARNED_SPELL_IN_SKILL_LINE", "LEARNED_SPELL_IN_TAB", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
  pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event, addon)
  if event == "TRAINER_SHOW" then
    trainerOpen = not (IsTradeskillTrainer and IsTradeskillTrainer())
    if trainerOpen and active then pending = true; hide() end
  elseif event == "TRAINER_CLOSED" then
    trainerOpen = false
    if pending and Q.Get(setting) then schedule(1) end
  elseif event == "PLAYER_REGEN_DISABLED" then
    if active then pending = true; hide() end
  elseif Q.Get(setting) and not later then
    if event == "PLAYER_REGEN_ENABLED" then
      if pending then schedule(1) end
    elseif event == "PLAYER_LOGIN" or (event == "ADDON_LOADED" and addon == "HealBot") then
      schedule(8)
    elseif event ~= "ADDON_LOADED" then
      if trainerOpen or InCombatLockdown() then pending = true else schedule(4) end
    end
  end
end)

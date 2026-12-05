local _, enhancer = ...
local FLT = enhancer.OneForAll
local book, spell = C_SpellBook, C_Spell
local types = Enum and Enum.SpellBookItemType
if not (FLT and FLT.QoL and FLT.L and types and book and book.GetNumSpellBookSkillLines
    and book.GetSpellBookSkillLineInfo and book.GetSpellBookItemInfo and book.IsSpellBookItemPassive
    and spell and spell.GetSpellName and spell.PickupSpell and C_Timer and C_Timer.After
    and StaticPopupDialogs and type(StaticPopup_Show) == "function" and type(StaticPopup_Hide) == "function"
    and type(GetActionInfo) == "function" and type(GetCursorInfo) == "function"
    and type(PlaceAction) == "function" and type(InCombatLockdown) == "function") then return end

local Q, L = FLT.QoL, FLT.L
local setting, dialog = "learnedSpellBar", "OFA_ENHANCER_LEARNED_SPELL_BAR"
local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
local pending = {}
local known, active, trainerOpen, scheduled, carrying

local function secret(...)
  return FLT.IsSecret and FLT.IsSecret(...)
end

local function scan()
  local current = {}
  for line = 1, book.GetNumSpellBookSkillLines() do
    local info = book.GetSpellBookSkillLineInfo(line)
    if info then
      local offset = info.itemIndexOffset or 0
      for i = offset + 1, offset + (info.numSpellBookItems or 0) do
        local item = book.GetSpellBookItemInfo(i, bank)
        if item and item.itemType == types.Spell and not item.isFutureSpell
            and not item.isOffSpec and not book.IsSpellBookItemPassive(i, bank) then
          local id, name, sub = item.spellID or item.actionID, item.name, item.subName
          if not secret(id, name, sub) and type(id) == "number" and id > 0 and type(name) == "string" then
            local rank = type(sub) == "string" and tonumber(sub:match("%d+")) or 1
            local earlier = current[name]
            if not earlier or rank > earlier.rank then
              current[name] = { id = id, name = name, rank = rank, index = earlier and earlier.index or i }
            end
          end
        end
      end
    end
  end
  return current
end

local function matches(id, offer)
  if secret(id) or type(id) ~= "number" then return false end
  local name = spell.GetSpellName(id)
  return id == offer.id or (not secret(name) and name == offer.name)
end

local function onBar(offer)
  local gamepad = type(GetCVar) == "function" and GetCVar("GamePadEnable") == "1"
  for slot = 1, gamepad and 240 or 180 do
    if gamepad or slot <= 120 or slot >= 145 then
      local ok, kind, id = pcall(GetActionInfo, slot)
      if ok and not secret(kind) and kind == "spell" then
        if matches(id, offer) then return true end
        if C_TooltipInfo and type(C_TooltipInfo.GetAction) == "function" then
          local read, tip = pcall(C_TooltipInfo.GetAction, slot)
          local spellType = Enum.TooltipDataType and Enum.TooltipDataType.Spell
          if read and type(tip) == "table" and not secret(tip.type)
              and (not spellType or tip.type == spellType) and matches(tip.id, offer) then return true end
        end
      end
    end
  end
  return false
end

local function freeMainSlot()
  if type(GetActionBarPage) ~= "function"
      or (HasVehicleActionBar and HasVehicleActionBar())
      or (HasOverrideActionBar and HasOverrideActionBar())
      or (HasTempShapeshiftActionBar and HasTempShapeshiftActionBar())
      or (HasBonusActionBar and HasBonusActionBar()) then return end
  local page = GetActionBarPage()
  if secret(page) or type(page) ~= "number" or page % 1 ~= 0 or page < 1 or page > 6 then return end
  for slot = (page - 1) * 12 + 1, page * 12 do
    local kind = GetActionInfo(slot)
    if not secret(kind) and kind == nil and (not HasAction or not HasAction(slot)) then return slot end
  end
end

local function showNext()
  if not pending[1] or not Q.Get(setting) or active or trainerOpen or InCombatLockdown() then return end
  if carrying and GetCursorInfo() then return end
  carrying = nil
  local current = scan()
  while pending[1] do
    local offer = current[pending[1].name]
    if offer and not onBar(offer) then
      pending[1] = offer
      active = offer
      if not StaticPopup_Show(dialog, offer.name, nil, offer) then active = nil end
      return
    end
    table.remove(pending, 1)
  end
end

local function schedule()
  if scheduled then return end
  scheduled = true
  C_Timer.After(0, function()
    scheduled = nil
    showNext()
  end)
end

local function hide()
  if not active then return end
  active = nil
  StaticPopup_Hide(dialog)
end

StaticPopupDialogs[dialog] = {
  text = L["Add %s to the action bar?"],
  button1 = L["Add to action bar"],
  button2 = L["Skip this spell"],
  timeout = 0,
  hideOnEscape = true,
  whileDead = true,
  OnAccept = function(_, offer)
    if not offer or offer ~= active or not Q.Get(setting) or trainerOpen or InCombatLockdown() then return end
    if GetCursorInfo() or (SpellIsTargeting and SpellIsTargeting()) then
      if FLT.Msg then FLT.Msg(L["Empty the cursor before adding this spell."]) end
      return true
    end
    local latest = scan()[offer.name]
    if not latest or onBar(latest) then table.remove(pending, 1); return end
    local slot = freeMainSlot()
    local ok = pcall(spell.PickupSpell, latest.id)
    if not ok or GetCursorInfo() ~= "spell" then
      if FLT.Msg then FLT.Msg(L["Could not pick up this spell."]) end
      return true
    end
    if slot then pcall(PlaceAction, slot) end
    carrying = GetCursorInfo() == "spell"
    if carrying and FLT.Msg then FLT.Msg(L["Choose a slot for the spell on your action bar."]) end
    table.remove(pending, 1)
  end,
  OnCancel = function(_, offer, reason)
    if offer and offer == active and (reason == "clicked" or reason == "escape") then table.remove(pending, 1) end
  end,
  OnHide = function()
    active = nil
    if pending[1] then schedule() end
  end,
}

Q.On(setting, function(enabled)
  pending = {}
  known = enabled and scan() or nil
  hide()
end)

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "SPELLS_CHANGED", "TRAINER_SHOW", "TRAINER_CLOSED",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
  events:RegisterEvent(event)
end
-- wakes the next offer once the cursor is empty; the event's name differs between clients (WoW Forever has
-- CURSOR_CHANGED, older clients CURSOR_UPDATE) and an unknown name raises an error
for _, event in ipairs({ "CURSOR_CHANGED", "CURSOR_UPDATE" }) do
  if pcall(events.RegisterEvent, events, event) then break end
end
events:SetScript("OnEvent", function(_, event)
  if event == "TRAINER_SHOW" then
    trainerOpen = not (IsTradeskillTrainer and IsTradeskillTrainer())
    if trainerOpen then hide() end
  elseif event == "TRAINER_CLOSED" then
    trainerOpen = nil
  elseif event == "PLAYER_REGEN_DISABLED" then
    hide()
  elseif event == "PLAYER_LOGIN" then
    if Q.Get(setting) then known = scan() end
  elseif event == "SPELLS_CHANGED" and Q.Get(setting) then
    local current = scan()
    if known then
      local learned = {}
      for name, offer in pairs(current) do
        if not known[name] then learned[#learned + 1] = offer end
      end
      table.sort(learned, function(a, b) return a.index < b.index end)
      for _, offer in ipairs(learned) do
        known[offer.name] = true
        pending[#pending + 1] = offer
      end
    else
      known = current
    end
  end
  if pending[1] then schedule() end
end)

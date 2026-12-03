local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local function N(s) return s end -- marks a text that is translated where it is shown

local Q = FLT.QoL
local api = C_Minimap or {}
local count = api.GetNumTrackingTypes or GetNumTrackingTypes
local info = api.GetTrackingInfo or GetTrackingInfo
local set = api.SetTracking or SetTracking
local getSpellName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
if not (count and info and set) then return end

local options = {
  {2383, N"Find Herbs"},
  {2580, N"Find Minerals"},
  {2481, N"Find Treasure"},
}

local function findSlot(spell)
  local spellName = getSpellName and getSpellName(spell)
  for index = 1, count() do
    local name, _, active, _, _, spellID = info(index)
    if type(name) == "table" then
      local slot = name
      name, active, spellID = slot.name, slot.active, slot.spellID or slot.spellId
    end
    if spellID == spell or (spellName and name == spellName) then
      return index, active
    end
  end
end

local isKnown = (C_SpellBook and C_SpellBook.IsSpellKnown) or IsSpellKnown or findSlot
function enhancer.GetTrackingOptions()
  local available, selected = {}, nil
  local saved = Q.Get("autoMinimapTrackingSpell")
  for _, entry in ipairs(options) do
    if isKnown(entry[1]) then
      available[#available + 1] = entry
      if entry[1] == saved then selected = entry end
    end
  end
  return available, selected or available[1]
end

local events = CreateFrame("Frame")
local queued
local function restore()
  queued = nil
  if not Q.Get("autoMinimapTracking") or UnitIsDeadOrGhost("player") then return end
  if InCombatLockdown() then
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    return
  end

  local _, selected = enhancer.GetTrackingOptions()
  if not selected then return end
  local index, active = findSlot(selected[1])
  if index and (not active or active == 0) then pcall(set, index, true) end
end

local function queueRestore()
  if queued or not Q.Get("autoMinimapTracking") then return end
  queued = true
  -- Let the client finish updating ghost state and tracking slots after resurrection.
  C_Timer.After(0.25, restore)
end

events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_ALIVE")
events:RegisterEvent("PLAYER_UNGHOST")
events:SetScript("OnEvent", function(self, event, initialLogin, reloadingUI)
  if event == "PLAYER_ENTERING_WORLD" and not (initialLogin or reloadingUI) then return end
  if event == "PLAYER_REGEN_ENABLED" then self:UnregisterEvent(event) end
  queueRestore()
end)
Q.On("autoMinimapTracking", queueRestore)
Q.On("autoMinimapTrackingSpell", queueRestore)

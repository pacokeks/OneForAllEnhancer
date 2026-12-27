local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.QoL and H and H.ApplyBinds and CreateFrame and RegisterAttributeDriver
  and UnregisterAttributeDriver) then return end
local Q = FLT.QoL

-- A plain left click on a dead player casts your resurrection out of combat. Blizzard's attribute driver swaps only the
-- type of that click while the unit is dead, so the binding itself and all other clicks stay as they are.

-- Every rank, as a character may know any of them; casting by name uses the highest. First spell known wins.
local SPELLS = {
  PRIEST = { 2006, 2010, 10880, 10881, 20770 },
  PALADIN = { 7328, 10322, 10324, 20772, 20773 },
  SHAMAN = { 2008, 20609, 20610, 20776, 20777 },
  DRUID = { 437138, 1237948, 1237949, 1237950, 1237951, 20484, 20739, 20742, 20747, 20748 }, -- Revive, then Rebirth
}

local function known(id)
  return IsPlayerSpell and IsPlayerSpell(id) or IsSpellKnown and IsSpellKnown(id)
end

local function find()
  local _, class = UnitClass("player")
  for _, id in ipairs(SPELLS[class] or {}) do
    if known(id) then return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id) end
  end
end

local spell
local function canRaise(unit)
  return spell and Q.Get("healerResurrect") and unit ~= "player" and not unit:find("pet")
end

-- Called by H.ApplyBinds after it set the bar's click attributes, so out of combat only.
function H.ApplyResurrect(button, unit, attributes)
  if not canRaise(unit) then
    if button.ofaeRaise then UnregisterAttributeDriver(button, "type1") end
    button.ofaeRaise = nil
    return
  end
  local living, dead = attributes.type1 or "nil", "spell"
  if living == "spell" then -- its attribute is taken: raise through a macro
    dead = "macro"
    button:SetAttribute("macrotext1", ("/cast [@%s] %s"):format(unit, spell))
  else
    button:SetAttribute("spell1", spell)
  end
  RegisterAttributeDriver(button, "type1", ("[@%s,help,dead,nocombat] %s; %s"):format(unit, dead, living))
  button.ofaeRaise = true
end

-- The spell a left click on the unit casts now instead of its binding, for the tooltip.
function H.ResurrectSpell(unit)
  if not canRaise(unit) or InCombatLockdown() then return nil end
  local dead = UnitIsDeadOrGhost(unit)
  if FLT.IsSecret and FLT.IsSecret(dead) then return nil end
  return dead and spell or nil
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("SPELLS_CHANGED")
events:SetScript("OnEvent", function()
  local now = find()
  if now == spell then return end
  spell = now
  if H.RefreshBinds then H.RefreshBinds() end
end)
Q.On("healerResurrect", function() if H.RefreshBinds then H.RefreshBinds() end end)

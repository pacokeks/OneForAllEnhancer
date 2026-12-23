local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.IsSecret and H and enhancer.SameName) then return end

-- A confirmed Power Word: Shield starts a 15-second lockout even if the absorb breaks immediately.
local active, pending, click = {}
local function guid(unit)
  local id = UnitGUID(unit)
  if not FLT.IsSecret(id) then return id end
end

-- The sent event can omit the name. Only use a fresh click bound to the shield itself.
function H.ShieldClick(button, mouse)
  click = nil
  if not button.unit or not SecureButton_GetModifiedAttribute then return end
  local spell = SecureButton_GetModifiedAttribute(button, "spell", mouse)
  if FLT.IsSecret(spell) or type(spell) ~= "string" then return end
  if spell:match("^[^(]+") == C_Spell.GetSpellName(17) then
    click = { id = guid(button.unit), at = GetTime() }
  end
end

local function recipient(name)
  if FLT.IsSecret(name) or not name or name == "" then return end
  local found
  for _, button in ipairs(H.buttons) do
    local unit = button.unit
    if unit and enhancer.SameName(name, unit) then
      local id = guid(unit)
      if not id or (found and found ~= id) then return end
      found = id
    end
  end
  return found
end

local function update(id)
  for _, button in ipairs(H.buttons) do
    if button.unit and guid(button.unit) == id then H.RefreshSoul(button) end
  end
end

function H.ShieldAura(unit)
  local aura = active[guid(unit)]
  if aura and aura.expirationTime > GetTime() then return aura end
end

function H.ShieldCast(event, first, second, third)
  if event == "UNIT_SPELLCAST_SENT" then
    local recent = click
    pending, click = nil, nil
    if FLT.IsSecret(second, third) or not second or not third then return end
    local name = C_Spell.GetSpellName(third)
    if FLT.IsSecret(name) or not name or name ~= C_Spell.GetSpellName(17) then return end
    local id = recipient(first)
    if not id and recent and GetTime() - recent.at < 0.4 and (FLT.IsSecret(first) or not first or first == "") then
      id = recent.id
    end
    if id then pending = { cast = second, spell = third, id = id } end
    return
  end
  if not pending or FLT.IsSecret(first) or first ~= pending.cast then return end
  local cast = pending
  pending = nil
  if event ~= "UNIT_SPELLCAST_SUCCEEDED" or FLT.IsSecret(second) or second ~= cast.spell then return end
  local aura = { icon = C_Spell.GetSpellTexture(6788), duration = 15, expirationTime = GetTime() + 15 }
  active[cast.id] = aura
  C_Timer.After(15, function()
    if active[cast.id] == aura then
      active[cast.id] = nil
      update(cast.id)
    end
  end)
  update(cast.id)
end

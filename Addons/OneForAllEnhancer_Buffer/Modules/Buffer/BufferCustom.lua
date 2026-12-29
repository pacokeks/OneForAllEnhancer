local _, enhancer = ...
local FLT, B = enhancer.OneForAll, enhancer.Buffer
if not (FLT and B) then return end

-- Missing is actionable only after a complete, readable scan.
local fields = { "spellId", "name", "icon", "duration", "expirationTime" }
function B.PlayerBuffs()
  local read = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  if not read or (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) then return end
  local buffs = {}
  for index = 1, 255 do
    local aura = read("player", index, "HELPFUL")
    if issecretvalue and issecretvalue(aura) then return end
    if not aura then return buffs end
    if issecrettable and issecrettable(aura) then return end
    for _, key in ipairs(fields) do
      if issecretvalue and issecretvalue(aura[key]) then return end
    end
    if type(aura.spellId) ~= "number" then return end
    buffs[aura.spellId] = aura
  end
end

function B.CustomSpells()
  local spells = {}
  local helpful = C_Spell and C_Spell.IsSpellHelpful or IsHelpfulSpell
  local harmful = C_Spell and C_Spell.IsSpellHarmful or IsHarmfulSpell
  local passive = C_Spell and C_Spell.IsSpellPassive or IsPassiveSpell
  for _, ranks in pairs(B.BookRanks()) do
    local id = ranks[#ranks].id
    if (not helpful or helpful(id)) and not (harmful and harmful(id)) and not (passive and passive(id)) then
      spells[id] = B.SpellName(id)
    end
  end
  return spells
end

function B.CustomItem(id)
  if type(id) ~= "number" or id < 1 or id > 2147483647 or id ~= math.floor(id) then return end
  local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id) or GetItemInfo and GetItemInfo(id)
  local use = C_Item and C_Item.GetItemSpell or GetItemSpell
  if not (name and use) then return end
  local spell, spellID = use(id)
  if spell or spellID then return name, spellID, spell end
end

local attempted = {}
function B.SaveCustom(old, aura, item, spell, template)
  if not (aura and aura.spellId and aura.name) or (old and old[1] ~= aura.spellId) then return end
  if item and (spell or not B.CustomItem(item)) then return end
  if spell and not B.CustomSpells()[spell] then return end
  local settings = B.Settings()
  settings.custom = settings.custom or {}
  local entry = old
  if not entry then
    for _, other in ipairs(settings.custom) do if other[1] == aura.spellId then return end end
    entry = { aura.spellId, "self", custom = true, name = aura.name, icon = aura.icon }
    table.insert(settings.custom, entry)
    B.Options(entry, template).on = true
  end
  if item and item ~= entry.item then B.SetRebuffTime(entry, 0) end
  entry.item, entry.spell = item, spell
  attempted[entry] = nil
  B.Invalidate()
  return entry
end

function B.RemoveCustom(entry)
  local settings, key = B.Settings(), B.Key(entry)
  for i, other in ipairs(settings.custom) do
    if other == entry then table.remove(settings.custom, i); break end
  end
  for _, options in pairs(settings.templates) do options[key] = nil end
  for i, value in ipairs(settings.order or {}) do
    if value == key then table.remove(settings.order, i); break end
  end
  attempted[entry] = nil
  B.SetRebuffTime(entry, nil)
  B.Invalidate()
end

-- Don't spend another charge until we see the expected aura applied or refreshed.
function B.ItemAttempt(cast)
  attempted[cast.custom] = cast.expires or 0
end

local function available(item)
  if B.ItemCount(item) < 1 then return false end
  local usable = C_Item and C_Item.IsUsableItem or IsUsableItem
  if usable and not usable(item) then return false end
  local cooldown = C_Item and C_Item.GetItemCooldown or C_Container and C_Container.GetItemCooldown or GetItemCooldown
  if not cooldown then return false end
  local start, duration, enabled = cooldown(item)
  return enabled ~= 0 and enabled ~= false and start and duration and start + duration <= GetTime()
end
B.ItemAvailable = available

function B.CustomNext(entry, scan, remaining, ready, includeMana)
  if scan.buffs == nil then scan.buffs = B.PlayerBuffs() or false end
  if not scan.buffs then return end
  local aura = scan.buffs[entry[1]]
  local expires = aura and aura.expirationTime
  if aura and attempted[entry] and (attempted[entry] == 0 or expires ~= attempted[entry]) then
    attempted[entry] = nil
  end
  local due, left = remaining(aura, entry)
  if not due then return end
  local cast = { unit = "player", kind = "self", custom = entry, key = B.Key(entry),
    name = B.Label(entry), spell = entry[1], left = left }
  if entry.item then
    if attempted[entry] or not available(entry.item) then return end
    cast.customItem, cast.item, cast.expires = true, entry.item, expires
    return cast
  elseif entry.spell then
    local id = B.Rank({ entry.spell }, "player")
    if not id then return end
    local usable, mana = ready(id, includeMana)
    if not usable then return end
    cast.spell, cast.name = id, B.SpellName(id)
    return cast, mana
  end
  return cast, true
end

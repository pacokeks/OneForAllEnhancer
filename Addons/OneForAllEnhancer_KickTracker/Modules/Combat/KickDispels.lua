local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL) then return end

-- Combat log evidence is independent of the meter. Never increment a meter count here.
local D = {}
enhancer.KickDispels = D
-- A meter may report the summon, passive aura or cleansing pulse. The summon
-- spell gives a localized totem name even when the combat log is unavailable.
D.totems = {
  [8166] = 8166, [8167] = 8166, [8168] = 8166, [8169] = 8166,
  [8170] = 8170, [8171] = 8170, [8172] = 8170, [8173] = 8170,
}
local summons = {}

local function readable(value)
  return not (issecretvalue and issecretvalue(value))
end

local function text(value)
  if readable(value) and type(value) == "string" and value ~= "" then return value end
end

function D.Clear()
  summons = {}
end

function D.Record(guids, members, data, _, event, _, source, sourceName, _, _, dest, target, _, _, id, spell, _, extraID, effect)
  if not readable(event) or not readable(source) then return end
  if event == "UNIT_DIED" or event == "UNIT_DESTROYED" then
    if text(dest) then summons[dest] = nil end
    return
  end
  if event ~= "SPELL_SUMMON" and event ~= "SPELL_DISPEL" and event ~= "SPELL_STOLEN" then return end
  local summon = summons[source]
  local owner = guids[source] or (summon and summon.owner)
  if not owner or not members[owner] or not readable(id) or type(id) ~= "number" then return end
  if event == "SPELL_SUMMON" then
    if text(dest) then summons[dest] = { owner = owner, name = text(target) or text(spell), id = id } end
    return
  end
  if not readable(effect) or not readable(extraID) then return end
  if not text(effect) and type(extraID) ~= "number" then return end

  local actor = source ~= owner and (text(sourceName) or (summon and summon.name)) or nil
  local saved = data()
  saved.removals = saved.removals or {}
  local events = saved.removals[owner] or {}
  saved.removals[owner] = events
  local key = table.concat({ id, actor or "", extraID or effect }, "\t")
  local entry = events[key] or { id = id, spell = text(spell), source = actor, summon = summon and summon.id,
    effect = text(effect), extraID = extraID, count = 0, targets = {} }
  events[key] = entry
  entry.count = entry.count + 1
  if text(target) then entry.targets[target] = (entry.targets[target] or 0) + 1 end
end

local function byCount(a, b)
  if a.count ~= b.count then return a.count > b.count end
  if a.name ~= b.name then return a.name < b.name end
  return (a.source or "") < (b.source or "")
end

-- Some clients attribute a pulse to the summoning spell. Prefer an exact spell match.
-- Keep unpaired observations separate, including stolen buffs absent from the meter.
function D.Attach(events, list, detailed, spellName)
  local spells, totems, unmatched = {}, {}, {}
  for _, row in ipairs(list) do
    if row.kind ~= "kick" then
      spells[row.id] = row
      local totem = D.totems[row.id]
      if totem then
        if totems[totem] == nil then totems[totem] = row else totems[totem] = false end
      end
    end
  end
  for _, entry in pairs(events or {}) do
    local row = spells[entry.id] or spells[entry.summon] or totems[D.totems[entry.id]]
    local effect = { name = entry.effect or spellName(entry.extraID), source = entry.source,
      count = entry.count, targets = {}, spell = entry.spell or spellName(entry.id) }
    if detailed then
      for name, count in pairs(entry.targets) do
        table.insert(effect.targets, { name = name, count = count })
      end
      table.sort(effect.targets, byCount)
    end
    table.insert(row and row.effects or unmatched, effect)
  end
  for _, row in ipairs(list) do
    table.sort(row.effects, byCount)
    -- Avoid repeating targets already shown under a specific effect.
    for _, effect in ipairs(row.effects) do
      for _, hit in ipairs(effect.targets) do
        for i, target in ipairs(row.targets) do
          if target.name == hit.name then
            target.count = target.count - hit.count
            if target.count <= 0 then table.remove(row.targets, i) end
            break
          end
        end
      end
    end
  end
  table.sort(unmatched, byCount)
  return unmatched
end

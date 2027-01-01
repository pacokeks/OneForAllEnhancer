local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL) then return end

-- Data side of the meter. On this client Details reads Blizzard's C_DamageMeter instead of the combat log, so the meter
-- does the same. Its values can be secret during combat: they may be shown (SetText, SetValue, AbbreviateNumbers) but
-- not used in arithmetic, so every calculation checks them first.
local Q = FLT.QoL
local DM = C_DamageMeter
local TYPE = Enum and Enum.DamageMeterType or {}
local SESSION = Enum and Enum.DamageMeterSessionType or {}
local function N(text) return text end

local Meter = {}
local core = { Meter = Meter }
enhancer.Meter, enhancer.MeterCore = Meter, core

local function secret(value) return issecretvalue and issecretvalue(value) or false end
core.secret = secret

-- kind: "rate" shows "total (per second)", "count" the total only, "death" the time of death.
-- units: the tooltip adds up the players or enemies on the other side, under this heading.
-- targets: with a key held, the tooltip lists the enemies hit (Meter.Targets).
-- received: put together from what every player did in that type, because C_DamageMeter has no such type.
-- damage: always the spell's total; other meters found the amount per unit unreliable there.
-- log: filled from the combat log by MeterLog.lua, because C_DamageMeter has no such type.
local MODES = {
  { key = "damage", label = N"Damage", type = TYPE.DamageDone, kind = "rate", targets = true },
  { key = "dps", label = N"DPS", type = TYPE.Dps, kind = "rate", perSecondFirst = true, targets = true },
  { key = "healing", label = N"Healing", type = TYPE.HealingDone, kind = "rate", units = N"Healed players" },
  { key = "hps", label = N"HPS", type = TYPE.Hps, kind = "rate", perSecondFirst = true, units = N"Healed players" },
  { key = "absorbs", label = N"Absorbs", type = TYPE.Absorbs, kind = "rate", units = N"Healed players" },
  { key = "overheal", label = N"Overheal", log = "overheal", kind = "rate" },
  { key = "interrupts", label = N"Interrupts", type = TYPE.Interrupts, kind = "count" },
  { key = "dispels", label = N"Dispels", type = TYPE.Dispels, kind = "count" },
  { key = "cc", label = N"Banishes and crowd control", log = "cc", kind = "count" },
  { key = "taken", label = N"Damage Taken", type = TYPE.DamageTaken, kind = "rate", units = N"Damage from", damage = true },
  { key = "healed", label = N"Healing Taken", received = TYPE.HealingDone, kind = "rate", spells = true, units = N"Healed by" },
  { key = "enemy", label = N"Enemy Damage Taken", type = TYPE.EnemyDamageTaken, kind = "rate", units = N"Damage from", damage = true },
  { key = "deaths", label = N"Deaths", type = TYPE.Deaths, kind = "death" },
  { key = "kills", label = N"Kills", log = "kills", kind = "count", spells = true },
}
MODES[#MODES + 1] = { key = "threat", label = N"Threat", kind = "threat" }
Meter.MODES = {}
Meter.MODE = {}
local tracker = { key = "kicktracker", label = N"KickTracker" }
function Meter.CanTrack()
  local kt = enhancer.KickTracker
  return Q.Get("meterEnabled") and kt and kt.Columns and kt.Enabled() or false
end

function core.TrackerActive()
  return Q.Get("meterKickTracker") and Meter.CanTrack()
end

-- A display switched off in the settings leaves the display menu; windows showing it move to the first one left.
function Meter.Shown(key)
  local hidden = Q.Get("meterHiddenModes")
  return not (type(hidden) == "table" and hidden[key])
end

function Meter.SetShown(key, shown)
  local hidden = {}
  for k, v in pairs(Q.Get("meterHiddenModes") or {}) do hidden[k] = v end
  hidden[key] = not shown or nil
  Q.Set("meterHiddenModes", hidden)
  if core.Refresh then core.Refresh() end
end

function core.Mode(cfg)
  if cfg.mode == tracker.key and core.TrackerActive() then return tracker end
  local mode = Meter.MODE[cfg.mode]
  if mode and Meter.Shown(mode.key) then return mode end
  for _, other in ipairs(Meter.MODES) do
    if Meter.Shown(other.key) then return other end
  end
  return Meter.MODES[1]
end
for _, mode in ipairs(MODES) do
  if mode.type or mode.log or mode.received or (mode.kind == "threat" and UnitDetailedThreatSituation) then
    Meter.MODES[#Meter.MODES + 1] = mode
    Meter.MODE[mode.key] = mode
  end
end
Meter.SEGMENTS = { { key = "current", label = N"Current fight" }, { key = "overall", label = N"Overall" } }

local function session(segment)
  if segment == "overall" then return SESSION.Overall end
  return SESSION.Current
end

-- Number format of the user's Details (Western system on this client): 1.23B, 1.23M, 12K, 1.2K, 999.
local BREAKS = { { 1e9, "B", 1e7, 100 }, { 1e6, "M", 1e4, 100 }, { 1e4, "K", 1e3, 1 }, { 1e3, "K", 100, 10 }, { 0, "", 1, 1 } }
local DECIMALS = { [1] = "%d", [10] = "%.1f", [100] = "%.2f" }
local abbreviateConfig
if AbbreviateNumbers and CreateAbbreviateConfig then
  local list = {}
  for _, b in ipairs(BREAKS) do
    list[#list + 1] = { breakpoint = math.max(b[1], 0.000001), abbreviation = b[2], significandDivisor = b[3],
      fractionDivisor = b[4], abbreviationIsGlobal = false }
  end
  abbreviateConfig = { config = CreateAbbreviateConfig(list) }
end
function Meter.Short(value)
  if secret(value) then
    if abbreviateConfig then return AbbreviateNumbers(value, abbreviateConfig) end
    return value
  end
  if type(value) ~= "number" then return "" end
  if abbreviateConfig then return AbbreviateNumbers(value, abbreviateConfig) end
  for _, b in ipairs(BREAKS) do
    if value >= b[1] then
      return DECIMALS[b[4]]:format(math.floor(value / b[3]) / b[4]) .. b[2]
    end
  end
  return DECIMALS[1]:format(math.floor(value))
end

-- Seconds of the segment, or nil while the server keeps it secret.
function Meter.Duration(segment)
  local seconds = DM and DM.GetSessionDurationSeconds and DM.GetSessionDurationSeconds(session(segment))
  if secret(seconds) or type(seconds) ~= "number" then return nil end
  return seconds
end

-- Details' "effective time": the total over the length of the whole fight, the same divisor for everyone.
-- While a value is secret, Blizzard's own per-second number is shown instead.
function Meter.PerSecond(total, apiPerSecond, duration)
  if secret(total) or type(total) ~= "number" or not duration or duration <= 0 then return apiPerSecond end
  return total / duration
end

-- "Firstname Lastname" becomes "Firstname" while the option is on. A secret name can't be cut in Lua; it stays
-- whole until the fight is over.
function Meter.DisplayName(name)
  if not Q.Get("meterFirstName") or secret(name) or type(name) ~= "string" then return name end
  return name:match("^%S+") or name
end

function Meter.Clock(seconds)
  if type(seconds) ~= "number" or secret(seconds) then return "" end
  seconds = math.floor(seconds)
  return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

-- Healing by the player who got it: rows with their `spells`, whose unit is the healer. In combat the healers' GUIDs are
-- secret, so nothing can be asked for and the list stays empty.
local function received(segment, duration)
  local rows, byName = {}, {}
  for _, healer in ipairs((Meter.Rows("healing", segment))) do
    if secret(healer.guid) or secret(healer.name) then return {}, 0, duration end
    for _, spell in ipairs((Meter.Spells("healing", segment, healer.guid))) do
      local amount = spell.share or spell.total
      if spell.unit and not secret(amount) and amount then
        local row = byName[spell.unit]
        if not row then
          -- the client gives no GUID here; the name stands in for it
          row = { name = spell.unit, guid = spell.unit, class = spell.class, total = 0, spells = {} }
          byName[spell.unit], rows[#rows + 1] = row, row
        end
        row.total = row.total + amount
        row.spells[#row.spells + 1] = { id = spell.id, name = spell.name, icon = spell.icon, total = amount, unit = healer.name }
      end
    end
  end
  local function biggest(a, b)
    if a.total ~= b.total then return a.total > b.total end
    return tostring(a.name) < tostring(b.name)
  end
  for _, row in ipairs(rows) do
    row.perSecond = Meter.PerSecond(row.total, nil, duration) or 0
    table.sort(row.spells, biggest)
  end
  table.sort(rows, biggest)
  return rows, rows[1] and rows[1].total or 0, duration
end

-- Rows of a mode and segment: list of { name, class, icon, guid, total, perSecond, deathRecapID, deathTime },
-- the largest total (for the bar length) and the segment's seconds.
function Meter.Rows(modeKey, segment, fit)
  if modeKey == "threat" then return core.ThreatRows(fit) end
  if modeKey == tracker.key and core.TrackerActive() then
    local rows = enhancer.KickTracker.Rows()
    return rows, rows[1] and rows[1].total or 0
  end
  local mode = Meter.MODE[modeKey] or Meter.MODES[1]
  local duration = Meter.Duration(segment)
  if mode.log then return core.LogRows(mode.log, segment) end
  if mode.received then return received(segment, duration) end
  local rows, top = {}, 0
  local data = DM and DM.GetCombatSessionFromType and DM.GetCombatSessionFromType(session(segment), mode.type)
  local sources = data and data.combatSources
  if type(sources) ~= "table" then sources = {} end
  for i = 1, #sources do
    local s = sources[i]
    rows[#rows + 1] = { name = s.name, class = s.classFilename, icon = s.specIconID, guid = s.sourceGUID,
      total = s.totalAmount, perSecond = Meter.PerSecond(s.totalAmount, s.amountPerSecond, duration),
      deathRecapID = s.deathRecapID, deathTime = s.deathTimeSeconds, creatureID = s.sourceCreatureID }
  end
  if modeKey == "interrupts" and core.InterruptGaps then
    local gaps = core.InterruptGaps(segment)
    if next(gaps) then
      for _, row in ipairs(rows) do
        if secret(row.guid) or secret(row.total) then return rows, data.maxAmount, duration end
      end
      for _, row in ipairs(rows) do
        local gap = gaps[row.guid]
        if gap then row.total = row.total + gap.total; gaps[row.guid] = nil end
      end
      for guid, gap in pairs(gaps) do
        if gap.total > 0 then rows[#rows + 1] = { guid = guid, name = gap.name, class = gap.class, total = gap.total } end
      end
      table.sort(rows, function(a, b) return a.total > b.total end)
      return rows, rows[1].total, duration
    end
  end
  top = data and data.maxAmount
  if not secret(top) and top == nil then top = rows[1] and rows[1].total or 0 end
  return rows, top, duration
end

-- Right-hand text of a row: "total (per second)".
function Meter.RightText(mode, row)
  if mode.kind == "threat" then
    return ("%s%s (%.1f%%)"):format(row.plus and "+" or "", Meter.Short(row.amount), row.percent or row.total)
  end
  if mode.kind == "death" then return Meter.Clock(row.deathTime) end
  if mode.kind == "count" then return Meter.Short(row.total) end
  if mode.perSecondFirst then return ("%s (%s)"):format(Meter.Short(row.perSecond), Meter.Short(row.total)) end
  return ("%s (%s)"):format(Meter.Short(row.total), Meter.Short(row.perSecond))
end

function core.SpellInfo(id)
  if C_Spell and C_Spell.GetSpellInfo then
    local info = C_Spell.GetSpellInfo(id)
    if type(info) == "table" then return info.name, info.iconID end
  end
  if GetSpellInfo then
    local name, _, icon = GetSpellInfo(id)
    return name, icon
  end
end

-- The spells one player used in this mode, biggest first: list of { id, name, icon, total }, and the player's total.
function Meter.Spells(modeKey, segment, guid, creatureID, attacker)
  local mode = Meter.MODE[modeKey]
  if mode and mode.log == "kills" then
    if secret(guid) then return {}, nil, {} end
    return core.KillSpells(segment, guid)
  end
  if mode and mode.received then
    for _, row in ipairs((received(segment))) do
      if row.name == guid then return row.spells, row.total end
    end
    return {}, nil
  end
  if not (mode and mode.type and DM and DM.GetCombatSessionSourceFromType) then return {}, nil end
  if secret(guid) then return {}, nil end -- in combat; the API rejects a secret GUID from addon code
  local data = DM.GetCombatSessionSourceFromType(session(segment), mode.type, guid, creatureID)
  local spells, list = data and data.combatSpells, {}
  if type(spells) ~= "table" then spells = {} end
  for i = 1, #spells do
    local s = spells[i]
    local name, icon = core.SpellInfo(s.spellID)
    -- damage taken: the enemy that used the spell (for an enemy: the player who hit it). Healing: the player healed;
    -- unconfirmed whether the client fills it there. Empty in the other displays.
    local details = type(s.combatSpellDetails) == "table" and s.combatSpellDetails or {}
    local unit, share = details.unitName, details.amount
    local total = s.totalAmount
    if attacker and not secret(unit) and not unit and #details > 0 then
      total = 0
      for _, hit in ipairs(details) do
        if not secret(hit.unitName) and hit.unitName == attacker and not secret(hit.amount) and type(hit.amount) == "number" then
          unit, total = attacker, total + hit.amount
        end
      end
    end
    if secret(unit) or unit == "" then unit = nil end
    if mode.damage or secret(share) or secret(s.totalAmount) or not (share and share > 0 and share < s.totalAmount) then share = nil end
    list[#list + 1] = { id = s.spellID, name = name, icon = icon, total = total, unit = unit or nil,
      hits = not secret(s.hitCount) and s.hitCount or details.hitCount, share = share, class = details.unitClassFilename }
  end
  local total = data and data.totalAmount
  if modeKey == "interrupts" and core.InterruptGaps and not secret(total) then
    local gap = core.InterruptGaps(segment)[guid]
    if gap then
      local extra = core.Copy(gap.amounts)
      for _, spell in ipairs(list) do
        if not secret(spell.id) and spell.id and not secret(spell.total) and spell.total then
          spell.casts = gap.casts[spell.id]
          spell.total = spell.total + (extra[spell.id] or 0)
          extra[spell.id] = nil
        end
      end
      for id, amount in pairs(extra) do
        local name, icon
        if id == 0 then name = FLT.L["Interrupts"] else name, icon = core.SpellInfo(id) end
        list[#list + 1] = { id = id, name = name, icon = icon, total = amount, casts = gap.casts[id] }
      end
      total = (total or 0) + gap.total
    end
  end
  return list, total
end

-- The units behind a list of spells, biggest first: list of { name, total }. A spell's share is the part of its total
-- that belongs to its unit, when that is not all of it.
function Meter.Units(spells)
  local list, byName = {}, {}
  for _, spell in ipairs(spells) do
    if spell.unit and not secret(spell.total) and spell.total then
      local entry = byName[spell.unit]
      if not entry then
        entry = { name = spell.unit, total = 0 }
        byName[spell.unit], list[#list + 1] = entry, entry
      end
      entry.total = entry.total + (spell.share or spell.total)
    end
  end
  table.sort(list, function(a, b)
    if a.total ~= b.total then return a.total > b.total end
    return a.name < b.name
  end)
  return list
end

-- The enemies one player damaged, biggest first: list of { name, total, spells }. Damage done names no targets, but
-- every enemy names its attackers. The client may give one entry per attacker without a spell; `spells` is empty then.
function Meter.Targets(segment, player)
  local list, byName = {}, {}
  if secret(player) or not Meter.MODE.enemy then return list end
  for _, enemy in ipairs((Meter.Rows("enemy", segment))) do
    if secret(enemy.name) or secret(enemy.guid) or secret(enemy.creatureID) then return {} end
    if enemy.guid or enemy.creatureID then
      for _, spell in ipairs((Meter.Spells("enemy", segment, enemy.guid, enemy.creatureID, player))) do
        if spell.unit == player and not secret(spell.total) and spell.total then
          local entry = byName[enemy.name]
          if not entry then
            entry = { name = enemy.name, total = 0, spells = {} }
            byName[enemy.name], list[#list + 1] = entry, entry
          end
          entry.total = entry.total + spell.total
          if spell.name then entry.spells[#entry.spells + 1] = spell end
        end
      end
    end
  end
  table.sort(list, function(a, b)
    if a.total ~= b.total then return a.total > b.total end
    return a.name < b.name
  end)
  return list
end

-- Clears every segment. The data is the server's, so this also clears Details, which reads the same data.
function Meter.Reset()
  if DM and DM.ResetAllCombatSessions then DM.ResetAllCombatSessions() end
  if core.ResetLog then core.ResetLog() end
  if core.Refresh then core.Refresh() end
end

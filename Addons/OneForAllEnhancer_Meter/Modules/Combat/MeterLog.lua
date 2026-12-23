local _, enhancer = ...
local FLT = enhancer.OneForAll
local core = enhancer.MeterCore
if not (FLT and core) then return end

-- Overheal and banishes / crowd control: C_DamageMeter has neither, so they are counted from the combat log.
-- On a client that gives addons no combat log (or only secret values) both modes stay empty.
local GROUP = 0x00000007 -- COMBATLOG_OBJECT_AFFILIATION_MINE | _PARTY | _RAID
local PLAYER = 0x00000400 -- COMBATLOG_OBJECT_TYPE_PLAYER
local band = bit and bit.band

local stops = enhancer.ControlStops

local data
local function fresh() return { interrupts = {}, casts = {}, overheal = {}, cc = {}, kills = {}, start = nil, stop = nil } end
-- The spell and player of the last group hit on each enemy, so a kill can name its killing blow.
local lastSpell, lastSource = {}, {}
function core.ResetLog()
  stops.CancelPending("meter")
  data = { current = fresh(), overall = fresh(), overallSeconds = 0 }
  lastSpell, lastSource = {}, {}
end
core.ResetLog()

-- Keyed by the player's GUID, so two players with the same name (from different realms) stay apart.
local function addTo(segment, kind, guid, name, amount)
  local entry = segment[kind][guid]
  if not entry then
    entry = { name = name, total = 0 }
    segment[kind][guid] = entry
  end
  entry.total = entry.total + amount
end
-- Runs per combat log heal: no temporary table.
local function add(kind, guid, name, amount)
  addTo(data.current, kind, guid, name, amount)
  addTo(data.overall, kind, guid, name, amount)
end

local MELEE = 6603 -- Auto Attack: swings carry no spell
local function countKill(segment, guid, name, spell, mob)
  local entry = segment.kills[guid]
  if not entry then
    entry = { name = name, total = 0, spells = {}, mobs = {} }
    segment.kills[guid] = entry
  end
  entry.total = entry.total + 1
  entry.spells[spell] = (entry.spells[spell] or 0) + 1
  if mob then entry.mobs[mob] = (entry.mobs[mob] or 0) + 1 end
end
local DAMAGE = { SWING_DAMAGE = true, RANGE_DAMAGE = true, SPELL_DAMAGE = true, SPELL_PERIODIC_DAMAGE = true }

-- One combat log event, unpacked: the source must be a player of the own group.
function core.LogEvent(subevent, sourceGUID, sourceName, sourceFlags, spellID, spellName, amount, overhealing,
    destGUID, destName)
  if subevent == "UNIT_DIED" and not core.secret(destGUID) and destGUID then
    lastSpell[destGUID], lastSource[destGUID] = nil, nil
    return
  end
  if core.secret(subevent) or core.secret(sourceGUID) or core.secret(sourceName) or core.secret(sourceFlags) then return end
  if not (sourceGUID and sourceName and type(sourceFlags) == "number" and band) then return end
  if band(sourceFlags, GROUP) == 0 or band(sourceFlags, PLAYER) == 0 then return end
  if subevent == "SPELL_HEAL" or subevent == "SPELL_PERIODIC_HEAL" then
    if type(overhealing) == "number" and not core.secret(overhealing) and overhealing > 0 then
      add("overheal", sourceGUID, sourceName, overhealing)
    end
  elseif subevent == "SPELL_AURA_APPLIED" then
    if core.secret(spellID) or core.secret(spellName) then return end
    if stops.IsControl(spellID, spellName) then add("cc", sourceGUID, sourceName, 1) end
  elseif DAMAGE[subevent] then
    if core.secret(destGUID) or not destGUID then return end
    local spell = subevent ~= "SWING_DAMAGE" and not core.secret(spellID) and spellID or MELEE
    lastSpell[destGUID], lastSource[destGUID] = spell, sourceGUID
  elseif subevent == "PARTY_KILL" then
    if core.secret(destGUID) or not destGUID then return end
    local spell = lastSource[destGUID] == sourceGUID and lastSpell[destGUID] or MELEE
    local mob = not core.secret(destName) and destName or nil
    countKill(data.current, sourceGUID, sourceName, spell, mob)
    countKill(data.overall, sourceGUID, sourceName, spell, mob)
    lastSpell[destGUID], lastSource[destGUID] = nil, nil
  end
end

-- The killing blows of one player: list of { id, name, icon, total } biggest first, the player's kills, and the
-- enemies killed as list of { name, total }.
function core.KillSpells(segment, guid)
  local entry = (segment == "overall" and data.overall or data.current).kills[guid]
  if not entry then return {}, nil, {} end
  local spells, mobs = {}, {}
  for id, count in pairs(entry.spells) do
    local name, icon = core.SpellInfo(id)
    spells[#spells + 1] = { id = id, name = name, icon = icon, total = count }
  end
  for name, count in pairs(entry.mobs) do mobs[#mobs + 1] = { name = name, total = count } end
  local function biggest(a, b)
    if a.total ~= b.total then return a.total > b.total end
    return tostring(a.name) < tostring(b.name)
  end
  table.sort(spells, biggest)
  table.sort(mobs, biggest)
  return spells, entry.total, mobs
end

-- Only attribute a stop when the event supplies a group member and a unique cast.
local function interrupted(cast, guid, stop)
  if core.secret(cast) or core.secret(guid) or not cast or not guid then return end
  local previous = data.current.casts[cast]
  if previous and (not stop or previous ~= guid) then return end
  if not (UnitGUID and UnitName and UnitClass and C_DamageMeter and C_DamageMeter.GetCombatSessionFromType
    and Enum and Enum.DamageMeterSessionType and Enum.DamageMeterType and Enum.DamageMeterType.Interrupts) then return end
  local raid = IsInRaid and IsInRaid()
  for i = 0, raid and 40 or 4 do
    local unit = i == 0 and "player" or (raid and "raid" or "party") .. i
    local id = UnitGUID(unit)
    if not core.secret(id) and id == guid then
      local name, class = UnitName(unit), select(2, UnitClass(unit))
      if core.secret(name) or core.secret(class) or not name then return end
      data.current.casts[cast] = stop and true or guid
      local entry = data.current.interrupts[id] or { name = name, class = class, total = 0 }
      if not previous then entry.total = entry.total + 1 end
      if stop then stops.Record(entry, stop) end
      data.current.interrupts[id] = entry
      if data.current.stop then data.current.finalGaps = nil end
      return
    end
  end
end

local function controlStop(stop) interrupted(stop.id, stop.source, stop) end
stops.meter = controlStop

-- Overall already includes Blizzard's current fight. Add only the missing part.
local function missing()
  local seen = data.current.interrupts
  if not next(seen) then return {} end
  local session = C_DamageMeter.GetCombatSessionFromType(Enum.DamageMeterSessionType.Current, Enum.DamageMeterType.Interrupts)
  local native, gaps = {}, {}
  for _, row in ipairs(session and session.combatSources or {}) do
    if core.secret(row.sourceGUID) or core.secret(row.totalAmount) then return {} end
    if row.sourceGUID then native[row.sourceGUID] = row.totalAmount end
  end
  for guid, entry in pairs(seen) do
    local spells = {}
    if entry.controls and native[guid] and native[guid] > 0 then
      if not C_DamageMeter.GetCombatSessionSourceFromType then return {} end
      local source = C_DamageMeter.GetCombatSessionSourceFromType(Enum.DamageMeterSessionType.Current,
        Enum.DamageMeterType.Interrupts, guid)
      if not source or type(source.combatSpells) ~= "table" then return {} end
      for _, spell in ipairs(source.combatSpells) do
        if core.secret(spell.spellID) or core.secret(spell.totalAmount) then return {} end
        if spell.spellID then spells[spell.spellID] = spell.totalAmount end
      end
    end
    local amounts = stops.Gaps(entry, native[guid] or 0, spells)
    local gap = { name = entry.name, class = entry.class, total = 0, amounts = amounts, casts = {} }
    for id, amount in pairs(amounts) do
      gap.total = gap.total + amount
    end
    for id, control in pairs(entry.controls or {}) do gap.casts[id] = core.Copy(control.casts) end
    if gap.total > 0 or entry.controls then gaps[guid] = gap end
  end
  return gaps
end
local function accumulate(dest, gaps)
  for guid, entry in pairs(gaps) do
    local prior = dest[guid] or { name = entry.name, class = entry.class, total = 0, amounts = {}, casts = {} }
    prior.total = prior.total + entry.total
    for id, amount in pairs(entry.amounts) do
      prior.amounts[id] = (prior.amounts[id] or 0) + amount
    end
    for id, spells in pairs(entry.casts) do
      local casts = prior.casts[id] or {}
      for spell, count in pairs(spells) do casts[spell] = (casts[spell] or 0) + count end
      prior.casts[id] = casts
    end
    dest[guid] = prior
  end
  return dest
end
function core.InterruptGaps(segment)
  local gaps = missing()
  if data.current.stop then data.current.finalGaps = accumulate({}, gaps) end
  if segment == "overall" then accumulate(gaps, data.overall.interrupts) end
  return gaps
end

function core.FightStart(now)
  -- The server may already have switched Current to the new fight.
  accumulate(data.overall.interrupts, data.current.finalGaps or missing())
  data.current = fresh()
  data.current.start = now
end

function core.FightEnd(now)
  local current = data.current
  lastSpell, lastSource = {}, {} -- out of combat the enemies are dead or gone; keeps the lists small
  if current.start and not current.stop then
    current.stop = now
    current.finalGaps = missing()
    data.overallSeconds = data.overallSeconds + (now - current.start)
  end
end

local function seconds(segment, now)
  local current = data.current
  local running = current.start and not current.stop and (now - current.start) or 0
  if segment == "overall" then return data.overallSeconds + running end
  if not current.start then return 0 end
  return (current.stop or now) - current.start
end

-- Rows of a log mode, biggest first: same shape as Meter.Rows.
function core.LogRows(kind, segment, now)
  now = now or (GetTime and GetTime()) or 0
  local source = (segment == "overall" and data.overall or data.current)[kind]
  local duration = seconds(segment, now)
  local rows, top = {}, 0
  for guid, entry in pairs(source) do
    local class
    if GetPlayerInfoByGUID then class = select(2, GetPlayerInfoByGUID(guid)) end
    rows[#rows + 1] = { guid = guid, name = entry.name, class = class, total = entry.total,
      perSecond = core.Meter.PerSecond(entry.total, nil, duration) or 0 }
    if entry.total > top then top = entry.total end
  end
  table.sort(rows, function(a, b)
    if a.total ~= b.total then return a.total > b.total end
    if a.name ~= b.name then return a.name < b.name end
    return a.guid < b.guid
  end)
  return rows, top, duration
end

local events = CreateFrame("Frame")
local EVENTS = { "UNIT_SPELLCAST_INTERRUPTED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }
if CombatLogGetCurrentEventInfo then table.insert(EVENTS, 1, "COMBAT_LOG_EVENT_UNFILTERED") end
for _, event in ipairs(EVENTS) do events:RegisterEvent(event) end

-- A meter that is switched off counts nothing. Switched on during a fight, it counts from that moment.
local logging = true
function core.SetLogging(on)
  if on == logging then return end
  logging = on
  for _, event in ipairs(EVENTS) do
    if on then events:RegisterEvent(event) else events:UnregisterEvent(event) end
  end
  stops.meter = on and controlStop or nil
  if not on then
    stops.CancelPending("meter")
    core.FightEnd(GetTime())
  elseif InCombatLockdown and InCombatLockdown() then
    core.FightStart(GetTime())
  end
end

events:SetScript("OnEvent", function(_, event, unit, cast, spellID, guid)
  if event == "UNIT_SPELLCAST_INTERRUPTED" then interrupted(cast, guid)
  elseif event == "PLAYER_REGEN_DISABLED" then core.FightStart(GetTime())
  elseif event == "PLAYER_REGEN_ENABLED" then core.FightEnd(GetTime())
  else
    local _, subevent, _, sourceGUID, sourceName, sourceFlags, _, destGUID, destName, _, _, spellID, spellName, _, amount,
      overhealing = CombatLogGetCurrentEventInfo()
    core.LogEvent(subevent, sourceGUID, sourceName, sourceFlags, spellID, spellName, amount, overhealing, destGUID, destName)
  end
end)

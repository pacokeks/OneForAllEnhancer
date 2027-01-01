local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and CreateFrame) then return end

-- Shared by two optional sub-addons. Localized names cover other ranks.
local stops = {}
enhancer.ControlStops = stops
local CC_SPELLS = { 710, 118, 5782, 6770, 9484, 2637, 3355, 6358, 1776, 2094, 1513, 339, 20066, 853, 8122, 5484,
  5588, 5589, 10308, 5246, 2878, 605, 19386, 1090, 5211, 408 }
local ids, names = {}, {}
local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  if C_Spell and C_Spell.GetSpellInfo then
    local info = C_Spell.GetSpellInfo(id)
    return info and info.name
  end
  return GetSpellInfo and GetSpellInfo(id)
end
for _, id in ipairs(CC_SPELLS) do
  ids[id] = true
  local name = spellName(id)
  if name then names[name] = true end
end
function stops.IsControl(id, name)
  return ids[id] or names[name or (id and spellName(id))]
end

-- Match known control spells first. An unrelated native kick cannot cover a stun.
function stops.Gaps(entry, native, spells)
  local left, extra = entry.total, {}
  for id, control in pairs(entry.controls or {}) do
    local matched = math.min(control.total, spells[id] or 0)
    left, native = left - control.total, native - matched
    if control.total > matched then extra[id] = control.total - matched end
  end
  if left > native then extra[0] = left - native end
  return extra
end

function stops.Record(entry, stop)
  entry.controls = entry.controls or {}
  local control = entry.controls[stop.ability] or { total = 0, casts = {} }
  entry.controls[stop.ability] = control
  control.total = control.total + 1
  if stop.spell then control.casts[stop.spell] = (control.casts[stop.spell] or 0) + 1 end
end

local function secret(v) return issecretvalue and issecretvalue(v) end
local function protected(t) return secret(t) or (issecrettable and type(t) == "table" and issecrettable(t)) end
local casts, used = {}, {}
function stops.CancelPending(consumer)
  for _, cast in pairs(casts) do
    if cast.ended then cast[consumer] = nil end
  end
end
local WINDOW = 0.15

local function applied(cast, source, ability, name, at)
  if not cast or secret(source) or not source or secret(ability) or not ability or secret(name) then return end
  if not stops.IsControl(ability, name) then return end
  if cast.at and math.abs(at - cast.at) <= WINDOW and
      (cast.source ~= source or cast.ability ~= ability) then cast.ambiguous = true end
  cast.at, cast.source, cast.ability = at, source, ability
end

local function aura(cast, info, added)
  if protected(info) or not info or secret(info.sourceUnit) or not info.sourceUnit then return end
  local at = GetTime()
  if not added then
    if secret(info.expirationTime) or secret(info.duration) or not info.expirationTime or not info.duration then return end
    at = info.expirationTime - info.duration
    if math.abs(at - cast.ended) > WINDOW then return end
  end
  applied(cast, UnitGUID(info.sourceUnit), info.spellId, info.name, at)
end

local function resolve(cast)
  if casts[cast.key] ~= cast then return end
  casts[cast.key] = nil
  if cast.ambiguous or cast.success or (not cast.finish and not cast.failed) then return end
  if cast.finish and cast.finish - cast.ended < 0.05 and not cast.interrupted then return end
  -- Full aura updates have no addedAuras. Only accept freshly applied debuffs.
  local scan = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  local guid = UnitGUID(cast.unit)
  if (not cast.at or math.abs(cast.ended - cast.at) > WINDOW) and scan and not secret(guid) and guid == cast.guid then
    for i = 1, 40 do
      local ok, info = pcall(scan, cast.unit, i, "HARMFUL")
      if not ok or protected(info) or not info then break end
      aura(cast, info, false)
    end
  end
  if not cast.at or math.abs(cast.ended - cast.at) > WINDOW then
    for _, use in ipairs(used) do
      if (use.target == cast.guid or cast.endedOn[use.target]) and math.abs(use.at - cast.ended) <= WINDOW then
        applied(cast, use.source, use.ability, nil, use.at)
      end
    end
  end
  if cast.ambiguous or not cast.at or math.abs(cast.ended - cast.at) > WINDOW then return end
  if cast.by and cast.by ~= cast.source then return end
  if cast.tracker then cast.tracker(cast) end
  if cast.meter then cast.meter(cast) end
end

local function combatLog()
  if not next(casts) then return end -- nothing to match or clear; skips unpacking most combat log events
  local _, event, _, source, _, _, _, dest, _, _, _, id, name = CombatLogGetCurrentEventInfo()
  if secret(event) or secret(dest) or not dest then return end
  if event == "SPELL_AURA_APPLIED" or event == "SPELL_AURA_REFRESH" then
    applied(casts[dest], source, id, name, GetTime())
  elseif event == "UNIT_DIED" then casts[dest] = nil end
end

-- A group member's own control spell on their target. In combat it is the only proof left of who stopped a cast:
-- the interrupter and the aura's source are secret then. The mob's GUID is secret too, so the player's target is
-- remembered as the unit token "target", which the broken cast also reports.
-- shortcut: in combat only the player's own control spell on their target counts; the client hides group members'
-- spells and whom a focus or mouseover cast hit. Extend it once the client shows them.
local function controlCast(unit, source, ability)
  if not (unit == "player" or unit:match("^party%d+$") or unit:match("^raid%d+$")) then return end
  if secret(ability) or not ability or not stops.IsControl(ability) then return end
  local target = UnitGUID(unit == "player" and "target" or unit .. "target")
  if secret(target) then target = unit == "player" and "target" or nil end
  if not target then return end
  local now = GetTime()
  for i = #used, 1, -1 do if now - used[i].at > 1 then table.remove(used, i) end end
  used[#used + 1] = { source = source, ability = ability, target = target, at = now }
end

-- The followed cast an event belongs to: by the cast bar ID, which is never secret, else by the mob's GUID.
local function find(guid, bar)
  if bar then
    for _, cast in pairs(casts) do if cast.bar == bar then return cast end end
  end
  return guid and casts[guid]
end

if not (UnitGUID and UnitCastingInfo and GetTime and C_Timer and C_Timer.After) then return end
local frame = CreateFrame("Frame")
for _, event in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_STOP",
    "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_SUCCEEDED",
    "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_AURA", "UNIT_SPELLCAST_FAILED",
    "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do frame:RegisterEvent(event) end
if CombatLogGetCurrentEventInfo then frame:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED") end
frame:SetScript("OnEvent", function(_, event, unit, id, spell, by, bar)
  if not (stops.tracker or stops.meter) then return end
  if event == "PLAYER_REGEN_ENABLED" then
    for guid, cast in pairs(casts) do if not cast.ended then casts[guid] = nil end end
    return
  end
  if event == "PLAYER_ENTERING_WORLD" then casts, used = {}, {}; return end
  if event == "COMBAT_LOG_EVENT_UNFILTERED" then combatLog(); return end
  if secret(unit) or not unit or (event == "UNIT_AURA" and not next(casts)) then return end
  local guid = UnitGUID(unit)
  if secret(guid) then guid = nil elseif not guid then return end
  if event == "UNIT_AURA" then by = nil -- by: the interrupter on these two events, the cast bar ID on the others
  elseif event ~= "UNIT_SPELLCAST_INTERRUPTED" and event ~= "UNIT_SPELLCAST_CHANNEL_STOP" then by, bar = nil, by end
  if secret(bar) then bar = nil end
  local cast = find(guid, bar)
  if event == "UNIT_SPELLCAST_SUCCEEDED" and not cast and guid then controlCast(unit, guid, spell); return end
  if event == "UNIT_AURA" then
    if cast and not protected(id) and id and not protected(id.addedAuras) then
      for _, info in ipairs(id.addedAuras or {}) do aura(cast, info, true) end
    end
    return
  end
  if secret(id) then id = nil end
  if not id and not bar then return end
  -- The target may have become visible halfway through its cast.
  local missedStart = not cast and event == "UNIT_SPELLCAST_INTERRUPTED"
  if missedStart or event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
    if cast and (bar and cast.bar == bar or id and cast.id == id) then return end
    local hostile = UnitCanAttack and UnitCanAttack("player", unit)
    if secret(hostile) or not hostile then return end
    local mob = UnitName(unit)
    cast = { id = id or bar, bar = bar, key = guid or bar, unit = unit, guid = guid, endedOn = {},
      channel = event == "UNIT_SPELLCAST_CHANNEL_START" }
    if not cast.key then return end
    if not secret(spell) then cast.spell = spell end
    if not secret(mob) then cast.mob = mob end
    casts[cast.key] = cast
  elseif not cast or not (bar and cast.bar == bar or id and cast.id == id) then return end
  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    if not cast.channel then cast.success = true; casts[cast.key] = nil end
  elseif event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED"
      or event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
    -- STOP can arrive before the explicit failure for the same cast.
    if event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then cast.failed = true end
    if event == "UNIT_SPELLCAST_INTERRUPTED" then
      cast.interrupted = true
      if by and not secret(by) then cast.by = by end -- secret in combat: the aura or the control cast still proves it
    end
    cast.endedOn[unit] = true
    if cast.ended then return end
    cast.ended = GetTime()
    -- A channel's end time is secret in combat: a control spell landing just then is what ended it.
    if cast.channel and not cast.finish then cast.failed = true end
    cast.tracker, cast.meter = stops.tracker, stops.meter
    C_Timer.After(WINDOW, function() resolve(cast) end)
  else
    local read = cast.channel and UnitChannelInfo or UnitCastingInfo
    local finish = select(5, read(unit))
    cast.finish = not secret(finish) and type(finish) == "number" and finish / 1000 or nil
  end
end)

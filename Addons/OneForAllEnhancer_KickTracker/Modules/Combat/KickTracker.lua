local _, enhancer = ...
local FLT = enhancer.OneForAll
local dispels = enhancer.KickDispels
enhancer.KickDispels = nil
local DM = C_DamageMeter
local TYPE, SESSION = Enum and Enum.DamageMeterType, Enum and Enum.DamageMeterSessionType
if not (dispels and FLT and FLT.QoL and FLT.L and DM and DM.GetCombatSessionFromType and DM.GetCombatSessionSourceFromType
  and TYPE and TYPE.Interrupts and TYPE.Dispels and SESSION and SESSION.Overall) then return end
local Q, L = FLT.QoL, FLT.L

-- KickTracker: counts per group member how often they interrupted a cast (kick), dispelled (dispel) and removed a debuff
-- from a friend (cleanse). Confirmed control stops supplement counts from Blizzard's damage meter
-- (C_DamageMeter, as in Details and our DamageMeter): its overall Interrupts and Dispels per player and spell, pets
-- included. Its dispel spells are the removed effects (Poison), not the spells that removed them (Cleanse).
local KT = {}
enhancer.KickTracker = KT
KT.KINDS = { "kick", "dispel", "cleanse" }
local FRIENDS_ONLY = { PALADIN = true, DRUID = true, MAGE = true } -- these remove nothing from enemies
local CLEANSE = { -- Remove Lesser Curse, Remove Curse, Cleanse, Purify, Cure Poison (shaman, druid), Abolish Poison,
  [475] = true, [2782] = true, [4987] = true, [1152] = true, [526] = true, [8946] = true, [2893] = true,
  [528] = true, [2870] = true, [552] = true, -- Cure Disease (priest, shaman), Abolish Disease
}

for id in pairs(dispels.totems) do CLEANSE[id] = true end
local function secret(value) return issecretvalue and issecretvalue(value) or false end
-- cleanse: a debuff taken off a friend; dispel: a buff taken off an enemy, or unknown (the ID is secret in combat).
local function dispelKind(id, class)
  if FRIENDS_ONLY[class] then return "cleanse" end
  if secret(id) then return "dispel" end
  local harmful = CLEANSE[id] or C_Spell and C_Spell.IsSpellHarmful and C_Spell.IsSpellHarmful(id)
  return harmful and "cleanse" or "dispel"
end
function KT.Enabled() return Q.Get("kickTracker") and true or false end
local function info(text) DEFAULT_CHAT_FRAME:AddMessage("KickTracker: " .. text, 1, 1, 1) end
local function changed() if KT.Refresh then KT.Refresh() end end

-- Saved in the settings store, so a /reload keeps them. Keyed by the member's GUID, so two players with the same
-- name (from different realms) stay apart:
--   counts[guid]["kind\tspellID"] = our count since the last reset
--   seen[guid]["kind\tspellID"] = the meter's overall amount at the last look, so only growth is added
local function data()
  local saved = Q.Get("kickTrackerData")
  if type(saved) ~= "table" or type(saved.counts) ~= "table" or type(saved.seen) ~= "table" or not saved.byGUID then
    -- Q.Get gives the shared default for an unset key: store our own table. Counts saved by name are dropped.
    saved = { counts = {}, seen = {}, byGUID = true }
    Q.Set("kickTrackerData", saved)
  end
  return saved
end
-- Compare confirmed casts with meter gains within each fight. Only the gap is saved.
local stops = enhancer.ControlStops
local observed, reported, pending = {}, {}, {}
local function reconcile(guid)
  local counts = data().counts[guid]
  local native = reported[guid] or {}
  local gaps = stops.Gaps(observed[guid] or { total = 0 }, native.total or 0, native)
  for id, amount in pairs(pending[guid] or {}) do
    local key = "kick\t" .. id
    counts[key] = counts[key] - amount
    if counts[key] == 0 then counts[key] = nil end
  end
  for id, amount in pairs(gaps) do
    local key = "kick\t" .. id
    counts[key] = (counts[key] or 0) + amount
  end
  pending[guid] = next(gaps) and gaps or nil
end
local function startFight()
  observed, reported, pending = {}, {}, {}
end
function KT.Reset()
  if KT.ClearSync then KT.ClearSync() end
  stops.CancelPending("tracker")
  startFight()
  local saved = data()
  saved.counts, saved.removals = {}, nil
  changed()
end

-- Only explicit clicks ask for confirmation. Automatic resets and /kt reset stay direct.
if StaticPopupDialogs then
  StaticPopupDialogs.OFAENHANCER_KICK_WINDOW_RESET = {
    text = L["Clear all KickTracker counts?"], button1 = YES, button2 = NO,
    OnAccept = function() KT.Reset() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
end

function KT.ConfirmReset()
  if Q.Get("kickTrackerSkipConfirm") or not (StaticPopupDialogs and StaticPopup_Show) then
    KT.Reset()
  else
    StaticPopup_Show("OFAENHANCER_KICK_WINDOW_RESET")
  end
end

-- The group: every raid slot, or you and the party; GUIDs of members and their pets lead to the member's GUID.
-- members: the class (or true) by GUID. byName: a name without realm, to the member's GUID, or false when two members share it.
local roster, members, guids, byName = {}, {}, {}, {}
function KT.UpdateRoster()
  roster, members, guids, byName = {}, {}, {}, {}
  local units = {}
  if IsInRaid() then
    for slot = 1, tonumber(MAX_RAID_MEMBERS) or 40 do units[#units + 1] = { "raid" .. slot, "raidpet" .. slot } end
  else
    units[1] = { "player", "pet" }
    for slot = 1, tonumber(MAX_PARTY_MEMBERS) or 4 do units[#units + 1] = { "party" .. slot, "partypet" .. slot } end
  end
  for _, pair in ipairs(units) do
    local name, member = UnitName(pair[1]), UnitGUID and UnitGUID(pair[1])
    if name and member and not secret(member) then
      local _, class = UnitClass(pair[1])
      roster[#roster + 1] = { guid = member, name = name, class = class, unit = pair[1] }
      members[member] = class or true
      if not secret(name) then byName[name] = byName[name] == nil and member end
      for _, unit in ipairs(pair) do
        local guid = UnitGUID(unit)
        if guid and not secret(guid) then guids[guid] = member end
      end
    end
  end
  changed()
end

function KT.Sender(sender, caster)
  if #roster < GetNumGroupMembers() then KT.UpdateRoster() end
  local found, verified
  for _, member in ipairs(roster) do
    if caster == member.guid then
      local guid = UnitGUID(member.unit)
      verified = not secret(guid) and guid == caster
    end
    if enhancer.SameName(sender, member.unit) then
      local guid = UnitGUID(member.unit)
      if found or secret(guid) or guid ~= member.guid then return end
      found = member.guid
    end
  end
  if not caster or verified then return found end
end

-- The units one meter spell hit (combatSpellDetails: a list, or a single entry), as { [unitName] = amount }.
-- Secret names are left out.
local function hitUnits(spell)
  local details, hit = spell.combatSpellDetails, {}
  if type(details) ~= "table" then return hit end
  for _, unit in ipairs(details.unitName ~= nil and { details } or details) do
    local name, amount = unit.unitName, unit.amount
    if type(name) == "string" and not secret(name) and not secret(amount) then
      hit[name] = (hit[name] or 0) + (tonumber(amount) or 1)
    end
  end
  return hit
end

-- Reads the meter's amounts, or nil while a value is secret (in combat):
-- { [memberGUID] = { ["kind\tspellID"] = amount, ["to\tkind\tspellID\tunit"] = amount } }
local function amounts()
  local result = {}
  for _, meterType in ipairs({ TYPE.Interrupts, TYPE.Dispels }) do
    local session = DM.GetCombatSessionFromType(SESSION.Overall, meterType)
    local sources = session and session.combatSources
    if session and secret(session.totalAmount) then return nil end -- also secret while the session is still empty
    if type(sources) == "table" then
      for i = 1, #sources do
        local source = sources[i]
        if secret(source.name) or secret(source.sourceGUID) then return nil end
        -- by GUID; by name only when no GUID matches and the name is unique in the group
        local member = guids[source.sourceGUID]
          or type(source.name) == "string" and byName[source.name:match("^([^%-%s]+)")]
        if member and members[member] then
          local spells = DM.GetCombatSessionSourceFromType(SESSION.Overall, meterType, source.sourceGUID, source.sourceCreatureID)
          spells = spells and spells.combatSpells
          for j = 1, type(spells) == "table" and #spells or 0 do
            local spell = spells[j]
            if secret(spell.spellID) or secret(spell.totalAmount) then return nil end
            local kind = meterType == TYPE.Interrupts and "kick" or dispelKind(spell.spellID, members[member])
            local key = kind .. "\t" .. tostring(spell.spellID)
            result[member] = result[member] or {}
            result[member][key] = (result[member][key] or 0) + (tonumber(spell.totalAmount) or 0)
            for unit, amount in pairs(hitUnits(spell)) do
              local to = "to\t" .. key .. "\t" .. unit
              result[member][to] = (result[member][to] or 0) + amount
            end
          end
        end
      end
    end
  end
  return result
end

-- In combat the meter's names, GUIDs and amounts are secret: they can be shown, not matched or added. A member's own
-- GUID (from UnitGUID, saved with the roster) still asks the meter for that member's running fight, so the window shows it next to the saved
-- count: { kick = { amount }, dispel = { amount }, cleanse = { amount } }, missing when unknown. Boxed, so a
-- secret amount is never tested.
-- shortcut: pets are left out (their amounts can't be added to the owner's), they count after the fight.
local secretNow = false
local function liveOf(guid, class)
  if not (secretNow and SESSION.Current) then return nil end
  local live = {}
  local kicks = DM.GetCombatSessionSourceFromType(SESSION.Current, TYPE.Interrupts, guid)
  if kicks and type(kicks.combatSpells) == "table" and #kicks.combatSpells > 0 then live.kick = { kicks.totalAmount } end
  local own = 0 -- control stops of this fight: already in the saved count, shown green like the kicks
  for _, amount in pairs(pending[guid] or {}) do own = own + amount end
  if own > 0 then live.kick = { live.kick and ("%d+%s"):format(own, live.kick[1]) or own, own = own } end
  local sessionDispels = DM.GetCombatSessionSourceFromType(SESSION.Current, TYPE.Dispels, guid)
  local spells, uses = sessionDispels and sessionDispels.combatSpells, {}
  for i = 1, type(spells) == "table" and #spells or 0 do
    local spell = spells[i]
    local kind = dispelKind(spell.spellID, class)
    uses[kind] = (uses[kind] or 0) + 1
    live[kind] = { spell.totalAmount }
  end
  local only = next(uses)
  if only and not next(uses, only) then live[only] = { sessionDispels.totalAmount }; return live end
  -- both kinds, and two effects of one would need adding: then that kind waits for the fight's end
  for kind, count in pairs(uses) do if count > 1 then live[kind] = nil end end
  return live
end

-- Adds what the meter gained since the last look. A smaller amount means the meter was reset (by Details, our
-- DamageMeter or a new session): then all of it is new.
function KT.Poll()
  local now = amounts()
  local wasSecret = secretNow
  secretNow = not now
  if not now then changed(); return end -- in combat: redraw so the running fight's amounts show
  local saved, grew = data(), wasSecret
  for guid, list in pairs(now) do
    local seen = saved.seen[guid] or {}
    saved.seen[guid] = seen
    for key, amount in pairs(list) do
      local last = seen[key] or 0
      local gained = amount >= last and amount - last or amount
      if gained > 0 then
        saved.counts[guid] = saved.counts[guid] or {}
        saved.counts[guid][key] = (saved.counts[guid][key] or 0) + gained
        if key:match("^kick\t") then
          local id = tonumber(key:match("^kick\t(%d+)$"))
          local native = reported[guid] or { total = 0 }
          native.total = native.total + gained
          if id then native[id] = (native[id] or 0) + gained end
          reported[guid] = native
          reconcile(guid)
        end
        grew = true
      end
      seen[key] = amount
    end
  end
  for guid, seen in pairs(saved.seen) do -- a member's spell gone from the meter: it was reset
    if members[guid] then
      for key in pairs(seen) do if not (now[guid] and now[guid][key]) then seen[key] = nil end end
    end
  end
  if grew then changed() end
end

-- The window's rows: every member, also those without counts; most actions first, then by name.
function KT.Rows()
  local counts, rows = data().counts, {}
  for _, member in ipairs(roster) do
    local row = { guid = member.guid, name = member.name, class = member.class, kick = 0, dispel = 0, cleanse = 0,
      live = liveOf(member.guid, member.class) }
    for key, count in pairs(counts[member.guid] or {}) do
      local kind = key:match("^(%a+)\t")
      if row[kind] then row[kind] = row[kind] + count end
    end
    row.total = row.kick + row.dispel + row.cleanse
    rows[#rows + 1] = row
  end
  table.sort(rows, function(a, b)
    if a.total ~= b.total then return a.total > b.total end
    if a.name ~= b.name then return a.name < b.name end
    return a.guid < b.guid
  end)
  return rows
end

local function spellName(id)
  if id == 0 then return L["Interrupts"] end
  id = dispels.totems[id] or id
  if C_Spell and C_Spell.GetSpellInfo then
    local spell = C_Spell.GetSpellInfo(id)
    if type(spell) == "table" and spell.name then return spell.name end
  end
  return GetSpellInfo and GetSpellInfo(id) or tostring(id)
end

local function byCount(a, b)
  if a.count ~= b.count then return a.count > b.count end
  return a.name < b.name
end

-- The tooltip of the member with this GUID: list of { kind, spell, count } in the order of KT.KINDS, then by count. With detailed, each entry also
-- has targets = { { name, count } } (whom the spell hit), and the second result lists the interrupted casts:
-- { { mob, spell, count } }. The third result holds removals without a matching meter spell.
function KT.Details(guid, detailed, showEffects)
  local list, casts, order, byKey = {}, {}, {}, {}
  for index, kind in ipairs(KT.KINDS) do order[kind] = index end
  local saved = data()
  local counts = saved.counts[guid] or {}
  for key, count in pairs(counts) do
    local kind, id = key:match("^(%a+)\t(%d+)$")
    if order[kind] then
      local entry = { kind = kind, id = tonumber(id), spell = spellName(tonumber(id)), count = count, targets = {}, effects = {} }
      list[#list + 1], byKey[key] = entry, entry
    end
  end
  table.sort(list, function(a, b)
    if a.kind ~= b.kind then return order[a.kind] < order[b.kind] end
    if a.count ~= b.count then return a.count > b.count end
    return a.spell < b.spell
  end)
  local events = saved.removals and saved.removals[guid]
  if not detailed then
    local extra = showEffects and dispels.Attach(events, list, false, spellName) or {}
    return list, casts, extra
  end
  for key, count in pairs(counts) do
    local spellKey, unit = key:match("^to\t(%a+\t%d+)\t(.+)$")
    if spellKey and byKey[spellKey] then table.insert(byKey[spellKey].targets, { name = unit, count = count }) end
    local id, mob = key:match("^cast\t(%d+)\t(.+)$")
    if id then casts[#casts + 1] = { mob = mob, spell = spellName(tonumber(id)), count = count } end
  end
  for _, entry in ipairs(list) do table.sort(entry.targets, byCount) end
  table.sort(casts, function(a, b)
    if a.count ~= b.count then return a.count > b.count end
    return a.mob .. a.spell < b.mob .. b.spell
  end)
  return list, casts, dispels.Attach(events, list, true, spellName)
end

-- An interrupted cast of a visible unit (target, focus, nameplate …): interruptedBy is the interrupter's GUID. Every unit
-- token that shows the caster reports the same cast, so a cast counts once.
local castsSeen, castsCount = {}, 0
function KT.OnInterrupted(unit, castGUID, spellID, interruptedBy, stop)
  if not KT.Enabled() or secret(interruptedBy) or not interruptedBy or secret(castGUID) then return end
  local member = guids[interruptedBy]
  if not member then return end
  if castGUID then
    local previous = castsSeen[castGUID]
    if previous and (not stop or previous ~= member or not observed[member]) then return end
    if castsCount > 200 then castsSeen, castsCount = {}, 0 end
    castsSeen[castGUID], castsCount = stop and true or member, castsCount + 1
    if stop and member == interruptedBy and KT.SyncStop and KT.SyncStop(stop) then return end
    local entry = observed[member] or { total = 0 }
    observed[member] = entry
    if not previous then entry.total = entry.total + 1 end
    if stop then stops.Record(entry, stop) end
    data().counts[member] = data().counts[member] or {}
    reconcile(member)
    if previous then changed(); return end
  end
  local mob
  if stop then mob = stop.mob else mob = UnitName(unit) end
  if secret(spellID) or not spellID or secret(mob) or type(mob) ~= "string" then
    if castGUID then changed() end
    return
  end
  local counts = data().counts
  counts[member] = counts[member] or {}
  local key = "cast\t" .. tostring(spellID) .. "\t" .. mob
  counts[member][key] = (counts[member][key] or 0) + 1
  changed()
end

local function controlStop(stop)
  KT.OnInterrupted(stop.unit, stop.id, stop.spell, stop.source, stop)
end

-- Resets: at login (which also covers a logout) and on entering a dungeon or raid with another instance ID than the
-- last one. A /reload or running back into the same dungeon keeps the counts.
local function enterWorld(isLogin)
  dispels.Clear()
  KT.UpdateRoster()
  KT.Poll() -- what the meter holds from before belongs to the old counts
  local reset = isLogin and true or false
  local inside, kind = IsInInstance()
  if inside and (kind == "party" or kind == "raid") then
    local id = select(8, GetInstanceInfo())
    if id and id ~= Q.Get("kickTrackerLastInstanceID") then
      Q.Set("kickTrackerLastInstanceID", id)
      reset = true
    end
  end
  if reset then KT.Reset() end
end

-- Details reads the meter the moment the fight turns readable and then clears it (it checks every 0.3 s), so the
-- 0.5 s ticker can miss a whole fight. From the end of combat until the values are readable, look every frame.
local function catchUp(frame)
  KT.Poll()
  if not secretNow then frame:SetScript("OnUpdate", nil) end
end

-- Reading the meter builds tables for every member and spell, so without news from it an idle timer looks only every
-- fourth time. That look still catches a change the client reported no event for.
local METER_EVENTS = { DAMAGE_METER_COMBAT_SESSION_UPDATED = true, DAMAGE_METER_CURRENT_SESSION_UPDATED = true,
  DAMAGE_METER_RESET = true }
local news, skipped = true, 0
local function tick()
  skipped = skipped + 1
  if not (news or secretNow or skipped >= 4) then return end
  news, skipped = false, 0
  KT.Poll()
end

local events = CreateFrame("Frame")
for event in pairs(METER_EVENTS) do pcall(events.RegisterEvent, events, event) end
if CombatLogGetCurrentEventInfo then events:RegisterEvent("COMBAT_LOG_EVENT_UNFILTERED") end
events:SetScript("OnEvent", function(frame, event, isLogin, ...)
  if METER_EVENTS[event] then news = true
  elseif event == "COMBAT_LOG_EVENT_UNFILTERED" then
    if KT.Enabled() then dispels.Record(guids, members, data, CombatLogGetCurrentEventInfo()) end
  elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
    local cast, spell, by = ...
    KT.OnInterrupted(isLogin, cast, spell, by)
  elseif event == "PLAYER_ENTERING_WORLD" then enterWorld(isLogin)
  elseif event == "PLAYER_REGEN_DISABLED" then
    frame:SetScript("OnUpdate", nil)
    startFight()
    news = true -- the next look notices the fight
  elseif event == "PLAYER_REGEN_ENABLED" then
    if KT.FlushSync and KT.Enabled() and Q.Get("kickTrackerSync") then
      if #roster < GetNumGroupMembers() then KT.UpdateRoster() end
      KT.FlushSync()
    end
    KT.Poll()
    if secretNow and KT.Enabled() then frame:SetScript("OnUpdate", catchUp) end
  else
    news = true -- a new member may already be in the meter
    KT.UpdateRoster()
  end
end)
-- Resets and the roster run while the tracker is off too, so turning it on shows fresh numbers.
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "UNIT_PET", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
  "UNIT_SPELLCAST_INTERRUPTED" }) do events:RegisterEvent(event) end

-- The window is always shown while the tracker is on; /kt hides it until the next /kt or reload.
local hidden, ticker
function KT.Apply()
  if hidden == nil then hidden = not Q.Get("kickTrackerAutoOpen") end
  stops.tracker = KT.Enabled() and controlStop or nil
  if KT.Enabled() then
    if not ticker and C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(0.5, tick) end
    KT.Poll()
  elseif ticker then
    ticker:Cancel()
    ticker = nil
  end
  if KT.SetShown then KT.SetShown(KT.Enabled() and not hidden) end
end
function KT.Toggle()
  hidden = not hidden
  KT.Apply()
end
Q.On("kickTracker", KT.Apply)

-- Slash command -------------------------------------------------------------------------------------------------------------
function KT.OpenSettings()
  enhancer.OpenPage("kicks")
end
local commands = {
  reset = function() KT.Reset(); info(L["All counts have been cleared."]) end,
  config = KT.OpenSettings,
  detail = function()
    Q.Set("kickTrackerDetailed", not Q.Get("kickTrackerDetailed"))
    info(Q.Get("kickTrackerDetailed") and L["Detailed tooltip on"] or L["Detailed tooltip off"])
  end,
}
commands.options = commands.config
function KT.Slash(message)
  local command = ((message or ""):match("^%s*(%S*)") or ""):lower()
  if not KT.Enabled() and command ~= "config" and command ~= "options" then
    info(L["KickTracker is turned off. Turn it on in the settings (/kt config)."])
    return
  end
  if command == "" then KT.Toggle()
  elseif command == "sync" and KT.CheckSync then KT.CheckSync(info)
  elseif commands[command] then commands[command]()
  else
    info("/kt - " .. L["Show or hide the window"])
    info("/kt reset - " .. L["Clear all counts"])
    info("/kt detail - " .. L["Detailed tooltip"])
    info("/kt config - " .. L["Open the settings"])
    info("/kt sync - " .. L["Sync control interrupts"])
  end
end
SLASH_ONEFORALL_ENHANCER_KICKTRACKER1 = "/kt"
SLASH_ONEFORALL_ENHANCER_KICKTRACKER2 = "/kicktracker"
SlashCmdList.ONEFORALL_ENHANCER_KICKTRACKER = KT.Slash

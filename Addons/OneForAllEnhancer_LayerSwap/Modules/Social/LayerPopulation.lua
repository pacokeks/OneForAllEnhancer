-- Visible players and the full-zone /who snapshot have different coverage.
local _, enhancer = ...
local FLT, S = enhancer.OneForAll, enhancer.LayerSwap
if not (FLT and S and S.WhoAsk) then return end
local Q = FLT.QoL
local open, snapshot, queued
local units = { "target", "mouseover", "focus", "softenemy", "softfriend", "softinteract" }

local function read(fn, unit)
  if not fn then return end
  local ok, value = pcall(fn, unit)
  if ok and not S.secret(value) then return value end
end

local function nearby(initial)
  local seen, counts = {}, { Alliance = 0, Horde = 0 }
  local me = read(UnitGUID, "player")
  if not me then
    S.nearby = {}
    if not initial then S.PaintPopulation() end
    return
  end
  local function add(unit)
    if not read(UnitIsPlayer, unit) or not read(UnitIsVisible, unit) then return end
    local guid = read(UnitGUID, unit)
    if not guid or guid == me or seen[guid] then return end
    local side = read(UnitFactionGroup, unit)
    if counts[side] then
      counts[side] = counts[side] + 1
      seen[guid] = true
    end
  end
  for _, unit in ipairs(units) do add(unit) end
  for i = 1, 40 do add("nameplate" .. i) end
  if IsInGroup() then
    local raid = IsInRaid()
    for i = 1, raid and 40 or 4 do add((raid and "raid" or "party") .. i) end
  end
  S.nearby = counts
  if not initial then S.PaintPopulation() end
end

function S.QueueNearby()
  if not S.nearby or queued then return end
  local token = snapshot
  queued = true
  C_Timer.After(0.15, function()
    if token ~= snapshot then return end
    queued = nil
    if not S.nearby then return end
    nearby()
  end)
end

-- WhoInfo supplies a localized race name. Only map unambiguous races.
local races
local function raceSides()
  if races then return races end
  -- Some clients return English names or race tokens even with a localized UI.
  races = {
    human = "Alliance", dwarf = "Alliance", nightelf = "Alliance", gnome = "Alliance",
    draenei = "Alliance", worgen = "Alliance", orc = "Horde", undead = "Horde",
    scourge = "Horde", tauren = "Horde", troll = "Horde", goblin = "Horde", bloodelf = "Horde",
  }
  local api = C_CreatureInfo and C_CreatureInfo.GetRaceInfo
  local ids = { Alliance = { 1, 3, 4, 7, 11, 22 }, Horde = { 2, 5, 6, 8, 9, 10 } }
  for side, list in pairs(ids) do
    for _, id in ipairs(list) do
      local info = read(api, id)
      if info and not S.secret(info.raceName) and info.raceName then races[info.raceName:lower():gsub("%s", "")] = side end
    end
  end
  return races
end

function S.CountWho(r, n, total)
  if not S.zoneCounts or r.snapshot ~= snapshot then return end
  local counts, seen, me = {}, {}, S.Me()
  local sides = raceSides()
  local truncated = n >= 50 or (not S.secret(total) and type(total) == "number" and total > n)
  local limited, found, unread = truncated, 0, 0
  for i = 1, math.min(n, 50) do
    local info = read(C_FriendList.GetWhoInfo, i)
    local name = info and S.Name(info.fullName)
    if not name then
      limited, unread = true, unread + 1
    elseif name ~= me and not seen[name] then
      seen[name] = true
      found = found + 1
      local race = info.raceStr
      local side = not S.secret(race) and type(race) == "string" and sides[race:lower():gsub("%s", "")]
      if side then
        counts[side] = (counts[side] or 0) + 1
      else
        limited = true
      end
    end
  end
  S.WhoTrace(("unique=%d unread=%d A=%d H=%d"):format(found, unread, counts.Alliance or 0, counts.Horde or 0))
  -- A /who list contains one row per player. With no readable names allow for our own row.
  if found == 0 and unread > 0 then
    if unread == 1 then return end
    found = unread - 1
  end
  if found == 0 and not r.textOnly then return end
  counts.total, counts.truncated = found, truncated or unread > 0
  counts.limited, counts.ready = limited, true
  S.zoneCounts = counts
  S.PaintPopulation()
end

local function ask(token, attempt)
  if snapshot ~= token or not S.zoneCounts or S.zoneCounts.ready then return end
  if attempt > 2 then
    S.zoneCounts.failed = true
    S.PaintPopulation()
    return
  end
  local wait = 10 - (GetTime() - (S.lastWho or -10))
  if S.run or S.inFlight or S.WhoVisible() or wait > 0 then
    C_Timer.After(math.max(1, wait), function() ask(token, attempt) end)
    return
  end
  -- One retry without the map filter if the server times out or returns no other players.
  S.WhoAsk({ population = true, textOnly = attempt == 2 })
  C_Timer.After(attempt == 1 and 10 or 9.5, function() ask(token, attempt + 1) end)
end

function S.ResetPopulation(transfer)
  snapshot, queued, S.nearby, S.zoneCounts = {}, nil, nil, nil
  S.populationToken = snapshot
  if transfer and S.inFlight and S.inFlight.population and not S.inFlight.host then
    S.WhoRelease(S.inFlight)
  end
  if not open then return end
  if S.Enabled() and S.zone then
    S.zoneCounts = {}
    S.StartWhoTrace()
    local token = snapshot
    C_Timer.After(transfer and 1 or 0.3, function() ask(token, 1) end)
    if Q.Get("layerNearby") then
      S.nearby = {}
      if transfer then S.QueueNearby() else nearby(true) end
    end
  end
  S.PaintPopulation()
end

function S.PopulationOpen(value)
  open = value
  S.ResetPopulation()
end
Q.On("layerNearby", function()
  if not S.zoneCounts then return end
  if Q.Get("layerNearby") then nearby() else S.nearby = nil S.PaintPopulation() end
end)

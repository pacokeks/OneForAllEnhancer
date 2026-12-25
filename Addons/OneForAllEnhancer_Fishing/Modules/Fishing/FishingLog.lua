-- Fishing log: counts casts and catches per zone and fish, and keeps the fishing session (time, catches, value).
-- Fishing.lua calls F.Cast, F.CastEnded and F.Catch from its channel and loot events. Account-wide in F.Store():
--   zones[mapID] = { name, casts, catches, escaped, empty, fish = { [itemID] = catches that held it } }
--   fish[itemID] = { qty, catches, first, last }   (first / last: time())
--   session = { t0, t1, time, casts, catches, escaped, empty, fish = {} }   the last session; a pause longer than the setting starts a new one
--   sessions = finished sessions with a catch, newest first
--   escaped / empty: casts whose fish got away / that were reeled in with nothing on the hook; missing means 0
--   day     = the same for today, plus key = "YYYY-MM-DD"
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
if not (F and F.Store and time and date) then return end
local Q = FLT.QoL

local KEPT = 30 -- finished sessions in the history
local function newPeriod(now) return { t0 = now, t1 = now, time = 0, casts = 0, catches = 0, fish = {} } end

function F.Zone()
  local id = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or 0
  local info = id ~= 0 and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
  return id, info and info.name or (GetZoneText and GetZoneText()) or "?"
end

local function zoneEntry()
  local id, name = F.Zone()
  local zones = F.Store().zones
  local zone = zones[id] or { casts = 0, catches = 0, fish = {} }
  zone.name = name
  zones[id] = zone
  return zone
end

-- The fishing time of a period grows by the gap since its last activity, unless that gap was a pause.
local function touch(period, now, pause)
  local gap = now - period.t1
  if gap > 0 and gap <= pause then period.time = period.time + gap end
  period.t1 = now
end

-- The current session and today; both are started again when needed.
function F.Periods(now)
  local store = F.Store()
  now = now or time()
  local pause = (Q.Get("fishingSessionPause") or 10) * 60
  if not store.session or now - store.session.t1 > pause then
    if store.session and store.session.catches > 0 then
      table.insert(store.sessions, 1, store.session)
      store.sessions[KEPT + 1] = nil
    end
    store.session = newPeriod(now)
  end
  local key = date("%Y-%m-%d", now)
  if not store.day or store.day.key ~= key then
    store.day = newPeriod(now)
    store.day.key = key
  end
  return store.session, store.day, pause
end

local open = false -- a cast is out and not settled yet: a second loot window is not counted twice

function F.Cast()
  open = true
  if F.Alert then F.Alert("cast") end
  if not Q.Get("fishingLog") then return end
  local now = time()
  local session, day, pause = F.Periods(now)
  for _, period in ipairs({ session, day }) do
    touch(period, now, pause)
    period.casts = period.casts + 1
  end
  local zone = zoneEntry()
  zone.casts = zone.casts + 1
  F.Changed()
end

function F.CastEnded()
  if F.Alert then F.Alert("ended") end
  if not Q.Get("fishingLog") then return end
  local now = time()
  local session, day, pause = F.Periods(now)
  touch(session, now, pause)
  touch(day, now, pause)
end

local function add(list, id, qty) list[id] = (list[id] or 0) + qty end

function F.Catch()
  if not open then return end
  open = false
  if F.Alert then F.Alert("catch") end
  if not Q.Get("fishingLog") then return end
  local now = time()
  local session, day, pause = F.Periods(now)
  local zone, fish = zoneEntry(), F.Store().fish
  zone.catches = zone.catches + 1
  for _, period in ipairs({ session, day }) do
    touch(period, now, pause)
    period.catches = period.catches + 1
  end
  for slot = 1, GetNumLootItems() do
    local link = GetLootSlotLink(slot)
    local id = link and tonumber(link:match("item:(%d+)"))
    if id then
      local qty = select(3, GetLootSlotInfo(slot)) or 1
      add(zone.fish, id, 1)
      add(session.fish, id, qty)
      add(day.fish, id, qty)
      local entry = fish[id] or { qty = 0, catches = 0, first = now }
      entry.qty, entry.catches, entry.last = entry.qty + qty, entry.catches + 1, now
      fish[id] = entry
    end
  end
  F.Changed()
end

-- A cast without a catch: kind = "escaped" or "empty". The game says so on screen, once or twice per cast.
function F.Lost(kind)
  if not open then return end
  open = false
  if F.Alert then F.Alert("lost") end
  if not Q.Get("fishingLog") then return end
  local session, day = F.Periods()
  for _, counts in ipairs({ session, day, zoneEntry() }) do counts[kind] = (counts[kind] or 0) + 1 end
  F.Changed()
end

local messages = CreateFrame("Frame")
messages:RegisterEvent("UI_ERROR_MESSAGE")
messages:RegisterEvent("UI_INFO_MESSAGE")
messages:SetScript("OnEvent", function(_, _, _, message)
  if message == nil or FLT.IsSecret and FLT.IsSecret(message) then return end
  if message == ERR_FISH_ESCAPED then F.Lost("escaped") elseif message == ERR_FISH_NOT_HOOKED then F.Lost("empty") end
end)

-- Zones where a fish was caught, most first: { { id, name, qty = catches that held it, share = chance per catch } }.
function F.ZonesOf(itemID)
  local list = {}
  for id, zone in pairs(F.Store().zones) do
    local qty = zone.fish[itemID]
    if qty then list[#list + 1] = { id = id, name = zone.name, qty = qty, share = qty / math.max(1, zone.catches) } end
  end
  table.sort(list, function(a, b) if a.qty ~= b.qty then return a.qty > b.qty end return a.name < b.name end)
  return list
end

-- Fish of a zone, most first: { { id, qty = catches that held it } }.
function F.FishOf(zone)
  local list = {}
  for id, qty in pairs(zone and zone.fish or {}) do list[#list + 1] = { id = id, qty = qty } end
  table.sort(list, function(a, b) if a.qty ~= b.qty then return a.qty > b.qty end return a.id < b.id end)
  return list
end

function F.ResetLog()
  local store = F.Store()
  store.zones, store.fish, store.lures, store.sessions, store.session, store.day = {}, {}, {}, {}, nil, nil
  F.Changed()
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local function N(s) return s end -- marks a text that is translated where it is shown

local data = enhancer.TransportData
local Q, L, UI = FLT.QoL, FLT.L, FLT.UI
local view = enhancer.TransportTimerView
local realm = enhancer.TransportRealm
local api = enhancer.TransportAPI
local sync = enhancer.TransportPeerSync
local measurements = enhancer.TransportMeasurements
if not (data and view and realm and Q and Q.Get and Q.On and L and UI
    and FLT.IsSecret and FLT.SafeCall and CreateFrame and C_Timer and C_Timer.NewTicker) then return end
local realmKeys, realmTag, sameRealm = realm.Keys, realm.Tag, realm.Matches
local nearbyKey, mapKey = "nearbyTransportTimers", "mapTransportTimers"
local liftKey, lifts = "liftTimers", enhancer.TransportLifts
local shareKey, comms = "shareTransportTimers", enhancer.PeerComms
local dockPeerKey, discoverKey = "dockWatchPeerSync", "discoverTransportPeers"
local range, sightingAge = 180, 3 * 60 * 60
-- OneForAll 6.9+ shows docks in its own window; older versions keep the dock rows in our panel.
local clockTime = FLT.TransportTime
local stops, stopsByMap = {}, {}
local debugLog, debugState
local function trace(message)
  if not debugLog then return end
  if #debugLog == 32 then table.remove(debugLog, 1) end
  debugLog[#debugLog + 1] = ("%.1f %s"):format(GetTime(), message)
end

local function traceState(state, at, speed)
  if not debugLog or debugState == state then return end
  debugState = state
  local location = at and (" map=%d pos=%.0f,%.0f"):format(at.instance, at.y, at.x) or ""
  trace(state .. location .. (speed and (" speed=%.1f"):format(speed) or ""))
end
-- Wire IDs stay fixed when the route catalog changes.
local wireIDs = {
  ["tirisfal-durotar"] = "A", ["gromgol-durotar"] = "B", ["gromgol-tirisfal"] = "C",
  ["bootybay-ratchet"] = "D", ["stormwind-auberdine"] = "E", ["auberdine-ruttheran"] = "F",
  ["auberdine-menethil-southshore"] = "G", ["menethil-theramore"] = "H", ["dalaran-valanaar"] = "I",
  ["valanaar-skywatcher"] = "J", ["powderfuse-steamwheedle"] = "K", ["feralas-feathermoon"] = "L",
  ["deeprun-portal"] = "M", ["deeprun-far"] = 'N',
}
local routesByWire, routesById = {}, {}

for _, route in ipairs(data.ROUTES) do
  route.wire = wireIDs[route.id]
  routesById[route.id] = route
  routesByWire[route.wire] = route
  local departure = 0
  for index, stop in ipairs(route.stops) do
    local nextStop = route.stops[index % #route.stops + 1]
    stop.route, stop.nextStop, stop.departure, stop.index = route, nextStop, departure, index
    stop.trip = route.legs[index]
    nextStop.arrival = departure + stop.trip
    departure = nextStop.arrival + (nextStop.wait or 0)
    stops[#stops + 1] = stop
    local pin = data.PINS[route.id][index]
    stop.pin = pin
    stopsByMap[pin[1]] = stopsByMap[pin[1]] or {}
    table.insert(stopsByMap[pin[1]], stop)
  end
  local first = route.stops[1]
  first.wait = route.loop - first.arrival
end

local timingVersion = 2
local function eventOffset(route, event)
  if type(event) ~= "number" or event < 0 or event % 1 ~= 0 then return end
  local stop = route.stops[math.floor(event / 2) + 1]
  if stop then return event % 2 == 1 and stop.arrival or stop.departure end
end

local function updateTiming(saved)
  if not saved then return end
  for _, route in ipairs(data.ROUTES) do
    local old = data.PREVIOUS_OFFSETS[route.id]
    local sighting = saved[route.id]
    if sighting and (old or sighting.event ~= nil) then
      local event = sighting.event
      if event == nil and sighting.timing == nil and old
          and type(sighting.seen) == "number" and type(sighting.zero) == "number" then
        local offset = sighting.seen - sighting.zero
        for i, previous in ipairs(old) do
          if math.abs(offset - previous) < 0.01 then event = i - 1; break end
        end
      end
      local offset = eventOffset(route, event)
      if offset and type(sighting.seen) == "number" then
        sighting.zero, sighting.event, sighting.timing = sighting.seen - offset, event, timingVersion
      elseif old and sighting.timing == nil then
        saved[route.id] = nil
      end
    end
  end
end

local confirmed, lastCall, sessionSightings = {}, {}, {}
local function realmSightings(create, fromPeers)
  local realm, alias = realmKeys()
  if not realm or type(OneForAllDB) ~= "table" then
    if not fromPeers then return sessionSightings end
    return
  end
  local key = fromPeers and "enhancerTransportPeers" or "enhancerTransportTimers"
  local pending = not fromPeers and next(sessionSightings)
  local realms = OneForAllDB[key]
  local alternate = realms and alias and realms[alias]
  if create or pending or alternate then
    OneForAllDB[key] = OneForAllDB[key] or {}
    realms = OneForAllDB[key]
    realms[realm] = realms[realm] or {}
  end
  local saved = realms and realms[realm]
  updateTiming(saved)
  if alternate and alternate ~= saved then
    updateTiming(alternate)
    for id, sighting in pairs(alternate) do
      if not saved[id] or (confirmed[id] ~= saved[id] and sighting.seen > saved[id].seen) then saved[id] = sighting end
    end
  end
  if pending then
    for id, sighting in pairs(sessionSightings) do
      if not saved[id] or sighting.seen > saved[id].seen then saved[id] = sighting end
    end
    sessionSightings = {}
  end
  return saved
end

local invalidBefore, restartAt = 0, nil
local function readRestart()
  local restarts = type(OneForAllDB) == "table" and OneForAllDB.enhancerTransportRestarts
  if not restarts then return end
  local realm, alias = realmKeys()
  invalidBefore = math.max(invalidBefore, tonumber(restarts[realm]) or 0, tonumber(restarts[alias]) or 0)
end
local function fresh(sighting, now)
  return sighting and type(sighting.seen) == "number" and type(sighting.zero) == "number"
    and (sighting.source ~= "relayed-estimate" or sighting.timing == timingVersion)
    and sighting.seen >= invalidBefore and now >= sighting.seen and now - sighting.seen <= sightingAge
end

local function peerEnabled(sighting)
  if not sighting then return false end
  if sighting.source == "dockwatch-peer" then return Q.Get(dockPeerKey) or Q.Get(discoverKey) end
  return Q.Get(shareKey)
end

local requestTopic, reportTopic, fixTopic = "TRQ1", "TRS1", "TRF2"
local groupRequestTopic, estimateTopic = "TRQ2", "TRE1"
-- Each report record is a route letter, a stop/event digit, and a ten-digit server timestamp.
local recordBytes = 12
local function record(route, sighting)
  local event = sighting.event
  if event == nil then
    local offset = sighting.seen - sighting.zero
    for index, stop in ipairs(route.stops) do
      if math.abs(offset - stop.departure) < 0.01 then event = (index - 1) * 2; break end
      if math.abs(offset - stop.arrival) < 0.01 then event = (index - 1) * 2 + 1; break end
    end
  end
  if event then return route.wire .. event .. ("%010d"):format(math.floor(sighting.seen)) end
end

local function sendTransport(topic, payload, channel)
  local ok, result = comms.Send(topic, payload, channel)
  if debugLog then
    local detail = ""
    local secret = FLT.IsSecret(result)
    if secret then detail = "restricted"
    elseif type(result) == "number" or type(result) == "boolean" or ok == nil then detail = tostring(result) end
    local status = ok == nil and "unavailable" or ok and (secret or result ~= false) and "API returned" or "API failed"
    trace(("Sync send %s %s %s %s"):format(topic, channel or "group/guild", status, detail))
  end
end
local function report(topic, records, channel, realm)
  realm = realm or realmKeys()
  if not realm or #records == 0 then return end
  local limit = comms.PayloadLimit(topic) - #realm - 1
  local batch = ""
  for _, entry in ipairs(records) do
    if #entry > limit then return end
    if #batch + #entry > limit then
      sendTransport(topic, realm .. "\t" .. batch, channel)
      batch = ""
    end
    batch = batch .. entry
  end
  sendTransport(topic, realm .. "\t" .. batch, channel)
end

local function observe(stop, arrival, observedAt, source)
  local saved = realmSightings(true)
  local id = stop.route.id
  local prior = saved[id]
  if source == "waypoint" and fresh(prior, GetServerTime()) and prior.source ~= "waypoint" then return end
  if prior and prior.seen >= observedAt then
    trace("Ignored older or duplicate sighting: " .. id)
    return
  end
  local event = (stop.index - 1) * 2 + (arrival and 1 or 0)
  saved[id] = { zero = observedAt - eventOffset(stop.route, event), seen = observedAt, event = event, timing = timingVersion, source = source }
  if source ~= "waypoint" then confirmed[id] = saved[id] end
  trace("Saved " .. id .. (arrival and " arrival" or " departure")
    .. (saved == sessionSightings and " (session only)" or ""))
  if Q.Get(shareKey) and comms then
    local topic, records = source == "waypoint" and fixTopic or reportTopic, {record(stop.route, saved[id])}
    local channel = comms.HomeGroupChannel()
    if channel then report(topic, records, channel, realmTag()) end
    report(topic, records, "GUILD")
  end
  if sync and not arrival and source ~= "waypoint" then sync.Send(stop, observedAt) end
  if api then api.Changed(stop) end
end

local timings, previousDeparture, arrivals = {}, {}, {}
local function adjustTiming(route)
  local zero = 0
  for _, stop in ipairs(route.stops) do
    stop.departure = zero
    stop.nextStop.arrival = zero + stop.trip
    zero = stop.nextStop.arrival + stop.nextStop.wait
  end
  route.stops[1].wait = route.loop - route.stops[1].arrival
  local function rebase(saved)
    local sighting = saved and saved[route.id]
    local offset = sighting and eventOffset(route, sighting.event)
    if offset then sighting.zero = sighting.seen - offset end
  end
  rebase(realmSightings())
  rebase(realmSightings(false, true))
end

local function measure(stop, kind, seconds)
  if not measurements then return end
  local route = stop.route
  local base = timings[stop]
  if not base then
    base = { trip = stop.trip, wait = stop.wait, loop = route.loop }
    timings[stop] = base
  end
  local learned = measurements.Agree(stop, kind, base[kind], seconds)
  if not learned then return end
  local delta = learned - (kind == "loop" and route.loop or stop[kind])
  if kind ~= "loop" then stop[kind] = learned end
  route.loop = route.loop + delta
  adjustTiming(route)
end

local function measureDeparture(stop, clock)
  local previous = previousDeparture[stop]
  if previous then measure(stop, "loop", clock - previous) end
  previousDeparture[stop] = clock
  if arrivals[stop] then
    measure(stop, "wait", clock - arrivals[stop])
    arrivals[stop] = nil
  end
end

local function timeText(left, approximate)
  local seconds = math.ceil(math.max(0, left))
  local time = ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
  return approximate and "~" .. time or time
end

local function countdownText(left, docked, approximate)
  local message = docked and N"Departs in %s" or N"Arrives in %s"
  return (L[message] or message):format(timeText(left, approximate))
end

local debugSources = {}
local function traceSource(stop, source)
  if debugLog and debugSources[stop] ~= source then
    debugSources[stop] = source
    trace(("Timer source %s stop %d: %s"):format(stop.route.id, stop.index, source))
  end
end
local function countdown(stop, saved, now, peers)
  local route = stop.route
  local sighting = saved and saved[route.id]
  local peer = peers and peers[route.id]
  local personal = fresh(sighting, now)
  if (not personal or confirmed[route.id] ~= sighting) and enhancer.TransportDockWatch then
    local left, docked, progress, stamp = enhancer.TransportDockWatch(stop)
    if left then
      traceSource(stop, stamp and "DockWatch" or "DockWatch without observation timestamp")
      return countdownText(left, docked, true), progress, left, docked
    end
  end
  if peerEnabled(peer) and fresh(peer, now)
      and (not personal or (confirmed[route.id] ~= sighting and peer.seen > sighting.seen)) then
    sighting = peer
  elseif not personal then traceSource(stop, "none"); return end
  traceSource(stop, sighting.source or "local observation")
  local phase = (now - sighting.zero) % route.loop
  local departure = stop.departure == 0 and route.loop or stop.departure
  local docked = phase >= stop.arrival and phase < departure
  local left = ((docked and departure or stop.arrival) - phase) % route.loop
  local duration = docked and stop.wait or (route.loop - stop.wait)
  return countdownText(left, docked, confirmed[route.id] ~= sighting), 1 - left / duration, left, docked
end

local function allowed(stop, faction)
  return stop.route.faction == "both" or stop.route.faction == faction
end

local function distance(pier, position)
  if pier[1] ~= position.instance then return math.huge end
  local y, x = pier[2] - position.y, pier[3] - position.x
  return math.sqrt(y * y + x * x)
end

local function position()
  if not UnitPosition then return end
  local y, x, z, instance = UnitPosition("player")
  if FLT.IsSecret(y, x, instance) then return end
  if type(y) == "number" and type(x) == "number" and type(instance) == "number" then
    return { y = y, x = x, z = not FLT.IsSecret(z) and type(z) == "number" and z or nil, instance = instance }
  end
end

local function departurePiers(at)
  local nearby, closest, first, second = {}, nil, math.huge, math.huge
  for _, stop in ipairs(stops) do
    local yards = distance(stop.pier, at)
    local tram = stop.route.track
    if yards <= 110 and (not tram or (math.abs(stop.pier[2] - at.y) <= 16 and yards <= 70)) then
      nearby[#nearby + 1] = { stop = stop, yards = yards }
      if yards < first then
        closest, first, second = stop, yards, first
      elseif yards < second then
        second = yards
      end
    end
  end
  if #nearby > 0 then return nearby, first <= 80 and second - first >= 20 and closest end
end

local previous, restSince, departure, ride
local waypointSamples, waypointTry = {}, nil
local function resetRide()
  previous, restSince, departure, ride = nil, nil, nil, nil
  waypointSamples, waypointTry = {}, nil
  if lifts then lifts.Sample(nil) end
end

local function matchRide(at, clock, now)
  local match = enhancer.MatchTransportWaypoints
  if not match or (ride and ride.certain) or departure then return end
  local last = waypointSamples[#waypointSamples]
  if last and clock - last.clock < 1 then return end
  while waypointSamples[1] and clock - waypointSamples[1].clock > 40 do table.remove(waypointSamples, 1) end
  waypointSamples[#waypointSamples + 1] = at
  if #waypointSamples < 5 or clock - waypointSamples[1].clock < 16
      or (waypointTry and clock - waypointTry < 3) then return end
  waypointTry = clock
  local path, epoch = match(waypointSamples)
  if not path then return end
  local stop = routesById[path.id].stops[path.stop]
  local elapsed = clock - epoch
  if elapsed < 0 or elapsed >= stop.trip then return end
  local stamp = now - elapsed
  ride = { certain = stop, origin = { clock = epoch }, lastPosition = at, lastMotion = clock,
    seen = stamp, partial = true, piers = { { stop = stop, yards = 0 } } }
  observe(stop, false, stamp, "waypoint")
  waypointSamples = {}
end

local function pauseRide(clock)
  previous, restSince = nil, nil
  if lifts then lifts.Sample(nil) end
  if departure and clock - departure.lastMotion > 1.5 then departure = nil end
  if ride then ride.lastMotion, ride.interrupted = clock, true end
end

local function finishPier(aboard)
  local last = aboard.lastPosition
  local elapsed = last.clock - aboard.origin.clock
  local best, first, second = nil, math.huge, math.huge
  for _, candidate in ipairs(aboard.piers) do
    local stop = candidate.stop
    local yards = distance(stop.nextStop.pier, last)
    if yards <= 250 and elapsed >= math.max(30, stop.trip * 0.55) and elapsed <= stop.trip + 60 then
      local score = candidate.yards + yards * 0.25 + math.abs(elapsed - stop.trip) * 0.5
      if score < first then
        best, first, second = stop, score, first
      elseif score < second then
        second = score
      end
    end
  end
  if second - first >= 15 then return best end
end

local function continueRide(aboard, at)
  if aboard.lastPosition.instance == at.instance then return true end
  if aboard.certain then return aboard.certain.nextStop.pier[1] == at.instance end
  local match, count = nil, 0
  for _, candidate in ipairs(aboard.piers) do
    if candidate.stop.nextStop.pier[1] == at.instance then
      match, count = candidate.stop, count + 1
    end
  end
  if count == 1 then
    aboard.certain = match
    observe(match, false, aboard.seen)
  end
  return count > 0
end

local function sample(at, clock, now, taxi)
  local vehicle = UnitInVehicle and UnitInVehicle("player")
  local falling, flying, swimming = IsFalling and IsFalling(), IsFlying and IsFlying(), IsSwimming and IsSwimming()
  local speed = GetUnitSpeed and GetUnitSpeed("player")
  if FLT.IsSecret(taxi, vehicle, falling, flying, swimming, speed) then
    traceState("Restricted movement data")
    pauseRide(clock)
    return
  end
  if taxi or vehicle or swimming or flying then
    traceState("Transport tracking interrupted", at)
    resetRide()
    return
  end
  if ride and clock - ride.origin.clock > 300 then
    trace("Ride timed out")
    resetRide()
  end
  if not at or falling or type(speed) ~= "number" or (InCombatLockdown and InCombatLockdown()) then
    if falling then waypointSamples = {} end
    traceState(not at and "Position unavailable" or "Movement sampling paused", at)
    pauseRide(clock)
    return
  end
  local last = previous
  at.clock, at.passive = clock, speed == 0
  if lifts and Q.Get(liftKey) then lifts.Sample(at, clock) end
  previous = at
  if ride and not continueRide(ride, at) then
    traceState("Unexpected map during ride", at, speed)
    ride = nil
  end
  if not last then
    restSince = at.passive and clock or nil
    return
  end

  local elapsed = clock - last.clock
  local yards = distance({ last.instance, last.y, last.x }, at)
  if not at.passive then waypointSamples = {} end
  if last.instance ~= at.instance or elapsed > 3 or yards >= 60 then
    traceState("Position jump or loading gap", at, speed)
    if ride and (last.instance ~= at.instance or elapsed > 3) then
      ride.lastMotion, ride.interrupted = clock, true
    else
      ride = nil
    end
    departure, restSince = nil, at.passive and clock or nil
    return
  end

  if departure then
    local origin = departure.origin
    if not at.passive or clock - departure.lastMotion > 1.5
        or (yards <= 0.25 and distance({ origin.instance, origin.y, origin.x }, at) < 2) then
      departure = nil
    end
  end
  if at.passive and last.passive and yards > 0.25 then
    if not ride and not departure and restSince and last.clock - restSince >= 3 then
      local piers, certain = departurePiers(last)
      if piers then
        departure = { origin = last, seen = now - elapsed, piers = piers, certain = certain, samples = 0 }
        traceState(certain and ("Departure candidate: " .. certain.route.id) or "Departure candidate: ambiguous pier", last, speed)
      else
        traceState("Carried outside a known pier", last, speed)
      end
    end
    if departure then
      departure.samples = departure.samples + 1
      departure.lastMotion = clock
      local origin = departure.origin
      if departure.samples >= 8 and clock - origin.clock >= 3.5
          and distance({ origin.instance, origin.y, origin.x }, at) >= 12 then
        ride, departure = departure, nil
        traceState(ride.certain and "Departure confirmed" or "Ride confirmed; waiting for destination", at, speed)
        if ride.certain then
          measureDeparture(ride.certain, ride.origin.clock)
          observe(ride.certain, false, ride.seen)
        end
      end
    end
    if ride then
      ride.lastPosition, ride.lastMotion = at, clock
      restSince = nil
    end
    matchRide(at, clock, now)
    if not departure and not ride and (not restSince or last.clock - restSince < 3) then
      traceState("Carried before standing still long enough", last, speed)
    end
    return
  end

  restSince = at.passive and (restSince or clock) or nil
  if not departure and not ride then
    traceState(at.passive and "Standing still" or "Player moving", at, speed)
  end
  if ride and clock - ride.lastMotion >= 2 then
    local stop = finishPier(ride)
    if stop then
      traceState("Matched arrival: " .. stop.route.id, at, speed)
      if stop ~= ride.certain then observe(stop, false, ride.seen) end
      if measurements and not ride.interrupted and not ride.partial and at.passive
          and distance(stop.nextStop.pier, ride.lastPosition) <= 35 then
        measure(stop, "trip", ride.lastPosition.clock - ride.origin.clock)
        arrivals[stop.nextStop] = ride.lastPosition.clock
        observe(stop.nextStop, true, now - (clock - ride.lastPosition.clock))
      end
      ride = nil
    elseif clock - ride.lastMotion > 20 then
      traceState("Ride ended without a matching arrival", at, speed)
      ride = nil
    end
  end
end

SLASH_ONEFORALL_ENHANCER_TRANSPORTDEBUG1 = "/ofatransportdebug"
SlashCmdList.ONEFORALL_ENHANCER_TRANSPORTDEBUG = function(message)
  local command = (message or ""):match("^%s*(%a*)"):lower()
  if command == "on" then
    debugLog, debugState, debugSources = {}, nil, {}
    trace(("Started (nearby=%s, map=%s, sharing=%s)"):format(
      tostring(Q.Get(nearbyKey)), tostring(Q.Get(mapKey)), tostring(Q.Get(shareKey))))
    print("OFA transport debug on. Use /ofatransportdebug show after the ride.")
  elseif command == "off" then
    debugLog, debugState = nil, nil
    print("OFA transport debug off.")
  elseif debugLog then
    for _, line in ipairs(debugLog) do print("OFA transport: " .. line) end
  else
    print("Start with /ofatransportdebug on before boarding.")
  end
end

local function arrivalCall(message)
  if FLT.IsSecret(message) or type(message) ~= "string" then return end
  message = message:lower()
  if not (message:find("skycutter", 1, true) and message:find("arrived", 1, true))
      or message:find("depart", 1, true) then return end
  local at = position()
  if not at then return end
  local unique, named, count, names = nil, nil, 0, 0
  for _, stop in ipairs(stops) do
    if stop.route.vehicle == "skycutter" and distance(stop.pier, at) <= range then
      unique, count = stop, count + 1
      local destination = data.PLACES[stop.nextStop.place]
      if message:find(destination.name:lower(), 1, true) or message:find(destination.zone:lower(), 1, true) then
        named, names = stop, names + 1
      end
    end
  end
  local stop = (names == 1 and named) or (count == 1 and unique)
  local now = GetServerTime()
  if stop and (not lastCall[stop] or now - lastCall[stop] >= 60) then
    lastCall[stop] = now
    observe(stop, true, now)
  end
end

local function destinationName(stop, showTrack)
  local name = data.PLACES[stop.nextStop.place].name
  name = FLT.PlaceText and FLT.PlaceText(name) or name
  local track = stop.route.track
  if track and showTrack then
    local key = N"Track %d"
    return name .. " · " .. (L[key] or key):format(track)
  end
  return name
end

local icons = { ship = "landmark_ship", tram = "landmark_tram", zeppelin = "landmark_zeppelin", skycutter = "landmark_zeppelin" }
local function showTransportRow(index, stop, message, progress)
  view.Row(index, UI.ASSET_ROOT .. icons[stop.route.vehicle], destinationName(stop, message ~= nil), message, progress)
end

local function preferTram(best, bestDocked, left, docked)
  if left == nil then return false end
  if best == nil or (docked and not bestDocked) then return true end
  return docked == bestDocked and left < best
end

local function refreshNearby(at, taxi, faction, saved, now, peers)
  local count = 0
  local missing = {}
  local aboard = ride and ride.certain
  if Q.Get(nearbyKey) and aboard then
    local elapsed = GetTime() - ride.origin.clock
    count = 1
    showTransportRow(count, aboard, countdownText(aboard.trip - elapsed, false, false), math.min(1, elapsed / aboard.trip))
  elseif Q.Get(nearbyKey) and at and not FLT.IsSecret(taxi) and not taxi then
    local tram, tramTime, tramProgress, tramLeft, tramDocked
    for _, stop in ipairs(stops) do
      if allowed(stop, faction) and distance(stop.pier, at) <= (stop.route.track and 110 or range) then
        local message, progress, left, docked = countdown(stop, saved, now, peers)
        if stop.route.track then
          if not tram or preferTram(tramLeft, tramDocked, left, docked) then
            tram, tramTime, tramProgress, tramLeft, tramDocked = stop, message, progress, left, docked
          end
        else
          if not message then missing[stop.route.wire] = true end
          if not clockTime then
            count = count + 1
            showTransportRow(count, stop, message, progress)
          end
        end
      end
    end
    if tram then
      count = count + 1
      if not tramTime then missing[tram.route.wire] = true end
      showTransportRow(count, tram, tramTime, tramProgress)
    end
  end
  if lifts and Q.Get(liftKey) and not FLT.IsSecret(taxi) and not taxi then
    local name, left, docked = lifts.AtLanding(at, GetTime())
    if name then
      count = count + 1
      view.Row(count, UI.ASSET_ROOT .. icons.tram, L[name] or name, left and countdownText(left, docked, true))
    end
  end
  view.Finish(count)
  return missing
end

-- Our stops behind a OneForAll landmark destination: same pier, and a route that reaches the destination's map.
local landmarkDest = { zeppelin = 4, tram = 4, ship = 5, air = 5 }
local dockStops = {}
local function serves(route, mapID)
  for _, stop in ipairs(route.stops) do if stop.pin[1] == mapID then return true end end
end
local function stopsFor(mapID, dest)
  local key = tostring(mapID) .. ":" .. tostring(dest)
  if dockStops[key] then return dockStops[key] end
  local found, landmarks = {}, FLT.MAP_LANDMARKS or {}
  local at = FLT.TRANSPORT_TIMES and FLT.TRANSPORT_TIMES.at and FLT.TRANSPORT_TIMES.at[key]
  for kind, first in pairs(landmarkDest) do
    for _, mark in ipairs(landmarks[kind] or {}) do
      for i = first, mark[1] == mapID and #mark or 0 do
        if mark[i] == dest then
          for _, stop in ipairs(stopsByMap[mapID] or {}) do
            if stop.pin[2] == mark[2] and stop.pin[3] == mark[3] and (not at or serves(stop.route, at.map)) then
              found[#found + 1] = stop
            end
          end
        end
      end
    end
  end
  dockStops[key] = found
  return found
end

-- OneForAll's clock estimate for one of our stops at this pin (never our own timer: that one already had no answer).
local function estimate(stop, entry, mapID)
  if not clockTime then return end
  for _, dest in ipairs(entry.dest or {}) do
    for _, candidate in ipairs(stopsFor(mapID, dest)) do
      if candidate == stop then
        local state, left = clockTime(mapID, dest)
        if left then return countdownText(left, state == "dock", true), left, state == "dock" end
      end
    end
  end
end

local LM = FLT.MapLandmarks
local function refreshMap(saved, now, peers)
  view.Map(function(entry, mapID)
    local mapStops = stopsByMap[mapID]
    if not mapStops then return end
    local lines = {}
    local tram, tramTime, tramLeft, tramDocked
    for _, stop in ipairs(mapStops) do
      local coords = stop.pin
      local kind = entry.kind
      local matches = (stop.route.vehicle == "ship" and (kind == "shipA" or kind == "shipH"))
        or (stop.route.track and kind == "tram")
        or ((stop.route.vehicle == "zeppelin" or stop.route.vehicle == "skycutter") and kind == "zeppelin")
      if matches and entry.x == coords[2] and entry.y == coords[3] then
        local message, _, left, docked = countdown(stop, saved, now, peers)
        if not message then message, left, docked = estimate(stop, entry, mapID) end
        message = message or L["No Timer Available"] or "No Timer Available"
        if stop.route.track then
          if not tram or preferTram(tramLeft, tramDocked, left, docked) then
            tram, tramTime, tramLeft, tramDocked = stop, message, left, docked
          end
        else
          lines[#lines + 1] = destinationName(stop) .. " · " .. message
        end
      end
    end
    if tram then lines[#lines + 1] = destinationName(tram, tramLeft ~= nil) .. " · " .. tramTime end
    if #lines > 0 then return table.concat(lines, "\n") end
  end, Q.Get(mapKey) and Q.Get("mapLandmarks"))
end

local ticker, nextRefresh
local lastRequest, requestPending
local retryRoutes, retryChannel, retryAt, retryIndex
local retryIntervals = { 5, 10, 15 }
local function retryMissing(missing, clock)
  local channel = next(missing) and comms and Q.Get(shareKey) and comms.HomeGroupChannel()
  local realm = channel and realmTag()
  if not realm then
    retryRoutes, retryChannel, retryAt = nil, nil, nil
    return
  end
  local wires = {}
  for _, route in ipairs(data.ROUTES) do
    if missing[route.wire] then wires[#wires + 1] = route.wire end
  end
  local routes = table.concat(wires)
  if not retryRoutes or routes:find("[^" .. retryRoutes .. "]") or retryChannel ~= channel then
    retryAt, retryIndex = clock, 1
  end
  retryRoutes, retryChannel = routes, channel
  if clock < retryAt then return end
  trace("Sync requested missing routes: " .. routes)
  sendTransport(groupRequestTopic, realm .. "\t" .. routes, channel)
  retryAt, retryIndex = clock + (retryIntervals[retryIndex] or 60), math.min(retryIndex + 1, 4)
end
local events = CreateFrame("Frame")
local function sharedSightings()
  if Q.Get(shareKey) or Q.Get(dockPeerKey) or Q.Get(discoverKey) then return realmSightings(false, true) end
end

function enhancer.TransportCountdown(mapID, dest)
  local saved, now, peers = realmSightings(), GetServerTime(), sharedSightings()
  local message, left, docked
  for _, stop in ipairs(stopsFor(mapID, dest)) do
    local text, _, stopLeft, stopDocked = countdown(stop, saved, now, peers)
    if preferTram(left, docked, stopLeft, stopDocked) then message, left, docked = text, stopLeft, stopDocked end
  end
  return message, left, docked
end

-- OneForAll's dock window and pin tooltips read FLT.TransportTime once a second; a fresh Enhancer timer wins over its clock
-- estimate. now = 0 is OneForAll's "is this a dock" check and always goes to the original.
if clockTime then
  function FLT.TransportTime(mapID, dest, now)
    if now == nil and mapID and dest and Q.Get(nearbyKey) then
      local _, left, docked = enhancer.TransportCountdown(mapID, dest)
      if left then return docked and "dock" or "away", left end
    end
    return clockTime(mapID, dest, now)
  end
end

local function tick()
  local clock, now, at = GetTime(), GetServerTime(), position()
  local faction, taxi = UnitFactionGroup("player"), UnitOnTaxi and UnitOnTaxi("player")
  if restartAt and now >= restartAt then
    invalidBefore, restartAt = restartAt, nil
    local realm, alias = realmKeys()
    if realm and type(OneForAllDB) == "table" then
      OneForAllDB.enhancerTransportRestarts = OneForAllDB.enhancerTransportRestarts or {}
      OneForAllDB.enhancerTransportRestarts[realm] = invalidBefore
      if alias then OneForAllDB.enhancerTransportRestarts[alias] = invalidBefore end
    end
    resetRide()
    confirmed, lastCall = {}, {}
    previousDeparture, arrivals = {}, {}
    if measurements then measurements.Reset() end
    if api then api.Emit("RESTART_UPDATED", { at = invalidBefore, expected = false }) end
  end
  sample(at, clock, now, taxi)
  if sync then sync.Tick() end
  if not nextRefresh or clock >= nextRefresh then
    nextRefresh = clock + 1
    readRestart()
    local saved, peers = realmSightings(), sharedSightings()
    local missing = refreshNearby(at, taxi, faction, saved, now, peers)
    retryMissing(missing, clock)
    refreshMap(saved, now, peers)
    if api then api.Update() end
  end
end

local function refreshNow()
  local now, faction, saved = GetServerTime(), UnitFactionGroup("player"), realmSightings()
  local peers = sharedSightings()
  refreshNearby(position(), UnitOnTaxi and UnitOnTaxi("player"), faction, saved, now, peers)
  refreshMap(saved, now, peers)
end

local replies, lastReply = {}, {}
local conflicts = {}
local function acceptPeer(stop, event, seen, sender, source)
  local now, route = GetServerTime(), stop.route
  if seen < invalidBefore or seen > now or now - seen > sightingAge then
    trace("Sync rejected expired or invalid sighting: " .. route.id)
    return
  end
  local offset = eventOffset(route, event)
  local localSightings, peers = realmSightings(), realmSightings(true, true)
  if not peers then return end
  local id = route.id
  local prior = peers[id]
  if peerEnabled(prior) and fresh(prior, now) and prior.source ~= "relayed-estimate" and prior.seen >= seen then return end
  local zero = seen - offset
  local own = localSightings and localSightings[id]
  if fresh(own, now) and confirmed[id] == own then
    local phase = (zero - own.zero) % route.loop
    if math.min(phase, route.loop - phase) > 5 then
      if source == "peer-waypoint" then return end
      local prior = conflicts[id]
      if not prior or now - prior.seen > 300 then
        conflicts[id] = { zero = zero, seen = seen, sender = sender }
        return
      end
      phase = (zero - prior.zero) % route.loop
      if sender == prior.sender or math.min(phase, route.loop - phase) > 5 then return end
      conflicts[id] = nil
      confirmed[id] = nil
    end
  end
  peers[id] = { zero = zero, seen = seen, event = event, timing = timingVersion, source = source }
  if api then api.Changed(stop) end
  return true
end

local function receive(payload, channel, sender, source)
  local realm, records = payload:match("^([^\t]+)\t([A-Z%d]+)$")
  if not realm or not sameRealm(realm) or #records % recordBytes ~= 0 then
    trace("Sync rejected report: realm or record format")
    return
  end
  readRestart()
  local now, accepted = GetServerTime(), false
  for i = 1, #records, recordBytes do
    local wire, event, seen = records:sub(i, i + recordBytes - 1):match("^(%u)(%d)(%d+)$")
    local route = routesByWire[wire]
    if route then
      event, seen = tonumber(event), tonumber(seen)
      local stop = route.stops[math.floor(event / 2) + 1]
      if stop and seen <= now and now - seen <= sightingAge then
        local pending = replies[channel]
        if pending then
          local heard = source == "peer-waypoint" and pending.estimated or pending.observed
          heard[wire] = math.max(heard[wire] or 0, seen)
        end
        if acceptPeer(stop, event, seen, sender, source or "peer") then accepted = true end
      end
    end
  end
  if accepted then refreshNow() end
end

local function receiveEstimates(payload, channel)
  if (channel ~= "PARTY" and channel ~= "RAID") or comms.HomeGroupChannel() ~= channel then return end
  local realm, timing, records = payload:match("^([^\t]+)\t(%d+)\t([A-Z%d]+)$")
  local width = 21
  if not realm or not sameRealm(realm) or tonumber(timing) ~= timingVersion or #records % width ~= 0 then
    trace("Sync rejected estimates: realm, timing or record format")
    return
  end
  readRestart()
  local now, accepted = GetServerTime(), false
  local saved, peers = realmSightings(), realmSightings(true, true)
  if not peers then return end
  for i = 1, #records, width do
    local wire, phase, stamp = records:sub(i, i + width - 1):match("^(%u)(%d%d%d%d%d%d%d%d%d%d)(%d+)$")
    local route, zero, seen = routesByWire[wire], tonumber(phase), tonumber(stamp)
    if route and zero <= now and now - zero <= route.loop + 60 then
      local estimate = { zero = zero, seen = seen, timing = timingVersion, source = "relayed-estimate" }
      local own, prior = saved and saved[route.id], peers[route.id]
      if fresh(estimate, now) and not fresh(own, now) and
          (not peerEnabled(prior) or not fresh(prior, now) or (prior.source == estimate.source and seen > prior.seen)) then
        peers[route.id], accepted = estimate, true
        trace("Sync accepted estimate: " .. route.id)
        if api then api.Changed(route.stops[1]) end
      else
        trace("Sync skipped estimate: older, expired or stronger timer for " .. route.id)
      end
    end
  end
  if accepted then refreshNow() end
end

local function relayEstimate(route, peer, now)
  if peerEnabled(peer) and fresh(peer, now) then return peer.zero, peer.seen end
  if not enhancer.TransportDockWatch then return end
  for _, stop in ipairs(route.stops) do
    local left, docked, _, seen = enhancer.TransportDockWatch(stop)
    if left and seen and seen >= invalidBefore and seen <= now and now - seen <= sightingAge then
      local offset = docked and stop.departure or stop.arrival
      return now + left - offset, seen
    end
  end
end

local groupReplies, lastGroupReply = {}, {}
local function replyToGroup(payload, channel)
  if channel ~= "PARTY" and channel ~= "RAID" then return end
  local realm, wires = payload:match("^([^\t]+)\t([A-Z]+)$")
  if not realm or not sameRealm(realm) or #wires > #data.ROUTES then
    trace("Sync rejected group request: realm or routes")
    return
  end
  local pending = groupReplies[channel] or {}
  for wire in wires:gmatch(".") do if routesByWire[wire] then pending[wire] = true end end
  if groupReplies[channel] or not next(pending) then return end
  groupReplies[channel] = pending
  local delay = lastGroupReply[channel] and 5 - (GetTime() - lastGroupReply[channel]) or 0
  C_Timer.After(math.max(delay, 1 + math.random() * 3), function()
    if groupReplies[channel] ~= pending then return end
    groupReplies[channel] = nil
    if not sameRealm(realm) or comms.HomeGroupChannel() ~= channel then return end
    lastGroupReply[channel] = GetTime()
    readRestart()
    local saved, peers, now = realmSightings(), sharedSightings(), GetServerTime()
    local observed, estimated, relayed = {}, {}, {}
    for _, route in ipairs(data.ROUTES) do
      if pending[route.wire] then
        local own = saved and saved[route.id]
        if fresh(own, now) then
          local records = own.source == "waypoint" and estimated or observed
          records[#records + 1] = record(route, own)
        else
          local zero, seen = relayEstimate(route, peers and peers[route.id], now)
          if zero then
            zero = zero + math.floor((now - zero) / route.loop) * route.loop
            relayed[#relayed + 1] = ("%s%010d%010d"):format(route.wire, math.floor(zero), math.floor(seen))
          end
        end
      end
    end
    local tag = realmTag()
    if not tag then return end
    report(reportTopic, observed, channel, tag)
    report(fixTopic, estimated, channel, tag)
    report(estimateTopic, relayed, channel, tag .. "\t" .. timingVersion)
    if #observed + #estimated + #relayed == 0 then trace("Sync reply has no eligible timer") end
  end)
end

local function reply(realm, channel)
  if not sameRealm(realm) then trace("Sync rejected request: realm"); return end
  if replies[channel] then return end
  local now = GetTime()
  local remaining = lastReply[channel] and math.max(0, 30 - (now - lastReply[channel])) or 0
  local pending = { observed = {}, estimated = {} }
  replies[channel] = pending
  C_Timer.After(remaining + 1 + math.random() * 3, function()
    if replies[channel] ~= pending then return end
    replies[channel] = nil
    if not sameRealm(realm) then return end
    lastReply[channel] = GetTime()
    local saved, nowServer = realmSightings(), GetServerTime()
    local observed, estimated = {}, {}
    for _, route in ipairs(data.ROUTES) do
      local sighting = saved and saved[route.id]
      if fresh(sighting, nowServer) then
        local heard, records = pending.observed[route.wire] or 0, observed
        if sighting.source == "waypoint" then
          heard, records = math.max(heard, pending.estimated[route.wire] or 0), estimated
        end
        if math.floor(sighting.seen) > heard then records[#records + 1] = record(route, sighting) end
      end
    end
    report(reportTopic, observed, channel, realm)
    report(fixTopic, estimated, channel, realm)
  end)
end

local function requestSightings()
  if not (comms and Q.Get(shareKey)) then return end
  local realm = realmKeys()
  if not realm then return end
  local remaining = lastRequest and (15 - (GetTime() - lastRequest)) or 0
  if remaining <= 0 then
    lastRequest = GetTime()
    if debugLog then trace("Sync requested snapshot on login or roster change") end
    local channel = comms.HomeGroupChannel()
    if channel then sendTransport(requestTopic, realm, channel) end
    sendTransport(requestTopic, realm, "GUILD")
  elseif not requestPending then
    requestPending = true
    C_Timer.After(remaining, function()
      requestPending = nil
      requestSightings()
    end)
  end
end

local function apply()
  local active = Q.Get(nearbyKey) or Q.Get(mapKey) or (lifts and Q.Get(liftKey)) or (comms and Q.Get(shareKey))
    or (sync and (Q.Get(dockPeerKey) or Q.Get(discoverKey))) or (api and Q.Get("provideDockWatchAPI"))
  if active and not ticker then
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("CHAT_MSG_MONSTER_SAY")
    events:RegisterEvent("CHAT_MSG_MONSTER_YELL")
    events:RegisterEvent("CHAT_MSG_MONSTER_EMOTE")
    if measurements then events:RegisterEvent("CHAT_MSG_SYSTEM") end
    ticker = C_Timer.NewTicker(0.5, function() FLT.SafeCall("TransportTimers", tick) end)
  elseif not active and ticker then
    ticker:Cancel()
    ticker, nextRefresh = nil, nil
    events:UnregisterAllEvents()
    resetRide()
  end
  refreshNow()
end

local sharing
local function applySharing()
  if not comms then return end
  local enabled = Q.Get(shareKey) and true or false
  if sharing == enabled then return end
  sharing = enabled
  comms.Listen(requestTopic, enabled and reply or nil)
  comms.Listen(groupRequestTopic, enabled and replyToGroup or nil)
  comms.Listen(estimateTopic, enabled and receiveEstimates or nil)
  comms.Listen(reportTopic, enabled and receive or nil)
  comms.Listen(fixTopic, enabled and function(payload, channel, sender)
    receive(payload, channel, sender, "peer-waypoint")
  end or nil)
  if enabled then
    events:RegisterEvent("PLAYER_GUILD_UPDATE")
    requestSightings()
  else
    events:UnregisterEvent("PLAYER_GUILD_UPDATE")
    replies, groupReplies = {}, {}
    retryRoutes, retryChannel, retryAt = nil, nil, nil
  end
end

events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, ...)
  if event == "PLAYER_LOGIN" then
    self:UnregisterEvent(event)
    readRestart()
    if api then
      api.Start(function(stop, now)
        local id = stop.route.id
        local saved, peers = realmSightings(), sharedSightings()
        local own, peer = saved and saved[id], peers and peers[id]
        local localFresh = fresh(own, now)
        if peerEnabled(peer) and fresh(peer, now) and (not localFresh or (confirmed[id] ~= own and peer.seen > own.seen)) then
          return { zero = peer.zero, seen = peer.seen, source = peer.source or "peer", approximate = true }
        end
        if localFresh then
          return { zero = own.zero, seen = own.seen, source = own.source or "local",
            approximate = confirmed[id] ~= own or own.source == "waypoint" }
        end
      end, function()
        local stop = ride and ride.certain
        if stop then return stop, math.max(0, stop.trip - (GetTime() - ride.origin.clock)) end
      end, function()
        local at, faction = position(), UnitFactionGroup("player")
        local nearby = {}
        if at then
          for _, stop in ipairs(stops) do
            if allowed(stop, faction) and distance(stop.pier, at) <= range then nearby[#nearby + 1] = stop end
          end
        end
        return { stops = nearby, faction = faction, instanceId = at and at.instance,
          flying = UnitOnTaxi and UnitOnTaxi("player") }
      end)
    end
    if sync then
      sync.Start(stops, function(stop, stamp, sender)
        local accepted = acceptPeer(stop, (stop.index - 1) * 2, stamp, sender, "dockwatch-peer")
        if accepted then refreshNow() end
        return accepted
      end, function(now)
        local saved, result = realmSightings(), {}
        for _, route in ipairs(data.ROUTES) do
          local sighting = saved and saved[route.id]
          if fresh(sighting, now) and sighting.source ~= "waypoint" and sighting.event and sighting.event % 2 == 0 then
            result[#result + 1] = { stop = route.stops[sighting.event / 2 + 1], stamp = sighting.seen }
          end
        end
        return result
      end)
      sync.Apply()
    end
    FLT.SafeCall("TransportTimers", apply)
    FLT.SafeCall("TransportTimers", applySharing)
  elseif event == "GROUP_ROSTER_UPDATE" then
    confirmed, lastCall = {}, {}
    resetRide()
    groupReplies = {}
    retryRoutes, retryChannel, retryAt = nil, nil, nil
    if lifts then lifts.Reset() end
    FLT.SafeCall("TransportTimers", refreshNow)
    requestSightings()
  elseif event == "PLAYER_GUILD_UPDATE" then
    requestSightings()
  elseif event == "CHAT_MSG_SYSTEM" then
    local message = ...
    if not FLT.IsSecret(message) then
      local delay = measurements.Restart(message)
      if delay ~= nil then
        restartAt = delay and GetServerTime() + delay or nil
        if api then api.Emit("RESTART_UPDATED", { at = restartAt, expected = restartAt ~= nil }) end
      end
    end
  else
    FLT.SafeCall("TransportTimers", arrivalCall, ...)
  end
end)
Q.On(nearbyKey, apply)
Q.On(mapKey, apply)
Q.On(liftKey, function()
  if lifts and not Q.Get(liftKey) then lifts.Reset() end
  apply()
end)
Q.On("useLiveDockWatchTimings", refreshNow)
if api then Q.On("provideDockWatchAPI", function() api.Publish(); apply() end) end
Q.On(dockPeerKey, function() if sync then sync.Apply() end; apply() end)
Q.On(discoverKey, function() if sync then sync.Apply() end; apply() end)
Q.On(shareKey, function()
  apply()
  applySharing()
end)
if LM and LM.Refresh then
  hooksecurefunc(LM, "Refresh", function()
    if Q.Get(mapKey) then FLT.SafeCall("TransportTimers", refreshMap, realmSightings(), GetServerTime(), sharedSightings()) end
  end)
end

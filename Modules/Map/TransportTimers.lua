local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local function N(s) return s end -- marks a text that is translated where it is shown

local data = enhancer.TransportData
local Q, L, UI = FLT.QoL, FLT.L, FLT.UI
local nearbyKey, mapKey = "nearbyTransportTimers", "mapTransportTimers"
local shareKey, comms = "shareTransportTimers", enhancer.PeerComms
local range, sightingAge = 180, 3 * 60 * 60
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
}
local routesByWire = {}

for _, route in ipairs(data.ROUTES) do
  route.wire = wireIDs[route.id]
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

local function realmIdentity()
  local name = GetRealmName and GetRealmName()
  if not FLT.IsSecret(name) and type(name) == "string" and name ~= "" then return name end
  local guid = UnitGUID and UnitGUID("player")
  if FLT.IsSecret(guid) or type(guid) ~= "string" then return end
  local id = guid:match("^Player%-(%d+)%-")
  if id then return "realm:" .. id end
end

local confirmed, lastCall, sessionSightings = {}, {}, {}
local function realmSightings(create, fromPeers)
  local realm = realmIdentity()
  if not realm or type(OneForAllDB) ~= "table" then
    if not fromPeers then return sessionSightings end
    return
  end
  local key = fromPeers and "enhancerTransportPeers" or "enhancerTransportTimers"
  local pending = not fromPeers and next(sessionSightings)
  if create or pending then
    OneForAllDB[key] = OneForAllDB[key] or {}
    local realms = OneForAllDB[key]
    realms[realm] = realms[realm] or {}
  end
  local realms = OneForAllDB[key]
  local saved = realms and realms[realm]
  if pending then
    for id, sighting in pairs(sessionSightings) do
      if not saved[id] or sighting.seen > saved[id].seen then saved[id] = sighting end
    end
    sessionSightings = {}
  end
  return saved
end

local function fresh(sighting, now)
  return sighting and type(sighting.seen) == "number" and type(sighting.zero) == "number"
    and now >= sighting.seen and now - sighting.seen <= sightingAge
end

local requestTopic, reportTopic = "TRQ1", "TRS1"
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

local function report(records, channel)
  local realm = realmIdentity()
  if realm and #records > 0 then comms.Send(reportTopic, realm .. "\t" .. table.concat(records), channel) end
end

local function observe(stop, arrival, observedAt)
  local saved = realmSightings(true)
  local id = stop.route.id
  if saved[id] and saved[id].seen >= observedAt then
    trace("Ignored older or duplicate sighting: " .. id)
    return
  end
  local event = (stop.index - 1) * 2 + (arrival and 1 or 0)
  saved[id] = { zero = observedAt - (arrival and stop.arrival or stop.departure), seen = observedAt, event = event }
  confirmed[id] = saved[id]
  trace("Saved " .. id .. (arrival and " arrival" or " departure")
    .. (saved == sessionSightings and " (session only)" or ""))
  if Q.Get(shareKey) and comms then report({record(stop.route, saved[id])}) end
end

local function countdown(stop, saved, now, peers)
  local route = stop.route
  local sighting = saved and saved[route.id]
  local peer = peers and peers[route.id]
  local personal = fresh(sighting, now)
  if fresh(peer, now) and (not personal or (confirmed[route.id] ~= sighting and peer.seen > sighting.seen)) then
    sighting = peer
  elseif not personal then return end
  local phase = (now - sighting.zero) % route.loop
  local departure = stop.departure == 0 and route.loop or stop.departure
  local docked = phase >= stop.arrival and phase < departure
  local left = ((docked and departure or stop.arrival) - phase) % route.loop
  local duration = docked and stop.wait or (route.loop - stop.wait)
  local seconds = math.ceil(left)
  local time = ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
  if confirmed[route.id] ~= sighting or route.estimated then time = "~" .. time end
  local message = docked and N"Departs in %s" or N"Arrives in %s"
  return (L[message] or message):format(time), 1 - left / duration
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
  local y, x, _, instance = UnitPosition("player")
  if FLT.IsSecret(y, x, instance) then return end
  if type(y) == "number" and type(x) == "number" and type(instance) == "number" then
    return { y = y, x = x, instance = instance }
  end
end

local function departurePiers(at)
  local nearby, closest, first, second = {}, nil, math.huge, math.huge
  for _, stop in ipairs(stops) do
    local yards = distance(stop.pier, at)
    if yards <= 110 then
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
local function resetRide()
  previous, restSince, departure, ride = nil, nil, nil, nil
end

local function pauseRide(clock)
  previous, restSince = nil, nil
  if departure and clock - departure.lastMotion > 1.5 then departure = nil end
  if ride then ride.lastMotion = clock end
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

local function canContinue(aboard, at)
  if aboard.lastPosition.instance == at.instance then return true end
  for _, candidate in ipairs(aboard.piers) do
    if candidate.stop.nextStop.pier[1] == at.instance then return true end
  end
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
  if taxi or vehicle or swimming then
    traceState(taxi and "On taxi" or (vehicle and "In vehicle" or "Swimming"), at)
    resetRide()
    return
  end
  if ride and clock - ride.origin.clock > 300 then
    trace("Ride timed out")
    resetRide()
  end
  if not at or falling or flying or type(speed) ~= "number" or (InCombatLockdown and InCombatLockdown()) then
    traceState(not at and "Position unavailable" or "Movement sampling paused", at)
    pauseRide(clock)
    return
  end
  local last = previous
  at.clock, at.passive = clock, speed == 0
  previous = at
  if ride and not canContinue(ride, at) then
    traceState("Unexpected map during ride", at, speed)
    ride = nil
  end
  if not last then
    restSince = at.passive and clock or nil
    return
  end

  local elapsed = clock - last.clock
  local yards = distance({ last.instance, last.y, last.x }, at)
  if last.instance ~= at.instance or elapsed > 3 or yards >= 60 then
    traceState("Position jump or loading gap", at, speed)
    if ride and (last.instance ~= at.instance or elapsed > 3) then
      ride.lastMotion = clock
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
        if ride.certain then observe(ride.certain, false, ride.seen) end
      end
    end
    if ride then
      ride.lastPosition, ride.lastMotion = at, clock
      restSince = nil
    end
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
    debugLog, debugState = {}, nil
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

local function destinationName(stop)
  local name = data.PLACES[stop.nextStop.place].name
  return FLT.PlaceText and FLT.PlaceText(name) or name
end

local panel, rows = nil, {}
local width, rowHeight = 290, 40
local function createRow(index)
  local row = CreateFrame("Frame", nil, panel)
  row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
  row:SetSize(width, rowHeight)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(22, 22)
  row.icon:SetPoint("LEFT", 8, 2)
  row.title = FLT.NewFS(row, nil, "OVERLAY", "GameFontNormal")
  row.title:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
  row.title:SetJustifyH("LEFT")
  row.title:SetWordWrap(false)
  row.time = FLT.NewFS(row, nil, "OVERLAY", "GameFontHighlightSmall")
  row.time:SetPoint("RIGHT", -8, 2)
  row.title:SetPoint("RIGHT", row.time, "LEFT", -6, 0)
  local track = row:CreateTexture(nil, "ARTWORK")
  track:SetPoint("BOTTOMLEFT", 8, 5)
  track:SetSize(width - 16, 3)
  track:SetColorTexture(0, 0, 0, 0.55)
  row.fill = row:CreateTexture(nil, "OVERLAY")
  row.fill:SetPoint("LEFT", track, "LEFT")
  row.fill:SetHeight(3)
  row.fill:SetColorTexture(1, 0.78, 0.25, 0.95)
  rows[index] = row
  return row
end

local function refreshNearby(at, taxi, faction, saved, now, peers)
  local count = 0
  if Q.Get(nearbyKey) and at and not FLT.IsSecret(taxi) and not taxi then
    for _, stop in ipairs(stops) do
      if allowed(stop, faction) and distance(stop.pier, at) <= range then
        if not panel then
          panel = CreateFrame("Frame", "OneForAllEnhancerTransportTimer", UIParent)
          panel:SetPoint("TOP", UIParent, "TOP", 0, -110)
          panel:SetFrameStrata("MEDIUM")
          panel:SetClampedToScreen(true)
          UI.FramedPanel(panel)
        end
        count = count + 1
        local row = rows[count] or createRow(count)
        local icon = stop.route.vehicle == "ship" and "landmark_ship" or "landmark_zeppelin"
        FLT.SetTex(row.icon, UI.ASSET_ROOT .. icon)
        local message, progress = countdown(stop, saved, now, peers)
        row.title:SetText(destinationName(stop))
        row.time:SetText(message or L["No Timer Available"] or "No Timer Available")
        row.fill:SetShown(progress ~= nil and progress > 0)
        if progress and progress > 0 then row.fill:SetWidth(progress * (width - 16)) end
        row:Show()
      end
    end
  end
  for i = count + 1, #rows do rows[i]:Hide() end
  if panel then
    if count > 0 then panel:SetSize(width, rowHeight * count) end
    panel:SetShown(count > 0)
  end
end

local LM = FLT.MapLandmarks
local labels = {}
local hookedMap
local function clearMap()
  for _, label in pairs(labels) do label:Hide() end
end

local function refreshMap(saved, now, peers)
  if not (Q.Get(mapKey) and Q.Get("mapLandmarks") and LM and LM._pool and WorldMapFrame
      and WorldMapFrame:IsShown()) then clearMap(); return end
  if not hookedMap then
    hookedMap = true
    WorldMapFrame:HookScript("OnHide", clearMap)
  end
  local mapStops = stopsByMap[WorldMapFrame:GetMapID()] or {}
  for _, pin in ipairs(LM._pool) do
    local entry, label = pin.entry, labels[pin]
    local lines = {}
    if type(entry) == "table" and (entry.kind == "shipA" or entry.kind == "shipH" or entry.kind == "zeppelin") and pin:IsShown() then
      for _, stop in ipairs(mapStops) do
        local coords = stop.pin
        local kind = entry.kind
        local matches = (stop.route.vehicle == "ship" and (kind == "shipA" or kind == "shipH"))
          or (stop.route.vehicle ~= "ship" and kind == "zeppelin")
        if matches and entry.x == coords[2] and entry.y == coords[3] then
          local message = countdown(stop, saved, now, peers) or L["No Timer Available"] or "No Timer Available"
          lines[#lines + 1] = destinationName(stop) .. " · " .. message
        end
      end
    end
    if #lines > 0 then
      if not label then
        label = FLT.NewFS(pin, nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("TOP", pin, "BOTTOM", 0, -1)
        label:SetJustifyH("CENTER")
        label:SetShadowOffset(1, -1)
        labels[pin] = label
      end
      label:SetText(table.concat(lines, "\n"))
      label:Show()
    elseif label then label:Hide() end
  end
end

local ticker, nextRefresh
local events = CreateFrame("Frame")
local function sharedSightings()
  if Q.Get(shareKey) then return realmSightings(false, true) end
end

local function tick()
  local clock, now, at = GetTime(), GetServerTime(), position()
  local faction, taxi = UnitFactionGroup("player"), UnitOnTaxi and UnitOnTaxi("player")
  sample(at, clock, now, taxi)
  if not nextRefresh or clock >= nextRefresh then
    nextRefresh = clock + 1
    local saved, peers = realmSightings(), sharedSightings()
    refreshNearby(at, taxi, faction, saved, now, peers)
    refreshMap(saved, now, peers)
  end
end

local function refreshNow()
  local now, faction, saved = GetServerTime(), UnitFactionGroup("player"), realmSightings()
  local peers = sharedSightings()
  refreshNearby(position(), UnitOnTaxi and UnitOnTaxi("player"), faction, saved, now, peers)
  refreshMap(saved, now, peers)
end

local replies, lastReply = {}, {}
local function receive(payload, channel)
  local realm, records = payload:match("^([^\t]+)\t([A-Z%d]+)$")
  if not realm or realm ~= realmIdentity() or not records or #records % recordBytes ~= 0 then return end
  local now, accepted = GetServerTime(), false
  for i = 1, #records, recordBytes do
    local wire, event, seen = records:sub(i, i + recordBytes - 1):match("^(%u)(%d)(%d+)$")
    local route = routesByWire[wire]
    if route then
      event, seen = tonumber(event), tonumber(seen)
      local stop = route.stops[math.floor(event / 2) + 1]
      if stop and seen <= now and now - seen <= sightingAge then
        local pending = replies[channel]
        if pending then pending[wire] = math.max(pending[wire] or 0, seen) end
        local peers = realmSightings(true, true)
        if peers and (not peers[route.id] or seen > peers[route.id].seen) then
          local offset = event % 2 == 1 and stop.arrival or stop.departure
          peers[route.id], accepted = { zero = seen - offset, seen = seen }, true
        end
      end
    end
  end
  if accepted then refreshNow() end
end

local function reply(realm, channel)
  if realm ~= realmIdentity() or replies[channel] then return end
  local now = GetTime()
  if lastReply[channel] and now - lastReply[channel] < 30 then return end
  local pending = {}
  replies[channel] = pending
  lastReply[channel] = now
  C_Timer.After(1 + math.random() * 3, function()
    if replies[channel] ~= pending then return end
    replies[channel] = nil
    local saved, nowServer, records = realmSightings(), GetServerTime(), {}
    for _, route in ipairs(data.ROUTES) do
      local sighting = saved and saved[route.id]
      if fresh(sighting, nowServer) and math.floor(sighting.seen) > (pending[route.wire] or 0) then
        records[#records + 1] = record(route, sighting)
      end
    end
    report(records, channel)
  end)
end

local lastRequest, requestPending
local function requestSightings()
  if not (comms and Q.Get(shareKey)) then return end
  local realm = realmIdentity()
  if not realm then return end
  local remaining = lastRequest and (15 - (GetTime() - lastRequest)) or 0
  if remaining <= 0 then
    lastRequest = GetTime()
    comms.Send(requestTopic, realm)
  elseif not requestPending then
    requestPending = true
    C_Timer.After(remaining, function()
      requestPending = nil
      requestSightings()
    end)
  end
end

local function apply()
  local active = Q.Get(nearbyKey) or Q.Get(mapKey) or (comms and Q.Get(shareKey))
  if active and not ticker then
    events:RegisterEvent("GROUP_ROSTER_UPDATE")
    events:RegisterEvent("CHAT_MSG_MONSTER_SAY")
    events:RegisterEvent("CHAT_MSG_MONSTER_YELL")
    events:RegisterEvent("CHAT_MSG_MONSTER_EMOTE")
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
  comms.Listen(reportTopic, enabled and receive or nil)
  if enabled then
    events:RegisterEvent("PLAYER_GUILD_UPDATE")
    requestSightings()
  else
    events:UnregisterEvent("PLAYER_GUILD_UPDATE")
    replies = {}
  end
end

events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, ...)
  if event == "PLAYER_LOGIN" then
    self:UnregisterEvent(event)
    FLT.SafeCall("TransportTimers", apply)
    FLT.SafeCall("TransportTimers", applySharing)
  elseif event == "GROUP_ROSTER_UPDATE" then
    confirmed, lastCall = {}, {}
    resetRide()
    FLT.SafeCall("TransportTimers", refreshNow)
    requestSightings()
  elseif event == "PLAYER_GUILD_UPDATE" then
    requestSightings()
  else
    FLT.SafeCall("TransportTimers", arrivalCall, ...)
  end
end)
Q.On(nearbyKey, apply)
Q.On(mapKey, apply)
Q.On(shareKey, function()
  apply()
  applySharing()
end)
if LM and LM.Refresh then
  hooksecurefunc(LM, "Refresh", function()
    if Q.Get(mapKey) then FLT.SafeCall("TransportTimers", refreshMap, realmSightings(), GetServerTime(), sharedSightings()) end
  end)
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
local data, mapping = enhancer.TransportData, enhancer.TransportDockWatchEndpoints
local Q = FLT and FLT.QoL
if not (Q and Q.Get and Q.On and data and mapping) then return end

local api, engine = {}, {}
enhancer.TransportAPI = engine
local key = "provideDockWatchAPI"
local routes, endpoints, directions, byPlace, aliases = {}, {}, {}, {}, {}
local schedule, currentRide, context
local listeners, pending = {}, {}
local events = {
  READY = true, ROUTE_UPDATED = true, DEPARTURE_SOON = true, DEPARTED = true,
  RIDE_STARTED = true, RIDE_ENDED = true, RESTART_UPDATED = true,
}
local features = { routes = true, departures = true, arrivals = true, currentRide = true, playerContext = true, callbacks = true }

local function copy(value)
  if type(value) ~= "table" then return value end
  local result = {}
  for k, v in pairs(value) do result[k] = copy(v) end
  return result
end

local placeAliases = {
  undercity = "tirisfal-glades", orgrimmar = "durotar", gromgol = "gromgol-base-camp",
  bootybay = "booty-bay", ruttheran = "ruttheran-village", theramore = "theramore-isle",
  skywatcher = "skywatcher-plateau", powderfuse = "powderfuse-port", steamwheedle = "steamwheedle-port",
  forgottencoast = "forgotten-coast", feathermoon = "feathermoon-stronghold",
}
local specialPlaces = {
  ["stormwind-mistsedge:a"] = "stormwind-harbor",
  ["stormwind-mistsedge:b"] = "mists-edge", ["mistsedge-rutheran:a"] = "mists-edge",
  ["baradin-longwash:a"] = "baradin-bay", ["baradin-longwash:b"] = "the-long-wash",
  ["westernstrand-longwash:a"] = "western-strand", ["westernstrand-longwash:b"] = "the-long-wash",
  ["westernstrand-baradin:a"] = "western-strand", ["westernstrand-baradin:b"] = "baradin-bay",
  ["baradin-theramore:a"] = "baradin-bay",
}
local function endpoint(id, stop)
  if endpoints[id] then return endpoints[id] end
  local routeId, side = id:match("^(.*):([ab])$")
  local place = specialPlaces[id] or placeAliases[stop.place] or stop.place
  local name = stop.pierName or data.PLACES[stop.place].name
  local p = stop.pier
  local result = { id = id, routeId = routeId, side = side, place = place, name = name,
    position = { instanceId = p[1], x = p[2], y = p[3] }, stable = true }
  endpoints[id] = result
  byPlace[place] = byPlace[place] or {}
  table.insert(byPlace[place], result)
  return result
end

local function build()
  for _, route in ipairs(data.ROUTES) do
    local ids = route.track and enhancer.TransportDockWatchTram or mapping[route.id]
    aliases[route.id] = {}
    for i, stop in ipairs(route.stops) do
      local id = ids[i]
      local from = endpoint(id, stop)
      local toId = from.routeId .. (from.side == "a" and ":b" or ":a")
      local to = endpoint(toId, stop.nextStop)
      local entry = routes[from.routeId]
      if not entry then
        entry = { id = from.routeId, stable = true, vehicle = route.vehicle == "skycutter" and "ship" or route.vehicle,
          faction = route.faction, endpoints = {}, directions = {} }
        routes[entry.id] = entry
      end
      entry.endpoints[from.side == "a" and 1 or 2] = from
      entry.endpoints[to.side == "a" and 1 or 2] = to
      local directionId = id .. to.side
      local direction = directions[directionId]
      if not direction then
        direction = { id = directionId, routeId = entry.id, from = id, to = toId, stops = {} }
        directions[directionId] = direction
        entry.directions[from.side == "a" and 1 or 2] = directionId
      end
      entry.directions[to.side == "a" and 1 or 2] = toId .. from.side
      direction.stops[#direction.stops + 1] = stop
      aliases[route.id][i] = directionId
      to.incomingDirectionId = directionId
    end
  end
  for _, route in pairs(routes) do
    route.name = route.endpoints[1].name .. " - " .. route.endpoints[2].name
    for _, id in ipairs(route.directions) do
      if not directions[id] then
        local side = id:sub(-2, -2) == "a" and 1 or 2
        directions[id] = { id = id, routeId = route.id, from = route.endpoints[side].id,
          to = route.endpoints[3 - side].id, stops = {} }
      end
    end
  end
end

local function timestamp(stop, arrival, now)
  local sighting = schedule(stop, now)
  if not sighting then return end
  local offset = arrival and stop.nextStop.arrival or stop.departure
  local at = now + ((sighting.zero + offset - now) % stop.route.loop)
  return at, sighting
end

local function nextEvent(direction, arrival, now)
  local at, picked, evidence
  for _, stop in ipairs(direction.stops) do
    local candidate, sighting = timestamp(stop, arrival, now)
    if candidate and (not at or candidate < at) then at, picked, evidence = candidate, stop, sighting end
  end
  local result = {
    state = at and "scheduled" or (#direction.stops > 0 and "learning" or "unavailable"),
    reason = not at and (#direction.stops > 0 and "departure_unknown" or "no_departure") or nil,
    approximate = evidence and evidence.approximate or false,
    ownConfirmed = evidence and not evidence.approximate or false,
    source = evidence and evidence.source, confirmedAt = evidence and evidence.seen,
    lane = picked and picked.route.track,
  }
  if arrival then
    result.endpointId, result.viaDirectionId = direction.to, direction.id
    result.arrivesAt, result.arrivesIn = at, at and at - now
    result.underway = at and at - now <= picked.trip or false
  else
    result.endpointId, result.directionId = direction.from, direction.id
    result.departsAt, result.departsIn = at, at and at - now
  end
  return result
end

local function describe(direction)
  local out = nextEvent(direction, false, api.Now())
  local stop = direction.stops[1]
  out.id, out.routeId, out.from, out.to = direction.id, direction.routeId, direction.from, direction.to
  out.departs, out.lanes = stop ~= nil, math.max(1, #direction.stops)
  if stop then
    out.trip, out.wait, out.period = stop.trip, stop.wait, stop.route.loop
    if out.departsAt then out.phase = out.departsAt % out.period end
  end
  return out
end

local function routeSnapshot(route)
  local out = copy(route)
  for i, id in ipairs(out.directions) do out.directions[i] = describe(directions[id]) end
  return out
end

local function sorted(items, transform)
  local keys, result = {}, {}
  for id in pairs(items) do keys[#keys + 1] = id end
  table.sort(keys)
  for i, id in ipairs(keys) do result[i] = transform(items[id]) end
  return result
end

local function validate(id, items)
  if not schedule then return nil, "not_ready" end
  if type(id) ~= "string" or id == "" then return nil, "bad_argument" end
  if not items[id] then return nil, "unknown_id" end
  return items[id]
end

function api.GetAPIVersion() return 1 end
function api.IsReady() return schedule ~= nil end
function api.Now() return GetServerTime() end
function api.HasFeature(name) return features[name] == true end
function api.GetRoutes()
  if not schedule then return nil, "not_ready" end
  return sorted(routes, routeSnapshot)
end
function api.GetRoute(id)
  local route, err = validate(id, routes)
  if route then return routeSnapshot(route) end
  return nil, err
end
function api.GetDocks(place)
  if not schedule then return nil, "not_ready" end
  if place ~= nil then
    if type(place) ~= "string" or place == "" then return nil, "bad_argument" end
    return copy(byPlace[place] or {})
  end
  return sorted(endpoints, copy)
end
function api.GetDirection(id)
  local direction, err = validate(id, directions)
  if direction then return describe(direction) end
  return nil, err
end
function api.GetRouteBetween(from, to)
  if not schedule then return nil, "not_ready" end
  if type(from) ~= "string" or from == "" or type(to) ~= "string" or to == "" then return nil, "bad_argument" end
  if not ((endpoints[from] or byPlace[from]) and (endpoints[to] or byPlace[to])) then return nil, "unknown_id" end
  local matching = {}
  for id, direction in pairs(directions) do
    if (direction.from == from or endpoints[direction.from].place == from)
        and (direction.to == to or endpoints[direction.to].place == to) then matching[id] = direction end
  end
  return sorted(matching, describe)
end
function api.GetNextDeparture(id)
  local direction, err = validate(id, directions)
  if direction then return nextEvent(direction, false, api.Now()) end
  return nil, err
end
function api.GetDepartures(id, count)
  local direction, err = validate(id, directions)
  if not direction then return nil, err end
  count = count or 3
  if type(count) ~= "number" or count % 1 ~= 0 or count < 1 or count > 10 then return nil, "bad_argument" end
  local now, result = api.Now(), {}
  local cursor = now
  for i = 1, count do
    local entry = nextEvent(direction, false, cursor)
    if not entry.departsAt then
      if i == 1 then result[1] = entry end
      break
    end
    entry.departsIn = entry.departsAt - now
    result[i], cursor = entry, entry.departsAt + 0.001
  end
  return result
end
function api.GetNextArrival(id)
  local endpointInfo, err = validate(id, endpoints)
  if not endpointInfo then return nil, err end
  local incoming = directions[endpointInfo.incomingDirectionId]
  if incoming then return nextEvent(incoming, true, api.Now()) end
  -- The incoming leg of a three-stop circuit has a different endpoint ID.
  for _, candidate in ipairs(byPlace[endpointInfo.place]) do
    incoming = directions[candidate.incomingDirectionId]
    if incoming then
      local result = nextEvent(incoming, true, api.Now())
      result.endpointId = id
      return result
    end
  end
  return { endpointId = id, state = "unavailable", reason = "trip_unknown", approximate = false, ownConfirmed = false, underway = false }
end
function api.GetCurrentRide()
  if not schedule then return nil, "not_ready" end
  if not currentRide then return end
  local stop, left = currentRide()
  if not stop then return end
  local dir = directions[aliases[stop.route.id][stop.index]]
  return { routeId = dir.routeId, directionId = dir.id, from = dir.from, to = dir.to,
    arrivesAt = api.Now() + left, arrivesIn = left, lane = stop.route.track }
end
function api.GetCurrentFlight()
  if not schedule then return nil, "not_ready" end
  return nil, "unsupported"
end
function api.GetPlayerContext()
  if not schedule then return nil, "not_ready" end
  local result = context and context() or {}
  local at = {}
  for _, stop in ipairs(result.stops or {}) do
    local dir = directions[aliases[stop.route.id][stop.index]]
    at[#at + 1] = dir.from
  end
  table.sort(at)
  return { atEndpoints = at, riding = api.GetCurrentRide() ~= nil, flying = result.flying == true,
    faction = result.faction, locale = GetLocale and GetLocale(), instanceId = result.instanceId }
end

function api.RegisterCallback(owner, event, fn)
  if not schedule then return nil, "not_ready" end
  if owner == nil or not events[event] or type(fn) ~= "function" then return nil, "bad_argument" end
  listeners[event] = listeners[event] or {}
  listeners[event][owner] = fn
  if event == "READY" then
    pending[#pending + 1] = { event, { apiVersion = 1 }, owner }
    if C_Timer and C_Timer.After then C_Timer.After(0, engine.Update) end
  end
  return true
end
function api.UnregisterCallback(owner, event)
  if owner == nil or not events[event] then return nil, "bad_argument" end
  if listeners[event] then listeners[event][owner] = nil end
  return true
end
function api.UnregisterAll(owner)
  if owner == nil then return nil, "bad_argument" end
  for _, group in pairs(listeners) do group[owner] = nil end
  return true
end

function engine.Emit(event, payload)
  if listeners[event] and next(listeners[event]) then pending[#pending + 1] = { event, payload } end
end
local lastRide, lastDeparture, soon = nil, {}, {}
function engine.Update()
  if not schedule then return end
  if listeners.RIDE_STARTED or listeners.RIDE_ENDED then
    local ride = api.GetCurrentRide()
    if lastRide and (not ride or lastRide.directionId ~= ride.directionId) then engine.Emit("RIDE_ENDED", lastRide) end
    if ride and (not lastRide or lastRide.directionId ~= ride.directionId) then engine.Emit("RIDE_STARTED", ride) end
    lastRide = ride
  end
  if listeners.DEPARTURE_SOON or listeners.DEPARTED then
    local now = api.Now()
    for id, dir in pairs(directions) do
      local result = nextEvent(dir, false, now)
      local previous = lastDeparture[id]
      if previous and previous.departsAt < now and now - previous.departsAt <= 2 then engine.Emit("DEPARTED", previous) end
      if result.departsIn and result.departsIn <= 15 and soon[id] ~= result.departsAt then
        soon[id] = result.departsAt
        engine.Emit("DEPARTURE_SOON", result)
      end
      lastDeparture[id] = result.departsAt and result or nil
    end
  end
  local queue = pending
  pending = {}
  for _, item in ipairs(queue) do
    local event, payload, target = item[1], item[2], item[3]
    for owner, fn in pairs(listeners[event] or {}) do
      if target == nil or target == owner then pcall(fn, event, copy(payload)) end
    end
  end
end
function engine.Changed(stop)
  local dir = directions[aliases[stop.route.id][stop.index]]
  if listeners.ROUTE_UPDATED then
    engine.Emit("ROUTE_UPDATED", { routeId = dir.routeId, change = "changed", route = api.GetRoute(dir.routeId) })
  end
end
function engine.Start(read, ride, playerContext)
  if schedule then return end
  build()
  schedule, currentRide, context = read, ride, playerContext
end

local function publish()
  local provider = rawget(_G, "DockWatchAPI")
  if Q.Get(key) ~= false then
    if provider == nil then _G.DockWatchAPI = api end
  elseif provider == api then
    _G.DockWatchAPI = nil
  end
end
_G.OneForAllEnhancerTransportAPI = api
Q.On(key, publish)
publish()
engine.Publish = publish

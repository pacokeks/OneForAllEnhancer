local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.QoL.Get and FLT.IsSecret) then return end

local endpoints = {
  ["tirisfal-durotar"] = { "tirisfal-durotar:a", "tirisfal-durotar:b" },
  ["gromgol-durotar"] = { "gromgol-durotar:a", "gromgol-durotar:b" },
  ["gromgol-tirisfal"] = { "gromgol-tirisfal:a", "gromgol-tirisfal:b" },
  ["bootybay-ratchet"] = { "bootybay-ratchet:a", "bootybay-ratchet:b" },
  ["stormwind-auberdine"] = { "stormwind-mistsedge:a", "stormwind-mistsedge:b" },
  ["auberdine-ruttheran"] = { "mistsedge-rutheran:a", "mistsedge-rutheran:b" },
  ["auberdine-menethil-southshore"] = { "baradin-longwash:b", "westernstrand-baradin:b", "westernstrand-longwash:a" },
  ["menethil-theramore"] = { "baradin-theramore:a", "baradin-theramore:b" },
  ["dalaran-valanaar"] = { "dalaran-valanaar:a", "dalaran-valanaar:b" },
  ["valanaar-skywatcher"] = { "valanaar-skywatcher:a", "valanaar-skywatcher:b" },
  ["powderfuse-steamwheedle"] = { "powderfuse-steamwheedle:a", "powderfuse-steamwheedle:b" },
  ["feralas-feathermoon"] = { "forgottencoast-feathermoon:a", "forgottencoast-feathermoon:b" },
}
local tram = { "deeprun-tram:a", "deeprun-tram:b" }
enhancer.TransportDockWatchEndpoints = endpoints
enhancer.TransportDockWatchTram = tram

local function call(fn, ...)
  if type(fn) ~= "function" then return end
  local ok, value = pcall(fn, ...)
  if ok and not FLT.IsSecret(value) then return value end
end

local function seconds(result, field, limit)
  local value = type(result) == "table" and result[field]
  if not FLT.IsSecret(value) and type(value) == "number" and value >= 0 and value <= limit then
    return value
  end
end

function enhancer.TransportDockWatch(stop)
  if not FLT.QoL.Get("useLiveDockWatchTimings") then return end
  local api = rawget(_G, "DockWatchAPI")
  if api == rawget(_G, "OneForAllEnhancerTransportAPI") then return end
  if type(api) ~= "table" or call(api.GetAPIVersion) ~= 1 or call(api.IsReady) ~= true then return end
  local track = stop.route.track
  local route = track and tram or endpoints[stop.route.id]
  if not route then return end
  local endpoint = route[stop.index]
  local direction = endpoint .. (endpoint:sub(-1) == "a" and "b" or "a")
  local departure = call(api.GetNextDeparture, direction)
  local arrival = call(api.GetNextArrival, endpoint)
  local dep = seconds(departure, "departsIn", stop.route.loop)
  local arr = seconds(arrival, "arrivesIn", stop.route.loop)
  if not (dep and arr) or FLT.IsSecret(departure.state, arrival.state)
      or departure.state ~= "scheduled" or (arrival.state and arrival.state ~= "scheduled") then return end
  local docked = dep <= arr
  local event = docked and departure or arrival
  if track and (FLT.IsSecret(event.lane) or event.lane ~= track) then return end
  local left = docked and dep or arr
  local duration = docked and stop.wait or (stop.route.loop - stop.wait)
  local stamp = event.confirmedAt
  if FLT.IsSecret(stamp) or type(stamp) ~= "number" then stamp = nil end
  return left, docked, math.max(0, 1 - left / duration), stamp
end

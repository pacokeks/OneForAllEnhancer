local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end

local measurements = {}
enhancer.TransportMeasurements = measurements
local trials = {}

function measurements.Agree(key, kind, shipped, seconds)
  if seconds <= 0 or math.abs(seconds - shipped) > math.min(20, shipped * 0.2) then return end
  local series = trials[key] or {}
  trials[key] = series
  local previous = series[kind]
  series[kind] = seconds
  if previous and math.abs(previous - seconds) <= 2 then return (previous + seconds) / 2 end
end

function measurements.Restart(message)
  if type(message) ~= "string" then return end
  message = message:lower()
  if not (message:find("shutdown", 1, true) or message:find("restart", 1, true)) then return end
  if message:find("cancel", 1, true) then return false end
  local minutes, seconds = message:match("(%d+):(%d%d)")
  if minutes and tonumber(seconds) < 60 then return tonumber(minutes) * 60 + tonumber(seconds) end
  local count = message:match("(%d+)%s+second")
  if count then return tonumber(count) end
  count = message:match("(%d+)%s+minute")
  if count then return tonumber(count) * 60 end
end

function measurements.Reset()
  trials = {}
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
local tracks = enhancer.LiftTimings
if not (FLT and tracks) then return end

local function N(s) return s end
local names = {
  thunderBluffWest = N"Thunder Bluff, west lift",
  thunderBluffNorth = N"Thunder Bluff, north lift",
  undercityWest = N"Undercity, west lift",
  undercityEast = N"Undercity, east lift",
  undercitySouth = N"Undercity, south lift",
  greatLift = N"Great Lift",
  freewind = N"Freewind Post lift",
  gnomeregan = N"Gnomeregan lift",
  searingGorgeWest = N"Searing Gorge, west scaffold lift",
  searingGorgeEast = N"Searing Gorge, east scaffold lift",
}

local lifts = {}
enhancer.TransportLifts = lifts
local sightings, nearbyTrack, samples = {}, nil, {}
local samplePeriod, maxAge = 0.1, 600

local function distanceSquared(track, at)
  if track[1] ~= at.instance then return math.huge end
  local dy, dx = track[2] - at.y, track[3] - at.x
  return dy * dy + dx * dx
end

local function prepare(track)
  if track.heights then return end
  track.heights, track.landings = {}, {}
  local frames, index = track.frames, 1
  for step = 0, math.ceil(track.loop / samplePeriod) do
    local time = math.min(step * samplePeriod, track.loop)
    while frames[index + 1] and frames[index + 1][1] <= time do index = index + 1 end
    local frame, nextFrame = frames[index], frames[index + 1]
    local height = frame[3]
    if nextFrame and time > frame[2] then
      height = height + (nextFrame[3] - height) * (time - frame[2]) / (nextFrame[1] - frame[2])
    end
    track.heights[step + 1] = height
  end
  local first, last = frames[1], frames[#frames]
  local wraps = last[2] == track.loop and last[2] > last[1] and math.abs(last[3] - first[3]) < 0.5
  for i, frame in ipairs(frames) do
    local start, finish, height = frame[1], frame[2], frame[3]
    if wraps and i == 1 then start = last[1] - track.loop end
    if not (wraps and i == #frames) and finish - start >= 2 then
      track.landings[#track.landings + 1] = { start, finish, height }
    end
  end
end

local function heightAt(track, phase)
  return track.heights[math.floor((phase % track.loop) / samplePeriod + 0.5) + 1]
end

local function fit(track, clock)
  local matches, best, bestPhase = {}, math.huge
  local latest = samples[#samples]
  for index, height in ipairs(track.heights) do
    local phase = (index - 1) * samplePeriod
    local offset = latest.z - height
    if phase < track.loop and math.abs(offset) <= 4 then
      local errorSquared = 0
      for i = 1, #samples - 1 do
        local sample = samples[i]
        local error = sample.z - heightAt(track, phase - (clock - sample.clock)) - offset
        errorSquared = errorSquared + error * error
      end
      matches[#matches + 1] = { phase, errorSquared }
      if errorSquared < best then best, bestPhase = errorSquared, phase end
    end
  end
  if best > 4 * (#samples - 1) then return end
  for _, match in ipairs(matches) do
    local gap = (match[1] - bestPhase) % track.loop
    if math.min(gap, track.loop - gap) > 1.5 and match[2] <= best + 8 then return end
  end
  return clock - bestPhase
end

function lifts.Sample(at, clock)
  local track, limit = nil, 12 * 12
  if at and at.passive and at.z then
    for _, candidate in ipairs(tracks) do
      local distance = distanceSquared(candidate, at)
      if distance < limit then track, limit = candidate, distance end
    end
  end
  local last = samples[#samples]
  if track ~= nearbyTrack or (last and (clock - last.clock > 1.1 or clock <= last.clock
      or (at.y - last.y)^2 + (at.x - last.x)^2 > 2.25)) then
    samples, nearbyTrack, last = {}, track, nil
  end
  if not track then return end
  samples[#samples + 1] = { y = at.y, x = at.x, z = at.z, clock = clock }
  if #samples > 9 then table.remove(samples, 1) end
  if #samples < 5 or clock - samples[1].clock < 2 or math.abs(at.z - samples[1].z) < 6
      or math.abs(at.z - last.z) < 0.25 then return end
  prepare(track)
  local zero = fit(track, clock)
  if zero then sightings[track] = { zero = zero, clock = clock } end
end

local function landingTimer(track, clock, height)
  local sighting = sightings[track]
  if not sighting or clock - sighting.clock > maxAge then return end
  local phase = (clock - sighting.zero) % track.loop
  local best
  for _, landing in ipairs(track.landings) do
    local start, finish, z = landing[1], landing[2], landing[3]
    if math.abs(z - height) <= 5 then
      local since = (phase - start) % track.loop
      if since < finish - start then return finish - start - since, true end
      local left = (start - phase) % track.loop
      if not best or left < best then best = left end
    end
  end
  return best, false
end

function lifts.AtLanding(at, clock)
  if not (at and at.z) then return end
  local name, best, boarding, closest = nil, nil, nil, 26 * 26
  for _, track in ipairs(tracks) do
    local distance = distanceSquared(track, at)
    if distance <= 26 * 26 then
      prepare(track)
      for _, landing in ipairs(track.landings) do
        if math.abs(landing[3] - at.z) <= 5 and distance <= closest then
          name, closest = names[track.site], distance
          break
        end
      end
    end
  end
  if not name then return end
  for _, track in ipairs(tracks) do
    if names[track.site] == name and distanceSquared(track, at) <= 26 * 26 then
      local left, docked = landingTimer(track, clock, at.z)
      if left and (not best or (docked and not boarding) or (docked == boarding and left < best)) then
        best, boarding = left, docked
      end
    end
  end
  return name, best, boarding
end

function lifts.Reset()
  sightings, nearbyTrack, samples = {}, nil, {}
end

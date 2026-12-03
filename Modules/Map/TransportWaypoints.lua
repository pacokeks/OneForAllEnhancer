local _, enhancer = ...
local FLT = enhancer.OneForAll
local paths = enhancer.TransportWaypoints
if not (FLT and paths) then return end

local function epochs(path, sample)
  local matches = {}
  for i = 2, #path.points do
    local a, b = path.points[i - 1], path.points[i]
    if a[2] == sample.instance and b[2] == sample.instance then
      local dy, dx, duration = b[3] - a[3], b[4] - a[4], b[1] - a[1]
      local length = dy * dy + dx * dx
      if duration > 0 and length >= 100 * duration * duration
          and (length <= 1000000 or length <= 10000 * duration * duration) then
        local f = ((sample.y - a[3]) * dy + (sample.x - a[4]) * dx) / length
        if f >= -0.05 and f <= 1.05 then
          f = math.max(0, math.min(1, f))
          if (sample.y - a[3] - f * dy)^2 + (sample.x - a[4] - f * dx)^2 <= 625 then
            matches[#matches + 1] = sample.clock - a[1] - f * duration
          end
        end
      end
    end
  end
  return matches
end

function enhancer.MatchTransportWaypoints(samples)
  if #samples < 5 or samples[#samples].clock - samples[1].clock < 16 then return end
  local result, departure
  for _, path in ipairs(paths) do
    local candidates = epochs(path, samples[#samples])
    if #candidates > 0 then
      local evidence = {}
      for i = 1, #samples - 1 do evidence[i] = epochs(path, samples[i]) end
      for _, anchor in ipairs(candidates) do
        local count, first, total = 1, samples[#samples].clock, anchor
        local low, high = anchor, anchor
        for i, list in ipairs(evidence) do
          local best
          for _, epoch in ipairs(list) do
            if math.max(high, epoch) - math.min(low, epoch) <= 1
                and (not best or math.abs(epoch - anchor) < math.abs(best - anchor)) then best = epoch end
          end
          if best then
            low, high = math.min(low, best), math.max(high, best)
            count, first, total = count + 1, math.min(first, samples[i].clock), total + best
          end
        end
        if count >= 5 and samples[#samples].clock - first >= 16 then
          local estimate = total / count
          if result and (result ~= path or math.abs(departure - estimate) > 1) then return end
          result, departure = path, estimate
        end
      end
    end
  end
  return result, departure
end

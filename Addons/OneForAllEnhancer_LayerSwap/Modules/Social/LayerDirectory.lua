local _, enhancer = ...
local FLT, S = enhancer.OneForAll, enhancer.LayerSwap
if not (FLT and S) then return end
local L = FLT.L

-- Host replies never add a layer; they only count on a layer you know in this zone.
local rows, hosts = {}, {}
function S.ClearDirectory()
  hosts, S.target = {}, nil
end

local function find(key)
  for _, row in ipairs(rows) do
    if row.key == key and row.zone == S.zone then return row end
  end
end

-- Derive the letters from the key so visit order cannot change them.
local function layerLabel(key, order)
  local n, letters = tonumber(key), ""
  if n == 0 then letters = "A" end
  while n > 0 do
    n = n - 1
    letters = string.char(65 + n % 26) .. letters
    n = math.floor(n / 26)
  end
  return L["Layer %s"]:format(order .. " (" .. letters .. " / " .. key .. ")")
end

function S.Remember(id, own)
  local key = S.Key(id)
  if not key or not S.zone then return end
  local row = find(key)
  if row then
    if own then row.id = id end
    return row
  end
  if not own then return end
  local order = #rows + 1
  row = { key = key, id = id, zone = S.zone, label = layerLabel(key, order) }
  rows[order] = row
  return row
end

function S.Record(name, id, mark)
  local key = S.Key(id)
  hosts[name] = mark == "h" and key and { key = key, zone = S.zone, at = GetTime() } or nil
end

function S.Rows()
  local list, here = {}, S.Key(S.current)
  for _, row in ipairs(rows) do
    if row.zone == S.zone then
      row.here, row.count = row.key == here, 0
      list[#list + 1] = row
    end
  end
  for name, host in pairs(hosts) do
    local row = host.zone == S.zone and find(host.key)
    if GetTime() - host.at > 60 then hosts[name] = nil
    elseif row then row.count = row.count + 1 end
  end
  return list
end

function S.Label()
  local row = S.Remember(S.current, true)
  return row and row.label or L["Unknown layer"]
end

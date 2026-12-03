local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end

local function nodeName(i) local n = TaxiNodeName and TaxiNodeName(i); return type(n) == "string" and n or nil end

-- Record the character's taxi statuses while the taxi map is open.
local function recordTaxiStatus()
  if not (OneForAllCharDB and NumTaxiNodes and TaxiNodeGetType) then return end
  local status = OneForAllCharDB.flightMasterStatus or {}
  OneForAllCharDB.flightMasterStatus = status
  for i = 1, NumTaxiNodes() do
    local name, kind = nodeName(i), TaxiNodeGetType(i)
    if name and not (issecretvalue and (issecretvalue(name) or issecretvalue(kind))) and name ~= "" then
      if kind == "CURRENT" or kind == "REACHABLE" then
        status[name:lower()] = true
      elseif kind == "NONE" or kind == "DISTANT" then
        status[name:lower()] = false
      end
    end
  end
  if FLT.MapLandmarks then FLT.MapLandmarks.Refresh() end
end

function FLT.FlightMasterStatus(mapID, x, y)
  local status = OneForAllCharDB and OneForAllCharDB.flightMasterStatus
  if not (status and C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return end
  local ok, nodes = pcall(C_TaxiMap.GetTaxiNodesForMap, mapID)
  if not ok or type(nodes) ~= "table" then return end
  local faction = UnitFactionGroup("player")
  local name
  -- shortcut: landmarks lack taxi IDs, use a unique nearby match until their data includes IDs.
  for _, node in ipairs(nodes) do
    local pos = node.position
    if pos and type(node.name) == "string" and node.name:sub(1, 2):lower() ~= "zz"
        and (node.faction ~= 1 or faction == "Horde") and (node.faction ~= 2 or faction == "Alliance") then
      local nx, ny = pos.x, pos.y
      if (nx == nil or ny == nil) and pos.GetXY then nx, ny = pos:GetXY() end
      if nx and ny and (nx * 100 - x)^2 + (ny * 100 - y)^2 <= 4 then
        local key = node.name:lower()
        if name and name ~= key then return end
        name = key
      end
    end
  end
  if name then return status[name] end
end

local taxiMapOpen
local ev = CreateFrame("Frame")
for _, e in ipairs({ "TAXIMAP_OPENED", "TAXIMAP_CLOSED", "TAXI_NODE_STATUS_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event)
  FLT.SafeCall("OneForAllEnhancer.Flights", function()
    if event == "TAXIMAP_OPENED" then
      taxiMapOpen = true
      recordTaxiStatus()
    elseif event == "TAXIMAP_CLOSED" then
      taxiMapOpen = false
    elseif event == "TAXI_NODE_STATUS_CHANGED" then
      if taxiMapOpen then recordTaxiStatus() end
    end
  end)
end)

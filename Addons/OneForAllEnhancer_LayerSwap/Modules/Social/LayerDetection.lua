-- Layer detection: reads the current layer and creates the shared enhancer.LayerSwap table.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.L and C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo
  and C_ChatInfo and C_ChatInfo.SendAddonMessage and C_ChatInfo.RegisterAddonMessagePrefix
  and C_Timer and C_Timer.After and CreateFrame and UnitGUID and IsInGroup and IsInInstance) then return end
local S = { secret = issecretvalue or function() return false end }
enhancer.LayerSwap = S

function S.Zone()
  if IsInInstance() then return end
  local id = C_Map.GetBestMapForUnit("player")
  for i = 1, 6 do
    if S.secret(id) or type(id) ~= "number" or id <= 0 then return end
    local info = C_Map.GetMapInfo(id)
    if not info or S.secret(info.mapType) then return end
    if info.mapType == 3 then return id, info.name end
    id = info.parentMapID
  end
end

-- Forever uses the server field for routing. The second field alone can change inside a zone.
function S.Key(id)
  return type(id) == "string" and id:match("^(%d+)%-%d+$") or nil
end

local previous, expires
function S.ResetReading(transfer)
  previous = transfer and (S.current or previous) or nil
  if not transfer then S.swaps = 0 end
  expires = GetTime() + 6
  S.current = nil
end

function S.Observe(unit, guid)
  if not S.zone or S.current then return end
  if unit then
    local ok, value = pcall(UnitGUID, unit)
    if not ok then return end
    guid = value
  end
  if S.secret(guid) or type(guid) ~= "string" then return end
  local kind, server, uid = guid:match("^(%a+)%-[^%-]+%-(%d+)%-[^%-]+%-(%d+)%-")
  if kind ~= "Creature" and kind ~= "Vehicle" then return end
  if unit and UnitPlayerControlled then
    local ok, controlled = pcall(UnitPlayerControlled, unit)
    if ok and not S.secret(controlled) and controlled then return end
  end
  local id = server .. "-" .. uid
  if previous == id and GetTime() < expires then return end
  if previous and S.Key(previous) ~= server then S.swaps = S.swaps + 1 end
  -- Forever keeps the local reading until a zone change or shard transfer.
  S.current = id
  S.Remember(id, true)
end

local nearby = { "target", "mouseover", "softinteract", "softfriend", "softenemy", "npc", "focus" }
function S.Scan()
  if not S.zone or S.current then return end
  for _, unit in ipairs(nearby) do
    S.Observe(unit)
    if S.current then return end
  end
  for i = 1, 40 do
    S.Observe("nameplate" .. i)
    if S.current then return end
  end
end

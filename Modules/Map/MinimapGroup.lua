local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and Minimap and UnitPosition and GetPlayerFacing and C_CVar) then return end

-- Classic minimap radii in yards when the client has no GetViewRadius.
local indoor = { [0] = 150, 120, 90, 60, 40, 25 }
local function radius()
  if C_Minimap and C_Minimap.GetViewRadius then
    local yards = C_Minimap.GetViewRadius()
    if yards and yards > 0 then return yards end
  end
  local zoom = Minimap:GetZoom()
  if tonumber(C_CVar.GetCVar("minimapZoom")) ~= zoom then return indoor[zoom] end
  return (7 - zoom) * 100 / 3
end

function enhancer.MinimapGroupPositions(place)
  local raid = IsInRaid()
  local count = raid and GetNumGroupMembers() or GetNumSubgroupMembers()
  if count == 0 then return end
  local north, west, _, map = UnitPosition("player")
  if not (north and west and map) then return end
  local range = radius()
  if not range or range <= 0 then return end
  local facing = C_CVar.GetCVarBool("rotateMinimap") and GetPlayerFacing() or 0
  local cos, sin = math.cos(facing), math.sin(facing)
  local w, h = Minimap:GetWidth() / 2, Minimap:GetHeight() / 2
  local square = enhancer.SquareRim or GetMinimapShape and GetMinimapShape() == "SQUARE"
  for i = 1, count do
    local unit = (raid and "raid" or "party") .. i
    if not UnitIsUnit(unit, "player") and UnitIsConnected(unit) then
      local n, westUnit, _, zone = UnitPosition(unit)
      if n and westUnit and zone == map then
        local east, up = (west - westUnit) / range, (n - north) / range
        local x, y = east * cos + up * sin, up * cos - east * sin
        local inside = square and math.max(math.abs(x), math.abs(y)) or math.sqrt(x*x + y*y)
        if inside * math.min(w, h) <= math.min(w, h) - 5 then
          local _, _, classID = UnitClass(unit)
          if classID then place(x * w, y * h, classID) end
        end
      end
    end
  end
end

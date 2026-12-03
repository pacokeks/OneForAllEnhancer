local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local function N(s) return s end -- marks a text that is translated where it is shown
local UI, L, Q, LM = FLT.UI, FLT.L, FLT.QoL, FLT.MapLandmarks
local transport = { zeppelin = true, shipA = true, shipH = true, tram = true }

local function routes(entry)
  local result = {}
  for _, name in ipairs(entry.dest or {}) do
    local stop, zone = name:match("^(.-), (.+)$")
    local id = stop == "Valanaar" and 2665 or (FLT.MAP_IDS and FLT.MAP_IDS[zone or name])
    if id then
      result[#result + 1] = { key = id, label = FLT.PlaceText and FLT.PlaceText(name) or name }
    end
  end
  return result
end

local function canSwitchMap()
  if FLT.PadCursor and FLT.PadCursor() then
    if FLT.Msg then FLT.Msg(L["With controller map not switched from OneForAll (it would block controller) - pick zone on the map yourself."]) end
    return false
  end
  return WorldMapFrame and WorldMapFrame.SetMapID
end

local function openDestination(entry, route)
  if not canSwitchMap() then return end
  if route.key == WorldMapFrame:GetMapID() and FLT.ShowOnMap then
    for _, dock in ipairs((FLT.MAP_LANDMARKS or {}).ship or {}) do
      if dock[1] == route.key and (dock[2] ~= entry.x or dock[3] ~= entry.y) then
        FLT:ShowOnMap({mapID = route.key, x = dock[2], y = dock[3], label = route.label})
        return
      end
    end
  end
  WorldMapFrame:SetMapID(route.key)
end

local function status(entry)
  local learned = FLT.FlightMasterStatus(entry.mapID, entry.x, entry.y)
  if learned == true then return Q.Get("lmFlightKnownColor"), L["Collected: Yes"] end
  if learned == false then return Q.Get("lmFlightLockedColor"), L["Collected: No"] end
  return Q.Get("lmFlightUnknownColor"), L["Collected: Unknown"]
end

local function pinTooltip(pin)
  local entry = pin.entry
  if not entry then return end
  if entry.kind == "flight" and Q.Get("lmFlightStatus") then
    local color, label = status(entry)
    if not Q.Get("lmFlightTooltipColor") then color = { 1, 1, 1 } end
    GameTooltip:AddLine(label, unpack(color))
  elseif transport[entry.kind] and Q.Get("transportPinLinks") then
    local options = routes(entry)
    if #options == 0 then return end
    GameTooltip:AddLine(L[#options == 1 and N"Click a pin to open its destination map." or N"Click: choose a destination"], 0.4, 0.8, 1)
  else
    return
  end
  GameTooltip:Show()
end

local function pinClick(pin)
  if not Q.Get("transportPinLinks") then return end
  local entry = pin.entry
  if not (entry and transport[entry.kind]) then return end
  local options = routes(entry)
  if #options == 1 then
    openDestination(entry, options[1])
  elseif #options > 1 and canSwitchMap() then
    UI.OpenDropDown(pin, options, nil, function(id)
      for _, route in ipairs(options) do
        if route.key == id then openDestination(entry, route); return end
      end
    end, 230)
  end
end

if LM and LM._pool then
  local decorated = {}
  hooksecurefunc(LM, "Refresh", function()
    if not (WorldMapFrame and WorldMapFrame:IsShown() and Q.Get("mapLandmarks")) then return end
    for _, pin in ipairs(LM._pool) do
      local entry = pin.entry
      if entry and pin.tex and pin:IsShown() and (decorated[pin] or transport[entry.kind] or entry.kind == "flight") then
        if not decorated[pin] then
          decorated[pin] = true
          pin:HookScript("OnEnter", pinTooltip)
          pin:HookScript("OnClick", pinClick)
        end
        local color = entry.kind == "flight" and Q.Get("lmFlightStatus") and status(entry)
        if color then pin.tex:SetVertexColor(unpack(color)) else pin.tex:SetVertexColor(1, 1, 1) end
      end
    end
  end)
  for _, key in ipairs({"lmFlightStatus", "lmFlightKnownColor", "lmFlightLockedColor", "lmFlightUnknownColor"}) do
    Q.On(key, LM.Refresh)
  end
end

local function setMapFade(enabled)
  if C_CVar.GetCVarBool("mapFade") ~= enabled then
    C_CVar.SetCVar("mapFade", enabled and "1" or "0")
  end
end
Q.On("mapFadeWhileMoving", setMapFade)

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function()
  login:UnregisterAllEvents()
  local tint = Q.Get("mapFogTint")
  if Q.FOG_TINTS and type(tint) == "boolean" then
    Q.Set("mapFogTint", tint and "blue" or "off")
  end
  -- Leatrix also sets mapFade during PLAYER_LOGIN.
  C_Timer.After(0, function() setMapFade(Q.Get("mapFadeWhileMoving")) end)
end)

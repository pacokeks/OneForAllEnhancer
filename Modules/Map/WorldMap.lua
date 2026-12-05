local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local L, Q, LM = FLT.L, FLT.QoL, FLT.MapLandmarks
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
  else
    return
  end
  GameTooltip:Show()
end

if LM and LM._pool then
  local decorated = {}
  hooksecurefunc(LM, "Refresh", function()
    if not (WorldMapFrame and WorldMapFrame:IsShown() and Q.Get("mapLandmarks")) then return end
    for _, pin in ipairs(LM._pool) do
      local entry = pin.entry
      if entry and pin.tex and pin:IsShown() and (decorated[pin] or entry.kind == "flight") then
        if not decorated[pin] then
          decorated[pin] = true
          pin:HookScript("OnEnter", pinTooltip)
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

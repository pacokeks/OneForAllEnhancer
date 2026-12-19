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

-- Flight announcement: destination, flight time (OneForAll's estimate) and arrival time in party chat.
local function fmtTime(s) s = math.floor(s + 0.5); return string.format("%d:%02d", math.floor(s / 60), s % 60) end
local function announceFlight(i)
  if not (FLT.QoL and FLT.QoL.Get("announceFlights") and IsInGroup and IsInGroup()) then return end
  local dest = nodeName(i)
  if not dest then return end
  local L = FLT.L
  local est, about
  if FLT.FlightTimeTo then est, about = FLT.FlightTimeTo(i) end
  local msg
  if est then
    msg = L["Flying to %s - flight time %s, arrival at %s."]:format(dest, (about and "~" or "") .. fmtTime(est),
      date("%H:%M", time() + est))
  else
    msg = L["Flying to %s."]:format(dest)
  end
  SendChatMessage(msg, "PARTY")
end
-- shortcut: announces on TakeTaxiNode even if the server refuses the flight; wait for UnitOnTaxi if that ever matters.
if hooksecurefunc and TakeTaxiNode then
  hooksecurefunc("TakeTaxiNode", function(i) FLT.SafeCall("OneForAllEnhancer.Flights", announceFlight, i) end)
end

-- Flight master reminder on screen: OneForAll only prints its reminder in chat, so repeat that line like a raid warning.
local REMIND = "You have not learned the flight path of this zone yet: %s (see the world map)." -- OneForAll's own text
local toast
local function remindToast(text)
  if not (FLT.QoL and FLT.QoL.Get("flightRemindToast") and type(text) == "string") then return end
  local pattern = "^" .. FLT.L[REMIND]:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%s", ".+") .. "$"
  if not text:find(pattern) then return end
  if not toast then
    toast = CreateFrame("Frame", nil, UIParent, "RaidWarningFrameTemplate")
    toast:UnregisterAllEvents()
    toast:SetPoint("TOP", RaidWarningFrame, "TOP")
  end
  toast:AddMessage(text, ChatTypeInfo.RAID_WARNING, 5)
  PlaySound(SOUNDKIT.RAID_WARNING, "Master")
end
if hooksecurefunc and FLT.Msg and RaidWarningFrame then
  hooksecurefunc(FLT, "Msg", function(text) FLT.SafeCall("OneForAllEnhancer.Flights", remindToast, text) end)
end

-- Flight times at the flight master: OneForAll's estimate (FLT.FlightTimeTo: measured, path data or "about") in the
-- tooltip of reachable destinations. OneForAll itself hooks only the classic TaxiFrame, so the world-map style
-- FlightMapFrame (load on demand) is ours; the TaxiFrame too while OneForAll's own "Flight times" is off.
local LINE, ABOUT = "Flight time: %s", "Flight time: about %s" -- OneForAll's own texts
local function addTime(slot)
  if not (FLT.QoL and FLT.QoL.Get("flightMasterTimes") and FLT.FlightTimeTo and GameTooltip) then return end
  local t, about = FLT.FlightTimeTo(slot)
  if not t then return end
  GameTooltip:AddLine(FLT.L[about and ABOUT or LINE]:format(fmtTime(t)), 1, 0.82, 0)
  GameTooltip:Show()
end
local function onPin(pin)
  local info = pin and pin.taxiNodeData
  local reachable = Enum and Enum.FlightPathState and Enum.FlightPathState.Reachable or 1
  if info and info.state == reachable and not pin.isMapLayerTransition then addTime(info.slotIndex) end
end
local function onButton(button)
  if FLT.QoL and FLT.QoL.Get("flightTimes") then return end -- OneForAll adds the line itself
  local slot = button and button.GetID and button:GetID()
  if slot and TaxiNodeGetType and TaxiNodeGetType(slot) == "REACHABLE" then addTime(slot) end
end
local pinHooked
-- pins copy the mixin's OnMouseEnter when they are made, so hook before Blizzard_FlightMap builds any
local function hookPins()
  if pinHooked or not (hooksecurefunc and type(FlightMap_FlightPointPinMixin) == "table") then return end
  pinHooked = true
  hooksecurefunc(FlightMap_FlightPointPinMixin, "OnMouseEnter", function(pin) FLT.SafeCall("OneForAllEnhancer.Flights", onPin, pin) end)
end
if hooksecurefunc and type(TaxiNodeOnButtonEnter) == "function" then
  hooksecurefunc("TaxiNodeOnButtonEnter", function(b) FLT.SafeCall("OneForAllEnhancer.Flights", onButton, b) end)
end
hookPins()
if not pinHooked then
  local loader = CreateFrame("Frame")
  loader:RegisterEvent("ADDON_LOADED")
  loader:SetScript("OnEvent", function(self, _, name)
    if name ~= "Blizzard_FlightMap" then return end
    hookPins()
    self:UnregisterAllEvents()
  end)
end

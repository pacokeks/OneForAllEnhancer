-- GearScore and average item level on player tooltips. Other players' gear is only known after an inspect:
-- every INSPECT_READY is used, whoever asked (talent line, inspect window, other addons); we ask only if nobody did.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local GS = enhancer.GearScore
local tooltip = GameTooltip
local unitType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
if not (GS and FLT and FLT.QoL and FLT.L and tooltip and unitType and TooltipDataProcessor and C_Timer
    and NotifyInspect and CanInspect and UnitGUID and CreateFrame) then return end

local Q, L = FLT.QoL, FLT.L
local KEEP, GAP, TRIES = 300, 1.5, 3 -- seconds a score stays valid, seconds between inspects (server limit), asks per hover
local cache = {} -- [GUID] = { score, level, time }
local lastInspect, hoverGUID, tries, shownGUID = 0, nil, 0, nil

local function plain(value)
  if not (issecretvalue and issecretvalue(value)) then return value end
end

local function displayedPlayer()
  local _, unit = tooltip:GetUnit()
  unit = plain(unit)
  if unit and plain(UnitIsPlayer(unit)) then return unit, plain(UnitGUID(unit)) end
end

local function addLine(entry, guid)
  if entry[1] <= 0 or shownGUID == guid then return end
  shownGUID = guid
  local r, g, b = GS.Color(entry[1])
  tooltip:AddDoubleLine(L["GearScore: %d"]:format(entry[1]), L["iLvl"] .. " " .. entry[2], r, g, b, 1, 1, 1)
end

local function fresh(guid)
  local entry = cache[guid]
  if entry and GetTime() - entry[3] < KEEP then return entry end
end

hooksecurefunc("NotifyInspect", function() lastInspect = GetTime() end)

local function ask()
  local unit, guid = displayedPlayer()
  if not (guid and guid == hoverGUID and tooltip:IsShown()) or fresh(guid) or tries >= TRIES then return end
  local wait = lastInspect + GAP - GetTime()
  if wait > 0 then return C_Timer.After(wait, ask) end -- somebody just asked, maybe for this player
  tries = tries + 1
  if not InCombatLockdown() and not (InspectFrame and InspectFrame:IsShown()) and plain(CanInspect(unit)) then
    NotifyInspect(unit)
  end
  C_Timer.After(GAP, ask)
end

-- Items of an inspected player arrive a little later than INSPECT_READY: read again while some are still loading.
local function read(unit, guid, attempt)
  if plain(UnitGUID(unit)) ~= guid then return end
  local score, level, loading = GS.Unit(unit)
  if loading and attempt < 4 then return C_Timer.After(0.4, function() read(unit, guid, attempt + 1) end) end
  local entry = { score, level, GetTime() }
  cache[guid] = entry
  local _, shown = displayedPlayer()
  if shown == guid and tooltip:IsShown() and Q.Get("gearScorePlayerTooltip") then
    addLine(entry, guid)
    tooltip:Show()
  end
end

local events = CreateFrame("Frame")
events:RegisterEvent("INSPECT_READY")
events:SetScript("OnEvent", function(_, _, guid)
  guid = plain(guid)
  if not guid or not Q.Get("gearScorePlayerTooltip") then return end
  local unit, shown = displayedPlayer()
  if shown ~= guid then
    unit = InspectFrame and InspectFrame.unit
    if not (unit and plain(UnitGUID(unit)) == guid) then return end
  end
  read(unit, guid, 1)
end)

tooltip:HookScript("OnTooltipCleared", function() shownGUID = nil end)
TooltipDataProcessor.AddTooltipPostCall(unitType, function(frame)
  if frame ~= tooltip or not Q.Get("gearScorePlayerTooltip") then return end
  local unit, guid = displayedPlayer()
  if not guid then return end
  if plain(UnitIsUnit(unit, "player")) then
    local score, level = GS.Unit("player")
    return addLine({ score, level }, guid)
  end
  local entry = fresh(guid) or cache[guid] -- an old score while a new one loads
  if entry then addLine(entry, guid) end
  if not fresh(guid) and hoverGUID ~= guid then
    hoverGUID, tries = guid, 0
    ask()
  end
end)

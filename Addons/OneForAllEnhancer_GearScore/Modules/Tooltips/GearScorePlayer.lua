-- GearScore and average item level on player tooltips. Other players' gear is only known after an inspect:
-- every INSPECT_READY is used, whoever asked (talent line, inspect window, other addons); we ask only if nobody did.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local GS = enhancer.GearScore
local tooltip = GameTooltip
local unitType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit
if not (enhancer.TooltipInspect and GS and FLT and FLT.QoL and FLT.L and tooltip and unitType and TooltipDataProcessor and C_Timer
    and NotifyInspect and CanInspect and UnitGUID and CreateFrame) then return end

local Q, L = FLT.QoL, FLT.L
local KEEP, GAP, TRIES = 300, 1.5, 3 -- seconds a score stays valid, seconds between inspects (server limit), asks per hover
local cache = {} -- [GUID] = { score, level, time, missing enchants, score with enchants }
local hoverGUID, tries, shownGUID, generation = nil, 0, nil, 0

local function plain(value)
  if not (issecretvalue and issecretvalue(value)) then return value end
end

local function displayedPlayer()
  local _, unit = tooltip:GetUnit()
  unit = plain(unit)
  if unit and plain(UnitIsPlayer(unit)) then return unit, plain(UnitGUID(unit)) end
end

local pending, cachedShown, statusText, liveGUID
local function clearProgress()
  if pending then pending:Hide(); pending = nil end
end

local function progress()
  if not Q.Get("gsProgress") or pending then return end
  statusText = statusText or tooltip:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  pending = statusText
  pending:SetPoint("BOTTOM", tooltip, "TOP", 0, 2)
  pending:SetText(L["Inspecting equipment…"])
  pending:Show()
end

local function addLine(entry, guid, cached, own)
  if entry[1] <= 0 or shownGUID == guid then return end
  shownGUID, cachedShown = guid, cached
  local score = Q.Get("gsEnchanted") and entry[5] or entry[1]
  local r, g, b = GS.Color(score)
  local scoreDelta, levelDelta = "", ""
  local showScore, showLevel = not Q.Get("gsPlayerHideScore"), not Q.Get("gsPlayerHideLevel")
  if not own and (Q.Get("gsCompare") or Q.Get("gsLevelCompare")) then
    local mine, average, loading = GS.Total("player")
    if not loading then
      if Q.Get("gsCompare") then scoreDelta = " (" .. GS.Difference(score - mine) .. ")" end
      if Q.Get("gsLevelCompare") then levelDelta = " (" .. GS.Difference(entry[2] - average) .. ")" end
    end
  end
  local level = entry[2] .. levelDelta
  if Q.Get("gsPlayerLayout") then
    if showScore then tooltip:AddDoubleLine("|TInterface\\Icons\\INV_Shield_06:14|t " .. L["GearScore"], score .. scoreDelta, 1, 0.82, 0, r, g, b) end
    if showLevel then tooltip:AddDoubleLine("|TInterface\\Icons\\INV_Chest_Plate04:14|t " .. L["iLvl"], level, 1, 0.82, 0, 1, 1, 1) end
  elseif showScore or showLevel then
    local left = showScore and L["GearScore: %d"]:format(score) .. scoreDelta or ""
    tooltip:AddDoubleLine(left, showLevel and L["iLvl"] .. " " .. level or "", r, g, b, 1, 1, 1)
  end
  if Q.Get("gsMissing") and entry[4] and entry[4] ~= "" then
    tooltip:AddLine(L["Missing enchants"] .. ": " .. entry[4], 1, 0.55, 0.2, true)
  end
  if cached and Q.Get("gsCached") then tooltip:AddLine(L["Cached gear"], 0.7, 0.7, 0.7) end
end

local function fresh(guid)
  local entry = cache[guid]
  if entry and (not Q.Get("gsMissing") or entry[4] ~= nil) and GetTime() - entry[3] < KEEP then return entry end
end

local function ask(expected)
  if expected ~= generation or not Q.Get("gearScorePlayerTooltip") then return end
  local unit, guid = displayedPlayer()
  if not guid or guid ~= hoverGUID or fresh(guid) then return end
  if not tooltip:IsShown() then hoverGUID = nil; clearProgress(); return end
  if tries >= TRIES then clearProgress(); return end
  local wait, requested = enhancer.TooltipInspect(unit, guid)
  if wait then return C_Timer.After(wait, function() ask(expected) end) end
  tries = tries + 1
  if requested then progress() end
  C_Timer.After(GAP, function() ask(expected) end)
end

-- Items of an inspected player arrive a little later than INSPECT_READY: read again while some are still loading.
local function read(unit, guid, attempt)
  if plain(UnitGUID(unit)) ~= guid then return end
  local score, level, loading, enchanted = GS.Unit(unit)
  if (loading or score <= 0) and attempt < 4 then return C_Timer.After(0.4, function() read(unit, guid, attempt + 1) end) end
  if loading or score <= 0 then return end
  local entry = { score, level, GetTime(), (Q.Get("gsMissing") or Q.Get("gsGroupEnchants")) and GS.Missing(unit) or nil, enchanted }
  cache[guid] = entry
  if GS.RecordInspection then GS.RecordInspection(unit, score, level, enchanted) end
  local _, shown = displayedPlayer()
  if shown == guid and tooltip:IsShown() and Q.Get("gearScorePlayerTooltip") then
    clearProgress()
    if cachedShown and tooltip.RefreshData then
      liveGUID = guid
      tooltip:RefreshData()
      liveGUID = nil
    else
      addLine(entry, guid)
      tooltip:Show()
    end
  end
end

local function groupUnits(visit)
  local raid=IsInRaid()
  for i=raid and 1 or 0,raid and GetNumGroupMembers() or GetNumSubgroupMembers() do
    local unit=raid and "raid"..i or i==0 and "player" or "party"..i
    local value=visit(unit,plain(UnitGUID(unit)))
    if value then return value end
  end
end
function GS.GroupEnchants()
  local lines={}
  groupUnits(function(unit,guid)
    local data=guid and cache[guid]
    local first,last=UnitName(unit)
    local name=plain(first) or unit
    if plain(last) and last~="" then name=name.." "..last end
    local missing,age
    if unit=="player" or UnitIsUnit(unit,"player") then missing,age=GS.Missing(unit),0
    elseif data and data[4]~=nil then missing,age=data[4],math.floor(GetTime()-data[3]) end
    lines[#lines+1]=name.."   "..(missing=="" and "OK" or missing or "?").."   "..(age and age.." s" or "?")
  end)
  return table.concat(lines,"\n")
end

local events = CreateFrame("Frame")
events:RegisterEvent("INSPECT_READY")
events:SetScript("OnEvent", function(_, _, guid)
  guid = plain(guid)
  if not guid or not (Q.Get("gearScorePlayerTooltip") or Q.Get("gsGroupFinder") or Q.Get("gsNearby") or Q.Get("gsGroupEnchants")) then return end
  local unit, shown = displayedPlayer()
  if shown ~= guid then
    unit = InspectFrame and InspectFrame.unit
    if not (unit and plain(UnitGUID(unit)) == guid) then unit = GS.nearbyUnit end -- GearScoreNearby.lua
    if Q.Get("gsGroupEnchants") and not (unit and plain(UnitGUID(unit))==guid) then
      unit=groupUnits(function(token,id) if guid==id then return token end end)
    end
    if not (unit and plain(UnitGUID(unit)) == guid) then return end
  end
  read(unit, guid, 1)
end)

tooltip:HookScript("OnTooltipCleared", function()
  shownGUID, cachedShown, hoverGUID = nil, nil, nil
  generation = generation + 1
  clearProgress()
end)
TooltipDataProcessor.AddTooltipPostCall(unitType, function(frame)
  if frame ~= tooltip or not Q.Get("gearScorePlayerTooltip") then return end
  if Q.Get("gsPlayerHideScore") and Q.Get("gsPlayerHideLevel") and not Q.Get("gsMissing") then return end
  local unit, guid = displayedPlayer()
  if not guid then hoverGUID = nil; return end
  if hoverGUID ~= guid then hoverGUID = nil end
  if plain(UnitIsUnit(unit, "player")) then
    local score, level, loading = GS.Total("player")
    if loading then return end
    return addLine({ score, level, nil, Q.Get("gsMissing") and GS.Missing(unit) or nil }, guid, false, true)
  end
  local entry = fresh(guid) or cache[guid] -- an old score while a new one loads
  if entry then addLine(entry, guid, liveGUID ~= guid) end
  if not fresh(guid) and hoverGUID ~= guid then
    hoverGUID, tries = guid, 0
    generation = generation + 1
    local expected = generation
    if tooltip:IsShown() then ask(expected) else C_Timer.After(0.05, function() ask(expected) end) end
  end
end)

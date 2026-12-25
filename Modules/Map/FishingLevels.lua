local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q, L = FLT and FLT.QoL, FLT and FLT.L
local map = WorldMapFrame
if not (Q and Q.Get and Q.On and L and FLT.NewFS and FLT.Str and C_Map and C_Map.GetMapInfo
    and map and map.GetMapID and map.HookScript and map.IsShown and CreateFrame and hooksecurefunc) then return end

-- Classic minimum fishing skill by uiMapID, including the higher local requirements of some zones.
local skill = {
  [1411] = 1, [1412] = 1, [1413] = 1, [1416] = 130, [1417] = 130,
  [1420] = 1, [1421] = 1, [1422] = 205, [1423] = 330, [1424] = 55,
  [1425] = 205, [1426] = 1, [1428] = 330, [1429] = 1, [1430] = 330,
  [1431] = 55, [1432] = 1, [1433] = 55, [1434] = "130 (205)", [1435] = 130,
  [1436] = 1, [1437] = 55, [1438] = 1, [1439] = 1, [1440] = 55,
  [1441] = 130, [1442] = 55, [1443] = 130, [1444] = "205 (330)", [1445] = 130,
  [1446] = 205, [1447] = "205 (330)", [1448] = 205, [1449] = 205, [1450] = 205,
  [1451] = 330, [1452] = 330, [1453] = 1, [1454] = 1, [1455] = 1,
  [1456] = 1, [1457] = 1, [1458] = 1,
}
enhancer.FishingZoneSkill = skill -- also for the Fishing sub-addon's line display
local key = "mapFishingLevels"
local zone, label, hover, byName

local function display(text, value)
  if not value then text:Hide(); return end
  text:SetText(string.format(L["Fishing: %s"], value))
  text:Show()
end

local function updateHover()
  local name = label.Name
  local lea = rawget(_G, "LeaMapsDB")
  if not Q.Get(key) or not name:IsShown() or (lea and lea.ShowZoneLevels == "On" and lea.ShowFishingLevels == "On") then
    if hover then hover:Hide() end
    return
  end
  -- Match the client's localized label just like OneForAll's zone range.
  if not byName then
    byName = {}
    for id, value in pairs(skill) do
      local info = C_Map.GetMapInfo(id)
      if info and info.name then byName[info.name] = value end
    end
  end
  local value = byName[FLT.Str(name:GetText())]
  if value and not hover then
    hover = FLT.NewFS(label, nil, "OVERLAY", "GameFontNormalLarge")
    hover:SetPoint("TOP", name, "BOTTOM", 0, -2)
  end
  if hover then display(hover, value) end
end

local function refresh()
  if not map:IsShown() then return end
  if not label then
    for provider in pairs(map.dataProviders or {}) do
      local candidate = type(provider) == "table" and provider.Label
      if candidate and candidate.Name and candidate.EvaluateLabels then
        label = candidate
        hooksecurefunc(label, "EvaluateLabels", updateHover)
        break
      end
    end
  end
  if label then updateHover() end
  local value = Q.Get(key) and skill[map:GetMapID()]
  if value and not zone then
    local parent = map.ScrollContainer or map
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(1, 1)
    frame:SetFrameStrata("HIGH")
    frame:SetFrameLevel(510)
    frame:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, -32)
    zone = FLT.NewFS(frame, nil, "OVERLAY", "GameFontNormalLarge")
    zone:SetPoint("TOPRIGHT")
    zone:SetShadowOffset(1, -1)
  end
  if zone then display(zone, value) end
end

map:HookScript("OnShow", refresh)
if map.OnMapChanged then hooksecurefunc(map, "OnMapChanged", refresh) end
Q.On(key, refresh)

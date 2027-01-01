local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end

-- World map icons: one icon per rare or chest and map, and larger icons for the rare,
-- chest and event markers the game reports right now. Left-click an icon to show all its spawn spots in a
-- colour of its own (up to ten at once, the oldest is replaced); right-click a spot to hide them. Built like OneForAll's map landmarks
-- (MapLandmarks.lua): a reused pin pool, hooks set once, nothing runs while the icons are off.
local Q, L = FLT.QoL, FLT.L
local isSecret = FLT.IsSecret
local function N(text) return text end
local KINDS = {
  npc = { key = "rareMapNpcs", atlas = "VignetteKill", label = N"Rare creature" },
  container = { key = "rareMapContainers", atlas = "VignetteLoot", label = N"Treasure" },
  event = { key = "rareMapEvents", atlas = "VignetteEvent", label = N"Event" },
}
-- spots: a 10 px frame at the zoomed-out scale 1.4, with a blob larger than the frame
-- Plain colour with a round mask from the client, so no texture file is needed (a new file needs a client restart).
local SIZE, LIVE_SIZE, SPOT_SIZE = 16, 22, 22
local SPOT_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
-- ten spot colours, one per selected icon, easy to tell apart
local COLOURS = { { 1, 0.2, 1 }, { 0.23, 0.943, 1 }, { 0.98, 0.99, 0.19 }, { 0, 0.12, 1 }, { 0.317, 1, 0.1 },
  { 1, 0.35, 0.11 }, { 0.08, 0.55, 1 }, { 0.18, 1, 0.42 }, { 1, 0.04, 0.4 }, { 0.4, 0.007, 1 } }
local Pins = {}
enhancer.RareMapPins = Pins
local pool, used, byMap, hooked, drawn, nextRebuild = {}, 0, nil, false, {}, 0
local spotPool, spotsUsed, active, clicks = {}, 0, {}, 0 -- active[kind .. id] = { colour, time }; session only

-- byMap[uiMapID] = { { kind, id, name, x, y }, ... } with x and y from 0 to 1
local function buildIndex()
  byMap = {}
  for kind, list in pairs(enhancer.RareSpawns or {}) do
    for id, spawn in pairs(list) do
      for i = 1, #spawn, 3 do
        local map = byMap[spawn[i]] or {}
        byMap[spawn[i]] = map
        map[#map + 1] = { kind = kind, id = id, name = spawn.name, x = spawn[i + 1] / 10000, y = spawn[i + 2] / 10000,
          overlay = spawn.overlay and spawn.overlay[spawn[i]] }
      end
    end
  end
end

local function displayName(entry)
  if entry.kind == "npc" then return enhancer.RareDisplayName(entry.id, entry.liveName) or entry.name end
  return entry.name
end

local function onEnter(pin)
  local entry = pin.entry
  if not entry or not enhancer.RareMapTooltip then return end
  entry.name = displayName(entry)
  local label=L[KINDS[entry.kind].label]
  if entry.kind=="npc" and Q.Get("rareWishlist") and enhancer.RareWanted and enhancer.RareWanted(entry.id)==nil then
    label=label.." · "..L["Unknown loot"]
  end
  enhancer.RareMapTooltip.Show(pin, entry, label)
end

local function hideAll()
  for i = 1, used do pool[i]:Hide(); pool[i].entry = nil end
  for i = 1, spotsUsed do spotPool[i]:Hide(); spotPool[i].spot = nil end
  used, spotsUsed = 0, 0
  wipe(drawn)
end

-- First free colour; when all ten are taken, the new entry takes over the oldest one's colour.
local function toggle(pin)
  local entry = pin.entry
  if not (entry and entry.id and entry.overlay) then return end
  local key = entry.kind .. entry.id
  if active[key] then
    active[key] = nil
  else
    local taken, oldest = {}, nil
    for other, info in pairs(active) do
      taken[info.colour] = true
      if not oldest or info.time < active[oldest].time then oldest = other end
    end
    local colour
    for i = 1, #COLOURS do if not colour and not taken[i] then colour = i end end
    if not colour then colour, active[oldest] = active[oldest].colour, nil end
    clicks = clicks + 1
    active[key] = { colour = colour, time = clicks }
  end
  Pins.Refresh()
end

local function onSpotDown(spot, button)
  if button ~= "RightButton" or not spot.spot then return end
  active[spot.spot.key] = nil
  Pins.Refresh()
end

local function onSpotEnter(spot)
  GameTooltip:SetOwner(spot, "ANCHOR_CURSOR")
  GameTooltip:AddLine(displayName(spot.spot.entry))
  GameTooltip:AddLine(L["Right-click: hide spawn spots"], 0.6, 0.6, 0.6)
  GameTooltip:Show()
end

local function placeSpots(entry, child, width, height, scale, level)
  local key = entry.kind .. entry.id
  local colour = COLOURS[active[key].colour]
  for i = 1, #entry.overlay, 2 do
    spotsUsed = spotsUsed + 1
    local spot = spotPool[spotsUsed]
    if not spot then
      spot = CreateFrame("Button", nil, child)
      spot:SetSize(SPOT_SIZE, SPOT_SIZE)
      spot.tex = spot:CreateTexture(nil, "OVERLAY")
      spot.tex:SetAllPoints()
      if spot.CreateMaskTexture and spot.tex.AddMaskTexture then
        local mask = spot:CreateMaskTexture()
        mask:SetAllPoints(spot.tex)
        mask:SetTexture(SPOT_MASK)
        spot.tex:AddMaskTexture(mask)
      end
      spot:SetScript("OnMouseDown", onSpotDown)
      spot:SetScript("OnEnter", onSpotEnter)
      spot:SetScript("OnLeave", function() GameTooltip:Hide() end)
      spotPool[spotsUsed] = spot
    end
    spot.spot = { key = key, id = entry.id, entry = entry }
    spot.tex:SetColorTexture(colour[1], colour[2], colour[3], 0.25)
    spot:SetScale(scale)
    spot:SetFrameLevel(level) -- under the icons, which stay visible and clickable
    spot:ClearAllPoints()
    spot:SetPoint("CENTER", child, "TOPLEFT", entry.overlay[i] / 10000 * width / scale, -entry.overlay[i + 1] / 10000 * height / scale)
    spot:Show()
    if enhancer.QuestPinPriority then enhancer.QuestPinPriority(spot) end
  end
end

local function place(entry, live, child, width, height, scale, level)
  used = used + 1
  local pin = pool[used]
  if not pin then
    pin = CreateFrame("Button", nil, child)
    pin.tex = pin:CreateTexture(nil, "OVERLAY")
    pin.tex:SetAllPoints()
    pin:SetScript("OnEnter", onEnter) -- the popup hides itself (RareMapTooltip.lua)
    pin:SetScript("OnMouseDown", function(self, button)
      if button ~= "LeftButton" then return end
      if IsControlKeyDown() and IsAltKeyDown() then Pins.Hide(self.entry) else toggle(self) end
    end)
    pool[used] = pin
  end
  pin.entry = entry
  if not (pin.tex.SetAtlas and pcall(pin.tex.SetAtlas, pin.tex, KINDS[entry.kind].atlas)) then
    pin.tex:SetTexture("Interface\\Minimap\\POIIcons")
  end
  local size = live and LIVE_SIZE or SIZE
  pin:SetSize(size, size)
  pin:SetScale(scale)
  pin:SetFrameLevel(level + (live and 8 or 7)) -- above OneForAll's landmarks (+0) and entrances (+5), below its quest icons (+10)
  pin:ClearAllPoints()
  pin:SetPoint("CENTER", child, "TOPLEFT", entry.x * width / scale, -entry.y * height / scale)
  pin:Show()
  if enhancer.QuestPinPriority then enhancer.QuestPinPriority(pin, nil, live and 8 or 7) end
  local key = entry.overlay and entry.kind .. entry.id
  if key and active[key] and not drawn[key] then
    drawn[key] = true
    placeSpots(entry, child, width, height, scale, level)
  end
end

local function wanted(kind, id)
  if kind=="npc" and Q.Get("rareWishlist") and enhancer.RareWanted and enhancer.RareWanted(id)==false then return false end
  return Q.Get("nearbyRareAlerts") and Q.Get(KINDS[kind].key) and not (id and Q.Get("rareMapHidden")[kind .. id])
end

function Pins.Refresh()
  hideAll()
  if not (WorldMapFrame and WorldMapFrame:IsShown() and Q.Get("nearbyRareAlerts")) then return end
  local mapID, landmarks = WorldMapFrame:GetMapID(), FLT.MapLandmarks
  if not (mapID and landmarks and landmarks.Canvas) then return end
  local child, width, height, scale, level = landmarks.Canvas()
  if not child then return end
  if not byMap then buildIndex() end
  for _, entry in ipairs(byMap[mapID] or {}) do
    if wanted(entry.kind, entry.id) and not (enhancer.RareIsDone and enhancer.RareIsDone(entry.kind, entry.id)) then
      place(entry, false, child, width, height, scale, level)
    end
  end
  local api, kinds = C_VignetteInfo, enhancer.RareVignetteKinds
  if not (api and api.GetVignettes and api.GetVignetteInfo and api.GetVignettePosition and kinds) then return end
  for _, guid in ipairs(api.GetVignettes() or {}) do
    local info = not isSecret(guid) and api.GetVignetteInfo(guid)
    local kind = info and not isSecret(info.atlasName, info.name) and kinds[info.atlasName]
    local object = info and not isSecret(info.objectGUID) and info.objectGUID
    local id = type(object) == "string" and tonumber(object:match("^[^-]+%-[^-]+%-[^-]+%-[^-]+%-[^-]+%-(%d+)%-"))
    local position = kind and wanted(kind, id) and api.GetVignettePosition(guid, mapID)
    if position then
      local x, y = position:GetXY()
      local spawn = id and enhancer.RareSpawns and enhancer.RareSpawns[kind] and enhancer.RareSpawns[kind][id]
      place({ kind = kind, id = id, name = info.name, liveName = info.name, x = x, y = y, overlay = spawn and spawn.overlay and spawn.overlay[mapID] },
        true, child, width, height, scale, level)
    end
  end
end

local function hook()
  if hooked or not WorldMapFrame then return end
  hooked = true
  WorldMapFrame:HookScript("OnShow", Pins.Refresh)
  WorldMapFrame:HookScript("OnHide", function()
    hideAll()
    if enhancer.RareMapTooltip then enhancer.RareMapTooltip.Hide() end
  end)
  if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", Pins.Refresh) end
  if WorldMapFrame.OnCanvasScaleChanged then hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", Pins.Refresh) end
  -- markers come and go while the map is open
  -- VIGNETTES_UPDATED fires all the time: rebuild at most once a second and never under the mouse,
  -- because a rebuild hides the icons, which closes the tooltip and swallows clicks
  local events = CreateFrame("Frame")
  events:RegisterEvent("VIGNETTES_UPDATED")
  events:SetScript("OnEvent", function()
    if not WorldMapFrame:IsShown() or GetTime() < nextRebuild then return end
    for i = 1, used do if pool[i]:IsMouseOver() then return end end
    for i = 1, spotsUsed do if spotPool[i]:IsMouseOver() then return end end
    if enhancer.RareMapTooltip and enhancer.RareMapTooltip.IsShown() then return end
    nextRebuild = GetTime() + 1
    Pins.Refresh()
  end)
end

-- Ctrl+Alt+Left-click: hides one rare, chest or event icon until ShowHidden (saved per character store).
function Pins.Hide(entry)
  if not (entry and entry.id) then return end
  local key, hidden = entry.kind .. entry.id, {}
  for other, value in pairs(Q.Get("rareMapHidden")) do hidden[other] = value end
  hidden[key], active[key] = true, nil
  Q.Set("rareMapHidden", hidden)
  if enhancer.RareMapTooltip then enhancer.RareMapTooltip.Hide() end
  Pins.Refresh()
end

function Pins.HiddenCount()
  local count = 0
  for _ in pairs(Q.Get("rareMapHidden")) do count = count + 1 end
  return count
end

function Pins.ShowHidden()
  Q.Set("rareMapHidden", {})
  Pins.Refresh()
end

-- Rebuilds the spawn index from enhancer.RareSpawns on the next refresh.
function Pins.Reindex() byMap = nil end

-- Called by RareAlerts.lua when the master switch changes, and by the three map switches.
function Pins.Apply()
  if Q.Get("nearbyRareAlerts") and (Q.Get("rareMapNpcs") or Q.Get("rareMapContainers") or Q.Get("rareMapEvents")) then
    hook()
  end
  Pins.Refresh()
end
for _, kind in pairs(KINDS) do Q.On(kind.key, Pins.Apply) end

Q.On("rareWishlist",Pins.Refresh)
Q.On("rareFavorites",Pins.Refresh)

-- Quest icons in front: lowers overlapping OneForAll and Enhancer map pins below quest icons.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local map = WorldMapFrame
local Q = FLT and FLT.QoL
if not (Q and Q.Get and Q.On and map and map.IsShown and CreateFrame) then return end

local setting = "mapQuestPinPriority"

local strata = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG", "TOOLTIP" }
local rank = {}
for i, name in ipairs(strata) do rank[name] = i end
local markers = setmetatable({}, { __mode = "k" })
local templates = {
  "QuestPinTemplate", "QuestOfferPinTemplate", "WorldQuestPinTemplate",
  "WorldMap_WorldQuestPinTemplate", "BonusObjectivePinTemplate",
}

local function bounds(frame, owner)
  if not (frame and frame.IsShown and frame:IsShown() and frame.GetRect) then return end
  local x, y, w, h = frame:GetRect()
  if not x or w <= 0 or h <= 0 then return end
  local scaleFrame = frame.GetEffectiveScale and frame or owner
  if not (scaleFrame and scaleFrame.GetEffectiveScale) then return end
  local scale = scaleFrame:GetEffectiveScale()
  return x * scale, y * scale, (x + w) * scale, (y + h) * scale
end

local function addQuest(rects, pin, region)
  local left, bottom, right, top = bounds(region or pin, pin)
  if not left then return end
  local layer = rank[pin:GetFrameStrata()]
  if not layer then return end
  rects[#rects + 1] = { left, bottom, right, top, layer, pin:GetFrameLevel() }
end

-- Townsfolk icons (flight masters, vendors) come from Questie's DrawManualIcon and are no quests.
local function addQuestieIcon(rects, icon)
  if not (icon and icon:IsShown()) or icon.isManualIcon then return end
  addQuest(rects, icon)
  if icon.texture then addQuest(rects, icon, icon.texture) end
  if icon.overlayTexture then addQuest(rects, icon, icon.overlayTexture) end
end

local function addQuestieIcons(rects)
  local loader = rawget(_G, "QuestieLoader")
  local hbd = loader and loader.ImportModule and loader:ImportModule("HBDPins")
  -- Questie 12.21+ parents every icon to one shared layer pin and lists them only through this function.
  if hbd and type(hbd.EnumerateWorldMapIcons) == "function" then
    for icon, layer in hbd.EnumerateWorldMapIcons() do
      if not (layer and layer.IsShown) or layer:IsShown() then addQuestieIcon(rects, icon) end
    end
  elseif hbd and type(hbd.worldmapIconPins) == "table" then
    for icon, pin in pairs(hbd.worldmapIconPins) do
      if pin:IsShown() then addQuestieIcon(rects, icon) end
    end
  elseif type(map.EnumeratePinsByTemplate) == "function" then
    local template = hbd and hbd.worldmapPinTemplate or "HereBeDragonsPins-Questie-WorldMapPin"
    for pin in map:EnumeratePinsByTemplate(template) do addQuestieIcon(rects, pin.icon) end
  end
end

local function overlaps(left, bottom, right, top, quest)
  return left and left < quest[3] and right > quest[1] and bottom < quest[4] and top > quest[2]
end

local function track(pin)
  local layer, level = rank[pin:GetFrameStrata()], pin:GetFrameLevel()
  if not layer then return end
  local original = markers[pin]
  if not original then
    original = { layer = layer, level = level }
    markers[pin] = original
  else
    if layer ~= original.appliedLayer then original.layer = layer end
    if level ~= original.appliedLevel then original.level = level end
  end
  return original
end

-- Enhancer icons use canvas level + offset, below quests unless explicitly raised.
function enhancer.QuestPinPriority(pin, label, offset, inFront)
  local original = track(pin)
  if not original then return end
  if label then original.label = label end
  original.offset = offset
  original.inFront = inFront
end

-- Return the pin's rectangle at its final layer and level.
local function place(pin, original, blockers)
  local left, bottom, right, top = bounds(pin)
  if not left then return end
  local labelLeft, labelBottom, labelRight, labelTop = bounds(original.label, pin)
  local layer, level = original.layer, original.level
  for _, quest in ipairs(blockers) do
    local questLayer, questLevel = quest[5], quest[6]
    if original.inFront then
      if (layer < questLayer or (layer == questLayer and level <= questLevel))
          and overlaps(left, bottom, right, top, quest) then
        layer, level = questLayer, questLevel + 1
      end
    elseif (layer > questLayer or (layer == questLayer and level >= questLevel))
        and (overlaps(left, bottom, right, top, quest)
          or overlaps(labelLeft, labelBottom, labelRight, labelTop, quest)) then
      layer, level = questLayer, math.max(0, questLevel - 1)
      if questLevel == 0 and layer > 1 then
        layer, level = layer - 1, original.level
      end
    end
  end
  if pin:GetFrameStrata() ~= strata[layer] then pin:SetFrameStrata(strata[layer]) end
  if pin:GetFrameLevel() ~= level then pin:SetFrameLevel(level) end
  original.appliedLayer, original.appliedLevel = layer, level
  return { left, bottom, right, top, layer, level }
end

local function refresh()
  if not map:IsShown() then return end
  local enabled = Q.Get(setting)
  local landmarks = FLT.MapLandmarks
  -- OneForAll registers map callbacks that can call its original Refresh directly.
  for _, pin in ipairs(landmarks and landmarks._pool or {}) do
    if pin.entry and pin:IsShown() then track(pin) end
  end
  if not next(markers) then return end
  local rects = {}
  local needQuests = enabled
  if not enabled then
    for pin, original in pairs(markers) do
      if original.inFront and pin:IsShown() then needQuests = true; break end
    end
  end
  if needQuests then
    local quests = FLT.MapQuests
    for _, pin in ipairs(quests and quests._pool or {}) do
      if pin:IsShown() then
        addQuest(rects, pin)
        if pin.badge then addQuest(rects, pin, pin.badge) end
      end
    end
    if type(map.EnumeratePinsByTemplate) == "function" then
      for _, template in ipairs(templates) do
        for pin in map:EnumeratePinsByTemplate(template) do
          addQuest(rects, pin)
        end
      end
    end
    addQuestieIcons(rects)
  end
  -- Blizzard -> OneForAll -> Enhancer -> quests: our icons first, then OneForAll's go under quests and under ours.
  -- Quest pins from the map's own range (~2000) sit far below OneForAll's canvas level (~3000), so a lowered icon of
  -- ours would otherwise end up under OneForAll's icons next to it.
  local base = landmarks and landmarks.Canvas and select(5, landmarks.Canvas())
  local blockers = {}
  local behind = enabled and rects or {}
  for i = 1, #behind do blockers[i] = behind[i] end
  for pin, original in pairs(markers) do
    if original.offset then
      if base then original.level = base + original.offset end
      blockers[#blockers + 1] = place(pin, original, original.inFront and rects or behind)
    end
  end
  for pin, original in pairs(markers) do
    if not original.offset then place(pin, original, blockers) end
  end
end

Q.On(setting, refresh)

-- Providers can acquire and move pins after the map refresh hooks have run.
local elapsed = 0
local watcher = CreateFrame("Frame", nil, map)
watcher:SetScript("OnUpdate", function(_, delta)
  elapsed = elapsed + delta
  if elapsed < 0.1 then return end
  elapsed = 0
  refresh()
end)

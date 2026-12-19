-- Fishing trainers and fishing supply vendors on the world map. Trainers and lure vendors come from OneForAll's data
-- (FLT.PROFESSION_TRAINERS, FLT.REAGENT_SOURCES / REAGENT_VENDORS), so they show before you ever met them; a merchant
-- that sells poles or lures is noted when you visit it: F.Store().npcs[npcID] = { name, map, x, y, items = { itemIDs } }.
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
local LM, map = FLT.MapLandmarks, WorldMapFrame
if not (F and F.Store and F.IsPole and LM and LM.Canvas and map and map.HookScript and map.GetMapID
    and hooksecurefunc and GameTooltip and UnitFactionGroup) then return end
local L, Q = FLT.L, FLT.QoL
local TRAINER_ICON, VENDOR_ICON = "Interface\\Icons\\Trade_Fishing", "Interface\\Icons\\INV_Misc_Food_26"

local function isLure(id)
  for _, lure in ipairs(F.LURES) do if lure[1] == id then return true end end
  return false
end

local function friendly(side)
  local mine = UnitFactionGroup("player")
  return not side or side == "" or side == "AH" or (mine == "Alliance" and side == "A") or (mine == "Horde" and side == "H")
end

-- Pins of one map: { x, y (0-100), name, trainer = true or items = { itemIDs } }.
function F.NPCsOn(mapID)
  local list, seen = {}, {}
  if Q.Get("fishingMapTrainers") then
    for _, t in ipairs(FLT.PROFESSION_TRAINERS and FLT.PROFESSION_TRAINERS.Fishing or {}) do
      if t[5] == mapID and friendly(t[4]) then
        seen[t[1]] = true
        list[#list + 1] = { x = t[6], y = t[7], name = t[2], trainer = true }
      end
    end
  end
  if not Q.Get("fishingMapVendors") then return list end
  local vendors = {}
  local sources, known = FLT.REAGENT_SOURCES or {}, FLT.REAGENT_VENDORS or {}
  for _, lure in ipairs(F.LURES) do
    for _, npc in ipairs(sources[lure[1]] and sources[lure[1]].v or {}) do
      local v = known[npc]
      if v and v[2] == mapID and friendly(v[5]) and not seen[npc] then
        vendors[npc] = vendors[npc] or { x = v[3], y = v[4], name = v[1], items = {} }
        table.insert(vendors[npc].items, lure[1])
      end
    end
  end
  for npc, v in pairs(F.Store().npcs) do
    if v.map == mapID and not seen[npc] then vendors[npc] = { x = v.x, y = v.y, name = v.name, items = v.items } end
  end
  for _, v in pairs(vendors) do list[#list + 1] = v end
  return list
end

-- Notes a merchant that sells poles or lures, where you stand next to it.
local function noteMerchant()
  local guid = UnitGUID("npc")
  local npc = guid and tonumber((select(6, strsplit("-", guid))))
  local mapID = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local pos = npc and mapID and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
  if not pos then return end
  local items = {}
  for i = 1, GetMerchantNumItems() do
    local id = GetMerchantItemID(i)
    if id and (F.IsPole(id) or isLure(id)) then items[#items + 1] = id end
  end
  local x, y = pos:GetXY()
  F.Store().npcs[npc] = #items > 0 and { name = UnitName("npc"), map = mapID, x = x * 100, y = y * 100, items = items } or nil
end

local events = CreateFrame("Frame")
events:RegisterEvent("MERCHANT_SHOW")
events:SetScript("OnEvent", function() FLT.SafeCall("Fishing merchant", noteMerchant) end)

-- Pins -----------------------------------------------------------------------------------------------------------------
local pool, used = {}, 0

local function clear()
  for i = 1, used do
    if GameTooltip:IsOwned(pool[i]) then GameTooltip:Hide() end
    pool[i]:Hide()
  end
  used = 0
end

local function showTip(pin)
  GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
  GameTooltip:SetText(pin.entry.name)
  if pin.entry.trainer then
    GameTooltip:AddLine(L["Fishing trainer"], 0.2, 0.8, 1)
  else
    GameTooltip:AddLine(L["Fishing supplies"], 0.2, 0.8, 1)
    for _, id in ipairs(pin.entry.items or {}) do GameTooltip:AddLine(F.ItemName(id), 1, 1, 1) end
  end
  GameTooltip:Show()
end

local MASK_ROOT = "Interface\\AddOns\\OneForAllEnhancer\\Assets\\"
local function acquire(child)
  used = used + 1
  local pin = pool[used]
  if not pin then
    pin = CreateFrame("Frame", nil, child)
    pin:SetSize(14, 14)
    pin:EnableMouse(true)
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetAllPoints()
    -- Masks cover the inner 56 pixels of each 64-pixel inventory icon.
    pin.icon:SetTexCoord(4 / 64, 60 / 64, 4 / 64, 60 / 64)
    if pin.CreateMaskTexture and pin.icon.AddMaskTexture then
      pin.mask = pin:CreateMaskTexture()
      pin.mask:SetAllPoints(pin.icon)
      pin.icon:AddMaskTexture(pin.mask)
    end
    pin:SetScript("OnEnter", showTip)
    pin:SetScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
    pool[used] = pin
  end
  pin:SetParent(child)
  return pin
end

local function refresh()
  clear()
  if not (Q.Get("fishing") and map:IsShown()) then return end
  local list = F.NPCsOn(map:GetMapID())
  if #list == 0 then return end
  local child, width, height, scale, level = LM.Canvas()
  if not child then return end
  for _, entry in ipairs(list) do
    local pin = acquire(child)
    pin.entry = entry
    pin.icon:SetTexture(entry.trainer and TRAINER_ICON or VENDOR_ICON)
    if pin.mask then
      local name = entry.trainer and "FishingHookMask" or "FishingLureMask"
      pin.mask:SetTexture(MASK_ROOT .. name, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    end
    pin:SetScale(scale)
    pin:SetFrameLevel(level + 6)
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", child, "TOPLEFT", entry.x / 100 * width / scale, -entry.y / 100 * height / scale)
    pin:Show()
    if enhancer.QuestPinPriority then enhancer.QuestPinPriority(pin, nil, 6, Q.Get("fishingMapInFront")) end
  end
end

map:HookScript("OnShow", refresh)
map:HookScript("OnHide", clear)
if map.OnMapChanged then hooksecurefunc(map, "OnMapChanged", refresh) end
if map.OnCanvasScaleChanged then hooksecurefunc(map, "OnCanvasScaleChanged", refresh) end
F.OnChange(function() if map:IsShown() then refresh() end end)
F.Watch({ "fishing", "fishingMapTrainers", "fishingMapVendors", "fishingMapInFront" })

local _, enhancer = ...
local FLT = enhancer.OneForAll
local UI, GV, Who, ES = FLT and FLT.UI, FLT and FLT.GearValue, FLT and FLT.Who, C_EquipmentSet
if not (FLT and FLT.QoL and FLT.CharKey and UI and type(UI.WishStar) == "function" and type(GV) == "table"
  and type(GV.Change) == "function" and type(GV.WithSpec) == "function" and type(Who) == "table"
  and type(ES) == "table" and type(ES.GetEquipmentSetIDs) == "function") then return end
local Q, L = FLT.QoL, FLT.L

-- Set arrows: up to three coloured arrows on Armory item rows, one per saved equipment set, shown when the item is an
-- upgrade for that set with the chosen spec's weights. The comparison is OneForAll's own Gear Value: it reads the worn
-- gear through FLT.Who (its "plan for another character" hook), so for one call Who points at a temporary character
-- that wears the set. OneForAll's settings (spec, own weights) stay the played character's.
local SA = { count = 3 }
enhancer.SetArrows = SA
local TEMP = "OneForAllEnhancer-SetArrows"
local ASSET = (UI.ASSET_ROOT or "Interface\\AddOns\\OneForAll\\Assets\\") .. "icon_arrow_up"
local setsVersion, gearCache = 0, {}
local stars = setmetatable({}, { __mode = "k" })

-- this character's choices: [arrow] = { set = name, spec = Gear Value key or nil for the active spec }
function SA.Slots()
  local all = Q.Get("setArrowSlots")
  return type(all) == "table" and all[FLT.CharKey()] or {}
end
function SA.SetSlot(i, field, value)
  local all, key = {}, FLT.CharKey()
  for k, v in pairs(Q.Get("setArrowSlots") or {}) do all[k] = v end
  local mine = {}
  for j, s in pairs(all[key] or {}) do mine[j] = { set = s.set, spec = s.spec } end
  mine[i] = mine[i] or {}
  mine[i][field] = value
  all[key] = mine
  Q.Set("setArrowSlots", all)
end

local function eachSet(fn)
  for _, id in ipairs(ES.GetEquipmentSetIDs() or {}) do
    local name = ES.GetEquipmentSetInfo(id)
    if name and fn(id, name) then return id end
  end
end
function SA.SetNames()
  local names = {}
  eachSet(function(_, name) names[#names + 1] = name end)
  table.sort(names)
  return names
end
-- "Active spec" first, then OneForAll's specs, own weight profiles and Pawn scales
function SA.Specs()
  local list = { { label = L["Active spec"] } }
  for _, o in ipairs(type(GV.OtherSpecs) == "function" and GV.OtherSpecs() or {}) do list[#list + 1] = o end
  return list
end

local function bagLink(id)
  local C = C_Container
  if not (C and C.GetContainerItemID and C.GetContainerItemLink) then return end
  for bag = 0, tonumber(NUM_BAG_SLOTS) or 4 do
    for slot = 1, C.GetContainerNumSlots(bag) or 0 do
      if C.GetContainerItemID(bag, slot) == id then return C.GetContainerItemLink(bag, slot) end
    end
  end
end
-- the set's gear as OneForAll saves a character's gear ([slot] = link); ignored slots keep what is worn.
-- shortcut: a set item only in the bank counts without its random suffix stats; use GetItemLocations if users report it.
local function setGear(setID)
  if gearCache[setID] then return gearCache[setID] end
  local ids = ES.GetItemIDs and ES.GetItemIDs(setID)
  if type(ids) ~= "table" then return end
  local ignored = ES.GetIgnoredSlots and ES.GetIgnoredSlots(setID) or {}
  local gear = {}
  for slot = 1, 19 do
    local id = ids[slot]
    if ignored[slot] then gear[slot] = GetInventoryItemLink("player", slot)
    elseif type(id) == "number" and id > 0 then
      gear[slot] = GetInventoryItemID("player", slot) == id and GetInventoryItemLink("player", slot) or bagLink(id) or ("item:" .. id)
    end
  end
  gearCache[setID] = gear
  return gear
end

-- Gear Value's change kind ("up", "new", "down", "worn", ...) of an item against arrow i's set, or nil
function SA.Kind(i, id, link)
  local choice = SA.Slots()[i]
  local setID = choice and choice.set and eachSet(function(_, name) return name == choice.set end)
  local chars = type(OneForAllDB) == "table" and OneForAllDB.chars
  if not (setID and type(chars) == "table") or Who.Active() then return end
  local key = choice.spec or (GV.ActiveKey and GV.ActiveKey())
  -- the real gear first: builds the weights and the worn set-bonus counts, which are not kept per spec
  if not key or not GV.Total() then return end
  local gear = setGear(setID)
  if not gear then return end
  -- WithSpec keeps the worn values per spec and forgets them when GV.gen changes: an own gen for the set's gear,
  -- given back right after, so neither OneForAll nor another set sees these values
  local gen = GV.gen
  chars[TEMP] = setmetatable({ gear = gear, cfg = OneForAllCharDB }, { __index = chars[FLT.CharKey()] })
  Who.key, GV.gen = TEMP, "ofae:" .. i .. ":" .. setsVersion .. ":" .. tostring(gen)
  local kind
  pcall(GV.WithSpec, key, function() kind = GV.Change(id, link) end)
  Who.key, GV.gen, chars[TEMP] = nil, gen, nil
  return kind
end

local function draw(star)
  local row = star:GetParent()
  local id = star:IsShown() and type(star.id) == "number" and Q.Get("setArrows") and star.id
  local link = id and type(row.e) == "table" and row.e.id == id and row.e.link or nil
  row.ofaeSetArrows = row.ofaeSetArrows or {}
  for i = 1, SA.count do
    local kind = id and SA.Kind(i, id, link)
    local up = kind == "up" or kind == "new"
    local t = row.ofaeSetArrows[i]
    if up and not t then
      t = row:CreateTexture(nil, "OVERLAY", nil, 7)
      t:SetSize(12, 12)
      FLT.SetTex(t, ASSET)
      t:SetDesaturated(true) -- OneForAll's green arrow, tinted below
      if row.icon then t:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMLEFT", (i - 1) * 10 - 3, -3)
      else t:SetPoint("RIGHT", star, "LEFT", -2 - (i - 1) * 10, 0) end
      row.ofaeSetArrows[i] = t
    end
    if t then
      if up then t:SetVertexColor(unpack(Q.Get("setArrowColor" .. i))) end
      t:SetShown(up)
    end
  end
end

function SA.Refresh()
  gearCache = {}
  for star in pairs(stars) do if star:IsVisible() then draw(star) end end
end

-- every Armory item row has a wishlist star: its SetItem(id) runs whenever the row shows an item. UI.WishStar is
-- OneForAll's (not Blizzard's); it is wrapped because a post-hook cannot see the star it returns.
local wishStar = UI.WishStar
UI.WishStar = function(...)
  local star = wishStar(...)
  if type(star) == "table" and type(star.SetItem) == "function" then
    stars[star] = true
    hooksecurefunc(star, "SetItem", draw)
  end
  return star
end

for _, key in ipairs({ "setArrows", "setArrowSlots", "setArrowColor1", "setArrowColor2", "setArrowColor3" }) do
  Q.On(key, SA.Refresh)
end
local events = CreateFrame("Frame")
events:RegisterEvent("EQUIPMENT_SETS_CHANGED")
events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:SetScript("OnEvent", function(_, event)
  if event == "BAG_UPDATE_DELAYED" then gearCache = {} return end
  if event == "EQUIPMENT_SETS_CHANGED" then setsVersion = setsVersion + 1 end
  SA.Refresh()
end)

-- Fishing in Blizzard's profession window: while it shows Fishing, its recipe list gets our own categories at the end
-- (caught fish, lures, fishing gear). Every entry is a category row, not a recipe, so a click never reaches Blizzard's
-- recipe page; it opens the entry in our journal beside the window instead. Hooks only: SetDataProvider (hooksecurefunc),
-- the list's OnInitializedFrame callback and OnMouseUp (HookScript). No Blizzard script or function is replaced.
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
if not (F and F.JournalFish and F.ProfessionIsFishing and hooksecurefunc and C_Timer) then return end
local L, Q = FLT.L, FLT.QoL
local function N(s) return s end
local MARK = "|TInterface\\Icons\\Trade_Fishing:14:14:0:0:64:64:5:59:5:59|t "
local GREY = "|cffa0a0a0"

local function owned(list)
  local out = {}
  for _, entry in ipairs(list) do if entry.all > 0 or entry.worn then out[#out + 1] = entry end end
  return out
end

local function caughtOfAll(entries)
  local caught = 0
  for _, entry in ipairs(entries) do if entry.caught then caught = caught + 1 end end
  return ("%d / %d"):format(caught, #entries)
end

-- Our categories: id (negative, never a game category), heading, entries for the search text, the count beside the heading.
local GROUPS = {
  { id = -7100, label = N"Caught fish", entries = F.JournalFish, count = caughtOfAll },
  { id = -7101, label = N"Lures", entries = function(search) return owned(F.JournalLures(search)) end },
  { id = -7102, label = N"Fishing gear", entries = function(search) return owned(F.JournalGear(search)) end },
}

local function heading(group, entries)
  local count = group.count and group.count(entries) or tostring(#entries)
  return MARK .. L[group.label] .. "  " .. GREY .. count .. "|r"
end

local function label(entry)
  local icon = C_Item.GetItemIconByID and C_Item.GetItemIconByID(entry.id)
  local text = (icon and ("|T%s:16|t "):format(icon) or "") .. entry.name
  if entry.kind == "fish" then
    if not entry.caught then return "|cff808080" .. text .. "|r" end
    return text .. "  " .. GREY .. "x" .. entry.qty .. "|r"
  end
  return entry.bonus and (text .. "  " .. GREY .. "+" .. entry.bonus .. "|r") or text
end

local function byOrder(a, b)
  return a:GetData().categoryInfo.uiOrder < b:GetData().categoryInfo.uiOrder
end

local function page() return ProfessionsFrame and ProfessionsFrame.CraftingPage end

-- listed: the data provider we filled; inserted[groupID]: our top node in it; folded[groupID]: collapsed by the player
local listed, inserted, folded = nil, {}, {}

local function takeOut()
  local root = listed and listed:GetRootNode()
  for id, node in pairs(inserted) do
    folded[id] = node:IsCollapsed()
    if root then root:Remove(node) end
  end
  inserted = {}
end

local function category(name, id, order)
  return { name = name, categoryID = id, uiOrder = order, hasProgressBar = false, unlearned = false }
end

local function fill()
  takeOut()
  if not (listed and Q.Get("fishing") and Q.Get("fishingProfessionList") and F.ProfessionIsFishing()) then return end
  local list = page().RecipeList
  local search = list.SearchBox and list.SearchBox:GetText() or ""
  local root = listed:GetRootNode()
  for order, group in ipairs(GROUPS) do
    local entries = group.entries(search)
    if #entries > 0 then
      local node = root:Insert({ group = 2, categoryInfo = category(heading(group, entries), group.id, 9000 + order) })
      node:SetSortComparator(byOrder, false, true)
      for i, entry in ipairs(entries) do
        node:Insert({ ofae = { kind = entry.kind, id = entry.id }, categoryInfo = category(label(entry), group.id * 100000 - i, i) })
      end
      if folded[group.id] then node:SetCollapsed(true) end
      inserted[group.id] = node
    end
  end
end

local function refill()
  local box = page() and page().RecipeList and page().RecipeList.ScrollBox
  if not (box and listed and box:GetDataProvider() == listed) then return end
  FLT.SafeCall("Fishing profession list", fill)
end

-- A click on one of our rows opens it in the journal; Blizzard's own rows are left alone.
local function onFrame(_, frame)
  if frame.ofaeFishing then return end
  frame.ofaeFishing = true
  frame:HookScript("OnMouseUp", function(self, button)
    if button ~= "LeftButton" or not self.GetElementData then return end
    local node = self:GetElementData()
    local data = node and node.GetData and node:GetData()
    local entry = data and data.ofae
    if entry and F.ShowJournalEntry then F.ShowJournalEntry(entry.kind, entry.id) end
  end)
end

local hooked = false
local function hook()
  local p = page()
  local box = p and p.RecipeList and p.RecipeList.ScrollBox
  if hooked or not (box and box.SetDataProvider and box.RegisterCallback and ScrollBoxListMixin) then return end
  hooked = true
  hooksecurefunc(box, "SetDataProvider", function(_, provider)
    if type(provider) ~= "table" or provider == listed then return end
    listed, inserted = provider, {}
    if F.ProfessionIsFishing() then FLT.SafeCall("Fishing profession list", fill) end
  end)
  box:RegisterCallback(ScrollBoxListMixin.Event.OnInitializedFrame, onFrame, F)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("TRADE_SKILL_SHOW")
events:SetScript("OnEvent", hook)

-- New catches, a toggle or the item data arriving: our part of the list is built again, at most twice a second
local pending = false
F.OnChange(function()
  if pending or not (ProfessionsFrame and ProfessionsFrame:IsShown()) then return end
  pending = true
  C_Timer.After(0.5, function() pending = false; refill() end)
end)
F.Watch({ "fishing", "fishingProfessionList", "fishingJournalMissing", "fishingJournalJunk", "fishingJournalSort" })

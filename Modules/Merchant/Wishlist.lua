-- Wishlist helpers for OneForAll's gear planner, including the optional Auctionator shopping list sync.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.ToggleWishlist) then return end -- extends OneForAll's wishlist
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL

function UI.EnchantWishKey(enchant)
  return "ench:" .. (enchant.s and ("s" .. enchant.s) or ("i" .. tostring(enchant.i)))
end

local function wishlist()
  if FLT.Wishlist then return FLT.Wishlist() end -- OneForAll 6.7+: per character in its account data
  return OneForAllCharDB and OneForAllCharDB.wishlist or {}
end

-- the played character's own list: FLT.Wishlist() follows the character the gear planner plans for
local function ownWishlist()
  local own = FLT.Chars and FLT.Chars.Wishlist and FLT.CharKey and FLT.Chars.Wishlist(FLT.CharKey())
  return own or wishlist()
end

local syncEvents = CreateFrame("Frame")
local pendingItems = {}
local syncScheduled
local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local function sameSearches(left, right)
  if type(right) ~= "table" or #left ~= #right then return false end
  for index, term in ipairs(left) do
    if term ~= right[index] then return false end
  end
  return true
end

local function wishItems()
  local wishes, itemIDs = ownWishlist(), {}
  for id, wished in pairs(wishes) do
    if wished and type(id) == "number" and id > 0 then itemIDs[id] = true end
  end
  for _, enchant in ipairs(FLT.ENCHANT_OPTIONS or {}) do
    if enchant.i and wishes[UI.EnchantWishKey(enchant)] then itemIDs[enchant.i] = true end
  end

  return itemIDs
end

function enhancer.WishPrices()
  local lines,total,unknown={},0,false
  local source=FLT.SkillUp
  for id in pairs(wishItems()) do
    local count=(C_Item and C_Item.GetItemCount or GetItemCount)(id,true)
    if count==0 then
      local name,_,_,_,_,_,_,_,_,_,_,_,_,bind=getItemInfo(id)
      if name and (bind==0 or bind==2 or bind==3) then
        local price,kind
        if source and source.AHPriceSrc then price,kind=source.AHPriceSrc(id) end
        local age=kind=="auctionator" and source.AHAge and source.AHAge(id)
        if price and price>0 then total=total+price else unknown=true; price=nil end
        lines[#lines+1]=("%s   %s   %s"):format(name,price and GetCoinText(price) or "?",age and L["%d days"]:format(age) or "?")
      elseif not name or bind==nil then
        if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        lines[#lines+1]="#"..id.." ?"
        unknown=true
      end
    end
  end
  table.sort(lines)
  lines[#lines+1]=L["Total: %s"]:format((unknown and total==0) and "?" or GetCoinText(total)..(unknown and " + ?" or ""))
  return table.concat(lines,"\n")
end

local function syncAuctionator()
  pendingItems = {}
  syncEvents:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
  local db = OneForAllCharDB
  if not (Q.Get("wishlistAuctionatorSync") and db and IsLoggedIn()) then return end

  local api = Auctionator and Auctionator.API and Auctionator.API.v1
  local manager = Auctionator and Auctionator.Shopping and Auctionator.Shopping.ListManager
  if not (api and api.ConvertToSearchString and manager and manager.GetIndexForName
      and manager.GetByName and manager.GetUnusedName and manager.Create and getItemInfo) then return end

  local player, realm = UnitFullName("player")
  if not player then return end
  if not realm or realm == "" then realm = GetRealmName() end
  local baseName = "OFA Wishlist — " .. player .. ((realm and realm ~= "") and ("-" .. realm) or "")

  local itemIDs=wishItems()

  local searches, seen = {}, {}
  syncEvents:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  for id in pairs(itemIDs) do
    local name, _, _, _, _, _, _, _, _, _, _, _, _, bind = getItemInfo(id)
    if name and (bind == 0 or bind == 2 or bind == 3) then
      local term = api.ConvertToSearchString("OneForAllEnhancer", { searchString = name, isExact = true })
      if not seen[term] then
        seen[term] = true
        searches[#searches + 1] = term
      end
    elseif (not name or bind == nil)
        and (not (C_Item and C_Item.DoesItemExistByID) or C_Item.DoesItemExistByID(id)) then
      pendingItems[id] = true
    end
  end
  if next(pendingItems) then return end
  syncEvents:UnregisterEvent("GET_ITEM_INFO_RECEIVED")
  table.sort(searches)

  -- kept by GUID: on WoW Forever characters with the same first name share OneForAllCharDB
  local record = enhancer.CharData(db, "enhancerAuctionatorWishlist")
  if not record then return end
  local name, list
  if type(record.name) == "string" and manager:GetIndexForName(record.name) then
    local candidate = manager:GetByName(record.name)
    if not (candidate.GetAllItems and candidate.ClearItems and candidate.AppendItems) then return end
    local held = candidate:GetAllItems()
    table.sort(held)
    if sameSearches(held, record.searches) then
      if sameSearches(held, searches) then return end
      name, list = record.name, candidate
    end
  end
  if not list then
    if #searches == 0 then return end
    name = manager:GetUnusedName(baseName)
    manager:Create(name)
    list = manager:GetByName(name)
    if not (list.ClearItems and list.AppendItems) then return end
  end

  -- The public import API selects the list and may start an auction search.
  list:ClearItems()
  list:AppendItems(searches)
  record.name, record.searches = name, searches
end

local function scheduleAuctionatorSync()
  if syncScheduled then return end
  syncScheduled = true
  C_Timer.After(0, function()
    syncScheduled = nil
    FLT.SafeCall("Wishlist Auctionator", syncAuctionator)
  end)
end

syncEvents:RegisterEvent("PLAYER_LOGIN")
syncEvents:RegisterEvent("ADDON_LOADED")
syncEvents:SetScript("OnEvent", function(_, event, id, success)
  if event == "PLAYER_LOGIN" or (event == "ADDON_LOADED" and id == "Auctionator")
      or (event == "GET_ITEM_INFO_RECEIVED" and success and pendingItems[id]) then
    scheduleAuctionatorSync()
  end
end)
if IsLoggedIn() then scheduleAuctionatorSync() end
Q.On("wishlistAuctionatorSync", scheduleAuctionatorSync)

local function wishlistChanged()
  UI.RefreshWishlistOverview()
  if Q.Get("wishlistAuctionatorSync") then scheduleAuctionatorSync() end
end

hooksecurefunc(FLT, "ToggleWishlist", wishlistChanged)
Q.On("wishlistGroupSources", UI.RefreshWishlistOverview)

local confirm = UI.Confirm
function UI.Confirm(text, onYes, label, ...)
  if label == L["Clear all"] or label == L["Clear smart"] then
    return confirm(text, function(...)
      onYes(...)
      wishlistChanged()
    end, label, ...)
  end
  return confirm(text, onYes, label, ...)
end

local create = UI.CreateGearPlanner
function UI.CreateGearPlanner(parent)
  if not Q.Get("wishlistOverview") then return create(parent) end
  local tabLabels = {[L["Suggested"]] = true, [L["Cheap Upgrades"]] = true,
    [L["BiS List"]] = true, [L["Wishlist"]] = true}
  local createdTabs = {}
  -- OneForAll makes the planner tabs with UI.TabButton, or UI.GoldButton when that is missing
  local goldButton, tabButton = UI.GoldButton, UI.TabButton
  local function watch(make)
    return make and function(owner, label, ...)
      local button = make(owner, label, ...)
      if tabLabels[label] then createdTabs[button] = label end
      return button
    end
  end
  UI.GoldButton, UI.TabButton = watch(goldButton), watch(tabButton)
  local ok, frame = pcall(create, parent)
  UI.GoldButton, UI.TabButton = goldButton, tabButton
  if not ok then error(frame, 0) end
  local search = frame.searchBox
  if not search then return frame end
  local right = search:GetParent()
  local wishTab
  for tab, label in pairs(createdTabs) do
    if tab:GetParent() == right and label == L["Wishlist"] then wishTab = tab; break end
  end
  if not wishTab then return frame end
  local button = UI.GoldButton(right, L["Overview"], 96, 20, nil, 11)
  enhancer.Settings.Hint(button, L["Wishlist"], L["Shows all wishlist entries together. Group by source to sort them by dungeon or profession."])
  button:SetPoint("TOPRIGHT", -32, -76)
  button:Hide()
  button:SetScript("OnClick", function()
    search:ClearFocus()
    UI.OpenWishlistOverview(right, wishlist, function() frame:Refresh() end)
  end)
  hooksecurefunc(search, "SetPoint", function(self, point, x, y)
    if button:IsShown() and point == "TOPRIGHT" and x == -32 and y == -76 then
      self:ClearAllPoints()
      self:SetPoint("TOPLEFT", 16, -76)
      self:SetPoint("RIGHT", button, "LEFT", -8, 0)
    end
  end)
  for tab in pairs(createdTabs) do
    if tab:GetParent() == right then
      local onClick = tab:GetScript("OnClick")
      tab:SetScript("OnClick", function(self, ...)
        button:SetShown(self == wishTab)
        if self ~= wishTab then UI.HideInlineWishlistOverview() end
        onClick(self, ...)
      end)
    end
  end
  frame:HookScript("OnHide", UI.HideInlineWishlistOverview)
  return frame
end

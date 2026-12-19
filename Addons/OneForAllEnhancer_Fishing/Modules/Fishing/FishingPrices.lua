-- Fishing prices and stock: vendor price from the item data, auction price from the price addon OneForAll already
-- asks (Auctionator or TSM, FLT.SkillUp.AHPrice), and a daily auction price history of what you caught.
--   F.Store().prices[itemID][day] = copper   day = days since 1970 (local clock); kept for fishingPriceDays days
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
if not (F and F.Store and time and C_Timer) then return end
local Q = FLT.QoL
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemCount = (C_Item and C_Item.GetItemCount) or GetItemCount

function F.VendorPrice(id)
  local price = GetItemInfo and select(11, GetItemInfo(id))
  return price and price > 0 and price or nil
end

function F.AuctionPrice(id)
  local SU = FLT.SkillUp
  local ok, price = pcall(function() return SU and SU.AHPrice and SU.AHPrice(id) end)
  return ok and type(price) == "number" and price > 0 and price or nil
end

-- Value of one item by the chosen source: auction (else vendor), vendor, or the higher of both.
function F.Value(id)
  local source, vendor, auction = Q.Get("fishingValueSource"), F.VendorPrice(id), F.AuctionPrice(id)
  if source == "vendor" then return vendor end
  if source == "best" then return math.max(vendor or 0, auction or 0) > 0 and math.max(vendor or 0, auction or 0) or nil end
  return auction or vendor
end

-- Value of a list { [itemID] = quantity }.
function F.ValueOf(list)
  local total = 0
  for id, qty in pairs(list or {}) do total = total + (F.Value(id) or 0) * qty end
  return total
end

-- In the bags, and in the bags and bank together (the bank as seen at the last visit).
function F.Stock(id)
  if not GetItemCount then return 0, 0 end
  return GetItemCount(id) or 0, GetItemCount(id, true) or 0
end

function F.Money(copper)
  copper = math.floor((copper or 0) + 0.5)
  if Q.Money then return Q.Money(copper) end
  return GetCoinTextureString and GetCoinTextureString(copper) or tostring(copper)
end

function F.Today() return math.floor(time() / 86400) end

-- History of one item, oldest first: { { day, copper } }.
function F.PriceHistory(id)
  local list = {}
  for day, price in pairs(F.Store().prices[id] or {}) do list[#list + 1] = { day, price } end
  table.sort(list, function(a, b) return a[1] < b[1] end)
  return list
end

local function sample()
  if not Q.Get("fishingPriceHistory") then return end
  local store, today = F.Store(), F.Today()
  local oldest = today - (Q.Get("fishingPriceDays") or 30)
  for id in pairs(store.fish) do
    local price = F.AuctionPrice(id)
    local days = store.prices[id] or {}
    if price then days[today] = price end
    for day in pairs(days) do if day < oldest then days[day] = nil end end
    store.prices[id] = next(days) and days or nil
  end
end
F.SamplePrices = sample

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
pcall(events.RegisterEvent, events, "AUCTION_HOUSE_CLOSED")
events:SetScript("OnEvent", function(_, event)
  -- after login the price addon needs a moment; after the auction house it has just scanned
  C_Timer.After(event == "PLAYER_LOGIN" and 20 or 2, function() FLT.SafeCall("Fishing prices", sample) end)
end)

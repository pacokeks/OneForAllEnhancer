-- Fishing journal window, the right side: the details of the chosen entry. FishingJournalView.lua builds the window,
-- takes this pane over through enhancer.FishingJournalPane and removes that table again.
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
if not (F and F.JournalFish and F.FishGoal and FLT.NewFS and FLT.UI and FLT.UI.GoldButton) then return end
local L, Q = FLT.L, FLT.QoL
local PANE_W, DETAIL_X = 336, 350
local AQUA = { 0.2, 0.8, 1 }

local function text(parent, font, color)
  local fs = FLT.NewFS(parent, nil, "OVERLAY", font or "GameFontHighlightSmall")
  fs:SetJustifyH("LEFT")
  if color then fs:SetTextColor(color[1], color[2], color[3]) end
  return fs
end

local function itemColor(id)
  local quality, colorOf = F.Quality(id), C_Item.GetItemQualityColor or GetItemQualityColor
  local r, g, b
  if quality and colorOf then r, g, b = colorOf(quality) end
  if r then return r, g, b end
  return 1, 1, 1
end

local function percent(share) return ("%d %%"):format(math.floor(share * 100 + 0.5)) end

local function icon(entry)
  if entry.kind == "zone" then return "Interface\\Icons\\INV_Misc_Map_01" end
  if entry.kind == "session" then return "Interface\\Icons\\INV_Misc_PocketWatch_01" end
  return C_Item.GetItemIconByID and C_Item.GetItemIconByID(entry.id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Detail pane: a cursor that stacks pooled lines, bars and a chart --------------------------------------------------------
local detail = { y = 0, used = {}, text = text, itemColor = itemColor, percent = percent, iconOf = icon }

local function pooled(kind, make)
  detail.pool = detail.pool or {}
  detail.pool[kind] = detail.pool[kind] or {}
  local n = (detail.used[kind] or 0) + 1
  detail.used[kind] = n
  local item = detail.pool[kind][n]
  if not item then item = make(); detail.pool[kind][n] = item end
  return item
end

function detail.clear()
  for _, items in pairs(detail.pool or {}) do
    for _, item in ipairs(items) do item:Hide() end
  end
  detail.used, detail.y = {}, -64
end

function detail.pair(label, value)
  local left = pooled("left", function() return text(detail.box) end)
  local right = pooled("right", function() local fs = text(detail.box); fs:SetJustifyH("RIGHT"); return fs end)
  left:ClearAllPoints(); left:SetPoint("TOPLEFT", 0, detail.y); left:SetText(label); left:SetTextColor(0.75, 0.75, 0.75); left:Show()
  right:ClearAllPoints(); right:SetPoint("TOPRIGHT", 0, detail.y); right:SetText(value); right:Show()
  detail.y = detail.y - 16
end

function detail.heading(label)
  detail.y = detail.y - 8
  local fs = pooled("heading", function() return text(detail.box, "GameFontNormal", AQUA) end)
  fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", 0, detail.y); fs:SetText(label); fs:Show()
  detail.y = detail.y - 18
end

function detail.note(label)
  local fs = pooled("note", function()
    local n = text(detail.box, "GameFontDisableSmall")
    n:SetWidth(PANE_W)
    return n
  end)
  fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", 0, detail.y); fs:SetText(label); fs:Show()
  detail.y = detail.y - math.max(14, fs:GetStringHeight() + 4)
end

-- A bar row: label on the left, the share as a bar behind it, the number on the right.
function detail.bar(label, share, right)
  local holder = pooled("bar", function()
    local f = CreateFrame("Frame", nil, detail.box)
    f:SetHeight(16)
    f.back = f:CreateTexture(nil, "BACKGROUND")
    f.back:SetAllPoints()
    f.back:SetColorTexture(1, 1, 1, 0.04)
    f.fill = f:CreateTexture(nil, "BORDER")
    f.fill:SetPoint("TOPLEFT"); f.fill:SetPoint("BOTTOMLEFT")
    f.fill:SetColorTexture(AQUA[1], AQUA[2], AQUA[3], 0.28)
    f.left = text(f); f.left:SetPoint("LEFT", 4, 0)
    f.right = text(f); f.right:SetPoint("RIGHT", -4, 0)
    return f
  end)
  holder:ClearAllPoints()
  holder:SetPoint("TOPLEFT", 0, detail.y); holder:SetPoint("TOPRIGHT", 0, detail.y)
  local width = PANE_W
  holder.fill:SetWidth(math.max(1, width * math.min(1, share)))
  holder.left:SetText(label); holder.right:SetText(right)
  holder:Show()
  detail.y = detail.y - 18
end

-- The auction price per day as bars, newest on the right; the hover shows the day and price.
function detail.chart(history)
  local holder = pooled("chart", function()
    local f = CreateFrame("Frame", nil, detail.box)
    f:SetHeight(70)
    f.bars = {}
    f.top = text(f, "GameFontDisableSmall"); f.top:SetPoint("TOPRIGHT", 0, 12)
    return f
  end)
  holder:ClearAllPoints()
  holder:SetPoint("TOPLEFT", 0, detail.y - 12); holder:SetPoint("TOPRIGHT", 0, detail.y - 12)
  local days = Q.Get("fishingPriceDays") or 30
  local width, highest = (PANE_W) / days, 1
  for _, day in ipairs(history) do highest = math.max(highest, day[2]) end
  local today = F.Today()
  for _, bar in ipairs(holder.bars) do bar:Hide() end
  for i, day in ipairs(history) do
    local bar = holder.bars[i]
    if not bar then
      bar = CreateFrame("Frame", nil, holder)
      bar.fill = bar:CreateTexture(nil, "ARTWORK")
      bar.fill:SetAllPoints()
      bar.fill:SetColorTexture(AQUA[1], AQUA[2], AQUA[3], 0.7)
      bar:EnableMouse(true)
      bar:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(date("%d.%m.", self.day * 86400 + 43200))
        GameTooltip:AddLine(F.Money(self.price), 1, 1, 1)
        GameTooltip:Show()
      end)
      bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
      holder.bars[i] = bar
    end
    local slot = days - (today - day[1]) - 1
    bar.day, bar.price = day[1], day[2]
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", math.max(0, slot) * width, 0)
    bar:SetSize(math.max(1, width - 1), math.max(1, 70 * day[2] / highest))
    bar:Show()
  end
  holder.top:SetText(F.Money(highest))
  holder:Show()
  detail.y = detail.y - 90
end

-- A number with a minus and a plus button; onStep(by) gets -5 or 5, with Shift held -1 or 1.
function detail.stepper(label, value, onStep)
  local holder = pooled("stepper", function()
    local f = CreateFrame("Frame", nil, detail.box)
    f:SetHeight(20)
    f.left = text(f); f.left:SetPoint("LEFT"); f.left:SetTextColor(0.75, 0.75, 0.75)
    f.plus = FLT.UI.GoldButton(f, "+", 24, 18, nil, 11); f.plus:SetPoint("RIGHT")
    f.value = text(f); f.value:SetPoint("RIGHT", f.plus, "LEFT", -4, 0); f.value:SetWidth(40); f.value:SetJustifyH("CENTER")
    f.minus = FLT.UI.GoldButton(f, "-", 24, 18, nil, 11); f.minus:SetPoint("RIGHT", f.value, "LEFT", -4, 0)
    for button, sign in pairs({ [f.plus] = 1, [f.minus] = -1 }) do
      enhancer.Settings.Hint(button, nil, L["Changes the number by 5, with Shift held by 1."])
      button:SetScript("OnClick", function() f.onStep(sign * (IsShiftKeyDown() and 1 or 5)) end)
    end
    return f
  end)
  holder:ClearAllPoints()
  holder:SetPoint("TOPLEFT", 0, detail.y); holder:SetPoint("TOPRIGHT", 0, detail.y)
  holder.onStep = onStep
  holder.left:SetText(label); holder.value:SetText(value)
  holder:Show()
  detail.y = detail.y - 22
end

local function dateText(t) return t and date("%d.%m.%Y", t) or "-" end

local function showFish(entry)
  local caught = entry.caught
  detail.sub:SetText(caught and L["%d times, %d in all"]:format(caught.catches, caught.qty) or L["Not caught yet"])
  if caught then
    detail.pair(L["First caught"], dateText(caught.first))
    detail.pair(L["Last caught"], dateText(caught.last))
  end
  local vendor, auction = F.VendorPrice(entry.id), F.AuctionPrice(entry.id)
  detail.heading(L["Value"])
  detail.pair(L["Vendor"], vendor and F.Money(vendor) or "-")
  detail.pair(L["Auction"], auction and F.Money(auction) or "-")
  local bags, all = F.Stock(entry.id)
  detail.pair(L["In bags / with bank"], ("%d / %d"):format(bags, all))
  if all > 0 and F.Value(entry.id) then detail.pair(L["Worth of your stock"], F.Money(F.Value(entry.id) * all)) end
  if Q.Get("fishingGoals") then
    detail.stepper(L["Session goal"], F.FishGoal(entry.id), function(by) F.SetFishGoal(entry.id, F.FishGoal(entry.id) + by) end)
  end
  detail.heading(L["Where"])
  local zones = F.ZonesOf(entry.id)
  for i, zone in ipairs(zones) do
    if i > 6 then break end
    detail.bar(zone.name, zone.share, percent(zone.share))
  end
  if #zones == 0 then
    local where = type(entry.where) == "string" and entry.where
    if where and FLT.ZoneName then
      local names = {}
      for name in where:gmatch("[^,]+") do names[#names + 1] = FLT.ZoneName(name:match("^%s*(.-)%s*$")) end
      where = table.concat(names, ", ")
    end
    detail.note(where and L["Can be fished in: %s"]:format(where) or L["No zone known yet."])
  end
  local history = F.PriceHistory(entry.id)
  if #history > 0 then
    detail.heading(L["Auction price, last %d days"]:format(Q.Get("fishingPriceDays") or 30))
    detail.chart(history)
  end
end

-- Casts that brought nothing, once there are any.
local function lostLine(counts)
  if (counts.escaped or 0) + (counts.empty or 0) > 0 then
    detail.pair(L["Escaped / nothing hooked"], ("%d / %d"):format(counts.escaped or 0, counts.empty or 0))
  end
end

local function showSession(entry)
  local period = entry.period
  detail.sub:SetText(L["%d casts, %d catches (%s)"]:format(period.casts, period.catches, percent(period.catches / math.max(1, period.casts))))
  detail.pair(L["Time"], ("%d:%02d:%02d"):format(period.time / 3600, period.time % 3600 / 60, period.time % 60))
  lostLine(period)
  local value = F.ValueOf(period.fish)
  detail.pair(L["Value"], F.Money(value))
  if period.time >= 60 then detail.pair(L["Per hour"], F.Money(value * 3600 / period.time)) end
  detail.heading(L["Fish"])
  local fish, total = F.FishOf(period), 0
  for _, caught in ipairs(fish) do total = total + caught.qty end
  for i, caught in ipairs(fish) do
    if i > 12 then break end
    detail.bar(("|T%s:14|t %s"):format(icon({ id = caught.id }), F.ItemName(caught.id)), caught.qty / total, "x" .. caught.qty)
  end
end

local function showZone(entry)
  local zone = entry.zone
  detail.sub:SetText(L["%d casts, %d catches (%s)"]:format(zone.casts, zone.catches, percent(zone.catches / math.max(1, zone.casts))))
  lostLine(zone)
  detail.heading(L["What bites here"])
  for i, fish in ipairs(F.FishOf(zone)) do
    if i > 12 then break end
    local share = fish.qty / math.max(1, zone.catches)
    detail.bar(("|T%s:14|t %s"):format(icon({ id = fish.id }), F.ItemName(fish.id)), share, percent(share))
  end
end

local function showItem(entry)
  detail.sub:SetText(entry.bonus and L["+%d fishing skill"]:format(entry.bonus) or "")
  if entry.worn then detail.pair(L["Worn"], L["Yes"]) end
  detail.pair(L["In bags / with bank"], ("%d / %d"):format(entry.bags, entry.all))
  if entry.kind == "lure" then detail.pair(L["Applied"], L["%d times"]:format(entry.uses)) end
  detail.pair(L["Auction"], entry.value and F.Money(entry.value) or "-")
end

function detail.show(entry)
  detail.clear()
  detail.icon:SetShown(entry ~= nil)
  if not entry then
    detail.name:SetText(L["Choose an entry on the left."])
    detail.name:SetTextColor(0.75, 0.75, 0.75)
    detail.sub:SetText("")
    return
  end
  detail.icon:SetTexture(icon(entry))
  detail.icon:SetDesaturated(entry.kind == "fish" and not entry.caught)
  detail.name:SetText(entry.name)
  if entry.kind == "zone" or entry.kind == "session" then detail.name:SetTextColor(1, 0.82, 0) else detail.name:SetTextColor(itemColor(entry.id)) end
  local show = { fish = showFish, zone = showZone, session = showSession }
  local paint = show[entry.kind] or showItem
  paint(entry)
end

-- The empty pane in the window; detail.show fills it.
function detail.build(frame)
  detail.box = CreateFrame("Frame", nil, frame)
  detail.box:SetPoint("TOPLEFT", DETAIL_X, -50)
  detail.box:SetPoint("BOTTOMRIGHT", -14, 12)
  detail.icon = detail.box:CreateTexture(nil, "ARTWORK")
  detail.icon:SetSize(40, 40)
  detail.icon:SetPoint("TOPLEFT")
  detail.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  detail.name = text(detail.box, "GameFontNormalLarge")
  detail.name:SetPoint("TOPLEFT", 48, -2)
  detail.name:SetPoint("RIGHT")
  detail.sub = text(detail.box, "GameFontHighlightSmall")
  detail.sub:SetPoint("TOPLEFT", 48, -24)
end

enhancer.FishingJournalPane = detail

-- Fishing journal window: tabs Fish / Zones / Lures / Gear, a searchable list on the left and the details of the chosen
-- entry on the right (numbers, zones as bars, the auction price of the last days as a bar chart). It opens beside
-- Blizzard's profession window while Fishing is shown there (a button on that window), from the session window, or with
-- /ofafishing. Blizzard's recipe list is never touched.
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
local UI = FLT.UI
if not (F and F.JournalFish and UI and UI.FramedPanel and UI.GoldButton and UI.CardRow and UI.CloseButton
    and UI.AutoHideScrollBar and UI.OpenDropDown and FLT.NewFS and FLT.SkinBlizz) then return end
local L, Q = FLT.L, FLT.QoL
local function N(s) return s end
local WIDTH, HEIGHT, LIST_W, ROW_H, DETAIL_X = 660, 470, 270, 26, 300
local AQUA = { 0.2, 0.8, 1 }
local TABS = { { key = "fish", label = N"Fish" }, { key = "zone", label = N"Zones" }, { key = "lure", label = N"Lures" },
  { key = "gear", label = N"Gear" } }
local SORTS = { { key = "count", label = N"Most caught" }, { key = "value", label = N"Most valuable" },
  { key = "last", label = N"Caught last" }, { key = "name", label = N"Name" } }

local frame, tab, selected = nil, "fish", nil
local rows, list = {}, {}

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
  return C_Item.GetItemIconByID and C_Item.GetItemIconByID(entry.id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Detail pane: a cursor that stacks pooled lines, bars and a chart --------------------------------------------------------
local detail = { y = 0, used = {} }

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
    n:SetWidth(WIDTH - DETAIL_X - 24)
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
  local width = WIDTH - DETAIL_X - 24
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
  local width, highest = (WIDTH - DETAIL_X - 24) / days, 1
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

local function showZone(entry)
  local zone = entry.zone
  detail.sub:SetText(L["%d casts, %d catches (%s)"]:format(zone.casts, zone.catches, percent(zone.catches / math.max(1, zone.casts))))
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

local function showDetail()
  detail.clear()
  local entry = selected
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
  if entry.kind == "zone" then detail.name:SetTextColor(1, 0.82, 0) else detail.name:SetTextColor(itemColor(entry.id)) end
  if entry.kind == "fish" then showFish(entry) elseif entry.kind == "zone" then showZone(entry) else showItem(entry) end
end

-- List -------------------------------------------------------------------------------------------------------------------
local function rightText(entry)
  if entry.kind == "fish" then
    if not entry.caught then return "|cff808080-|r" end
    if Q.Get("fishingJournalSort") == "value" and entry.value then return F.Money(entry.value) end
    return tostring(entry.qty)
  elseif entry.kind == "zone" then
    return percent(entry.zone.catches / math.max(1, entry.zone.casts))
  end
  return entry.bonus and ("+" .. entry.bonus) or ""
end

local function row(i)
  local r = rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, frame.child)
  r:SetSize(LIST_W - 4, ROW_H - 2)
  r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  r.card = UI.CardRow(r)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(20, 20)
  r.icon:SetPoint("LEFT", 4, 0)
  r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  r.name = text(r)
  r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
  r.name:SetWidth(LIST_W - 100)
  r.name:SetWordWrap(false)
  r.right = text(r)
  r.right:SetJustifyH("RIGHT")
  r.right:SetPoint("RIGHT", -6, 0)
  r:SetScript("OnClick", function(self)
    if IsModifiedClick and IsModifiedClick() and self.entry.kind ~= "zone" and HandleModifiedItemClick then
      local link = select(2, (C_Item.GetItemInfo or GetItemInfo)(self.entry.id))
      if link and HandleModifiedItemClick(link) then return end
    end
    selected = self.entry
    F.RefreshJournal()
  end)
  r:SetScript("OnEnter", function(self)
    if self.entry.kind == "zone" then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(self.entry.id)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = r
  return r
end

local builders = { fish = F.JournalFish, zone = F.JournalZones, lure = F.JournalLures, gear = F.JournalGear }

function F.RefreshJournal()
  if not (frame and frame:IsShown()) then return end
  list = builders[tab](frame.search:GetText())
  local keep
  for i, entry in ipairs(list) do
    local r = row(i)
    r.entry = entry
    r.icon:SetTexture(icon(entry))
    local missing = entry.kind == "fish" and not entry.caught or (entry.kind ~= "fish" and entry.kind ~= "zone" and entry.all == 0 and not entry.worn)
    r.icon:SetDesaturated(missing)
    r.name:SetText(entry.name)
    if missing then r.name:SetTextColor(0.5, 0.5, 0.5)
    elseif entry.kind == "zone" then r.name:SetTextColor(1, 1, 1)
    else r.name:SetTextColor(itemColor(entry.id)) end
    r.right:SetText(rightText(entry))
    local isSelected = selected and selected.kind == entry.kind and selected.id == entry.id
    if isSelected then keep = entry end
    r.card:SetSelected(isSelected)
    r:Show()
  end
  for i = #list + 1, #rows do rows[i]:Hide() end
  frame.child:SetHeight(math.max(1, #list * ROW_H))
  selected = keep
  frame.empty:SetShown(#list == 0)
  for _, t in ipairs(frame.tabs) do t:SetActive(t.key == tab) end
  frame.sort:SetShown(tab == "fish")
  for _, s in ipairs(SORTS) do if s.key == Q.Get("fishingJournalSort") then frame.sort:SetLabel(L[s.label]) end end
  local totals = F.JournalTotals()
  frame.totals:SetText(L["%d kinds of fish, %d caught in %d catches of %d casts. Worth %s."]:format(totals.kinds, totals.items,
    totals.catches, totals.casts, F.Money(totals.value)))
  showDetail()
end

-- Window -----------------------------------------------------------------------------------------------------------------
local function build()
  frame = CreateFrame("Frame", "OneForAllEnhancerFishingJournal", UIParent)
  frame:Hide() -- shown below, so OnShow fills it
  frame:SetSize(WIDTH, HEIGHT)
  frame:SetFrameStrata("HIGH")
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  if enhancer.WindowBackground then enhancer.WindowBackground(frame, "fishingBgAlpha") else UI.FramedPanel(frame) end
  UI.CloseButton(frame, function() frame:Hide() end):SetPoint("TOPRIGHT", -8, -8)
  local logo = frame:CreateTexture(nil, "ARTWORK")
  logo:SetSize(28, 28)
  logo:SetPoint("TOPLEFT", 12, -10)
  logo:SetTexture("Interface\\Icons\\Trade_Fishing")
  logo:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local title = text(frame, "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", logo, "TOPRIGHT", 8, 0)
  title:SetText(L["Fishing journal"])
  frame.totals = text(frame, "GameFontDisableSmall")
  frame.totals:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)

  frame.tabs = {}
  for i, t in ipairs(TABS) do
    local b = UI.GoldButton(frame, L[t.label], 64, 22, nil, 11)
    b:SetPoint("TOPLEFT", 12 + (i - 1) * 68, -50)
    enhancer.Settings.Hint(b, L[t.label], L["Select an entry to see its details. The search field filters the current journal tab."])
    b.key = t.key
    b:SetScript("OnClick", function() tab, selected = t.key, nil; F.RefreshJournal() end)
    frame.tabs[i] = b
  end
  frame.search = FLT.SkinBlizz(CreateFrame("EditBox", nil, frame, "InputBoxTemplate"))
  enhancer.Settings.Hint(frame.search, L["Search"], L["Select an entry to see its details. The search field filters the current journal tab."])
  frame.search:SetSize(LIST_W - 116, 20)
  frame.search:SetPoint("TOPLEFT", 18, -80)
  frame.search:SetAutoFocus(false)
  frame.search:SetScript("OnTextChanged", function() F.RefreshJournal() end)
  frame.search:SetScript("OnEscapePressed", frame.search.ClearFocus)
  frame.sort = UI.GoldButton(frame, "", 106, 20, nil, 10)
  frame.sort:SetPoint("LEFT", frame.search, "RIGHT", 6, 0)
  enhancer.Settings.Hint(frame.sort, L["Fish"], L["Sort fish by catch count, value, most recent catch or name."])
  frame.sort:SetScript("OnClick", function(self)
    local options = {}
    for _, s in ipairs(SORTS) do options[#options + 1] = { key = s.key, label = L[s.label] } end
    UI.OpenDropDown(self, options, Q.Get("fishingJournalSort"), function(key) Q.Set("fishingJournalSort", key); F.RefreshJournal() end, 130)
  end)

  local scroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate"))
  scroll:SetPoint("TOPLEFT", 12, -106)
  scroll:SetPoint("BOTTOMLEFT", 12, 12)
  scroll:SetWidth(LIST_W)
  frame.child = CreateFrame("Frame", nil, scroll)
  frame.child:SetSize(LIST_W, 1)
  scroll:SetScrollChild(frame.child)
  UI.AutoHideScrollBar(scroll)
  frame.empty = text(frame, "GameFontDisableSmall")
  frame.empty:SetPoint("TOPLEFT", scroll, "TOPLEFT", 6, -6)
  frame.empty:SetText(L["Nothing here yet."])

  local divider = frame:CreateTexture(nil, "ARTWORK")
  divider:SetColorTexture(0.5, 0.38, 0.19, 0.55)
  divider:SetWidth(1)
  divider:SetPoint("TOPLEFT", DETAIL_X - 10, -50)
  divider:SetPoint("BOTTOMLEFT", DETAIL_X - 10, 12)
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

  frame:SetScript("OnShow", F.RefreshJournal)
  frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
  local pending = false
  frame:SetScript("OnEvent", function()
    if pending or not frame:IsShown() then return end
    pending = true
    C_Timer.After(0.5, function() pending = false; F.RefreshJournal() end)
  end)
  table.insert(UISpecialFrames, "OneForAllEnhancerFishingJournal")
end

-- Beside the profession window when that shows Fishing, else where it was left.
local function professions()
  local pf = ProfessionsFrame
  return pf and pf:IsShown() and F.ProfessionIsFishing() and pf or nil
end

function F.ShowJournal()
  if not frame then build() end
  local pf = professions()
  frame:ClearAllPoints()
  if pf then frame:SetPoint("TOPLEFT", pf, "TOPRIGHT", 4, 0) else frame:SetPoint("CENTER") end
  frame:Show()
  frame:Raise()
end

-- Opens the journal on one entry (from the profession list).
function F.ShowJournalEntry(kind, id)
  tab, selected = kind, { kind = kind, id = id }
  if frame and frame.search:GetText() ~= "" then frame.search:SetText("") end
  F.ShowJournal()
  F.RefreshJournal()
end

function F.ToggleJournal()
  if frame and frame:IsShown() then frame:Hide() else F.ShowJournal() end
end

F.OnChange(function()
  if frame and frame:IsShown() then F.RefreshJournal() end
end)
F.Watch({ "fishingJournalMissing", "fishingJournalJunk", "fishingValueSource" })

-- Blizzard's profession window -------------------------------------------------------------------------------------------
function F.ProfessionIsFishing()
  local info = C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetBaseProfessionInfo()
  if type(info) ~= "table" then info = ProfessionsFrame and ProfessionsFrame.professionInfo end
  return type(info) == "table" and (info.professionID == 356 or (info.professionName ~= nil and info.professionName == F.SpellName()))
end

local button
local function updateButton()
  local pf = ProfessionsFrame
  if not pf then return end
  local shown = Q.Get("fishing") and Q.Get("fishingJournal") and pf:IsShown() and F.ProfessionIsFishing()
  if not button then
    if not shown then return end
    button = UI.GoldButton(pf, L["Journal"], 90, 22, nil, 11)
    enhancer.Settings.Hint(button, nil, L["Fish, zones, lures and gear with numbers and prices."])
    button:SetPoint("TOPRIGHT", pf, "TOPRIGHT", -32, -28)
    button:SetScript("OnClick", F.ToggleJournal)
  end
  button:SetShown(shown and true or false)
  if not shown and frame and frame:IsShown() and select(2, frame:GetPoint()) == pf then frame:Hide() end
end

local hooked = false
local function hookProfessions()
  local pf = ProfessionsFrame
  if hooked or not pf then return end
  hooked = true
  pf:HookScript("OnShow", updateButton)
  pf:HookScript("OnHide", updateButton)
  if pf.SetProfessionInfo then hooksecurefunc(pf, "SetProfessionInfo", updateButton) end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("TRADE_SKILL_SHOW")
events:SetScript("OnEvent", function()
  hookProfessions()
  updateButton()
end)
F.OnChange(updateButton)
F.Watch({ "fishing", "fishingJournal" })

-- /ofafishing (or /ofae fishing) opens or closes the journal.
SLASH_ONEFORALL_ENHANCER_FISHING1 = "/ofafishing"
SlashCmdList.ONEFORALL_ENHANCER_FISHING = F.ToggleJournal

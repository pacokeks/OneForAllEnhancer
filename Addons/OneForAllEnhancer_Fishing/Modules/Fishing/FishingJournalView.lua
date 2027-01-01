-- Fishing journal window: tabs Fish / Zones / Lures / Gear / Sessions, a searchable list on the left and the details of the chosen
-- entry on the right (numbers, zones as bars, the auction price of the last days as a bar chart). It opens beside
-- Blizzard's profession window while Fishing is shown there (a button on that window), from the session window, or with
-- /ofafishing. Blizzard's recipe list is never touched.
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
local UI = FLT.UI
if not (F and F.JournalFish and enhancer.FishingJournalPane and UI and UI.FramedPanel and UI.GoldButton and UI.CardRow and UI.CloseButton
    and UI.AutoHideScrollBar and UI.OpenDropDown and FLT.NewFS and FLT.SkinBlizz) then return end
local L, Q = FLT.L, FLT.QoL
local function N(s) return s end
local WIDTH, HEIGHT, LIST_W, ROW_H, DETAIL_X = 710, 470, 320, 26, 350
local TABS = { { key = "fish", label = N"Fish" }, { key = "zone", label = N"Zones" }, { key = "lure", label = N"Lures" },
  { key = "gear", label = N"Gear" }, { key = "session", label = N"Sessions" } }
local SORTS = { { key = "count", label = N"Most caught" }, { key = "value", label = N"Most valuable" },
  { key = "last", label = N"Caught last" }, { key = "name", label = N"Name" } }

local frame, tab, selected = nil, "fish", nil
local rows, list = {}, {}
local detail = enhancer.FishingJournalPane
enhancer.FishingJournalPane = nil
local text, itemColor, percent, icon = detail.text, detail.itemColor, detail.percent, detail.iconOf

local function isItem(entry) return entry.kind ~= "zone" and entry.kind ~= "session" end

-- List -------------------------------------------------------------------------------------------------------------------
local function rightText(entry)
  if entry.kind == "fish" then
    if not entry.caught then return "|cff808080-|r" end
    if Q.Get("fishingJournalSort") == "value" and entry.value then return F.Money(entry.value) end
    return tostring(entry.qty)
  elseif entry.kind == "session" then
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
  if F.JournalPick then r:RegisterForClicks("LeftButtonUp","RightButtonUp") end
  r:SetScript("OnClick", function(self,button)
    if button=="RightButton" and F.JournalPick and self.entry then F.JournalPick(self.entry); return end
    if IsModifiedClick and IsModifiedClick() and isItem(self.entry) and HandleModifiedItemClick then
      local link = select(2, (C_Item.GetItemInfo or GetItemInfo)(self.entry.id))
      if link and HandleModifiedItemClick(link) then return end
    end
    selected = self.entry
    F.RefreshJournal()
  end)
  r:SetScript("OnEnter", function(self)
    if not isItem(self.entry) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(self.entry.id)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = r
  return r
end

local builders = { fish = F.JournalFish, zone = F.JournalZones, lure = F.JournalLures, gear = F.JournalGear,
  session = F.JournalSessions }

function F.RefreshJournal()
  if not (frame and frame:IsShown()) then return end
  list = builders[tab](frame.search:GetText())
  local keep
  for i, entry in ipairs(list) do
    local r = row(i)
    r.entry = entry
    r.icon:SetTexture(icon(entry))
    local missing = entry.kind == "fish" and not entry.caught or (entry.kind ~= "fish" and isItem(entry) and entry.all == 0 and not entry.worn)
    r.icon:SetDesaturated(missing)
    r.name:SetText(entry.name)
    if missing then r.name:SetTextColor(0.5, 0.5, 0.5)
    elseif not isItem(entry) then r.name:SetTextColor(1, 1, 1)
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
  detail.show(selected)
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
  enhancer.DragWindow(frame)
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
    local b = UI.GoldButton(frame, L[t.label], 62, 22, nil, 11)
    b:SetPoint("TOPLEFT", 12 + (i - 1) * 66, -50)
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
  detail.build(frame)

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
F.Watch({ "fishingJournalMissing", "fishingJournalJunk", "fishingValueSource", "fishingGoals" })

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

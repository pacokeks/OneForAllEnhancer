-- Fishing on screen while you fish:
--   session window - movable; time, catches, lost fish, value and value per hour of this session or of today, the goals,
--                    the contest while it runs, and the top catches
--   line display   - not clickable, so double-clicks reach the world: time until the line comes in, skill, lure and food
--                    left, this zone
-- Event driven (F.OnChange); only the line bar runs an OnUpdate, and only while the line is out.
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
local UI = FLT.UI
if not (F and F.Periods and F.ValueOf and UI and UI.FramedPanel and FLT.NewFS and UIParent) then return end
local L, Q = FLT.L, FLT.QoL
local WIDTH, LINE = 210, 15
local WHITE, GREY, GOLD, GREEN, RED = { 1, 1, 1 }, { 0.8, 0.8, 0.8 }, { 1, 0.82, 0 }, { 0.3, 0.9, 0.3 }, { 1, 0.3, 0.3 }

local function duration(seconds)
  seconds = math.floor(seconds)
  return ("%d:%02d:%02d"):format(seconds / 3600, seconds % 3600 / 60, seconds % 60)
end

-- Session window -------------------------------------------------------------------------------------------------------
local window

local function text(parent, font, justify)
  local fs = FLT.NewFS(parent, nil, "OVERLAY", font or "GameFontHighlightSmall")
  fs:SetJustifyH(justify or "LEFT")
  return fs
end

local function build()
  window = CreateFrame("Frame", "OneForAllEnhancerFishingSession", UIParent)
  local pos = Q.Get("fishingSessionPos") or { 300, -100 }
  window:SetSize(WIDTH, 60)
  window:SetPoint("CENTER", UIParent, "CENTER", pos[1], pos[2])
  window:SetFrameStrata("MEDIUM")
  window:SetClampedToScreen(true)
  window:EnableMouse(true)
  window:SetMovable(true)
  enhancer.DragWindow(window, "fishingSessionPos")
  if enhancer.WindowBackground then enhancer.WindowBackground(window, "fishingBgAlpha") else UI.FramedPanel(window) end

  local icon = window:CreateTexture(nil, "ARTWORK")
  icon:SetSize(16, 16)
  icon:SetPoint("TOPLEFT", 8, -7)
  icon:SetTexture("Interface\\Icons\\Trade_Fishing")
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- the title switches between this session and today
  local title = CreateFrame("Button", nil, window)
  title:SetPoint("LEFT", icon, "RIGHT", 4, 0)
  title:SetSize(WIDTH - 60, 16)
  title.text = text(title, "GameFontNormal")
  title.text:SetAllPoints()
  title:SetScript("OnClick", function() Q.Set("fishingSessionDay", not Q.Get("fishingSessionDay")) end)
  title:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(L["Click: this session or today"])
    GameTooltip:Show()
  end)
  title:SetScript("OnLeave", function() GameTooltip:Hide() end)
  window.title = title.text
  if F.ToggleJournal then
    local journal = UI.GoldButton(window, L["Journal"], 58, 16, nil, 10)
    journal:SetPoint("TOPRIGHT", -6, -6)
    enhancer.Settings.Hint(journal, nil, L["Fish, zones, lures and gear with numbers and prices."])
    journal:SetScript("OnClick", F.ToggleJournal)
  end
  window.rows = {}
end

local function row(i)
  local r = window.rows[i]
  if not r then
    r = { left = text(window), right = text(window, nil, "RIGHT") }
    r.left:SetPoint("TOPLEFT", 10, -28 - (i - 1) * LINE)
    r.right:SetPoint("TOPRIGHT", -10, -28 - (i - 1) * LINE)
    window.rows[i] = r
  end
  r.left:Show(); r.right:Show()
  return r
end

local function paint()
  local session, day = F.Periods()
  local period = Q.Get("fishingSessionDay") and day or session
  window.title:SetText(Q.Get("fishingSessionDay") and L["Fishing today"] or L["Fishing session"])
  local value = F.ValueOf(period.fish)
  local lines = {
    { L["Time"], duration(period.time) },
    { L["Catches"], ("%d / %d"):format(period.catches, period.casts) },
    { L["Value"], F.Money(value) },
  }
  if (period.escaped or 0) + (period.empty or 0) > 0 then
    table.insert(lines, 3, { L["Escaped / nothing hooked"], ("%d / %d"):format(period.escaped or 0, period.empty or 0) })
  end
  if period.time >= 60 then lines[#lines + 1] = { L["Per hour"], F.Money(value * 3600 / period.time) } end
  for _, goal in ipairs(F.GoalRows and F.GoalRows() or {}) do
    local show = goal.money and F.Money or tostring
    lines[#lines + 1] = { L["Goal: %s"]:format(goal.label), show(goal.have) .. " / " .. show(goal.want), goal.have >= goal.want and GREEN or GOLD }
  end
  local contest, count = nil, nil
  if F.ContestCatch then contest, count = F.ContestCatch() end
  if contest then lines[#lines + 1] = { contest, count, GOLD } end
  local top = {}
  for id, qty in pairs(period.fish) do top[#top + 1] = { id = id, qty = qty, worth = (F.Value(id) or 0) * qty } end
  table.sort(top, function(a, b) if a.worth ~= b.worth then return a.worth > b.worth end return a.qty > b.qty end)
  for i = 1, math.min(3, #top) do
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(top[i].id)
    lines[#lines + 1] = { (icon and ("|T%s:12|t "):format(icon) or "") .. F.ItemName(top[i].id), "x" .. top[i].qty, GREY }
  end
  for i, line in ipairs(lines) do
    local r = row(i)
    r.left:SetText(line[1])
    r.right:SetText(line[2])
    local shade = line[3] or WHITE
    r.left:SetTextColor(shade[1], shade[2], shade[3])
  end
  for i = #lines + 1, #window.rows do window.rows[i].left:Hide(); window.rows[i].right:Hide() end
  window:SetHeight(34 + #lines * LINE)
end

local function updateWindow()
  local shown = Q.Get("fishing") and Q.Get("fishingSession") and Q.Get("fishingLog")
    and (F.PoleEquipped() or not Q.Get("fishingSessionPoleOnly"))
  if not window then
    if not shown then return end
    build()
  end
  window:SetShown(shown and true or false)
  if shown then paint() end
end
F.UpdateSessionWindow = updateWindow

-- Line display ---------------------------------------------------------------------------------------------------------
local hud

local function buildHud()
  hud = CreateFrame("Frame", nil, UIParent)
  hud:SetSize(180, 40)
  hud:EnableMouse(false)
  hud:SetFrameStrata("LOW")
  hud.bar = CreateFrame("StatusBar", nil, hud)
  hud.bar:SetSize(180, 6)
  hud.bar:SetPoint("TOP")
  hud.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  hud.bar:SetStatusBarColor(0.2, 0.8, 1)
  local back = hud.bar:CreateTexture(nil, "BACKGROUND")
  back:SetAllPoints()
  back:SetColorTexture(0, 0, 0, 0.5)
  if hud.SetIgnoreParentAlpha then hud:SetIgnoreParentAlpha(true) end -- stays while FishingFocus.lua hides the rest
  hud.lines = {}
  hud:SetScript("OnUpdate", function(self)
    local _, _, _, startMs, endMs = UnitChannelInfo("player")
    if not (startMs and endMs and endMs > startMs) then return end
    self.bar:SetValue(math.max(0, (endMs - GetTime() * 1000) / (endMs - startMs)))
  end)
end

local function minutes(seconds) return math.ceil(seconds / 60) end

-- The switched-on lines below the bar: { { text, colour } }.
local function hudLines()
  local lines = {}
  local skill, enough
  if Q.Get("fishingHudSkill") and F.SkillText then skill, enough = F.SkillText() end
  if skill then lines[1] = { skill, not enough and RED or nil } end
  if Q.Get("fishingHudLure") then
    local has, msLeft
    if GetWeaponEnchantInfo then has, msLeft = GetWeaponEnchantInfo() end
    lines[#lines + 1] = { has and msLeft and L["Lure: %d min"]:format(minutes(msLeft / 1000)) or L["No lure"] }
  end
  if Q.Get("fishingHudFood") and F.FoodBuff then
    local fed, left = F.FoodBuff()
    if fed and left then lines[#lines + 1] = { L["Food: %d min"]:format(minutes(left)) } end
  end
  if Q.Get("fishingHudZone") then
    local id, name = F.Zone()
    local zone = F.Store().zones[id]
    if zone and zone.casts > 0 then lines[#lines + 1] = { ("%s: %d / %d"):format(name, zone.catches, zone.casts) } end
  end
  return lines
end

local function updateHud()
  local shown = Q.Get("fishing") and Q.Get("fishingHud") and F.fishing
  if not hud then
    if not shown then return end
    buildHud()
  end
  hud:SetShown(shown and true or false)
  if not shown then return end
  hud:ClearAllPoints()
  hud:SetPoint("CENTER", UIParent, "CENTER", 0, Q.Get("fishingHudY") or -140)
  hud.bar:SetMinMaxValues(0, 1)
  hud.bar:SetShown(Q.Get("fishingHudTimer") and true or false)
  local lines = hudLines()
  for i, line in ipairs(lines) do
    local fs = hud.lines[i]
    if not fs then
      fs = text(hud, "GameFontHighlightSmall", "CENTER")
      fs:SetPoint("TOP", 0, -9 - (i - 1) * 13)
      hud.lines[i] = fs
    end
    fs:SetText(line[1])
    local colour = line[2] or WHITE
    fs:SetTextColor(colour[1], colour[2], colour[3])
    fs:Show()
  end
  for i = #lines + 1, #hud.lines do hud.lines[i]:Hide() end
end

local function update()
  updateWindow()
  updateHud()
end
F.OnChange(update)
F.Watch({ "fishing", "fishingLog", "fishingSession", "fishingSessionPoleOnly", "fishingSessionDay",
  "fishingValueSource", "fishingHud", "fishingHudTimer", "fishingHudLure", "fishingHudZone", "fishingHudSkill",
  "fishingHudFood", "fishingHudY", "fishingGoals", "fishingContest" })

local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings, RT, LT = enhancer.Settings, enhancer.RollTracker, enhancer.RollTrackerLoot
if not (FLT and Settings and RT and LT) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL
local function N(s) return s end -- marks a text that is translated where it is shown

-- On/off row that also redraws an open roll window.
local function option(page, key, label, description, tip)
  page:checkbox(label, description, nil, function() return Q.Get(key) end, function(value) Q.Set(key, value); RT.Refresh() end, tip)
end

local function sliderRow(page, label, description, key, lo, hi, step, tip)
  page:slider(page:row(label, description, nil, tip), lo, hi, function() return Q.Get(key) end,
    function(value) Q.Set(key, value); RT.Refresh() end, step)
end

-- An edit box at the right end of a row; saved when it loses focus or Enter is pressed.
local function textRow(page, label, description, key, width, tip)
  local holder = page:row(label, description, nil, tip)
  local box = FLT.SkinBlizz(CreateFrame("EditBox", nil, holder, "InputBoxTemplate"))
  box:SetSize(width, 20)
  box:SetPoint("RIGHT", -10, 0)
  box:SetAutoFocus(false)
  local function show() box:SetText(tostring(Q.Get(key) or "")) end
  box:SetScript("OnEnterPressed", box.ClearFocus)
  box:SetScript("OnEscapePressed", function(self) show(); self:ClearFocus() end)
  box:SetScript("OnEditFocusLost", function(self)
    if self:GetText() ~= Q.Get(key) then Q.Set(key, self:GetText()); RT.Refresh() end
  end)
  page:addRefresher(show)
end

-- On/off row for one entry of a table setting (qualities, item types); the client names the entry.
local function setRow(page, label, key, entry)
  page:checkbox(label, nil, 16, function() return (Q.Get(key) or {})[entry] and true or false end, function(value)
    local copy = {}
    for k, v in pairs(Q.Get(key) or {}) do copy[k] = v end
    copy[entry] = value or nil
    Q.Set(key, copy)
  end, "Loot is recorded if its quality, type or item ID matches any selected filter. Clearing one filter may still leave a match.")
end

function Settings.pages.rolls(page)
  page:heading("Roll Tracker")
  page:checkbox("Roll Tracker", "Collects the group's /roll results in a window, sorts them and announces the winner. Open it with /rt or /rolltracker.",
    nil, function() return Q.Get("rollTracker") end, function(value)
      Q.Set("rollTracker", value)
      page.refreshLayout()
    end)
  local finish = page:collapsible(function() return Q.Get("rollTracker") end)
  local openRow = page:row("Roll window", "Type /rt help for all commands.")
  local open = UI.GoldButton(openRow, L["Open roll window"], 150, 22, nil, 11)
  open:SetPoint("RIGHT", -10, 0)
  open:SetScript("OnClick", function() RT.Show() end)
  page:macro("RollTracker OFAE", "/rt", "INV_Misc_Dice_01")
  option(page, "rollTrackerAutoOpen", N"Open when someone rolls", N"Opens the roll window as soon as a group member rolls.")

  page:heading("When to track")
  option(page, "rollWorld", N"In the open world", nil, N"Controls where group /roll results are collected. Loot tracking has separate group filters.")
  option(page, "rollDungeon", N"In dungeons", nil, N"Controls where group /roll results are collected. Loot tracking has separate group filters.")
  option(page, "rollRaid", N"In raids", nil, N"Controls where group /roll results are collected. Loot tracking has separate group filters.")
  option(page, "rollPvP", N"In battlegrounds and arenas", nil, N"Controls where group /roll results are collected. Loot tracking has separate group filters.")

  page:heading("Rolls")
  option(page, "rollIgnoreDouble", N"Ignore double rolls", N"Only the first roll of each player counts.")
  option(page, "rollRejectBounds", N"Reject rolls other than 1-100", N"Rolls with another range, such as /roll 50, are not counted.")
  option(page, "rollPromote69", N"Treat 69 as 101", N"A 69 beats every normal roll.")
  option(page, "rollMainOff", N"Main spec and off spec", N"/roll counts for main spec, /roll 99 for off spec.")
  option(page, "rollShowNotRolled", N"Show the Not rolled button", N"A button that posts in chat who still has to roll or pass.")
  option(page, "rollClassColors", N"Color names by class", nil, N"Adds details to the roll list when group data is available. These details do not affect ranking.")
  option(page, "rollClassIcons", N"Show class icons", nil, N"Adds details to the roll list when group data is available. These details do not affect ranking.")
  option(page, "rollGuildRank", N"Show guild rank", nil, N"Adds details to the roll list when group data is available. These details do not affect ranking.")

  page:heading("Window")
  page:opacity("rollBgAlpha")
  option(page, "rollClearOnDungeon", N"Clear rolls on dungeon entry",
    N"Clears /roll, Need/Greed and loot history when entering a dungeon. Keeps player notes.")
  option(page, "rollClearOnClose", N"Clear rolls when closing", nil, N"The corresponding window button clears the current /roll list. Loot history stays intact.")
  option(page, "rollClearOnAnnounce", N"Clear rolls after announcing", nil, N"The corresponding window button clears the current /roll list. Loot history stays intact.")
  option(page, "rollCloseOnAnnounce", N"Close after announcing", nil, N"Closes the window after manual and automatic winner announcements. Clearing rolls is a separate option.")
  option(page, "rollCloseOnClear", N"Close after clearing", nil, N"Closes the window when you clear a nonempty roll list with the Clear button.")
  option(page, "rollClearOnStart", N"Clear when someone starts a new roll", N"Reacts to /rt start of other Roll Tracker users.")
  option(page, "rollOpenOnStart", N"Open when someone starts a new roll", N"Reacts to /rt start of other Roll Tracker users.")

  page:heading("Announce")
  option(page, "rollAutoAnnounce", N"Announce automatically when everyone rolled", nil, N"Posts the result to group chat once every group member has rolled or passed.")
  sliderRow(page, N"Rolls listed in the announcement", nil, "rollAnnounceList", 1, 10, nil, N"At 1 only the winner is announced. Higher values also list the top rolls.")
  option(page, "rollAnnounceIgnoreDouble", N"Ignore double rolls when announcing", nil, N"Only each player’s first roll qualifies for the announcement. Later rolls can still appear in the window.")
  option(page, "rollAnnounceRejectBounds", N"Ignore rolls other than 1-100 when announcing", nil, N"Filters the normal announcement to rolls from 1 to 100. Main and off spec mode handles /roll 99 separately.")
  option(page, "rollAutoCountdown", N"Start a countdown with /rt start [item]", N"When /rt start names an item, the countdown starts right away.")
  sliderRow(page, N"Countdown in seconds", N"Right-click Announce or type /rt cd to start it.", "rollCountdown", 1, 60)
  sliderRow(page, N"Seconds added after a roll", N"A roll during the countdown extends it to at least this many seconds.",
    "rollCountdownRefresh", 0, 30)

  page:heading("Loot Rolls")
  option(page, "rollReservations", N"Item reservations", N"/ofareserve 123 Player Name — repeat to remove.")
  option(page, "rollLootRolls", N"Loot Rolls tab", N"Lists every Need and Greed roll of your group with its winner, also outside dungeons.")

  if RT.HasLootHistory() then
    option(page, "rollCloseHistory", N"Close Blizzard's roll overview", N"Closes five seconds after all rolls finish.")
  end

  page:heading("Loot tracker")
  option(page, "rollLoot", N"Track loot", N"Records who looted what and adds the Loot tab.")
  option(page, "rollCsvTab", N"CSV tab", N"Adds a tab with the tracked loot as CSV text to copy.")
  option(page, "rollLootSolo", N"While solo", nil, N"Allows loot recording for this group size. The raid cutoff uses the current member count, regardless of instance size.")
  option(page, "rollLootParty", N"In a party", nil, N"Allows loot recording for this group size. The raid cutoff uses the current member count, regardless of instance size.")
  option(page, "rollLootSmallRaid", N"In raids up to 10 players", nil, N"Allows loot recording for this group size. The raid cutoff uses the current member count, regardless of instance size.")
  option(page, "rollLootBigRaid", N"In raids with 11 or more players", nil, N"Allows loot recording for this group size. The raid cutoff uses the current member count, regardless of instance size.")
  option(page, "rollLootSmallFont", N"Small font", nil, N"Changes how loot entries look in the window. Saved entries are kept.")
  option(page, "rollLootShort", N"Short lines", N"Leaves out the date and time.")
  option(page, "rollLootEuropean", N"European date (15.12.26)", nil, N"Turn off short lines to see dates and times. Hiding the date also hides the year.")
  option(page, "rollLootHideYear", N"Hide the year", nil, N"Turn off short lines to see dates and times. Hiding the date also hides the year.")
  option(page, "rollLootHideDate", N"Hide the date", nil, N"Turn off short lines to see dates and times. Hiding the date also hides the year.")
  option(page, "rollLootHideTime", N"Hide the time", nil, N"Turn off short lines to see dates and times. Hiding the date also hides the year.")
  option(page, "rollLootFirstName", N"Show first names only", nil, N"Changes how loot entries look in the window. Saved entries are kept.")
  option(page, "rollLootIcons", N"Show item icons", nil, N"Changes how loot entries look in the window. Saved entries are kept.")
  sliderRow(page, N"Loot entries to keep", N"When the list is full, the oldest entry is removed.", "rollLootMax", 50, 5000, 50)
  textRow(page, N"Always track these item IDs", N"Separate item IDs with commas.", "rollLootWhitelist", 160)
  textRow(page, N"CSV format", N"One line per loot entry. Hover for the placeholders.", "rollLootCSV", 240,
    N"Placeholders: %name% %class% %dd% %mm% %yy% %HH% %MM% %SS% %iname% %iid% %icount% %ilevel% %irarity% %itype%")

  page:heading("Track these qualities")
  for quality = 0, 6 do
    local name = _G["ITEM_QUALITY" .. quality .. "_DESC"]
    if type(name) == "string" then setRow(page, name, "rollLootRarity", quality) end
  end

  page:heading("Also track these item types")
  local classInfo = (C_Item and C_Item.GetItemClassInfo) or GetItemClassInfo
  for class = 0, (tonumber(NUM_LE_ITEM_CLASSS) or 19) - 1 do
    local name = classInfo and classInfo(class)
    if type(name) == "string" and not name:find("OBSOLETE") then setRow(page, name, "rollLootTypes", class) end
  end
  finish()
end

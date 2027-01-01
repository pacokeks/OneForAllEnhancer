-- Settings page of the Fishing sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings, F = enhancer.Settings, enhancer.Fishing
if not (FLT and Settings and F and F.Key and F.EquipGear and F.Goal) then return end
local L, Q, UI = FLT.L, FLT.QoL, FLT.UI
local function N(s) return s end -- marks a text that is translated where it is shown

local MODIFIERS = { { key = "NONE", label = N"None" }, { key = "SHIFT", label = N"Shift" },
  { key = "ALT", label = N"Alt" }, { key = "CTRL", label = N"Ctrl" } }
local VALUE_SOURCES = { { key = "auction", label = N"Auction, else vendor" }, { key = "vendor", label = N"Vendor" },
  { key = "best", label = N"The higher of both" } }
local MODIFIER_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
  LMETA = true, RMETA = true, UNKNOWN = true }

local function button(holder, width, text)
  local b = UI.GoldButton(holder, text or "", width, 22, nil, 11)
  b:SetPoint("RIGHT", -10, 0)
  return b
end

-- A button that opens a drop-down; options() gives { key, label } entries, current() the chosen key.
local function dropdown(page, holder, width, options, current, pick)
  local b = button(holder, width)
  page:shareHelp(holder, b)
  local function show()
    for _, option in ipairs(options()) do
      if option.key == current() then b:SetLabel(option.label) return end
    end
    b:SetLabel(tostring(current() or ""))
  end
  b:SetScript("OnClick", function(self)
    UI.OpenDropDown(self, options(), current(), function(key) pick(key); show() end, width)
  end)
  page:addRefresher(show)
  F.OnChange(function() if b:IsVisible() then show() end end)
  return b
end

local function castKeyRow(page)
  local holder = page:row("Fishing key", "Left-click: new key. Right-click: clear.", 16,
    "Casts, applies a lure when needed and puts on your fishing gear first. While the line is out it can reel in.")
  local b = button(holder, 160)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  local function show()
    b:SetLabel(b.capturing and L["Press a key (Esc)"] or F.Key() or L["No key"])
  end
  local function stop()
    b.capturing = false
    b:EnableKeyboard(false)
    show()
  end
  local function capture(_, key)
    if not b.capturing or MODIFIER_KEYS[key] then return end
    if key ~= "ESCAPE" then
      if IsShiftKeyDown() then key = "SHIFT-" .. key end
      if IsControlKeyDown() then key = "CTRL-" .. key end
      if IsAltKeyDown() then key = "ALT-" .. key end
      Q.Set("fishingKey", key)
    end
    stop()
  end
  b:SetScript("OnClick", function(_, mouseButton)
    if InCombatLockdown() then F.Say(L["Leave combat first."], true) return end
    if mouseButton == "RightButton" then Q.Set("fishingKey", ""); stop() return end
    b.capturing = true
    b:EnableKeyboard(true)
    if b.SetPropagateKeyboardInput then b:SetPropagateKeyboardInput(false) end
    show()
  end)
  b:SetScript("OnKeyDown", capture)
  b:SetScript("OnHide", stop)
  page:addRefresher(show)
end

local function rememberedText()
  local gear = F.Char().gear
  if not gear[F.MAIN] then return L["Nothing yet: any pole in your bags is used."] end
  local more = 0
  for slot in pairs(gear) do if slot ~= F.MAIN then more = more + 1 end end
  local pole = F.ItemName(gear[F.MAIN])
  return more > 0 and L["%s and %d more"]:format(pole, more) or pole
end

local function setRow(page, label, field)
  local holder = page:row(label, "Exists.", 16, "Choose an equipment set or save what you are wearing outside combat. Equip a pole before saving the fishing set.")
  local save = button(holder, 110, L["Save current gear"])
  save:SetScript("OnClick", function() F.SaveSet(field) end)
  local choose = dropdown(page, holder, 130, function()
    local options = {}
    for _, name in ipairs(F.SetNames()) do options[#options + 1] = { key = name, label = name } end
    return options
  end, function() return F.Char()[field] end, function(name) F.ChooseSet(field, name) end)
  choose:ClearAllPoints()
  choose:SetPoint("RIGHT", save, "LEFT", -6, 0)
  local function show()
    local has = F.HasSets()
    save:SetEnabled(has)
    choose:SetEnabled(has)
    holder.subtitle:SetText(not has and L["Not in this client."]
      or F.SetID(F.Char()[field]) and L["Exists."] or L["Missing: \"Save worn gear\" creates it."])
  end
  page:addRefresher(show)
  F.OnChange(function() if holder:IsVisible() then show() end end)
end

function Settings.pages.fishing(page)
  local function on() return Q.Get("fishing") end
  page:heading("Fishing")
  page:option("fishingRoute","Fishing route","Right-click missing fish to toggle zones.")
  page:option("fishingCompare","Compare sessions","Right-click two sessions. Requires daily prices.")
  page:checkbox("Fishing", "Casting, auto loot, lures and gear swapping.", nil, on, function(value)
    Q.Set("fishing", value)
    page.refreshLayout()
  end)
  local finish = page:collapsible(on)

  page:heading("Casting")
  page:option("fishingDoubleClick", "Double right-click", "Casts; while the line is out it reels in.", nil,
    "A double right-click into the world casts. While your line is out, a double right-click anywhere in the world reels in the catch. Only out of combat and not on NPCs or players.")
  page:slider(page:row(N"Maximum click interval", "In milliseconds.", 16, N"Sets the time between two right clicks. Increase it if slower double clicks fail. 400 ms is 0.4 seconds."), 200, 800,
    function() return Q.Get("fishingDoubleClickTime") or 400 end, function(value) Q.Set("fishingDoubleClickTime", value) end, 50)
  dropdown(page, page:row("Hold for double-click", "Only while this key is held.", 16), 110, function()
    local options = {}
    for _, option in ipairs(MODIFIERS) do options[#options + 1] = { key = option.key, label = L[option.label] } end
    return options
  end, function() return Q.Get("fishingModifier") or "NONE" end, function(key) Q.Set("fishingModifier", key) end)
  page:option("fishingWithoutPole", "Equip a pole on double-click", "Puts on the fishing gear first.", 16,
    "Careful: every quick double right-click into the world then puts on your fishing pole.")
  castKeyRow(page)
  page:option("fishingKeyOnlyWithPole", "Key only while a pole is in hand",
    "Otherwise the key keeps its normal use, e.g. Space jumps.", 16,
    "Without a pole in hand and in combat the key does what WoW's key bindings say. Put on the fishing gear with a double right-click, the Info Bar or the button below.")
  page:option("fishingReelWithKey", "Use the fishing key to reel in", "While the line is out, the key reels in.", 16,
    "Uses WoW's interact key on the bobber. If soft targeting is off in the game options, it is turned on only while the line is out.")

  page:heading("Catch")
  page:option("fishingAutoLoot", "Loot the catch automatically", "No need to hold the auto loot key.")
  page:option("fishingLootSkipJunk", "Leave junk in the water", "Grey items are not looted.", 16)
  page:option("fishingLoud", "Louder splash", "While the line is out: effects up, music and ambience down.", nil,
    "WoW's volume stops at 100 %. So the master and effects volume go up by the factor, music and ambience down by it. Everything goes back a few seconds after fishing.")
  page:slider(page:row("Splash loudness", "In percent; 100 changes nothing.", 16), 100, 300,
    function() return Q.Get("fishingLoudness") or 200 end, function(value) Q.Set("fishingLoudness", value) end, 10)
  page:option("fishingSoundBackground", "Sound in the background", "While the line is out, also when WoW is not in front.")
  page:option("fishingMutePets", "Mute pets", "While the line is out.")

  page:heading("Sounds")
  page:option("fishingSoundEscaped", "Lost fish", "When a fish got away or nothing was hooked.")
  page:option("fishingSoundCatch", "Catch", "When there is something on the hook.")
  page:option("fishingSoundRecast", "Time to cast again", "Once, when the line has been in for a while.", nil,
    "Only with a pole in hand and out of combat.")
  page:slider(page:row(N"Wait before the reminder", N"In seconds.", 16), 3, 60,
    function() return Q.Get("fishingRecastDelay") or 10 end, function(value) Q.Set("fishingRecastDelay", value) end)
  page:option("fishingBagsFull", "Full bags", "A sound and a chat message.")

  page:heading("Food")
  page:option("fishingFood", "Eat for fishing skill", "Without the bonus, the next cast eats cooked fish first.", nil,
    "Uses the food with the highest fishing bonus in your bags that your level allows. Stay seated for about ten seconds until the bonus is there. Presses during the meal do nothing.")

  page:heading("Lures")
  page:option("fishingAutoLure", "Auto-bait the hook", "Without a lure, the next cast applies one first.")
  page:option("fishingLureWarn", "Warn when no lure is left", "One chat message per session.", 16)
  dropdown(page, page:row("Lure", nil, 16, "Choose a specific lure for automatic baiting or let the addon select the strongest one in your bags."), 200, function()
    local options = { { key = 0, label = L["Best one in your bags"] } }
    for _, lure in ipairs(F.LURES) do options[#options + 1] = { key = lure[1], label = ("+%d  %s"):format(lure[2], F.ItemName(lure[1])) } end
    return options
  end, function() return Q.Get("fishingLure") or 0 end, function(key) Q.Set("fishingLure", key) end)
  page:slider(page:row("Renew early", "Seconds left; 0 = once it runs out.", 16), 0, 120,
    function() return Q.Get("fishingLureRenew") or 0 end, function(value) Q.Set("fishingLureRenew", value) end, 10)

  page:heading("Gear")
  local remembered = page:row("Remembered fishing gear", "Nothing yet: any pole in your bags is used.", nil,
    "Put on your pole and, if you like, a fishing hat, gloves and boots, then click Remember. Without remembered gear the first pole in your bags is used.")
  local forget = button(remembered, 80, L["Clear"])
  forget:SetScript("OnClick", F.Forget)
  local remember = button(remembered, 100, L["Remember"])
  remember:ClearAllPoints()
  remember:SetPoint("RIGHT", forget, "LEFT", -6, 0)
  remember:SetScript("OnClick", F.Remember)
  local function showRemembered() remembered.subtitle:SetText(rememberedText()) end
  page:addRefresher(showRemembered)
  F.OnChange(function() if remembered:IsVisible() then showRemembered() end end)
  page:option("fishingAutoEquip", "Put on fishing gear when casting", "Remembers your weapons and checks bag space.")
  page:option("fishingSwapArmor", "Include hat, gloves and boots", nil, 16, "Swaps the remembered fishing armor with your pole. Leave off to change only weapons.")
  page:option("fishingRestoreWalking", "Weapons back after walking away", "Back to your normal gear away from the spot.")
  page:slider(page:row(N"Walk-away distance", "In yards.", 16, N"Enable gear restoration after walking away. A larger distance lets you move farther from your fishing spot before changing back."), 3, 30,
    function() return Q.Get("fishingRestoreDistance") or 5 end, function(value) Q.Set("fishingRestoreDistance", value) end)
  page:option("fishingWeaponsOnCombat", "Weapons back when combat starts", "Armor follows after combat.")
  local now = page:row("Swap now", "Fishing gear on, or weapons and normal gear back.")
  local weapons = button(now, 100, L["Weapons"])
  weapons:SetScript("OnClick", function() F.RestoreGear() end)
  local gear = button(now, 110, L["Fishing gear"])
  gear:ClearAllPoints()
  gear:SetPoint("RIGHT", weapons, "LEFT", -6, 0)
  gear:SetScript("OnClick", F.EquipGear)

  page:heading("Equipment manager")
  page:option("fishingUseSets", "Use the equipment manager", "A fishing set and a normal set instead of the remembered gear.", nil,
    "Used once both sets exist. The normal set should hold your weapons, the fishing set the pole and an empty off hand.")
  setRow(page, "Fishing set", "fishingSet")
  setRow(page, "Normal set", "normalSet")

  page:heading("Journal and statistics")
  page:option("fishingLog", "Record catches", "Casts and catches per zone, fish and session.")
  local journal = page:row("Fishing journal", "Fish, zones, lures and gear with numbers and prices.", nil,
    "Also opens with /ofafishing and from the session window.")
  button(journal, 110, L["Open"]):SetScript("OnClick", function() if F.ToggleJournal then F.ToggleJournal() end end)
  page:macro("Fishing OFAE", "/ofafishing", "Trade_Fishing")
  page:option("fishingGoals", "Session goals", "Progress in the session window, a sound when reached.", nil,
    "Set a number of one fish in the journal: choose the fish and use the plus button. The goals stay for every new session.")
  for _, goal in ipairs({ { "catches", N"Catches per session", 500, 10 }, { "gold", N"Gold per session", 200, 1 },
    { "minutes", N"Minutes per session", 240, 5 } }) do
    page:slider(page:row(goal[2], N"0 = no goal.", 16), 0, goal[3],
      function() return F.Goal(goal[1]) end, function(value) F.SetGoal(goal[1], value) end, goal[4])
  end
  page:option("fishingJournal", "Button on the Fishing window", "Opens the journal beside it.", 16)
  page:option("fishingProfessionList", "Fish in the Fishing window's list", "Caught fish, lures and gear below the recipes.", 16,
    "Click an entry there to open it in the journal.")
  page:option("fishingJournalMissing", "Show fish not caught yet", "Greyed out, with the zones they live in.", 16)
  page:option("fishingJournalJunk", "Show junk", "Grey items you fished up.", 16)
  local reset = page:row("Clear statistics", "Catches, zones, lure uses and sessions.")
  button(reset, 80, L["Clear"]):SetScript("OnClick", function()
    UI.Confirm(L["Clear all fishing statistics?"], F.ResetLog)
  end)

  page:heading("Prices")
  dropdown(page, page:row("Value of a catch", "For the journal and the session.", nil,
    "Auction prices come from Auctionator or TSM, if one of them is installed."), 160, function()
    local options = {}
    for _, option in ipairs(VALUE_SOURCES) do options[#options + 1] = { key = option.key, label = L[option.label] } end
    return options
  end, function() return Q.Get("fishingValueSource") or "auction" end, function(key) Q.Set("fishingValueSource", key) end)
  page:option("fishingPriceHistory", "Keep an auction price history", "One price per day for the chart.")
  page:slider(page:row("Days of history", "Shown in the journal's chart.", 16), 7, 90,
    function() return Q.Get("fishingPriceDays") or 30 end, function(value) Q.Set("fishingPriceDays", value) end)

  page:heading("Tooltips")
  page:option("fishingTooltipItem", "Catches on fish", "How often and in which zones.")
  page:option("fishingTooltipPrices", "Auction price on fish and lures", "With the average of the last days.")
  page:option("fishingTooltipStock", "Stock on fish and lures", "In your bags, and with the bank.")
  page:option("fishingTooltipSpell", "This zone on the Fishing spell", "Skill, cast key, casts, catches, common fish.")

  page:heading("On screen")
  page:option("fishingSession", "Session window", "Time, catches, value and value per hour.", nil,
    "Click its title to switch between this session and today. Drag it to move it.")
  page:option("fishingSessionPoleOnly", "Only while a pole is in hand", nil, 16, "Hides the session window when you put the pole away. The window also requires catch logging.")
  page:slider(page:row("New session after a pause", "In minutes.", 16, N"After a longer break, the next log entry starts a fresh session. The daily total is tracked separately."), 1, 60,
    function() return Q.Get("fishingSessionPause") or 10 end, function(value) Q.Set("fishingSessionPause", value) end)
  page:opacity("fishingBgAlpha")
  page:option("fishingHud", "Line display", "While the line is out, below the middle of the screen.", nil,
    "It does not take clicks, so a double-click on the bobber still reaches it.")
  page:option("fishingHudTimer", "Time until the line comes in", "As a bar.", 16, "The bar drains as the cast runs out. It cannot predict when a fish will bite.")
  page:option("fishingHudSkill", "Fishing skill", "With its bonus and what the zone asks for.", 16, "Red when your skill is below the zone's minimum. Fish get away more often then.")
  page:option("fishingHudFood", "Food time left", nil, 16, "Shows the remaining minutes of the fishing bonus from food.")
  page:option("fishingHudLure", "Lure time left", nil, 16, "While casting, remaining minutes are rounded up. A missing lure is shown explicitly.")
  page:option("fishingHudZone", "Catches in this zone", nil, 16, "Reads catches / casts from the zone log. The line appears after the first recorded cast.")
  page:slider(page:row("Height on screen", "Distance from the middle.", 16, N"Zero centers the display vertically. Negative values move it down and positive values move it up."), -400, 300,
    function() return Q.Get("fishingHudY") or -140 end, function(value) Q.Set("fishingHudY", value) end, 10)
  page:option("fishingFocus", "Hide the interface while fishing", "Only the line display stays.", nil,
    "The interface comes back shortly after the line is in, and at once when a fight starts. Chat and other windows are hidden too.")

  page:heading("Other")
  page:option("fishingContest", "Fishing contest", "Reminder for Stranglethorn, Sundays 14:00 server time.", nil,
    "A chat message and a sound 15 minutes before and at the start. The Info Bar element shows the time until then, the session window your contest fish.")
  page:option("fishingFindFish", "Find Fish while the pole is in hand", "Your other tracking comes back afterwards.")
  page:option("fishingMapTrainers", "Fishing trainers on the world map", "All of them, from OneForAll's data.")
  page:option("fishingMapVendors", "Fishing supplies on the world map", "Lure vendors, and merchants you visited.")
  page:option("fishingMapInFront", "Fishing icons in front", "Show trainers and vendors above quest icons.")
  page:option("fishingHook", "Fishing button by the portrait", "The ring tracks lure time. Click to restore gear.")
  page:option("fishingChat", "Chat messages", "What was equipped, missing or skipped.")
  finish()
end

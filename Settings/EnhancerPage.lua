local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end
local function N(s) return s end -- marks a text that is translated where it is shown
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL

-- Main Enhancer page. Sections follow the folder layout under Modules\.
function Settings.pages.enhancer(page)
  if enhancer.Skins then
    page:heading("Skins")
    local skinRow = page:row("UI skin", "Changes the look of OneForAll's windows. Requires a UI reload.")
    local skinPicker = UI.GoldButton(skinRow, "", 150, 22, nil, 11)
    skinPicker:SetPoint("RIGHT", -10, 0)
    local skinArrow = skinPicker:CreateTexture(nil, "OVERLAY")
    skinArrow:SetSize(14, 14)
    skinArrow:SetPoint("RIGHT", -8, 0)
    FLT.SetTex(skinArrow, UI.ASSET_ROOT .. "chevron")
    skinArrow:SetTexCoord(0, 0.5, 0, 1)
    local skinChoices, skinLabels = {}, {}
    for _, skin in ipairs(enhancer.Skins.list) do
      skinLabels[skin.key] = L[skin.label]
      skinChoices[#skinChoices + 1] = { key = skin.key, label = skinLabels[skin.key] }
    end
    local function refreshSkin() skinPicker:SetLabel(skinLabels[Q.Get("uiSkin")] or skinLabels.oneforall) end
    skinPicker:SetScript("OnClick", function(self)
      UI.OpenDropDown(self, skinChoices, Q.Get("uiSkin"), function(key)
        if key == Q.Get("uiSkin") then return end
        Q.Set("uiSkin", key)
        refreshSkin()
        UI.Confirm(L["The skin changes after a reload of the interface."], nil, L["Reload"], "/reload")
      end)
    end)
    page:addRefresher(refreshSkin)
  end

  page:heading("Interface")
  page:option("infoBarRates", "Info Bar rate counters", "Adds XP per hour, time to level, and gold per hour to the Info Bar menu. Requires a UI reload.")
  page:option("russianContentNames", "Russian game content names", "Use the Enhancer's translated names when the WoW client and OneForAll are set to Russian. Requires a UI reload.")

  page:heading("Bags & Loot")
  page:option("easyItemDestroy", "Easy item destroy", "Skip typing the confirmation text when destroying items. You still confirm with a click.")
  page:option("bagnonBlizzardStyleSort", "Blizzard-style Bagnon sorting", "Use Blizzard-style ordering with Bagnon's slot locks in your bags and personal bank.")
  page:option("bagnonAltClickLock", "Alt-click to lock Bagnon slots", "Alt-left-click a slot in your bags or personal bank to lock or unlock it for Bagnon's local sort.")
  page:option("bagnonLockIcons", "Show Bagnon slot padlocks", "Mark locked slots even outside Bagnon's lock mode.")
  page:option("lootFeedStyling", "Customize Loot Feed text", "Use the selected text style for the Loot Feed.")
  local holder = page:row("Text style", "Choose how Loot Feed text stands out.", 16)
  local picker = UI.GoldButton(holder, "", 128, 22, nil, 11)
  picker:SetPoint("RIGHT", -10, 0)
  local arrow = picker:CreateTexture(nil, "OVERLAY")
  arrow:SetSize(14, 14)
  arrow:SetPoint("RIGHT", -8, 0)
  FLT.SetTex(arrow, UI.ASSET_ROOT .. "chevron")
  arrow:SetTexCoord(0, 0.5, 0, 1)
  local choices, labels = {}, {}
  for _, style in ipairs(enhancer.LootFeedStyles) do
    labels[style.key] = L[style.label]
    choices[#choices + 1] = { key = style.key, label = labels[style.key] }
  end
  local function refreshStyle()
    picker:SetLabel(labels[Q.Get("lootFeedTextStyle")] or labels.standard)
  end
  picker:SetScript("OnClick", function(self)
    UI.OpenDropDown(self, choices, Q.Get("lootFeedTextStyle"), function(key)
      Q.Set("lootFeedTextStyle", key)
      refreshStyle()
    end)
  end)
  page:addRefresher(refreshStyle)

  page:heading("NPCs & Vendors")
  page:option("trainerSpellEnhancements", "Class trainer spell details", "Adds spell costs, totals, and learned talent ranks. Requires a UI reload.")
  page:option("trainerTrainAll", "Train All button", "Adds a button to learn all available skills at a class trainer.")
  page:option("bookAlertDisableButton", "Book alert disable button", "Adds a button to turn off nearby book alerts. Requires a UI reload.")
  page:option("nearbyRareAlerts", "Nearby rare alerts", "Alerts like RareScanner when a rare creature, treasure chest or event is nearby, and shows them on the world map. Choose below what alerts you and how.")
  page:option("rareAlertNpcs", "Alert for rare creatures", "Alerts when a rare creature is nearby.", 16)
  page:option("rareAlertContainers", "Alert for treasure chests", "Alerts when a treasure chest is nearby. Chests you already opened stay silent.", 16)
  page:option("rareAlertEvents", "Alert for events", "Alerts when an event marker appears nearby.", 16)
  page:option("rareScanWorldMap", "Scan world map markers", "Also alerts for markers on the world map, not only on the minimap.", 16)
  page:option("rareAlertSound", "Alert sound", "Plays a sound with each alert.", 16)
  page:option("rareAlertMessages", "Raid warning and chat line", "Shows a raid-warning message and prints a chat line.", 16)
  page:option("rareAlertButton", "Alert button with model", "Shows a button with the rare's model. Click it to target the rare.", 16)
  page:option("rareAlertLoot", "Loot bar", "Shows the items it can drop below the button.", 16)
  page:option("rareMapNpcs", "Rare creatures on the world map", "Shows where rare creatures spawn on the world map.", 16)
  page:option("rareMapContainers", "Treasure chests on the world map", "Shows where treasure chests are on the world map.", 16)
  page:option("rareMapEvents", "Events on the world map", "Shows current event markers on the world map.", 16)
  page:option("questRewardVendorPrices", "Quest reward vendor prices", "Shows the vendor price per item on quest rewards.")

  page:heading("Group & Chat")
  page:option("shareGroupLanguage", "Share game language", "Share your WoW client language with your current party or raid, including matched groups.")
  page:option("showGroupLanguage", "Show game language in tooltips", "Show the WoW client language shared by group members in their tooltips.")
  page:option("chatScrollback", "Chat history", "Restores chat after reloading or logging in.")
  local historyRow = page:row("Lines to keep per chat tab", nil, 16,
    "Prat or ForeverPlus controls restoration while its chat history is enabled.")
  page:slider(historyRow, 1, 1000, function() return enhancer.ChatHistoryLimit() end,
    function(value) Q.Set("chatScrollbackLines", value) end)
  page:option("hideCombatLog", "Hide combat log", "Hides the docked combat log tab. Requires a UI reload.")

  page:heading("Wishlist")
  page:option("wishlistOverview", "Wishlist overview", "Adds an Overview button to the Wishlist tab. Requires a UI reload.")
  page:option("wishlistGroupSources", "Group wishlist by source", "Group the overview by dungeon or profession, with the most wished items first.", 16)
  page:option("wishlistPopout", "Open wishlist in a separate window", "Opens the Wishlist overview in a movable window.", 16)
  page:option("wishlistAuctionatorSync", "Sync wishlist with Auctionator", "Keeps a separate Auctionator shopping list of this character's tradeable wishlist items.")
  Settings.SetArrowsSection(page)

  page:heading("Dungeons")
  page:option("dungeonTimes", "Dungeon times", "Keeps completed dungeon times and averages for this character and your account. Requires a UI reload.")
  page:option("dungeonQuestLinks", "Dungeon boss quest links", "Adds boss quest markers and links to the dungeon quest list. Requires a UI reload.")

  page:heading("Map & Travel")
  page:option("mapSpiritHealers", "Spirit Healers on the world map", "Shows Spirit Healer locations on supported zone maps.")
  local getTrackingOptions = enhancer.GetTrackingOptions
  if getTrackingOptions then
    local refreshTracking
    local holder = page:checkbox("Automatic minimap tracking", "Restores tracking after you revive.", nil,
      function() return Q.Get("autoMinimapTracking") end,
      function(value) Q.Set("autoMinimapTracking", value); refreshTracking() end,
      "Restores your chosen tracking spell at login and after resurrection if your character knows it.")
    local picker = FLT.SkinBlizz(CreateFrame("DropdownButton", nil, holder, "WowStyle1DropdownTemplate"))
    picker:SetSize(200, 22)
    picker:SetPoint("RIGHT", -10, 0)
    refreshTracking = function()
      picker:SetShown(Q.Get("autoMinimapTracking"))
      if not picker:IsShown() then return end
      local _, selected = getTrackingOptions()
      picker:OverrideText(L[selected and selected[2] or N"No tracking skills available"])
      picker:SetEnabled(selected ~= nil)
    end
    picker:SetupMenu(function(_, menu)
      local trackingOptions, selected = getTrackingOptions()
      for _, entry in ipairs(trackingOptions) do
        menu:CreateRadio(L[entry[2]], function(id) return selected[1] == id end,
          function(id) Q.Set("autoMinimapTrackingSpell", id); refreshTracking() end, entry[1])
      end
    end)
    holder:RegisterEvent("SPELLS_CHANGED")
    holder:SetScript("OnEvent", function(self)
      if self:IsVisible() then refreshTracking() end
    end)
    page:addRefresher(refreshTracking)
  end
  page:checkbox("Fade world map while moving", "Makes the world map transparent while your character moves.", nil,
    function() return C_CVar.GetCVarBool("mapFade") end,
    function(value) Q.Set("mapFadeWhileMoving", value) end)
  page:option("nearbyTransportTimers", "Nearby transport timers", "Use observed and shared timings in OneForAll's boat and zeppelin timer, and show tram countdowns and your arrival time while riding.")
  page:option("mapTransportTimers", "Transport timers on the world map", "Show countdowns beside boat, airship, and tram pins from Map Landmarks.")
  page:option("liftTimers", "Lift timers", "Show countdowns at supported lift landings after observing a lift in motion.")
  page:option("useLiveDockWatchTimings", "Use live DockWatch timings", "Use live estimates from DockWatch when that addon is installed and enabled.")
  page:option("provideDockWatchAPI", "Provide DockWatch-compatible API", "Let other addons read Enhancer timings through DockWatch's API when DockWatch is absent.")
  page:option("dockWatchPeerSync", "Share timings with DockWatch users", "Exchange transport sightings with DockWatch users in your guild, party, or raid.")
  page:option("discoverTransportPeers", "Discover transport peers", "Use the DockWatchData channel to find peers and exchange recent sightings by whisper.")
  page:option("shareTransportTimers", "Share transport timers", "Exchange recent route sightings with other Enhancer users in your guild, party, or raid.")

  page:heading("Flight Masters")
  page:option("lmFlightStatus", "Show collection status", "Colours flight master pins and shows collection status in tooltips.")
  page:option("lmFlightTooltipColor", "Colour tooltip text", "Uses collection colours for the status text.", 16)
  for _, entry in ipairs({
    {N"Collected: Yes", "lmFlightKnownColor"},
    {N"Collected: No", "lmFlightLockedColor"},
    {N"Collected: Unknown", "lmFlightUnknownColor"},
  }) do
    local key = entry[2]
    local holder = page:row(entry[1], nil, nil, "Click to choose a colour.")
    local button = UI.GoldButton(holder, "", 50, 22, nil, 11)
    button:SetPoint("RIGHT", -10, 0)
    local swatch = button:CreateTexture(nil, "OVERLAY")
    swatch:SetSize(30, 12)
    swatch:SetPoint("CENTER")
    local function show() swatch:SetColorTexture(unpack(Q.Get(key))) end
    button:SetScript("OnClick", function()
      UI.PickColor(Q.Get(key), function(r, g, b)
        Q.Set(key, {r, g, b})
        show()
      end)
    end)
    page:addRefresher(show)
  end

  page:heading("Minimap Buttons")
  page:option("enhancedMinimapCollector", "Enhanced minimap collector", "Use the Enhancer's collector with button sizing, exclusions, and drag ordering. Requires a UI reload.")
  if enhancer.CollectorButtonSize then
    local sizeRow = page:row("Collector button size", "Changes the floating collector button (25–300%).")
    page:slider(sizeRow, 25, 300, function() return enhancer.CollectorButtonSize(Q.Get("mmCollectButtonSize")) end,
      function(value) Q.Set("mmCollectButtonSize", value) end)
    -- the bar's border and background: a checkbox that shows or hides each, and a swatch for its colour and opacity
    for _, entry in ipairs({
      { N"Border colour", N"Colour of the line around the button bar.", "mmCollectBorderColor", { 0.95, 0.76, 0.32, 1 }, "mmCollectBorder" },
      { N"Background colour", N"Colour of the inside of the button bar.", "mmCollectBackColor", { 0.06, 0.05, 0.04, 0.97 }, "mmCollectBack" },
    }) do
      local key, default, shownKey = entry[3], entry[4], entry[5]
      local colourRow = page:checkbox(entry[1], entry[2], nil,
        function() return Q.Get(shownKey) ~= false end, function(value) Q.Set(shownKey, value) end)
      local button = UI.GoldButton(colourRow, "", 50, 22, nil, 11)
      button:SetPoint("RIGHT", -10, 0)
      local swatch = button:CreateTexture(nil, "OVERLAY")
      swatch:SetSize(30, 12)
      swatch:SetPoint("CENTER")
      local function saved()
        local c = Q.Get(key)
        return type(c) == "table" and c or default
      end
      local function showColour() local c = saved(); swatch:SetColorTexture(c[1], c[2], c[3], c[4] or default[4]) end
      button:SetScript("OnClick", function()
        local old = saved()
        local oldAlpha = old[4] or default[4]
        local function set(r, g, b, a)
          Q.Set(key, { r, g, b, a })
          showColour()
        end
        local picker = ColorPickerFrame
        -- UI.PickColor has no opacity; the game's picker is opened with its opacity slider where the client has it
        if type(picker) ~= "table" or not picker.SetupColorPickerAndShow or not picker.GetColorAlpha then
          UI.PickColor(old, function(r, g, b) set(r, g, b, oldAlpha) end)
          return
        end
        local function picked()
          local r, g, b = picker:GetColorRGB()
          set(r, g, b, picker:GetColorAlpha())
        end
        picker:SetupColorPickerAndShow({
          r = old[1], g = old[2], b = old[3], opacity = oldAlpha, hasOpacity = true,
          swatchFunc = picked, opacityFunc = picked,
          cancelFunc = function() set(old[1], old[2], old[3], oldAlpha) end,
        })
      end)
      page:addRefresher(showColour)
    end
    local exclusions = page:row("Minimap button exclusions", "Checked buttons stay on the minimap.")
    local picker = UI.GoldButton(exclusions, "", 150, 22, nil, 11)
    picker:SetPoint("RIGHT", -10, 0)
    local arrow = picker:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(12, 12)
    arrow:SetPoint("RIGHT", -8, 0)
    FLT.SetTex(arrow, UI.ASSET_ROOT .. "chevron")
    arrow:SetRotation(-math.pi / 2)
    local function show()
      local count = 0
      for _, excluded in pairs(Q.Get("mmExcludedButtons")) do if excluded then count = count + 1 end end
      picker:SetLabel(count == 0 and L["None"] or L["%d excluded"]:format(count))
    end
    local function open(self)
      local options = FLT.MinimapCollectorOptions()
      if #options == 0 then options[1] = {label = L["No minimap buttons found"], header = true} end
      UI.OpenDropDown(self, options, nil, function(name)
        local copy = {}
        for key, value in pairs(Q.Get("mmExcludedButtons")) do copy[key] = value end
        copy[name] = not copy[name] or nil
        Q.Set("mmExcludedButtons", copy)
        show()
        open(self)
      end, 220)
    end
    picker:SetScript("OnClick", open)
    page:addRefresher(show)
  end

  page:heading("Tooltips")
  page:option("tipMouseNoFade", "Hide immediately", "Closes mouse-positioned tooltips without fading.")
  page:option("tipMouseNoUnitFrames", "Keep unit frame tooltips in their usual position", "Keeps party, raid, and other unit frame tooltips away from the mouse.")
  page:option("playerTooltipTalents", "Player talent summary", "Shows the main talent tree and points spent in each tree on player tooltips.")
  page:option("gatheringSkillRequirements", "Gathering skill requirements", "Shows required and current skill on herb and ore tooltips.")
  page:option("skinningSkillRequirements", "Skinning skill requirements", "Shows required and current Skinning skill on beast, dragonkin and skinnable corpse tooltips.")
  page:option("hunterPetSkills", "Hunter pet skills on hover", "Shows which pet skills and ranks a beast teaches and whether you have learned them. Hunters only.")

  page:heading("Combat & Healing")
  page:option("healBotLowRank", "Check HealBot spell ranks", "Offers the highest known rank for HealBot click bindings.")
  page:option("learnedSpellBar", "Offer new spells for the action bar", "Asks to add newly learned abilities to the action bar.")
  page:option("hunterRangeBar", "Hunter range indicator", "Shows whether your target is in melee, the dead zone, shooting range, or too far. Shift-drag to move. Hunters only.")
  page:option("castTicks", "CastTicks", "Adds channel ticks and a spell queue zone to the default player cast bar.")
  page:option("castTicksChannel", "Channel ticks", "Marks recurring channel ticks and flashes as each tick is reached.", 16)
  page:option("castTicksQueue", "Spell queue zone", "Shows the spell queue window at the end of normal casts.", 16)
  Settings.ShieldBoardSection(page)
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end
local function N(s) return s end -- marks a text that is translated where it is shown
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL
-- rows of features that extend OneForAll's own windows or data: left out when Enhancer runs without OneForAll
local withOneForAll = not enhancer.Standalone

-- Also used by the setup wizard before this page is opened.
local tips = {
  easyItemDestroy = N"For valuable items the game asks you to type a word; the Enhancer fills it in. The confirmation window still appears, so one slip destroys nothing.",
  merchantKnownRecipes = N"A green recipe is already in your profession book, so you don't buy it twice.",
  trainerTrainAll = N"Hover the button to see how many skills it learns and what they cost in total.",
  questRewardVendorPrices = N"Helps when no reward is an upgrade: take the one that sells for the most.",
  corpseGlow = N"Press the interact key to loot the highlighted corpse. Interact settings the Enhancer changed are restored when you turn this off.",
  questObjectGlow = N"Shows which plant, crate or other object belongs to one of your quests. Interact settings the Enhancer changed are restored when you turn this off.",
  herbGlow = N"Works on its own, even with OneForAll's Sparkle on herbs & ore turned off. One herb at a time, close up (about 15 yards). Enables the interact key and object icons; interact settings the Enhancer changed are restored when you turn this off.",
  chatScrollback = N"Saves the last lines of each chat tab when you log out or reload and shows them again afterwards.",
  groupSearchFilter = N"Look for the Filter button in the group browser. Only solo players are filtered; groups are always shown.",
  dungeonTimes = N"In OneForAll's run history, the Times archive button shows the recorded times for this character or all characters.",
  mapSpiritHealers = N"Helps you find the nearest Spirit Healer when you run back as a ghost.",
  playerTooltipTalents = N"Talents are read by inspecting, so the player must be close enough to inspect.",
  gatheringSkillRequirements = N"If your skill is too low, it also shows how many points you are missing.",
  keepOrTossTooltip = N"Without Questie this option does nothing.",
  learnedSpellBar = N"For each new ability a window asks whether to put it in a free slot of your main action bar. Not in combat or while a trainer window is open.",
}
Settings.setupTips = tips

-- Main Enhancer page. Sections follow the folder layout under Modules\.
function Settings.pages.enhancer(page)
  local function hasCVar(name)
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    return get and get(name) ~= nil
  end
  page:heading("Interface")
  page:macro("Enhancer OFAE", "/ofae", "INV_Misc_Gear_01")
  local setupRow = page:row("Enhancer setup", "A short tour through the most notable Enhancer options. Also with /ofae setup.")
  local setupButton = UI.GoldButton(setupRow, L["Open setup"], 150, 22, nil, 11)
  setupButton:SetPoint("RIGHT", -10, 0)
  setupButton:SetScript("OnClick", function() if enhancer.ShowSetup then enhancer.ShowSetup() end end)
  if withOneForAll then
    page:option("infoBarRates", "Info Bar rate counters", "Extends XP per hour and adds time to level and gold per hour. Requires a UI reload.", nil,
    "Click a rate on the Info Bar to pause, resume or reset it. A /reload keeps the running session.")
  end
  if enhancer.Standalone then
    page:option("standaloneMinimapButton", "Minimap button", "A button at the minimap that opens these settings. Drag it to move it.")
  end
  page:option("buffMinutes", "Show buff duration in minutes", "Shows minutes under your buff icons and adds them to tooltips for buffs lasting at least an hour. Enable buff durations in WoW to see the icon text.", nil,
    "Instead of rounded hours such as \"2 h\" you see the exact minutes.")
  page:option("buffMinutesShort", "Use m instead of min", "Shows 120 m or 14 m on buff icons and in tooltips.", 16)
  page:option("actionButtonTint", "Colour action buttons by range and mana", "Tints action bar icons red while your target is out of range and blue while you lack the mana.")
  page:option("quickCinematicSkip", "Skip cinematics with one key", "Space, Escape or Enter ends cinematics and movies at once, without asking first.")
  page:option("autoCinematicSkip", "Skip automatically when possible", "Some scenes still require a key press.", 16)
  page:option("showFPS", "Show Blizzard FPS on login", "Shows the Ctrl+R counter at login and after /reload.")
  page:option("disableDrunkGlow", "Disable drunken glow", "Sets ffxGlow to 0. Also affects other glow effects.")
  if hasCVar("ffxDeath") and hasCVar("ffxNether") then
    page:option("disableDeathEffects", "Disable death and ghost effects", "Reduces screen effects while dead or in ghost form.")
  end
  page:option("hideZoneBanner", "Hide zone banners", "Hides large zone and subzone names.")
  page:option("combatPlates", "Enemy nameplates only in combat", "May conflict with other nameplate addons and limit Decurse and KickTracker.")
  page:option("hideTutorials", "Hide tutorial popups", "Disables tutorial hints until switched off.")
  page:option("muteLuaErrors", "Hide Lua error dialogs", "Errors still occur. Turn off when debugging.")
  page:option("hideScreenshot", "Hide screenshot success messages", "Failed screenshots still show a warning.")
  page:option("screenshotLevel", "Screenshot on level up", "Takes a screenshot one second after you gain a level.")
  page:option("screenshotBoss", "Screenshot on boss kill", "Takes a screenshot one second after a dungeon or raid boss dies.")
  page:checkbox("Hide selected error messages", "Hides only the kinds of red messages you tick below, with their sound.", nil,
    function() return Q.Get("errorFilter") end,
    function(value) Q.Set("errorFilter", value); page.refreshLayout() end,
    "All other red messages stay visible. OneForAll's own \"Hide error messages\" hides nearly all of them and comes first.")
  local finishErrors = page:collapsible(function() return Q.Get("errorFilter") end)
  page:option("errorHidePower", "Not enough mana, rage or energy", "Hides messages about missing resources.")
  page:option("errorHideCooldown", "Not ready yet", "Hides messages about abilities and items on cooldown.")
  page:option("errorHideRange", "Out of range", "Hides messages about targets that are too far away.")
  page:option("errorHideTarget", "No target or invalid target", "Hides messages about a missing or wrong attack target.")
  finishErrors()
  if hasCVar("Sound_EnableEmoteSounds") then
    page:option("muteEmotes", "Mute emote sounds", "Silences emotes everywhere without hiding their text.")
  end
  if hasCVar("Sound_EnableAmbience") then
    page:option("muteAmbience", "Mute ambient sounds", "Silences background ambience without changing sound effects.")
  end
  page:option("muteErrorSpeech", "Mute error speech", "Your character no longer says things like \"I can't do that yet\".")
  page:option("guildPrivacy", "Cover guild and community chat until clicked", "Only covers the Communities window, not regular chat tabs.")
  page:option("guardEnemies", "Prevent right-click targeting of living enemies", "Right-click turns the camera instead. Changes wait until combat ends.")
  page:option("guardAllies", "Prevent right-click targeting of group members in combat", "Right-click turns the camera instead. Changes wait until combat ends.")
  if withOneForAll then
    page:option("russianContentNames", "Russian game content names", "Use the Enhancer's translated names when the WoW client and OneForAll are set to Russian. Requires a UI reload.")
  end

  page:heading("Loot & Mail")
  page:option("unwrapCollections", "Unwrap new mounts, pets and toys", "Clears gift wrapping in the collection journal.")
  page:option("confirmRoll", "Confirm binding after choosing Need or Greed", "Skips the final binding prompt outside combat. You still choose your roll.")
  page:option("confirmLootBind", "Confirm binding when looting alone", "Skips the binding question while you are not in a group.")
  page:option("greedGreens", "Roll Greed on green items", "Rolls at once. Never on items that bind when picked up.")
  page:option("dungeonGroupLoot", "Group Loot in dungeons", "Switch to Group Loot when you enter a dungeon as party leader or become leader inside.")
  Settings.WorldLoot(page)
  page:option("mailRecipients", "My characters", "Choose mail recipients and warn about unknown names. Enter a full name to add a favorite.")
  page:option("autoCollectMail", "Collect mail automatically", "Takes gold and items from all mails when you open the mailbox. Cash-on-delivery mails are left alone.", nil,
    "Stops when your bags are full or the game reports another error, until you open the mailbox again.")
  if withOneForAll then
    page:option("lootFeedStyling", "Customize Loot Feed text", "Use the selected text style for the Loot Feed.", nil,
    "Changes only how the text looks, not what the Loot Feed shows. The spyglass shows a few sample entries.")
    page:preview(page.rows[#page.rows].holder, function() Q.TestLootFeed() end, N"Shows a few sample entries in the Loot Feed.")
    local holder = page:row("Text style", "Choose how Loot Feed text stands out.", 16)
    page:picker(holder, 128, enhancer.LootFeedStyles, "lootFeedTextStyle")
  end

  page:heading("NPCs & Vendors")
  local finishRepair = withOneForAll and page:collapsible(function() return not Q.Get("autoRepair") end)
  page:option(withOneForAll and "enhancerAutoRepair" or "autoRepair", "Repair automatically at merchants", "Hold Shift to skip repairs.")
  page:option("guildRepair", "Use guild funds first and show the cost split", "Your own money covers any remaining cost.", 16)
  if finishRepair then finishRepair() end
  page:option("skipNPCDialogs", "Skip service NPC dialogs", "Use Shift to pause. Existing service choices still apply.")
  page:option("skipAnyGossip", "Also select any single free option without quests", "May start an event immediately. Hold Shift to choose manually.", 16)
  if withOneForAll then
    page:option("questExceptions","Quest exceptions","Space-separated IDs. Use npc:123 for a quest giver.")
  Settings.Input(page,"questAcceptExcept",N"Skip acceptance")
  Settings.Input(page,"questTurnExcept",N"Skip turn-in")
  page:option("questSkipGrey", "Do not accept grey quests automatically", "Grey quests give little or no experience.", nil,
      "Only matters while OneForAll's \"Accept quests automatically\" is on. Turn this off to accept grey quests too.")
    page:option("questSkipGreen", "Do not accept green quests automatically", "Green quests are three or more levels below you.", nil,
      "Only matters while OneForAll's \"Accept quests automatically\" is on. You can still accept these quests by hand.")
  end
  page:option("dialogKeys", "Space confirms NPC and quest dialogs outside combat", "Accept, continue or complete quests. Completed quests have priority.")
  page:option("numberKeys", "Use 1–9 and 0 for choices and rewards", "Choose in list order, including with the numeric keypad.", 16)
  page:option("confirmKeys", "Allow Space to confirm selected popups", "Choose below which prompts Space may accept.", 16)
  page:option("confirmAbandon", "Abandon a quest", "Space accepts this action immediately. It may be irreversible.", 32)
  page:option("confirmBinding", "Bind an item on pickup, use or equip", "Space accepts this action immediately. It may be irreversible.", 32)
  page:option("confirmTrade", "End the item trade timer", "Space accepts this action immediately. It may be irreversible.", 32)
  page:option("confirmEnchant", "Replace an enchantment", "Space accepts this action immediately. It may be irreversible.", 32)
  page:option("deathKeys", "Use Space for corpse recovery and resurrection", "Includes spirit healers. Never releases your spirit.", 16)
  page:option("craftKeys", "Use Space to craft or enchant", "Presses the current profession’s Create button once.", 16)
  if withOneForAll then
    page:option("tipRecipeOrigin","Recipe sources","Show known sources on items and spells.")
  if enhancer.TrainingPlan then
    page:option("trainerPlan","Training plan","Next five levels. Enter spell IDs to skip.")
    Settings.Input(page,"trainerSkip",N"Skipped spells")
    Settings.Report(page,"trainerPlan",N"Training plan",enhancer.TrainingPlan)
  end
  page:option("trainerSpellEnhancements", "Class trainer spell details", "Adds spell costs, totals, and learned talent ranks. Requires a UI reload.")
  end
  page:checkbox("Gathering skill reminder", "Warns when you reach the skill level set for each cap.", nil,
    function() return Q.Get("gatheringWarning") end,
    function(value) Q.Set("gatheringWarning", value); page.refreshLayout() end,
    "Once per session and skill cap for Herbalism, Mining and Skinning. Stops after you train to 300.")
  local finishGathering = page:collapsible(function() return Q.Get("gatheringWarning") end)
  for _, cap in ipairs({ 75, 150, 225 }) do
    local key = "gatheringWarning" .. cap
    local row = page:row(L["Skill cap %d"]:format(cap), "Warn from this skill level.")
    page:slider(row, 1, cap, function() return Q.Get(key) end, function(value) Q.Set(key, value) end)
  end
  finishGathering()
  page:option("trainerTrainAll", "Train All button", "Adds a button to learn all available skills at class and profession trainers.", nil,
    tips.trainerTrainAll)
  page:option("questRewardVendorPrices", "Quest reward vendor prices", "Shows the vendor price per item on quest rewards.", nil,
    tips.questRewardVendorPrices)

  page:heading("Sparkles")
  page:checkbox("Sparkles on lootable corpses", "Highlights your nearby lootable interaction target. Enables the interact key.", nil,
    function() return Q.Get("corpseGlow") end,
    function(value) Q.Set("corpseGlow", value); page.refreshLayout() end,
    tips.corpseGlow)
  local finishCorpses = page:collapsible(function() return Q.Get("corpseGlow") end)
  page:option("corpseGlowAll", "All lootable corpses", "Also highlights every corpse you can loot that still has a nameplate.", 16,
    "Without this, only the corpse you would loot with the interact key sparkles.")
  finishCorpses()
  page:checkbox("Sparkles on skinnable corpses", "Highlights corpses that can still be skinned, even after looting.", nil,
    function() return Q.Get("skinGlow") end,
    function(value) Q.Set("skinGlow", value); page.refreshLayout() end)
  local finishSkins = page:collapsible(function() return Q.Get("skinGlow") end)
  page:option("skinGlowKnownOnly", "Only if you know Skinning", "Only highlights them on characters that have learned Skinning.", 16)
  finishSkins()
  local dropRow = page:row("Lower corpse sparkles", "Moves the sparkle on lootable and skinnable corpses down by this many pixels.", nil,
    "Raise it if the sparkle floats too high above the corpse.")
  page:slider(dropRow, 0, 100, function() return Q.Get("corpseGlowDrop") end,
    function(value) Q.Set("corpseGlowDrop", value) end)
  page:checkbox("Sparkles on living enemies", "Highlights attackable enemies with visible nameplates.", nil,
    function() return Q.Get("enemyGlow") end,
    function(value) Q.Set("enemyGlow", value); page.refreshLayout() end,
    "Only enemies with a visible nameplate can sparkle, so keep enemy nameplates turned on (V key).")
  local finishEnemies = page:collapsible(function() return Q.Get("enemyGlow") end)
  page:option("enemyGlowQuestOnly", "Quest enemies only", "Only highlights enemies you still need to kill or loot for a quest.", 16)
  finishEnemies()
  page:option("questObjectGlow", "Sparkles on quest objects", "Highlights one nearby quest object at a time. Enables the interact key and object icons.", nil,
    tips.questObjectGlow)
  page:option("herbGlow", "Sparkles on herbs without Herbalism", "The nearest herb also sparkles if you have not learned Herbalism.", nil,
    tips.herbGlow)

  page:heading("Group & Chat")
  page:option("raidClassNames", "Class-colored player names", "Colors names on Blizzard raid frames, including raid-style party frames.")
  page:option("hidePartySidebar", "Hide party sidebar", "Hide the panel and arrow in parties. Changes wait until combat ends.", nil,
    "Changes made in combat take effect when combat ends.")
  page:option("hideRaidSidebar", "Also hide the sidebar in raids", "Requires Hide party sidebar. Also hides raid controls.", 16)
  page:option("shareGroupLanguage", "Share game language", "Share your WoW client language with your current party or raid, including matched groups.", nil,
    "Only other Enhancer users see it. Handy for knowing which language to write in.")
  page:option("showGroupLanguage", "Show game language in tooltips", "Show the WoW client language shared by group members in their tooltips.", nil,
    "Only shown for members who use the Enhancer and share their language.")
  page:option("readyTimer", "Ready check timer", "Shows seconds left when the group check includes a duration.")
  page:option("noChatFade", "Keep chat messages visible", "Stops fading in standard chat tabs.")
  page:option("whisperSound", "Whisper sound", "Plays after ten seconds of silence from that sender.")
  page:option("highlightMentions", "Highlight my name", "Highlights your first name and surname in chat.")
  page:option("mentionSound", "Mention sound", "Plays when your name is highlighted.", 16)
  if Settings.ChatBar then Settings.ChatBar(page) end
  if hasCVar("showTimestamps") then
    page:option("chatTimestamps", "Show chat timestamps", "Shows the time in 24-hour format on new chat messages.")
  end
  if hasCVar("chatStyle") then
    page:option("classicChatInput", "Classic chat input", "Hides the input line after you send a message.")
  end
  page:option("chatSearch", "Search saved chat", "Search previous sessions by text, sender and channel. Requires Chat history.")
  local searchRow = page:row("Search saved chat", nil, 16, "Press Enter to search. Select text and press Ctrl+C.")
  local search = UI.GoldButton(searchRow, L["Search"], 110, 22)
  search:SetPoint("RIGHT", -10, 0)
  page:shareHelp(searchRow, search)
  search:SetScript("OnClick", function() enhancer.OpenChatSearch() end)
  page:addRefresher(function() search:SetEnabled(Q.Get("chatSearch")) end)
  page:option("chatScrollback", "Chat history", "Restores chat after reloading or logging in.", nil,
    tips.chatScrollback)
  local historyRow = page:row("Lines to keep per chat tab", nil, 16,
    "Prat or ForeverPlus controls restoration while its chat history is enabled.")
  page:slider(historyRow, 1, 1000, function() return enhancer.ChatHistoryLimit() end,
    function(value) Q.Set("chatScrollbackLines", value) end)
  page:option("hideCombatLog", "Hide combat log", "Hides the docked combat log tab. Requires a UI reload.", nil,
    "The combat log keeps working; only its tab is hidden. It must be docked to the main chat window.")

  if withOneForAll then
    page:heading("Wishlist")
    page:option("wishlistPrices","Shopping costs","Missing tradeable items. ? means unknown.")
  if enhancer.WishPrices then Settings.Report(page,"wishlistPrices",N"Shopping costs",enhancer.WishPrices) end
  page:option("wishlistOverview", "Wishlist overview", "Adds an Overview button to the Wishlist tab. Requires a UI reload.")
    page:option("wishlistGroupSources", "Group wishlist by source", "Group the overview by dungeon or profession, with the most wished items first.", 16)
    page:option("wishlistPopout", "Open wishlist in a separate window", "Opens the Wishlist overview in a movable window.", 16)
    page:option("wishlistAuctionatorSync", "Sync wishlist with Auctionator", "Keeps a separate Auctionator shopping list of this character's tradeable wishlist items.", nil,
    "In Auctionator's Shopping tab the list is called \"OFA Wishlist\" with your character's name, and it is kept up to date for you.")
  end
  Settings.SetArrowsSection(page)

  page:heading("Dungeons")
  local roles = {
    { "TANK", N"Tank" },
    { "HEALER", N"Heal" },
    { "DAMAGER", N"DD" },
  }
  local refreshRole
  local roleRow = page:checkbox("Default dungeon finder role",
    "Saves the role per character and uses it for all specializations.", nil,
    function() return Q.Get("defaultDungeonRoleEnabled") end,
    function(value) Q.Set("defaultDungeonRoleEnabled", value); refreshRole(); page.refreshLayout() end,
    "Choose the role in the menu on the right; the options below decide when it is set.")
  local rolePicker = FLT.SkinBlizz(CreateFrame("DropdownButton", nil, roleRow, "WowStyle1DropdownTemplate"))
  rolePicker:SetSize(140, 22)
  rolePicker:SetPoint("RIGHT", -10, 0)
  refreshRole = function()
    rolePicker:SetShown(Q.Get("defaultDungeonRoleEnabled"))
    local role = enhancer.DungeonRole.Get()
    for _, entry in ipairs(roles) do
      if role == entry[1] then rolePicker:OverrideText(L[entry[2]]); break end
    end
  end
  rolePicker:SetupMenu(function(_, menu)
    for _, entry in ipairs(roles) do
      menu:CreateRadio(L[entry[2]], function(role) return enhancer.DungeonRole.Get() == role end,
        function(role) enhancer.DungeonRole.Set(role); refreshRole() end, entry[1])
    end
  end)
  page:addRefresher(refreshRole)
  local finishRoles = page:collapsible(function() return Q.Get("defaultDungeonRoleEnabled") end)
  page:option("defaultDungeonRoleLogin", "Apply role on login",
    "Sets your role when you log in with this character.")
  page:option("defaultDungeonRoleJoin", "Apply role when joining a group",
    "Sets your role when you join a group. Other players joining leave it unchanged.")
  page:option("defaultDungeonRoleReload", "Apply role on UI reload",
    "Leave this off to keep your manual choice after /reload.")
  finishRoles()
  page:option("groupPresets","Search presets","Save in Filter. Missing details stay visible.")
  Settings.Input(page,"groupArea",N"Zone name")
  Settings.Input(page,"groupLanguage",N"Extra languages (deDE enUS)")
  page:option("groupSearchFilter", "Group finder filters", "Adds a menu to filter solo players by role and class or sort them by level or class in the group browser.", nil,
    tips.groupSearchFilter)
  if withOneForAll then
    page:option("dungeonSplits","Boss splits","Dungeon times required. Compare matching runs.")
  if enhancer.DungeonTimes then
    Settings.Report(page,"dungeonSplits",N"Boss splits",enhancer.DungeonTimes.SplitReport)
  end
  page:option("dungeonTimes", "Dungeon times", "Keeps completed dungeon times and averages for this character and your account. Requires a UI reload.", nil,
    tips.dungeonTimes)
    page:option("dungeonQuestLinks", "Dungeon boss quest links", "Adds boss quest markers and links to the dungeon quest list. Requires a UI reload.", nil,
    "Bosses that drop or finish one of your quests get a mark in OneForAll's dungeon view. The dungeon tracker settings get a switch to hide them.")
  end

  page:heading("Map & Travel")
  if withOneForAll then
    page:option("mapQuestPinPriority", "Quest icons in front", "Draws overlapping OneForAll and Enhancer markers behind quest icons.", nil,
    "Quest givers and turn-ins stay clickable when another marker sits on the same spot.")
    page:option("mapSpiritHealers", "Spirit Healers on the world map", "Shows Spirit Healer locations on supported zone maps.", nil,
    tips.mapSpiritHealers)
  end
  page:checkbox("Felwood plants", "Shows flower and fruit locations on the Felwood world map.", nil,
    function() return Q.Get("mapFelwood") end,
    function(value) Q.Set("mapFelwood", value); page.refreshLayout() end)
  local finishFelwood = page:collapsible(function() return Q.Get("mapFelwood") end)
  if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("FelwoodSongflowerFruits") then
    page:row("Another Felwood addon draws its own icons", "They keep their size. Type /fsf map to hide them.")
  end
  page:option("felwoodSong", "Songflower", "10 locations")
  page:option("felwoodBerries", "Windblossom Berries", "10 locations")
  page:option("felwoodRoots", "Whipper Root Tuber", "6 locations")
  page:option("felwoodBreath", "Night Dragon's Breath", "4 locations")
  page:option("felwoodBlack", "Black icon background", "Improves contrast on bright terrain.")
  page:option("felwoodHarvest", "Track Felwood harvests", "Left-click a pin to mark your harvest. Right-click to clear. Estimates need Layer Swap.")
  page:option("felwoodRound", "Round icons", "Shows circles that always keep their background.")
  local size = page:row("Icon size", "Size of Felwood icons in pixels.")
  page:slider(size, 2, 20, function() return Q.Get("felwoodSize") end,
    function(value) Q.Set("felwoodSize", value) end)
  local opacity = page:row("Opacity in percent", "Lower values dim the Felwood icons.")
  page:slider(opacity, 10, 100, function() return Q.Get("felwoodAlpha") end,
    function(value) Q.Set("felwoodAlpha", value) end)
  finishFelwood()
  page:option("mapFishingLevels", "Fishing skill on the world map", "Shows the minimum fishing skill when hovering over a zone and at the top right of its map.")
  page:option("mapWowheadLinks", "Wowhead quest links", "Shows a copyable Wowhead link for the selected quest at the top of the world map.", nil,
    "Click the link, press Ctrl+C and paste it into your browser.")
  page:option("questZoneTracking", "Track all quests of a zone", "Adds a checkbox to every zone in the quest log.", nil,
    "Tick it to track every quest of that zone, up to the game's limit. Untick it to stop tracking them.")
  if withOneForAll and FLT.ApplySquareMinimap then
    page:option("mmSquare","Square minimap","A square minimap with a thin black frame.")
  else
    page:option("squareMap","Square minimap","Reload required. Disable other minimap shapes.")
  end
  page:option("minimapArrowOnTop", "Player arrow on top", "Shows your minimap arrow above quest icons.")
  page:option("minimapGroupOnTop", "Group members on top", "Shows party and raid members above quest icons on the minimap.")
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
  if not (FLT.QoLExtras and FLT.QoLExtras.FadeSetup) then
    page:checkbox("Fade world map while moving", "Makes the world map transparent while your character moves.", nil,
      function() return C_CVar.GetCVarBool("mapFade") end,
      function(value) Q.Set("mapFadeWhileMoving", value) end)
  end

  if withOneForAll then
    page:heading("Flight Masters")
    page:option("lmFlightStatus", "Show collection status", "Colours flight master pins and shows collection status in tooltips.", nil,
    "Unknown: OneForAll only knows a continent's flight paths after you have opened its flight map once.")
    page:option("lmFlightTooltipColor", "Colour tooltip text", "Uses collection colours for the status text.", 16)
    for _, entry in ipairs({
      {N"Collected: Yes", "lmFlightKnownColor"},
      {N"Collected: No", "lmFlightLockedColor"},
      {N"Collected: Unknown", "lmFlightUnknownColor"},
    }) do
      local key = entry[2]
      local holder = page:row(entry[1], nil, nil, "Click to choose a colour.")
      page:swatch(holder, function() return Q.Get(key) end, function(colour) Q.Set(key, colour) end)
    end
    page:option("flightRemindToast", "Flight master reminder on screen", "Also shows OneForAll's flight master reminder as a short warning in the middle of the screen, with a sound.", nil,
    "Needs OneForAll's \"Flight master reminder\" (Quality of Life page).")
    page:option("announceFlights", "Announce flights in party chat", "Posts your destination, flight time and arrival time in party chat when you take a flight.")
    page:option("flightMasterTimes", "Flight times at the flight master", "Shows how long the flight takes in the tooltip of each destination on the flight master's map, also on the large flight map.")

    page:heading("Minimap elements")
  for _, entry in ipairs({
    { "hideMinimapClock", N"Hide clock", N"Hides the clock at the minimap." },
    { "hideMinimapCalendar", N"Hide calendar", N"Hides the calendar button at the minimap." },
    { "hideMinimapTracking", N"Hide tracking button", N"Hides the tracking button at the minimap." },
    { "hideMinimapZone", N"Hide zone name", N"Hides the zone name above the minimap." },
  }) do
    local key, mode = entry[1], nil
    local function showMode() mode:SetShown(Q.Get(key) and true or false) end
    local holder = page:checkbox(entry[2], entry[3], nil, function() return Q.Get(key) end,
      function(value) Q.Set(key, value); showMode() end,
      N"Choose on the right whether it stays hidden or appears while the mouse is over the minimap. Hidden elements cannot be clicked.")
    mode = page:picker(holder, 160, { { key = "always", label = N"Always hidden" }, { key = "hover", label = N"Show on mouseover" } },
      key .. "Mode")
    page:addRefresher(showMode)
  end

  page:heading("Minimap Buttons")
    page:option("enhancedMinimapCollector", "Enhanced minimap collector", "Use the Enhancer's collector with button sizing, exclusions, and drag ordering. Requires a UI reload.", nil,
    "Drag icons in the collector to reorder them. Buttons you exclude below stay on the minimap.")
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
          function() return Q.Get(shownKey) ~= false end, function(value) Q.Set(shownKey, value) end,
          N"Untick to hide it. Click the swatch to choose the colour and its opacity.")
        local function saved()
          local c = Q.Get(key)
          if type(c) ~= "table" then c = default end
          return { c[1], c[2], c[3], c[4] or default[4] }
        end
        local button, showColour = page:swatch(colourRow, saved)
        button:SetScript("OnClick", function()
          local old = saved()
          local oldAlpha = old[4]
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
      end
      local exclusions = page:row("Minimap button exclusions", "Checked buttons stay on the minimap.", nil,
        "Click to open the list, then tick each button that should stay on the minimap.")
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
  end

  page:heading("Tooltips")
  if withOneForAll then
    page:option("tipMouseNoUnitFrames", "Keep unit frame tooltips in their usual position", "Keeps party, raid, and other unit frame tooltips away from the mouse.", nil,
    "Only matters while OneForAll shows tooltips at the mouse.")
    page:option("playerTooltipTalents", "Player talent summary", "Shows the main talent tree and points spent in each tree on player tooltips.", nil,
    tips.playerTooltipTalents)
    page:option("talentSharing", "Share talents", "Exchanges talent points together with your GearScore.", 16, "Sends your talent points per tree with your GearScore and receives those of other players, Gearscore Forever users included. They appear in the Group Finder and on player tooltips until you inspect the player. Requires Player talent summary and Share GearScore.")
    page:option("talentLayout", "Alternative talent design", nil, 16, "Moves the point totals below the main talent tree so the name has its own line.")
    page:option("talentIcons", "Talent tree icons", nil, 16, "Adds an icon before each tree’s points when the class has artwork available.")
    page:option("gatheringSkillRequirements", "Gathering skill requirements", "Shows required and current skill on herb and ore tooltips.", nil,
    tips.gatheringSkillRequirements)
    page:option("skinningSkillRequirements", "Skinning skill requirements", "Shows required and current Skinning skill on beast, dragonkin and skinnable corpse tooltips.")
  end
  page:option("keepOrTossTooltip", "Keep or Toss", "Shows on item tooltips which quests need the item and whether you can toss it. Needs Questie (QuestieDB).", nil,
    tips.keepOrTossTooltip)
  page:option("keepOrTossQuestItemsOnly", "Only quest items", "Only shows it on quest items, not on trade goods or other items a quest asks for.", 16)
  page:option("keepOrTossActiveOnly", "Only active quests", "Only lists quests in your quest log, and shows nothing when none of them need the item.", 16)
  page:option("tooltipIDs", "Item and spell IDs", "Shows the ID in item, spell and buff tooltips. Useful for macros and bug reports.")

  Settings.TooltipOptions(page)

  page:heading("Combat & Healing")
  page:option("fishingPoleWarning", "Fishing pole warning", "Warns on screen and in chat if you enter combat with a fishing pole equipped.")
  page:option("autoAcceptResurrect", "Accept resurrection automatically", "Accepts resurrections at once, unless the caster is in combat.")
  page:option("acceptCombatRes", "Also accept resurrection in combat", "You may die again if the fight is still going.", 16)
  page:option("releaseInBattleground", "Release spirit in battlegrounds", "Releases after the delay unless you can self-resurrect.")
  page:slider(page:row(N"Release delay (ms)",nil,16,N"Releases after the delay unless you can self-resurrect."),0,3000,function() return Q.Get("releaseDelay") end,
    function(value) Q.Set("releaseDelay",value) end,50)
  Settings.Input(page,"releaseExcept",N"Excluded map IDs")
  page:option("levelNotice", "Show level gains and new trainer spells", "Lists attribute gains and spells available at your new level.")
  page:option("restIndicator", "Show when resting", "Shown in inns and other resting areas.")
  page:option("targetRange", "Show estimated target distance", "Shows a range when the exact distance is unavailable.")
  page:option("combatAlert", "Announce entering and leaving combat", "Local screen messages only. Nothing is sent to chat.")
  page:option("potionAlert", "Notify when a used potion is ready again", "Requires another potion of the same kind in your bags.")
  page:option("talentAlert", "Remind me about unspent talent points", "Visible outside combat while points are available.")
  page:option("legacyAlert", "Remind me about unspent Legacy points", "Visible outside combat while points are available.")
  page:option("deathAlert", "Show group deaths on screen", "Local screen messages only. Nothing is sent to chat.")
  page:option("deathRole", "Include the role icon", "Shown when a group role has been assigned.", 16)
  page:option("deathSound", "Play a warning sound on death", "Uses the raid warning sound.", 16)
  page:option("instanceLogging", "Record combat logs in dungeons and raids", "Writes local log files. Stops on leaving if started here.")
  page:option("healBotLowRank", "Check HealBot and Healer spell ranks", "Offers the highest known rank for HealBot and Healer click bindings.", nil,
    "After you learn a new rank, you are asked whether to raise your HealBot and Healer bindings to it. Nothing changes without your confirmation.")
  page:option("learnedSpellBar", "Offer new spells for the action bar", "Asks to add newly learned abilities to the action bar.", nil,
    tips.learnedSpellBar)
  page:option("castTicks", "CastTicks", "Adds channel ticks and a spell queue zone to the default player cast bar.")
  page:option("castTicksChannel", "Channel ticks", "Marks recurring channel ticks and flashes as each tick is reached.", 16)
  page:option("castTicksQueue", "Spell queue zone", "Shows the spell queue window at the end of normal casts.", 16,
    "During this last part of a cast you can already press your next spell; it starts right after the current one.")
  page:option("craftCastTime", "Show crafting time", "Shows the time left for the current item on the cast bar. For batches, also shows the estimated total unless OneForAll already displays it above the bar.")
  page:option("hearthstoneCastTime", "Show Hearthstone cast time", "Shows the time left on the player cast bar while using your Hearthstone.")
  page:option("spellCastTime", "Show spell cast time", "Shows the time left for spells and channels on the player cast bar. Crafting and Hearthstone have separate switches.")

  if Settings.ItemMacros then Settings.ItemMacros(page) end
  if enhancer.WeaponSwapEditor then
    page:heading("Weapon Swap")
    page:option("weaponSwap", "Weapon swap macros", "Keeps every macro with a line #set1 to #set5 equipping that set's weapons. Swaps work in combat; the macro text updates after combat.", nil,
      "The first time, set 1 is what you wear and set 2 the other style from your bags. Your other macro lines are kept.")
    page:option("weaponSwapAutoUpdate", "Update when I equip a new weapon", "A new weapon replaces the one of the same kind in your sets (sword for sword, shield for shield) if it is at least as good.", 16)
    -- last on the page: its height changes with the number of sets, so page.y follows it and the page is resized
    local top = page.y - 4
    local editor, refresh = enhancer.WeaponSwapEditor(page.rowParent, function(height)
      page.y = top - height - 4
      if page.refreshLayout then page.refreshLayout() else page:resize(-page.y + 8) end
    end)
    editor:SetPoint("TOPLEFT", 0, top)
    editor:SetPoint("TOPRIGHT", 0, top)
    page:addRefresher(refresh)
    refresh()
  end
end

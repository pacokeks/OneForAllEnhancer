-- Startup: checks that OneForAll (or, without it, Core/Standalone.lua's stand-in) is usable, shares the private table
-- with the sub-addons, merges Enhancer's defaults into the QoL store and registers /ofaenhancer and /ofae.
local addon, enhancer = ...
local FLT = OneForAll or enhancer.OneForAllShim
enhancer.OneForAllShim = nil
if not (FLT and FLT.QoL and FLT.QoL.DEFAULTS and FLT.UI and FLT.SafeCall) then
  if GetLocale and GetLocale() == "ruRU" then
    print("Не удалось запустить OneForAll Enhancer. Настройки и интерфейс OneForAll недоступны.")
  else
    print("OneForAll Enhancer could not start. OneForAll's settings and UI are unavailable.")
  end
  return
end
enhancer.OneForAll = FLT
FLT.Enhancer = enhancer
-- the sub-addons find the core here (their Init.lua); WoW shares tables between addons only through globals
OneForAllEnhancer = enhancer

-- WoW Forever: UnitName gives (first name, surname), there are no realms, and chat or addon senders arrive as
-- "First Surname". Characters may share a first name, so they also share every per-character saved file.
function enhancer.FullName(unit)
  local first, surname = UnitName(unit)
  if FLT.IsSecret(first, surname) or type(first) ~= "string" or first == "" then return nil end
  if type(surname) ~= "string" or surname == "" then return first end
  local sep = Constants and Constants.CharacterNameSeparatorConsts
  return first .. (sep and sep.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. surname
end

-- a sender is this unit when it names its full name, or only its first name; a "-Realm" part is ignored
function enhancer.SameName(sender, unit)
  if type(sender) ~= "string" or FLT.IsSecret(sender) then return false end
  sender = sender:match("^(.-)%-[^%-]+$") or sender
  return sender ~= "" and (sender == enhancer.FullName(unit) or sender == FLT.Str(UnitName(unit)))
end

-- db[field] of this character, kept by GUID in db[field .. "ByChar"]. The first character that asks takes over the
-- old shared table, the others start empty. peek = only read: nil while this character has none yet.
function enhancer.CharData(db, field, peek)
  local key = FLT.CharKey and FLT.CharKey()
  if type(db) ~= "table" or not key then return nil end
  if peek and not (type(db[field .. "ByChar"]) == "table" and type(db[field .. "ByChar"][key]) == "table")
    and type(db[field]) ~= "table" then return nil end
  local byChar = type(db[field .. "ByChar"]) == "table" and db[field .. "ByChar"] or {}
  db[field .. "ByChar"] = byChar
  if type(byChar[key]) ~= "table" then
    byChar[key] = type(db[field]) == "table" and db[field] or {}
    db[field] = nil
  end
  return byChar[key]
end

local Q = FLT.QoL
local defaults = {
  kickTrackerLockout = false,
  meterCompare = false,
  healerReady = true,
  dungeonSplits = false,
  groupPresets = false, groupFilters = {}, groupArea = "", groupLanguage = "",
  fishingRoute = false, fishingCompare = false,
  barsPreview = false,
  macroPreview = false,
  trainerPlan = false, trainerSkip = "",
  questExceptions = false, questAcceptExcept = "", questTurnExcept = "",
  wishlistPrices = false,
  rareWishlist = false, rareFavorites = "",
  gsGroupEnchants = false,
  tipRecipeOrigin = false,
  releaseDelay = 500, releaseExcept = "",
  squareMap = false,
  layerSwap = true, layerHost = false, layerAccept = true, layerLeave = true,
  layerNearby = true,
  layerLocked = false, layerPosition = { 0, 0 }, layerBgAlpha = 100,
  playerTooltipTalents = true, talentSharing = true,
  talentLayout = false,
  talentIcons = false,
  tipBorder = false,
  tipQuality = false,
  tipWidth = 2,
  tipTint = false,
  tipIntensity = 20,
  tipName = false,
  tipScale = false,
  tipScalePct = 100,
  tipOpacity = false,
  tipOpacityPct = 90,
  tipPortrait = false,
  tipFlat = false,
  tipNoPlayers = false,
  tipNoNPC = false,
  tipDock = false,
  tipSide = "auto",
  tipResize = false,
  tipSize = 100,
  tipZoom = 70,
  tipFaction = false,
  tipFactionSize = 16,
  tipClass = false,
  tipPvP = false,
  tipRank = false,
  tipGuild = false,
  tipRole = false,
  tipRare = false,
  tipStatus = false,
  tipTarget = false,
  tipIcons = false,
  tipIconSize = 16,
  tipHealth = false,
  tipHealthHeight = 14,
  tipHealthText = false,
  tipHealthPct = false,
  tipHealthAlt = false,
  tipHealthMode = "class",
  tipPower = false,
  tipPowerHeight = 14,
  tipPowerText = false,
  tipPowerPct = false,
  tipSmooth = false,
  tipDuration = 150,
  gsItemLayout = false,
  gsItemHideScore = false,
  gsItemHideLevel = false,
  gsItemCompare = false,
  gsPlayerLayout = false,
  gsPlayerHideScore = false,
  gsPlayerHideLevel = false,
  gsEnchanted = false, gsCompare = false,
  gsLevelCompare = false,
  gsMissing = false,
  gsProgress = false,
  gsCached = false, gsGroupFinder = true, gsSharing = true, gsNearby = true, gsRelay = true, gsTaco = true,
  gatheringSkillRequirements = false,
  skinningSkillRequirements = false,
  keepOrTossTooltip = false,
  keepOrTossQuestItemsOnly = true,
  keepOrTossActiveOnly = false,
  hunterPetSkills = false,
  priestExecute = false, priestMargin = 10, priestCombat = false, priestForm = false,
  priestInstances = false, priestWeaving = false, priestPlates = true, priestTarget = false,
  priestZone = true, priestLine = true, priestHighlight = false, priestThickness = 2,
  priestZoneAlpha = 35, priestLineWidth = 2, priestIcon = true, priestSize = 28, priestX = 6, priestY = 0,
  priestTargetZone = true, priestTargetLine = true, priestTargetIcon = true,
  priestTargetSize = 28, priestTargetX = 6, priestTargetY = 0,
  priestGlow = true, priestPulse = true, priestIntensity = 80, priestPulseSpeed = 5,
  priestCooldown = true, priestHideCooldown = false, priestCrit = false, priestCritAlpha = 25,
  priestCritIcon = false, priestDemise = false, priestOpacity = 100,
  priestZoneColor = { 0.62, 0.24, 1 }, priestLineColor = { 0.90, 0.76, 1 },
  priestGlowColor = { 0.78, 0.42, 1 }, priestCritColor = { 1, 0.78, 0.15 },
  shareGroupLanguage = true,
  showGroupLanguage = true,
  questRewardVendorPrices = true,
  corpseGlow = false,
  corpseGlowAll = true,
  enemyGlow = false,
  skinGlow = false,
  skinGlowKnownOnly = false,
  corpseGlowDrop = 20,
  enemyGlowQuestOnly = false,
  questObjectGlow = false,
  herbGlow = false,
  merchantKnownRecipes = false, bagKnownRecipes = false,
  merchantBlockedRecipes = false,
  recipeUseSkill = true,
  recipeSwapSides = false,
  recipeXSize = 18,
  recipeXOutline = true,
  nearbyRareAlerts = false, nearbyRareAlertsPos = { 0, -160 }, nearbyRareLootFound = {}, nearbyRareHistory = {},
  rareAlertNpcs = true, rareAlertContainers = true, rareAlertEvents = true, rareScanWorldMap = true, rareDungeonNpcs = true, rareScanSoftInteract = true, rareScanMacro = true,
  rareUseWowNames = true, rareMapNpcs = true, rareMapContainers = true, rareMapEvents = true, rareMapHidden = {},
  rareAlertSound = true, rareAlertMessages = true, rareAlertButton = true, rareAlertLoot = true,
  rareSortLoot = true,
  bagnonBlizzardStyleSort = false,
  bagnonSortOrder = {},
  bagnonAltClickLock = false,
  easyItemDestroy = false,
  hearthstoneCooldown = false,
  bagnonLockIcons = true,
  bagnonMoveLock = true,
  bagSlotLocks = false, bagLockIcons = true, bagMoveLock = true,
  baganatorItemLevel = false, baganatorMinimumLevel = 11, baganatorItemBind = false,
  baganatorRarity = true, baganatorJunk = false, baganatorJunkGray = true,
  baganatorJunkDark = true, baganatorJunkIntensity = 100,
  blizzardItemLevel = false, blizzardMinimumLevel = 11, blizzardItemBind = false,
  blizzardRarity = true, blizzardJunk = false, blizzardJunkGray = true,
  blizzardJunkDark = true, blizzardJunkIntensity = 100,
  ellesmereItemLevel = false, ellesmereMinimumLevel = 11, ellesmereItemBind = false,
  ellesmereRarity = true, ellesmereJunk = false, ellesmereJunkGray = true,
  ellesmereJunkDark = true, ellesmereJunkIntensity = 100,
  bagnonItemLevel = true,
  bagnonMinimumLevel = 11,
  bagnonItemBind = true,
  bagnonRarity = true,
  bagnonJunk = true,
  bagnonJunkGray = true,
  bagnonJunkDark = true,
  bagnonJunkIntensity = 100,
  tipMouseNoUnitFrames = false,
  healBotLowRank = false,
  learnedSpellBar = false,

  castTicks = false,
  craftCastTime = true,
  hearthstoneCastTime = true,
  spellCastTime = true,
  weaponSwap = false,
  weaponSwapAutoUpdate = true,
  castTicksChannel = true,
  castTicksQueue = true,
  hunterRangeBar = false, hunterRangePos = { 0, -180 },
  willToSurvive = false, willToSurviveCharacters = {}, willToSurviveShift = "off",
  willToSurviveDiscolored = "off", willToSurviveBanner = true, willToSurviveNotices = true,
  pvpFlagAlerts = false, pvpFlagLogin = true, pvpFlagTerritory = true, pvpFlagBadge = true,
  pvpFlagNearby = true, pvpFlagTargeted = true, pvpFlagEnemyFlagged = true, pvpFlagGuard = true, pvpFlagGroup = true,
  pvpFlagQuiet = true, pvpFlagSound = "Master", pvpFlagFlash = true, pvpFlagTaskbar = true, pvpFlagChat = true,
  gearScoreTooltip = true, gearScorePlayerTooltip = true, gearScoreSlots = true,
  gsSlotLevel = true, gsSlotScore = true, gearScoreTotal = true,
  gsTotalLevel = true, gsTotalScore = true, gearScoreEnchants = true,
  gsInspect = true, gsInspectSlots = true, gsInspectSlotLevel = true, gsInspectSlotScore = true,
  gsInspectTotal = true, gsInspectTotalLevel = true, gsInspectTotalScore = true, gsInspectEnchants = true,
  pvpFlagClickTarget = true, pvpFlagPing = "warning", pvpFlagPosition = { 0, -235 },
  worldFreeLoot = false, worldLootNames = {},
  dungeonGroupLoot = true,
  lootFeedTextStyle = "standard",
  lootFeedStyling = true,
  trainerSpellEnhancements = true,
  gatheringWarning = true,
  gatheringWarning75 = 65, gatheringWarning150 = 140, gatheringWarning225 = 215,
  trainerTrainAll = false,
  dungeonQuestLinks = true,
  dungeonTimes = true,
  defaultDungeonRoleEnabled = false, defaultDungeonRole = "DAMAGER",
  defaultDungeonRoleLogin = true, defaultDungeonRoleJoin = true, defaultDungeonRoleReload = false,
  groupSearchFilter = false,
  decurseHighlightMagic = true, decurseHighlightCurse = true, decurseHighlightPoison = true, decurseHighlightDisease = true,
  decurseClick = true, decurseLocked = false,
  decurseClickLeft = "cure1", decurseClickRight = "cure2", decurseClickMiddle = "cure3",
  decurseClickShift = "target", decurseClickCtrl = "left",
  decurseTooltip = true,
  decurseIcon = false, decurseIconSize = 80, decurseTime = false, decurseTimeSize = 10,
  decursePets = false,
  decurseEnemy = false, decurseEnemyPos = { 0, 170 },
  decursePlayer = false, decursePlayerSize = 24, decursePlayerX = 0, decursePlayerY = 0,
  decurseBlizzard = false, decurseBlizzardSize = 24, decurseBlizzardX = 0, decurseBlizzardY = 0,
  decurse = false, decurseHealBot = false, decurseHealBotSize = 24, decurseHealBotX = 0, decurseHealBotY = 0, decursePos = { 0, -150 }, decurseSize = 20, decurseInitials = false, decurseFrameAlpha = 35,
  decurseLeftColor = { 0.8, 0, 0 }, decurseRightColor = { 0.3, 0.3, 0.8 }, decurseMiddleColor = { 0.8, 0.5, 0.25 },
  decurseMagicColor = { 0.2, 0.6, 1 }, decurseCurseColor = { 0.6, 0, 1 },
  decursePoisonColor = { 0, 0.6, 0 }, decurseDiseaseColor = { 0.6, 0.4, 0 },
  decurseColorByButton = true, decurseBorder = true, decurseBorderAlpha = 20, decurseStealth = true, decurseCooldown = true, decurseAbolish = true,
  decurseEnhancerFrames = false, decurseEnhancerAlpha = 100, decurseEnhancerBorderOnly = false,
  decurseEnhancerFillAlpha = 100,
  decurseGreen = true, decurseGreenAlpha = 35,
  -- Healer frames
  healer = false, healerHideBlizzard = false, healerLocked = false, healerPos = { 28.68, 58.04 }, healerOptionsButton = true, healerScale = 100,
  healerSelf = true, healerTanks = true, healerHealers = true, healerStackHealers = true, healerTanksTitle = true, healerHealersTitle = true, healerGroupTitles = true, healerGroup = true, healerRaid = true, healerPets = true, healerPetPosition = "after",
  healerTarget = false, healerTargetTarget = false, healerFocus = false, healerFocusTarget = false,
  healerSort = "group", healerPlayerFirst = true, healerGroupColumns = true, healerColumns = 1, healerSolo = true,
  healerWidth = 80, healerHeight = 30, healerColGap = 2, healerRowGap = 1, healerPadding = 6,
  healerTexture = "smooth", healerBarColour = "mix", healerCustomColour = { 0.4, 0.7, 0.7 },
  healerOORAlpha = 40, healerDimHealthy = true, healerDimAlpha = 25, healerAlertOOC = 90, healerAlertIC = 98,
  healerBorder = false, healerRounded = false, healerRoundRadius = 4, healerBorderSize = 1, healerBorderColour = { 0.1, 0.1, 0.3 },
  healerRaiseBorder = true, healerRaiseColour = { 0.2, 1, 0.2 },
  healerFrameColour = { 0.2, 0.2, 0.7, 0.1 }, healerFrameBorderColour = { 0, 0, 0, 0.4 },
  healerFont = "roboto", healerNameSize = 10, healerHealthSize = 10, healerOutline = false, healerDarkBack = false, healerRedDead = true, healerTooltip = true, healerTooltipPosition = "below", healerTooltipHidden = "", healerNameChars = 0,
  healerTooltipHideCombat = false, healerTooltipCooldowns = false,
  healerNameColour = "class", healerHealthColour = "class", healerHealthText = "current", healerNumbers = "auto",
  healerPower = false, healerPowerHeight = 5, healerPowerManaOnly = false, healerPowerHealersOnly = false,
  healerDebuffs = true, healerDebuffColour = false, healerDebuffScale = 40, healerDebuffMax = 4,
  healerDebuffDuration = true, healerDebuffStacks = false, healerDebuffTextSize = 8, healerDebuffFont = "same", healerDebuffOutline = true, healerDebuffAll = false,
  healerBuffs = true, healerBuffScale = 40, healerBuffMax = 4, healerBuffDuration = true, healerBuffStacks = false,
  healerBuffTextSize = 8, healerBuffFont = "same", healerBuffOutline = true, healerBuffHidden = "", healerBuffWatch = "",
  healerBuffExtra = "", healerDebuffExtra = "6788", healerDebuffHidden = "",
  healerDurationShow = 9, healerBuffDurationShow = 5, healerDurationWarn = 3,
  healerStatus = true, healerStatusHidden = "", healerRoleIcons = true, healerRoleIconsHidden = "", healerRoleIconSize = 40, healerRoleIconX = 1, healerRoleIconY = 1, healerIncomingHeals = true, healerAbsorbs = true, healerAggro = true, healerAggroColour = { 1, 0, 0 }, healerCastOnDown = false, healerResurrect = true, healerClickTabs = true, healerAttackSpells = true, healerBgAlpha = 100,
  fishing = true, fishingDoubleClick = true, fishingDoubleClickTime = 400, fishingModifier = "NONE", fishingWithoutPole = false,
  fishingKey = "", fishingKeyOnlyWithPole = true, fishingReelWithKey = true, fishingAutoLoot = true,
  fishingLoud = true, fishingLoudness = 200, fishingAutoLure = true, fishingLure = 0, fishingLureRenew = 0,
  fishingAutoEquip = true, fishingSwapArmor = true, fishingRestoreWalking = true, fishingRestoreDistance = 5,
  fishingWeaponsOnCombat = true, fishingUseSets = true, fishingHook = true, fishingChat = true, fishingCVars = false,
  fishingLootSkipJunk = false, fishingLureWarn = true, fishingFindFish = true, fishingLog = true,
  fishingJournal = true, fishingProfessionList = true, fishingJournalMissing = true, fishingJournalJunk = false, fishingJournalSort = "count",
  fishingValueSource = "auction", fishingPriceHistory = true, fishingPriceDays = 30,
  fishingTooltipItem = true, fishingTooltipPrices = true, fishingTooltipStock = true, fishingTooltipSpell = true,
  fishingSession = true, fishingSessionPoleOnly = true, fishingSessionPause = 10, fishingSessionDay = false, fishingSessionPos = { 300, -100 }, fishingBgAlpha = 80,
  fishingHud = true, fishingHudTimer = true, fishingHudLure = true, fishingHudZone = true, fishingHudY = -140,
  fishingFood = false, fishingHudFood = true, fishingHudSkill = true, fishingFocus = false, fishingContest = true,
  fishingSoundCatch = false, fishingSoundEscaped = true, fishingSoundRecast = false, fishingRecastDelay = 10, fishingBagsFull = true,
  fishingSoundBackground = true, fishingMutePets = false, fishingGoals = true,
  fishingMapTrainers = true, fishingMapVendors = true, fishingMapInFront = false,
  kickTracker = false, kickTrackerSync = true, kickTrackerAutoOpen = false, kickTrackerSkipConfirm = true, kickTrackerPos = { 0, 0 }, kickTrackerWidth = 230, kickTrackerBgAlpha = 70, kickTrackerDetailed = false, kickTrackerShowEffects = true, kickTrackerFirstName = false,
  rollTracker = false, rollTrackerAutoOpen = true, rollTrackerPos = { 0, 0 }, rollTrackerSize = { 260, 280 }, rollBgAlpha = 100,
  rollWorld = true, rollPvP = false, rollDungeon = true, rollRaid = true,
  rollIgnoreDouble = false, rollRejectBounds = false, rollPromote69 = false, rollMainOff = false, rollShowNotRolled = true,
  rollClearOnClose = true, rollClearOnAnnounce = true, rollCloseOnAnnounce = true, rollCloseOnClear = true,
  rollClearOnDungeon = false, rollClearOnStart = false, rollOpenOnStart = false, rollClassColors = true, rollClassIcons = true, rollGuildRank = true,
  rollAutoAnnounce = false, rollAnnounceList = 1, rollAnnounceIgnoreDouble = true, rollAnnounceRejectBounds = false,
  rollAutoCountdown = false, rollCountdown = 5, rollCountdownRefresh = 3,
  rollLoot = false, rollCsvTab = false, rollLootSmallFont = true, rollLootShort = false, rollLootIcons = true,
  rollLootEuropean = true, rollLootHideYear = false, rollLootHideDate = false, rollLootHideTime = false, rollLootFirstName = false,
  rollLootSolo = true, rollLootParty = true, rollLootSmallRaid = true, rollLootBigRaid = true, rollLootMax = 1000,
  rollLootWhitelist = "", rollLootRarity = { [2] = true, [3] = true, [4] = true, [5] = true, [6] = true }, rollLootTypes = {},
  rollCloseHistory = false,
  rollLootCSV = "%yy%-%mm%-%dd%;%HH%:%MM%;%name%;%iid%;%icount%", rollLootRolls = true,
  infoBarRates = true,
  buffMinutes = false, buffMinutesShort = false,
  actionButtonTint = false,
  quickCinematicSkip = false,
  autoCollectMail = false,
  fishingPoleWarning = true,
  autoAcceptResurrect = false,
  enhancerSetupSeen = false,
  enhancedMinimapCollector = true,
  standaloneMinimapButton = true, standaloneMinimapAngle = 225, -- only without OneForAll
  minimapArrowOnTop = false,
  minimapGroupOnTop = false,
  autoMinimapTracking = false, autoMinimapTrackingSpell = 2383,
  russianContentNames = true,
  uiSkin = "oneforall",
  mmCollectButtonSize = 100, mmCollectBorderColor = { 0.95, 0.76, 0.32, 1 }, mmCollectBackColor = { 0.06, 0.05, 0.04, 0.97 },
  mmCollectBorder = true, mmCollectBack = true,
  raidClassNames = true,
  hidePartySidebar = true,
  showFPS = false,
  disableDeathEffects = false, muteEmotes = false, muteAmbience = false,
  hideZoneBanner = false, combatPlates = false, readyTimer = false, noChatFade = false,
  whisperSound = false, highlightMentions = false, mentionSound = false,
  chatSearch = false, mailRecipients = false, mailCharacters = {}, mailFavorites = {},
  felwoodHarvest = false, felwoodTimes = {},
  bufferReadyCheck = false,
  decurseRules = false, decursePriority = "", decurseIgnore = "",
  bagMarks = false, bagMarkedItems = {},
  rollReservations = false, rollReservedItems = {},
  chatTimestamps = false, classicChatInput = false,
  disableDrunkGlow = false,
  hideTutorials = false, muteLuaErrors = false, hideScreenshot = false,
  guildPrivacy = false, guardEnemies = false, guardAllies = false, autoCinematicSkip = false,
  openContainers = false, openContainersSkip = { 11887 }, unwrapCollections = false, confirmRoll = false,
  confirmLootBind = false, greedGreens = false, releaseInBattleground = false,
  screenshotLevel = false, screenshotBoss = false, tooltipIDs = false, questZoneTracking = false,
  errorFilter = false, errorHidePower = true, errorHideCooldown = true, errorHideRange = true, errorHideTarget = true,
  muteErrorSpeech = false,
  questSkipGrey = true, questSkipGreen = false, -- grey: OneForAll never accepted those by itself
  hideMinimapClock = false, hideMinimapClockMode = "always",
  hideMinimapCalendar = false, hideMinimapCalendarMode = "always",
  hideMinimapTracking = false, hideMinimapTrackingMode = "always",
  hideMinimapZone = false, hideMinimapZoneMode = "always",
  enhancerAutoRepair = false, guildRepair = false, skipNPCDialogs = false, skipAnyGossip = false,
  dialogKeys = false, numberKeys = false, confirmKeys = false, confirmAbandon = false,
  confirmBinding = false, confirmTrade = false, confirmEnchant = false,
  deathKeys = false, craftKeys = false, hideRaidSidebar = false, acceptCombatRes = false,
  levelNotice = false, restIndicator = false, targetRange = false, combatAlert = false,
  potionAlert = false, talentAlert = false, legacyAlert = false, deathAlert = false,
  deathRole = false, deathSound = false, instanceLogging = false, macroFactory = false,
  macroLibrary = true, macroLibraryPos = { 0, 0 }, macroLibraryBgAlpha = 100, macroBurst = {}, macroSets = {},
  chatBar = false, chatBarDesign = "bubble", chatBarVertical = false, chatBarReverse = false, chatBarSize = 16,
  chatBarThickness = 5, chatBarSpacing = 0, chatBarX = 0, chatBarY = 0,
  chatBarLabels = true, chatBarInside = false, chatBarNumbers = true, chatBarBorder = true,
  chatBarLocked = false, chatBarPosition = {}, chatBarHidden = {}, chatBarFlash = true, chatBarDim = 100,
  chatBarChannels = true, chatBarFilter = true,
  chatScrollback = false, chatScrollbackLines = 200, hideCombatLog = false,
  wishlistOverview = true, wishlistGroupSources = true, wishlistPopout = false, wishlistAuctionatorSync = false,
  setArrows = false, setArrowSlots = {},
  setArrowColor1 = { 1, 0.25, 0.25 }, setArrowColor2 = { 0.3, 0.55, 1 }, setArrowColor3 = { 0.3, 1, 0.3 },
  mmExcludedButtons = {}, mapFadeWhileMoving = true,
  mapSpiritHealers = false, mapQuestPinPriority = true, mapWowheadLinks = true,
  mapFishingLevels = true,
  mapFelwood = false, felwoodSong = true, felwoodBerries = true, felwoodRoots = true,
  felwoodBreath = true, felwoodBlack = false, felwoodRound = false, felwoodSize = 10, felwoodAlpha = 100,
  nearbyTransportTimers = true, mapTransportTimers = true,
  nearbyTransportTimerPos = { 0, -110 },
  shareTransportTimers = true,
  liftTimers = false, useLiveDockWatchTimings = false,
  provideDockWatchAPI = true,
  dockWatchPeerSync = false, discoverTransportPeers = false,
  lmFlightStatus = true, lmFlightTooltipColor = true, announceFlights = false, flightRemindToast = true, flightMasterTimes = true,
  lmFlightKnownColor = { 0.3, 1, 0.3 },
  lmFlightLockedColor = { 1, 0.45, 0.45 },
  lmFlightUnknownColor = { 0.8, 0.8, 0.8 },
  buffer = false, bufferWheelUp = true, bufferWheelDown = true, bufferSkipCities = true, bufferSleepingBag = true, bufferSleepMounted = true, bufferTarget = true, bufferGroupOnly = true, bufferSaveReagents = true,
  bufferPrayerSize = 4, bufferOwnGroupFirst = true,
  bufferRebuffTime = 60, bufferRebuffTimes = {}, bufferAutoTemplate = true, bufferTemplate = "solo", bufferBgAlpha = 100,
  bufferPaladinAutoOpen = false, bufferPaladinPos = { 0, 120 }, bufferPallyPower = true, bufferListPos = { 0, 0 },
  bufferKey = "", bufferReminder = true, bufferIgnoreMana = true, bufferReminderSound = false, bufferReminderPos = { 0, 0 },
  bufferSoundEvery = 5, bufferSoundMax = 0,
  meterThreatSpeed = 1, meterThreatPull = true, meterThreatAbsolute = false, meterThreatFocus = false,
  meterThreatGouge = true, meterThreatSound = false, meterThreatPets = false, meterThreatSubgroup = false,
  meterThreatClasses = false, meterThreatHighlight = false, meterThreatColor = { 1, 1, 1 },
  meterUpdateSpeed = 0.5, meterEnabled = true, meterKickTracker = true, meterFirstName = false, meterScroll = true, meterScrollModifier = false, meterScrollKey = "SHIFT", meterTargets = true, meterTargetsKey = "SHIFT", meterClampToScreen = true, meterBgAlpha = 0, meterBgColor = { 0.094, 0.094, 0.094 },
  meterRowFontSize = 14, meterTitleFontSize = 12, meterRowColor = { 1, 1, 1 }, meterTitleColor = { 1, 1, 1 },
  meterKickTrackerSkipConfirm = false, meterSkipConfirm = false, meterHiddenModes = {},
  meterResetLogout = true, meterResetLogin = false, meterResetReload = false, meterResetDungeon = true,
  meterResetPending = false, meterLastInstanceID = 0,
  -- the user's Details: damage done of the current fight, and beside it of the whole session
  meterWindows = { { id = 1, mode = "damage", segment = "current", w = 161, h = 75 },
    { id = 2, mode = "damage", segment = "overall", w = 168, h = 75, attach = 1, side = "LEFT" } },
  -- Empty default preserves the old barsEnabled choice until an account design is selected.
  barsEnabled = false, barsSnap = true, barsSnapLive = true, barsSnapDistance = 15, barsLockSpells = false, barsAllowCombatDrag = true, barsEditMode = true, barsProfiles = {}, barsDefaultDesign = "", barsLegacyDefault = "",
}
for key, value in pairs(defaults) do Q.DEFAULTS[key] = value end

-- Suppress OneForAll's collector callbacks while Enhancer runs its collector.
if Q.Get("enhancedMinimapCollector") then
  local safeCall = FLT.SafeCall
  function FLT.SafeCall(tag, fn, ...)
    if tag == "Collector" then return end
    return safeCall(tag, fn, ...)
  end
end

-- Every other Enhancer command (SLASH_ONEFORALL_ENHANCER_<NAME>) also runs as /ofae <command>, without its slash
-- and "ofa": /ofae rt = /rt, /ofae sortdebug = /ofasortdebug. Commands of turned-off sub-addons are not registered.
local function subCommand(command)
  if command == "" then return end
  if command == "bars" and enhancer.Bars then return enhancer.Bars.Slash end
  for key, handler in pairs(SlashCmdList) do
    if type(key) == "string" and key:find("^ONEFORALL_ENHANCER_") then
      local index, slash = 1, _G["SLASH_" .. key .. "1"]
      while type(slash) == "string" do
        local name = slash:lower():gsub("^/", "")
        if command == name or command == (name:gsub("^ofa", "")) then return handler end
        index = index + 1
        slash = _G["SLASH_" .. key .. index]
      end
    end
  end
end

-- Opens the settings on an Enhancer page (a key of Settings/Pages.lua), then runs done. OneForAll builds its window and
-- the tab over several frames the first time.
function enhancer.OpenPage(key, done)
  if enhancer.Standalone then
    if enhancer.OpenSettings then enhancer.OpenSettings(key) end
    if done then done() end
    return
  end
  local function show()
    FLT:OpenPanel("qol")
    if enhancer.settingsAttached then FLT.UI.QoLSelect(key) end
    if done then done() end
  end
  if FLT.UI.PrepareWindow then FLT.UI.PrepareWindow("qol", show) else show() end
end

SLASH_ONEFORALL_ENHANCER1 = "/ofaenhancer"
SLASH_ONEFORALL_ENHANCER2 = "/ofae"
SlashCmdList.ONEFORALL_ENHANCER = function(message)
  local command, rest = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
  local handler = subCommand(command:lower())
  if handler then return handler(rest) end
  if command:lower() == "setup" and enhancer.ShowSetup then return enhancer.ShowSetup() end
  local version = C_AddOns and C_AddOns.GetAddOnMetadata(addon, "Version")
  if enhancer.Standalone then -- Enhancer's own window (Settings/StandaloneWindow.lua)
    if enhancer.ToggleSettings and enhancer.ToggleSettings() then
      print(FLT.L["OneForAll Enhancer %s loaded. Settings opened."]:format(version or ""))
    end
    return
  end
  enhancer.OpenPage("enhancer", function()
    if enhancer.settingsAttached then
      print(FLT.L["OneForAll Enhancer %s loaded. Settings opened."]:format(version or ""))
    else
      print(FLT.L["OneForAll Enhancer %s loaded. Quality of Life settings did not attach."]:format(version or ""))
    end
  end)
end

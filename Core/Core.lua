local addon, enhancer = ...
local FLT = OneForAll
if not (FLT and FLT.QoL and FLT.QoL.DEFAULTS and FLT.UI and FLT.SafeCall) then
  if GetLocale and GetLocale() == "ruRU" then
    print("Не удалось запустить OneForAll Enhancer. Настройки и интерфейс OneForAll недоступны.")
  else
    print("OneForAll Enhancer could not start. OneForAll's settings and UI are unavailable.")
  end
  return
end
enhancer.OneForAll = FLT

local Q = FLT.QoL
local defaults = {
  playerTooltipTalents = true,
  gatheringSkillRequirements = false,
  skinningSkillRequirements = false,
  hunterPetSkills = false,
  shareGroupLanguage = true,
  showGroupLanguage = true,
  questRewardVendorPrices = true,
  nearbyRareAlerts = false, nearbyRareAlertsPos = { 0, -160 }, nearbyRareLootFound = {}, nearbyRareHistory = {},
  rareAlertNpcs = true, rareAlertContainers = true, rareAlertEvents = true, rareScanWorldMap = true,
  rareMapNpcs = true, rareMapContainers = true, rareMapEvents = true,
  rareAlertSound = true, rareAlertMessages = true, rareAlertButton = true, rareAlertLoot = true,
  bagnonBlizzardStyleSort = false,
  bagnonAltClickLock = false,
  easyItemDestroy = false,
  bagnonLockIcons = true,
  tipMouseNoFade = false, tipMouseNoUnitFrames = false,
  healBotLowRank = false,
  learnedSpellBar = false,
  castTicks = false,
  castTicksChannel = true,
  castTicksQueue = true,
  hunterRangeBar = false, hunterRangePos = { 0, -180 },
  lootFeedTextStyle = "standard",
  lootFeedStyling = true,
  trainerSpellEnhancements = true,
  trainerTrainAll = false,
  bookAlertDisableButton = true,
  dungeonQuestLinks = true,
  dungeonTimes = true,
  infoBarRates = true,
  enhancedMinimapCollector = true,
  autoMinimapTracking = false, autoMinimapTrackingSpell = 2383,
  russianContentNames = true,
  uiSkin = "oneforall",
  mmCollectButtonSize = 100, mmCollectBorderColor = { 0.95, 0.76, 0.32, 1 }, mmCollectBackColor = { 0.06, 0.05, 0.04, 0.97 },
  mmCollectBorder = true, mmCollectBack = true,
  chatScrollback = false, chatScrollbackLines = 200, hideCombatLog = false,
  wishlistOverview = true, wishlistGroupSources = true, wishlistPopout = false, wishlistAuctionatorSync = false,
  setArrows = false, setArrowSlots = {},
  setArrowColor1 = { 1, 0.25, 0.25 }, setArrowColor2 = { 0.3, 0.55, 1 }, setArrowColor3 = { 0.3, 1, 0.3 },
  mmExcludedButtons = {}, mapFadeWhileMoving = true,
  mapSpiritHealers = false,
  nearbyTransportTimers = true, mapTransportTimers = true,
  nearbyTransportTimerPos = { 0, -110 },
  shareTransportTimers = true,
  liftTimers = false, useLiveDockWatchTimings = false,
  provideDockWatchAPI = true,
  dockWatchPeerSync = false, discoverTransportPeers = false,
  lmFlightStatus = true, lmFlightTooltipColor = true,
  lmFlightKnownColor = { 0.3, 1, 0.3 },
  lmFlightLockedColor = { 1, 0.45, 0.45 },
  lmFlightUnknownColor = { 0.8, 0.8, 0.8 },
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

SLASH_ONEFORALL_ENHANCER1 = "/ofaenhancer"
SlashCmdList.ONEFORALL_ENHANCER = function()
  local version = C_AddOns and C_AddOns.GetAddOnMetadata(addon, "Version")
  FLT:OpenPanel("qol")
  if enhancer.settingsAttached then
    FLT.UI.QoLSelect("enhancer")
    print(FLT.L["OneForAll Enhancer %s loaded. Settings opened."]:format(version or ""))
  else
    print(FLT.L["OneForAll Enhancer %s loaded. Quality of Life settings did not attach."]:format(version or ""))
  end
end

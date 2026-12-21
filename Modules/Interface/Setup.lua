-- Enhancer setup: a short tour through the most notable Enhancer options, one page per topic. Shown once after login
-- (enhancerSetupSeen), again with /ofae setup or the Setup row on the Enhancer page. The window is SetupView.lua.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CreateFrame) then return end
local Q = FLT.QoL
local function N(s) return s end -- marks a text that is translated where it is shown

-- row = { key, label, description, rec = switched on by "Recommended settings", module = enhancer table of the
-- sub-addon that must be loaded (its SetEnabled switches it, like its own settings page), class = only for this class }
-- Labels and descriptions are the ones of the settings pages, so they are translated already.
local PAGES = {
  { N"Bags & Vendors", {
    { "easyItemDestroy", N"Easy item destroy", N"Skip typing the confirmation text when destroying items. You still confirm with a click." },
    { "merchantKnownRecipes", N"Highlight learned recipes", N"Marks recipes you already know in green at merchants.", rec = true },
    { "merchantBlockedRecipes", N"Mark recipes you can't learn yet", N"Shows a red X and the required skill or level at vendors, in bags and in the bank.", rec = true },
    { "questRewardVendorPrices", N"Quest reward vendor prices", N"Shows the vendor price per item on quest rewards.", rec = true },
    { "trainerTrainAll", N"Train All button", N"Adds a button to learn all available skills at class and profession trainers.", rec = true },
  } },
  { N"Tooltips & Chat", {
    { "playerTooltipTalents", N"Player talent summary", N"Shows the main talent tree and points spent in each tree on player tooltips.", rec = true, ofa = true },
    { "gatheringSkillRequirements", N"Gathering skill requirements", N"Shows required and current skill on herb and ore tooltips.", rec = true, ofa = true },
    { "gearScoreTooltip", N"GearScore", N"Adds the item level and GearScore to the tooltip of every piece of gear.", module = "GearScore" },
    { "keepOrTossTooltip", N"Keep or Toss", N"Shows on item tooltips which quests need the item and whether you can toss it. Needs Questie (QuestieDB)." },
    { "chatScrollback", N"Chat history", N"Restores chat after reloading or logging in.", rec = true },
  } },
  { N"Map & Dungeons", {
    { "mapSpiritHealers", N"Spirit Healers on the world map", N"Shows Spirit Healer locations on supported zone maps.", rec = true, ofa = true },
    { "mapFishingLevels", N"Fishing skill on the world map", N"Shows the minimum fishing skill when hovering over a zone and at the top right of its map.", rec = true },
    { "dungeonTimes", N"Dungeon times", N"Keeps completed dungeon times and averages for this character and your account. Requires a UI reload.", rec = true, ofa = true },
    { "minimapArrowOnTop", N"Player arrow on top", N"Shows your minimap arrow above quest icons.", rec = true },
    { "minimapGroupOnTop", N"Group members on top", N"Shows party and raid members above quest icons on the minimap.", rec = true },
  } },
  { N"Combat & Gameplay", {
    { "castTicks", N"CastTicks", N"Adds channel ticks and a spell queue zone to the default player cast bar.", rec = true },
    { "learnedSpellBar", N"Offer new spells for the action bar", N"Asks to add newly learned abilities to the action bar." },
    { "corpseGlow", N"Sparkles on lootable corpses", N"Highlights your nearby lootable interaction target. Enables the interact key." },
    { "questObjectGlow", N"Sparkles on quest objects", N"Highlights one nearby quest object at a time. Enables the interact key and object icons." },
    { "groupSearchFilter", N"Group finder filters", N"Adds a menu to filter solo players by role and class in the group browser." },
  } },
  { N"Windows & Trackers", {
    { "meterEnabled", N"DamageMeter", N"Tracks damage, healing and threat.", module = "Meter" },
    { "rollTracker", N"Roll Tracker", N"Track /roll results, loot and Need or Greed rolls of your group.", module = "RollTracker",
      tip = N"Collects the group's /roll results in a window, sorts them and announces the winner. Open it with /rt or /rolltracker." },
    { "kickTracker", N"KickTracker", N"Counts kicks, dispels and removed debuffs of your group.", module = "KickTracker",
      tip = N"Counts kicks, dispels and removed debuffs for your group. Hover a name for details." },
    { "buffer", N"Enable Buffer", N"Buff yourself and your group with the mouse wheel.", module = "Buffer",
      tip = N"Turning the mouse wheel out of combat casts the next missing buff. When nothing is missing, the wheel zooms as usual." },
    { "shieldBoard", N"Enable ShieldBoard", N"Show absorb shields and class timers near the center of the screen.", module = "ShieldBoard" },
  } },
  { N"Alerts & Class Helpers", {
    { "nearbyRareAlerts", N"Nearby rare alerts", N"Alerts for rare creatures, treasure chests and events nearby.", module = "RareAlertView",
      tip = N"Alerts when a rare creature, treasure chest or event is nearby, and shows them on the world map. Choose below what alerts you and how." },
    { "pvpFlagAlerts", N"PvP Flag Alerts", N"Warns when your PvP flag changes and shows when it will expire.", module = "PvPFlagAlerts" },
    { "willToSurvive", N"Will to Survive", N"Use a key or action-bar macro for your emergency abilities and consumables.", module = "WillToSurvive" },
    { "decurse", N"Decurse window", N"One square per group member; click it to cure.", module = "Decurse",
      tip = N"One square per group member. It fills with the colour of a debuff you can remove; click it to cast the spell that removes it. Hover a square to see which mouse button casts which spell. Hold Alt and drag a square to move the window." },
    { "priestExecute", N"Shadow Word: Death execute", N"Estimates lethal damage. Absorbs and damage reduction can prevent a kill.",
      module = "Priest", class = "PRIEST" },
    { "hunterRangeBar", N"Hunter range indicator", N"Shows whether your target is in melee, the dead zone, shooting range, or too far. Shift-drag to move. Hunters only.",
      module = "HunterRange", class = "HUNTER" },
  } },
}

local Setup = { pages = PAGES }
enhancer.SetupCore = Setup -- for SetupView.lua, which clears it again

-- The rows of a page this character can use: its sub-addon is loaded, the class fits, and OneForAll is there for the
-- rows that extend it (ofa).
function Setup.Rows(page)
  local class = UnitClass and select(2, UnitClass("player"))
  local rows = {}
  for _, row in ipairs(page[2]) do
    if (not row.module or enhancer[row.module]) and (not row.class or row.class == class)
      and not (row.ofa and enhancer.Standalone) then rows[#rows + 1] = row end
  end
  return rows
end

function Setup.Get(row) return Q.Get(row[1]) and true or false end

function Setup.Set(row, value)
  local module = row.module and enhancer[row.module]
  if row[1] == "priestExecute" then return module.Set(row[1], value) end
  if module and module.SetEnabled then module.SetEnabled(value) else Q.Set(row[1], value) end
end

-- Switches on every recommended row; nothing is switched off.
function Setup.Recommended()
  for _, page in ipairs(PAGES) do
    for _, row in ipairs(Setup.Rows(page)) do if row.rec then Setup.Set(row, true) end end
  end
end

function Setup.OpenSettings()
  if enhancer.Standalone then return enhancer.OpenSettings("enhancer") end
  FLT:OpenPanel("qol")
  if enhancer.settingsAttached then FLT.UI.QoLSelect("enhancer") end
end

function enhancer.ShowSetup()
  Q.Set("enhancerSetupSeen", true)
  if Setup.Show then Setup.Show() end
end

local function due() return not Q.Get("enhancerSetupSeen") end

-- Once after login. OneForAll's own welcome setup (4 s after login) comes first: ours follows when it is closed, or
-- waits for the next login if OneForAll's is due but not open yet.
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self)
  self:UnregisterAllEvents()
  if not (due() and C_Timer and C_Timer.After) then return end
  C_Timer.After(6, function()
    local welcome = _G.OneForAllWelcome
    if welcome and welcome:IsShown() then
      welcome:HookScript("OnHide", function() if due() then enhancer.ShowSetup() end end)
    elseif not (FLT.WelcomeDue and FLT.WelcomeDue()) then
      enhancer.ShowSetup()
    end
  end)
end)

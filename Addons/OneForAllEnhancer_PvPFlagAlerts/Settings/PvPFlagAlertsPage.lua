-- Settings page of the PvP flag alerts sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings, PvP = enhancer.Settings, enhancer.PvPFlagAlerts
if not (FLT and Settings and PvP and enhancer.PvPFlagAlertsView) then return end

local Q, L, UI = FLT.QoL, FLT.L, FLT.UI
local function N(text) return text end

-- The "PvP (Enh.)" tab.
function Settings.pages.pvp(page)
  page:heading("PvP Flag Alerts")
  local function enabled() return Q.Get("pvpFlagAlerts") end
  local refreshMove
  local main = page:checkbox("PvP Flag Alerts", "Warns when your PvP flag changes and shows when it will expire.", nil, enabled, function(value)
    PvP.SetEnabled(value)
    page.refreshLayout()
    refreshMove()
  end)
  page:preview(main, PvP.Preview, N"Shows two sample alerts. Only while PvP Flag Alerts is on.")
  local finish = page:collapsible(enabled)

  page:heading("PvP warnings")
  page:option("pvpFlagLogin", "Remind me when already flagged", "Shows a reminder when you log in or reload with PvP active.")
  page:option("pvpFlagTerritory", "Warn about PvP territory", "Warns when you enter a zone where you can be attacked while you are not flagged.")
  page:option("pvpFlagNearby", "Warn about nearby enemy players", "Requires enemy nameplates to be enabled.", nil,
    "At most once every two minutes for the same player.")
  page:option("pvpFlagTargeted", "Warn when an enemy targets you", "An urgent alert, at most every 30 seconds for the same player.")
  page:option("pvpFlagEnemyFlagged", "Watch enemies only while flagged", "No enemy warnings while you are not flagged for PvP.")
  page:option("pvpFlagGuard", "Warn about actions that may flag you", "While you are not flagged: warns when you target a flagged player you could attack or help.")
  page:option("pvpFlagGroup", "Warn when a group member is flagged", "Helping a flagged group member may flag you too.")
  page:option("pvpFlagClickTarget", "Click an enemy notice to target", "Enemy click actions are available out of combat.")
  local pingRow = page:row("Enemy notice ping", "Clicking an enemy notice also pings that enemy for your group. Out of combat only.")
  page:picker(pingRow, 128, {
    { key = "none", label = N"No ping" }, { key = "warning", label = N"Warning" }, { key = "attack", label = N"Attack" },
    { key = "assist", label = N"Assist" }, { key = "onmyway", label = N"On my way" },
  }, "pvpFlagPing", 136)

  page:heading("PvP display and sound")
  page:option("pvpFlagBadge", "Show PvP countdown badge", "A small badge that shows how long you stay flagged.")
  page:option("pvpFlagQuiet", "Stay quiet in battlegrounds and arenas", "No alerts there, since everyone is flagged anyway.")
  local soundRow = page:row("PvP alert sound", "Effects follows your sound effects volume; Master also plays when sound effects are off.")
  page:picker(soundRow, 128, {
    { key = "off", label = N"Off" }, { key = "SFX", label = N"Effects" }, { key = "Master", label = N"Master" },
  }, "pvpFlagSound", 136)
  page:option("pvpFlagFlash", "Flash the screen on urgent PvP alerts", "Urgent: you are flagged, free-for-all PvP starts, or an enemy targets you.")
  page:option("pvpFlagTaskbar", "Flash the taskbar on urgent PvP alerts", "Makes the WoW icon blink in the taskbar while the game is in the background.")
  page:option("pvpFlagChat", "Show PvP alert messages in chat", "Also prints the important alerts as a chat line.")
  local holder = page:row("PvP alert layout", "Move the alerts and the badge, or show a preview.")
  local move = UI.GoldButton(holder, L["Move alerts"], 124, 22, nil, 11)
  move:SetPoint("RIGHT", -10, 0)
  local preview = UI.GoldButton(holder, L["Preview"], 76, 22, nil, 11)
  preview:SetPoint("RIGHT", move, "LEFT", -8, 0)
  preview:SetScript("OnClick", PvP.Preview)
  refreshMove = function() move:SetLabel(PvP.IsMoving() and L["Done moving"] or L["Move alerts"]) end
  move:SetScript("OnClick", function() PvP.ToggleMove(); refreshMove() end)
  page:addRefresher(refreshMove)
  finish()
end

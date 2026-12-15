-- Settings page of the PvP flag alerts sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings, PvP = enhancer.Settings, enhancer.PvPFlagAlerts
if not (FLT and Settings and PvP and enhancer.PvPFlagAlertsView) then return end

local Q, L, UI = FLT.QoL, FLT.L, FLT.UI
local function N(text) return text end

local function picker(page, holder, key, options)
  local button = UI.GoldButton(holder, "", 128, 22, nil, 11)
  button:SetPoint("RIGHT", -10, 0)
  local arrow = button:CreateTexture(nil, "OVERLAY") -- the dropdown arrow, as on the other pickers
  arrow:SetSize(14, 14)
  arrow:SetPoint("RIGHT", -8, 0)
  FLT.SetTex(arrow, UI.ASSET_ROOT .. "chevron")
  arrow:SetTexCoord(0, 0.5, 0, 1)
  local choices, labels = {}, {}
  for _, option in ipairs(options) do
    labels[option[1]] = L[option[2]]
    choices[#choices + 1] = { key = option[1], label = labels[option[1]] }
  end
  local function refresh() button:SetLabel(labels[Q.Get(key)] or choices[1].label) end
  button:SetScript("OnClick", function(self)
    UI.OpenDropDown(self, choices, Q.Get(key), function(value)
      Q.Set(key, value)
      refresh()
    end, 136)
  end)
  page:addRefresher(refresh)
end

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
  picker(page, page:row("Enemy notice ping", "Clicking an enemy notice also pings that enemy for your group. Out of combat only."), "pvpFlagPing", {
    {"none", N"No ping"}, {"warning", N"Warning"}, {"attack", N"Attack"},
    {"assist", N"Assist"}, {"onmyway", N"On my way"},
  })

  page:heading("PvP display and sound")
  page:option("pvpFlagBadge", "Show PvP countdown badge", "A small badge that shows how long you stay flagged.")
  page:option("pvpFlagQuiet", "Stay quiet in battlegrounds and arenas", "No alerts there, since everyone is flagged anyway.")
  picker(page, page:row("PvP alert sound", "Effects follows your sound effects volume; Master also plays when sound effects are off."), "pvpFlagSound", {
    {"off", N"Off"}, {"SFX", N"Effects"}, {"Master", N"Master"},
  })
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

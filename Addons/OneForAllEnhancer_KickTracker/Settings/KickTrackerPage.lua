-- Settings page of the KickTracker sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings, KT = enhancer.Settings, enhancer.KickTracker
if not (FLT and Settings and KT) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL

function Settings.pages.kicks(page)
  page:heading("KickTracker")
  page:checkbox("KickTracker", "Counts kicks, dispels and removed debuffs for your group. Hover a name for details.",
    nil, function() return Q.Get("kickTracker") end, function(value)
      Q.Set("kickTracker", value)
      page.refreshLayout()
    end)
  local finish = page:collapsible(function() return Q.Get("kickTracker") end)
  page:option("kickTrackerLockout","School lock estimate","Confirmed interrupts on your target only.")
  page:option("kickTrackerAutoOpen", "Open on login and reload", "Automatically opens the KickTracker window after login or /reload.")
  page:macro("KickTracker OFAE", "/kt", "Ability_Kick")
  page:checkbox("Detailed tooltip", "Shows targets and interrupted casts when you hover a name.",
    nil, function() return Q.Get("kickTrackerDetailed") end, function(value) Q.Set("kickTrackerDetailed", value) end,
    "Hovering a name also shows which mobs or players each spell hit, which casts were interrupted and how often. Interrupted casts are seen only on units you can see (target, focus, nameplates).")
  page:option("kickTrackerShowEffects", "Show removed effects in the normal tooltip",
    "Lists what each spell, pet or totem removed.", nil,
    "Shows the effects removed by each spell, pet or totem when the combat log provides them. The detailed tooltip always includes effects and targets.")
  page:checkbox("Show first names only", "Shows \"Anna\" instead of \"Anna Smith\".",
    nil, function() return Q.Get("kickTrackerFirstName") end, function(value) Q.Set("kickTrackerFirstName", value); KT.Refresh() end)
  page:option("kickTrackerSkipConfirm", "Clear KickTracker without confirmation",
    "Clears counts immediately in the separate KickTracker window and its settings.")
  local window = page:row("KickTracker window", "Cleared at login and in a new dungeon.", nil,
    "Counts are cleared at login and in a new dungeon; a /reload keeps them. Type /kt help for all commands.")
  local reset = UI.GoldButton(window, L["Clear all counts"], 140, 22, nil, 11)
  reset:SetPoint("RIGHT", -10, 0)
  reset:SetScript("OnClick", KT.ConfirmReset)
  local toggle = UI.GoldButton(window, L["Show or hide the window"], 160, 22, nil, 11)
  toggle:SetPoint("RIGHT", reset, "LEFT", -8, 0)
  toggle:SetScript("OnClick", KT.Toggle)
  page:opacity("kickTrackerBgAlpha")
  page:option("kickTrackerSync", "Sync control interrupts",
    "Share confirmed stops like Hammer of Justice with other KickTracker users in your group.")
  finish()
end

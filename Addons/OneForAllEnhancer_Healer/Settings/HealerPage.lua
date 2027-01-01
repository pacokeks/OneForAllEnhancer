local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
local Settings = enhancer.Settings
if not (FLT and Settings and H and H.ToggleSettings) then return end
local Q, L, UI = FLT.QoL, FLT.L, FLT.UI

-- The Healer page in the settings panel: on/off, the settings window and the macro for /healer.
function Settings.pages.healer(page)
  local function enabled() return Q.Get("healer") end
  page:checkbox("Enable Healer", "Healing frames for your group: click to cast, debuffs, buffs and power.", 0,
    enabled, function(value) Q.Set("healer", value); page.refreshLayout() end,
    "Shows a bar for every group member. Clicks cast the spells you choose; debuffs you can remove colour the bar.")
  local finish = page:collapsible(enabled)
  local row = page:row("Healer settings", nil, nil, "Size, colours, texts, icons and click bindings. /healer opens them too.")
  local open = UI.GoldButton(row, L["Open settings"], 180, 22, nil, 11)
  page:shareHelp(row, open)
  open:SetPoint("RIGHT", -10, 0)
  open:SetScript("OnClick", function() H.ToggleSettings(true) end)
  page:option("healerReady","Ready check status","+ ready, - not ready, ? no reply.")
  page:option("healerLocked", "Lock Healer frame", "Unlock it to drag the frame by its background.")
  page:option("healerOptionsButton", "Options button under the bars", "Opens the Healer settings window.")
  page:macro("Healer OFAE", "/healer", "Spell_Holy_FlashHeal")
  finish()
end

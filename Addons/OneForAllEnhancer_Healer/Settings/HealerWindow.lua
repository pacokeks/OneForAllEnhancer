local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.UI and H and H.SettingsTabs and enhancer.Settings and enhancer.Settings.TabbedWindow and enhancer.WindowBackground) then return end
local Tabs = H.SettingsTabs
local window

local function build(page, id, frame)
  Tabs.Build(page, id, frame)
  if page.refreshLayout then page.refreshLayout() else page:resize(-page.y + 8) end
end

function H.ToggleSettings(force)
  if window and window:IsShown() and not force then window:Hide(); return end
  window = window or enhancer.Settings.TabbedWindow("OFAEnhancerHealerSettings", "healerBgAlpha",
    FLT.L["Healer"], Tabs, build)
  window:Show()
  window:Raise()
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings and enhancer.Skins) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL

-- The "Skins (Enh.)" tab.
function Settings.pages.skins(page)
  page:heading("Skins")
  local skinRow = page:row("UI skin", "Changes the look of OneForAll's windows. Requires a UI reload.")
  page:picker(skinRow, 150, enhancer.Skins.list, "uiSkin", nil, function(value, choose)
    if value == Q.Get("uiSkin") then return end
    choose(value)
    UI.Confirm(L["The skin changes after a reload of the interface."], nil, L["Reload"], "/reload")
  end)
end

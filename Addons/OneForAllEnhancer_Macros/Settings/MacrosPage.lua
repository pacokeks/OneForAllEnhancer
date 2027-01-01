-- Settings page of the Macros sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings, M = enhancer.Settings, enhancer.MacroLibrary
if not (FLT and Settings and M and M.Toggle) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL

function Settings.pages.macros(page)
  page:heading("Macros")
  page:option("macroPreview","Profile preview","Check character macros before copying.")
  page:checkbox("Macro collection", "Ready-made macros for every class, a burst macro builder and macro transfer.",
    nil, M.Enabled, function(value)
      Q.Set("macroLibrary", value)
      if not value then M.Close() end
      page.refreshLayout()
    end)
  local finish = page:collapsible(M.Enabled)
  local row = page:row("Macro window", "Open it here or type /ofamacros.")
  local open = UI.GoldButton(row, L["Show or hide the window"], 160, 22, nil, 11)
  open:SetPoint("RIGHT", -10, 0)
  open:SetScript("OnClick", M.Toggle)
  page:macro("Macros OFAE", "/ofamacros", "INV_Misc_Note_01")
  page:opacity("macroLibraryBgAlpha")
  finish()
end

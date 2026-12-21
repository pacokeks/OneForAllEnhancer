local _, enhancer = ...
local FLT, P = enhancer.OneForAll, enhancer.Priest
if not (FLT and P and enhancer.Settings) then return end
local Q = FLT.QoL

function enhancer.Settings.PriestSettings(page)
  local function enabled() return Q.Get("priestExecute") end
  page:checkbox("Shadow Word: Death execute", "Estimates lethal damage. Absorbs and damage reduction can prevent a kill.", 0,
    enabled, function(value)
      P.Set("priestExecute", value)
      page.refreshLayout()
    end)
  local finish = page:collapsible(enabled)
  local row = page:row("Execute settings", nil, nil, "Enable nameplates or the target frame, then adjust the markers in the preview. Use /ofapriest to reopen this window.")
  local open = FLT.UI.GoldButton(row, FLT.L["Open settings"], 180, 22, nil, 11)
  page:shareHelp(row, open)
  open:SetPoint("RIGHT", -10, 0)
  open:SetScript("OnClick", function() P.Toggle(true) end)
  page:macro("Priest OFAE", "/ofapriest", "Spell_Shadow_DemonicFortitude")
  finish()
end

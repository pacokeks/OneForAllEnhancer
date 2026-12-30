local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.UI and FLT.UI.GoldButton and FLT.UI.FramedPanel and H and H.SpellbookSpells) then return end
local UI, L = FLT.UI, FLT.L

-- A scrolling menu of the spells in your spellbook (H.SpellbookSpells) or of your macros (H.MacroList) for the click
-- bindings. One menu serves every row: H.OpenSpellPicker(anchor, choose, macros) shows it under `anchor` and calls
-- choose(entry) on a click.

local WIDTH, LINE, HEIGHT = 270, 24, 330
local menu, dismiss, scroll, child, lines, choose

local function close() menu:Hide(); dismiss:Hide() end

local function create()
  dismiss = CreateFrame("Button", nil, UIParent)
  dismiss:SetAllPoints(UIParent)
  dismiss:RegisterForClicks("AnyUp")
  dismiss:SetScript("OnClick", close)
  dismiss:SetFrameStrata("FULLSCREEN_DIALOG")
  dismiss:Hide()
  menu = CreateFrame("Frame", nil, UIParent)
  menu:SetSize(WIDTH, HEIGHT)
  menu:SetFrameStrata("FULLSCREEN_DIALOG")
  menu:EnableMouse(true)
  UI.FramedPanel(menu)
  menu:Hide()
  menu:SetScript("OnHide", function() dismiss:Hide() end)
  menu.note = FLT.NewFS(menu, nil, "OVERLAY", "GameFontDisableSmall")
  menu.note:SetPoint("TOPLEFT", 10, -10)
  menu.note:SetPoint("TOPRIGHT", -10, -10)
  menu.note:SetJustifyH("LEFT")
  scroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, menu, "UIPanelScrollFrameTemplate"))
  scroll:SetPoint("TOPLEFT", 6, -28)
  scroll:SetPoint("BOTTOMRIGHT", -28, 6)
  if UI.PlaceScrollBar then UI.PlaceScrollBar(scroll) end
  if UI.WheelStep then UI.WheelStep(scroll, LINE * 3) end
  child = CreateFrame("Frame", nil, scroll)
  child:SetWidth(WIDTH - 36)
  scroll:SetScrollChild(child)
  lines = {}
end

local function line(index)
  if lines[index] then return lines[index] end
  local entry = UI.GoldButton(child, "", WIDTH - 40, 22, nil, 11)
  entry:SetPoint("TOPLEFT", 2, -(index - 1) * LINE)
  entry:SetScript("OnClick", function(self) close(); choose(self.spell) end)
  lines[index] = entry
  return entry
end

function H.OpenSpellPicker(anchor, onChoose, macros)
  if not menu then create() end
  if menu:IsShown() then close(); return end
  choose = onChoose
  local spells = macros and H.MacroList() or H.SpellbookSpells(nil, not FLT.QoL.Get("healerAttackSpells"))
  for index, spell in ipairs(spells) do
    local entry = line(index)
    entry.spell = spell
    entry:SetLabel((spell.icon and ("|T" .. spell.icon .. ":14:14|t ") or "") .. spell.text)
    entry:Show()
  end
  for index = #spells + 1, #lines do lines[index]:Hide() end
  child:SetHeight(math.max(1, #spells * LINE))
  if macros then
    menu.note:SetText(#spells > 0 and L["Click a macro to bind it."] or L["You have no macros yet."])
  else
    menu.note:SetText(#spells > 0 and L["Click a spell to bind it."] or L["No spells found in your spellbook."])
  end
  menu:SetFrameLevel(dismiss:GetFrameLevel() + 10)
  menu:ClearAllPoints()
  menu:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -2)
  scroll:SetVerticalScroll(0)
  dismiss:Show()
  menu:Show()
end

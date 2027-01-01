local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.UI and H and H.SettingsTabs and enhancer.Settings and enhancer.PopupDropdown) then return end
local Q, L, UI, Tabs = FLT.QoL, FLT.L, FLT.UI, H.SettingsTabs
local function N(s) return s end

-- The Spells tab of the Healer settings window (the other tabs: HealerTabs.lua).

-- Clicks: per modifier and mouse button, a kind (spell, item, macro, command) and what it casts.
local KINDS = { { key = "", label = N"Nothing" }, { key = "spell", label = N"Spell" }, { key = "item", label = N"Item (ID)" },
  { key = "named", label = N"Macro" }, { key = "macro", label = N"Macro text" } }
for _, letter in ipairs({ "A", "B", "C", "D", "F" }) do
  KINDS[#KINDS + 1] = { key = "C:" .. letter, label = H.COMMANDS[letter].label }
end

function Tabs.KindOf(stored)
  if not stored or stored == "" then return "" end
  if stored:match("^C:") then return stored end
  if stored:match("^I:") then return "item" end
  if stored:sub(1, 1) == "/" then return "macro" end
  local action = H.ParseBind(stored)
  return action and action.name and "named" or "spell"
end

-- The stored value for a kind and the typed text; lookup(name) finds a spell ID (nil keeps the bare name).
function Tabs.Store(kind, text, lookup)
  text = (text or ""):match("^%s*(.-)%s*$")
  if kind == "" then return nil end
  if kind:match("^C:") then return kind end
  if text == "" then return nil end
  if kind == "item" then return tonumber(text) and ("I:" .. text) or nil end
  if kind == "named" then return H.MacroBody(text) and ("M:" .. text) or nil end
  if kind == "macro" and H.MacroBody(text) then return "M:" .. text end -- a macro's name instead of its text
  if kind == "macro" then return text:sub(1, 1) == "/" and text or ("/" .. text) end
  lookup = lookup or function(name)
    return C_Spell and C_Spell.GetSpellIDForSpellIdentifier and C_Spell.GetSpellIDForSpellIdentifier(name)
  end
  local id = lookup(text)
  return id and ("S:" .. id .. "^" .. text) or text
end

function Tabs.Editable(stored)
  if not stored or stored:match("^C:") then return "" end
  return stored:match("^I:(%d+)$") or stored:match("^M:(.+)$") or stored:match("^S:%d*%^(.+)$") or stored
end

-- the box behind a click for each trinket: inventory slot, number, texts
local TRINKETS = { { 13, "1", N"Use trinket 1", N"Also uses your upper trinket, just before the spell, item or macro of this click." },
  { 14, "2", N"Use trinket 2", N"Also uses your lower trinket, just before the spell, item or macro of this click." } }

local BUTTON_LABELS = { Left = N"Left click", Right = N"Right click", Middle = N"Middle click", Button4 = N"Mouse But. 4",
  Button5 = N"Mouse But. 5" }

-- One block per modifier. With "healerClickTabs" a row of buttons on top picks the block to show; without, all blocks
-- follow each other under their headings.
local TAB_WIDTH, TAB_GAP, TAB_ROWS = 132, 6, 2
local BAR_HEIGHT, HEAD_HEIGHT, ROW_HEIGHT = 28 * TAB_ROWS + 4, 30, 36 -- ROW_HEIGHT: what page:row takes

-- The row of one click. button: a mouse button, or nil for the own key at place `slot`, which can change or go.
local function bindingRow(page, mod, button, slot, window, kinds)
  local key = button and mod .. button
  local line = page:row(button and BUTTON_LABELS[button] or N"Own key", nil, button and -50 or -18, -- no switch in front: level with the modifier buttons
    N"Choose what this click does: a spell (name), an item (ID), one of your macros, a macro text or a command. In macros, {unit} is the player on the bar.")
  local kind, picked = "", nil -- picked: a kind chosen while its text is still empty, so nothing is stored yet
  -- for spells and macros: a list of them next to the text box
  local spells = UI.GoldButton(line, "", 24, 22, nil, 11)
  local checks, right = {}, -8
  for i = #TRINKETS, 1, -1 do
    local slot, number, label, tip = unpack(TRINKETS[i])
    local check = FLT.SkinBlizz(CreateFrame("CheckButton", nil, line, "UICheckButtonTemplate"))
    check:SetSize(34, 22) -- the switch is 34 wide, OneForAll makes the button 42
    check:SetPoint("RIGHT", right, 0)
    local text = FLT.NewFS(check, nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("RIGHT", check, "LEFT", -2, 0)
    text:SetText(number)
    enhancer.Settings.Hint(check, L[label], L[tip])
    check:SetScript("OnClick", function(self) H.SetTrinket(slot, key, self:GetChecked() and true or false) end)
    checks[slot], right = check, right - 56
  end
  spells:SetPoint("RIGHT", right - 4, 0)
  local arrow = spells:CreateTexture(nil, "OVERLAY")
  arrow:SetSize(14, 14)
  arrow:SetPoint("CENTER")
  FLT.SetTex(arrow, UI.ASSET_ROOT .. "chevron")
  arrow:SetTexCoord(0, .5, 0, 1)
  enhancer.Settings.Hint(spells, nil, L["Pick one of your spells with its rank, or one of your macros."])
  spells:SetScript("OnClick", function()
    if not H.OpenSpellPicker then return end
    local macros = kind == "named"
    H.OpenSpellPicker(spells, function(entry)
      H.SetBind(key, macros and ("M:" .. entry.text) or H.SpellBind(entry))
      page.refreshAll()
    end, macros)
  end)
  local box = FLT.SkinBlizz(CreateFrame("EditBox", nil, line, "InputBoxTemplate"))
  box:SetSize(152, 20)
  box:SetPoint("RIGHT", spells, "LEFT", -6, 0)
  box:SetAutoFocus(false)
  local picker = enhancer.PopupDropdown(line, 130, kinds, function() return kind end, function(value)
    kind, picked = value, value
    H.SetBind(key, Tabs.Store(kind, box:GetText()))
    page.refreshAll()
  end, function() return window end)
  picker:SetPoint("RIGHT", box, "LEFT", -10, 0)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEditFocusLost", function(self)
    if key then H.SetBind(key, Tabs.Store(kind, self:GetText())) end -- nil: the row just went away
  end)
  local own
  if slot then
    line.title:SetPoint("RIGHT", picker, "LEFT", -4, 0)
    line.title:SetJustifyH("LEFT")
    line.title:SetWordWrap(false)
    local remove = UI.GoldButton(line, "x", 18, 18, nil, 11)
    remove:SetPoint("LEFT", 8, 0) -- OneForAll widens it to about 26, so the name starts at 42
    enhancer.Settings.Hint(remove, L["Remove this key"], L["Under every modifier. Its actions come back if you add the key again."])
    remove:SetScript("OnClick", function() H.RemoveKey(own); page.refreshAll() end)
  end
  page:addRefresher(function()
    if slot then
      local now = H.OwnKeys()[slot]
      if now ~= own then own, key, picked = now, now and mod .. now, nil end
      line:SetShown(own ~= nil)
      if not own then return end
      line.title:SetText(H.KeyLabel(own))
    end
    local stored = H.Binds()[key]
    if stored then picked = nil end
    kind = picked or Tabs.KindOf(stored)
    for _, k in ipairs(kinds) do if k.key == kind then picker:SetLabel(k.label) end end
    box:SetText(Tabs.Editable(stored))
    box:SetCursorPosition(0) -- a long name shows its start
    local casts = kind == "spell" or kind == "item" or kind == "named" or kind == "macro"
    box:SetShown(casts)
    for slot, check in pairs(checks) do
      check:SetShown(casts)
      check:SetChecked((H.Trinkets()[slot] or {})[key] or false)
    end
    spells:SetShown(kind == "spell" or kind == "named")
  end)
end

-- The popup behind "Add key": the next key pressed becomes an extra click. Escape or Cancel closes it.
local function keyPopup(window, added)
  local popup = CreateFrame("Frame", nil, window)
  popup:Hide()
  popup:SetSize(340, 120)
  popup:SetPoint("CENTER")
  popup:SetFrameStrata("FULLSCREEN_DIALOG")
  popup:EnableMouse(true)
  popup:EnableKeyboard(true)
  UI.FramedPanel(popup)
  local function line(font, y)
    local text = FLT.NewFS(popup, nil, "OVERLAY", font)
    text:SetPoint("TOP", 0, y)
    text:SetWidth(310)
    return text
  end
  line("GameFontNormalLarge", -18):SetText(L["Which key do you want to add?"])
  local hint = line("GameFontHighlight", -48)
  local cancel = UI.GoldButton(popup, L["Cancel"], 120, 22, nil, 11)
  cancel:SetPoint("BOTTOM", 0, 14)
  cancel:SetScript("OnClick", function() popup:Hide() end)
  popup:SetScript("OnShow", function() hint:SetText(L["Press the key now. Escape cancels."]) end)
  popup:SetScript("OnHide", function(self) self:Hide() end) -- closed with the window, it stays closed
  popup:SetScript("OnKeyDown", function(self, key)
    if H.MODIFIER_KEYS[key] then return end
    if key ~= "ESCAPE" and not H.AddKey(key) then
      hint:SetText(L["%s cannot be added or is in the list already."]:format(H.KeyLabel(key)))
      return
    end
    self:Hide()
    if key ~= "ESCAPE" then added() end
  end)
  return popup
end

local function addKeyRow(page, window)
  local row = page:row(N"Your own keys", N"Adds a keyboard key as an extra click, such as Num 1.", nil,
    N"Press the key without Shift, Ctrl or Alt. It then has a row below the mouse buttons for every modifier. It acts only while you point at a bar; elsewhere it keeps its normal job.")
  local add = UI.GoldButton(row, L["Add key"], 120, 22, nil, 11)
  add:SetPoint("RIGHT", -10, 0)
  page:shareHelp(row, add)
  local popup
  add:SetScript("OnClick", function()
    popup = popup or keyPopup(window, page.refreshAll)
    popup:Show()
  end)
end

Tabs[6] = { label = N"Spells", hint = N"What each mouse button casts, with Shift, Ctrl and Alt.", build = function(page, h, window)
  local row = page:row(N"Import from your old healing frames", nil, nil,
    N"Takes over the click bindings and layout once more. Only works while that addon is loaded.")
  local again = UI.GoldButton(row, L["Import"], 120, 22, nil, 11)
  again:SetPoint("RIGHT", -10, 0)
  page:shareHelp(row, again)
  again:SetScript("OnClick", function() if H.Import and H.Import() then page.refreshAll() end end)
  h.option("healerResurrect", N"Left click resurrects the dead", N"Out of combat, if you know a resurrection spell.",
    N"Replaces only the plain left click, and only while the player is dead. Druids use Revive, or Rebirth without it.")
  h.option("healerCastOnDown", N"Cast on key down", N"Casts when you press the button, not when you release it.")
  h.option("healerClickTabs", N"Modifier buttons", N"A button per modifier at the top; shows one at a time.",
    N"Off: all modifiers in one long list.")
  h.option("healerAttackSpells", N"Attack spells in the spell list", N"Also lists spells that only harm, like Smite.",
    N"Spells that can heal and harm, like Holy Shock, are always listed.")
  addKeyRow(page, window)
  local kinds = {}
  for i, k in ipairs(KINDS) do kinds[i] = { key = k.key, label = L[k.label] } end
  local parent, top = page.rowParent, page.y
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetPoint("TOPLEFT", 0, top)
  bar:SetPoint("TOPRIGHT", 0, top)
  bar:SetHeight(BAR_HEIGHT)
  local blocks, tabs, selected = {}, {}, 1
  local layout
  local perRow = math.ceil(#H.MODIFIERS / TAB_ROWS)
  for i, mod in ipairs(H.MODIFIERS) do
    local label = mod == "" and L["No modifier"] or mod
    local tab = UI.GoldButton(bar, label, TAB_WIDTH, 24, nil, 11)
    tab:SetPoint("TOPLEFT", 10 + ((i - 1) % perRow) * (TAB_WIDTH + TAB_GAP), -2 - math.floor((i - 1) / perRow) * 28)
    tab:SetScript("OnClick", function() selected = i; layout() end)
    tabs[i] = tab
    local block = CreateFrame("Frame", nil, parent)
    local heading = CreateFrame("Frame", nil, block)
    heading:SetPoint("TOPLEFT")
    heading:SetPoint("TOPRIGHT")
    heading:SetHeight(HEAD_HEIGHT)
    UI.SectionTitle(heading, label, 4, 0, -8)
    local body = CreateFrame("Frame", nil, block)
    page.rowParent, page.y = body, 0
    for _, button in ipairs(H.BUTTONS) do bindingRow(page, mod, button, nil, window, kinds) end
    blocks[i] = { mod = mod, frame = block, heading = heading, body = body, mouse = -page.y, height = -page.y }
  end
  page.rowParent = parent
  -- rows for the own keys, made when first needed: below the mouse buttons of every block
  local slots = 0
  local function fitKeys()
    local count = #H.OwnKeys()
    for _, block in ipairs(blocks) do
      page.rowParent = block.body
      for slot = slots + 1, count do
        page.y = -block.mouse - (slot - 1) * ROW_HEIGHT
        bindingRow(page, block.mod, nil, slot, window, kinds)
      end
      block.height = block.mouse + count * ROW_HEIGHT
      block.body:SetHeight(block.height)
    end
    page.rowParent, slots = parent, math.max(slots, count)
  end
  layout = function()
    fitKeys()
    local tabbed = Q.Get("healerClickTabs") and true or false
    bar:SetShown(tabbed)
    local y = top - (tabbed and BAR_HEIGHT or 0)
    for i, block in ipairs(blocks) do
      local shown = not tabbed or i == selected
      local head = tabbed and 0 or HEAD_HEIGHT -- tabbed: the button names the block, no heading
      block.frame:SetShown(shown)
      block.heading:SetShown(not tabbed)
      block.frame:ClearAllPoints()
      block.frame:SetPoint("TOPLEFT", 0, y)
      block.frame:SetPoint("TOPRIGHT", 0, y)
      block.frame:SetHeight(head + block.height)
      block.body:ClearAllPoints()
      block.body:SetPoint("TOPLEFT", 0, -head)
      block.body:SetPoint("TOPRIGHT", 0, -head)
      if shown then y = y - head - block.height end
      tabs[i]:SetAlpha(i == selected and 1 or .65)
    end
    page.y = y
    if page.resize and page.content then page:resize(-y + 8) end
  end
  layout()
  page:addRefresher(layout)
  Q.On("healerClickTabs", layout)
end }

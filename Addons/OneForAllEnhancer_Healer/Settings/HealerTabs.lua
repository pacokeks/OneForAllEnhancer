local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.UI and H and enhancer.Settings and enhancer.PopupDropdown) then return end
local Q, L, UI = FLT.QoL, FLT.L, FLT.UI
local function N(s) return s end

-- The rows of the Healer settings window, one builder function per tab (HealerWindow.lua makes the window).
local Tabs = {}
H.SettingsTabs = Tabs

-- Row helpers bound to one page. Every row has a short description under its title (`desc`) and may have a longer
-- tooltip (`tip`). Rows with a control on the right end their texts before it.
local function helpers(page, window)
  local h = {}
  local function content() return window end
  local function fit(row, widget)
    for _, text in ipairs({ row.title, row.subtitle }) do
      text:SetPoint("RIGHT", widget, "LEFT", -10, 0)
      text:SetJustifyH("LEFT")
    end
  end
  function h.option(key, label, desc, tip)
    page:checkbox(label, desc, 0, function() return Q.Get(key) end, function(value) Q.Set(key, value) end, tip)
  end
  function h.slider(key, label, lo, hi, desc, tip, step, after)
    local row = page:row(label, desc, nil, tip)
    local widget = page:slider(row, lo, hi, function() return Q.Get(key) end,
      function(value) Q.Set(key, value); if after then after() end end, step)
    fit(row, widget)
  end
  function h.choice(key, label, options, desc, tip)
    local row = page:row(label, desc, nil, tip)
    local shown = {}
    for i, o in ipairs(options) do shown[i] = { key = o.key, label = L[o.label] } end
    local button = enhancer.PopupDropdown(row, 180, shown, function() return Q.Get(key) end,
      function(value) Q.Set(key, value); page.refreshAll() end, content)
    button:SetPoint("RIGHT", -10, 0)
    page:shareHelp(row, button)
    fit(row, button)
    page:addRefresher(function()
      for _, o in ipairs(shown) do if o.key == Q.Get(key) then button:SetLabel(o.label) end end
    end)
  end
  -- Several choices in one dropdown: `key` stores the keys switched off ("a,b"), so new choices start switched on.
  function h.multi(key, label, options, desc, tip)
    local row = page:row(label, desc, nil, tip)
    local shown = {}
    for i, o in ipairs(options) do shown[i] = { key = o.key, label = L[o.label] } end
    local function picked()
      local off, set = {}, {}
      for word in tostring(Q.Get(key) or ""):gmatch("[^,%s]+") do off[word] = true end
      for _, o in ipairs(options) do set[o.key] = not off[o.key] end
      return set
    end
    local button = enhancer.PopupDropdown(row, 180, shown, picked, function(choice)
      local set, list = picked(), {}
      set[choice] = not set[choice]
      for _, o in ipairs(options) do if not set[o.key] then list[#list + 1] = o.key end end
      Q.Set(key, table.concat(list, ","))
      page.refreshAll()
    end, content)
    button:SetPoint("RIGHT", -10, 0)
    page:shareHelp(row, button)
    fit(row, button)
    page:addRefresher(function()
      local count = 0
      for _, on in pairs(picked()) do if on then count = count + 1 end end
      button:SetLabel(L["%d of %d shown"]:format(count, #options))
    end)
  end
  function h.colour(key, label, desc, tip)
    local row = page:row(label, desc, nil, tip)
    local sample
    sample = page:colourBox(row, function() return Q.Get(key) end, function(r, g, b)
      Q.Set(key, { r, g, b, Q.Get(key)[4] }) -- keeps the opacity
      sample:SetColorTexture(r, g, b)
    end)
  end
  function h.text(key, label, desc, tip)
    local row = page:row(label, desc, nil, tip)
    local box = FLT.SkinBlizz(CreateFrame("EditBox", nil, row, "InputBoxTemplate"))
    box:SetSize(220, 20)
    box:SetPoint("RIGHT", -12, 0)
    box:SetAutoFocus(false)
    page:shareHelp(row, box)
    fit(row, box)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEditFocusLost", function(self) Q.Set(key, self:GetText()) end)
    box:SetScript("OnEscapePressed", function(self) self:SetText(Q.Get(key) or ""); self:ClearFocus() end)
    page:addRefresher(function() box:SetText(Q.Get(key) or "") end)
  end
  function h.list(key, label, tip, helpful)
    if H.SpellListRow then H.SpellListRow(page, key, label, tip, helpful, content) end
  end
  return h
end

-- Short descriptions of the unit sections (H.SECTIONS); a player shows only in the first section that is on.
local SECTION_TEXT = {
  healerSelf = { N"Your bar above all others, even before tanks and healers.",
    N"Off: your bar moves into your group's section, below the tanks and healers shown." },
  healerTanks = { N"Players with the tank role or the main tank mark.", N"In raids they stand on the right. Each player shows only once: in the first section from the top that is on." },
  healerHealers = { N"Players with the healer role.", N"In raids they stand on the right. Each player shows only once: in the first section from the top that is on." },
  healerGroup = { N"The others in your party or your raid group.", N"Each player shows only once: in the first section from the top that is on." },
  healerRaid = { N"Everyone in the raid not shown above.", N"Each player shows only once: in the first section from the top that is on." },
  healerTarget = { N"A bar for your current target." },
  healerTargetTarget = { N"Whoever your target is targeting." },
  healerFocus = { N"A bar for your focus." },
  healerFocusTarget = { N"Whoever your focus is targeting." },
}

local SECTION_LABELS = { healerSelf = N"Myself at the top", healerRaid = N"Rest of the raid" }

Tabs[1] = { label = N"General", hint = N"Which units get a bar, their order, and the frame itself.", build = function(page, h)
  page:heading(N"Who gets a bar")
  for _, section in ipairs(H.SECTIONS) do
    local text = SECTION_TEXT[section.key]
    if section.key == "healerPets" then
      local function petsOn() return Q.Get("healerPets") end
      page:checkbox(section.label, N"Show pet bars.", 0, petsOn,
        function(value) Q.Set("healerPets", value); page.refreshLayout() end)
      local finish = page:collapsible(petsOn)
      h.choice("healerPetPosition", N"Pet position", {
        { key = "after", label = N"After players" }, { key = "beside", label = N"Beside owner" },
      }, N"Pets without an owner bar appear after players.")
      finish()
    else
      h.option(section.key, SECTION_LABELS[section.key] or section.label, text[1], text[2])
    end
  end
  h.option("healerSolo", N"Show when not in a group", N"Shows the frame with your own bar while solo.")
  page:heading(N"Order and columns")
  h.choice("healerSort", N"Sort players by", { { key = "group", label = N"Raid group" }, { key = "name", label = N"Name" },
    { key = "class", label = N"Class" } }, N"Order inside each section.")
  h.option("healerPlayerFirst", N"Myself first", N"Your bar comes first in its section.")
  h.option("healerGroupColumns", N"Columns by raid group", N"Each raid group gets its own column.",
    N"Off: all bars are spread evenly over the number of columns below.")
  h.option("healerStackHealers", N"Healers below the tanks", N"In raids both share one column on the right.",
    N"Off: the healers get their own column beside the tanks.")
  h.option("healerGroupTitles", N"Raid group headings", N"The group number above each raid group's column.",
    N"Needs Columns by raid group. The pet column gets a heading, too.")
  h.option("healerTanksTitle", N"Tank heading", N"A heading above the tank column in raids.")
  h.option("healerHealersTitle", N"Healer heading", N"A heading above the healer column in raids.")
  h.slider("healerColumns", N"Number of columns", 1, 10, N"Only used without a column per section.")
  page:heading(N"Frame")
  h.option("healerHideBlizzard", N"Hide Blizzard's group frames", N"Only Healer's bars remain. Turning it off needs /reload.",
    N"Hides Blizzard's party and raid frames while Healer is on. The raid sidebar has its own switch: Hide party sidebar.")
  h.option("healerLocked", N"Lock position", N"While unlocked, drag the frame by its background.")
  h.option("healerOptionsButton", N"Options button", N"The text under the bars that opens this window.")
  h.slider("healerScale", N"Frame scale (%)", 50, 200, N"Size of the whole frame; 100 is normal.")
  h.colour("healerFrameColour", N"Frame background colour", N"The colour behind the bars.")
  h.colour("healerFrameBorderColour", N"Frame edge colour", N"The thin line around the frame.")
  local function menuOn() return Q.Get("healerFullMenu") end
  page:checkbox(N"Right-click opens the menu at 100% health", N"Out of combat, without modifier keys.", 0, menuOn,
    function(value) Q.Set("healerFullMenu", value); page.refreshLayout() end)
  local finishMenu = page:collapsible(menuOn)
  h.option("healerFullMenuWorld", N"In the open world", N"Outside instances.")
  h.option("healerFullMenuDungeon", N"In dungeons", N"Excludes raids.")
  finishMenu()
  page:heading(N"Tooltip")
  local function tooltipOn() return Q.Get("healerTooltip") end
  page:checkbox(N"Tooltip on hover", N"Health, power, debuffs and your click spells of a bar.", 0, tooltipOn,
    function(value) Q.Set("healerTooltip", value); page.refreshLayout() end,
    N"Like HealBot's tooltip: name, level and class, zone and health, power, your own mana, debuffs you can remove, a missing watched buff and what each mouse button casts with the modifier keys you hold.")
  local finish = page:collapsible(tooltipOn)
  h.choice("healerTooltipPosition", N"Tooltip position", { { key = "below", label = N"Below the frame" },
    { key = "above", label = N"Above the frame" }, { key = "left", label = N"Left of the frame" },
    { key = "right", label = N"Right of the frame" }, { key = "cursor", label = N"At the mouse pointer" },
    { key = "corner", label = N"Bottom right corner" } }, N"Where it opens, in and out of combat.")
  h.option("healerTooltipHideCombat", N"Hide tooltips in combat", N"Hide bar tooltips until combat ends.")
  h.option("healerTooltipCooldowns", N"Spell cooldowns", N"Show remaining time beside click spells.")
  h.multi("healerTooltipHidden", N"Tooltip shows", H.TOOLTIP_PARTS, N"Pick the parts; click one to switch it.")
  finish()
  page:heading(N"Settings window")
  h.slider("healerBgAlpha", N"Window opacity (%)", 0, 100, N"Background of this settings window only.", nil, 5,
    function() if enhancer.ApplyWindowOpacity then enhancer.ApplyWindowOpacity() end end)
end }

Tabs[2] = { label = N"Bars", hint = N"Size, spacing, colours and dimming of the bars.", build = function(page, h)
  page:heading(N"Size")
  h.slider("healerWidth", N"Bar width", 30, 300, N"Width of one bar in pixels.")
  h.slider("healerHeight", N"Bar height", 10, 100, N"Height of one bar in pixels.")
  h.slider("healerColGap", N"Space between columns", 0, 30, N"Pixels between two columns.")
  h.slider("healerRowGap", N"Space between bars", 0, 30, N"Pixels between two bars of a column.")
  page:heading(N"Colour")
  h.choice("healerTexture", N"Bar texture", { { key = "smooth", label = N"Gradient" }, { key = "raid", label = N"Raid frames" },
    { key = "blizzard", label = N"Blizzard" }, { key = "flat", label = N"Flat" } }, N"The surface pattern of the bars.")
  h.choice("healerBarColour", N"Bar colour", { { key = "mix", label = N"Class, red when low" },
    { key = "class", label = N"Class" }, { key = "health", label = N"Green to red by health" },
    { key = "custom", label = N"Custom colour" } }, N"What decides the colour of the health.",
    N"Class, red when low: class colour above 89% health, paler down to 64%, then from yellow to red.")
  h.colour("healerCustomColour", N"Custom colour", N"Used when the bar colour is set to custom colour.")
  h.option("healerRedDead", N"Red text for dead players", N"Show the name and RIP in red for dead players and ghosts.")
  h.option("healerDarkBack", N"Dark when offline or dead", N"Fills the bar of an offline or dead player dark, as HealBot does.")
  page:heading(N"Border")
  h.option("healerBorder", N"Border around each bar", N"A line in the border colour around every bar.")
  h.slider("healerBorderSize", N"Border width", 0, 10, N"Pixels; 0: no line and no space.",
    N"The space for the line stays even with the border off.")
  h.slider("healerPadding", N"Space around the bars", 0, 30, N"Pixels between the bars and the frame edge.")
  h.option("healerRounded", N"Rounded corners", N"Rounds the bars, their border and the frame.",
    N"The frame's corners follow the bars' with the space around the bars added, so both curves line up.")
  h.slider("healerRoundRadius", N"Corner radius", 1, 15, N"Pixels; at most half the bar height.")
  h.colour("healerBorderColour", N"Border colour", N"Colour of the line around each bar.")
  h.option("healerRaiseBorder", N"Border while being resurrected", N"A line around a dead player someone is resurrecting.",
    N"Shows for every healer's resurrection while it is being cast, even with the normal border off.")
  h.colour("healerRaiseColour", N"Resurrection border colour", N"Colour of the line during a resurrection.")
  page:heading(N"Role icons")
  local function rolesOn() return Q.Get("healerRoleIcons") end
  page:checkbox(N"Show role icons", N"Blizzard's role symbol on each bar.", 0, rolesOn,
    function(value) Q.Set("healerRoleIcons", value); page.refreshLayout() end,
    N"Only players with an assigned role have one.")
  local finish = page:collapsible(rolesOn)
  h.multi("healerRoleIconsHidden", N"Roles with an icon", H.ROLES, N"Pick the roles; click one to switch it.")
  h.slider("healerRoleIconSize", N"Icon size (% of bar height)", 10, 100, N"Size of the role icons.")
  h.slider("healerRoleIconX", N"Icon distance from the left", -20, 300, N"Pixels; below 0 it sticks out of the bar.")
  h.slider("healerRoleIconY", N"Icon distance from the top", -20, 100, N"Pixels; below 0 it sticks out of the bar.")
  finish()
  page:heading(N"Aggro and heals")
  h.option("healerAggro", N"Aggro dots", N"Dots in the top corners of a player with aggro.",
    N"2 dots: high threat, about to pull. 3 dots: the player is tanking. Shows only what the game reports.")
  h.colour("healerAggroColour", N"Aggro dot colour", N"Colour of the aggro dots.")
  h.option("healerIncomingHeals", N"Incoming heals", N"A light part after the health for heals on the way.",
    N"Heals from every healer, as far as the game shares them.")
  h.option("healerAbsorbs", N"Absorb shields", N"A blue part for shields after the health and incoming heals.")
  page:heading(N"Fading")
  h.slider("healerOORAlpha", N"Out of range opacity (%)", 0, 100, N"Bars of players out of reach fade to this.",
    N"Names, numbers and icons stay at least 75% visible.")
  h.option("healerDimHealthy", N"Fade healthy players", N"Fades bars of players above the healthy level below.",
    N"A player with aggro or a debuff you can remove never fades.")
  h.slider("healerDimAlpha", N"Healthy opacity (%)", 0, 100, N"How visible a faded healthy bar stays.")
  h.slider("healerAlertOOC", N"Healthy level out of combat (%)", 50, 100, N"Above this health share a player counts as healthy.")
  h.slider("healerAlertIC", N"Healthy level in combat (%)", 50, 100, N"The same, while you are in combat.")
end }

local FONTS = { { key = "roboto", label = N"Roboto" }, { key = "arial", label = N"Arial Narrow" },
  { key = "friz", label = N"Friz Quadrata" } }
local ICON_FONTS = { { key = "same", label = N"Same as names" }, unpack(FONTS) }

Tabs[3] = { label = N"Text", hint = N"Fonts, sizes and what the bars say.", build = function(page, h)
  page:heading(N"Font")
  h.choice("healerFont", N"Font", FONTS, N"Typeface of names and numbers.")
  h.option("healerOutline", N"Outlined text", N"A black outline instead of a soft shadow.")
  page:heading(N"Name")
  h.slider("healerNameSize", N"Name size", 6, 24, N"Font size of the names.")
  h.slider("healerNameChars", N"Name length", 0, 20, N"Letters shown at most; 0 shows the full name.")
  h.choice("healerNameColour", N"Name colour", { { key = "class", label = N"Class colour" }, { key = "white", label = N"White" } },
    N"Colour of the names.")
  page:heading(N"Health text")
  h.choice("healerHealthText", N"Health text shows", { { key = "current", label = N"Current health" },
    { key = "missing", label = N"Missing health" }, { key = "percent", label = N"Percent" }, { key = "none", label = N"Nothing" } },
    N"The number under the name.")
  h.slider("healerHealthSize", N"Health text size", 6, 24, N"Font size of the health number.")
  h.choice("healerNumbers", N"Number format", { { key = "auto", label = N"Short (1.23K, 12.3K, 123K)" },
    { key = "0", label = N"Short, no decimals" }, { key = "1", label = N"Short, 1 decimal" },
    { key = "2", label = N"Short, 2 decimals" }, { key = "full", label = N"Full number" } }, N"How big numbers are shortened.")
  h.choice("healerHealthColour", N"Health text colour", { { key = "class", label = N"Class colour" },
    { key = "white", label = N"White" } }, N"Colour of the health number.")
  page:heading(N"Status texts")
  local function statusOn() return Q.Get("healerStatus") end
  page:checkbox(N"Show status texts", N"OOR, DC, RIP and more at the health number.", 0, statusOn,
    function(value) Q.Set("healerStatus", value); page.refreshLayout() end,
    N"OOR stands before the health number, the other texts replace it. They also show without a health number.")
  local finish = page:collapsible(statusOn)
  h.multi("healerStatusHidden", N"Texts shown", H.STATUSES, N"Pick the texts; click one to switch it.")
  finish()
  for _, kind in ipairs({ { "healerDebuff", N"Debuff icon text" }, { "healerBuff", N"Buff icon text" } }) do
    page:heading(kind[2])
    h.choice(kind[1] .. "Font", N"Font", ICON_FONTS, N"Typeface of time and stacks.")
    h.slider(kind[1] .. "TextSize", N"Icon text size", 6, 20, N"Font size of time and stacks.")
    h.option(kind[1] .. "Outline", N"Outlined text", N"A black outline instead of a soft shadow.")
  end
end }

Tabs[4] = { label = N"Power", hint = N"A mana, rage or energy bar under the health.", build = function(page, h)
  h.option("healerPower", N"Power bar", N"Mana, rage or energy at the bottom of each bar.")
  h.slider("healerPowerHeight", N"Power bar height", 1, 20, N"Height of the power bar in pixels.")
  h.option("healerPowerManaOnly", N"Only for mana users", N"No power bar for players with rage or energy.")
  h.option("healerPowerHealersOnly", N"Only for healers", N"No power bar for players without the healer role.")
end }

Tabs[5] = { label = N"Auras", hint = N"Debuff and buff icons, their size, number and texts.", build = function(page, h)
  page:heading(N"Debuffs")
  h.option("healerDebuffColour", N"Colour bar by debuff", N"The bar takes the colour of a debuff you can remove.",
    N"Magic blue, curse orange, disease purple, poison green.")
  h.option("healerDebuffs", N"Debuff icons", N"Icons at the bottom left of the bar.",
    N"Shows removable and boss debuffs and your Always show list.")
  h.option("healerDebuffAll", N"All debuffs", N"Every debuff, not only removable and boss ones.")
  h.slider("healerDebuffScale", N"Icon size (% of bar height)", 10, 100, N"Size of the debuff icons.")
  h.slider("healerDebuffMax", N"Icons at most", 1, 8, N"How many debuff icons a bar shows.")
  h.option("healerDebuffDuration", N"Time left", N"Seconds left on the debuff icons.")
  h.option("healerDebuffStacks", N"Stacks", N"Stack count on the debuff icons.")
  h.list("healerDebuffExtra", N"Always show", N"Debuffs that always get an icon, even ones you cannot remove. Type a spell ID or name and press Add, or use Pick to choose a debuff on your target or yourself.", false)
  h.list("healerDebuffHidden", N"Never show", N"Debuffs that never get an icon. Type a spell ID or name and press Add, or use Pick to choose a debuff on your target or yourself.", false)
  page:heading(N"Buffs")
  h.option("healerBuffs", N"Buff icons", N"Icons at the bottom right of the bar.",
    N"Your heals over time, shields, class buffs and defensives, plus the always shown list below.")
  h.slider("healerBuffScale", N"Icon size (% of bar height)", 10, 100, N"Size of the buff icons.")
  h.slider("healerBuffMax", N"Icons at most", 1, 8, N"How many buff icons a bar shows.")
  h.option("healerBuffDuration", N"Time left", N"Seconds left on the buff icons.")
  h.option("healerBuffStacks", N"Stacks", N"Stack count on the buff icons.")
  h.list("healerBuffExtra", N"Always show", N"Buffs that always get an icon, from any caster. Type a spell ID or name and press Add, or use Pick to choose a buff on your target or yourself.", true)
  h.list("healerBuffHidden", N"Never show", N"Buffs that never get an icon. Type a spell ID or name and press Add, or use Pick to choose a buff on your target or yourself.", true)
  h.text("healerBuffWatch", N"Warn when missing", N"Buff names, separated by commas.",
    N"Out of combat, a small icon on a bar shows that the player lacks one of these buffs.")
  page:heading(N"Time left")
  h.slider("healerDurationShow", N"Debuff time below (seconds)", 1, 60, N"The time shows only below this.")
  h.slider("healerBuffDurationShow", N"Buff time below (seconds)", 1, 60, N"The time shows only below this.")
  h.slider("healerDurationWarn", N"Warning colour below (seconds)", 0, 30, N"Red on debuffs. Buffs stay white.")
end }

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

local BUTTON_LABELS = { Left = N"Left click", Right = N"Right click", Middle = N"Middle click", Button4 = N"Button 4",
  Button5 = N"Button 5" }

-- One block per modifier. With "healerClickTabs" a row of buttons on top picks the block to show; without, all blocks
-- follow each other under their headings.
local TAB_WIDTH, TAB_GAP, TAB_ROWS = 132, 6, 2
local BAR_HEIGHT, HEAD_HEIGHT = 28 * TAB_ROWS + 4, 30

local function bindingRows(page, mod, window, kinds)
  for _, button in ipairs(H.BUTTONS) do
    local key = mod .. button
    local line = page:row(BUTTON_LABELS[button], nil, -50, -- no switch in front: level with the modifier buttons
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
    box:SetScript("OnEditFocusLost", function(self) H.SetBind(key, Tabs.Store(kind, self:GetText())) end)
    page:addRefresher(function()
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
    bindingRows(page, mod, window, kinds)
    blocks[i] = { frame = block, heading = heading, body = body, height = -page.y }
    body:SetHeight(-page.y)
  end
  page.rowParent = parent
  layout = function()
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

function Tabs.Build(page, id, window)
  function page.refreshAll() for _, refresh in ipairs(page.refreshers) do refresh() end end
  Tabs[id].build(page, helpers(page, window), window)
end

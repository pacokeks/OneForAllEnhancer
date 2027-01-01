-- Settings page of the Bars sub-addon: on/off, profiles, moving, and the settings of one chosen bar.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings, Bars = enhancer.Settings, enhancer.Bars
if not (FLT and Settings and Bars) then return end
local UI, L, P = FLT.UI, FLT.L, Bars.Profile

local function N(s) return s end

-- Anchor to the actual widget so both slider skins and both window widths keep the same gap.
local function beside(row, widget)
  row.title:SetPoint("RIGHT", widget, "LEFT", -12, 0)
  row.title:SetJustifyH("LEFT")
  row.title:SetWordWrap(false)
end

local function description(row)
  row.title:SetPoint("TOPRIGHT", row, "TOPRIGHT", -12, -3)
  row.title:SetJustifyH("LEFT")
  row.subtitle:SetPoint("TOPRIGHT", row.title, "BOTTOMRIGHT", 0, -3)
  row.subtitle:SetJustifyH("LEFT")
  row.subtitle:SetWordWrap(false)
end

local function profileRow(page, label, help, compact)
  local row = page:row(label, nil, nil, help)
  if compact then
    row:SetHeight(106)
    page.y = page.y - 72
    row.title:ClearAllPoints()
    row.title:SetPoint("TOPLEFT", 10, -6)
    row.title:SetPoint("TOPRIGHT", -10, -6)
    row.title:SetJustifyH("LEFT")
    row.subtitle:ClearAllPoints()
    row.subtitle:SetPoint("TOPLEFT", 10, -56)
    row.subtitle:SetPoint("TOPRIGHT", -10, -56)
    row.subtitle:SetJustifyH("LEFT")
    row.subtitle:SetWordWrap(true)
    row.subtitle:SetMaxLines(3)
    row.subtitle:SetText(L[help])
  end
  return row
end

local function dropdown(holder, width, entries, isSelected, select, text)
  local picker = FLT.SkinBlizz(CreateFrame("DropdownButton", nil, holder, "WowStyle1DropdownTemplate"))
  picker:SetSize(width, 22)
  picker:SetupMenu(function(_, menu)
    for _, entry in ipairs(entries()) do
      menu:CreateRadio(entry[2], isSelected, select, entry[1])
    end
  end)
  return picker, function() picker:OverrideText(text()) end
end

local function changed(refresh)
  if Bars.IsUnlocked() then Bars.SetUnlocked(false) end
  refresh()
  if Bars.UpdateWindow and Bars.UpdateWindow ~= refresh then Bars.UpdateWindow() end
  if Bars.RefreshPage and Bars.RefreshPage ~= refresh then Bars.RefreshPage() end
  if P.Enabled() ~= Bars.IsActive() and not Bars.Blocker() then
    UI.Confirm(L["Reload the UI now to apply the change?"], nil, L["Reload"], "/reload")
  end
end

local function general(page, refresh)
  page:heading("Action bars")
  local toggle = page:checkbox("Enhancer action bars", "Movable bars and Blizzard controls. Reload required.",
    nil, P.Enabled, function(value)
      P.Enable(value)
      changed(refresh)
    end)
  description(toggle)

  local blocker = Bars.Blocker()
  if blocker then
    local reason = L["%s is loaded. Turn it off in the AddOn list to use these bars."]:format(blocker)
    description(page:row("Action bars are off", reason, nil, reason))
  end

end

local function names(mode)
  local list = {}
  if mode == "character" then list[1] = { "", L["Use default design"] } end
  if mode == "copy" then list[1] = { "", L["Current layout"] } end
  for _, name in ipairs(P.Names()) do
    list[#list + 1] = { name, name }
  end
  return list
end

local function designPicker(page, label, mode, get, set, text)
  local row = page:row(label, nil, -50, mode == "default" and N"Choose the design used by characters that follow the default." or N"Choose the layout to copy, then enter a new profile name and press Enter.")
  local picker, show = dropdown(row, 248, function() return names(mode) end,
    function(name) return get() == name end, set, text or get)
  picker:SetPoint("RIGHT", -10, 0)
  beside(row, picker)
  page:addRefresher(show)
end

local function profiles(page, refresh, compact)
  local source
  local function done()
    source = nil
    changed(refresh)
  end
  local activeRow = profileRow(page, N"Profile", N"Default uses editable Enhancer bars. Edits stay on this character until you save a shared design.", compact)
  local remove = UI.GoldButton(activeRow, L["Delete"], 90, 22, nil, 11)
  if compact then remove:SetPoint("TOPRIGHT", -10, -27) else remove:SetPoint("RIGHT", -10, 0) end
  local picker, showProfile = dropdown(activeRow, compact and 374 or 200, function() return names("character") end,
    function(name) return name == (P.Follows() and "" or P.Active()) end,
    function(name)
      if name=="" then name=nil end
      P.Choose(name,done)
    end, function() return (P.Follows() and L["Use default design"] .. " / " or "") .. P.Active() end)
  picker:SetPoint("RIGHT", remove, "LEFT", -6, 0)
  if not compact then beside(activeRow, picker) end
  page:addRefresher(function()
    showProfile()
    remove:SetEnabled(not P.IsPreset(P.Active()))
  end)
  Settings.Hint(remove, L["Delete"], L["After confirmation, deletes the shared profile and this character’s edits to it. If it was the default, Default takes its place."])
  remove:SetScript("OnClick", function()
    local name = P.Active()
    if P.IsPreset(name) then return end
    UI.Confirm(L["Delete the profile \"%s\"?"]:format(name), function() P.Delete(name); done() end)
  end)

  local function copySource()
    if source and P.Exists(source) then return source end
    return ""
  end
  if compact then
    designPicker(page, N"Default design", "default", P.Default, function(name) P.Choose(name,done,P.SetDefault) end)
    designPicker(page, N"Copy from", "copy", copySource, function(name) source = name; refresh() end,
      function() return copySource() == "" and L["Current layout"] or copySource() end)
  end
  local newRow = profileRow(page, N"New profile", N"Enter a unique name and press Enter to save a shared copy of the selected layout.", compact)
  local field = FLT.SkinBlizz(CreateFrame("EditBox", nil, newRow, "InputBoxTemplate"))
  field:SetSize(compact and 342 or 165, 22)
  if compact then
    field:SetPoint("TOPLEFT", 10, -27)
  else
    field:SetPoint("RIGHT", -10, 0)
    beside(newRow, field)
  end
  field:SetAutoFocus(false)
  field:SetMaxLetters(40)
  field:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
  local function create()
    local name, from = field:GetText(), copySource()
    field:ClearFocus()
    if from == "" then from = nil end
    local function save()
      if not P.New(name, from) then print(L["Choose a new, non-empty profile name."]); return false end
      field:SetText("")
      return true
    end
    if from then P.Choose(from,done,save)
    elseif not InCombatLockdown() and save() then done() end
  end
  field:SetScript("OnEnterPressed", create)
  if not compact then return end
  local add = UI.GoldButton(newRow, L["Save as"], 118, 22, nil, 11)
  add:SetPoint("TOPRIGHT", -10, -27)
  add:SetScript("OnClick", create)
  local actions = page:row("Profile", nil, -50, "Save overwrites the shared design. Reset discards your character’s unsaved changes.")
  local save = UI.GoldButton(actions, L["Save"], 128, 22, nil, 11)
  save:SetPoint("RIGHT", -10, 0)
  local reset = UI.GoldButton(actions, L["Reset"], 128, 22, nil, 11)
  reset:SetPoint("RIGHT", save, "LEFT", -8, 0)
  beside(actions, reset)
  page:addRefresher(function()
    save:SetEnabled(P.HasEdits() and not P.IsPreset(P.Active()))
    reset:SetEnabled(P.HasEdits())
  end)
  save:SetScript("OnClick", function()
    local name = P.Active()
    UI.Confirm(L["Overwrite the shared design \"%s\"?"]:format(name), function()
      if name == P.Active() and P.HasEdits() then P.Save(); done() end
    end)
  end)
  reset:SetScript("OnClick", function()
    local name = P.Active()
    UI.Confirm(L["Reset the profile \"%s\"?"]:format(name), function()
      if name == P.Active() then P.Reset(); done() end
    end)
  end)
end

local function snap(page, help)
  page:checkbox("Snap bars together", nil, nil, function() return P.Option("barsSnap") end,
    function(value) P.SetOption("barsSnap", value) end, help)
end

local function oneBag(page)
  page:checkbox("One Bag", nil, nil, function() return P.Bar("bags").oneBag end,
    function(on) P.SetBar("bags", "oneBag", on) end, "Hides the extra bag buttons; only the backpack stays.")
end

local function controls(page, kind)
  local function get(key) return function() return P.Bar(page.selected)[key] end end
  local function set(key) return function(value) P.SetBar(page.selected, key, value) end end
  page:checkbox("Show this bar", nil, nil, get("enabled"), set("enabled"), "A bar that is turned off keeps its buttons until the next UI reload.")
  local function percent(key)
    return function() return math.floor(P.Bar(page.selected)[key] * 100 + 0.5) end,
      function(value) P.SetBar(page.selected, key, value / 100) end
  end
  local function slider(holder, ...)
    local widget = page:slider(holder, ...)
    beside(holder, widget)
  end
  local holder
  if kind == "bar" or kind == "quick" then
    if kind == "bar" then
      page:checkbox("Show empty buttons", nil, nil, get("grid"), set("grid"), "Also shows button slots that have nothing on them.")
      page:checkbox("Show hotkeys", nil, nil, get("hotkeys"), set("hotkeys"), "Shows the key bound to each button.")
      page:checkbox("Show macro names", nil, nil, get("macros"), set("macros"), "Shows the name of a macro on its button.")
    end
    holder = page:row("Buttons", nil, nil, "Choose how many buttons to display and how many rows to spread them across. More rows make a narrower bar.")
    slider(holder, 1, 12, get("buttons"), set("buttons"))
    holder = page:row("Rows", nil, nil, "Choose how many buttons to display and how many rows to spread them across. More rows make a narrower bar.")
    slider(holder, 1, 12, get("rows"), set("rows"))
    holder = page:row("Gap between buttons", nil, nil, "Zero places buttons edge to edge. Negative spacing can overlap them.")
    slider(holder, -5, 20, get("padding"), set("padding"))
  elseif kind == "bags" then
    oneBag(page)
  elseif kind == "micro" then
    holder = page:row("Gap between buttons", nil, nil, "Zero places buttons edge to edge. Negative spacing can overlap them.")
    slider(holder, -5, 20, get("padding"), set("padding"))
  elseif kind == "xp" then
    holder = page:row("Status bar width", nil, nil, "Width of the experience and reputation bars.")
    slider(holder, 200, 1600, get("width"), set("width"))
  end
  holder = page:row("Size in percent", nil, nil, "100 keeps the original size of the selected bar. Increasing it also enlarges its buttons.")
  slider(holder, 50, 200, percent("scale"))
  holder = page:row("Opacity in percent", nil, nil, "Zero makes the bar invisible. To disable it, use the bar’s visibility switch.")
  slider(holder, 0, 100, percent("alpha"))
end

function Settings.pages.bars(page)
  local function refreshAll()
    if page.refreshLayout then page.refreshLayout() end
    for _, refresh in ipairs(page.refreshers) do refresh() end
  end
  general(page, refreshAll)
  page:macro("Bars OFAE", "/ofabars settings", "INV_Misc_Book_09")
  -- moving
  local moveRow = page:row("Move bars", nil, nil, "Drag a bar by its green box. Bars snap to each other and to the screen edges; hold Shift for a free place. Also /ofae bars unlock. Not in combat.")
  local open = UI.GoldButton(moveRow, L["Open settings"], 180, 22, nil, 11)
  open:SetPoint("RIGHT", -10, 0)
  moveRow.title:SetText(L["Move bars"] .. "  /ofae bars unlock")
  beside(moveRow, open)
  open:SetScript("OnClick", function() Bars.ToggleWindow(true) end)
  page:option("barsPreview","Profile preview","Review slots and keys before switching.")
  Settings.Report(page,"barsPreview",N"Previous layout",nil,P.Undo)
  profiles(page, refreshAll)
  local finish = page:collapsible(P.Enabled)
  snap(page, N"Bars snap to each other and to the screen edges. Hold Shift to move freely.")

  page.selected = 1
  -- one bar
  page:heading("Bar settings")
  local barRow = page:row("Bar", nil, nil, "The bar whose settings are shown below. Bars 1 to 6 are Blizzard's pages, 7 to 10 also show the stance and stealth pages, 13 to 15 Blizzard's bars 6 to 8.")
  local barPicker, showBar = dropdown(barRow, 150, function()
    local list = {}
    for _, id in ipairs(enhancer.BarsData.ids) do list[#list + 1] = { id, L["Bar %d"]:format(id) } end
    return list
  end, function(id) return page.selected == id end, function(id) page.selected = id; refreshAll() end,
    function() return L["Bar %d"]:format(page.selected) end)
  barPicker:SetPoint("RIGHT", -10, 0)
  beside(barRow, barPicker)
  page:addRefresher(showBar)

  controls(page, "quick")
  finish()
  Bars.RefreshPage = refreshAll
end

Bars.BuildSettings = function(page, kind, refresh)
  if kind == "general" then
    general(page, refresh)
    page:checkbox("Lock spells on action bars", nil, nil, function() return P.Option("barsLockSpells") end,
      function(on) P.SetOption("barsLockSpells", on) end, "Hold the pickup modifier to move spells.")
    page:checkbox("Allow dragging spells in combat", nil, nil, function() return P.Option("barsAllowCombatDrag") end,
      function(on) P.SetOption("barsAllowCombatDrag", on) end, "Also allows dropping spells from the spellbook. Changes made in combat take effect when combat ends.")
    page:checkbox("Move in Blizzard Edit Mode", nil, nil, function() return P.Option("barsEditMode") ~= false end,
      function(on) P.SetOption("barsEditMode", on) end, "Opening Edit Mode unlocks these bars. Click a bar to open its settings.")
    oneBag(page)
    snap(page, N"Bars snap to each other and to the screen edges. Hold Shift to move freely.")
    page:checkbox("Snap while dragging", nil, nil, function() return P.Option("barsSnapLive") end,
      function(on) P.SetOption("barsSnapLive", on) end, "Bars jump into place while you drag them, not only when you let go.")
    local distance = page:row("Snap distance (UI units)", nil, -50, "How close a bar must come to another bar or the screen edge before it snaps.")
    beside(distance, page:slider(distance, 1, 50, function() return P.Option("barsSnapDistance") or 15 end,
      function(value) P.SetOption("barsSnapDistance", value) end))
    page:checkbox("Show gryphons", nil, nil, function() return P.Bar(1).gryphons == true end,
      function(on) P.SetBar(1, "gryphons", on) end, "The gryphons at both ends of the main action bar.")
    local art = page:checkbox("Blizzard artwork", nil, nil, function() return P.Bar("micro").art end,
      function(on) P.SetBar("micro", "art", on) end, "Blizzard's frame behind the main action bar, the menu buttons and the bags.")
    page:addRefresher(function() art:SetShown(P.Enabled()) end)
  elseif kind == "profiles" then
    profiles(page, refresh, true)
  else
    controls(page, kind)
  end
end

local _, enhancer = ...
local FLT, M = enhancer.OneForAll, enhancer.MacroLibrary
local UI = FLT and FLT.UI
if not (M and UI and UI.GoldButton and UI.CardRow and UI.OpenDropDown and enhancer.WindowBackground and enhancer.DragWindow) then return end
local L, Q = FLT.L, FLT.QoL
local function N(s) return s end

-- The macro window: tabs on top, then the collection with its filters, the list at the left and the chosen macro at the
-- right. The other tabs are built in MacroLibraryTabs.lua (V.tabs).
local WIDTH, HEIGHT, LIST_W, ROW_H, ROWS = 760, 610, 290, 38, 13
local V = { tabs = {} }
M.View = V
local window, message

function V.Say(text, good)
  message:SetText(text or "")
  if good then message:SetTextColor(0.45, 0.85, 0.45) else message:SetTextColor(1, 0.55, 0.4) end
end

function V.Text(parent, font, x, y, width)
  local text = FLT.NewFS(parent, nil, "OVERLAY", font or "GameFontHighlightSmall")
  text:SetPoint("TOPLEFT", x, y)
  if width then text:SetWidth(width) end
  text:SetJustifyH("LEFT")
  text:SetWordWrap(width ~= nil)
  return text
end

function V.Button(parent, label, width, x, y, tip, onClick)
  local button = UI.GoldButton(parent, label, width, 24, nil, 11)
  button:SetPoint("TOPLEFT", x, y)
  button:SetScript("OnClick", onClick)
  if tip then enhancer.Settings.Hint(button, label, tip) end
  return button
end

-- A drop-down button. options() returns { { key = , label = }, ... }; get() the chosen key, set(key) saves it.
function V.Picker(parent, width, x, y, options, get, set)
  local button = UI.GoldButton(parent, "", width, 24, nil, 11)
  button:SetPoint("TOPLEFT", x, y)
  function button.Refresh()
    for _, option in ipairs(options()) do
      if option.key == get() then button:SetLabel(option.label) end
    end
  end
  button:SetScript("OnClick", function(self)
    UI.OpenDropDown(self, options(), get(), function(key) set(key); button.Refresh() end, width)
  end)
  button.Refresh()
  return button
end

-- Writes the macro and says how it went. A macro with the same name and another text is only replaced after a question.
function V.Write(name, write)
  local ok, reason = write(false)
  if reason == "exists" then
    UI.Confirm(L["A macro named \"%s\" already exists with a different text. Replace it?"]:format(name), function()
      local replaced, why = write(true)
      V.Say(replaced and L["Macro \"%s\" is ready. Drag it to your action bar."]:format(name) or L[M.REASONS[why]], replaced)
      V.Refresh()
    end)
    return
  end
  V.Say(ok and L["Macro \"%s\" is ready. Drag it to your action bar."]:format(name) or L[M.REASONS[reason]], ok)
  V.Refresh()
end

function V.SlotText()
  return L["Account %d/%d, character %d/%d"]:format(M.Slots())
end

function V.ScopeOptions()
  return { { key = "account", label = L["For all characters"] }, { key = "character", label = L["This character only"] } }
end

-- Collection --------------------------------------------------------------------------------------------------------
local function buildCollection(page)
  local state = { class = M.PlayerClass(), cat = "ALL", text = "", known = false, scope = "account", inputs = {} }
  local found, rows, refresh = {}, {}, nil

  local function classes()
    local list = { { key = "ALL", label = L["All classes"] }, { key = "GENERAL", label = M.ClassName("GENERAL") } }
    for _, class in ipairs(M.CLASSES) do list[#list + 1] = { key = class, label = M.ClassName(class) } end
    return list
  end
  local function categories()
    local list = { { key = "ALL", label = L["All categories"] } }
    for _, category in ipairs(M.CATEGORIES) do list[#list + 1] = { key = category[1], label = L[category[2]] } end
    return list
  end
  local scroll
  local function filter(key)
    return function(value) state[key] = value; scroll:SetVerticalScroll(0); refresh(true) end
  end
  V.Picker(page, 150, 0, 0, classes, function() return state.class end, filter("class"))
  V.Picker(page, 170, 156, 0, categories, function() return state.cat end, filter("cat"))

  local search = FLT.SkinBlizz(CreateFrame("EditBox", nil, page, "InputBoxTemplate"))
  search:SetSize(190, 20)
  search:SetPoint("TOPLEFT", 342, -2)
  search:SetAutoFocus(false)
  local hint = FLT.NewFS(search, nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("LEFT", 4, 0)
  hint:SetText(L["Search macros..."])

  local known = FLT.SkinBlizz(CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate"))
  known:SetSize(24, 24)
  known:SetPoint("TOPLEFT", 0, -30)
  known:SetScript("OnClick", function(self) filter("known")(self:GetChecked() and true or false) end)
  V.Text(page, nil, 44, -36):SetText(L["Only macros I can use"])
  local count = FLT.NewFS(page, nil, "OVERLAY", "GameFontDisableSmall")
  count:SetPoint("TOPRIGHT", -4, -36)

  -- list: a few rows move along with the scroll position instead of one row per macro
  scroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate"))
  scroll:SetPoint("TOPLEFT", 0, -60)
  scroll:SetPoint("BOTTOMLEFT", 0, 0)
  scroll:SetWidth(LIST_W)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(LIST_W, 1)
  scroll:SetScrollChild(child)
  UI.PlaceScrollBar(scroll)
  UI.WheelStep(scroll, ROW_H)

  local detail = CreateFrame("Frame", nil, page)
  detail:SetPoint("TOPLEFT", LIST_W + 26, -60)
  detail:SetPoint("BOTTOMRIGHT", 0, 0)
  UI.FramedPanel(detail)
  local inner = WIDTH - 32 - LIST_W - 26 - 28
  local icon = detail:CreateTexture(nil, "ARTWORK")
  icon:SetSize(36, 36)
  icon:SetPoint("TOPLEFT", 14, -14)
  local title = V.Text(detail, "GameFontNormal", 60, -14, inner - 46)
  local meta = V.Text(detail, "GameFontDisableSmall", 60, -46, inner - 46)
  meta:ClearAllPoints()
  meta:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4) -- long titles take up to three lines
  local text = V.Text(detail, nil, 14, -92, inner)
  local code = CreateFrame("Frame", nil, detail)
  code:SetPoint("TOPLEFT", 14, -136)
  code:SetSize(inner, 128)
  UI.FramedPanel(code)
  local body = V.Text(code, nil, 10, -9, inner - 20)
  body:SetTextColor(1, 0.82, 0.35)
  local size = FLT.NewFS(detail, nil, "OVERLAY", "GameFontDisableSmall")
  size:SetPoint("TOPRIGHT", code, "BOTTOMRIGHT", 0, -4)

  local inputLabel = V.Text(detail, nil, 14, -284, inner)
  local input = FLT.SkinBlizz(CreateFrame("EditBox", nil, detail, "InputBoxTemplate"))
  input:SetSize(240, 20)
  input:SetPoint("TOPLEFT", 20, -300)
  input:SetAutoFocus(false)
  input:SetMaxLetters(60)

  local scopeLabel = V.Text(detail, nil, 14, -332)
  scopeLabel:SetText(L["Save macro"])
  V.Picker(detail, 200, 14, -348, V.ScopeOptions, function() return state.scope end, function(key) state.scope = key end)

  local function current() return state.entry and M.Body(state.entry, state.inputs[M.Input(state.entry)]) end
  local create = V.Button(detail, L["Create macro"], 170, 14, -386,
    L["Adds the macro to the game's macro list. It asks before it replaces another macro of the same name."], function()
      local entry = state.entry
      if not entry then return end
      V.Write(M.Name(entry), function(replace)
        return M.Create(entry, state.inputs[M.Input(entry)], state.scope == "character", replace)
      end)
    end)
  local pickup = V.Button(detail, L["Put on cursor"], 170, 192, -386,
    L["Puts the finished macro on your cursor: drop it on an action bar."], function()
      if state.entry then M.Pickup(M.Name(state.entry), current()) end
    end)

  local function showDetail()
    local entry = state.entry
    detail:SetShown(entry ~= nil)
    if not entry then return end
    icon:SetTexture(M.Icon(entry))
    title:SetText(M.Title(entry))
    local available, missing = M.Available(entry)
    meta:SetText(M.ClassName(entry.class) .. " - " .. M.CategoryName(entry.cat)
      .. (available and "" or "\n|cffff8c66" .. L["Not learned yet: %s"]:format(missing) .. "|r"))
    text:SetText(M.Text(entry))
    local macro, open = current(), nil
    open = select(2, M.Body(entry, state.inputs[M.Input(entry)]))
    body:SetText(macro)
    size:SetText(L["Macro: %d / 255 bytes"]:format(#macro))
    local kind = M.Input(entry)
    inputLabel:SetShown(kind ~= nil)
    input:SetShown(kind ~= nil)
    if kind then
      inputLabel:SetText(kind == "name" and L["Player or creature name"] or L["Item name, exactly as in your bags"])
      if input.kind ~= kind then input.kind = kind; input:SetText(state.inputs[kind] or "") end
    end
    local _, same = M.Find(M.Name(entry), macro)
    create:SetEnabled(not InCombatLockdown() and not open)
    pickup:SetEnabled(not InCombatLockdown() and same == true)
  end

  local function row(index)
    if rows[index] then return rows[index] end
    local button = CreateFrame("Button", nil, child)
    button:SetSize(LIST_W, ROW_H - 2)
    button.card = UI.CardRow(button)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(26, 26)
    button.icon:SetPoint("LEFT", 6, 0)
    button.title = V.Text(button, nil, 40, -5)
    button.title:SetPoint("RIGHT", -6, 0)
    button.sub = V.Text(button, "GameFontDisableSmall", 40, -20)
    button.sub:SetPoint("RIGHT", -6, 0)
    button:SetScript("OnClick", function(self)
      state.entry = self.entry
      V.Say("")
      refresh()
    end)
    rows[index] = button
    return button
  end

  local function showRows()
    local first = math.floor((scroll:GetVerticalScroll() or 0) / ROW_H)
    for index = 1, ROWS + 1 do
      local button, entry = row(index), found[first + index]
      button:SetShown(entry ~= nil)
      button.entry = entry
      if entry then
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", 0, -(first + index - 1) * ROW_H)
        local available = M.Available(entry)
        button.card:SetSelected(entry == state.entry)
        button.icon:SetTexture(M.Icon(entry))
        button.icon:SetDesaturated(not available)
        button.title:SetText(M.Title(entry))
        if available then button.title:SetTextColor(0.92, 0.9, 0.84) else button.title:SetTextColor(0.5, 0.5, 0.5) end
        button.sub:SetText((state.class == "ALL" and M.ClassName(entry.class) .. " - " or "") .. M.CategoryName(entry.cat))
      end
    end
  end
  scroll:HookScript("OnVerticalScroll", showRows)

  function refresh(filtered)
    if filtered then
      found = M.Filter(state)
      child:SetHeight(math.max(1, #found * ROW_H))
      local listed = false
      for _, entry in ipairs(found) do listed = listed or entry == state.entry end
      if not listed then state.entry = found[1] end
    end
    count:SetText(L["%d macros"]:format(#found) .. "  -  " .. V.SlotText())
    showRows()
    showDetail()
  end
  search:SetScript("OnTextChanged", function(self)
    hint:SetShown(self:GetText() == "")
    if self:GetText() ~= state.text then filter("text")(self:GetText()) end
  end)
  input:SetScript("OnTextChanged", function(self)
    if self.kind and state.inputs[self.kind] ~= self:GetText() then
      state.inputs[self.kind] = self:GetText()
      showDetail()
    end
  end)
  for _, box in ipairs({ search, input }) do
    box:SetScript("OnEscapePressed", box.ClearFocus)
    box:SetScript("OnEnterPressed", box.ClearFocus)
  end
  return function() refresh(true) end
end

V.tabs[1] = { label = N"Macro collection", build = buildCollection }

-- Window ------------------------------------------------------------------------------------------------------------
local selected = 1
function V.Refresh()
  local tab = V.tabs[selected]
  if window and window:IsShown() and tab.refresh then tab.refresh() end
end

local function choose(index)
  selected = index
  V.Say("")
  for i, tab in ipairs(V.tabs) do
    if i == index and not tab.page then
      tab.page = CreateFrame("Frame", nil, window)
      tab.page:SetPoint("TOPLEFT", 16, -84)
      tab.page:SetPoint("BOTTOMRIGHT", -16, 36)
      tab.refresh = tab.build(tab.page)
    end
    if tab.page then tab.page:SetShown(i == index) end
    tab.button:SetAlpha(i == index and 1 or 0.65)
  end
  V.Refresh()
end

local function create()
  window = CreateFrame("Frame", "OFAEnhancerMacroLibrary", UIParent)
  window:SetSize(WIDTH, HEIGHT)
  local place = Q.Get("macroLibraryPos")
  window:SetPoint("CENTER", place[1], place[2])
  window:SetFrameStrata("HIGH")
  window:SetMovable(true)
  window:SetClampedToScreen(true)
  window:EnableMouse(true)
  window:Hide()
  enhancer.DragWindow(window, "macroLibraryPos")
  enhancer.WindowBackground(window, "macroLibraryBgAlpha")
  table.insert(UISpecialFrames, window:GetName())
  UI.CloseButton(window, function() window:Hide() end):SetPoint("TOPRIGHT", -8, -8)
  V.Text(window, "GameFontNormalLarge", 18, -16):SetText(L["Macros"])
  message = FLT.NewFS(window, nil, "OVERLAY", "GameFontHighlightSmall")
  message:SetPoint("BOTTOMLEFT", 18, 14)
  for index, tab in ipairs(V.tabs) do
    tab.button = V.Button(window, L[tab.label], 230, 16 + (index - 1) * 236, -46, nil, function() choose(index) end)
  end
  window:RegisterEvent("PLAYER_REGEN_DISABLED")
  window:RegisterEvent("PLAYER_REGEN_ENABLED")
  window:RegisterEvent("UPDATE_MACROS")
  window:RegisterEvent("SPELLS_CHANGED")
  -- one event frame later: in PLAYER_REGEN_DISABLED the client is not in lockdown yet
  local waiting
  window:SetScript("OnEvent", function()
    if waiting or not window:IsShown() then return end
    waiting = true
    C_Timer.After(0, function() waiting = nil; V.Refresh() end)
  end)
  window:SetScript("OnShow", V.Refresh)
end

function M.Close() if window then window:Hide() end end
function M.Toggle()
  if not M.Enabled() then print(L["Turn on the macro collection in the settings first."]); return end
  if window and window:IsShown() then return M.Close() end
  if not window then create() end
  window:Show()
  window:Raise()
  choose(selected)
end

SLASH_ONEFORALL_ENHANCER_MACROS1 = "/ofamacros"
SlashCmdList.ONEFORALL_ENHANCER_MACROS = M.Toggle

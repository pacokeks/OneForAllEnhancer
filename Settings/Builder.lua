local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL

-- Row helpers shared by all Enhancer settings pages. Rows stack downwards from
-- self.y inside self.rowParent; self.refreshers run whenever the page is shown.
local function N(s) return s end -- marks a text that is translated where it is shown
local Builder = {}
Builder.__index = Builder

function Builder.New(parent)
  local content = CreateFrame("Frame", nil, parent)
  content:SetSize(parent:GetWidth() - 8, 1)
  return setmetatable({ parent = parent, content = content, rowParent = content, y = -4, refreshers = {}, checks = {}, rows = {} }, Builder)
end

local function showHelp(owner)
  local row = owner.helpRow or owner
  local text = row.helpText
  if text and row.subtitle and text == row.subtitle:GetText() then text = nil end
  local toggle = not row.helpText and row.helpChecked
  if not (text or row.helpInstruction or toggle) then return end
  GameTooltip:SetOwner(owner, "ANCHOR_NONE")
  GameTooltip:ClearAllPoints()
  GameTooltip:SetPoint("TOPLEFT", row, "BOTTOMLEFT", 56, 2)
  local title = row.title:GetText()
  if title and title ~= "" then GameTooltip:AddLine(title, 1, 0.82, 0) end
  if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
  if row.helpInstruction then GameTooltip:AddLine(row.helpInstruction, .8, .8, .8, true) end
  if toggle then
    GameTooltip:AddLine(toggle() and L["Click anywhere on this row to turn it off."] or L["Click anywhere on this row to turn it on."], 1, 1, 1, true)
  end
  GameTooltip:Show()
end

local function hideHelp(owner)
  if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
end

function Builder:shareHelp(row, control)
  control.helpRow = row
  control:HookScript("OnEnter", showHelp)
  control:HookScript("OnLeave", hideHelp)
end

function Builder:row(label, description, indent, tip)
  local holder = CreateFrame("Button", nil, self.rowParent)
  holder:SetPoint("TOPLEFT", 0, self.y)
  holder:SetPoint("TOPRIGHT", 0, self.y)
  holder:SetHeight(34)
  self.y = self.y - 36
  local highlight = holder:CreateTexture(nil, "HIGHLIGHT")
  highlight:SetAllPoints()
  highlight:SetColorTexture(FLT.SkinC(0.90, 0.66, 0.22, 0.06))
  local title = FLT.NewFS(holder, nil, "OVERLAY", "GameFontHighlight")
  -- with a description the title is the upper of two lines; alone it sits on the row's middle, level with its control
  if description then title:SetPoint("TOPLEFT", 60 + (indent or 0), -3)
  else title:SetPoint("LEFT", 60 + (indent or 0), 0) end
  title:SetText(L[label])
  holder.title = title -- for a control placed right after the text
  -- search text: the English and the shown words, like OneForAll's own settings search
  local words = {}
  for _, text in ipairs({ label, description or "", tip or "", self.section or "" }) do
    words[#words + 1] = text; words[#words + 1] = L[text]
  end
  -- Dynamic rows may be omitted from search before the page is laid out.
  self.pendingHelp = self.pendingHelp or {}
  self.pendingHelp[#self.pendingHelp + 1] = holder
  self.rows[#self.rows + 1] = { holder = holder, label = label, section = self.section,
    find = table.concat(words, " "):lower() }
  local subtitle = FLT.NewFS(holder, nil, "OVERLAY", "GameFontDisableSmall")
  holder.subtitle = subtitle
  subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
  subtitle:SetText(description and L[description] or "")
  local settings = enhancer.Settings
  self.previewed = self.previewed or {}
  if settings.previews and settings.previews[label] and not self.previewed[label] then -- once per page ("Layer Swap" is two rows)
    self.previewed[label] = true
    self:preview(holder, function() settings.ShowPreview(label) end, N"A picture of how it looks in the game.")
  end
  if tip or description then holder.helpText = L[tip or description] end
  holder:SetScript("OnEnter", showHelp)
  holder:SetScript("OnLeave", hideHelp)
  return holder
end

-- Spyglass behind a row's title, like OneForAll's previews; show() puts a sample of the feature on screen.
function Builder:preview(holder, show, tip)
  holder.previewShow, holder.previewTip = show, tip
  local button = CreateFrame("Button", nil, holder)
  button:SetSize(18, 18)
  button:SetPoint("LEFT", holder.title, "RIGHT", 6, 0)
  local icon = button:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints()
  icon:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_02")
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  button:SetScript("OnClick", show)
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(L["Show preview"], 1, 0.82, 0)
    GameTooltip:AddLine(L[holder.previewTip], 1, 1, 1, true)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return button
end

-- "Macro for /cmd" with a Copy Macro button (Modules/Interface/Macros.lua); icon is a name under Interface\Icons.
function Builder:macro(name, body, icon)
  local holder = self:row("Macro for %s", "Puts the macro on your cursor: drop it on an action bar.")
  holder.title:SetText(L["Macro for %s"]:format(body))
  local copy = UI.GoldButton(holder, L["Copy Macro"], 150, 22, nil, 11)
  self:shareHelp(holder, copy)
  copy:SetPoint("RIGHT", -10, 0)
  copy:SetScript("OnClick", function() if enhancer.CopyMacro then enhancer.CopyMacro(name, body, icon) end end)
  return holder
end

-- The background opacity slider of a window made with enhancer.WindowBackground (Modules/Interface/WindowOpacity.lua).
function Builder:opacity(key, compact)
  local help = N"0 is fully see-through; 100 is the normal dark background."
  local row = self:row(N"Background opacity", not compact and help or nil, nil, compact and help)
  self:slider(row, 0, 100,
    function() return Q.Get(key) or 100 end,
    function(value) Q.Set(key, value); if enhancer.ApplyWindowOpacity then enhancer.ApplyWindowOpacity() end end, 5)
end

function Builder:heading(label)
  self.section = label
  UI.SectionTitle(self.rowParent, L[label], 4, self.y, -8)
  self.y = self.y - 30
end

function Builder:checkbox(label, description, indent, get, set, tip)
  local holder = self:row(label, description, indent, tip)
  local check = FLT.SkinBlizz(CreateFrame("CheckButton", nil, holder, "UICheckButtonTemplate"))
  holder.helpChecked = get
  self:shareHelp(holder, check)
  check:SetSize(24, 24)
  check:SetPoint("LEFT", 8 + (indent or 0), 0)
  -- every checkbox counts towards the "on/all" number on the page's button in the side list, like OneForAll's own
  local page = self
  page.checks[#page.checks + 1] = get
  local function toggle(value)
    check:SetChecked(value)
    set(value)
    if not holder.helpText and GameTooltip then
      if GameTooltip:IsOwned(check) then showHelp(check)
      elseif GameTooltip:IsOwned(holder) then showHelp(holder) end
    end
    if page.onChange then page.onChange() end
  end
  check:SetScript("OnClick", function(self) toggle(self:GetChecked() and true or false) end)
  -- the search result list shows this switch too
  local row = self.rows[#self.rows]
  row.get, row.toggle = get, toggle
  holder:SetScript("OnClick", function() check:Click() end)
  self:addRefresher(function() check:SetChecked(get()) end)
  return holder
end

-- On/off row bound to a OneForAll QoL setting.
function Builder:option(key, label, description, indent, tip)
  self:checkbox(label, description, indent, function() return Q.Get(key) end, function(value) Q.Set(key, value) end, tip)
end

-- A slider from lo to hi in steps of 1 with a number box beside it at the row's right end; either one sets the value.
-- get() returns the saved value, set(value) saves a value already clamped to lo..hi.
function Builder:slider(holder, lo, hi, get, set, step)
  step = step or 1
  local function fit(value) return math.max(lo, math.min(hi, math.floor(value / step + 0.5) * step)) end
  local box = FLT.SkinBlizz(CreateFrame("EditBox", nil, holder, "InputBoxTemplate"))
  box:SetSize(52, 20)
  box:SetPoint("RIGHT", -10, 0)
  box:SetAutoFocus(false)
  box:SetMaxLetters(math.max(#tostring(lo), #tostring(hi))) -- not SetNumeric: it refuses a minus sign
  box:SetJustifyH("CENTER")
  local showing -- true while the controls are only being set to the saved value
  local slider = UI.Slider(holder, 180, lo, hi, step, function(value)
    if showing then return end
    value = fit(value)
    box:SetText(tostring(value))
    if value ~= get() then set(value) end
  end)
  holder.helpInstruction = L["Drag the slider or enter a value from %s to %s. Press Enter to apply or Esc to cancel typing."]:format(lo, hi)
  self:shareHelp(holder, slider)
  self:shareHelp(holder, box)
  slider:EnableMouseWheel(false)
  slider:SetPoint("RIGHT", box, "LEFT", enhancer.NativeSkin and -24 or -14, 0)
  local function show()
    showing = true
    slider:SetValue(get())
    box:SetText(tostring(get()))
    showing = false
  end
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEscapePressed", function(self) show(); self:ClearFocus() end)
  box:SetScript("OnEditFocusLost", function(self)
    local value = tonumber(self:GetText())
    if value then
      value = fit(value)
      if value ~= get() then set(value) end
    end
    show()
  end)
  self:addRefresher(show)
  return slider, box
end

-- A colour swatch at the row's right end. get() returns { r, g, b[, a] }, set({ r, g, b }) saves the picked colour.
-- Without set the caller gives the returned button its own OnClick; the second result repaints the swatch.
function Builder:swatch(holder, get, set, help)
  local button = UI.GoldButton(holder, "", 50, 22, nil, 11)
  if help then self:shareHelp(holder, button) end
  button:SetPoint("RIGHT", -10, 0)
  local swatch = button:CreateTexture(nil, "OVERLAY")
  swatch:SetSize(30, 12)
  swatch:SetPoint("CENTER")
  local function show() swatch:SetColorTexture(unpack(get())) end
  if set then
    button:SetScript("OnClick", function()
      UI.PickColor(get(), function(r, g, b)
        set({ r, g, b })
        show()
      end)
    end)
  end
  self:addRefresher(show)
  return button, show
end

-- The flat colour box of the tabbed windows (Healer, Priest). set(r, g, b) saves; returns the box's texture.
function Builder:colourBox(row, get, set)
  local box = CreateFrame("Button", nil, row)
  self:shareHelp(row, box)
  box:SetSize(48, 20)
  box:SetPoint("RIGHT", -12, 0)
  local sample = box:CreateTexture(nil, "ARTWORK")
  sample:SetAllPoints()
  self:addRefresher(function() local c = get(); sample:SetColorTexture(c[1], c[2], c[3]) end)
  box:SetScript("OnClick", function()
    local picker = ColorPickerFrame
    if not (picker and picker.SetupColorPickerAndShow) then return end
    local old = get()
    picker:SetupColorPickerAndShow({ r = old[1], g = old[2], b = old[3],
      swatchFunc = function() set(picker:GetColorRGB()) end,
      cancelFunc = function() set(old[1], old[2], old[3]) end })
  end)
  return sample
end

-- A drop-down button at the row's right end for a setting: options = { { key, label }, ... }, the first one stands in
-- for an unknown value. pick(value, choose) may decide what happens after a click; choose(value) saves the value.
function Builder:picker(holder, width, options, key, menuWidth, pick)
  local button = UI.GoldButton(holder, "", width, 22, nil, 11)
  button:SetPoint("RIGHT", -10, 0)
  local arrow = button:CreateTexture(nil, "OVERLAY")
  arrow:SetSize(14, 14)
  arrow:SetPoint("RIGHT", -8, 0)
  FLT.SetTex(arrow, UI.ASSET_ROOT .. "chevron")
  arrow:SetTexCoord(0, 0.5, 0, 1)
  local choices, labels = {}, {}
  for index, option in ipairs(options) do
    labels[option.key] = L[option.label]
    choices[index] = { key = option.key, label = labels[option.key] }
  end
  local function show() button:SetLabel(labels[Q.Get(key)] or choices[1].label) end
  local function choose(value) Q.Set(key, value); show() end
  button:SetScript("OnClick", function(self)
    UI.OpenDropDown(self, choices, Q.Get(key), pick and function(value) pick(value, choose) end or choose, menuWidth)
  end)
  self:addRefresher(show)
  return button
end

function Builder:addRefresher(refresh)
  self.refreshers[#self.refreshers + 1] = refresh
end

function Builder:resize(height)
  -- Custom fields and pickers are added after the row is built. Keep their own hover handlers.
  for _, row in ipairs(self.pendingHelp or {}) do
    for _, child in ipairs({ row:GetChildren() }) do
      local kind = child:GetObjectType()
      if (kind == "Button" or kind == "DropdownButton" or kind == "CheckButton" or kind == "EditBox")
          and not child.helpRow and not child.hasSettingsHint and not child:GetScript("OnEnter") then
        self:shareHelp(row, child)
      end
    end
  end
  self.pendingHelp = nil
  self.content:SetHeight(height)
  self.parent:SetHeight(height + 8)
end

-- Rows after this call collapse when shown() is false; call the returned finish() after the last of them. Rows after
-- finish() hang in a frame of their own under the block (or under the row before it while hidden). Several blocks
-- chain; page.refreshLayout() shows or hides them and resizes the page.
function Builder:collapsible(shown)
  local parent, top = self.rowParent, -self.y
  local body = CreateFrame("Frame", nil, parent)
  body:SetPoint("TOPLEFT", 16, self.y)
  body:SetPoint("TOPRIGHT", 0, self.y)
  self.rowParent, self.y = body, 0
  return function()
    local height = -self.y
    body:SetHeight(height)
    local tail = CreateFrame("Frame", nil, parent)
    tail:SetHeight(1)
    self.rowParent, self.y = tail, 0
    self.blocks = self.blocks or {}
    self.blocks[#self.blocks + 1] = { shown = shown, top = top, body = body, height = height, tail = tail }
    self.refreshLayout = function()
      local offset = 0
      for _, block in ipairs(self.blocks) do
        local enabled = block.shown() and true or false
        block.body:SetShown(enabled)
        local below = block.top + (enabled and block.height or 0)
        block.tail:ClearAllPoints()
        block.tail:SetPoint("TOPLEFT", 0, -below); block.tail:SetPoint("TOPRIGHT", 0, -below)
        offset = offset + below
      end
      self:resize(offset - self.y + 8) -- self.y: how far the rows after the last block run down
    end
  end
end

-- pages[category](builder) fills one settings page; Panel.lua decides which page to show.
enhancer.Settings = { Builder = Builder, pages = {} }

function enhancer.Settings.Hint(button, title, text)
  button.hasSettingsHint = true
  button:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local label = title or (self._label or self):GetText()
    if label and label ~= "" then GameTooltip:AddLine(label, 1, .82, 0) end
    GameTooltip:AddLine(text, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  button:HookScript("OnLeave", hideHelp)
end

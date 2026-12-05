local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL

-- Row helpers shared by all Enhancer settings pages. Rows stack downwards from
-- self.y inside self.rowParent; self.refreshers run whenever the page is shown.
local Builder = {}
Builder.__index = Builder

function Builder.New(parent)
  local content = CreateFrame("Frame", nil, parent)
  content:SetSize(parent:GetWidth() - 8, 1)
  return setmetatable({ parent = parent, content = content, rowParent = content, y = -4, refreshers = {}, checks = {}, rows = {} }, Builder)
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
  self.rows[#self.rows + 1] = { holder = holder, label = label, section = self.section,
    find = table.concat(words, " "):lower() }
  local subtitle = FLT.NewFS(holder, nil, "OVERLAY", "GameFontDisableSmall")
  subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
  subtitle:SetText(description and L[description] or "")
  if tip then
    holder:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_NONE")
      GameTooltip:ClearAllPoints()
      GameTooltip:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 56, 2)
      GameTooltip:AddLine(L[label], 1, 0.82, 0)
      GameTooltip:AddLine(L[tip], 1, 1, 1, true)
      GameTooltip:Show()
    end)
    holder:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  return holder
end

function Builder:heading(label)
  self.section = label
  UI.SectionTitle(self.rowParent, L[label], 4, self.y, -8)
  self.y = self.y - 30
end

function Builder:checkbox(label, description, indent, get, set, tip)
  local holder = self:row(label, description, indent, tip)
  local check = FLT.SkinBlizz(CreateFrame("CheckButton", nil, holder, "UICheckButtonTemplate"))
  check:SetSize(24, 24)
  check:SetPoint("LEFT", 8 + (indent or 0), 0)
  -- every checkbox counts towards the "on/all" number on the page's button in the side list, like OneForAll's own
  local page = self
  page.checks[#page.checks + 1] = get
  local function toggle(value)
    check:SetChecked(value)
    set(value)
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
  slider:SetPoint("RIGHT", box, "LEFT", -14, 0)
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

function Builder:addRefresher(refresh)
  self.refreshers[#self.refreshers + 1] = refresh
end

function Builder:resize(height)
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

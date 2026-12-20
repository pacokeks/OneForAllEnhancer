local _, enhancer = ...
local FLT = enhancer.OneForAll
local PA, B = enhancer.PaladinAssign, enhancer.Buffer
if not (FLT and PA and B and FLT.UI and FLT.UI.FramedPanel and FLT.UI.OpenDropDown and FLT.UI.CloseButton) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL
local function N(s) return s end -- marks a text that is translated where it is shown

-- The blessing assignment window: one row per paladin in the group with the lock, the aura and a blessing per class.
-- Click an icon to choose; other paladins' rows send a request to them. Read only for non-paladins.
-- columns: name, lock switch (OneForAll draws the checkbox as a wide switch), aura, then one blessing per class
local SIZE, GAP, NAME_WIDTH, LOCK_WIDTH = 28, 4, 96, 52
local FIRST = NAME_WIDTH + LOCK_WIDTH -- x of the aura column
local CLASS_ICONS = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local EMPTY = "Interface\\Icons\\INV_Misc_QuestionMark"
local frame, rows = nil, {}

local function iconFor(kind, key)
  if not key then return EMPTY end
  local entry = PA.Preferred(kind, key)
  local id = entry and entry[1]
  if not id then
    for _, e in ipairs(enhancer.BufferData.classes.PALADIN) do
      if (kind == "aura" and e.aura == key) or (kind == "bless" and e.bless == key) then id = e[1]; break end
    end
  end
  return id and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id) or EMPTY
end

local function className(class)
  return LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
end

local function labelFor(kind, key)
  for _, e in ipairs(enhancer.BufferData.classes.PALADIN) do
    if (kind == "aura" and e.aura == key) or (kind == "bless" and e.bless == key and not e.greater) then
      return B.SpellName(e[1]) or key
    end
  end
  return key
end

local function choose(button, owner, kind, class)
  if not PA.Active() then return end
  local record = PA.Record(owner) or { known = {} }
  local options = { { key = "-", label = L[N"None"] } }
  for _, key in ipairs(kind == "aura" and PA.AURAS or PA.BLESSINGS) do
    if record.known and record.known[key] then
      options[#options + 1] = { key = key, label = "|T" .. iconFor(kind, key) .. ":16:16:0:0|t " .. labelFor(kind, key) }
    end
  end
  local current = kind == "aura" and record.aura or (record.blessings and record.blessings[class])
  UI.OpenDropDown(button, options, current or "-", function(key)
    if not PA.Set(owner, kind, class, key ~= "-" and key or nil) then FLT.Msg(L["Assignments are locked."]) end
  end, 200)
end

-- what a slot shows: the chosen spell's icon, or a faint question mark when nothing is chosen
local function setSlot(button, kind, key)
  button.kind, button.key = kind, key
  button.icon:SetTexture(iconFor(kind, key))
  button.icon:SetDesaturated(not key)
  button.icon:SetAlpha(key and 1 or 0.35)
end

local function iconButton(parent)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(SIZE, SIZE)
  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetAllPoints()
  button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) -- trim the icon border, as action buttons do
  button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(self.class and className(self.class) or L["Aura"], 1, 0.82, 0)
    GameTooltip:AddLine(self.key and labelFor(self.kind, self.key) or L[N"None"], 1, 1, 1)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return button
end

local function makeRow(index)
  local row = CreateFrame("Frame", nil, frame)
  row:SetSize(FIRST + (SIZE + GAP) * 11, SIZE)
  row:SetPoint("TOPLEFT", 12, -40 - SIZE - 6 - (index - 1) * (SIZE + GAP))
  row.name = FLT.NewFS(row, nil, "OVERLAY", "GameFontHighlightSmall")
  row.name:SetPoint("LEFT"); row.name:SetWidth(NAME_WIDTH - 4); row.name:SetJustifyH("LEFT"); row.name:SetWordWrap(false)
  row.lock = FLT.SkinBlizz(CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate"))
  row.lock:SetSize(20, 20); row.lock:SetPoint("LEFT", NAME_WIDTH + 4, 0)
  row.lock:SetScript("OnClick", function(self) PA.Set(row.owner, "lock", nil, self:GetChecked() and true or false) end)
  row.lock:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(L["Locked"], 1, 0.82, 0)
    GameTooltip:AddLine(L["Lock your assignments so other paladins can't change them."], 1, 1, 1, true)
    GameTooltip:Show()
  end)
  row.lock:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row.aura = iconButton(row)
  row.aura:SetPoint("LEFT", FIRST, 0)
  row.aura:SetScript("OnClick", function(self) choose(self, row.owner, "aura") end)
  row.classes = {}
  for column, class in ipairs(PA.CLASSES) do
    local button = iconButton(row)
    button.class = class
    button:SetPoint("LEFT", FIRST + (SIZE + GAP) * (column + 1), 0)
    button:SetScript("OnClick", function(self) choose(self, row.owner, "bless", class) end)
    row.classes[class] = button
  end
  rows[index] = row
  return row
end

function PA.Refresh()
  if not (frame and frame:IsShown()) then return end
  local paladins = PA.Paladins()
  for index, owner in ipairs(paladins) do
    local row = rows[index] or makeRow(index)
    local record = PA.Record(owner) or { blessings = {} }
    row.owner = owner
    row.name:SetText(owner)
    row.lock:SetShown(PA.Active() and index == 1)
    row.lock:SetChecked(record.lock)
    setSlot(row.aura, "aura", record.aura)
    for class, button in pairs(row.classes) do setSlot(button, "bless", record.blessings and record.blessings[class]) end
    row:Show()
  end
  for index = #paladins + 1, #rows do rows[index]:Hide() end
  frame.empty:SetShown(#paladins == 0)
  frame:SetHeight(40 + SIZE + 6 + math.max(#paladins, 1) * (SIZE + GAP) + 12)
end
PA.OnChange = PA.Refresh

local function create()
  frame = CreateFrame("Frame", "OFAEnhancerPaladinAssign", UIParent)
  frame:SetSize(FIRST + (SIZE + GAP) * 11 + 20, 120)
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:SetToplevel(true)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    local px, py = UIParent:GetCenter()
    Q.Set("bufferPaladinPos", { math.floor(x - px), math.floor(y - py) })
  end)
  local pos = Q.Get("bufferPaladinPos") or { 0, 120 }
  frame:SetPoint("CENTER", UIParent, "CENTER", pos[1], pos[2])
  if enhancer.WindowBackground then enhancer.WindowBackground(frame, "bufferBgAlpha") else UI.FramedPanel(frame) end
  local title = FLT.NewFS(frame, nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 14, -14)
  title:SetText(L["Blessing assignment"])
  UI.CloseButton(frame, function() frame:Hide() end):SetPoint("TOPRIGHT", -10, -10)
  -- column heads: aura, then the class icons
  local head = FLT.NewFS(frame, nil, "OVERLAY", "GameFontDisableSmall")
  head:SetPoint("TOP", frame, "TOPLEFT", 12 + FIRST + SIZE / 2, -46); head:SetText(L["Aura"])
  for column, class in ipairs(PA.CLASSES) do
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(SIZE - 4, SIZE - 4)
    icon:SetPoint("TOPLEFT", 14 + FIRST + (SIZE + GAP) * (column + 1), -40)
    icon:SetTexture(CLASS_ICONS)
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then icon:SetTexCoord(unpack(coords)) end
  end
  frame.empty = FLT.NewFS(frame, nil, "OVERLAY", "GameFontDisable")
  frame.empty:SetPoint("TOPLEFT", 14, -72); frame.empty:SetText(L["No paladins in your group."])
  frame:SetScript("OnShow", PA.Refresh)
  table.insert(UISpecialFrames, "OFAEnhancerPaladinAssign") -- Escape closes it
end

function PA.Show()
  if not frame then create() end
  frame:Show()
  frame:Raise()
  PA.RequestMissing()
  PA.Refresh()
end

function PA.Toggle()
  if frame and frame:IsShown() then frame:Hide() else PA.Show() end
end

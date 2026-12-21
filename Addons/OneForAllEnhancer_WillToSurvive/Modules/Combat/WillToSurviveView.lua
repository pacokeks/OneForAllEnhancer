-- Will to Survive editor: the list of emergency steps, with order and on/off per step.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local W = enhancer.WillToSurvive
if not (FLT and W and W.Active and FLT.UI and FLT.UI.FramedPanel and enhancer.PopupDropdown) then return end

local Q, L, UI = FLT.QoL, FLT.L, FLT.UI
local frame, content, mode, closeMode, summary, reset, displayed, allSteps, availability, dragging
local widgets = {}
local rowHeight = 28
local nameX, nameWidth = 45, 226

local function text(parent, x, width)
  local label = FLT.NewFS(parent, nil, "OVERLAY", "GameFontHighlightSmall")
  label:SetPoint("LEFT", x, 0)
  label:SetWidth(width)
  label:SetJustifyH("LEFT")
  return label
end

local function move(from, to)
  if InCombatLockdown() or W.Character().mode ~= "manual" or from == to then return end
  local visible, order, shown = {}, {}, {}
  for i, row in ipairs(displayed) do visible[i], shown[row.key] = row.key, true end
  table.insert(visible, to, table.remove(visible, from))
  local at = 1
  for i, row in ipairs(allSteps) do
    order[i] = row.key
    if shown[row.key] then order[i], at = visible[at], at + 1 end
  end
  W.Save("order", order)
  W.RefreshEditor()
end

local function toggle(index, checked)
  if InCombatLockdown() or W.Character().mode ~= "manual" then return end
  local chosen = {}
  local steps = W.Character().steps
  for key, value in pairs(type(steps) == "table" and steps or {}) do chosen[key] = value end
  chosen[displayed[index].key] = checked
  W.Save("steps", chosen)
  W.RefreshEditor()
end

local function rowAt(index)
  local row = CreateFrame("Button", nil, content)
  row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
  row:SetPoint("TOPRIGHT", 0, -(index - 1) * rowHeight)
  row:SetHeight(rowHeight)
  row:RegisterForDrag("LeftButton")
  enhancer.Settings.Hint(row, L["Survival steps"], L["Choose Manual outside combat to enable individual steps and drag them into priority order."])
  row:SetScript("OnDragStart", function(self)
    if not InCombatLockdown() and W.Character().mode == "manual" then dragging = self end
  end)
  row:SetScript("OnDragStop", function(self)
    if dragging ~= self then return end
    dragging = nil
    local _, y = GetCursorPosition()
    local top = content:GetTop()
    if top then
      local target = math.floor((top - y / content:GetEffectiveScale()) / rowHeight) + 1
      move(index, math.max(1, math.min(#displayed, target)))
    end
  end)
  row.check = FLT.SkinBlizz(CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate"))
  row.check:SetSize(22, 22)
  row.check:SetPoint("LEFT", 0, 0)
  enhancer.Settings.Hint(row.check, L["Survival steps"], L["Choose Manual outside combat to enable individual steps and drag them into priority order."])
  row.check:SetScript("OnClick", function(self) toggle(index, self:GetChecked() and true or false) end)
  row.name, row.count, row.cooldown, row.status = text(row, nameX, nameWidth), text(row, 274, 42), text(row, 320, 52), text(row, 376, 123)
  widgets[index] = row
  return row
end

local function available(step)
  if step.items then return W.Count(step) > 0 end
  return step.learned
end

local function refreshStatus()
  for i, step in ipairs(displayed or {}) do
    local row = widgets[i]
    row.count:SetText(step.items and tostring(W.Count(step)) or "—")
    local cooldown = W.Cooldown(step)
    row.cooldown:SetText(cooldown and (cooldown > 0 and tostring(cooldown) or L["Ready"]) or "—")
  end
end

function W.RefreshEditor()
  if not frame or not frame:IsShown() then return end
  if not Q.Get("willToSurvive") then frame:Hide(); return end
  local profile = W.Character()
  local manual = profile.mode == "manual"
  local combat = InCombatLockdown()
  local body
  if combat then allSteps, body = W.Active() else allSteps, body = W.Build(profile) end
  displayed = allSteps
  if availability:GetChecked() then
    displayed = {}
    for _, step in ipairs(allSteps) do
      if available(step) then displayed[#displayed + 1] = step end
    end
  end
  content:SetHeight(math.max(1, #displayed * rowHeight))
  mode:SetLabel(manual and L["Manual"] or L["Auto"])
  mode:SetEnabled(not combat)
  if combat then closeMode() end
  reset:SetEnabled(manual and not combat)
  for i, step in ipairs(displayed) do
    local row = widgets[i] or rowAt(i)
    row.name:SetText(step.name)
    row.check:SetChecked(step.enabled)
    row.check:EnableMouse(manual and not combat)
    local label = step.omitted and L["Macro full"] or not step.lines and L["Unavailable"]
      or step.included and (step.shift and L["Also on Shift"] or L["Included"]) or ""
    row.status:SetText(label)
    row:Show()
  end
  for i = #displayed + 1, #widgets do widgets[i]:Hide() end
  summary:SetText(combat and L["Action changes apply after combat."] or L["Macro: %d / 255 bytes"]:format(#body))
  refreshStatus()
end

local function build()
  frame = CreateFrame("Frame", nil, UIParent)
  frame:SetSize(556, 458)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  frame:SetScript("OnHide", function() dragging = nil end)
  frame:Hide()
  UI.FramedPanel(frame)
  UI.CloseButton(frame, function() frame:Hide() end):SetPoint("TOPRIGHT", -10, -10)
  local title = FLT.NewFS(frame, nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 14, -14)
  title:SetText(L["Will to Survive"])
  mode, closeMode = enhancer.PopupDropdown(frame, 108, {
    { key = "auto", label = L["Auto"] }, { key = "manual", label = L["Manual"] },
  }, function() return W.Character().mode or "auto" end, function(key)
    if InCombatLockdown() or (W.Character().mode or "auto") == key then return end
    W.Save("mode", key)
    W.RefreshEditor()
  end, function() return content end, L["Choose Manual outside combat to enable individual steps and drag them into priority order."])
  mode:SetPoint("TOPLEFT", 14, -43)
  reset = UI.GoldButton(frame, L["Reset"], 90, 22, nil, 11)
  enhancer.Settings.Hint(reset, nil, L["Immediately resets both the custom order and the selection of survival steps."])
  reset:SetPoint("LEFT", mode, "RIGHT", 8, 0)
  reset:SetScript("OnClick", function()
    if InCombatLockdown() then return end
    W.Save("order", nil)
    W.Save("steps", nil)
    W.RefreshEditor()
  end)
  availability = FLT.SkinBlizz(CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate"))
  availability.survivalAvailability = true
  availability:SetSize(22, 22)
  enhancer.Settings.Hint(availability, L["Available only"], L["Show only learned spells and items in your bags. A cooldown does not hide a step."])
  availability:SetPoint("LEFT", reset, "RIGHT", 18, 0)
  local filterLabel = text(frame, 0, 226)
  filterLabel:ClearAllPoints()
  filterLabel:SetPoint("LEFT", availability, "LEFT", 43, 0)
  filterLabel:SetText(L["Available only"])
  availability:SetScript("OnClick", W.RefreshEditor)
  local headers = CreateFrame("Frame", nil, frame)
  headers:SetPoint("TOPLEFT", 14, -70)
  headers:SetSize(510, 22)
  text(headers, nameX, nameWidth):SetText(L["Survival steps"])
  text(headers, 274, 42):SetText(L["Bag"])
  text(headers, 320, 55):SetText(L["Cooldown"])
  local scroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate"))
  scroll:SetPoint("TOPLEFT", 14, -94)
  scroll:SetPoint("BOTTOMRIGHT", -31, 66)
  content = CreateFrame("Frame", nil, scroll)
  content:SetWidth(507)
  scroll:SetScrollChild(content)
  UI.AutoHideScrollBar(scroll)
  summary = FLT.NewFS(frame, nil, "OVERLAY", "GameFontHighlightSmall")
  summary:SetPoint("BOTTOMLEFT", 14, 45)
  local hint = FLT.NewFS(frame, nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", summary, "BOTTOMLEFT", 0, -4)
  hint:SetPoint("RIGHT", frame, "RIGHT", -14, 0)
  hint:SetJustifyH("LEFT")
  hint:SetWordWrap(true)
  hint:SetText(L["Attempts steps in order. Cooldowns and casting rules can prevent later steps from firing."])
  local elapsed = 0
  frame:SetScript("OnUpdate", function(_, delta)
    elapsed = elapsed + delta
    if elapsed < 1 then return end
    elapsed = 0
    if availability:GetChecked() and not dragging then W.RefreshEditor() else refreshStatus() end
  end)
end

function W.ToggleEditor()
  if not Q.Get("willToSurvive") then return end
  if not frame then build() end
  frame:SetShown(not frame:IsShown())
  if frame:IsShown() then frame:Raise() end
  W.RefreshEditor()
end

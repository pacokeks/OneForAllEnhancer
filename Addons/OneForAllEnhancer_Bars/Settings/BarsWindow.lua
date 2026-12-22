local _, enhancer = ...
local FLT, Bars = enhancer.OneForAll, enhancer.Bars
if not (FLT and FLT.UI and Bars and Bars.BuildSettings and enhancer.Settings) then return end
local UI, L, data, P = FLT.UI, FLT.L, enhancer.BarsData, Bars.Profile
local window

local function create()
  local frame = CreateFrame("Frame", "OFAEnhancerBarsSettings", UIParent)
  frame:SetSize(710, 480)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("DIALOG")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  UI.FramedPanel(frame)
  table.insert(UISpecialFrames, frame:GetName())
  UI.CloseButton(frame, function() frame:Hide() end):SetPoint("TOPRIGHT", -8, -8)
  local title = FLT.NewFS(frame, nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 18, -17)
  local unlock = UI.GoldButton(frame, L["Unlock"], 136, 24, nil, 12)
  enhancer.Settings.Hint(unlock, nil, L["Drag a bar by its green box. Bars snap to each other and to the screen edges; hold Shift for a free place. Also /ofae bars unlock. Not in combat."])
  unlock:SetPoint("TOPRIGHT", -48, -12)
  local keybind = UI.GoldButton(frame, L["Bind keys"], 136, 24, nil, 12)
  enhancer.Settings.Hint(keybind, nil, L["Start binding, hover an action button and press a key. Press Escape over a button to clear its binding."])
  keybind:SetPoint("RIGHT", unlock, "LEFT", -6, 0)
  keybind:SetScript("OnClick", function() Bars.SetKeybinding(not Bars.IsKeybinding()) end)
  if not Bars.SetKeybinding then keybind:Hide() end
  title:SetPoint("TOPRIGHT", keybind, "TOPLEFT", -12, -5)
  title:SetWordWrap(false)
  title:SetJustifyH("LEFT")
  unlock:SetScript("OnClick", function() Bars.SetUnlocked(not Bars.IsUnlocked()) end)

  local body = CreateFrame("Frame", nil, frame)
  body:SetPoint("TOPLEFT", 14, -48)
  body:SetPoint("BOTTOMRIGHT", -14, 14)
  local scroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, body, "UIPanelScrollFrameTemplate"))
  scroll:SetPoint("TOPLEFT")
  scroll:SetPoint("BOTTOMLEFT")
  scroll:SetWidth(162)
  UI.PlaceScrollBar(scroll)
  UI.WheelStep(scroll, 28)
  local list = CreateFrame("Frame", nil, scroll)
  list:SetWidth(162)
  scroll:SetScrollChild(list)
  local heading = FLT.NewFS(body, nil, "OVERLAY", "GameFontNormalLarge")
  heading:SetPoint("TOPLEFT", 196, -6)

  local buttons, pages, current, selected = {}, {}, nil, "general"
  local choose, expanded
  local function refresh()
    if not P.Enabled() and selected ~= "general" and selected ~= "profiles" then return choose("profiles") end
    unlock:SetEnabled(P.Enabled() and Bars.IsActive())
    keybind:SetEnabled(P.Enabled() and Bars.IsActive())
    local binding = Bars.IsKeybinding and Bars.IsKeybinding()
    keybind:SetText(binding and L["Stop binding"] or L["Bind keys"])
    local unlocked = Bars.IsUnlocked() or binding
    -- A mover click keeps the full window open until the bars lock again.
    if not unlocked then expanded = false end
    title:SetText(L["Action bars"] .. "  /  " .. P.Active() .. (P.HasEdits() and " *" or ""))
    unlock:SetText(Bars.IsUnlocked() and L["Lock"] or L["Unlock"])
    local compact = unlocked and not expanded
    frame:SetHeight(compact and 52 or 480)
    if compact then body:Hide(); return end
    body:Show()
    for id, button in pairs(buttons) do
      local available = id == "general" or id == "profiles" or P.Enabled()
      button:SetEnabled(available)
      local active = id == "general" or id == "profiles" or (available and P.Bar(id).enabled)
      button:SetAlpha((id == selected or active) and 1 or 0.55)
      button:SetText((id == selected and "> " or "") .. button.caption)
    end
    if current then
      for _, fn in ipairs(current.refreshers) do fn() end
    end
  end
  local function getPage(id)
    local kind = type(id) == "number" and "bar" or id
    if kind == "pet" or kind == "extra" or kind == "stance" or kind == "queue" or kind == "vehicle" then kind = "element" end
    if not pages[kind] then
      local holder = CreateFrame("Frame", nil, body)
      holder:Hide()
      holder:SetPoint("TOPLEFT", 188, -36)
      holder:SetWidth(498)
      local page = enhancer.Settings.Builder.New(holder)
      page.selected, page.onChange = id, refresh
      page.content:SetPoint("TOPLEFT")
      Bars.BuildSettings(page, kind, refresh)
      page:resize(-page.y + 8)
      pages[kind] = page
    end
    return pages[kind]
  end
  choose = function(id)
    selected = id
    if current then current.parent:Hide() end
    current = getPage(id)
    current.selected = id
    current.parent:Show()
    heading:SetText(buttons[id].caption)
    refresh()
  end
  local tabs, y = {}, 0
  local function item(id, label)
    local button = UI.GoldButton(list, label, 158, 25, nil, 11)
    enhancer.Settings.Hint(button, label, id == "general" and L["Manage action locks, dragging, snapping and artwork across your bars."]
      or id == "profiles" and L["Choose a shared design, save your edits or copy the current layout into a new profile."]
      or L["Change visibility, scale and opacity for this bar. Enable action bars first."])
    button:SetPoint("TOPLEFT", 0, -y)
    tabs[#tabs + 1] = { id = id, searchLabel = label }
    button.caption, buttons[id] = label, button
    button:SetScript("OnClick", function() choose(id) end)
    y = y + 28
  end
  item("general", L["General"])
  item("profiles", L["Profiles"])
  for _, id in ipairs(data.ids) do item(id, L["Bar %d"]:format(id)) end
  for _, id in ipairs(data.elements) do item(id, L[data.labels[id]]) end
  list:SetHeight(y)
  enhancer.Settings.WindowSearch(body, tabs, function(id)
    if id == "general" or id == "profiles" or P.Enabled() then return getPage(id) end
  end, choose):SetPoint("TOPRIGHT", -8, -2)
  choose(P.Enabled() and selected or "profiles")
  Bars.UpdateWindow = refresh
  frame.choose = function(id) expanded = true; choose(id) end
  frame:SetScript("OnShow", refresh)
  return frame
end

-- Opens the window on one bar or element, e.g. from a mover click.
function Bars.OpenWindow(id)
  Bars.ToggleWindow(true)
  window.choose(id)
end

function Bars.ToggleWindow(force)
  if not window then window = create()
  elseif window:IsShown() and not force then window:Hide(); return end
  window:Show()
  window:Raise()
end

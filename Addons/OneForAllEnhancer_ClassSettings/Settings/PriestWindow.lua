local _, enhancer = ...
local FLT, P = enhancer.OneForAll, enhancer.Priest
if not (FLT and P and enhancer.Settings and FLT.UI) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL
local function N(s) return s end

local function color(page, key, label)
  local row = page:row(label)
  local swatch = CreateFrame("Button", nil, row)
  swatch:SetSize(48, 20)
  swatch:SetPoint("RIGHT", -12, 0)
  local sample = swatch:CreateTexture(nil, "ARTWORK")
  sample:SetAllPoints()
  page:addRefresher(function() sample:SetColorTexture(unpack(Q.Get(key))) end)
  swatch:SetScript("OnClick", function()
    local picker = ColorPickerFrame
    if not (picker and picker.SetupColorPickerAndShow) then return end
    local old = Q.Get(key)
    picker:SetupColorPickerAndShow({
      r = old[1], g = old[2], b = old[3],
      swatchFunc = function() P.Set(key, {picker:GetColorRGB()}) end,
      cancelFunc = function() P.Set(key, old) end,
    })
  end)
end

local function build(page, id)
  local function option(key, label, tip)
    page:checkbox(label, nil, 0, function() return Q.Get(key) end, function(value) P.Set(key, value) end, tip)
  end
  local function slider(key, label, low, high)
    local row = page:row(label)
    local widget = page:slider(row, low, high, function() return Q.Get(key) end,
      function(value) P.Set(key, value) end)
    row.title:SetPoint("RIGHT", widget, "LEFT", -10, 0)
    row.title:SetJustifyH("LEFT")
  end
  local function when(test, rows)
    local finish = page:collapsible(test)
    rows()
    finish()
  end
  local function plates() return Q.Get("priestPlates") end
  local function target() return Q.Get("priestTarget") end
  local function icons()
    return plates() and Q.Get("priestIcon") or target() and Q.Get("priestTargetIcon")
  end
  local function sizing(prefix)
    slider(prefix.."Size", N"Icon size", 12, 64)
    slider(prefix.."X", N"Horizontal offset", -100, 100)
    slider(prefix.."Y", N"Vertical offset", -100, 100)
  end
  if id == 1 then
    slider("priestMargin", N"Safety margin (%)", 0, 50)
    option("priestCombat", N"Only in combat")
    option("priestForm", N"Require active Shadowform")
    option("priestInstances", N"Hide in dungeons and raids")
    option("priestWeaving", N"Assume five Shadow Weaving stacks", N"Adds 10% to the estimate even if stacks are missing.")
  elseif id == 2 or id == 3 then
    local isTarget = id == 3
    local enabled = isTarget and target or plates
    local prefix = isTarget and "priestTarget" or "priest"
    option(isTarget and "priestTarget" or "priestPlates", isTarget and N"Target frame" or N"Enemy nameplates")
    when(enabled, function()
      option(prefix.."Zone", N"Execute zone")
      option(prefix.."Line", N"Execute threshold line")
      if isTarget then option("priestTargetIcon", N"Kill indicator")
      else option("priestHighlight", N"Highlight lethal nameplates") end
    end)
    if isTarget then
      when(function() return target() and Q.Get("priestTargetIcon") end, function() sizing(prefix) end)
    else
      when(function() return plates() and Q.Get("priestHighlight") end, function()
        slider("priestThickness", N"Highlight thickness", 1, 6)
      end)
    end
  elseif id == 4 then
    when(plates, function() option("priestIcon", N"Nameplate kill indicator") end)
    when(function() return plates() and Q.Get("priestIcon") end, function() sizing("priest") end)
    when(icons, function()
      option("priestGlow", N"Icon glow")
      option("priestHideCooldown", N"Hide icon during cooldown")
    end)
    when(function() return icons() and not Q.Get("priestHideCooldown") end, function()
      option("priestCooldown", N"Show cooldown sweep")
    end)
    when(function() return icons() and Q.Get("priestGlow") end, function()
      option("priestPulse", N"Pulse glow")
      slider("priestIntensity", N"Glow intensity (%)", 0, 100)
    end)
    when(function() return icons() and Q.Get("priestGlow") and Q.Get("priestPulse") end, function()
      slider("priestPulseSpeed", N"Pulse time (0.1 s)", 2, 20)
    end)
  elseif id == 5 then
    option("priestCrit", N"Critical hit zone")
    when(function() return Q.Get("priestCrit") end, function()
      slider("priestCritAlpha", N"Critical zone opacity (%)", 0, 100)
    end)
    when(icons, function() option("priestCritIcon", N"Show icon for critical-only kills") end)
    option("priestDemise", N"Early Demise marker at 20%")
  else
    when(function() return plates() and Q.Get("priestZone") or target() and Q.Get("priestTargetZone") end, function()
      slider("priestZoneAlpha", N"Execute zone opacity (%)", 0, 100)
      color(page, "priestZoneColor", N"Execute color")
    end)
    when(function() return plates() and Q.Get("priestLine") or target() and Q.Get("priestTargetLine") end, function()
      slider("priestLineWidth", N"Threshold thickness", 1, 6)
      color(page, "priestLineColor", N"Threshold color")
    end)
    when(function() return icons() and Q.Get("priestGlow") or plates() and Q.Get("priestHighlight") end, function()
      color(page, "priestGlowColor", N"Glow color")
    end)
    when(function() return Q.Get("priestCrit") or icons() and Q.Get("priestCritIcon") end, function()
      color(page, "priestCritColor", N"Critical hit color")
    end)
    page:opacity("priestOpacity", true)
  end
end

local window
local function create()
  local f = CreateFrame("Frame", "OFAEnhancerPriestSettings", UIParent)
  f:SetSize(808, 566)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  enhancer.WindowBackground(f, "priestOpacity")
  table.insert(UISpecialFrames, f:GetName())
  UI.CloseButton(f, function() f:Hide() end):SetPoint("TOPRIGHT", -8, -8)
  local title = FLT.NewFS(f, nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 18, -16)
  title:SetText(L["Shadow Word: Death execute"])
  local top = CreateFrame("Frame", nil, f)
  top:SetWidth(570)
  top:SetPoint("TOPLEFT", 200, -50)
  local preview = P.Preview(top)
  local scroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate"))
  scroll:SetPoint("TOPLEFT", 200, -196)
  scroll:SetPoint("BOTTOMRIGHT", -38, 16)
  UI.PlaceScrollBar(scroll)
  UI.WheelStep(scroll, 36)
  local pages, buttons, selected = {}, {}, 1
  function P.RefreshWindow()
    if not f:IsShown() then return end
    local page = pages[selected]
    for _, refresh in ipairs(page.refreshers) do refresh() end
    if page.refreshLayout then page.refreshLayout() end
    preview(selected == 3 or (selected ~= 2 and not Q.Get("priestPlates") and Q.Get("priestTarget")))
  end
  local function choose(id)
    if pages[selected] then pages[selected].parent:Hide() end
    selected = id
    if not pages[id] then
      local holder = CreateFrame("Frame", nil, scroll)
      holder:SetWidth(570)
      local page = enhancer.Settings.Builder.New(holder)
      page.content:SetPoint("TOPLEFT")
      build(page, id)
      page:resize(-page.y + 8)
      pages[id] = page
    end
    scroll:SetScrollChild(pages[id].parent)
    pages[id].parent:Show()
    scroll:SetVerticalScroll(0)
    for i, button in ipairs(buttons) do button:SetAlpha(i == id and 1 or .65) end
    P.RefreshWindow()
  end
  for i, label in ipairs({N"General", N"Nameplates", N"Target frame", N"Kill indicator", N"Critical hits", N"Appearance"}) do
    local b = UI.GoldButton(f, L[label], 176, 26, nil, 11)
    b:SetPoint("TOPLEFT", 14, -52 - 30 * (i - 1))
    b:SetScript("OnClick", function() choose(i) end)
    buttons[i] = b
  end
  choose(1)
  f:SetScript("OnShow", P.RefreshWindow)
  return f
end

function P.Close()
  if window then window:Hide() end
end

function P.Toggle(force)
  if not Q.Get("priestExecute") then return end
  if window and window:IsShown() and not force then return P.Close() end
  window = window or create()
  window:Show()
  window:Raise()
end

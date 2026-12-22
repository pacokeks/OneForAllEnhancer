local _, enhancer = ...
local FLT, P = enhancer.OneForAll, enhancer.Priest
if not (FLT and P and enhancer.Settings and FLT.UI) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL
local function N(s) return s end

local function color(page, key, label, tip)
  local row = page:row(label, nil, nil, tip)
  local swatch = CreateFrame("Button", nil, row)
  page:shareHelp(row, swatch)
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
  local function slider(key, label, low, high, tip)
    local row = page:row(label, nil, nil, tip)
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
    slider(prefix.."Size", N"Icon size", 12, 64, N"Resizes the icon and its glow together on this display only.")
    slider(prefix.."X", N"Horizontal offset", -100, 100, N"Zero places the icon at the right edge of the bar. Negative values move it left.")
    slider(prefix.."Y", N"Vertical offset", -100, 100, N"Positive values move the icon up, negative values move it down.")
  end
  if id == 1 then
    slider("priestMargin", N"Safety margin (%)", 0, 50, N"A margin of 10 lowers both damage estimates by 10%. Increase it if enemies often survive.")
    option("priestCombat", N"Only in combat", N"Hide all execute markers while you are out of combat.")
    option("priestForm", N"Require active Shadowform", N"Hide the markers outside Shadowform. Without this restriction, critical damage is estimated at 150% outside the form and 200% in it.")
    option("priestInstances", N"Hide in dungeons and raids", N"Hide markers on both displays inside dungeon and raid instances.")
    option("priestWeaving", N"Assume five Shadow Weaving stacks", N"Adds 10% to the estimate even if stacks are missing.")
  elseif id == 2 or id == 3 then
    local isTarget = id == 3
    local enabled = isTarget and target or plates
    local prefix = isTarget and "priestTarget" or "priest"
    option(isTarget and "priestTarget" or "priestPlates", isTarget and N"Target frame" or N"Enemy nameplates", isTarget and N"Show markers on your current enemy’s health bar, independently of nameplates." or N"Enable enemy nameplates in WoW to see markers above enemies. Configure their icons under Kill indicator.")
    when(enabled, function()
      option(prefix.."Zone", N"Execute zone", N"Shades the health range where a normal hit is estimated to kill.")
      option(prefix.."Line", N"Execute threshold line", N"Marks the upper edge of the normal hit range, even when shading is off.")
      if isTarget then option("priestTargetIcon", N"Kill indicator", N"Shows the spell icon when a normal hit should kill. Critical-only kills have a separate switch.")
      else option("priestHighlight", N"Highlight lethal nameplates", N"Outlines the bar within normal hit range, even while the icon is hidden on cooldown.") end
    end)
    if isTarget then
      when(function() return target() and Q.Get("priestTargetIcon") end, function() sizing(prefix) end)
    else
      when(function() return plates() and Q.Get("priestHighlight") end, function()
        slider("priestThickness", N"Highlight thickness", 1, 6, N"Adjusts the nameplate outline. Its color follows the glow color.")
      end)
    end
  elseif id == 4 then
    when(plates, function() option("priestIcon", N"Nameplate kill indicator", N"Shows the spell icon when a normal hit should kill. Critical-only kills have a separate switch.") end)
    when(function() return plates() and Q.Get("priestIcon") end, function() sizing("priest") end)
    when(icons, function()
      option("priestGlow", N"Icon glow", N"Adds a glow to both displays’ icons. Critical-only icons use the critical hit color.")
      option("priestHideCooldown", N"Hide icon during cooldown", N"Hides only the icon while the spell recharges. Turn this off to use the cooldown sweep.")
    end)
    when(function() return icons() and not Q.Get("priestHideCooldown") end, function()
      option("priestCooldown", N"Show cooldown sweep", N"Keeps the icon visible and shows the remaining cooldown over it.")
    end)
    when(function() return icons() and Q.Get("priestGlow") end, function()
      option("priestPulse", N"Pulse glow", N"Alternates between 35% and 100% of the selected intensity.")
      slider("priestIntensity", N"Glow intensity (%)", 0, 100, N"Sets peak brightness. At zero the icon stays visible without a glow.")
    end)
    when(function() return icons() and Q.Get("priestGlow") and Q.Get("priestPulse") end, function()
      slider("priestPulseSpeed", N"Pulse time (0.1 s)", 2, 20, N"At 10 the glow takes one second to brighten. Lower values pulse faster.")
    end)
  elseif id == 5 then
    option("priestCrit", N"Critical hit zone", N"Shows the extra health range where only a critical hit should kill. This does not predict a critical hit.")
    when(function() return Q.Get("priestCrit") end, function()
      slider("priestCritAlpha", N"Critical zone opacity (%)", 0, 100, N"Zero hides the extra band without changing the critical-only icon.")
    end)
    when(icons, function() option("priestCritIcon", N"Show icon for critical-only kills", N"Adds a tinted icon above the normal threshold even if the critical zone is off.") end)
    option("priestDemise", N"Early Demise marker at 20%", N"Marks 20% of maximum health. The safety margin never moves this line.")
  else
    when(function() return plates() and Q.Get("priestZone") or target() and Q.Get("priestTargetZone") end, function()
      slider("priestZoneAlpha", N"Execute zone opacity (%)", 0, 100, N"Zero hides the normal hit shading but leaves the threshold line unchanged.")
      color(page, "priestZoneColor", N"Execute color", N"Click the swatch to change normal hit shading on both displays.")
    end)
    when(function() return plates() and Q.Get("priestLine") or target() and Q.Get("priestTargetLine") end, function()
      slider("priestLineWidth", N"Threshold thickness", 1, 6, N"Changes the normal hit line on both displays, leaving the 20% marker unchanged.")
      color(page, "priestLineColor", N"Threshold color", N"Click to change the normal hit line on both displays.")
    end)
    when(function() return icons() and Q.Get("priestGlow") or plates() and Q.Get("priestHighlight") end, function()
      color(page, "priestGlowColor", N"Glow color", N"Click to change the normal icon glow and the lethal nameplate outline together.")
    end)
    when(function() return Q.Get("priestCrit") or icons() and Q.Get("priestCritIcon") end, function()
      color(page, "priestCritColor", N"Critical hit color", N"Click to change the critical zone, critical-only icon and its glow together.")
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
  local function getPage(id)
    if not pages[id] then
      local holder = CreateFrame("Frame", nil, scroll)
      holder:Hide()
      holder:SetWidth(570)
      local page = enhancer.Settings.Builder.New(holder)
      page.content:SetPoint("TOPLEFT")
      build(page, id)
      page:resize(-page.y + 8)
      pages[id] = page
    end
    return pages[id]
  end
  local function choose(id)
    if pages[selected] then pages[selected].parent:Hide() end
    selected = id
    getPage(id)
    scroll:SetScrollChild(pages[id].parent)
    pages[id].parent:Show()
    scroll:SetVerticalScroll(0)
    for i, button in ipairs(buttons) do button:SetAlpha(i == id and 1 or .65) end
    P.RefreshWindow()
  end
  local hints = {
    L["Set the safety margin and choose when execute markers are shown."],
    L["Choose which health markers and borders appear above enemies. The spell icon has its own tab."],
    L["Configure markers and icon position for the target frame independently of nameplates."],
    L["Enable nameplates or the target icon first. Adjust nameplate icons, glow and cooldown behavior here."],
    L["Set up the extra range for critical hits and the fixed 20% marker separately."],
    L["Enable a marker first to reveal its color and thickness or opacity controls."],
  }
  for i, label in ipairs({N"General", N"Nameplates", N"Target frame", N"Kill indicator", N"Critical hits", N"Appearance"}) do
    local b = UI.GoldButton(f, L[label], 176, 26, nil, 11)
    enhancer.Settings.Hint(b, L[label], hints[i])
    b:SetPoint("TOPLEFT", 14, -52 - 30 * (i - 1))
    b:SetScript("OnClick", function() choose(i) end)
    b.searchLabel = label
    buttons[i] = b
  end
  enhancer.Settings.WindowSearch(f, buttons, getPage, choose, scroll):SetPoint("TOPRIGHT", -52, -12)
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

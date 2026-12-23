-- PvP alert frames: warning text, flag countdown and the alert rows.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local PvP = enhancer.PvPFlagAlerts
if not (PvP and FLT.NewFS and FLT.QoL.Set and UIParent and C_Timer.NewTimer and GetTime) then return end

local Q, L = FLT.QoL, FLT.L
local View = {}
enhancer.PvPFlagAlertsView = View
local root, badge, banner, fill, flash, flashTimer, previewTimer, moving
local status, remaining, quiet, infoText
local dismissed -- badge hidden by right-click until the timer restarts or the status changes
local group = {}
local cards = {}
local width, height, spacing = 320, 45, 50
local colors = {
  on = {1, .30, .22}, ffa = {.82, .48, 1}, off = {.32, .86, .48},
  territory = {1, .70, .29}, expiry = {.36, .86, .54}, nearby = {1, .68, .34},
  targeted = {1, .30, .22}, guard = {1, .70, .29}, group = {1, .70, .29},
}
local kits = SOUNDKIT or {}
local urgentSound = kits.RAID_WARNING or 8959
local clearSound = kits.READY_CHECK or 8960
local noticeSound = kits.ALARM_CLOCK_WARNING_3 or kits.ALARM_CLOCK_WARNING_2 or clearSound
local sounds = {
  on = urgentSound, ffa = urgentSound, off = clearSound, territory = kits.RAID_BOSS_EMOTE_WARNING or noticeSound,
  expiry = noticeSound, nearby = noticeSound, targeted = urgentSound, guard = noticeSound, group = noticeSound,
}

local function anchor()
  local pos = Q.Get("pvpFlagPosition")
  return pos[1], pos[2]
end

local function clickAnchor()
  local x, y = root:GetCenter(), root:GetTop()
  if x and y then return x - UIParent:GetCenter(), y - UIParent:GetTop() end
  return anchor()
end

local function skin(frame)
  if enhancer.NativeSkin then
    enhancer.NativeSkin.alertBackdrop(frame) -- the Native UI skin's tooltip box
  else
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame:SetBackdropColor(.06, .06, .08, .96)
    frame:SetBackdropBorderColor(.85, .64, .24, 1)
  end
end

local function textLine(frame, font, y)
  local label = FLT.NewFS(frame, nil, "OVERLAY", font)
  label:SetPoint("TOPLEFT", 10, y)
  label:SetPoint("TOPRIGHT", -10, y)
  return label
end

local function panel(frameWidth, frameHeight, kind)
  local frame = CreateFrame(kind or "Frame", nil, root, "BackdropTemplate")
  frame:SetSize(frameWidth, frameHeight)
  skin(frame)
  frame:Hide()
  return frame
end

local function tooltip(self)
  GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
  GameTooltip:AddLine(PvP.StatusText(status, remaining))
  if #group > 0 then
    GameTooltip:AddLine(L["Flagged group members"])
    GameTooltip:AddLine(table.concat(group, ", "), 1, 1, 1, true)
  end
  GameTooltip:AddLine(L["Drag to move, right-click to hide"], .6, .6, .6)
  GameTooltip:Show()
end

local drawBadge

local function hide(frame)
  if frame.timer then frame.timer:Cancel(); frame.timer = nil end
  frame:Hide()
end

-- The status badge and the banner share one slot; both drag the whole alert stack and hide on right-click.
local function handle(frame, onRightClick)
  frame:SetScript("OnEnter", tooltip)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
  frame:RegisterForDrag("LeftButton")
  frame:RegisterForClicks("RightButtonUp")
  frame:SetScript("OnClick", function(_, button) if button == "RightButton" then onRightClick() end end)
  frame:SetScript("OnDragStart", function() root:StartMoving() end)
  frame:SetScript("OnDragStop", function()
    root:StopMovingOrSizing()
    local x = root:GetCenter() - UIParent:GetCenter()
    local y = root:GetTop() - UIParent:GetTop()
    Q.Set("pvpFlagPosition", {math.floor(x + .5), math.floor(y + .5)})
    root:ClearAllPoints()
    root:SetPoint("TOP", UIParent, "TOP", anchor())
    View.RefreshClicks()
  end)
end

local function build()
  if root then return end
  root = CreateFrame("Frame", nil, UIParent)
  root:SetSize(width, 45 + 3 * spacing)
  root:SetPoint("TOP", UIParent, "TOP", anchor())
  root:SetFrameStrata("HIGH")
  root:SetClampedToScreen(true)
  root:SetMovable(true)
  badge = panel(205, 26, "Button")
  badge:SetPoint("TOP", root, "TOP")
  badge.title = textLine(badge, "GameFontHighlightSmall", -5)
  fill = CreateFrame("StatusBar", nil, badge)
  fill:SetPoint("BOTTOMLEFT", 2, 2)
  fill:SetPoint("BOTTOMRIGHT", -2, 2)
  fill:SetHeight(3)
  fill:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  fill:SetMinMaxValues(0, 300)
  handle(badge, function() dismissed = true; badge:Hide() end)

  banner = panel(260, 40, "Button")
  banner:SetPoint("TOP", root, "TOP")
  banner.title = textLine(banner, "GameFontNormal", -5)
  banner.detail = textLine(banner, "GameFontHighlightSmall", -22)
  handle(banner, function() hide(banner); drawBadge() end)
  for i = 1, 3 do
    local card = panel(width, height)
    card.offset = -45 - (i - 1) * spacing
    card:SetPoint("TOP", root, "TOP", 0, card.offset)
    card.title = textLine(card, "GameFontNormal", -5)
    card.title:SetPoint("TOPRIGHT", -32, -5)
    card.detail = textLine(card, "GameFontHighlightSmall", -23)
    local close = CreateFrame("Button", nil, card, "UIPanelCloseButtonNoScripts")
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT")
    close:SetScript("OnClick", function() View.HideCard(i) end)
    cards[i] = card
  end
end

function View.HideCard(index)
  local card = cards[index]
  card.unit, card.guid = nil, nil
  hide(card)
  if PvP.SetClick then PvP.SetClick(index) end
end

local function draw(frame, kind, title, detail, duration, expire)
  if frame.timer then frame.timer:Cancel() end
  frame.title:SetText(title)
  frame.detail:SetText(detail or "")
  local r, g, b = unpack(colors[kind])
  frame:SetBackdropBorderColor(r, g, b, 1)
  frame:Show()
  frame.timer = C_Timer.NewTimer(duration, expire)
end

local function flashScreen(kind)
  if not flash then
    flash = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    flash:SetAllPoints()
    flash:SetFrameStrata("HIGH")
    flash:SetBackdrop({edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 7})
  end
  local r, g, b = unpack(colors[kind])
  flash:SetBackdropBorderColor(r, g, b, 1)
  flash:Show()
  if flashTimer then flashTimer:Cancel() end
  flashTimer = C_Timer.NewTimer(.32, function() flash:Hide(); flashTimer = nil end)
end

local function output(kind, title, detail, preview)
  local severe = kind == "on" or kind == "ffa" or kind == "targeted"
  local channel = Q.Get("pvpFlagSound")
  if PlaySound and (channel == "Master" or channel == "SFX") then pcall(PlaySound, sounds[kind], channel) end
  if severe and Q.Get("pvpFlagFlash") then flashScreen(kind) end
  if preview then return end
  if severe and Q.Get("pvpFlagTaskbar") and FlashClientIcon then pcall(FlashClientIcon) end
  if Q.Get("pvpFlagChat") and (severe or kind == "off" or kind == "territory" or kind == "group") then
    local message = detail and (title .. " — " .. detail) or title
    if FLT.Msg then FLT.Msg(message) else print(message) end
  end
end

local function show(kind, title, detail, unit, guid, preview)
  build()
  if kind == "on" or kind == "ffa" or kind == "off" or kind == "territory" then
    dismissed = nil
    draw(banner, kind, title, detail, 5, function() hide(banner); drawBadge() end)
    drawBadge()
  else
    local index = 1
    for i, card in ipairs(cards) do
      if not card:IsShown() then index = i; break end
      if card.shownAt < cards[index].shownAt then index = i end
    end
    local card = cards[index]
    card.unit, card.guid, card.shownAt = unit, guid, GetTime()
    draw(card, kind, title, detail, 6, function() View.HideCard(index) end)
    if PvP.SetClick then
      local x, y = clickAnchor()
      PvP.SetClick(index, not moving and unit or nil, guid, x, y + card.offset, width - 46, height)
    end
  end
  output(kind, title, detail, preview)
end
PvP.Show = show

function View.RefreshClicks()
  if not (PvP.SetClick and root) then return end
  local x, y = clickAnchor()
  for i, card in ipairs(cards) do
    PvP.SetClick(i, not moving and card.unit or nil, card.guid, x, y + card.offset, width - 46, height)
  end
end

function PvP.InvalidateUnit(unit)
  for i, card in ipairs(cards) do
    if card.unit == unit then
      card.unit, card.guid = nil, nil
      if PvP.SetClick then PvP.SetClick(i) end
    end
  end
end

function drawBadge()
  if (banner and banner:IsShown()) or not (moving or previewTimer
    or (status and status ~= "off" and not quiet and not dismissed and Q.Get("pvpFlagBadge"))) then
    if badge then badge:Hide() end
    return
  end
  build()
  if moving then
    badge.title:SetText(L["Drag to move PvP alerts"])
    fill:Hide()
  else
    local left = previewTimer and 120 or remaining
    badge.title:SetText(PvP.StatusText(previewTimer and "on" or status, left))
    fill:SetShown(left ~= nil)
    if left then
      local progress = math.min(left / 300, 1)
      fill:SetValue(left)
      fill:SetStatusBarColor(.28 + .67 * progress, .83 - .57 * progress, .28)
    end
  end
  badge:Show()
end

function PvP.UpdateStatus(current, seconds, names, silent)
  if current ~= status or (seconds and (not remaining or seconds > remaining)) then dismissed = nil end
  status, remaining, group, quiet = current, seconds, names, silent
  drawBadge()
  local currentText = PvP.InfoText()
  if infoText and currentText ~= infoText and FLT.InfoBar and FLT.InfoBar.Refresh then
    FLT.InfoBar.Refresh("enhancerPvPFlag")
  end
  infoText = currentText
end

function PvP.Clear()
  if moving and root then root:StopMovingOrSizing() end
  moving, dismissed = nil, nil
  if badge then badge:Hide(); hide(banner) end
  for i in ipairs(cards) do View.HideCard(i) end
  if PvP.ClearClicks then PvP.ClearClicks() end
  if previewTimer then previewTimer:Cancel(); previewTimer = nil end
  if flashTimer then flashTimer:Cancel(); flashTimer = nil end
  if flash then flash:Hide() end
end

function PvP.Preview()
  if not Q.Get("pvpFlagAlerts") then return end
  show("on", L["Preview: PvP is on"], nil, nil, nil, true)
  show("expiry", L["Preview: PvP countdown"], L["PvP flag expires in %d s"]:format(10), nil, nil, true)
  if previewTimer then previewTimer:Cancel() end
  previewTimer = C_Timer.NewTimer(5, function() previewTimer = nil; drawBadge() end)
  drawBadge()
end

function PvP.ToggleMove()
  if not Q.Get("pvpFlagAlerts") then return end
  moving = not moving
  if not moving and root then root:StopMovingOrSizing() end
  drawBadge()
  View.RefreshClicks()
  if moving then PvP.Preview() end
end

function PvP.IsMoving()
  return moving
end

local IB = FLT.InfoBar
if IB and IB.ELEMENTS and IB.ORDER then
  IB.ELEMENTS.enhancerPvPFlag = {
    key = "enhancerPvPFlag", label = "PvP Flag Alerts", icon = "Interface\\Icons\\Ability_DualWield",
    text = PvP.InfoText,
    tip = function(tip)
      tip:AddLine(PvP.InfoText())
      if #group > 0 then
        tip:AddLine(L["Flagged group members"])
        tip:AddLine(table.concat(group, ", "), 1, 1, 1, true)
      end
    end,
    click = function()
      enhancer.OpenPage("enhancer")
    end,
  }
  IB.ORDER[#IB.ORDER + 1] = "enhancerPvPFlag"
end

PvP.Start()

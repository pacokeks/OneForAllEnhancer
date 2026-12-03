local _, enhancer = ...
local FLT = enhancer.OneForAll
local view = enhancer.RareAlertView
if not (FLT and view) then return end

-- The world map popup of a rare, chest or event, like RareScanner's: last seen, killed or opened, loot and
-- the click hint. Unlike a GameTooltip it can be hovered (RareScanner: LibQTip with an auto-hide delay), so
-- its items show their own tooltip and can be linked.
local L = FLT.L
local ICON, ROW, MAX_ICONS, PADDING = 20, 10, 20, 8
local LEAVE_DELAY, POPUP_DELAY = 1, 0.2 -- seconds after leaving the icon / the popup
local Tip = {}
enhancer.RareMapTooltip = Tip
local frame, owner, entered, hideAt
local lines, icons = {}, {}

local function ago(stamp) return SecondsToTime(math.max(1, time() - stamp)) end

local function build()
  frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
  frame:Hide()
  frame:SetFrameStrata("FULLSCREEN_DIALOG") -- above the map, below the item tooltips (TOOLTIP)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  if frame.SetBackdrop then
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    frame:SetBackdropColor(0.06, 0.06, 0.08, 0.96)
    frame:SetBackdropBorderColor(0.85, 0.64, 0.24, 1)
  end
  -- polled, because the item icons on the popup would trigger its OnLeave
  frame:SetScript("OnUpdate", function()
    if (owner and owner:IsMouseOver()) or frame:IsMouseOver() then
      entered = entered or frame:IsMouseOver()
      hideAt = nil
    else
      hideAt = hideAt or GetTime() + (entered and POPUP_DELAY or LEAVE_DELAY)
      if GetTime() >= hideAt then Tip.Hide() end
    end
  end)
end

function Tip.Show(pin, entry, label)
  if not frame then build() end
  owner, entered, hideAt = pin, false, nil
  for _, line in ipairs(lines) do line:Hide() end
  for _, icon in ipairs(icons) do icon:Hide() end
  local y, width, count = -PADDING, 0, 0
  local function add(text, font, r, g, b)
    count = count + 1
    local line = lines[count] or FLT.NewFS(frame, nil, "OVERLAY", font)
    lines[count] = line
    line:SetFontObject(font)
    line:SetText(text)
    line:SetTextColor(r, g, b)
    line:ClearAllPoints()
    line:SetPoint("TOPLEFT", PADDING, y)
    line:Show()
    y = y - 16
    width = math.max(width, line:GetStringWidth())
  end
  add(entry.name, "GameFontNormal", 1, 0.82, 0)
  add(label, "GameFontHighlightSmall", 1, 1, 1)
  if entry.id and entry.kind ~= "event" then
    local history = enhancer.RareHistory and enhancer.RareHistory(entry.kind, entry.id)
    if history and history.seen then
      add(L["Seen %s ago"]:format(ago(history.seen)), "GameFontHighlightSmall", 1, 0.5, 0)
    else
      add(L["You haven't seen it yet"], "GameFontHighlightSmall", 1, 0, 0)
    end
    if history and history.done then
      add((entry.kind == "npc" and L["Killed %s ago"] or L["Opened %s ago"]):format(ago(history.done)),
        "GameFontHighlightSmall", 1, 0.82, 0)
    end
    local shown = 0
    for _, item in ipairs(enhancer.RareLootFor and enhancer.RareLootFor(entry.kind, entry.id) or {}) do
      local texture = shown < MAX_ICONS and view.ItemIcon(item[1])
      if texture then
        shown = shown + 1
        local icon = icons[shown] or view.ItemButton(frame, ICON)
        icons[shown] = icon
        icon.itemID = item[1]
        icon.texture:SetTexture(texture)
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", PADDING + ((shown - 1) % ROW) * (ICON + 2), y - 2 - math.floor((shown - 1) / ROW) * (ICON + 2))
        icon:Show()
      end
    end
    if shown > 0 then
      y = y - 4 - math.ceil(shown / ROW) * (ICON + 2)
      width = math.max(width, math.min(shown, ROW) * (ICON + 2))
    end
  end
  if entry.overlay then add(L["Left-click: show every spawn spot"], "GameFontDisableSmall", 0.6, 0.6, 0.6) end
  frame:SetSize(width + 2 * PADDING, -y + PADDING)
  frame:ClearAllPoints()
  frame:SetPoint("BOTTOMLEFT", pin, "TOPRIGHT", 0, 0)
  frame:Show()
end

function Tip.Hide()
  owner = nil
  if frame then frame:Hide() end
end

function Tip.IsShown()
  return frame ~= nil and frame:IsShown() and true or false
end

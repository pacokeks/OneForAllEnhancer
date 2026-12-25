local _, enhancer = ...
local FLT = enhancer.OneForAll
local view = enhancer.RareAlertView
if not (FLT and view) then return end

-- The world map popup of a rare, chest or event: last seen, killed or opened, loot and
-- the click hint. Unlike a GameTooltip it can be hovered (it hides after a short delay), so
-- its items show their own tooltip and can be linked.
local L = FLT.L
local ICON, ROW, MAX_ICONS, PADDING = 20, 10, 20, 8
local LEAVE_DELAY, POPUP_DELAY = 1, 0.2 -- seconds after leaving the icon / the popup
local Tip = {}
enhancer.RareMapTooltip = Tip
local frame, owner, entered, hideAt
local lines, icons = {}, {}
local loot, page, pages, pageLabel

local function showPage(index)
  page = index
  for i, icon in ipairs(icons) do
    local item = loot[(page - 1) * MAX_ICONS + i]
    if item then
      icon.itemID = item[1]
      icon.texture:SetTexture(item.texture)
      icon:Show()
      if GameTooltip and GameTooltip:IsOwned(icon) then GameTooltip:SetItemByID(icon.itemID) end
    else
      icon:Hide()
    end
  end
  if pageLabel then pageLabel:SetText(L["Mouse wheel: loot %d/%d"]:format(page, pages)) end
end

local function ago(stamp) return SecondsToTime(math.max(1, time() - stamp)) end

local function build()
  frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
  frame:Hide()
  frame:SetFrameStrata("FULLSCREEN_DIALOG") -- above the map, below the item tooltips (TOOLTIP)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:EnableMouseWheel(true)
  frame:SetScript("OnMouseWheel", function(_, delta)
    if not pageLabel then return end
    local nextPage = page + (delta < 0 and 1 or -1)
    if nextPage >= 1 and nextPage <= pages then showPage(nextPage) end
  end)
  if frame.SetBackdrop then
    if enhancer.NativeSkin then
      enhancer.NativeSkin.alertBackdrop(frame) -- the Native UI skin's tooltip box
    else
      frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
      frame:SetBackdropColor(0.06, 0.06, 0.08, 0.96)
      frame:SetBackdropBorderColor(0.85, 0.64, 0.24, 1)
    end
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
  loot, pageLabel = nil, nil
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
    local spawn = entry.kind == "npc" and enhancer.RareSpawns and enhancer.RareSpawns.npc[entry.id]
    if spawn and spawn.respawn then
      add(L["Estimated respawn: %d-%d min"]:format(spawn.respawn[1] / 60, spawn.respawn[2] / 60),
        "GameFontHighlightSmall", 1, 0.82, 0)
    elseif spawn and spawn.triggered then
      add(L["Requires a spawn trigger"], "GameFontHighlightSmall", 1, 0.82, 0)
    end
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
    loot = {}
    for _, item in ipairs(enhancer.RareLootFor and enhancer.RareLootFor(entry.kind, entry.id) or {}) do
      item.texture = view.ItemIcon(item[1])
      if item.texture then loot[#loot + 1] = item end
    end
    local shown = math.min(MAX_ICONS, #loot)
    for i = 1, shown do
      local icon = icons[i] or view.ItemButton(frame, ICON)
      icons[i] = icon
      icon:ClearAllPoints()
      icon:SetPoint("TOPLEFT", PADDING + ((i - 1) % ROW) * (ICON + 2), y - 2 - math.floor((i - 1) / ROW) * (ICON + 2))
    end
    if shown > 0 then
      y = y - 4 - math.ceil(shown / ROW) * (ICON + 2)
      width = math.max(width, math.min(shown, ROW) * (ICON + 2))
      pages = math.ceil(#loot / MAX_ICONS)
      if pages > 1 then
        add(L["Mouse wheel: loot %d/%d"]:format(1, pages), "GameFontDisableSmall", 1, 0.82, 0)
        pageLabel = lines[count]
      end
      showPage(1)
      view.SortLoot(loot, function(sorted)
        if sorted == loot then showPage(page) end
      end)
    end
  end
  if entry.overlay then add(L["Left-click: show every spawn spot"], "GameFontDisableSmall", 0.6, 0.6, 0.6) end
  if entry.id then add(L["Ctrl+Alt+Left-click: hide this icon"], "GameFontDisableSmall", 0.6, 0.6, 0.6) end
  frame:SetSize(width + 2 * PADDING, -y + PADDING)
  frame:ClearAllPoints()
  frame:SetPoint("BOTTOMLEFT", pin, "TOPRIGHT", 0, 0)
  frame:Show()
end

function Tip.Hide()
  owner, loot, pageLabel = nil, nil, nil
  if frame then frame:Hide() end
end

function Tip.IsShown()
  return frame ~= nil and frame:IsShown() and true or false
end

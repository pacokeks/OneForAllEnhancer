local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end

-- The alert: sound, raid-warning text, chat line and a secure click-to-target button.
local Q, L = FLT.QoL, FLT.L
local position = "nearbyRareAlertsPos"
local View = {}
enhancer.RareAlertView = View
local button, model, titleText, nameText, hintText, lootBar, warning, waiter, current, displayed, lastSound
local function N(text) return text end
local HEADERS = { npc = N"Rare creature nearby", container = N"Treasure nearby", event = N"Event nearby" }

local function place()
  local offset = Q.Get(position)
  button:ClearAllPoints()
  button:SetPoint("TOP", UIParent, "TOP", offset[1], offset[2])
end

local function build()
  button = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate, BackdropTemplate")
  button:Hide()
  button:SetSize(240, 62)
  button:SetFrameStrata("HIGH")
  button:SetClampedToScreen(true)
  button:SetMovable(true)
  button:RegisterForClicks("AnyUp", "AnyDown")
  button:RegisterForDrag("LeftButton")
  button:SetAttribute("type1", "macro")
  button:SetAttribute("type2", "closeAlert")
  button.closeAlert = function() View.Hide() end
  if enhancer.NativeSkin then
    enhancer.NativeSkin.alertBackdrop(button) -- the Native UI skin's tooltip box
  else
    button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    button:SetBackdropColor(0.06, 0.06, 0.08, 0.96)
    button:SetBackdropBorderColor(0.85, 0.64, 0.24, 1)
  end
  titleText = FLT.NewFS(button, nil, "OVERLAY", "GameFontNormal")
  titleText:SetPoint("TOP", 0, -8)
  nameText = FLT.NewFS(button, nil, "OVERLAY", "GameFontHighlight")
  nameText:SetPoint("TOPLEFT", 24, -24)
  nameText:SetPoint("TOPRIGHT", -24, -24)
  hintText = FLT.NewFS(button, nil, "OVERLAY", "GameFontDisableSmall")
  hintText:SetPoint("BOTTOM", 0, 7)
  local close = CreateFrame("Button", nil, button, "UIPanelCloseButtonNoScripts, SecureHandlerClickTemplate")
  close:SetSize(20, 20)
  close:SetPoint("TOPRIGHT", 0, 0)
  close:SetAttribute("_onclick", "self:GetParent():Hide()")
  button:SetScript("OnHide", function()
    -- A newer alert may already be waiting for combat to end.
    if current == displayed then current = nil end
    displayed = nil
  end)
  model = CreateFrame("PlayerModel", nil, button)
  model:SetSize(120, 120)
  model:SetPoint("BOTTOM", button, "TOP", 0, 2)
  lootBar = CreateFrame("Frame", nil, button)
  lootBar:SetPoint("TOP", button, "BOTTOM", 0, -3)
  button:SetScript("OnDragStart", function(self)
    if not InCombatLockdown() then self:StartMoving() end
  end)
  button:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if InCombatLockdown() then return end
    local x = self:GetCenter() - UIParent:GetCenter()
    Q.Set(position, { math.floor(x + 0.5), math.floor(self:GetTop() - UIParent:GetTop() + 0.5) })
    place()
  end)
end

-- The bar shows the first ten drops in the same order as the map.
local MAX_ITEMS, ICON_SIZE = 10, 20
local icons, lootQuery = {}, 0
local function itemInfo(itemID)
  local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if getInfo then return getInfo(itemID) end
end


-- Item icon: tooltip on hover, Shift-click links it, Ctrl-click previews it. Also used by the map popup.
function View.ItemIcon(itemID)
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant -- WoW Forever: C_Item only
  return instant and select(5, instant(itemID))
end

function View.ItemButton(parent, size)
  local icon = CreateFrame("Button", nil, parent)
  icon:SetSize(size, size)
  icon.texture = icon:CreateTexture(nil, "ARTWORK")
  icon.texture:SetAllPoints()
  icon:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(self.itemID)
    GameTooltip:Show()
  end)
  icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
  icon:SetScript("OnClick", function(self)
    local _, link = itemInfo(self.itemID)
    if link then HandleModifiedItemClick(link) end
  end)
  return icon
end

local function itemIcon(index)
  icons[index] = icons[index] or View.ItemButton(lootBar, ICON_SIZE)
  return icons[index]
end

local function drawLoot(items)
  local count = math.min(MAX_ITEMS, #items)
  for _, icon in ipairs(icons) do icon:Hide() end
  for index = 1, count do
    local entry = items[index]
    local icon = itemIcon(index)
    icon.itemID = entry[1]
    icon.texture:SetTexture(View.ItemIcon(entry[1]))
    icon:ClearAllPoints()
    icon:SetPoint("LEFT", lootBar, "LEFT", (index - 1) * ICON_SIZE, 0)
    icon:Show()
  end
  lootBar:SetSize(math.max(1, count) * ICON_SIZE, ICON_SIZE)
end

-- Sort key per entry, read once: { quality (unknown counts as common), drop chance, name, item ID }.
local function sortKey(entry)
  local name, _, quality, _, _, _, _, _, _, _, _, class, subclass = itemInfo(entry[1])
  if class == 12 then quality = math.huge -- Quest
  elseif class == 0 and subclass == 5 then quality = -1 end -- Food & Drink
  return { quality or 1, entry[2], name or "", entry[1] }
end

-- Higher rank first, then higher chance, name A-Z and item ID.
local function ranksBefore(a, b)
  if a[1] ~= b[1] then return a[1] > b[1] end
  if a[2] ~= b[2] then return a[2] > b[2] end
  if a[3] ~= b[3] then return a[3] < b[3] end
  return a[4] < b[4]
end

local function sortLoaded(items)
  local keys = {}
  for _, entry in ipairs(items) do keys[entry] = sortKey(entry) end
  table.sort(items, function(a, b) return ranksBefore(keys[a], keys[b]) end)
end

function View.SortLoot(items, refresh)
  if not Q.Get("rareSortLoot") then return end
  local waiting = #items
  for _, entry in ipairs(items) do
    Item:CreateFromItemID(entry[1]):ContinueOnItemLoad(function()
      waiting = waiting - 1
      if waiting == 0 then
        sortLoaded(items)
        refresh(items)
      end
    end)
  end
end

local function fillLoot(loot)
  lootQuery = lootQuery + 1
  local query, items = lootQuery, {}
  for _, entry in ipairs(loot or {}) do
    if not (C_Item and C_Item.DoesItemExistByID) or C_Item.DoesItemExistByID(entry[1]) then items[#items + 1] = entry end
  end
  drawLoot(items)
  View.SortLoot(items, function()
    if query ~= lootQuery then return end
    drawLoot(items)
  end)
end

-- Only the secure close click can hide the button during combat.
local function update()
  if InCombatLockdown() then
    if not waiter then
      waiter = CreateFrame("Frame")
      waiter:SetScript("OnEvent", function(self, event)
        self:UnregisterEvent(event)
        update()
      end)
    end
    waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
    return
  end
  if not current then
    if button then button:Hide() end
    return
  end
  if not button then build() end
  local npc = current.kind == "npc"
  titleText:SetText(L[HEADERS[current.kind]])
  nameText:SetText(current.name)
  hintText:SetText(npc and L["Click to target"] or L["Not targetable"])
  button:SetAttribute("macrotext", npc and "/cleartarget\n/targetexact " .. current.target or "")
  -- shortcut: model by creature ID, no display ID table. Add one if models stay empty.
  if npc and current.id and model.SetCreature then
    model:ClearModel()
    model:SetCreature(current.id)
    model:Show()
  else
    model:Hide()
  end
  fillLoot(Q.Get("rareAlertLoot") and current.loot or nil)
  place()
  displayed = current
  button:Show()
end

local function announce(message)
  if not warning then
    warning = CreateFrame("Frame", nil, UIParent, "RaidWarningFrameTemplate")
    warning:UnregisterAllEvents()
    warning:SetPoint("TOP", RaidWarningFrame, "TOP")
  end
  warning:AddMessage(message, ChatTypeInfo.RAID_WARNING, 3)
end

-- kind: "npc", "container" or "event"; sound, messages, button and loot bar each have a switch.
function View.Show(kind, id, name, loot)
  local target = name
  if kind == "npc" then name = enhancer.RareDisplayName(id, name) end
  if Q.Get("rareAlertSound") and (not lastSound or GetTime() - lastSound > 0.9) then
    lastSound = GetTime()
    PlaySound(kind == "npc" and SOUNDKIT.RAID_WARNING or SOUNDKIT.READY_CHECK, "Master")
  end
  if FlashClientIcon then FlashClientIcon() end
  if Q.Get("rareAlertMessages") then
    local message = L["%s found!"]:format(name)
    if RaidWarningFrame then FLT.SafeCall("RareAlerts", announce, message) end
    print("|cffffd200OneForAll Enhancer:|r " .. message)
  end
  current = Q.Get("rareAlertButton") and { kind = kind, id = id, name = name, target = target, loot = loot } or nil
  if current or button then update() end
end

function View.Hide()
  current = nil
  if button then update() end
end

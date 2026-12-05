local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local UI, L = FLT.UI, FLT.L
local function N(s) return s end
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local function buildGroups(wishes, grouped)
  if not next(wishes) then return {} end
  local _, index = FLT.GearIndex()
  local groups, byKey, items, placed = {}, {}, {}, {}
  local function add(key, title, priority, item, source)
    if not grouped then key, title, priority = "all", nil, 1 end
    local group = byKey[key]
    if not group then
      group = {title = title, priority = priority, rows = {}, byID = {}}
      groups[#groups + 1], byKey[key] = group, group
    end
    local id = item.id
    local row = group.byID[id]
    if not row then
      local info = items[id]
      if not info then
        local name, _, quality, _, _, _, _, _, _, icon
        if type(id) == "number" then
          if GetItemInfo then name, _, quality, _, _, _, _, _, _, icon = GetItemInfo(id) end
          if not icon and GetItemInfoInstant then icon = select(5, GetItemInfoInstant(id)) end
        end
        info = {id = id, name = name or item.name or (L["Item"] .. " " .. tostring(id)),
          quality = quality or item.quality or item.q, icon = icon or item.icon, enchant = item.enchant}
        items[id] = info
      end
      row = {item = info, sources = {}}
      group.rows[#group.rows + 1], group.byID[id] = row, row
    end
    if source and not row.sources[source] then
      row.sources[#row.sources + 1], row.sources[source] = source, true
    end
    placed[id] = true
  end
  for _, d in ipairs(FLT.DUNGEONS or {}) do
    if FLT.RaidOpen(d.name) then
      local title = FLT.DungeonName and FLT.DungeonName(d.name) or d.name
      local heading = d.raid and title or (L["Dungeon"] .. ": " .. title)
      local function addLoot(loot, bossName)
        for _, item in ipairs(loot or {}) do
          if wishes[item.id] then
            local source = bossName == "Trash" and L["trash"] or (FLT.Name and FLT.Name(bossName) or bossName)
            local chance = FLT.GetDropChance and FLT.GetDropChance(d.name, bossName, item.id)
            if chance then source = source .. string.format(" (%.3g%%)", chance) end
            if not grouped then source = title .. " - " .. source end
            add(d, heading, 1, item, source)
          end
        end
      end
      for _, b in ipairs(d.bosses or {}) do
        if not FLT.BossForMe or FLT.BossForMe(b) then addLoot(b.loot, b.name) end
      end
      addLoot(d.trashLoot, "Trash")
    end
  end

  for _, o in ipairs(FLT.ENCHANT_OPTIONS or {}) do
    local id = UI.EnchantWishKey(o)
    if wishes[id] and not placed[id] then
      local prof = o.p and L[o.p]
      local source = prof and (prof .. (o.req and (" " .. o.req) or ""))
      add(prof and "professions" or "other", prof and L["Professions"] or L["Other"], prof and 2 or 3,
        {id = id, name = o.n, enchant = o, icon = "Interface\\Icons\\Trade_Engraving"}, source)
    end
  end
  for id, wanted in pairs(wishes) do
    if wanted and not placed[id] then
      local e = index[id]
      if e and e.prof then
        add("professions", L["Professions"], 2, e, e.src)
      else
        add("other", L["Other"], 3, e or {id = id}, e and e.src or L[N"Source unknown"])
      end
    end
  end

  table.sort(groups, function(a, b)
    if a.priority ~= b.priority then return a.priority < b.priority end
    if #a.rows ~= #b.rows then return #a.rows > #b.rows end
    return a.title < b.title
  end)
  for _, group in ipairs(groups) do
    table.sort(group.rows, function(a, b)
      local an, bn = a.item.name:lower(), b.item.name:lower()
      if an ~= bn then return an < bn end
      return tostring(a.item.id) < tostring(b.item.id)
    end)
  end
  return groups
end

local overview, popup
local function createOverview(parent, getWishes, onToggle)
  local f = CreateFrame("Frame", nil, parent)
  f:Hide()
  f:EnableMouse(true)
  f._nativeSkinKeepFrame = true -- lies over the item list: the Native UI skin leaves its background (NativeSkin.lua)
  UI.FramedPanel(f)
  local title = FLT.NewFS(f, nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 14, -14); title:SetPoint("RIGHT", -40, 0)
  title:SetJustifyH("LEFT"); title:SetWordWrap(false); title:SetText(L[N"Wishlist overview"])
  UI.CloseButton(f, function()
    if f:GetParent() == popup then popup:Hide() else f:Hide() end
  end):SetPoint("TOPRIGHT", -10, -10)
  local sf = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate"))
  sf:SetPoint("TOPLEFT", 12, -42); sf:SetPoint("BOTTOMRIGHT", -30, 12)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(350, 1); sf:SetScrollChild(child)
  sf:SetScript("OnSizeChanged", function(_, width) if width > 0 then child:SetWidth(width) end end)
  UI.AutoHideScrollBar(sf)
  local empty = FLT.NewFS(f, nil, "OVERLAY", "GameFontDisable")
  empty:SetPoint("TOP", 0, -57); empty:SetText(L[N"Your wishlist is empty."])
  local rows, headings = {}, {}

  local function makeRow(i)
    local r = CreateFrame("Button", nil, child)
    r:SetHeight(42)
    UI.CardRow(r)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(32, 32); r.icon:SetPoint("LEFT", 6, 0)
    r.star = UI.WishStar(r); r.star:SetPoint("RIGHT", -8, 0)
    r.star.onToggle = onToggle
    r.value = FLT.NewFS(r, nil, "OVERLAY", "GameFontHighlight")
    r.value:SetPoint("RIGHT", r.star, "LEFT", -8, 0); r.value:SetWidth(64); r.value:SetJustifyH("RIGHT")
    r.name = FLT.NewFS(r, nil, "OVERLAY", "GameFontHighlight")
    r.source = FLT.NewFS(r, nil, "OVERLAY", "GameFontHighlightSmall")
    r.name:SetPoint("TOPLEFT", 46, -5); r.source:SetPoint("TOPLEFT", 46, -23)
    for _, text in ipairs({r.name, r.source}) do
      text:SetPoint("RIGHT", r.value, "LEFT", -8, 0); text:SetJustifyH("LEFT"); text:SetWordWrap(false)
    end
    r.source:SetTextColor(FLT.TextC(0.74, 0.72, 0.67))
    r:SetHitRectInsets(0, 34, 0, 0)
    r:SetScript("OnEnter", function(self)
      local item = self.item
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      local enchant = item.enchant
      local id = type(item.id) == "number" and item.id or (enchant and enchant.i)
      if id then GameTooltip:SetHyperlink("item:" .. id)
      elseif enchant and enchant.s and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(enchant.s)
      else GameTooltip:AddLine(item.name) end
      if self.source:GetText() ~= "" then GameTooltip:AddLine(self.source:GetText(), 0.82, 0.8, 0.75, true) end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self, button)
      if type(self.item.id) == "number" and UI.DungeonHelpers.handleDungeonItemClick then
        UI.DungeonHelpers.handleDungeonItemClick(self.item, button)
      end
    end)
    rows[i] = r
    return r
  end

  local function makeHeading(i)
    local h = CreateFrame("Frame", nil, child)
    h:SetHeight(20)
    h.text = FLT.NewFS(h, nil, "OVERLAY", "GameFontNormal")
    h.text:SetPoint("LEFT", 4, 0)
    local line = UI.makeTexture(h, "ARTWORK", 0.72, 0.50, 0.12, 0.45)
    line:SetHeight(1); line:SetPoint("LEFT", h.text, "RIGHT", 8, 0); line:SetPoint("RIGHT", -4, 0)
    headings[i] = h
    return h
  end

  function f:Refresh()
    local grouped = not FLT.QoL or FLT.QoL.Get("wishlistGroupSources")
    local groups = buildGroups(getWishes(), grouped)
    local n, y = 0, -2
    for i, group in ipairs(groups) do
      if group.title then
        local h = headings[i] or makeHeading(i)
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", 0, y); h:SetPoint("RIGHT", -2, 0)
        h.text:SetText(group.title .. " (" .. #group.rows .. ")"); h:Show()
        y = y - 22
      end
      for _, entry in ipairs(group.rows) do
        n = n + 1
        local r = rows[n] or makeRow(n)
        local item, gv = entry.item, FLT.GearValue
        r.item = item
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, y); r:SetPoint("RIGHT", -2, 0); r:Show()
        r.icon:SetTexture(item.icon or UNKNOWN_ICON)
        r.name:SetText(item.name)
        local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[item.quality]
        r.name:SetTextColor(FLT.TextC(color and color.r or 0.92, color and color.g or 0.90, color and color.b or 0.84))
        r.source:SetText(table.concat(entry.sources, " " .. (FLT.DOT or "·") .. " "))
        r.star:SetKey(item.id)
        local value = ""
        if gv and type(item.id) == "number" then
          local kind, pct = gv.Change(item.id)
          if (kind == "up" or kind == "new") and pct then value = "|cff40ff40+" .. gv.Pct(pct) .. "%|r"
          elseif kind == "new" then value = "|cff40ff40" .. L["new"] .. "|r"
          elseif kind == "down" and pct then value = "|cffff5050-" .. gv.Pct(pct) .. "%|r"
          elseif kind == "worn" then value = L["worn"]
          elseif kind == "same" then value = "=" end
        end
        r.value:SetText(value)
        y = y - 46
      end
      y = y - 3
    end
    for i = n + 1, #rows do rows[i]:Hide() end
    for i = grouped and (#groups + 1) or 1, #headings do headings[i]:Hide() end
    child:SetHeight(math.max(1, -y))
    sf:SetVerticalScroll(math.min(sf:GetVerticalScroll(), sf:GetVerticalScrollRange()))
    empty:SetShown(n == 0)
  end
  for _, event in ipairs({"GET_ITEM_INFO_RECEIVED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_TALENT_UPDATE", "PLAYER_LEVEL_UP"}) do
    f:RegisterEvent(event)
  end
  f:SetScript("OnEvent", function(_, event, id, success)
    if event ~= "GET_ITEM_INFO_RECEIVED" or (success and getWishes()[id]) then UI.RefreshWishlistOverview() end
  end)
  f:SetScript("OnShow", f.Refresh)
  return f
end

local pending
function UI.RefreshWishlistOverview()
  if pending or not (overview and overview:IsVisible()) then return end
  pending = true
  C_Timer.After(0, function()
    pending = nil
    if overview:IsVisible() then overview:Refresh() end
  end)
end

function UI.HideInlineWishlistOverview()
  if overview and overview:GetParent() ~= popup then overview:Hide() end
end

function UI.OpenWishlistOverview(parent, getWishes, onToggle)
  GameTooltip:Hide()
  overview = overview or createOverview(parent, getWishes, onToggle)
  overview:Hide(); overview:ClearAllPoints()
  if FLT.QoL and FLT.QoL.Get("wishlistPopout") then
    if not popup then
      popup = CreateFrame("Frame", "OneForAllWishlistOverview", UIParent)
      popup:SetSize(510, 480); popup:SetPoint("CENTER")
      popup:SetFrameStrata("DIALOG"); popup:SetToplevel(true); popup:SetClampedToScreen(true)
      popup:SetMovable(true); popup:EnableMouse(true)
      local drag = CreateFrame("Frame", nil, overview)
      drag:SetPoint("TOPLEFT"); drag:SetPoint("TOPRIGHT", -40, 0); drag:SetHeight(40)
      drag:EnableMouse(true); drag:RegisterForDrag("LeftButton")
      drag:SetScript("OnDragStart", function() popup:StartMoving() end)
      drag:SetScript("OnDragStop", function() popup:StopMovingOrSizing() end)
      overview.drag = drag
      if UISpecialFrames then table.insert(UISpecialFrames, "OneForAllWishlistOverview") end
    end
    overview:SetParent(popup); overview:SetAllPoints(popup); overview.drag:Show()
    popup:Show(); popup:Raise()
  else
    if popup then popup:Hide(); overview.drag:Hide() end
    overview:SetParent(parent)
    overview:SetPoint("TOPLEFT", 10, -70); overview:SetPoint("BOTTOMRIGHT", -10, 8)
  end
  overview:SetFrameLevel(overview:GetParent():GetFrameLevel() + 12)
  overview:Show()
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
local V, LT = enhancer.RollTrackerUI, enhancer.RollTrackerLoot
if not (V and LT) then return end
enhancer.RollTrackerUI = nil
local L, Q = FLT.L, FLT.QoL
local function N(s) return s end

-- Roll Tracker window, tabs 2 to 4: Loot, Loot Rolls (Need / Greed of every group) and CSV.
local ROW_H = 24

local function itemLinkTooltip(owner, link)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetHyperlink(link)
  GameTooltip:Show()
end
local function footer(pane, label, click)
  local status = FLT.NewFS(pane, nil, "OVERLAY", "GameFontNormalSmall")
  status:SetPoint("BOTTOMLEFT", 2, 2)
  status:SetPoint("BOTTOMRIGHT", -2, 2)
  status:SetJustifyH("LEFT")
  local button = V.Button(pane, label, click)
  button:SetPoint("BOTTOMLEFT", 0, 16)
  button:SetPoint("BOTTOMRIGHT", 0, 16)
  return status, button
end

-- Loot ----------------------------------------------------------------------------------------------------------------------
local loot = {}
local function timestampFormat()
  local format = ""
  if not Q.Get("rollLootHideDate") then
    local year = not Q.Get("rollLootHideYear")
    if Q.Get("rollLootEuropean") then
      format = year and "%d.%m.%y" or "%d.%m."
    else
      format = year and "%y-%m-%d" or "%m-%d"
    end
  end
  if Q.Get("rollLootHideTime") then return format end
  return format == "" and "%H:%M" or format .. " %H:%M"
end
local function lootLine(entry, format)
  local color = Q.Get("rollClassColors") and V.ClassColor(entry.class) or ""
  local label = Q.Get("rollLootFirstName") and entry.name:match("^%S+") or entry.name
  local name = "|Hplayer:" .. entry.name .. "|h" .. (Q.Get("rollClassIcons") and V.ClassIcon(entry.class) or "") .. color .. label
    .. (color ~= "" and "|r" or "") .. "|h"
  local icon = Q.Get("rollLootIcons") and entry.icon and "|T" .. entry.icon .. ":0:0:0:0:64:64:4:60:4:60|t" or ""
  local item = icon .. entry.link .. (entry.count and entry.count > 1 and "x" .. entry.count or "")
  local reserved = LT.Reserved and LT.Reserved(entry.id or entry.link:match("item:(%d+)"))
  if reserved then item = item .. " · " .. reserved end
  if Q.Get("rollLootShort") then return name .. " " .. item end
  local stamp = format ~= "" and ("|cffa6a6a6" .. date(format, entry.time) .. "|r  ") or ""
  return stamp .. L["%s looted: %s"]:format(name, item)
end
local function refreshLoot()
  local messages = loot.messages
  messages:SetFontObject(Q.Get("rollLootSmallFont") and GameFontNormalSmall or GameFontNormal)
  messages:SetJustifyH("LEFT")
  messages:SetMaxLines(math.max(10, Q.Get("rollLootMax") or 1000))
  messages:Clear()
  local format = timestampFormat()
  for _, entry in ipairs(LT.List()) do
    if not V.query or entry.name:lower():find(V.query, 1, true) or (entry.link:match("%[(.-)%]") or entry.link):lower():find(V.query, 1, true) then
      messages:AddMessage(lootLine(entry, format), 0.8, 0.8, 0.8)
    end
  end
  loot.status:SetText(L["%d stored loot(s)."]:format(#LT.List()))
  loot.clear:SetLabel(LT.CanUndo() and L["Undo"] or L["Clear"])
end
local function buildLoot(pane)
  loot.status, loot.clear = footer(pane, L["Clear"], function() if LT.CanUndo() then LT.Undo() else LT.Clear() end end)
  enhancer.Settings.Hint(loot.clear, nil, L["Clears recorded loot. You can undo it until new loot is added."])
  local messages = CreateFrame("ScrollingMessageFrame", nil, pane)
  messages:SetPoint("TOPLEFT", 0, 0)
  messages:SetPoint("BOTTOMRIGHT", loot.clear, "TOPRIGHT", 0, 4)
  messages:SetFading(false)
  messages:SetHyperlinksEnabled(true)
  messages:EnableMouseWheel(true)
  messages:SetScript("OnMouseWheel", function(self, delta) if delta > 0 then self:ScrollUp() else self:ScrollDown() end end)
  messages:SetScript("OnHyperlinkEnter", function(self, link)
    local name = link:match("^player:(.+)")
    if name then V.PlayerTooltip(self, name) else itemLinkTooltip(self, link) end
  end)
  messages:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
  messages:SetScript("OnHyperlinkClick", function(_, link, text, button)
    local name = link:match("^player:(.+)")
    if name then V.EditNote(name) else SetItemRef(link, text, button) end
  end)
  loot.messages = messages
end

-- Loot Rolls ----------------------------------------------------------------------------------------------------------------
local rollsTab = { rows = {} }
local CHOICE_ORDER = { need = 1, greed = 2, de = 3, pass = 4 }
local WON = "|TInterface\\Buttons\\UI-CheckBox-Check:14|t"
-- Who rolled what: Need, Greed, Disenchant, Pass (highest roll first), players without a choice yet last.
local function rollLines(entry)
  local LR, players, lines = FLT.LootRolls, {}, {}
  for _, player in ipairs(entry.p or {}) do players[#players + 1] = player end
  table.sort(players, function(a, b)
    local ra, rb = CHOICE_ORDER[a.k] or 5, CHOICE_ORDER[b.k] or 5
    if ra ~= rb then return ra < rb end
    return (a.r or -1) > (b.r or -1)
  end)
  for _, player in ipairs(players) do
    local tex = player.k and LR.ChoiceTex(player.k)
    local color = V.ClassColor(player.c)
    local left = (tex and "|T" .. tex .. ":14|t " or "") .. (color and color .. player.n .. "|r" or player.n)
      .. (player.n == entry.winner and " " .. WON or "")
    local right = player.r and tostring(player.r) or "|cff999999" .. (player.k and LR.ChoiceText(player.k) or "…") .. "|r"
    lines[#lines + 1] = { left, right }
  end
  return lines
end
local function rollTooltip(owner, entry)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:AddLine((FLT.LootRolls.ItemName(entry)))
  local reserved = LT.Reserved and LT.Reserved(entry.id)
  if reserved then GameTooltip:AddLine(reserved, 1, .82, 0, true) end
  for _, line in ipairs(rollLines(entry)) do GameTooltip:AddDoubleLine(line[1], line[2], 1, 1, 1, 1, 1, 1) end
  GameTooltip:Show()
end
-- The winner and roll with the dice / coin of the choice right before the roll: "Anna [dice] 87".
local function winnerText(LR, entry)
  if not entry.done and time() - (entry.t or 0) > LT.STALE then return "|cff999999" .. UNKNOWN .. "|r" end
  local text = LR.WinnerText(entry) -- also fills in the winner's class
  local player = LR.Winner(entry)
  local tex = player and player.k and LR.ChoiceTex(player.k)
  if not tex then return text end
  local color = V.ClassColor(player.c)
  return (color and color .. entry.winner .. "|r" or entry.winner) .. " |T" .. tex .. ":14|t" .. (player.r and " " .. player.r or "")
end
local function itemIcon(id)
  return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
    or "Interface\\Icons\\INV_Misc_QuestionMark"
end
local function rollRow(index)
  local row = rollsTab.rows[index]
  if row then return row end
  row = CreateFrame("Button", nil, rollsTab.child)
  row:SetHeight(ROW_H)
  row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_H)
  row:SetPoint("TOPRIGHT", 0, -(index - 1) * ROW_H)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(20, 20)
  row.icon:SetPoint("LEFT", 2, 0)
  row.winner = FLT.NewFS(row, nil, "OVERLAY", "GameFontHighlightSmall")
  row.winner:SetPoint("RIGHT", -2, 0)
  row.item = FLT.NewFS(row, nil, "OVERLAY", "GameFontHighlightSmall")
  row.item:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
  row.item:SetPoint("RIGHT", row.winner, "LEFT", -4, 0)
  row.item:SetJustifyH("LEFT")
  local highlight = row:CreateTexture(nil, "HIGHLIGHT")
  highlight:SetAllPoints()
  highlight:SetColorTexture(1, 1, 1, 0.08)
  row:SetScript("OnEnter", function(self)
    local entry = self.entry
    if entry then itemLinkTooltip(self, entry.link or "item:" .. entry.id) end
  end)
  row:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- over the winner and roll: who rolled what
  row.who = CreateFrame("Frame", nil, row)
  row.who:SetPoint("TOPRIGHT")
  row.who:SetPoint("BOTTOMRIGHT")
  row.who:EnableMouse(true)
  row.who:SetScript("OnEnter", function(self) if row.entry then rollTooltip(self, row.entry) end end)
  row.who:SetScript("OnLeave", function() GameTooltip:Hide() end)
  row:SetScript("OnClick", function(self)
    if self.entry and self.entry.link and IsModifiedClick("CHATLINK") then ChatEdit_InsertLink(self.entry.link) end
  end)
  rollsTab.rows[index] = row
  return row
end
local function refreshRolls()
  LT.Settle()
  local LR, entries = FLT.LootRolls, LT.RollContainer().rolls or {}
  if V.query then
    local filtered = {}
    for _, entry in ipairs(entries) do
      local match = LR.ItemName(entry):lower():find(V.query, 1, true)
        or (entry.winner or ""):lower():find(V.query, 1, true)
      for _, player in ipairs(entry.p or {}) do
        if player.n:lower():find(V.query, 1, true) then match = true; break end
      end
      if match then filtered[#filtered + 1] = entry end
    end
    entries = filtered
  end
  for index, entry in ipairs(entries) do
    local row = rollRow(index)
    local name, quality = LR.ItemName(entry)
    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    row.entry = entry
    row.icon:SetTexture(itemIcon(entry.id))
    local reserved = LT.Reserved and LT.Reserved(entry.id)
    if reserved then name = reserved .. " · " .. name end
    row.item:SetText((color and color.hex or "") .. name .. (color and "|r" or ""))
    row.winner:SetText(winnerText(LR, entry))
    row.who:SetWidth(math.max(1, (row.winner:GetStringWidth() or 0) + 4))
    row:Show()
  end
  for index = #entries + 1, #rollsTab.rows do rollsTab.rows[index]:Hide() end
  rollsTab.child:SetHeight(math.max(1, #entries * ROW_H))
  rollsTab.status:SetText(L["%d item(s)"]:format(#entries))
end
local function buildRolls(pane)
  rollsTab.status, rollsTab.clear = footer(pane, L["Clear"], function()
    LT.RollContainer().rolls = {}
    V.Refresh()
  end)
  local scroll
  enhancer.Settings.Hint(rollsTab.clear, nil, L["Deletes the recorded Need and Greed rolls from this list."])
  scroll, rollsTab.child = V.Scroll(pane)
  pane.searchScroll = scroll
  scroll:SetPoint("TOPLEFT", 0, 0)
  scroll:SetPoint("BOTTOMRIGHT", rollsTab.clear, "TOPRIGHT", -22, 4)
end

-- CSV -----------------------------------------------------------------------------------------------------------------------
local csv = {}
local function refreshCSV()
  csv.box:SetText(LT.CSV())
  csv.box:SetCursorPosition(0)
end
local function buildCSV(pane)
  local hint
  hint, csv.select = footer(pane, L["Select all"], function()
    csv.box:SetFocus()
    csv.box:HighlightText()
  end)
  hint:SetText(L["Select all, then press Ctrl+C to copy."])
  local scroll = FLT.SkinBlizz(CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate"))
  scroll:SetPoint("TOPLEFT", 0, 0)
  scroll:SetPoint("BOTTOMRIGHT", csv.select, "TOPRIGHT", -22, 4)
  local box = CreateFrame("EditBox", nil, scroll) -- the box itself scrolls; a multi-line box grows with its text
  box:SetMultiLine(true)
  box:SetAutoFocus(false)
  box:SetFontObject(GameFontHighlightSmall)
  box:SetWidth(1)
  scroll:SetScrollChild(box)
  box:SetScript("OnEscapePressed", box.ClearFocus)
  box:SetScript("OnTextChanged", function(self, user) if user then refreshCSV() end end) -- read only
  scroll:SetScript("OnSizeChanged", function(_, width) box:SetWidth(math.max(1, width)) end)
  enhancer.Settings.Hint(csv.select, nil, L["Selects the export text. Press Ctrl+C to copy it into a spreadsheet."])
  csv.box = box
end

-- Loot Rolls is the main tab on the left; Rolls (RollTrackerView.lua) stays on the right.
table.insert(V.specs, 1, { key = "lootRolls", label = N"Loot Rolls", build = buildRolls, refresh = refreshRolls,
  shown = function() return LT.RollsEnabled() and FLT.LootRolls ~= nil end })
table.insert(V.specs, 2, { key = "loot", label = N"Loot", build = buildLoot, refresh = refreshLoot, shown = LT.Enabled })
table.insert(V.specs, 3, { key = "csv", label = N"CSV", build = buildCSV, refresh = refreshCSV,
  shown = function() return LT.Enabled() and Q.Get("rollCsvTab") and true or false end })

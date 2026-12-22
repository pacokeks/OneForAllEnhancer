local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.QoL and FLT.SafeCall and H and H.ParseBind and H.Binds and H.HealthColour and H.ClassColour
  and H.NativeHealthColour and H.HealthPercent and H.PowerPercent) then return end
local Q, L = FLT.QoL, FLT.L
local function N(s) return s end

-- The tooltip of a bar, in the order of HealBot's default one: name with level and class, the zone with health,
-- power, your own mana, debuffs you can remove, a missing watched buff, then what each mouse button casts with the
-- modifier keys held now. A line is { left, r, g, b, right, rr, rg, rb }; without right it is a single line.
-- healerTooltipHidden lists the parts (H.TOOLTIP_PARTS keys) switched off.

local function plain(value)
  if FLT.IsSecret and FLT.IsSecret(value) then return nil end
  return value
end

local CLASSIFICATION = { worldboss = N"Boss", rareelite = N"Rare Elite", elite = N"Elite", rare = N"Rare" }
local CLICKS = { { "Left", N"Left" }, { "Middle", N"Middle" }, { "Right", N"Right" }, { "Button4", N"Button 4" },
  { "Button5", N"Button 5" } }
local KIND_WORDS = { spell = N"Spell", item = N"Item", macro = N"Macro" }

-- "value/max (pct%)". WoW Forever hands out health and power as secrets, even out of combat: they may be joined into
-- text but not calculated with, so then percent() asks the client for the share.
local function amount(value, max, percent)
  if value == nil or max == nil then return nil end
  local share
  if plain(value) and plain(max) then share = max > 0 and math.floor(value / max * 100) or 0
  else share = percent() end
  local ok, text = pcall(function() return value .. "/" .. max end)
  if not ok then return nil end
  local okShare, shareText = pcall(string.format, " (%i%%)", share)
  return okShare and (text .. shareText) or text
end

-- whether a maximum may hold something: a secret one counts as yes (it may not be compared)
local function hasMax(max)
  if max == nil then return false end
  return plain(max) == nil or max > 0
end

local function heading(unit, name, colour)
  local level, kind = plain(UnitLevel(unit)), CLASSIFICATION[plain(UnitClassification and UnitClassification(unit)) or ""]
  local text = level and level >= 1 and L["Level %d"]:format(level) or nil
  if kind then text = text and (L[kind] .. " " .. text) or L["Boss"] end
  local class = plain(UnitCreatureFamily and UnitCreatureFamily(unit)) or plain(UnitClass(unit))
    or plain(UnitCreatureType and UnitCreatureType(unit))
  if class == name then class = plain(UnitCreatureType and UnitCreatureType(unit)) or "" end
  if not class or class == "" then class = unit:find("pet") and L["Pet"] or L["Unknown"] end
  return { name, colour[1], colour[2], colour[3], (text or "") .. " " .. class, colour[1], colour[2], colour[3] }
end

local function zone(unit)
  local text
  if UnitIsUnit(unit, "player") or plain(UnitIsVisible(unit)) then
    text = GetRealZoneText()
  elseif unit:match("^raid%d+$") then
    text = select(7, GetRaidRosterInfo(tonumber(unit:match("%d+"))))
  end
  if not text or text == "" or text:find("Level", 1, true) then return " " end
  return text
end

local function powerLines(lines, unit, group, hidden)
  local power, max, kind = UnitPower(unit), UnitPowerMax(unit), plain(UnitPowerType(unit))
  local groupText = group and (L["Group"] .. " " .. group)
  if hidden.power then
    -- nothing of the unit's own power
  elseif hasMax(max) then
    local colour = H.POWER_COLOURS[kind or 0] or H.POWER_COLOURS[0]
    local text = amount(power, max, function() return H.PowerPercent(unit, kind or 0) end)
    lines[#lines + 1] = { groupText or " ", groupText and 1 or 0, groupText and 1 or 0, groupText and 1 or 0,
      text, colour[1] + 0.34, colour[2] + 0.34, colour[3] + 0.34 }
  elseif groupText then
    lines[#lines + 1] = { groupText, 1, 1, 1, "", 1, 1, 1 }
  end
  local myMax = UnitPowerMax("player", 0)
  local mine = not hidden.mana and not UnitIsUnit(unit, "player") and hasMax(myMax)
    and amount(UnitPower("player", 0), myMax, function() return H.PowerPercent("player", 0) end)
  if mine then
    local colour = H.POWER_COLOURS[0]
    lines[#lines + 1] = { L["Your mana"], colour[1] + 0.34, colour[2] + 0.34, colour[3] + 0.34,
      mine, colour[1] + 0.34, colour[2] + 0.34, colour[3] + 0.34 }
  end
end

-- Debuffs the player's class removes; aura data is hidden from addons while auras are secret (in combat).
local function debuffLines(lines, unit, name)
  local auras, types = C_UnitAuras, H.DISPELS and H.DISPELS[H.playerClass or ""]
  if not (types and auras and auras.GetAuraDataByIndex) then return end
  if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() ~= false then return end
  local first = true
  for index = 1, 40 do
    local aura = auras.GetAuraDataByIndex(unit, index, "HARMFUL")
    if not aura then break end
    local kind, spell = plain(aura.dispelName), plain(aura.name)
    if kind and spell and types[kind] then
      if first then lines[#lines + 1] = { "  ", 0, 0, 0 }; first = false end
      local c = H.DEBUFFS[kind].colour
      lines[#lines + 1] = { L["%s suffers from %s"]:format(name, spell), c[1] + 0.2, c[2] + 0.2, c[3] + 0.2, " ", 0, 0, 0 }
    end
  end
end

local function heldModifier()
  local mod = (IsAltKeyDown() and "Alt-" or "") .. (IsControlKeyDown() and "Ctrl-" or "") .. (IsShiftKeyDown() and "Shift-" or "")
  return (mod:gsub("%-$", ""))
end

-- " -  320 Mana" from the spell's cost, else the kind of action
local function summary(action)
  if action.kind == "spell" and C_Spell and C_Spell.GetSpellPowerCost then
    for _, cost in ipairs(C_Spell.GetSpellPowerCost(action.value) or {}) do
      local value = plain(cost.cost)
      if cost.type == 0 and value and value > 0 then return " -  " .. value .. " " .. L["Mana"] end
    end
  end
  return " - " .. L[KIND_WORDS[action.kind] or N"Command"]
end

-- What a click casts and its colour: white ready, orange out of range, red not usable now, yellow a command,
-- green a macro, blue an item.
local function described(action, unit, stored)
  if action.kind == "spell" then
    local spell = action.value
    local range = C_Spell and C_Spell.IsSpellInRange and plain(C_Spell.IsSpellInRange(spell, unit))
    if range == false or range == 0 then return spell, 1, 0.4, 0 end
    local usable = C_Spell and C_Spell.IsSpellUsable and plain(C_Spell.IsSpellUsable(spell))
    if usable == false then return spell, 1, 0.2, 0 end
    return spell, 1, 1, 1
  elseif action.kind == "item" then
    local id = tonumber(action.value:match("%d+"))
    return C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id) or action.value, 0.2, 0.5, 1
  elseif action.kind == "macro" then
    return action.value, 0.5, 1, 0
  end
  return H.DescribeBind(stored), 1, 1, 0
end

local function clickLines(lines, unit, costs)
  local binds, mod, c = H.Binds(), heldModifier(), H.POWER_COLOURS[0]
  for _, click in ipairs(CLICKS) do
    local stored = binds[mod .. click[1]]
    local action = H.ParseBind(stored)
    if action then
      local text, r, g, b = described(action, unit, stored)
      lines[#lines + 1] = { L[click[2]] .. ": " .. text, r, g, b, costs and summary(action) or nil, c[1] + 0.34, c[2] + 0.34, c[3] + 0.34 }
    end
  end
end

function H.TooltipLines(button)
  local unit, lines, hidden = button.unit, {}, {}
  for key in tostring(Q.Get("healerTooltipHidden") or ""):gmatch("[^,%s]+") do hidden[key] = true end
  local name = plain(UnitName(unit)) or unit
  if not hidden.heading then
    local _, class = UnitClass(unit)
    local colour = Q.Get("healerNameColour") == "class" and H.ClassColour(plain(class)) or { 1, 1, 1 }
    lines[1] = heading(unit, name, colour)
  end
  local entry = button.entry
  local group = IsInRaid() and entry and entry.group and entry.group > 0 and entry.group or nil
  if plain(UnitIsConnected(unit)) == false then
    if not hidden.health then lines[#lines + 1] = { L["Offline"], 1, 0.5, 0, " ", 1, 1, 1 } end
  else
    local health, max = UnitHealth(unit), UnitHealthMax(unit)
    if health ~= nil and max ~= nil and not hidden.health then
      local r, g
      if plain(health) and plain(max) then
        if max <= 0 then health, max = 100, 100 end
        if health > max then health = max end
        r, g = H.HealthColour(health / max)
      else
        r, g = H.NativeHealthColour(unit)
      end
      lines[#lines + 1] = { zone(unit), 1, 1, 1, amount(health, max, function() return H.HealthPercent(unit, _G) end), r, g, 0 }
    end
    powerLines(lines, unit, group, hidden)
  end
  if not hidden.debuffs then debuffLines(lines, unit, name) end
  local missing = not hidden.buff and H.MissingBuff and H.MissingBuff(unit, Q.Get("healerBuffWatch"))
  if missing then
    lines[#lines + 1] = { "  ", 0, 0, 0 }
    lines[#lines + 1] = { "  " .. L["Requires %s"]:format(missing), 1, 0.82, 0, " ", 0, 0, 0 }
  end
  if not hidden.clicks then
    lines[#lines + 1] = { "  ", 0, 0, 0 }
    clickLines(lines, unit, not hidden.costs)
  end
  return lines
end

-- Shows and refreshes the tooltip while the mouse is on a bar (our own secure buttons, so HookScript is safe).
local hovered, ticker
local function show()
  local button = hovered
  if not (button and button.unit and UnitExists(button.unit)) then return end
  local lines = H.TooltipLines(button)
  if #lines == 0 then GameTooltip:Hide(); return end
  -- at the mouse pointer like HealBot, or where Blizzard puts tooltips (bottom right)
  if Q.Get("healerTooltipCursor") then GameTooltip:SetOwner(button, "ANCHOR_CURSOR")
  else GameTooltip_SetDefaultAnchor(GameTooltip, button) end
  GameTooltip:ClearLines()
  for _, line in ipairs(lines) do
    if line[5] then GameTooltip:AddDoubleLine(line[1], line[5], line[2], line[3], line[4], line[6], line[7], line[8])
    else GameTooltip:AddLine(line[1], line[2], line[3], line[4]) end
  end
  GameTooltip:Show()
end
local function refresh()
  if hovered and GameTooltip:IsOwned(hovered) then FLT.SafeCall("Healer", show) end
end
for _, key in ipairs({ "healerTooltipCursor", "healerTooltipHidden" }) do Q.On(key, refresh) end

local function leave(button)
  if hovered ~= button then return end
  hovered = nil
  if ticker then ticker:Cancel(); ticker = nil end
  if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end

function H.HookTooltip(button)
  button:HookScript("OnEnter", function(self)
    if not Q.Get("healerTooltip") then return end
    hovered = self
    FLT.SafeCall("Healer", show)
    ticker = ticker or C_Timer.NewTicker(0.5, refresh)
  end)
  button:HookScript("OnLeave", leave)
end

local events = CreateFrame("Frame")
pcall(events.RegisterEvent, events, "MODIFIER_STATE_CHANGED")
events:SetScript("OnEvent", refresh)
Q.On("healerTooltip", function(on) if not on and hovered then leave(hovered) end end)

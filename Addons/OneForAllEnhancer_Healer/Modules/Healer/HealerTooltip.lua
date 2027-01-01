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

local function read(fn, ...)
  if not fn then return nil end
  local ok, value, checked = pcall(fn, ...)
  if ok then return plain(value), plain(checked) end
end

local rangeGUID, eventRange
local function distant(unit, spell)
  if plain(UnitIsUnit(unit, "player")) then return false end
  if plain(UnitIsVisible(unit)) == false then return true end
  local range = spell and read(C_Spell and C_Spell.IsSpellInRange, spell, unit)
  if range ~= nil then return range == false or range == 0 end
  local inside, checked = read(UnitInRange, unit)
  if checked == true and inside ~= nil then return inside == false end
  return eventRange == false and rangeGUID == plain(UnitGUID(unit))
end

-- Keep the last readable expiry if combat hides a running timer.
local expires = {}
local function remaining(spell)
  if not (C_Spell and C_Spell.GetSpellCooldown) then return end
  local now = GetTime()
  local known, charges = true, nil
  if C_Spell.GetSpellCharges then known, charges = pcall(C_Spell.GetSpellCharges, spell) end
  if not known or (FLT.IsSecret and FLT.IsSecret(charges)) then
    if expires[spell] and expires[spell] > now then return math.ceil(expires[spell] - now) end
    charges = nil
  end
  local start, duration
  if charges then
    local count = plain(charges.currentCharges)
    if count and count > 0 then expires[spell] = nil; return end
    if count == 0 then start, duration = plain(charges.cooldownStartTime), plain(charges.cooldownDuration) end
  else
    local cd = read(C_Spell.GetSpellCooldown, spell)
    if cd then
      start, duration = plain(cd.startTime), plain(cd.duration)
      if duration and duration > 0 then
        local gcd = read(C_Spell.GetSpellCooldown, 61304)
        if plain(cd.isOnGCD) or (gcd and start == plain(gcd.startTime) and duration == plain(gcd.duration)) then
          duration = 0
        end
      end
    end
  end
  if start and duration then expires[spell] = start + duration end
  if expires[spell] and expires[spell] > now then return math.ceil(expires[spell] - now) end
  expires[spell] = nil
end

-- " -  320 Mana" from the spell's cost, else the kind of action
local function summary(action)
  if action.kind == "spell" and C_Spell and C_Spell.GetSpellPowerCost then
    for _, cost in ipairs(read(C_Spell.GetSpellPowerCost, action.value) or {}) do
      local value = plain(cost.cost)
      if plain(cost.type) == 0 and value and value > 0 then return " -  " .. value .. " " .. L["Mana"] end
    end
  end
  return " - " .. L[KIND_WORDS[action.kind] or N"Command"]
end

-- What a click casts and its colour: white ready, orange out of range, red not usable now, yellow a command,
-- green a macro (red when it was deleted), blue an item.
local function described(action, unit, stored)
  if action.kind == "spell" then
    local spell = action.value
    if distant(unit, spell) then return spell, 1, 0.4, 0 end
    if Q.Get("healerTooltipCooldowns") then
      local seconds = remaining(tonumber(stored:match("^S:(%d+)")) or spell)
      if seconds then return spell .. (" (%d:%02d)"):format(math.floor(seconds / 60), seconds % 60), 1, 0.2, 0 end
    end
    local usable = read(C_Spell and C_Spell.IsSpellUsable, spell)
    if usable == false then return spell, 1, 0.2, 0 end
    return spell, 1, 1, 1
  elseif action.kind == "item" then
    local id = tonumber(action.value:match("%d+"))
    local name = read(C_Item and C_Item.GetItemNameByID, id) or action.value
    if distant(unit) or read(C_Item and C_Item.IsUsableItem, id) == false then return name, 0.1, 0.25, 0.7 end
    return name, 0.2, 0.5, 1
  elseif action.kind == "macro" then
    if action.name and action.value == "" then return action.name, 1, 0.2, 0 end
    return action.name or action.value, 0.5, 1, 0
  end
  return H.DescribeBind(stored), 1, 1, 0
end

local function clickLines(lines, unit, costs)
  local binds, mod, c = H.Binds(), heldModifier(), H.POWER_COLOURS[0]
  local function add(click, label)
    local stored = mod .. click == "Left" and H.ResurrectSpell and H.ResurrectSpell(unit)
      or binds[mod .. click]
    local action = H.ParseBind(stored)
    if action then
      local text, r, g, b = described(action, unit, stored)
      lines[#lines + 1] = { label .. ": " .. text, r, g, b, costs and summary(action) or nil, c[1] + 0.34, c[2] + 0.34, c[3] + 0.34 }
    end
  end
  for _, click in ipairs(CLICKS) do add(click[1], L[click[2]]) end
  if H.KeyLabel then for _, key in ipairs(H.OwnKeys()) do add(key, H.KeyLabel(key)) end end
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
  local buffer = enhancer.Buffer or (OneForAllEnhancer and OneForAllEnhancer.Buffer) or (FLT.EnhancerPlugins and FLT.EnhancerPlugins.Buffer)
  if buffer and buffer.readyCheck and buffer.ReadyStatus then
    lines[#lines+1] = { L["Missing buffs"], 1, .82, 0, buffer.ReadyStatus(unit), 1, 1, 1 }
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
-- It is a tooltip of our own, like HealBot's: nothing else on screen takes it over or moves it.
local tip, hovered, ticker

-- The places HealBot offers, the same in and out of combat. Beside the frame it opens at the mouse's height.
local function place()
  local frame, where = H.frame, Q.Get("healerTooltipPosition")
  local scale = UIParent:GetEffectiveScale()
  local x, y = GetCursorPosition()
  x, y = x / scale, y / scale
  if where == "left" or where == "right" then
    local top = frame:GetTop() * frame:GetEffectiveScale() / scale
    tip:SetOwner(frame, where == "left" and "ANCHOR_LEFT" or "ANCHOR_RIGHT", 0, y - 50 - top)
  elseif where == "above" then
    tip:SetOwner(frame, "ANCHOR_TOP")
  elseif where == "cursor" then
    tip:SetOwner(frame, "ANCHOR_NONE")
    tip:SetPoint("TOPLEFT", WorldFrame, "BOTTOMLEFT", x + 25, y - 20)
  elseif where == "corner" then
    tip:SetOwner(frame, "ANCHOR_NONE")
    tip:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -(CONTAINER_OFFSET_X or 0) - 13, CONTAINER_OFFSET_Y or 0)
  else
    tip:SetOwner(frame, "ANCHOR_BOTTOM")
  end
end

local function show()
  local unit = hovered.unit
  local lines = unit and UnitExists(unit) and not (InCombatLockdown() and Q.Get("healerTooltipHideCombat"))
    and H.TooltipLines(hovered)
  if not lines or #lines == 0 then
    rangeGUID, eventRange = nil, nil
    if tip then tip:Hide() end
    return
  end
  tip = tip or CreateFrame("GameTooltip", "OFAEnhancerHealerTooltip", UIParent, "GameTooltipTemplate")
  place()
  tip:ClearLines()
  for _, line in ipairs(lines) do
    if line[5] then tip:AddDoubleLine(line[1], line[5], line[2], line[3], line[4], line[6], line[7], line[8])
    else tip:AddLine(line[1], line[2], line[3], line[4]) end
  end
  tip:Show()
end
local function refresh()
  if hovered then FLT.SafeCall("Healer", show) end
end
for _, key in ipairs({ "healerTooltipPosition", "healerTooltipHidden", "healerTooltipHideCombat", "healerTooltipCooldowns" }) do
  Q.On(key, refresh)
end

local function leave(button)
  if hovered ~= button then return end
  hovered = nil
  rangeGUID, eventRange = nil, nil
  if ticker then ticker:Cancel(); ticker = nil end
  if tip then tip:Hide() end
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
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
pcall(events.RegisterEvent, events, "UNIT_IN_RANGE_UPDATE")
events:SetScript("OnEvent", function(_, event, unit, inside)
  if event == "UNIT_IN_RANGE_UPDATE" then
    if not hovered or hovered.unit ~= unit or plain(inside) == nil then return end
    local guid = plain(UnitGUID(unit))
    if not guid then return end
    rangeGUID, eventRange = guid, inside
  end
  refresh()
end)
Q.On("healerTooltip", function(on) if not on and hovered then leave(hovered) end end)

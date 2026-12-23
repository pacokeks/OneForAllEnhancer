-- Class trainer details: base costs, level subtotals and learned talent ranks in the trainer list.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if FLT and not FLT.QoL.Get("trainerSpellEnhancements") then return end
if not FLT or FLT.TRAINER_COST or not FLT.RefreshTrainerSpells then return end

local L, prices = FLT.L, enhancer.TrainerCosts
local _, _, playerClass = UnitClass("player")
playerClass = tonumber(playerClass)
local refresh, due = FLT.RefreshTrainerSpells, FLT.TrainerSpellsDue
local unknown = "|cff9d9d9d?|r"

local function learnedTalents(catalog)
  local book = C_SpellBook
  local types = Enum and Enum.SpellBookItemType
  if not (book and types and book.GetNumSpellBookSkillLines and book.GetSpellBookSkillLineInfo
      and book.GetSpellBookItemInfo) then return end
  local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
  local ids, names = {}, {}
  for line = 1, book.GetNumSpellBookSkillLines() do
    local info = book.GetSpellBookSkillLineInfo(line)
    if info then
      local offset = info.itemIndexOffset or 0
      for i = offset + 1, offset + (info.numSpellBookItems or 0) do
        local spell = book.GetSpellBookItemInfo(i, bank)
        if spell and spell.itemType == types.Spell and not spell.isFutureSpell then
          local id = spell.spellID or spell.actionID
          if id then ids[id] = true end
          if spell.name then
            local rank = tonumber((spell.subName or ""):match("%d+")) or 1
            names[spell.name] = math.max(names[spell.name] or 0, rank)
          end
        end
      end
    end
  end

  local known = {}
  local spellName = C_Spell and C_Spell.GetSpellName or GetSpellInfo
  for _, s in ipairs(catalog) do
    local id, name, rank = s[2], s[3], s[4]
    if s[6] then
      if ids[id] then
        known[name] = math.max(known[name] or 0, rank)
      elseif not known[name] then
        known[name] = names[(spellName and spellName(id)) or name]
      end
    end
  end
  return known
end

local function withTalentCatalog(native)
  local catalogs = FLT.TRAINER_SPELLS
  local original = catalogs and catalogs[playerClass]
  local known = original and learnedTalents(original)
  if not known then return nil, native() end

  local catalog, talents = {}, {}
  for _, s in ipairs(original) do
    if not s[6] or not known[s[3]] then
      catalog[#catalog + 1] = s
    elseif known[s[3]] < s[4] then
      -- Native rendering still handles levels, race filters and trainer events.
      catalog[#catalog + 1] = {s[1], s[2], s[3], s[4], s[5], false, s[7], s[8]}
      talents[s[2]] = true
    end
  end
  catalogs[playerClass] = catalog
  local ok, count, list = pcall(native)
  catalogs[playerClass] = original
  if not ok then error(count, 0) end
  return talents, count, list
end

local function money(copper)
  return FLT.QoL and FLT.QoL.Money and FLT.QoL.Money(copper) or tostring(copper)
end

local function subtotal(copper, count, missing)
  if count == 0 then return "" end
  if count == missing then return "?" end
  return money(copper) .. (missing > 0 and " + ?" or "")
end

local legendTarget
local function updateLegend(frame)
  local legend = frame.legend
  legend:SetShown(frame.total:GetStringWidth() + legend:GetStringWidth() + 24 <= frame:GetWidth() - 40)
  if legendTarget then return end
  for _, child in ipairs({frame:GetChildren()}) do
    if select(2, child:GetPoint(1)) == legend then
      legendTarget = child
      child:EnableMouse(true)
      child:SetScript("OnEnter", function(self)
        if not legend:IsShown() then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L["Costs"], 1, 0.82, 0)
        GameTooltip:AddLine(L["These are the trainers' base prices. The exact price (with your reputation discount) is filled in when you open your class trainer."], 1, 1, 1, true)
        GameTooltip:Show()
      end)
      break
    end
  end
end

local function updatePrices(frame, token, own, talents, catalog)
  local allCosts = OneForAllDB and OneForAllDB.trainerCosts
  local cache = allCosts and allCosts[token] or {}
  local ranks = {}
  for _, spell in ipairs(catalog or {}) do ranks[spell[2]] = spell[4] end
  local band, copper, count, missing = 1, 0, 0, 0
  local now = own and frame.heads[1] and frame.heads[1].text:GetText() == L["Available now"]

  local function finishBand()
    local total = subtotal(copper, count, missing)
    frame.heads[band].right:SetText(total)
    if now and band == 1 and count > 0 then
      frame.total:SetText(string.format(L["Available now: %d  |  Cost: %s%s"], count, total, ""))
    end
  end

  for _, row in ipairs(frame.rows) do
    if not row:IsShown() then break end
    local nextHead = frame.heads[band + 1]
    if nextHead and nextHead:IsShown() and select(5, nextHead:GetPoint(1)) > select(5, row:GetPoint(1)) then
      finishBand()
      band, copper, count, missing = band + 1, 0, 0, 0
    end
    if own and talents and talents[row.id] then
      row.talent = true
      row.name:SetText(row.name:GetText() .. " |cff9d9d9d" .. L["(talent)"] .. "|r")
    end
    if not row.questName then
      local byID = cache["#" .. row.id]
      local byName = cache[row.label .. "|" .. ranks[row.id]]
      local price = (byID and byID.c) or (byName and byName.c)
      if price == nil then price = prices[row.id] end
      row.cost:SetText(price ~= nil and money(price) or unknown)
      count = count + 1
      if price ~= nil then copper = copper + price else missing = missing + 1 end
    end
  end
  if frame.heads[band] then finishBand() end
  updateLegend(frame)
end

local tokens = {
  [1] = "WARRIOR", [2] = "PALADIN", [3] = "HUNTER", [4] = "ROGUE", [5] = "PRIEST",
  [7] = "SHAMAN", [8] = "MAGE", [9] = "WARLOCK", [11] = "DRUID",
}

function FLT.RefreshTrainerSpells()
  local frame = _G.OneForAllTrainerSpells
  if not (frame and frame:IsShown()) then return refresh() end
  local talents = withTalentCatalog(refresh)
  if frame.modeButtons.spells.icon:GetAlpha() ~= 1 then return end
  for id, button in pairs(frame.classButtons) do
    if button.icon:GetAlpha() == 1 then
      updatePrices(frame, tokens[id], id == playerClass, talents, FLT.TRAINER_SPELLS[id])
      break
    end
  end
end

if due then
  function FLT.TrainerSpellsDue()
    local talents, count, list = withTalentCatalog(due)
    if talents then
      for _, spell in ipairs(list) do
        if talents[spell[2]] then spell[8] = true end
      end
    end
    return count, list
  end
end

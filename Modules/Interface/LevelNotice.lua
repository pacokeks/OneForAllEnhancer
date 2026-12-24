local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.Notice and enhancer.OptionEvents) then return end
local L = FLT.L
local function spellsAt(level)
  local book = C_SpellBook
  if not (book and book.GetSpellBookItemLevelLearned and book.GetSpellBookItemType and book.GetSpellBookItemName) then return end
  local names, bank = {}, Enum.SpellBookSpellBank.Player
  for i = 1, book.GetNumSpellBookSkillLines() do
    local line = book.GetSpellBookSkillLineInfo(i)
    if line and not line.shouldHide and not line.offSpecID then
      for slot = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
        if book.GetSpellBookItemLevelLearned(slot, bank) == level and book.GetSpellBookItemType(slot, bank) == Enum.SpellBookItemType.FutureSpell then
          names[#names + 1] = book.GetSpellBookItemName(slot, bank)
        end
      end
    end
  end
  if #names > 0 then return L["Trainer: %s"]:format(table.concat(names, ", ")) end
end

enhancer.OptionEvents("levelNotice", "PLAYER_LEVEL_UP", function(_, _, level, health, power, _, _, strength, agility, stamina, intellect, spirit)
  local stats = {}
  local function gain(label, value)
    if label and value and value > 0 then stats[#stats + 1] = label .. " +" .. value end
  end
  gain(HEALTH, health)
  gain(_G[select(2, UnitPowerType("player"))], power)
  gain(SPELL_STAT1_NAME, strength)
  gain(SPELL_STAT2_NAME, agility)
  gain(SPELL_STAT3_NAME, stamina)
  gain(SPELL_STAT4_NAME, intellect)
  gain(SPELL_STAT5_NAME, spirit)
  local text = L["Level %d"]:format(level) .. "\n" .. table.concat(stats, "   ")
  local spells = spellsAt(level)
  enhancer.Notice("level", 285, spells and text .. "\n" .. spells or text, 9)
end)

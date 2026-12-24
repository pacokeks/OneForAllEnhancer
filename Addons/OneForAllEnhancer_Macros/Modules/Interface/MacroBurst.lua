local _, enhancer = ...
local M = enhancer.MacroLibrary
if not M then return end
local Q = enhancer.OneForAll.QoL
local data = enhancer.MacroBurstSpells
enhancer.MacroBurstSpells = nil

-- The burst macro: the cooldowns the player ticked, one line each, and a finishing spell. The choice is saved per class
-- as macroBurst[class] = { [spell ID or "trinket1"/"trinket2"] = true, finish = spell ID }.
local B = { NAME = "Burst OFAE" }
M.Burst = B

local function choice() return (Q.Get("macroBurst") or {})[M.PlayerClass()] or {} end
local function save(key, value)
  local all, mine = {}, {}
  for class, saved in pairs(Q.Get("macroBurst") or {}) do all[class] = saved end
  for k, v in pairs(choice()) do mine[k] = v end
  mine[key] = value
  all[M.PlayerClass()] = mine
  Q.Set("macroBurst", all)
end

function B.IsOn(key) return choice()[key] == true end
function B.Toggle(key) save(key, not B.IsOn(key) or nil) end
function B.SetFinish(id) save("finish", id or nil) end

-- Keys of everything this character can tick: learned cooldowns, then both trinkets.
function B.Options()
  local list = {}
  for _, class in ipairs({ M.PlayerClass(), "GENERAL" }) do
    for _, id in ipairs(data[class] or {}) do
      if M.Known(id) then list[#list + 1] = id end
    end
  end
  list[#list + 1] = "trinket1"
  list[#list + 1] = "trinket2"
  return list
end

-- Learned attacks for the last line, each once.
function B.Finishers()
  local list, seen = {}, {}
  for _, entry in ipairs(M.Entries()) do
    local id = entry.spells[1]
    if entry.class == M.PlayerClass() and not seen[id] and M.Known(id) then
      for _, key in ipairs(data.finish) do
        if entry.key == key then seen[id] = true; list[#list + 1] = id; break end
      end
    end
  end
  return list
end

function B.Finish()
  local id = choice().finish
  return id and M.Known(id) and id or nil
end

-- The macro text, or nil while nothing is ticked.
function B.Body()
  local lines, finish = {}, B.Finish()
  for _, key in ipairs(B.Options()) do
    if B.IsOn(key) then
      lines[#lines + 1] = key == "trinket1" and "/use 13" or key == "trinket2" and "/use 14" or "/cast " .. M.SpellName(key)
    end
  end
  if #lines == 0 then return nil end
  if finish then lines[#lines + 1] = "/cast [harm,nodead] " .. M.SpellName(finish) end
  table.insert(lines, 1, finish and "#showtooltip " .. M.SpellName(finish) or "#showtooltip")
  return table.concat(lines, "\n")
end

local _, enhancer = ...
local M = enhancer.MacroLibrary
if not M then return end
local FLT = enhancer.OneForAll
local Q = FLT.QoL

-- Carries character macros over to another character: macroSets[character key] = { name = , { name, icon, body }, ... }.
local T = {}
M.Transfer = T

local function store(key, set)
  local all = {}
  for k, v in pairs(Q.Get("macroSets") or {}) do all[k] = v end
  all[key] = set
  Q.Set("macroSets", all)
end

-- Saves this character's own macros in place of the ones saved before; returns how many.
function T.Save()
  local _, first, count = M.Slots()
  local name, surname = UnitName("player")
  local set = { name = surname and surname ~= "" and name .. " " .. surname or name }
  for index = first + 1, first + count do
    local macro, icon, body = GetMacroInfo(index)
    if macro then set[#set + 1] = { macro, icon, body or "" } end
  end
  store(FLT.CharKey(), set)
  return #set
end

function T.Delete(key) store(key, nil) end

-- { key, name, count, own } sorted by name
function T.List()
  local list = {}
  for key, set in pairs(Q.Get("macroSets") or {}) do
    list[#list + 1] = { key = key, name = set.name or key, count = #set, own = key == FLT.CharKey() }
  end
  table.sort(list, function(a, b) if a.name ~= b.name then return a.name < b.name end return a.key < b.key end)
  return list
end

-- Creates the saved macros here. Names that already exist stay untouched. Returns created, skipped, or nil and a reason (M.Locked).
function T.Load(key)
  if M.Locked() then return nil, M.Locked() end
  local created, skipped = 0, 0
  for _, macro in ipairs((Q.Get("macroSets") or {})[key] or {}) do
    local ok = not M.Find(macro[1], macro[3]) and M.Write(macro[1], macro[3], true, false, macro[2])
    if ok then created = created + 1 else skipped = skipped + 1 end
  end
  return created, skipped
end

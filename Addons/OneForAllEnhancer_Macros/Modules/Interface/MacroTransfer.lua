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
local function snapshot()
  local _, first, count = M.Slots()
  local name, surname = UnitName("player")
  local set = { name = surname and surname ~= "" and name .. " " .. surname or name }
  for index = first + 1, first + count do
    local macro, icon, body = GetMacroInfo(index)
    if macro then set[#set + 1] = { macro, icon, body or "" } end
  end
  return set
end

function T.Save()
  local set=snapshot()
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

local preview,apply
function T.Preview(key,load)
  if not Q.Get("macroPreview") then return load() end
  if InCombatLockdown() then return end
  local set=(Q.Get("macroSets") or {})[key]
  if not set then return end
  local lines={set.name or key}
  for _,m in ipairs(set) do
    local exists,same=M.Find(m[1],m[3])
    local status=not exists and "+" or same and "=" or "!"
    local spells={}
    for spell in m[3]:gmatch("/cast%s+([^\n;]+)") do
      spell=spell:gsub("^%b[]%s*",""):match("^%s*(.-)%s*$")
      local info=C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(spell)
      if not info or (IsPlayerSpell and not IsPlayerSpell(info.spellID)) then spells[#spells+1]=" ! "..spell end
    end
    lines[#lines+1]=status.." "..m[1]..table.concat(spells)
  end
  apply=function()
    if not Q.Get("macroPreview") or InCombatLockdown() or (Q.Get("macroSets") or {})[key]~=set then return end
    local id=FLT.CharKey()
    if not id or (M.Locked and M.Locked()) then return end
    local backup=snapshot()
    backup.name=backup.name.." · "..FLT.L["Backup"]
    if key~="backup:"..id then store("backup:"..id,backup) end
    load()
  end
  preview=preview or enhancer.TextReport(FLT.L["Profile preview"],nil,function() apply() end,FLT.L["Apply profile"])
  preview:Display(FLT.L["+ new   = present   ! check spell"].."\n"..table.concat(lines,"\n"))
end

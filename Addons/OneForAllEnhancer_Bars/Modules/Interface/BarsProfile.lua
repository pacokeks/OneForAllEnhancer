-- Named designs are shared. Each character keeps a private working copy on first edit.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local data = enhancer.BarsData
if not (FLT and FLT.QoL and data) then return end
local Q = FLT.QoL

local P = {}
-- shared by the Bars files; BarsUnlock.lua (the last one) removes it again
enhancer.BarsCore = { Profile = P }

local function copy(value)
  if type(value) ~= "table" then return value end
  local result = {}
  for key, inner in pairs(value) do result[key] = copy(inner) end
  return result
end

local fallbackChar = {} -- used while OneForAll's per-character table is missing
local function char()
  return enhancer.CharData(enhancer.Standalone and OneForAllEnhancerCharDB or OneForAllCharDB, "enhancerBars") or fallbackChar
end

local function stored() return Q.Get("barsProfiles") or {} end

local function changed(id, key)
  if P.onChange then P.onChange(id, key) end
end

-- Before Default was reserved a player could create a design with that name.
function P.Migrate()
  local all = stored()
  if all.Default then
    all = copy(all)
    local name, i = "Default (1)", 1
    while all[name] do i = i + 1; name = "Default (" .. i .. ")" end
    all[name], all.Default = all.Default, nil
    Q.Set("barsProfiles", all)
    Q.Set("barsLegacyDefault", name)
  end
  local c = char()
  if not c.designVersion then
    local old = Q.Get("barsLegacyDefault")
    if c.profile == "Default" and old and old ~= "" then c.profile = old end
    if not Q.Get("barsEnabled") and c.profile and (Q.Get("barsDefaultDesign") or "") == "" then
      c.previous, c.profile = c.profile, "Default"
    end
    c.designVersion = 1
  end
  -- Only replace untouched coordinates from the two earlier Default layouts.
  if c.designVersion < 3 then
    local layout = c.edits and c.edits.Default
    if layout then
      local function upgrade(id, x, y1, y2)
        local bar, preset = layout[id], data.presets.Default[id]
        local point = x == -300 and "BOTTOMRIGHT" or "BOTTOM"
        if not bar or bar.point ~= point or bar.x ~= x or (bar.y ~= y1 and bar.y ~= y2) then return end
        bar.point, bar.x, bar.y = preset.point, preset.x, preset.y
        bar.rightInset, bar.strip = nil, preset.strip
        if id == "xp" and bar.width == 580 then bar.width = preset.width end
        if id == "micro" and bar.padding == 0 then bar.padding = preset.padding end
      end
      upgrade(1, -281, 68, 96)
      upgrade(6, -281, 115, 149)
      upgrade(5, -281, 162, 196)
      upgrade("micro", -300, 38, 42)
      upgrade("bags", -300, 90, 96)
      upgrade("xp", -290, 22, 40)
      for _, id in ipairs({ "pet", "stance", "vehicle" }) do upgrade(id, data.presets.Default[id].x, 112, 144) end
    end
    c.designVersion = 3
  end
  if c.designVersion < 4 then
    local layout = c.edits and c.edits.Default
    if layout then
      local old = { [3] = { -50, 281 }, [4] = { -97, 281 }, [5] = { -600, 185 }, [6] = { -600, 138 } }
      for _, id in ipairs(data.ids) do
        local preset, prior = data.presets.Default[id], old[id]
        local bar = layout[id] or {}
        if id ~= 1 and (not bar.point or (prior and bar.point == preset.point and bar.x == prior[1] and bar.y == prior[2])) then
          bar.point, bar.x, bar.y = preset.point, preset.x, preset.y
          layout[id] = bar
        end
      end
    end
    c.designVersion = 4
  end
  -- Import the former profile-based switch only once.
  if c.enabled == nil then
    c.enabled = Q.Get("barsEnabled") == true or P.Active() ~= "Default" or Q.Get("barsDefaultDesign") == "Default"
  end
end

function P.Names()
  local names = {}
  for name in pairs(stored()) do
    if not P.IsPreset(name) then names[#names + 1] = name end
  end
  table.sort(names)
  table.insert(names, 1, "Leveling")
  table.insert(names, 1, "Default")
  return names
end

function P.IsPreset(name) return data.presets[name] ~= nil end
function P.Exists(name) return P.IsPreset(name) or stored()[name] ~= nil end

function P.Default()
  local name = Q.Get("barsDefaultDesign")
  if not name or name == "" then return Q.Get("barsEnabled") and "Leveling" or data.defaultProfile end
  return P.Exists(name) and name or data.defaultProfile
end

function P.Follows() return not P.Exists(char().profile) end
function P.Active()
  local name = char().profile
  return P.Exists(name) and name or P.Default()
end
function P.Enabled()
  return char().enabled == true
end

local function design(name)
  return stored()[name] or data.presets[name] or {}
end

local function layout(name)
  local c = char()
  return c.profile == name and c.edits and c.edits[name] or design(name)
end

function P.Option(key)
  local value = char()[key]
  if value == nil then return Q.Get(key) end
  return value
end

function P.SetOption(key, value)
  char()[key] = value
  if (key == "barsLockSpells" or key == "barsAllowCombatDrag") and P.onLock then P.onLock() end
end

-- Every setting of one bar in the active profile: saved values over the defaults. A bar without a saved position is
-- placed in a column left of the screen centre, so new bars do not cover each other.
function P.Bar(id, profile)
  local bar = copy(data.positions[id] or data.defaults)
  if data.positions[id] then bar.enabled, bar.scale, bar.alpha = true, 1, 1 end
  local saved=profile and char().edits and char().edits[profile] or layout(profile or P.Active())
  for key, value in pairs(saved[id] or {}) do bar[key] = value end
  -- Old Leveling copies stored the manager offset instead of the status frame origin.
  if id == "xp" and bar.point == "BOTTOMLEFT" and bar.x == 434.72 and bar.y == 15 then
    bar.x, bar.y = data.positions.xp.x, data.positions.xp.y
  end
  if not bar.point then
    local index = 1
    for i, other in ipairs(data.ids) do if other == id then index = i end end
    bar.point, bar.x, bar.y = "CENTER", -300, 300 - index * 45
  end
  return bar
end

local function edit(id, key, fn)
  local c, name = char(), P.Active()
  c.edits = c.edits or {}
  local first = c.profile ~= name or not c.edits[name]
  if first then c.edits[name] = copy(design(name)) end
  c.profile = name
  local profile = c.edits[name]
  profile[id] = profile[id] or {}
  fn(profile[id])
  changed(id, key)
  if first and P.onFirstEdit then P.onFirstEdit() end
  return true
end

function P.SetBar(id, key, value)
  return edit(id, key, function(bar) bar[key] = value end)
end

function P.SetPosition(id, point, x, y)
  return edit(id, "position", function(bar) bar.point, bar.x, bar.y, bar.rightInset = point, x, y, nil end)
end

function P.Select(name)
  if name ~= nil and not P.Exists(name) then return false end
  local c = char()
  c.profile = name
  changed()
  return true
end

function P.Enable(on)
  char().enabled = on
  changed()
  return true
end

function P.HasEdits()
  local c = char()
  return c.profile == P.Active() and c.edits and c.edits[c.profile] ~= nil or false
end

function P.SetDefault(name)
  if not P.Exists(name) then return false end
  Q.Set("barsDefaultDesign", name)
  if P.Follows() then changed() end
  return true
end

function P.New(name, source)
  if type(name) ~= "string" then return false end
  name = name:match("^%s*(.-)%s*$")
  if name == "" or P.Exists(name) or (source and not P.Exists(source)) then return false end
  local all = copy(stored())
  all[name] = copy(source and design(source) or layout(P.Active()))
  Q.Set("barsProfiles", all)
  return P.Select(name)
end

function P.Save()
  local name = P.Active()
  if P.IsPreset(name) then return false end
  local all = copy(stored())
  all[name] = copy(layout(name))
  Q.Set("barsProfiles", all)
  return P.Reset()
end

function P.Reset()
  local c, name = char(), P.Active()
  if c.profile == name and c.edits then c.edits[name] = nil end
  changed()
  return true
end

function P.Delete(name)
  if not P.Exists(name) or P.IsPreset(name) then return false end
  local c, all = char(), copy(stored())
  if P.Default() == name then Q.Set("barsDefaultDesign", "Default") end
  all[name] = nil
  Q.Set("barsProfiles", all)
  if c.edits then c.edits[name] = nil end
  if c.profile == name then c.profile = nil end
  changed()
  return true
end

function P.Differences(profile)
  local lines={}
  for _,id in ipairs(data.ids) do
    local old,new=P.Bar(id),P.Bar(id,profile)
    for i=1,12 do
      local slot=(id-1)*12+i
      local was,now=old.enabled and i<=(old.buttons or 12),new.enabled and i<=(new.buttons or 12)
      local kind,value=GetActionInfo(slot)
      local missing=now and ((kind=="spell" and value and IsPlayerSpell and not IsPlayerSpell(value))
        or (kind=="macro" and not (value and GetMacroInfo(value))))
      if was~=now or missing then
        local cmd=data.command[id] and data.command[id]..i or "CLICK OFAEBarsButton"..slot..":LeftButton"
        local one,two=GetBindingKey(cmd)
        local keys=table.concat({one,two},"/")
        local action=kind=="macro" and value and GetMacroInfo(value) or kind=="spell" and value and C_Spell and C_Spell.GetSpellName(value)
        lines[#lines+1]=("%s #%d   %s   %s"):format(missing and "!" or now and "+" or "-",slot,keys~="" and keys or "-",action or value or "-")
      end
    end
  end
  return table.concat(lines,"\n")
end

local preview, apply
function P.Choose(name,done,change)
  local function selectProfile()
    if InCombatLockdown() then return end
    local backup
    if Q.Get("barsPreview") then
      backup=copy({profile=char().profile,edits=char().edits})
      if change==P.SetDefault then backup.default=Q.Get("barsDefaultDesign") or "" end
    end
    if (change or P.Select)(name) then
      if backup then char().beforeProfile=backup end
      done()
    end
  end
  if not Q.Get("barsPreview") then return selectProfile() end
  if InCombatLockdown() then return end
  local target=name or P.Default()
  local diff=P.Differences(target)
  apply=function()
    if not InCombatLockdown() and Q.Get("barsPreview") and P.Exists(target)
      and (name or P.Default())==target and diff==P.Differences(target) then selectProfile() end
  end
  preview=preview or enhancer.TextReport(FLT.L["Profile preview"],nil,function() apply() end,FLT.L["Apply profile"])
  preview:Display(target.."\n"..FLT.L["+ shown   - hidden   ! missing"].."\n"..diff)
end
function P.Undo()
  local c=char()
  if not c.beforeProfile or InCombatLockdown() then return end
  if c.beforeProfile.default then Q.Set("barsDefaultDesign",c.beforeProfile.default) end
  c.profile,c.edits=c.beforeProfile.profile,c.beforeProfile.edits
  c.beforeProfile=nil
  changed()
end

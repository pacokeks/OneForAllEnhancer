local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.QoL and H) then return end
local Q = FLT.QoL

-- Which units get a bar, in which order. Members are read through `api` (the WoW globals by default, a fake in the
-- tests). Each entry: { unit, section, group, name, class, player }.

local function plain(value) -- secret values (WoW Forever, in combat) cannot be compared: treat them as unknown
  if FLT.IsSecret and FLT.IsSecret(value) then return nil end
  return value
end

-- The group as a list of { unit, group, name, class, tank, healer }; the player is always the first entry.
function H.Members(api)
  api = api or _G
  local list = {}
  local function add(unit, group, tank)
    local name = plain(api.UnitName(unit))
    local _, class = api.UnitClass(unit)
    local role = api.UnitGroupRolesAssigned and plain(api.UnitGroupRolesAssigned(unit))
    if not tank and api.GetPartyAssignment then tank = plain(api.GetPartyAssignment("MAINTANK", unit)) and true end
    list[#list + 1] = { unit = unit, group = group or 1, name = name or unit, class = plain(class),
      tank = tank and true or role == "TANK", healer = role == "HEALER" }
  end
  list.myGroup = 1
  if api.IsInRaid() then
    local others = {}
    for i = 1, (api.GetNumGroupMembers() or 0) do
      local unit = "raid" .. i
      local _, _, subgroup, _, _, _, _, _, _, role = api.GetRaidRosterInfo(i)
      if api.UnitIsUnit(unit, "player") then
        list.myGroup = subgroup or 1
        add("player", subgroup, role == "MAINTANK") -- the own bar always uses "player", as in a party or solo
      else
        others[#others + 1] = { unit, subgroup, role == "MAINTANK" }
      end
    end
    for _, entry in ipairs(others) do add(entry[1], entry[2], entry[3]) end
  else
    add("player", 1)
    for i = 1, 4 do
      if api.UnitExists("party" .. i) then add("party" .. i, 1) end
    end
  end
  return list
end

-- Sorting inside a section: by raid group, name or class, the player first when asked.
local function sorter(mode, playerFirst)
  return function(a, b)
    if playerFirst and a.player ~= b.player then return a.player end
    if mode == "group" and a.group ~= b.group then return a.group < b.group end
    if mode == "class" and (a.class or "") ~= (b.class or "") then return (a.class or "") < (b.class or "") end
    if a.name ~= b.name then return a.name < b.name end
    return a.unit < b.unit
  end
end

local function petOf(unit)
  if unit == "player" then return "pet" end
  local kind, n = unit:match("^(%a+)(%d+)$")
  return kind and (kind .. "pet" .. n)
end

local SECTION_TESTS = {
  { "healerSelf", function(m) return m.unit == "player" end },
  { "healerTanks", function(m) return m.tank end },
  { "healerHealers", function(m) return m.healer end },
  { "healerGroup", function(m, mine) return m.group == mine end },
  { "healerRaid", function() return true end },
}
local FOLLOWERS = { { "healerTarget", "target" }, { "healerTargetTarget", "targettarget" },
  { "healerFocus", "focus" }, { "healerFocusTarget", "focustarget" } }

-- The bars to show. get(key) reads a setting (Q.Get by default).
function H.Roster(api, get)
  api, get = api or _G, get or Q.Get
  local grouped = api.IsInRaid() or (api.GetNumGroupMembers() or 0) > 0
  if not grouped and not get("healerSolo") then return {} end
  local members = H.Members(api)
  local shown, result = {}, {}
  local sort = sorter(get("healerSort"), get("healerPlayerFirst"))
  for _, test in ipairs(SECTION_TESTS) do
    if get(test[1]) then
      local picked = {}
      for _, m in ipairs(members) do
        if not shown[m.unit] and test[2](m, members.myGroup) then
          shown[m.unit] = true
          picked[#picked + 1] = { unit = m.unit, section = test[1], group = m.group, name = m.name, class = m.class,
            player = m.unit == "player" }
        end
      end
      table.sort(picked, sort)
      for _, entry in ipairs(picked) do result[#result + 1] = entry end
    end
  end
  if get("healerPets") then
    for _, m in ipairs(members) do
      local pet = petOf(m.unit)
      if pet and api.UnitExists(pet) then
        result[#result + 1] = { unit = pet, owner = m.unit, section = "healerPets", group = m.group, name = plain(api.UnitName(pet)) or pet }
      end
    end
  end
  -- these follow the player's choice in combat by themselves (the button's unit token stays the same)
  for _, follower in ipairs(FOLLOWERS) do
    if get(follower[1]) then result[#result + 1] = { unit = follower[2], section = follower[1], group = 0, name = follower[2] } end
  end
  return result
end

-- Free group slots that get a hidden button out of combat, so a player who joins during combat shows up at once (the
-- client shows a watched unit button by itself when its unit appears). Party: party1-4, raid: raid1-40, minus the
-- tokens in use or taken.
function H.Reserves(roster, api, get)
  api, get = api or _G, get or Q.Get
  local raid = api.IsInRaid()
  if #roster == 0 or not (get("healerRaid") or (not raid and get("healerGroup"))) then return {} end
  local used, list = {}, {}
  for _, entry in ipairs(roster) do used[entry.unit] = true end
  for i = 1, raid and 40 or 4 do
    local unit = (raid and "raid" or "party") .. i
    if not used[unit] and not api.UnitExists(unit) then
      list[#list + 1] = { unit = unit, section = raid and "healerRaid" or "healerGroup", group = 9, reserve = true }
    end
  end
  return list
end

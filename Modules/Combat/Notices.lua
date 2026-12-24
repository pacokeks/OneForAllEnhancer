local _, enhancer = ...
local FLT = enhancer.OneForAll
local watch, show = enhancer.OptionEvents, enhancer.Notice
if not (FLT and FLT.QoL and watch and show and C_Timer) then return end
local L, Q = FLT.L, FLT.QoL

local function status(key, offset, events, read)
  local previous
  local function update()
    local message = Q.Get(key) and read() or nil
    if message ~= previous then show(key, offset, message); previous = message end
  end
  watch(key, events, update, update)
end
status("restIndicator", 104, "PLAYER_UPDATE_RESTING PLAYER_ENTERING_WORLD", function()
  if IsResting() then return L["Resting"] end
end)
status("talentAlert", 200, "PLAYER_ENTERING_WORLD PLAYER_TALENT_UPDATE PLAYER_LEVEL_CHANGED PLAYER_REGEN_ENABLED PLAYER_REGEN_DISABLED", function()
  if InCombatLockdown() then return end
  if C_SpecializationInfo and C_SpecializationInfo.CanPlayerUseTalentUI and not C_SpecializationInfo.CanPlayerUseTalentUI() then return end
  if C_ClassTalents and C_ClassTalents.HasUnspentTalentPoints and C_ClassTalents.HasUnspentTalentPoints()
      or GetUnspentTalentPoints and GetUnspentTalentPoints() > 0 then return L["Unspent talent points"] end
end)
status("legacyAlert", 224, "PLAYER_ENTERING_WORLD TRAIT_TREE_CURRENCY_INFO_UPDATED TRAIT_CONFIG_UPDATED MAJOR_FACTION_RENOWN_LEVEL_CHANGED PLAYER_REGEN_ENABLED PLAYER_REGEN_DISABLED", function()
  local data = Constants and Constants.LegacyConsts
  if InCombatLockdown() or not (data and C_MajorFactions and C_Traits) then return end
  local tree = data.LEGACY_TREE_PROFESSIONS_ID
  if not tree or (C_MajorFactions.GetCurrentRenownLevel(data.LEGACY_REWARD_TRACK_FACTION_ID) or 0) <= 0 then return end
  local id = C_Traits.GetConfigIDByTreeID(tree)
  local currencies = id and C_Traits.GetTreeCurrencyInfo(id, tree, false)
  local count = currencies and currencies[1] and currencies[1].quantity
  if count and count > 0 then return L["Legacy points available: %d"]:format(count) end
end)
watch("combatAlert", "PLAYER_REGEN_DISABLED PLAYER_REGEN_ENABLED", function(_, event)
  show("combatAlert", 128, event == "PLAYER_REGEN_DISABLED" and L["Entering combat"] or L["Leaving combat"], 2)
end)

local dead = {}
local icons = { TANK = "tank", HEALER = "healer", DAMAGER = "dps" }
local function roster()
  wipe(dead)
  if not Q.Get("deathAlert") then return end
  local raid = IsInRaid()
  for i = 1, raid and GetNumGroupMembers() or GetNumSubgroupMembers() do
    local unit = (raid and "raid" or "party") .. i
    if UnitExists(unit) and not UnitIsUnit(unit, "player") then
      local state = UnitIsDeadOrGhost(unit)
      if not FLT.IsSecret(state) then dead[unit] = state and true or false end
    end
  end
end
watch("deathAlert", "PLAYER_ENTERING_WORLD GROUP_ROSTER_UPDATE UNIT_HEALTH UNIT_FLAGS", function(_, event, unit)
  if event == "PLAYER_ENTERING_WORLD" or event == "GROUP_ROSTER_UPDATE" then roster(); return end
  if dead[unit] == nil or not UnitIsConnected(unit) then return end
  local was = dead[unit]
  local now = UnitIsDeadOrGhost(unit)
  if FLT.IsSecret(now) then return end
  dead[unit] = now and true or false
  if was or not now or UnitIsFeignDeath and UnitIsFeignDeath(unit) then return end
  local name, surname = UnitName(unit)
  if FLT.IsSecret(name, surname) or not name then return end
  if surname and surname ~= "" then name = name .. " " .. surname end
  if Q.Get("deathRole") and UnitGroupRolesAssigned then
    local role = UnitGroupRolesAssigned(unit)
    if not FLT.IsSecret(role) and icons[role] then name = "|A:roleicon-tiny-" .. icons[role] .. ":16:16|a " .. name end
  end
  show("deathAlert", 152, L["%s died"]:format(name), 4)
  if Q.Get("deathSound") then PlaySound(SOUNDKIT.RAID_WARNING, "Master") end
end, roster)

local timer
-- Item range checks give an interval. An unavailable check provides no bound.
local ranges = {{10699, 10}, {10645, 20}, {13289, 25}, {835, 30}, {18640, 40}}
local last
local function distance()
  local low, high = 0
  if UnitExists("target") and not UnitIsUnit("target", "player") then
    if UnitDistanceSquared then
      local squared, valid = UnitDistanceSquared("target")
      if not FLT.IsSecret(squared, valid) and valid and squared then low, high = math.floor(math.sqrt(squared) + 0.5), 0 end
    end
    if not high and C_Item and C_Item.IsItemInRange then
      for _, item in ipairs(ranges) do
        local within = C_Item.IsItemInRange(item[1], "target")
        if not FLT.IsSecret(within) and within ~= nil then
          if within == true or within == 1 then high = item[2]; break end
          low = item[2]
        end
      end
    end
  end
  local value
  if high == 0 then value = tostring(low)
  elseif high then value = low .. "–" .. high
  elseif low > 0 then value = low .. "+" end
  if last ~= value then
    last = value
    show("distance", 80, value and L["Target: %s yd"]:format(value))
  end
end
local function track()
  if timer then timer:Cancel(); timer = nil end
  if Q.Get("targetRange") and UnitExists("target") then
    distance()
    timer = C_Timer.NewTicker(0.35, distance)
  else last = nil; show("distance", 80) end
end
watch("targetRange", "PLAYER_TARGET_CHANGED PLAYER_ENTERING_WORLD", track, track)

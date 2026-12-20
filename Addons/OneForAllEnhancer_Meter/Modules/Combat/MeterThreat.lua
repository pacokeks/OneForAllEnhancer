local _, enhancer = ...
local FLT, core = enhancer.OneForAll, enhancer.MeterCore
if not (FLT and FLT.QoL and core) then return end
local Q, L, secret = FLT.QoL, FLT.L, core.secret
-- NPC IDs mapped to the ability that temporarily removes the tank.
local bosses = { [15687] = 29425, [22948] = 40491, [25165] = 45256 }

local function tracked()
  if Q.Get("meterThreatFocus") and UnitExists("focus") then return "focus" end
  return "target"
end

local function roster(target)
  local people, me, tank = {}
  local function add(unit, pet)
    if not UnitExists(unit) then return end
    local first, last = UnitName(unit)
    if secret(first) or secret(last) or not first then return end
    local holding, status, scaled, raw, amount = UnitDetailedThreatSituation(unit, target)
    if secret(holding) or secret(status) or secret(scaled) or secret(raw) or secret(amount) then return end
    if not status then holding, scaled, raw, amount = false, 0, 0, 0 end
    if holding then raw = 100 end
    if type(scaled) ~= "number" or type(raw) ~= "number" or type(amount) ~= "number" then return end
    local name = last and last ~= "" and first .. " " .. last or first
    local _, class = UnitClass(unit)
    local p = { name = name, class = class, pet = pet, amount = amount, raw = raw, scaled = scaled,
      tank = holding, unit = unit }
    people[#people + 1] = p
    if holding then tank = p end
    if unit == "player" or (not pet and UnitIsUnit(unit, "player")) then me = p end
  end
  local size = GetNumGroupMembers()
  if IsInRaid() then
    local group
    if Q.Get("meterThreatSubgroup") then
      for i = 1, size do
        if UnitIsUnit("raid" .. i, "player") then group = select(3, GetRaidRosterInfo(i)); break end
      end
    end
    for i = 1, size do
      if not group or group == select(3, GetRaidRosterInfo(i)) then add("raid" .. i) end
    end
  else
    add("player")
    local pets = Q.Get("meterThreatPets")
    if size == 0 or pets then add("pet", true) end
    for i = 1, size - 1 do
      add("party" .. i)
      if pets then add("partypet" .. i, true) end
    end
  end
  return people, me, tank
end

local function fighting()
  local active = UnitAffectingCombat and UnitAffectingCombat("player")
  return not secret(active) and active
end

local function sample()
  if not UnitDetailedThreatSituation or not fighting() then return {}, 100 end
  local target = tracked()
  if not UnitExists(target) then return {}, 100 end
  local friendly = UnitIsFriend("player", target)
  if secret(friendly) or friendly then return {}, 100 end
  local guid = UnitGUID(target)
  if secret(guid) then guid = nil end
  local spell = Q.Get("meterThreatGouge") and guid and bosses[tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)"))]
  local absolute = spell or Q.Get("meterThreatAbsolute")
  local people, me, tank = roster(target)
  local key = absolute and "amount" or "scaled"
  table.sort(people, function(a, b)
    if a[key] == b[key] then return a.unit < b.unit end
    return a[key] > b[key]
  end)
  local first = people[1]
  if not first or first.raw < 1 then return {}, 100 end
  local base = first.amount * 100 / first.raw
  local pull = Q.Get("meterThreatPull")
  local top = absolute and math.max(first.raw, pull and 130 or 100) or 100
  local rows, rival = {}, people[1]
  if rival == tank then rival = people[2] end
  for i, p in ipairs(people) do
    p.rank, p.mine = i, p == me
    p.total = absolute and p.raw or p.scaled
    rows[i] = p
  end
  -- Insert reference lines without changing player ranks.
  local function line(name, percent, icon, isTank)
    local pos = 1
    while rows[pos] and rows[pos].total >= percent do pos = pos + 1 end
    local row = { name = name, total = percent, amount = base * percent / 100, icon = icon, tank = isTank }
    table.insert(rows, pos, row)
    return row
  end
  if not tank then tank = line(L["Current Tank"], 100, 132362, true) end
  tank.risk = rival and rival.total or 0
  if absolute then
    if pull then
      line(L["Ranged pull at"], 130, 135490)
      line(L["Melee pull at"], 110, 135274)
    end
    if spell and rival and rival.amount > 0 and base > 0 then
      local name, icon = core.SpellInfo(spell)
      if name then line(L["%s pull at"]:format(name), rival.amount / 1.1 * 100 / base, icon) end
    end
  elseif pull and me and not me.tank and me.scaled > 0 then
    table.insert(rows, 1, { name = L["You pull at"], total = me.scaled, percent = 100 - me.scaled,
      amount = me.amount * (100 - me.scaled) / me.scaled, plus = true, icon = 132347 })
  end
  return rows, top, me, guid
end

local cached, maximum, player, ticker, interval, warned
function core.ThreatRows(fit)
  local rows, top, me = cached, maximum, player
  if not rows then rows, top, me = sample() end
  if fit and fit > 0 and me and me.scaled > 0.1 and #rows > fit then
    for i = 1, fit do if rows[i] == me then return rows, top end end
    local visible = {}
    for i = 1, fit - 1 do visible[i] = rows[i] end
    -- TinyThreat pins personal aggro risk even in an absolute display.
    local pinned = {}
    for key, value in pairs(me) do pinned[key] = value end
    pinned.total, pinned.fill = me.scaled, me.scaled * top / 100
    visible[fit] = pinned
    return visible, top
  end
  return rows, top
end

local function refreshWindows()
  for _, win in pairs(core.windows) do
    if core.Mode(win.cfg).key == "threat" then win:Refresh() end
  end
end

local function update()
  local guid
  cached, maximum, player, guid = sample()
  if warned ~= guid then warned = nil end
  if not (Q.Get("meterThreatSound") and player and guid) or player.tank or player.scaled < 80
      or (UnitGroupRolesAssigned and UnitGroupRolesAssigned("player") == "TANK") then
    warned = nil
  elseif player.scaled >= 90 and warned ~= guid then
    warned = guid
    if PlaySound then PlaySound(SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master") end
  end
  refreshWindows()
end

function core.SyncThreat(force)
  local speed
  if core.windows and Q.Get("meterEnabled") and UnitDetailedThreatSituation and C_Timer and C_Timer.NewTicker then
    for _, win in pairs(core.windows) do
      if core.Mode(win.cfg).key == "threat" and win.frame:IsShown() and fighting() then
        speed = math.max(0.2, math.min(3, tonumber(Q.Get("meterThreatSpeed")) or 1))
        break
      end
    end
  end
  if interval ~= speed then
    if ticker then ticker:Cancel() end
    ticker, interval, cached, player = nil, speed, nil, nil
    if speed then
      ticker = C_Timer.NewTicker(speed, update)
      force = true
    else
      warned = nil
      if Q.Get("meterEnabled") then refreshWindows() end
    end
  end
  if speed and force then update() end
end

if Q.On then
  for _, suffix in ipairs({ "Speed", "Absolute", "Focus", "Pull", "Subgroup", "Pets", "Gouge", "Sound" }) do
    Q.On("meterThreat" .. suffix, function() core.SyncThreat(true) end)
  end
end

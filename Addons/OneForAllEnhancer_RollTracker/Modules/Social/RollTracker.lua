local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.L and RANDOM_ROLL_RESULT) then return end
local Q, L = FLT.QoL, FLT.L

-- Roll Tracker: collects /roll results of the group, sorts them and announces the winner.
local RT = { rolls = {}, names = {}, undoRolls = {}, undoNames = {}, appliers = {} }
enhancer.RollTracker = RT

RT.PREFIX = "RT: "
RT.PREFIX_START = "RT.StartRoll: " -- other trackers clear or open their window when a roll starts
-- Start lines we react to: ours and RollTracker Classic Z's.
local START_PREFIXES = { RT.PREFIX_START, "RTC.StartRoll: " }
RT.ICON_DICE = "Interface\\Buttons\\UI-GroupLoot-Dice-Up"

function RT.Enabled() return Q.Get("rollTracker") and true or false end

-- A Lua pattern from one of the client's format strings (%s / %d), so every client language works.
function RT.Pattern(format, greedy)
  local pattern = format:gsub("%%%d%$", "%%"):gsub("([%(%)%.%[%]%+%-%*%?%^%$])", "%%%1")
  pattern = pattern:gsub("%%s", greedy and "(.+)" or "(.-)"):gsub("%%d", "(%%d+)")
  return "^" .. pattern .. "$"
end
local rollPattern = RT.Pattern(RANDOM_ROLL_RESULT)

local function changed() if RT.Refresh then RT.Refresh() end end
local function info(text) DEFAULT_CHAT_FRAME:AddMessage(RT.PREFIX .. text, 1, 1, 1) end
RT.Info = info

-- Party, raid or instance chat; alone only a local line.
function RT.Channel()
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not IsInGroup(LE_PARTY_CATEGORY_HOME) then
    return "INSTANCE_CHAT"
  end
  if IsInRaid() then return "RAID" end
  if IsInGroup() then return "PARTY" end
end
function RT.Chat(text)
  if not text or text == "" then return end
  local channel = RT.Channel()
  if channel then SendChatMessage(text, channel) else DEFAULT_CHAT_FRAME:AddMessage(text, 1, 1, 1) end
end

-- Tracking allowed in this kind of zone (settings "When to track").
local ZONE_KEYS = { none = "rollWorld", pvp = "rollPvP", arena = "rollPvP", party = "rollDungeon", scenario = "rollDungeon", raid = "rollRaid" }
function RT.AllowedHere()
  local _, kind = IsInInstance()
  return Q.Get(ZONE_KEYS[kind or "none"] or "rollWorld") and true or false
end

-- The group: { name, class, rank } for every member (with you), and the same keyed by name.
-- In a raid every raid slot (you included), otherwise you and the party slots; empty slots have no name.
local function groupUnits()
  local units = {}
  if IsInRaid() then
    for slot = 1, tonumber(MAX_RAID_MEMBERS) or 40 do units[slot] = "raid" .. slot end
  else
    units[1] = "player"
    for slot = 1, tonumber(MAX_PARTY_MEMBERS) or 4 do units[slot + 1] = "party" .. slot end
  end
  return units
end

function RT.GroupList(byClass)
  local list, byName, units = {}, {}, groupUnits()
  local myGuild = IsInGuild() and GetGuildInfo("player")
  for _, unit in ipairs(units) do
    local name = GetUnitName(unit)
    if name then
      local _, class = UnitClass(unit)
      local guild, rank = GetGuildInfo(unit)
      local text = ""
      if guild and rank then text = guild == myGuild and "<" .. rank .. ">" or "<" .. guild .. " / " .. rank .. ">" end
      local entry = { name = name, class = class, rank = text }
      list[#list + 1] = entry
      byName[name] = entry
    end
  end
  if byClass then
    table.sort(list, function(a, b)
      local ca, cb = a.class or "", b.class or ""
      return ca < cb or (ca == cb and a.name < b.name)
    end)
  end
  return list, byName
end

-- Members who have not rolled yet (empty outside a group).
function RT.Missing()
  local missing = {}
  if not (IsInGroup() or IsInRaid()) then return missing end
  for _, member in ipairs((RT.GroupList())) do
    if not RT.names[member.name] or RT.names[member.name] == 0 then missing[#missing + 1] = member end
  end
  return missing
end

function RT.Sorted(highFirst)
  table.sort(RT.rolls, function(a, b)
    if highFirst then return a.roll > b.roll end
    return a.roll < b.roll
  end)
  return RT.rolls
end

local function inRange(low, high) return low == 1 and high == 100 end
local function offSpec(roll) return roll.roll == 0 or (roll.low == 1 and roll.high == 99) end
RT.IsOffSpec = offSpec

-- Countdown -----------------------------------------------------------------------------------------------------------------
local ticker, lastSecond
-- The number to post now: whole seconds left, above 5 only full tens (30, 20, 10, 5, 4, 3 …).
local function shownSecond()
  local left = math.floor(RT.countdown - GetTime() + 0.999) -- whole seconds, a millisecond of tolerance
  return left > 5 and math.ceil(left / 10) * 10 or left
end
local function tick()
  if not RT.countdown then return end
  local second = shownSecond()
  if second == lastSecond then return end
  lastSecond = second
  if second > 0 then
    RT.Chat(RT.PREFIX .. second)
  else
    RT.AnnounceButton()
    RT.lastItem = nil
  end
end
function RT.StopCountdown()
  RT.countdown, lastSecond = nil, nil
  if ticker then ticker:Cancel(); ticker = nil end
end
function RT.StartCountdown(seconds)
  seconds = tonumber(seconds) or Q.Get("rollCountdown") or 5
  RT.countdown = math.max(RT.countdown or 0, GetTime() + seconds)
  if not ticker then ticker = C_Timer.NewTicker(0.1, tick) end
  tick()
end

-- Rolls ---------------------------------------------------------------------------------------------------------------------
-- Our own /roll 1-<group size> after RT.RaidRoll: names the member at that place and ends the raid roll.
local function finishRaidRoll(name, roll, low, high)
  local members = RT.raidRoll
  if not (members and name == GetUnitName("player") and low == 1 and high == #members) then return false end
  RT.raidRoll = nil
  local member = members[roll]
  RT.Chat(RT.PREFIX .. L["%s won. (%d)"]:format(member and member.name or "?", roll))
  return true
end

-- A roll counts unless it repeats a player (when that is ignored) or its range is not allowed.
local function accepted(name, low, high)
  if Q.Get("rollIgnoreDouble") and (RT.names[name] or 0) > 0 then return false end
  if Q.Get("rollMainOff") then return low == 1 and (high == 100 or high == 99) end
  return not Q.Get("rollRejectBounds") or inRange(low, high)
end

function RT.AddRoll(name, roll, low, high)
  roll, low, high = tonumber(roll), tonumber(low), tonumber(high)
  if not (name and roll and low and high) then return end
  if finishRaidRoll(name, roll, low, high) or not RT.AllowedHere() then return end
  if not accepted(name, low, high) then
    info(L["Ignoring %s's roll of %d (%d-%d)."]:format(name, roll, low, high))
    return
  end
  if Q.Get("rollPromote69") and roll == 69 then roll = 101 end
  RT.names[name] = (RT.names[name] or 0) + 1
  RT.rolls[#RT.rolls + 1] = { name = name, roll = roll, low = low, high = high, count = RT.names[name] }
  if Q.Get("rollTrackerAutoOpen") and RT.Show then RT.Show("rolls") end
  changed()
  if Q.Get("rollAutoAnnounce") and (IsInGroup() or IsInRaid()) and #RT.Missing() == 0 then
    RT.AnnounceButton()
  elseif RT.countdown then
    RT.StartCountdown(Q.Get("rollCountdownRefresh"))
  end
end

function RT.Clear()
  if #RT.rolls > 0 then
    RT.undoRolls, RT.undoNames = RT.rolls, RT.names
    RT.rolls, RT.names = {}, {}
  end
  changed()
end
function RT.Undo()
  if #RT.undoRolls == 0 then return end
  RT.rolls, RT.names = RT.undoRolls, RT.undoNames
  RT.undoRolls, RT.undoNames = {}, {}
  changed()
end
function RT.CanUndo() return #RT.rolls == 0 and #RT.undoRolls > 0 end

-- The top value of rolls sorted high first and everyone who rolled it; a 0 (pass) never wins.
local function topRolls(rolls)
  local best, names = rolls[1] and rolls[1].roll or 0, {}
  if best == 0 then return best, names end
  for _, roll in ipairs(rolls) do
    if roll.roll ~= best then break end
    names[#names + 1] = roll.name
  end
  return best, names
end

-- The chat lines of an announcement; RT.Announce sends them.
function RT.AnnounceLines(count)
  count = tonumber(count) or Q.Get("rollAnnounceList") or 1
  if count == 1 then count = 0 end -- one line names the winner already
  local sorted, ignoreDouble = RT.Sorted(true), Q.Get("rollAnnounceIgnoreDouble")
  local function pick(test)
    local picked = {}
    for _, roll in ipairs(sorted) do
      if (not ignoreDouble or roll.count == 1) and test(roll) then picked[#picked + 1] = roll end
    end
    return picked
  end
  local list = {}
  local function addToList(rolls) -- the list shares `count` between main and off spec
    for _, roll in ipairs(rolls) do
      if count <= 0 then return end
      count = count - 1
      list[#list + 1] = ("%d %s (%d-%d)"):format(roll.roll, roll.name, roll.low, roll.high)
    end
  end
  local best, names, prefix
  if Q.Get("rollMainOff") then
    local main = pick(function(roll) return roll.roll > 0 and inRange(roll.low, roll.high) end)
    best, names = topRolls(main)
    addToList(main)
    prefix = L["Main Spec"] .. "! "
    if #names == 0 then
      local off = pick(offSpec)
      best, names = topRolls(off)
      addToList(off)
      prefix = L["Off Spec"] .. "! "
    end
  else
    local rejectBounds = Q.Get("rollAnnounceRejectBounds")
    local rolls = pick(function(roll) return not rejectBounds or inRange(roll.low, roll.high) end)
    best, names = topRolls(rolls)
    addToList(rolls)
    prefix = ""
  end
  local who, item, text = table.concat(names, ", "), RT.lastItem, nil
  if #names == 1 then
    text = item and L["%s won %s with a roll of %d."]:format(who, item, best) or L["%s won with a roll of %d."]:format(who, best)
  elseif #names > 1 then
    text = item and L["Tie, %s won %s with a roll of %d."]:format(who, item, best) or L["Tie, %s won with a roll of %d."]:format(who, best)
  elseif RT.countdown then
    prefix, text = "", L["No rolls"]
  end
  local lines = {}
  if text then lines[1] = RT.PREFIX .. prefix .. text end
  for _, line in ipairs(list) do lines[#lines + 1] = line end
  return lines
end
function RT.Announce(count)
  for _, line in ipairs(RT.AnnounceLines(count)) do RT.Chat(line) end
  RT.StopCountdown()
  changed()
end

function RT.NotRolled()
  local names = {}
  for _, member in ipairs(RT.Missing()) do names[#names + 1] = member.name end
  if #names == 0 then return end
  RT.Chat(RT.PREFIX .. L["The following people still need to roll or say '%s'"]:format(L["pass"]))
  RT.Chat(table.concat(names, ", "))
end

function RT.StartRoll(item)
  if item and item:match("^%s*$") then item = nil end
  if RT.Show then RT.Show("rolls") end
  RT.Clear()
  local text = Q.Get("rollMainOff") and L["New roll starting now! Type '/roll' for MS, '/roll 99' for OS or '%s'"]
    or L["New roll starting now! Type '/roll' or '%s'"]
  RT.Chat(RT.PREFIX_START .. text:format(L["pass"]))
  if item then
    RT.Chat(RT.PREFIX .. L["Next item: %s"]:format(item))
    if Q.Get("rollAutoCountdown") then
      RT.lastItem = item
      RT.StartCountdown()
    end
  end
  RT.Chat("==============================")
end

function RT.RaidRoll()
  RT.raidRoll = RT.GroupList(true)
  RandomRoll(1, #RT.raidRoll)
end
function RT.RaidRollList()
  for index, member in ipairs((RT.GroupList(true))) do RT.Chat(index .. ". " .. member.name) end
end

-- Window buttons.
function RT.Roll() RandomRoll(1, 100) end
function RT.OffSpec() RandomRoll(1, 99) end
function RT.Pass() RT.Chat(L["pass"]) end
function RT.AnnounceButton()
  RT.Announce()
  if Q.Get("rollClearOnAnnounce") then RT.Clear() end
  if Q.Get("rollCloseOnAnnounce") and RT.Hide then RT.Hide() end
end
function RT.ClearButton()
  if #RT.rolls > 0 then
    RT.Clear()
    if Q.Get("rollCloseOnClear") and RT.Hide then RT.Hide() end
  else
    RT.Undo()
  end
end
function RT.CloseButton()
  if RT.Hide then RT.Hide() end
  if Q.Get("rollClearOnClose") then RT.Clear() end
end

-- Events --------------------------------------------------------------------------------------------------------------------
local function plain(text) if FLT.Str then return FLT.Str(text) end return type(text) == "string" and text or nil end
local function isPass(text)
  text = text:lower():match("^%s*(.-)%s*$")
  return text == "pass" or text == L["pass"]:lower()
end
local GROUP_CHAT = { "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
  "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" }
function RT.OnEvent(_, event, text, sender)
  text, sender = plain(text), plain(sender)
  if not text then return end
  if event == "CHAT_MSG_SYSTEM" then
    local name, roll, low, high = text:match(rollPattern)
    if name then RT.AddRoll(name, roll, low, high) end
    return
  end
  if sender and isPass(text) then RT.AddRoll(sender:match("^([^%-]+)"), 0, 1, 100) end
  for _, prefix in ipairs(START_PREFIXES) do
    if text:sub(1, #prefix) == prefix then
      if Q.Get("rollClearOnStart") then RT.Clear() end
      if Q.Get("rollOpenOnStart") and RT.Show then RT.Show("rolls") end
      return
    end
  end
end
local events = CreateFrame("Frame")
events:SetScript("OnEvent", RT.OnEvent)
function RT.Apply()
  if RT.Enabled() then
    events:RegisterEvent("CHAT_MSG_SYSTEM")
    for _, event in ipairs(GROUP_CHAT) do events:RegisterEvent(event) end
  else
    events:UnregisterAllEvents()
    RT.StopCountdown()
    if RT.Hide then RT.Hide() end
  end
  for _, apply in ipairs(RT.appliers) do apply() end -- the loot tracker and the window follow the switch
end
Q.On("rollTracker", RT.Apply)
RT.Apply()

-- Slash command -------------------------------------------------------------------------------------------------------------
function RT.OpenSettings()
  enhancer.OpenPage("rolls")
end
local function loot() return enhancer.RollTrackerLoot end
local commands = {
  start = function(rest) RT.StartRoll(rest) end,
  cd = function(rest) RT.StartCountdown(rest) end,
  announce = function(rest) RT.Announce(rest) end,
  notrolled = function() RT.NotRolled() end,
  raidroll = function(rest) if rest == "list" then RT.RaidRollList() else RT.RaidRoll() end end,
  close = function() if RT.Hide then RT.Hide() end end,
  reset = function() if RT.ResetWindow then RT.ResetWindow() end end,
  config = function() RT.OpenSettings() end,
  clear = function(rest)
    if rest == "loot" then if loot() then loot().Clear() end
    elseif rest == "notes" then if loot() then loot().ClearNotes(); info(L["All player notes cleared."]) end
    else RT.Clear(); info(L["All rolls have been cleared."]) end
  end,
  undo = function(rest)
    if rest == "loot" then if loot() then loot().Undo() end else RT.Undo() end
  end,
  notes = function() if loot() then loot().PrintNotes() end end,
  export = function() if RT.Show then RT.Show("csv") end end,
}
commands.countdown, commands.count, commands.options, commands.setup = commands.cd, commands.cd, commands.config, commands.config
function RT.Help()
  for _, line in ipairs({
    "/rt - " .. L["Open or close the roll window"],
    "/rt start [item] - " .. L["Announce a new roll"],
    "/rt cd [seconds] - " .. L["Start a countdown"],
    "/rt announce [count] - " .. L["Announce the winner"],
    "/rt notrolled - " .. L["Remind everyone who has not rolled"],
    "/rt raidroll [list] - " .. L["Roll a random group member"],
    "/rt clear [loot|notes], /rt undo [loot] - " .. L["Clear or restore rolls and loot"],
    "/rt notes, /rt export, /rt reset, /rt config",
  }) do info(line) end
end
function RT.Slash(message)
  local command, rest = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
  command = command:lower()
  if not RT.Enabled() and command ~= "config" then
    info(L["Roll Tracker is turned off. Turn it on in the settings (/rt config)."])
    return
  end
  if command == "" then
    if RT.Toggle then RT.Toggle() end
  elseif commands[command] then
    commands[command](rest ~= "" and rest or nil)
  else
    RT.Help()
  end
end
SLASH_ONEFORALL_ENHANCER_ROLLTRACKER1 = "/rt"
SLASH_ONEFORALL_ENHANCER_ROLLTRACKER2 = "/rolltracker"
SlashCmdList.ONEFORALL_ENHANCER_ROLLTRACKER = RT.Slash

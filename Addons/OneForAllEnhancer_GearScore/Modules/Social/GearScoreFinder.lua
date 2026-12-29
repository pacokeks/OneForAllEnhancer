local _, enhancer = ...
local FLT, GS, comms = enhancer.OneForAll, enhancer.GearScore, enhancer.PeerComms
if not (FLT and FLT.QoL and GS and comms and CreateFrame and UnitName) then return end

local Q, finder = FLT.QoL, {}
GS.Finder = finder
local known, requests, replies = {}, {}, {}
local prefix, events = "GearscoreFEV", CreateFrame("Frame")
local nextQuery, blocked = 0

local function plain(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end
finder.plain = plain

function finder.name(value)
  if type(plain(value)) ~= "string" or value:find("[%c|:]") or #value > 80 then return end
  local name = value:match("^%s*(.-)%s*$"):gsub("%s+", " ")
  if name ~= "" then return (name:gsub("^([^%s%-]+)%-([^%s%-]+)$", "%1 %2")) end
end

local function fullName(unit)
  local first, last = UnitName(unit)
  if plain(first) then return finder.name(first .. (plain(last) and " " .. last or "")) end
end

finder.unit = fullName

-- One book for all characters. Up to 1.3.9 each character had its own: add it once, the newer result wins.
local function restore()
  if type(OneForAllEnhancerDB) ~= "table" then OneForAllEnhancerDB = {} end
  local saved = OneForAllEnhancerDB.gearScores
  if type(saved) == "table" then known = saved end
  OneForAllEnhancerDB.gearScores = known
  local own = type(OneForAllEnhancerCharDB) == "table" and OneForAllEnhancerCharDB.gearScores
  if type(own) == "table" then
    for name, e in pairs(own) do
      local old = known[name]
      if type(e) == "table" and type(e[3]) == "number"
        and not (type(old) == "table" and type(old[3]) == "number" and old[3] >= e[3]) then known[name] = e end
    end
    OneForAllEnhancerCharDB.gearScores = nil
  end
  local names, now = {}, time()
  for name, e in pairs(known) do
    if type(e) == "table" and type(e[1]) == "number" and type(e[2]) == "number"
      and type(e[3]) == "number" and now - e[3] <= 90 * 86400 and finder.name(name) == name then
      names[#names+1] = name
    else
      known[name] = nil
    end
  end
  if #names > 5000 then
    -- relayed results go first: TacoTip Extras passes on the scores of a whole realm
    table.sort(names, function(a, b)
      local x, y = known[a], known[b]
      if (x[4] == "peer") ~= (y[4] == "peer") then return y[4] == "peer" end
      return x[3] > y[3]
    end)
    for i = 5001, #names do known[names[i]] = nil end
  end
  if GS.Talents then GS.Talents.restore(known) end
end

-- shared: nil = inspected, true = told by the player, "peer" = known to another player (GearScoreRelay.lua, GearScoreTaco.lua)
-- enchanted: the score with enchants, for inspected players and from TacoTip Extras
-- raw: "GUID:class" while score still includes enchants, because only that one was told (GearScoreTaco.lua)
local function remember(name, score, level, shared, at, enchanted, raw)
  known[name] = { score, level, at or time(), shared, enchanted, raw }
  if finder.refresh then finder.refresh() end
end

function GS.RecordInspection(unit, score, level, enchanted)
  local name = fullName(unit)
  if name then remember(name, score, level, nil, nil, enchanted) end
end

function finder.lookup(name)
  if name == fullName("player") then
    local score, level, loading, enchanted = GS.Unit("player")
    if not loading and score > 0 then return score, level, nil, nil, enchanted end
  elseif known[name] then
    local entry = known[name]
    return entry[1], entry[2], entry[4], time() - entry[3], entry[5], entry[6]
  end
end

-- "No player named ..." after a request to a leader who just went offline: hide it, the player did not whisper anyone.
-- Without a chat filter the requests end at the first one instead of filling the chat.
local failures = {} -- [message] = time of the request
local function failed(message)
  message = plain(message)
  return type(message) == "string" and failures[message] and GetTime() - failures[message] < 10 or false
end
local addFilter = ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter

-- A result from another player's book, age in seconds. It never replaces first-hand results younger than a day.
function finder.learn(name, score, level, age, raw)
  local old, at = known[name], time() - age
  if name == fullName("player") or old and (old[3] >= at or old[4] ~= "peer" and time() - old[3] < 86400) then return end
  local enchanted = raw and score
  -- the plain score behind the same one with enchants is already worked out
  if raw and old and old[5] == score and not old[6] then score, raw = old[1], nil end
  remember(name, score, level, "peer", at, enchanted or nil, raw)
end

-- The plain score of a player whose told one included enchants.
function finder.correct(name, score)
  local entry = known[name]
  if not (entry and entry[6]) then return end
  entry[1], entry[6] = score, nil
  if finder.refresh then finder.refresh() end
end

local listening, receive
local function ready()
  if not Q.Get("gsSharing") then return false end
  if not listening then
    if not comms.ListenPrefix(prefix, receive) then return false end
    if addFilter then
      addFilter("CHAT_MSG_SYSTEM", function(_, _, message) return failed(message) end)
    else
      events:RegisterEvent("CHAT_MSG_SYSTEM")
    end
    listening = true
  end
  return true
end

-- Requests go out one by one: first the leader pointed at last, then every listed leader without a score.
local deferred, ticking
local function askable(name)
  return name ~= fullName("player") and GetTime() >= (requests[name] or -600) + 600
end
local function ask(name)
  local now = GetTime()
  requests[name], nextQuery = now, now + 1.5
  if ERR_CHAT_PLAYER_NOT_FOUND_S then failures[ERR_CHAT_PLAYER_NOT_FOUND_S:format(name)] = now end
  comms.SendPrefix(prefix, "Q", "WHISPER", name)
end

-- name: a player on screen without a score; other Enhancer users are asked about them as well.
function finder.want(name)
  if name and finder.seek then finder.seek(name) end
  if ticking or blocked or not (C_Timer and Q.Get("gsSharing")) then return end
  ticking = true
  C_Timer.After(math.max(0.5, nextQuery - GetTime()), function()
    ticking = false
    if blocked or InCombatLockdown() or not ready() then return end
    local name = deferred and askable(deferred) and deferred or finder.nextUnknown and finder.nextUnknown(askable)
    deferred = nil
    if name then
      ask(name)
      finder.want()
    end
  end)
end

function finder.query(name)
  if blocked or not askable(name) or InCombatLockdown() or not ready() then return end
  if GetTime() >= nextQuery then return ask(name) end
  deferred = name
  finder.want()
end

local channel = comms.GroupChannel
local function guilded() return IsInGuild and IsInGuild() end

local function roster()
  local members = {}
  local raid = IsInRaid()
  for i = 1, GetNumGroupMembers() - (raid and 0 or 1) do
    local unit = (raid and "raid" or "party") .. i
    local guid = plain(UnitGUID(unit))
    if guid then members[guid] = unit end
  end
  return members
end

-- lastScore: last score sent to anyone; guildScore: last one the guild got. The guild only hears changes.
local lastGroup, lastScore, guildScore = -30
local function share(target, attempt)
  if not Q.Get("gsSharing") then return end
  if not target and GetTime() < lastGroup + 30 then return end
  local function retry()
    if not target and (attempt or 0) < 5 then
      C_Timer.After(10, function() share(nil, (attempt or 0) + 1) end)
    end
  end
  if not ready() or (not target and InCombatLockdown()) then return retry() end
  local group = not target and channel()
  if not (target or group or guilded()) then return end
  local guid, name = plain(UnitGUID("player")), fullName("player")
  local _, class = UnitClass("player")
  local score, level, loading = GS.Unit("player")
  if loading or score <= 0 or not guid or not name or not plain(class) then return retry() end
  -- Tree 0 and an empty allocation are the protocol's unknown talent fields.
  local tree, points = 0, ""
  if GS.Talents then tree, points = GS.Talents.wire() end
  local payload = table.concat({"G",guid,score,level,class,tree,points,name}, ":")
  if target then comms.SendPrefix(prefix, payload, "WHISPER", target) return end
  local function send(destination)
    if not comms.SendPrefix(prefix, payload, destination) then return false end
    lastGroup, lastScore = GetTime(), score
    return true
  end
  if group then send(group) end
  if guilded() and score ~= guildScore and send("GUILD") then guildScore = score end
end

local members, pending, revision = {}, false, 0
local function schedule(delay)
  if pending or not Q.Get("gsSharing") or not (channel() or guilded()) then return end
  pending = true
  C_Timer.After(math.max(delay, lastGroup + 30 - GetTime()), function()
    pending = false
    share()
  end)
end

function receive(body, medium, sender)
  if not Q.Get("gsSharing") then return end
  local from = finder.name(sender)
  if not from or from == fullName("player") then return end
  local now = GetTime()
  if body == "Q" then
    if medium == "WHISPER" and now >= (replies[from] or -60) + 60 and ready() then
      replies[from] = now
      share(from)
    end
    return
  end
  local guid, score, level, class, points, owner = body:match("^G:(Player%-[^:]+):(%d+):(%d+):(%u+):%d+:([%d/]*):(.+)$")
  local name = finder.name(owner)
  if not name or name == fullName("player") or (from ~= name and from ~= name:match("^%S+")) then return end
  if RAID_CLASS_COLORS and not RAID_CLASS_COLORS[class] then return end
  if UnitGUID and guid == plain(UnitGUID("player")) then return end
  if medium == "WHISPER" then
    if not requests[name] or now - requests[name] > 30 then return end
  elseif medium == "PARTY" or medium == "RAID" or medium == "INSTANCE_CHAT" then
    if not (IsInRaid and GetNumGroupMembers and UnitGUID and UnitClass) then return end
    local unit = roster()[guid]
    if not unit or fullName(unit) ~= name or plain(select(2, UnitClass(unit))) ~= class then return end
  elseif medium ~= "GUILD" then
    return
  end
  if GetPlayerInfoByGUID then
    local ok, _, token, _, _, _, first = pcall(GetPlayerInfoByGUID, guid)
    if ok and plain(token) and token ~= class then return end
    if ok and plain(first) and first ~= "" and finder.name(first) ~= name and first ~= name:match("^%S+") then return end
  end
  if GS.Talents then GS.Talents.learn(name, class, points) end
  local old = known[name]
  if old and not old[4] and time() - old[3] < 86400 then return end
  score, level = tonumber(score), tonumber(level)
  if score > 0 and score <= 5000 and level <= 400 then remember(name, score, level, true) end
end

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, ...)
  if event == "CHAT_MSG_SYSTEM" then
    if failed((...)) then blocked = true end
    return
  end
  if event == "GROUP_ROSTER_UPDATE" then
    local previous = members
    members = roster()
    for guid in pairs(members) do
      if not previous[guid] then schedule(5); break end
    end
    return
  end
  if event == "PLAYER_EQUIPMENT_CHANGED" then
    if not Q.Get("gsSharing") or not (channel() or guilded()) then return end
    revision = revision + 1
    local current = revision
    C_Timer.After(15, function()
      if current ~= revision or pending or not Q.Get("gsSharing") or not (channel() or guilded()) then return end
      local score, _, loading = GS.Unit("player")
      if loading or score ~= lastScore or (guilded() and score ~= guildScore) then
        if GetTime() >= lastGroup + 30 then share() else schedule(0) end
      end
    end)
    return
  end
  if event == "PLAYER_LOGIN" then
    restore()
    if C_ChatInfo and C_Timer and IsInGroup and IsInRaid and GetNumGroupMembers and UnitGUID and UnitClass then
      events:RegisterEvent("GROUP_ROSTER_UPDATE")
      events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
      local function configure()
        if Q.Get("gsSharing") then ready(); schedule(12) end
        if finder.tacoSwitched then finder.tacoSwitched() end -- an option has only one listener
      end
      Q.On("gsSharing", configure)
      configure()
    end
  end
  if finder.install and finder.install() then
    self:UnregisterEvent("ADDON_LOADED")
    finder.install = nil
  end
end)

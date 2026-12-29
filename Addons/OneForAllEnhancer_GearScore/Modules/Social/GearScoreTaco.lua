-- Scores from and for players with TacoTip Extras, in its message format under its own prefix:
-- Q;id asks for scores, R... tells one, S;id;R... answers with the own one, T;id;R...;R... with the best known ones.
-- R;2;GUID;name;class;score;item level;server time;spec;guild;level;PvP rank;arena rating
-- Its scores count 5% more for each enchanted item. The plain score comes from the gear itself:
-- G;2;id;GUID asks for it, D;2;id;GUID;server time;part/parts;slot=item,slot=item... answers.
local _, enhancer = ...
local FLT, GS, comms = enhancer.OneForAll, enhancer.GearScore, enhancer.PeerComms
if not (FLT and FLT.QoL and GS and GS.Finder and comms and C_Timer and CreateFrame and GetServerTime) then return end

local Q, finder = FLT.QoL, GS.Finder
local plain = finder.plain
local PREFIX, CHANNEL, PASSWORD = "TACO_GS_SYNC", "ttgssync", "tt_sync_pass_tbc"
local FIELDS, MAX_NEW, MAX_AGE = 13, 5000, 30 * 86400
local WAIT = { CHANNEL = 60, GUILD = 20, PARTY = 20, RAID = 20, INSTANCE_CHAT = 20 } -- seconds between two answers
local CLASS = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 7, MAGE = 8, WARLOCK = 9, DRUID = 11 }

local answered, added, questions, lastScore = {}, 0, 0
local joined, generation = nil, 0 -- joined: our channel's number
local GAP, AGAIN = 5, 600 -- seconds between two gear questions, until the same player is asked about again
local gear = {} -- [GUID] = { name, class, time asked, [sender] = parts }
local toldGear, nextGear, gearTicking, hovered = {}, 0, false

local function active() return Q.Get("gsSharing") and Q.Get("gsTaco") end
-- TacoTip Extras itself speaks for this player and looks after the channel: only listen.
local function original() return C_AddOns and C_AddOns.IsAddOnLoaded("TacoTip_Extras") end

local function channelNumber()
  local id = plain(GetChannelName(CHANNEL))
  return type(id) == "number" and id > 0 and id or nil
end

-- Joining and leaving are protected while the game restricts addon chat.
local function restricted()
  local kind = Enum and Enum.AddOnRestrictionType and Enum.AddOnRestrictionType.Chat
  if not (kind and C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive) then return false end
  return plain(C_RestrictedActions.IsAddOnRestrictionActive(kind)) ~= false
end

local function leave()
  joined = nil
  if LeaveChannelByName and channelNumber() and not original() and not restricted() then
    pcall(LeaveChannelByName, CHANNEL)
  end
end

local function send(text, medium)
  if medium == "CHANNEL" then
    joined = joined and channelNumber()
    if not joined then return end
  end
  local _, result = comms.SendPrefix(PREFIX, text, medium, medium == "CHANNEL" and tostring(joined) or nil)
  if medium == "CHANNEL" and result == 7 then leave() end -- this client carries no addon messages there
end

local function everywhere(text)
  local group = comms.GroupChannel()
  if group then send(text, group) end
  if IsInGuild and IsInGuild() then send(text, "GUILD") end
  send(text, "CHANNEL")
end

local function ownRecord()
  local _, level, loading, score = GS.Unit("player")
  local guid, name = plain(UnitGUID("player")), finder.unit("player")
  if loading or score <= 0 or not guid or not name then return end
  local class = CLASS[plain(select(2, UnitClass("player")))] or 0
  return table.concat({ "R", 2, guid, name, class, score, level, GetServerTime(), "", "", UnitLevel("player"), 0, 0 }, ";"), score
end

local function announce()
  local record, score = ownRecord()
  if not record or score == lastScore then return end
  lastScore = score
  everywhere(record)
end

local function questionID()
  questions = questions + 1
  return ("%04x%02x"):format(math.floor(GetTime()) % 65536, questions % 256)
end
local function question() return "Q;" .. questionID() end

local function learn(fields, i)
  local name = finder.name(fields[i + 3])
  local score, level, at = tonumber(fields[i + 5]), tonumber(fields[i + 6]), tonumber(fields[i + 7])
  if not (name and name ~= "Unknown" and score and level and at and fields[i + 2]:find("^Player%-")) then return end
  local age = GetServerTime() - at
  if not (score >= 1 and score <= 5000 and level >= 1 and level <= 400 and age >= -300 and age <= MAX_AGE) then return end
  if name == finder.unit("player") then return end
  if not finder.lookup(name) then
    if added >= MAX_NEW then return end
    added = added + 1
  end
  finder.learn(name, math.floor(score), math.floor(level), math.max(0, age), fields[i + 2] .. ":" .. fields[i + 4])
end

-- Asks for the gear behind one marked score after the other: the player pointed at, then the leaders on screen.
local function due(name)
  local raw = select(6, finder.lookup(name))
  local guid = raw and raw:match("^(.+):%d*$")
  if guid and GetTime() >= (gear[guid] and gear[guid][3] or -AGAIN) + AGAIN then return guid, raw:match("%d*$") end
end

function finder.exact(name)
  hovered = name or hovered
  if gearTicking or not active() or original() or Q.Get("gsEnchanted") then return end
  gearTicking = true
  C_Timer.After(math.max(0.5, nextGear - GetTime()), function()
    gearTicking = false
    if InCombatLockdown() or not active() or Q.Get("gsEnchanted") then return end
    if not (joined or comms.GroupChannel() or IsInGuild and IsInGuild()) then return end
    local target = hovered and due(hovered) and hovered or finder.visibleLeader and finder.visibleLeader(due)
    hovered = nil
    if not target then return end
    local guid, class = due(target)
    gear[guid], nextGear = { target, class, GetTime() }, GetTime() + GAP
    everywhere("G;2;" .. questionID() .. ";" .. guid)
    finder.exact()
  end)
end

-- Gear that does not fit the told score is from another day: the mark stays.
local function work(guid, links, try)
  local name, class = gear[guid][1], gear[guid][2]
  local plainScore, _, loading = GS.Gear(links, class == "3")
  if loading then
    if try < 5 then C_Timer.After(1, function() work(guid, links, try + 1) end) end
    return
  end
  local _, _, _, _, enchanted, raw = finder.lookup(name)
  if raw and raw:find(guid .. ":", 1, true) == 1 and plainScore <= enchanted * 1.01 + 1 and plainScore >= enchanted / 1.05 * 0.99 - 1 then
    finder.correct(name, plainScore)
  end
end

local function receiveGear(fields, sender)
  local entry = gear[fields[4]]
  local part, parts = (fields[6] or ""):match("^([1-4])/([1-4])$")
  if fields[2] ~= "2" or #fields ~= 7 or not (entry and part) or part > parts then return end
  local got = entry[sender]
  if not got or got.parts ~= parts then
    got = { parts = parts }
    entry[sender] = got
  end
  got[tonumber(part)] = fields[7]
  local links, count = {}, 0
  for i = 1, tonumber(parts) do
    if not got[i] then return end
    for slot, id in got[i]:gmatch("(%d+)=(%d+)") do
      slot = tonumber(slot)
      if slot < 1 or slot > 18 or #id > 7 then return end
      links[slot], count = "item:" .. id, count + 1
    end
  end
  if count > 0 then work(fields[4], links, 1) end
end

local function tellGear(id, medium)
  local list, guid = {}, plain(UnitGUID("player"))
  for slot = 1, 18 do
    local link = slot ~= 4 and plain(GetInventoryItemLink("player", slot)) -- 4: shirt
    if link then list[#list + 1] = slot .. "=" .. link:match("item:(%d+)") end
  end
  if guid and #list > 0 then
    send(table.concat({ "D", 2, id, guid, GetServerTime(), "1/1", table.concat(list, ",") }, ";"), medium)
  end
end

local function receive(text, medium, sender)
  if not active() then return end
  local kind = text:sub(1, 1)
  if kind == "Q" then
    local wait, now = WAIT[medium], GetTime()
    if not wait or original() or finder.name(sender) == finder.unit("player") or now < (answered[medium] or -wait) + wait then return end
    answered[medium] = now
    local id = (text:match("^Q;([^;]+)") or ""):sub(1, 8)
    C_Timer.After(1 + math.random() * 3, function() -- not everyone at once
      local record = active() and ownRecord()
      if record then send("S;" .. id .. ";" .. record, medium) end
    end)
    return
  end
  local fields = {}
  for field in (text .. ";"):gmatch("([^;]*);") do fields[#fields + 1] = field end
  if kind == "D" then
    receiveGear(fields, sender)
  elseif kind == "G" then
    -- one answer reaches everyone on that channel
    local now = GetTime()
    if not WAIT[medium] or fields[2] ~= "2" or fields[4] ~= plain(UnitGUID("player")) or original()
      or finder.name(sender) == finder.unit("player") or now < (toldGear[medium] or -20) + 20 then return end
    toldGear[medium] = now
    C_Timer.After(1 + math.random() * 3, function()
      if active() then tellGear(fields[3]:sub(1, 8), medium) end
    end)
  elseif kind == "R" or kind == "S" or kind == "T" then
    local first = kind == "R" and 1 or 3
    if (#fields - first + 1) % FIELDS ~= 0 then return end
    for i = first, #fields, FIELDS do
      if fields[i] == "R" and fields[i + 1] == "2" then learn(fields, i) end
    end
  end
end

-- After the game's own channels, so none of them loses its number.
local function connect(run, tries)
  if run ~= generation or not active() or original() then return end
  local function again(delay, try) C_Timer.After(delay, function() connect(run, try) end) end
  local id = channelNumber()
  if id and id > 4 then
    joined = id
  elseif id then
    leave()
  elseif JoinTemporaryChannel and tries < 20 then
    if InCombatLockdown() or restricted() then return again(10, tries) end
    if (plain(GetChannelName(1)) or 0) == 0 then return again(10, tries + 1) end
    pcall(JoinTemporaryChannel, CHANNEL, PASSWORD)
    return again(3, tries + 1)
  end
  lastScore = nil
  announce()
  everywhere(question())
end

function finder.tacoSwitched()
  generation = generation + 1
  local run = generation
  if active() then
    if comms.ListenPrefix(PREFIX, receive) then C_Timer.After(20, function() connect(run, 0) end) end
  else
    comms.ListenPrefix(PREFIX, nil)
    leave()
  end
end

local events, members, revision, asking = CreateFrame("Frame"), 0, 0, false
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event)
  if event == "PLAYER_LOGIN" then
    if not GetChannelName then return end
    self:RegisterEvent("GROUP_ROSTER_UPDATE")
    self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    Q.On("gsTaco", finder.tacoSwitched)
    if active() then finder.tacoSwitched() end
  elseif event == "PLAYER_EQUIPMENT_CHANGED" then
    revision = revision + 1
    local current = revision
    C_Timer.After(15, function()
      if current == revision and active() and not original() then announce() end
    end)
  else
    local before = members
    members = GetNumGroupMembers()
    if members <= before or asking or not active() or original() then return end
    asking = true
    C_Timer.After(3, function()
      asking = false
      local group = comms.GroupChannel()
      if group and active() then send(question(), group) end
    end)
  end
end)

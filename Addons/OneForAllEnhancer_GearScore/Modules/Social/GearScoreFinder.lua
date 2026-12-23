local _, enhancer = ...
local FLT, GS = enhancer.OneForAll, enhancer.GearScore
if not (FLT and FLT.QoL and GS and CreateFrame and UnitName) then return end

local Q, finder = FLT.QoL, {}
GS.Finder = finder
local known, requests, replies = {}, {}, {}
local prefix, chat, events = "GearscoreFEV", C_ChatInfo, CreateFrame("Frame")
local nextQuery, lastTarget, blocked = 0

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

local function restore()
  OneForAllEnhancerCharDB = OneForAllEnhancerCharDB or {}
  local saved = OneForAllEnhancerCharDB.gearScores
  if type(saved) == "table" then known = saved end
  OneForAllEnhancerCharDB.gearScores = known
  local names, now = {}, time()
  for name, e in pairs(known) do
    if type(e) == "table" and type(e[1]) == "number" and type(e[2]) == "number"
      and type(e[3]) == "number" and now - e[3] <= 90 * 86400 and finder.name(name) == name then
      names[#names+1] = name
    else
      known[name] = nil
    end
  end
  if #names > 1500 then
    table.sort(names, function(a,b) return known[a][3] > known[b][3] end)
    for i = 1501, #names do known[names[i]] = nil end
  end
end

local function remember(name, score, level, shared)
  known[name] = { score, level, time(), shared }
  if finder.refresh then finder.refresh() end
end

function GS.RecordInspection(unit, score, level)
  local name = fullName(unit)
  if name then remember(name, score, level) end
end

function finder.lookup(name)
  if name == fullName("player") then
    local score, level, loading = GS.Unit("player")
    if not loading and score > 0 then return score, level end
  elseif known[name] then
    local entry = known[name]
    return entry[1], entry[2], entry[4], time() - entry[3]
  end
end

local listening
local function ready()
  if not (Q.Get("gsSharing") and chat and chat.RegisterAddonMessagePrefix and chat.SendAddonMessage) then return false end
  if not listening then
    if not (chat.IsAddonMessagePrefixRegistered and chat.IsAddonMessagePrefixRegistered(prefix)) then
      local ok, registered = pcall(chat.RegisterAddonMessagePrefix, prefix)
      if not ok or registered == false then return false end
    end
    events:RegisterEvent("CHAT_MSG_ADDON")
    events:RegisterEvent("CHAT_MSG_SYSTEM")
    listening = true
  end
  return not InCombatLockdown()
end

function finder.query(name)
  if blocked or name == fullName("player") or not ready() then return end
  local now = GetTime()
  if now < nextQuery or now < (requests[name] or -600) + 600 then return end
  requests[name], nextQuery, lastTarget = now, now + 1.5, name
  pcall(chat.SendAddonMessage, prefix, "Q", "WHISPER", name)
end

local function channel()
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  if IsInRaid() then return "RAID" end
  if IsInGroup() then return "PARTY" end
end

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

local lastGroup, lastScore = -30
local function share(target, attempt)
  if not Q.Get("gsSharing") then return end
  if not target and GetTime() < lastGroup + 30 then return end
  local function retry()
    if not target and (attempt or 0) < 5 then
      C_Timer.After(10, function() share(nil, (attempt or 0) + 1) end)
    end
  end
  if not ready() then return retry() end
  local destination = target and "WHISPER" or channel()
  if not destination then return end
  local guid, name = plain(UnitGUID("player")), fullName("player")
  local _, class = UnitClass("player")
  local score, level, loading = GS.Unit("player")
  if loading or score <= 0 or not guid or not name or not plain(class) then return retry() end
  -- Tree 0 and an empty allocation are the protocol's unknown talent fields.
  local payload = table.concat({"G",guid,score,level,class,0,"",name}, ":")
  if pcall(chat.SendAddonMessage, prefix, payload, destination, target) and not target then
    lastGroup, lastScore = GetTime(), score
  end
end

local members, pending, revision = {}, false, 0
local function schedule(delay)
  if pending or not Q.Get("gsSharing") or not channel() then return end
  pending = true
  C_Timer.After(math.max(delay, lastGroup + 30 - GetTime()), function()
    pending = false
    share()
  end)
end

local function receive(tag, body, medium, sender)
  if not Q.Get("gsSharing") or plain(tag) ~= prefix or type(plain(body)) ~= "string" then return end
  local from = finder.name(sender)
  if not from or from == fullName("player") or not plain(medium) then return end
  local now = GetTime()
  if body == "Q" then
    if medium == "WHISPER" and now >= (replies[from] or -60) + 60 and ready() then
      replies[from] = now
      share(from)
    end
    return
  end
  local guid, score, level, class, owner = body:match("^G:(Player%-[^:]+):(%d+):(%d+):(%u+):%d+:[%d/]*:(.+)$")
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
  else
    return
  end
  if GetPlayerInfoByGUID then
    local ok, _, token, _, _, _, first = pcall(GetPlayerInfoByGUID, guid)
    if ok and plain(token) and token ~= class then return end
    if ok and plain(first) and first ~= "" and finder.name(first) ~= name and first ~= name:match("^%S+") then return end
  end
  local old = known[name]
  if old and not old[4] and time() - old[3] < 86400 then return end
  score, level = tonumber(score), tonumber(level)
  if score > 0 and score <= 5000 and level <= 400 then remember(name, score, level, true) end
end

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, ...)
  if event == "CHAT_MSG_ADDON" then return receive(...) end
  if event == "CHAT_MSG_SYSTEM" then
    if lastTarget and ERR_CHAT_PLAYER_NOT_FOUND_S and GetTime() - requests[lastTarget] < 2
      and plain(...) == ERR_CHAT_PLAYER_NOT_FOUND_S:format(lastTarget) then blocked = true end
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
    if not Q.Get("gsSharing") or not channel() then return end
    revision = revision + 1
    local current = revision
    C_Timer.After(15, function()
      if current ~= revision or pending or not Q.Get("gsSharing") or not channel() then return end
      local score, _, loading = GS.Unit("player")
      if loading or score ~= lastScore then
        if GetTime() >= lastGroup + 30 then share() else schedule(0) end
      end
    end)
    return
  end
  if event == "PLAYER_LOGIN" then
    restore()
    if chat and C_Timer and IsInGroup and IsInRaid and GetNumGroupMembers and UnitGUID and UnitClass then
      events:RegisterEvent("GROUP_ROSTER_UPDATE")
      events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
      local function configure()
        if Q.Get("gsSharing") then ready(); schedule(12) end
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

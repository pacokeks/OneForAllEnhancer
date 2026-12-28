local _, enhancer = ...
local FLT, KT, comms = enhancer.OneForAll, enhancer.KickTracker, enhancer.PeerComms
if not (FLT and FLT.QoL and KT and comms and enhancer.ControlStops) then return end
local Q, L, topic = FLT.QoL, FLT.L, "Kick1"
local recent, pending, resetAt = {}, {}, nil
local function active() return KT.Enabled() and Q.Get("kickTrackerSync") end
local function playerGUID()
  local guid = UnitGUID("player")
  if not (issecretvalue and issecretvalue(guid)) then return guid end
end

function KT.ClearSync()
  recent, pending, resetAt = {}, {}, GetServerTime()
end

-- Keep the original cast IDs so a successful live delivery and its retry count once.
function KT.FlushSync()
  if #pending == 0 then return end
  local batch = pending
  C_Timer.After(0.5, function()
    if batch ~= pending or InCombatLockdown() then return end
    pending = {}
    local channel = active() and comms.GroupChannel()
    if not channel or channel ~= batch.channel then return end
    local packet = ""
    for _, record in ipairs(batch) do
      if #packet + #record > comms.PayloadLimit(topic) then
        comms.Send(topic, packet, channel)
        packet = ""
      end
      packet = packet .. record
    end
    if packet ~= "" then comms.Send(topic, packet, channel) end
  end)
end

-- A readable cast GUID is shared. A combat bar number is local to one client.
function KT.SyncStop(stop)
  if not Q.Get("kickTrackerSync") then return end
  local player, channel = playerGUID(), comms.GroupChannel()
  if not player or not channel then return end
  local at = stop.atServer or GetServerTime()
  if stop.source ~= player then
    local bar = stop.barOnly or type(stop.id) == "number"
    for _, last in ipairs(recent) do
      if last.source == stop.source and last.ability == stop.ability and last.observer ~= stop.observer
          and (last.bar or bar) and math.abs(last.at - at) <= 1 then return true end
    end
    if #recent >= 200 then table.remove(recent, 1) end
    recent[#recent + 1] = { source = stop.source, ability = stop.ability, at = at, observer = stop.observer, bar = bar }
  end
  if stop.observer then return end
  local payload = stop.ability .. ":" .. stop.id
  if stop.source ~= player then payload = payload .. ":" .. stop.source end
  if InCombatLockdown() then
    if pending.channel ~= channel then pending = { channel = channel } end
    if #pending < 200 then pending[#pending + 1] = "R" .. at .. "|" .. payload .. ";" end
  end
  comms.Send(topic, payload, channel)
end

local function receive(payload, sender, player, at)
  local ability, id, caster = payload:match("^(%d+):([%w%-]+):([%w%-]+)$")
  if not caster then ability, id = payload:match("^(%d+):([%w%-]+)$") end
  ability = tonumber(ability)
  if not ability or ability < 1 or ability > 2147483647 or #id > 100 then return end
  local bar = id:match("^%d+$")
  if not bar and not id:match("^Cast%-%w") then return end
  local observer = KT.Sender(sender, caster)
  if not observer or observer == player then return end
  local source = caster or observer
  if source == player or not enhancer.ControlStops.IsControl(ability) then return end
  if bar then id = observer .. ":" .. source .. ":" .. id end
  KT.OnInterrupted(nil, id, nil, source, { source = source, ability = ability, id = id,
    observer = observer, barOnly = bar, atServer = at })
end

local replies, lastReply
function KT.CheckSync(info)
  local channel = active() and comms.GroupChannel()
  if not channel then return info(L["Enable sync and join a group first."]) end
  if replies then return end
  replies = {}
  info(L["Checking KickTracker sync..."])
  comms.Send(topic, "?", channel)
  C_Timer.After(3, function()
    local names = {}
    for name in pairs(replies) do names[#names + 1] = name end
    replies = nil
    table.sort(names)
    info(#names > 0 and L["Sync confirmed by %s"]:format(table.concat(names, ", ")) or L["No sync replies. Check both installations and settings."])
  end)
end

comms.Listen(topic, function(payload, channel, sender)
  if not active() or channel ~= comms.GroupChannel() then return end
  local player = playerGUID()
  if not player then return end
  if payload == "?" or payload == "!" then
    local guid = KT.Sender(sender)
    if not guid or guid == player then return end
    if payload == "?" and (not lastReply or GetTime() - lastReply >= 2) then
      lastReply = GetTime()
      comms.Send(topic, "!", channel)
    elseif payload == "!" and replies then replies[sender] = true end
  elseif payload:sub(1, 1) == "R" then
    local now = GetServerTime()
    for stamp, record in payload:gmatch("R(%d+)|([^;]+);") do
      local at = tonumber(stamp)
      if at <= now + 1 and at >= now - 3600 and (not resetAt or at >= resetAt) then
        receive(record, sender, player, at)
      end
    end
  else
    receive(payload, sender, player)
  end
end, true)

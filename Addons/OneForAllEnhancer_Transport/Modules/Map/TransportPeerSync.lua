-- Exchanges transport sightings with other users in guild and group, packet encode and decode included.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q, comms = FLT and FLT.QoL, enhancer.PeerComms
if not (Q and Q.Get and FLT.IsSecret and comms) then return end

local sync = {}
enhancer.TransportPeerSync = sync
local prefix, channelName = "DockWatch2", "DockWatchData"
local shareKey, discoveryKey = "dockWatchPeerSync", "discoverTransportPeers"
local function number(value, lower, upper)
  local n = tonumber(value)
  if n and n >= lower and n <= upper then return n end
end
local function split(packet)
  local fields = {}
  for field in (packet .. ";"):gmatch("(.-);") do fields[#fields + 1] = field end
  return fields
end

function sync.Encode(stop, stamp, version)
  local a, b = stop.pier, stop.nextStop.pier
  return table.concat({ "D", a[1], a[2], a[3], b[1], b[2], b[3], stamp, stop.trip, stop.route.loop,
    "", "", stop.route.track or "", stop.route.faction, version, "", GetLocale and GetLocale() or "enUS" }, ";")
end

function sync.Decode(packet, stops, now)
  if type(packet) ~= "string" or #packet > 240 or packet:find("%c") then return end
  local f = split(packet)
  if f[1] ~= "D" or #f < 17 then return end
  local fi, fx, fy = number(f[2], 0, 99999), number(f[3], -20000, 20000), number(f[4], -20000, 20000)
  local ti, tx, ty = number(f[5], 0, 99999), number(f[6], -20000, 20000), number(f[7], -20000, 20000)
  local stamp, trip = number(f[8], now - 10800, now), number(f[9], 10, 1200)
  if not (fi and fx and fy and ti and tx and ty and stamp and trip) then return end
  local track = tonumber(f[13])
  local result
  for _, stop in ipairs(stops) do
    local a, b = stop.pier, stop.nextStop.pier
    if a[1] == fi and b[1] == ti and stop.route.track == track
        and (a[2] - fx)^2 + (a[3] - fy)^2 < 6400 and (b[2] - tx)^2 + (b[3] - ty)^2 < 6400
        and math.abs(stop.trip - trip) <= (track and 5 or 20) then
      if result then return end
      result = stop
    end
  end
  if not result then return end
  local origin, hops
  if f[18] == "G1" then
    origin, hops = f[19], number(f[20], 0, 4)
    if not (origin and #origin > 0 and #origin <= 60 and hops and hops % 1 == 0) then return end
  end
  return result, stamp, origin, hops
end

local stops, accept, snapshots
local joined, listening, discovery, lastQuery
local cancelRoster
local seen, peers, queried = {}, {}, {}
local sentAt, sent = 0, 0
local function send(packet, distribution, target)
  if not listening or #packet > 240 then return end
  local now = GetServerTime()
  if now - sentAt >= 60 then sentAt, sent = now, 0 end
  if sent >= 20 then return end
  sent = sent + 1
  comms.SendPrefix(prefix, packet, distribution, target)
end

local function query(sender, now)
  if not sender or (queried[sender] and now - queried[sender] < 600) then return end
  queried[sender] = now
  send("Q;1.8.6;;SNAP", "WHISPER", sender)
end

local function packet(payload, distribution, sender)
  if #sender == 0 or #sender > 60 then return end
  if not (Q.Get(shareKey) and (distribution == "GUILD" or distribution == "PARTY" or distribution == "RAID")
      or (discovery and distribution == "WHISPER")) then return end
  local now = GetServerTime()
  if #payload > 240 or payload:find("%c") then return end
  -- WoW Forever: senders are "First Surname" (enhancer.SameName also takes the first name alone)
  if FLT.IsSecret(UnitName and UnitName("player")) or enhancer.SameName(sender, "player") then return end
  if payload:match("^Q;%d+%.%d+%.%d+;") then
    local last = queried["reply:" .. sender]
    if not last or now - last >= 600 then
      queried["reply:" .. sender] = now
      for _, item in ipairs(snapshots(now)) do send(sync.Encode(item.stop, item.stamp, "1.8.6"), "WHISPER", sender) end
    end
    return
  end
  local stop, stamp, origin, hops = sync.Decode(payload, stops, now)
  if not stop then return end
  local count = 0
  for id, at in pairs(seen) do
    if now - at > 300 then seen[id] = nil else count = count + 1 end
  end
  origin = (origin or sender):lower()
  local id = stop.route.id .. ":" .. stop.index .. ":" .. stamp .. ":" .. origin
  if seen[id] or count >= 200 then return end
  seen[id] = now
  local accepted = accept(stop, stamp, origin)
  if not discovery then return end
  peers[sender] = now
  if accepted and (hops or 0) < 2 and now - stamp <= 300 then
    local relayed = sync.Encode(stop, stamp, "1.8.6") .. ";G1;" .. origin .. ";" .. ((hops or 0) + 1) .. ";F"
    local targets = 0
    for peer, at in pairs(peers) do
      if peer ~= sender and peer:lower() ~= origin and now - at <= 600 then
        send(relayed, "WHISPER", peer)
        targets = targets + 1
        if targets == 3 then break end
      end
    end
  end
end

-- Switching the selected channel while the player looks at the channel list would change their view.
local function shown(frame) return frame and frame.IsShown and frame:IsShown() end
local function channelsVisible() return shown(ChannelFrame) or shown(ChatUserList) end

local function roster(now)
  if not (GetNumDisplayChannels and GetChannelDisplayInfo and C_ChatInfo.GetChannelRosterInfo
      and GetSelectedDisplayChannel and SetSelectedDisplayChannel and C_Timer and C_Timer.After)
      or channelsVisible() or (InCombatLockdown and InCombatLockdown()) then return end
  local total = GetNumDisplayChannels()
  if FLT.IsSecret(total) or type(total) ~= "number" then return end
  for index = 1, total do
    local name, header = GetChannelDisplayInfo(index)
    if not FLT.IsSecret(name, header) and not header and name == channelName then
      local previous = GetSelectedDisplayChannel()
      if FLT.IsSecret(previous) or type(previous) ~= "number" then return end
      if not pcall(SetSelectedDisplayChannel, index) then return end
      local function finish()
        cancelRoster = nil
        if not channelsVisible() and not (InCombatLockdown and InCombatLockdown())
            and GetSelectedDisplayChannel() == index and previous ~= index then
          pcall(SetSelectedDisplayChannel, previous)
        end
      end
      cancelRoster = finish
      local function poll()
        if cancelRoster ~= finish then return end
        local current, _, _, _, count = GetChannelDisplayInfo(index)
        if channelsVisible() or FLT.IsSecret(current, count) or current ~= channelName
            or GetSelectedDisplayChannel() ~= index or GetServerTime() - now >= 15 then finish(); return end
        local own = UnitName and UnitName("player")
        local sampled, ready = 0, false
        if type(count) == "number" and count > 0 then
          local start = math.random(1, count)
          for offset = 0, math.min(count, 40) - 1 do
            local ok, peer = pcall(C_ChatInfo.GetChannelRosterInfo, index, (start + offset - 1) % count + 1)
            if ok and not FLT.IsSecret(peer, own) and type(peer) == "string" and #peer > 0 and #peer <= 60 then
              ready = true
              if not enhancer.SameName(peer, "player") and (not queried[peer] or now - queried[peer] >= 600) then
                query(peer, now)
                sampled = sampled + 1
                if sampled >= 4 then break end
              end
            end
          end
        end
        if ready then finish() else C_Timer.After(1, poll) end
      end
      C_Timer.After(1, poll)
      return
    end
  end
end

function sync.Tick()
  if not discovery then return end
  if not joined then sync.Apply() end
  if not (joined and GetChannelName) or cancelRoster then return end
  local now = GetServerTime()
  if lastQuery and now - lastQuery < 120 then return end
  local id = GetChannelName(channelName)
  if not FLT.IsSecret(id) and type(id) == "number" and id > 0 then
    lastQuery = now
    for peer, at in pairs(queried) do if now - at >= 600 then queried[peer] = nil end end
    for peer, at in pairs(peers) do if now - at >= 600 then peers[peer] = nil end end
    roster(now)
  end
end

function sync.Start(catalog, receive, recent)
  if not (C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix) then return end
  stops, accept, snapshots = catalog, receive, recent
end

function sync.Apply()
  if not stops then return end
  discovery = Q.Get(discoveryKey) and true or false
  local wanted = Q.Get(shareKey) or discovery
  listening = comms.ListenPrefix(prefix, wanted and packet or nil) and wanted
  if discovery and not joined and JoinTemporaryChannel and GetChannelName
      and not (InCombatLockdown and InCombatLockdown()) then
    local id = GetChannelName(channelName)
    if not FLT.IsSecret(id) and type(id) == "number" then
      joined = id > 0 and "existing" or (pcall(JoinTemporaryChannel, channelName) and "owned" or nil)
    end
  elseif not discovery then
    if cancelRoster then cancelRoster() end
    if joined == "owned" and LeaveChannelByName then pcall(LeaveChannelByName, channelName) end
    joined, lastQuery, seen, peers, queried = nil, nil, {}, {}, {}
  end
end

function sync.Send(stop, stamp)
  if not Q.Get(shareKey) then return end
  local payload = sync.Encode(stop, stamp, "1.8.6")
  if IsInGuild and IsInGuild() then send(payload, "GUILD") end
  if IsInRaid and IsInRaid() then send(payload, "RAID")
  elseif IsInGroup and IsInGroup() then send(payload, "PARTY") end
end

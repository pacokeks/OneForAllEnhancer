-- Layer swap control: on/off, status text and zone changes; ties detection, search and hosting together.
local _, enhancer = ...
local FLT, S = enhancer.OneForAll, enhancer.LayerSwap
if not (FLT and S) then return end
local L, Q = FLT.L, FLT.QoL

local function conflict()
  return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("LayerSwap")
end
function S.Enabled()
  return Q.Get("layerSwap") and not conflict()
end

function S.Status(text)
  S.message = text
  if S.Refresh then S.Refresh() end
end

function S.UpdateZone()
  local zone, name = S.Zone()
  if zone == S.zone then return end
  S.zone, S.zoneName, S.pendingHost = zone, name, nil
  S.ResetReading()
  S.ClearDirectory()
  S.Stop()
  S.ResetPopulation()
end

local function inHostGroup(r)
  if not IsInGroup() or IsInRaid() then return false end
  for i = 1, 4 do
    local unit = "party" .. i
    if UnitIsGroupLeader(unit) and S.Matches(r.inviteName, GetUnitName(unit, true)) then
      local guid = UnitGUID(unit)
      if not S.secret(guid) and guid and (not r.guid or r.guid == guid) then
        r.guid = guid
        return true
      end
    end
  end
  return false
end

-- Only an invite that surely comes from another layer is accepted; every other one stays for the player.
function S.Accept()
  local r = S.run
  if not r or not r.inviter or r.joined or r.accepted or r.shard == false or not Q.Get("layerAccept")
    or IsInGroup() or not S.Enabled() or S.Zone() ~= S.zone then return end
  local host = r.hosts[r.inviter]
  local key = host and host.key and S.Matches(host.sender, r.inviteName) and host.key
  if r.want and key and key ~= r.want then return end
  S.Scan()
  if not (r.shard == true or (key and key ~= S.Key(S.current))) then return end
  if StaticPopup_Visible and not StaticPopup_Visible("PARTY_INVITE") then return end
  r.accepted = true
  local ok, result = pcall(AcceptGroup)
  if not ok or result == false then return S.Stop(L["Invitation failed"]) end
  if StaticPopup_Hide then StaticPopup_Hide("PARTY_INVITE") end
  S.Status(L["Waiting for transfer…"])
end

local function leave(r)
  if S.run ~= r or not r.leave or not Q.Get("layerLeave") then return end
  if not S.Enabled() or S.Zone() ~= S.zone or not inHostGroup(r) then return S.Stop() end
  local ok, result = pcall(C_PartyInfo and C_PartyInfo.LeaveParty or LeaveParty)
  if not ok or result == false then return S.Stop(L["Leave the group manually"]) end
  S.Stop(L["Layer changed"])
end

local function roster()
  if IsInGroup() and S.outgoing then S.outgoing = nil S.Status() end
  local r = S.run
  if not r then return end
  if not IsInGroup() then
    if r.joined then S.Stop() end
    return
  end
  if not r.inviter or not inHostGroup(r) then return S.Stop() end
  if r.joined then return end
  r.joined = true
  S.Status(L["Waiting for transfer…"])
  C_Timer.After(60, function()
    if S.run == r and not r.transferred then S.Stop(L["Transfer not confirmed"]) end
  end)
end

local function transfer()
  S.ResetReading(true)
  S.ResetPopulation(true)
  S.pendingHost, S.target = nil, nil
  local r = S.run
  if not r then return S.Status() end
  if r.transferred or not r.joined or not inHostGroup(r) or S.Zone() ~= S.zone then return S.Stop() end
  r.transferred = true
  local asked = {}
  for name in pairs(r.sent) do asked[name] = true end
  for name in pairs(r.replied) do asked[name] = true end
  S.done = { at = GetTime(), host = r.inviter, asked = asked }
  if not Q.Get("layerLeave") then return S.Stop(L["Layer changed"]) end
  S.Status(L["Layer changed"])
  C_Timer.After(6, function()
    if S.run == r then r.leave = true leave(r) end
  end)
end

local function known(full)
  local name = S.Name(full)
  local friend = C_FriendList and C_FriendList.GetFriendInfo
  if friend then
    local ok, info = pcall(friend, full)
    if not (ok and info) then ok, info = pcall(friend, name) end
    if ok and info ~= nil and not S.secret(info) then return true end
  end
  if IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo then
    local ok, count = pcall(GetNumGuildMembers)
    for i = 1, ok and not S.secret(count) and tonumber(count) or 0 do
      local okI, member = pcall(GetGuildRosterInfo, i)
      if okI and S.Name(member) == name then return true end
    end
  end
  return false
end

local declinedAt
local function decline()
  pcall(DeclineGroup)
  if not StaticPopup_Hide then return end
  pcall(StaticPopup_Hide, "PARTY_INVITE")
  -- Blizzard may show the popup after our handler ran; hide it once more unless a newer invite came in.
  local at = GetTime()
  declinedAt = at
  C_Timer.After(0, function() if declinedAt == at then pcall(StaticPopup_Hide, "PARTY_INVITE") end end)
end

-- shard is the 6th PARTY_INVITE_REQUEST value on Forever: true = another shard, false = the same one.
function S.Invited(full, shard)
  local name = S.Name(full)
  if not name then return end
  declinedAt = nil
  if S.secret(shard) then shard = nil end
  local r, now = S.run, GetTime()
  if not r or r.joined then
    -- Within a minute after a swap, invites from the other players we asked would move us again.
    local d = S.done
    if not r and d and now - d.at <= 60 and name ~= d.host and d.asked[name] and not IsInGroup() and not known(full) then
      decline()
      S.Status(L["A late invite from another host was declined. You already swapped."])
    end
    return
  end
  if shard == false and (r.sent[name] or r.replied[name]) and (r.declined or 0) < 10 and not known(full) then
    r.declined = (r.declined or 0) + 1
    r.hosts[name] = nil
    decline()
    return S.Status(L["A host on your layer invited you. Declined, still waiting."])
  end
  if r.inviter then return end
  r.inviter, r.inviteName, r.shard, r.queue = name, full, shard, {}
  S.Status(L["Invited by %s"]:format(name))
  C_Timer.After(0, function() if S.run == r then S.Accept() end end)
  C_Timer.After(60, function() if S.run == r and not r.joined then S.Stop() end end)
end

local frame = CreateFrame("Frame")
local events = { "CHAT_MSG_ADDON", "CHAT_MSG_GUILD", "CHAT_MSG_CHANNEL", "WHO_LIST_UPDATE", "PLAYER_ENTERING_WORLD",
  "ZONE_CHANGED_NEW_AREA", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_TARGET_CHANGED",
  "PLAYER_SOFT_INTERACT_CHANGED", "PLAYER_SOFT_FRIEND_CHANGED", "PLAYER_SOFT_ENEMY_CHANGED",
  "PLAYER_FOCUS_CHANGED", "GOSSIP_SHOW", "MERCHANT_SHOW", "QUEST_GREETING", "QUEST_DETAIL",
  "CHAT_MSG_MONSTER_SAY", "CHAT_MSG_MONSTER_YELL", "CHAT_MSG_MONSTER_EMOTE",
  "SHARD_TRANSFER", "SHARD_TRANSFER_CANCELLED", "PARTY_INVITE_REQUEST",
  "GROUP_ROSTER_UPDATE", "GROUP_LEFT" }

local function configure()
  for _, event in ipairs(events) do frame:UnregisterEvent(event) end
  S.pendingHost, S.outgoing, S.zone = nil, nil, nil
  S.ClearDirectory()
  S.ResetReading()
  if S.Enabled() then
    C_ChatInfo.RegisterAddonMessagePrefix("LayerSwap")
    for _, event in ipairs(events) do frame:RegisterEvent(event) end
    S.UpdateZone()
  end
  if not S.Enabled() then S.ResetPopulation() end
  S.Stop(conflict() and L["Another layer swap addon is running. Disable it and reload."] or nil)
end

frame:SetScript("OnEvent", function(_, event, a, b, c, d, _, f, zoneID, index, channel, _, _, guid)
  if event == "PLAYER_LOGIN" then configure() return end
  if not S.Enabled() then return end
  local r = S.run
  if event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED"
    or event == "UPDATE_MOUSEOVER_UNIT" or event == "PLAYER_TARGET_CHANGED"
    or event == "PLAYER_FOCUS_CHANGED" or event == "PLAYER_SOFT_FRIEND_CHANGED"
    or event == "PLAYER_SOFT_ENEMY_CHANGED" or event == "PLAYER_SOFT_INTERACT_CHANGED"
    or event == "GROUP_ROSTER_UPDATE" then
    S.QueueNearby()
  end
  if event == "CHAT_MSG_ADDON" then
    if not S.secret(a) and a == "LayerSwap" then S.Receive(c, b, d) end
  elseif event == "CHAT_MSG_CHANNEL" then S.Channel(a, b, zoneID, index, channel)
  elseif event == "CHAT_MSG_GUILD" then
    if not S.secret(a) and type(a) == "string" and a:match("^inv layer") then S.Receive("GUILD", a, b) end
  elseif event == "WHO_LIST_UPDATE" then S.Results()
  elseif event == "PARTY_INVITE_REQUEST" then S.Invited(a, f)
  elseif event == "GROUP_ROSTER_UPDATE" then roster()
  elseif event == "GROUP_LEFT" and r then S.Stop()
  elseif event == "SHARD_TRANSFER" then transfer()
  elseif event == "SHARD_TRANSFER_CANCELLED" and r and r.joined then S.Stop(L["Transfer not confirmed"])
  elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    S.UpdateZone()
    S.Scan()
    S.Refresh()
  elseif not S.current and S.zone then
    if event == "NAME_PLATE_UNIT_ADDED" then S.Observe(a)
    elseif event == "PLAYER_TARGET_CHANGED" then S.Observe("target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then S.Observe("mouseover")
    elseif event:find("^CHAT_MSG_MONSTER_") then S.Observe(nil, guid)
    else S.Scan() end
    if S.current then S.Refresh() end
  end
end)
frame:RegisterEvent("PLAYER_LOGIN")
Q.On("layerSwap", configure)
Q.On("layerHost", function() S.pendingHost = nil S.Refresh() end)
Q.On("layerLeave", function()
  if S.run and S.run.transferred and not Q.Get("layerLeave") then S.Stop(L["Layer changed"]) end
end)

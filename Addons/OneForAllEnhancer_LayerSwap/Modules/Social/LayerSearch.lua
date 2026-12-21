local _, enhancer = ...
local FLT, S = enhancer.OneForAll, enhancer.LayerSwap
if not (FLT and S) then return end
local L, Q = FLT.L, FLT.QoL

function S.Stop(message)
  if S.WhoRelease and S.inFlight then S.WhoRelease() end
  S.run = nil
  S.Status(message)
end

-- 8 hidden whispers per second, 45 rounds at most, then 8 s for an invitation, the pace LayerSwap users expect.
function S.SendBatch(r)
  if S.run ~= r or r.inviter then return end
  if IsInGroup() or S.Zone() ~= S.zone then return S.Stop() end
  r.rounds = r.rounds + 1
  local n = 0
  while r.queue[1] and n < 8 do
    local sent, code = S.Send(r.text, "WHISPER", r.queue[1])
    if code == 3 then break end
    local full = table.remove(r.queue, 1)
    n = n + 1
    if sent then
      local name = S.Name(full)
      r.sent[name], S.asked[name], r.count = full, GetTime(), r.count + 1
    else r.refused = true end
  end
  S.Status(L["Asked %d players…"]:format(r.count))
  if r.queue[1] and r.rounds < 45 then
    C_Timer.After(1, function() S.SendBatch(r) end)
    return
  end
  r.queue = {}
  if r.count == 0 then
    return S.Stop(r.refused and L["Hidden whispers are refused here. Ask your guild instead."]
      or L["The game is holding back messages. Try again in a moment."])
  end
  C_Timer.After(8, function()
    if S.run == r and not r.inviter then S.Stop(L["No host found"]) end
  end)
end

function S.Search(guild)
  if not S.Enabled() or S.run then return end
  S.UpdateZone()
  if S.zone and IsInGroup() then
    return S.Status(L["Start solo in the open world"] .. "\n" ..
      L["If you're already solo but the game says you're in a party, try /reload."])
  end
  if not S.zone or S.pendingHost or S.outgoing then
    return S.Status(L["Start solo in the open world"])
  end
  if GetTime() - (S.searchedAt or -100) < 10 then return S.Status(L["Wait a moment before searching again."]) end
  S.Scan()
  local target = S.target
  if target and target.key == S.Key(S.current) then S.target, target = nil, nil end
  if not target and not S.current then
    return S.Status(L["Reading your layer first: target or mouse over an NPC."])
  end
  if not guild and InCombatLockdown() then return S.Status(L["Try again after combat."]) end
  S.searchedAt = GetTime()
  local r = { guild = guild, sent = {}, replied = {}, hosts = {}, queue = {}, rounds = 0, count = 0,
    want = target and target.key, text = S.RequestText(target and target.id) }
  S.run = r
  S.Status(L["Looking for hosts…"])
  if guild then
    if not IsInGuild() then return S.Stop(L["Search failed"]) end
    local send = C_ChatInfo.SendChatMessage or SendChatMessage
    local ok, result = pcall(send, r.text, "GUILD")
    if not ok or result == false then return S.Stop(L["Search failed"]) end
    C_Timer.After(120, function()
      if S.run == r and not r.inviter then S.Stop(L["No host found"]) end
    end)
    return
  end
  if not S.WhoAsk(r) then return S.Stop(L["Search failed"]) end
end

function S.Heard(name, sender, id, mark, guild)
  local r = S.run
  if not r or r.joined or r.guild ~= guild or not (guild or S.Matches(r.sent[name], sender)) then return end
  local e = S.book[name] or {}
  S.book[name] = e
  e.last = mark == "p" and 3 or mark == "o" and 6 or nil
  if mark == "h" or mark == "s" then e.host = true end
  r.replied[name] = sender
  S.Record(name, id, mark)
  r.hosts[name] = mark == "h" and { sender = sender, key = S.Key(id) } or nil
  if r.inviter == name then S.Accept() end
  S.Refresh()
end

function S.Feedback(name, text)
  local r = S.run
  if not r or r.joined or not (r.sent[name] or r.replied[name]) then return end
  if text == "same" then
    r.hosts[name] = nil
    S.Record(name, S.current, "s")
  else
    r.preferences = r.preferences or {}
    r.preferences[name] = text:sub(6)
  end
end

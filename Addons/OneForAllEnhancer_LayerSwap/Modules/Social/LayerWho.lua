local _, enhancer = ...
local FLT, S = enhancer.OneForAll, enhancer.LayerSwap
if not (FLT and S and S.SendBatch) then return end
local L = FLT.L

-- Background /who: our query must not pop up Blizzard's who lists, and LayerSwap users must find us the same way.
local who = C_FriendList
local EVENT = "WHO_LIST_UPDATE"
local quiet, bands = {}, {}
-- Only API status and numeric counts. Never record player names, rows or raw Lua errors.
local trace, started = {}, 0
function S.WhoTrace(message)
  if not S.zoneCounts then return end
  if #trace >= 12 then table.remove(trace, 1) end
  trace[#trace + 1] = ("+%.1fs %s"):format(GetTime() - started, message)
end

function S.StartWhoTrace()
  trace, started = {}, GetTime()
  S.WhoTrace(("uiMapID=%d"):format(S.zone))
end

function S.WhoDebug()
  local state = not S.zoneCounts and "off" or S.zoneCounts.ready and "ready" or S.zoneCounts.failed and "failed"
    or S.inFlight and "pending" or S.run and "search" or S.WhoVisible() and "WhoFrame" or "waiting"
  return "zone=" .. state .. "\n" .. table.concat(trace, "\n")
end

local function result(ok, value)
  if not ok then return "error" end
  if S.secret(value) then return "secret" end
  if value == nil then return "nil" end
  if type(value) == "boolean" or type(value) == "number" then return tostring(value) end
  return "ok"
end
S.asked, S.book = {}, {}

local function visible(f)
  if type(f) ~= "table" or not f.IsVisible then return false end
  local ok, shown = pcall(f.IsVisible, f)
  return ok and shown == true
end

-- Hidden lists stop listening while our query runs; only their event list changes, nothing of Blizzard's is replaced.
local function mute()
  if quiet[1] then return end
  for _, f in ipairs({ LFGWhoListFrame or false, FriendsFrame or false }) do
    local listening = f and f.IsEventRegistered and not visible(f) and select(2, pcall(f.IsEventRegistered, f, EVENT))
    if listening == true and pcall(f.UnregisterEvent, f, EVENT) then quiet[#quiet + 1] = f end
  end
end

function S.WhoRelease(r)
  if r and S.inFlight ~= r then return end
  local pending = S.inFlight
  S.inFlight = nil
  if pending and pending.population and pending.snapshot == S.populationToken and S.zoneCounts and not S.zoneCounts.ready then
    S.zoneCounts.failed = true
    S.PaintPopulation()
  end
  while quiet[1] do
    local f = table.remove(quiet)
    pcall(f.RegisterEvent, f, EVENT)
  end
  if not (who and who.SetWhoToUi) or visible(LFGWhoListFrame) or visible(WhoFrame) then return end
  pcall(who.SetWhoToUi, false)
end

local function query(r)
  local tag = not S.secret(WHO_TAG_ZONE) and type(WHO_TAG_ZONE) == "string" and WHO_TAG_ZONE ~= "" and WHO_TAG_ZONE or "z-"
  local text = tag .. '"' .. S.zoneName .. '"'
  if r.population then return text end
  local z = bands[S.zone]
  r.band = z and GetTime() - z.at < 900 and table.remove(z.queue, 1) or nil
  return r.band and (text .. " " .. r.band[1] .. "-" .. r.band[2]) or text
end

function S.WhoVisible()
  return visible(LFGWhoListFrame) or visible(WhoFrame) or visible(FriendsFrame)
end

function S.WhoAsk(r)
  -- A pending full-zone query can serve a direct search too.
  if S.inFlight and S.inFlight.population and not r.population then
    S.inFlight.host = r
    return true
  end
  if not r.population and S.zoneCounts and S.zoneCounts.useForSearch and GetTime() - S.lastWho < 10 then
    local use = S.zoneCounts.useForSearch
    S.zoneCounts.useForSearch = nil
    use(r)
    return true
  end
  if not (who and who.SendWho and who.GetWhoInfo and who.GetNumWhoResults) then
    S.WhoTrace("C_FriendList=missing")
    return false
  end
  r.snapshot = S.populationToken
  local text = query(r)
  S.inFlight = r
  mute()
  local ui = who.SetWhoToUi and result(pcall(who.SetWhoToUi, true)) or "missing"
  local origin = Enum and Enum.SocialWhoOrigin and Enum.SocialWhoOrigin.Social or 1
  local ok, response
  local method = "text"
  if not S.noMap and not r.textOnly then
    ok, response = pcall(who.SendWho, text, origin, { uiMapIDs = { S.zone }, raceIDs = {}, classIDs = {} })
    S.noMap = not ok
    method = ok and "map" or "map-error/text"
  end
  if not ok then ok, response = pcall(who.SendWho, text, origin) end
  S.WhoTrace(("%s %s SetWhoToUi=%s SendWho=%s"):format(method, text, ui, result(ok, response)))
  if not ok then
    S.WhoRelease(r)
    return false
  end
  S.lastWho = GetTime()
  local function timeout()
    if S.inFlight ~= r then return end
    if r.snapshot == S.populationToken then S.WhoTrace("WHO_LIST_UPDATE=timeout") end
    if r.population and not r.host then S.WhoRelease(r) return end
    if S.run == (r.host or r) then S.Stop(L["The player search got no answer. Try again in a moment."]) end
  end
  C_Timer.After(5, function()
    if S.inFlight ~= r then return end
    -- Allow a late zone reply without delaying host searches.
    if r.population and not r.host and S.zoneCounts and r.snapshot == S.populationToken then
      C_Timer.After(4, timeout)
    else
      timeout()
    end
  end)
  C_Timer.After(30, function() S.WhoRelease(r) end)
  return true
end

local function guildName()
  if not IsInGuild() or not GetGuildInfo then return end
  local ok, name = pcall(GetGuildInfo, "player")
  if ok and not S.secret(name) and type(name) == "string" and name ~= "" then return name end
end

-- Recently asked players are skipped for 15 minutes unless they host; hosts go first, busy or off hosts last.
local function order(list, out, now)
  local first, rest, last = {}, {}, {}
  for _, full in ipairs(list) do
    local name = S.Name(full)
    local e, at = S.book[name], S.asked[name]
    if at and now - at < 900 and not (e and e.host) then out.before = out.before + 1
    elseif e and e.last then
      last[#last + 1] = full
      e.last = e.last > 1 and e.last - 1 or nil
    elseif e and e.host then first[#first + 1] = full
    else rest[#rest + 1] = full end
  end
  for _, part in ipairs({ first, rest, last }) do
    for _, full in ipairs(part) do out[#out + 1] = full end
  end
end

-- A full list is asked again by level range, the busiest range first: 1-19, then tens, then 60.
local function splitLevels(levels)
  local count = {}
  for _, lv in ipairs(levels) do
    local lo = lv >= 60 and 60 or lv < 20 and 1 or lv - lv % 10
    count[lo] = (count[lo] or 0) + 1
  end
  local queue = {}
  for _, lo in ipairs({ 1, 20, 30, 40, 50, 60 }) do
    queue[#queue + 1] = { lo, lo == 1 and 19 or lo == 60 and 60 or lo + 9, n = count[lo] or 0 }
  end
  table.sort(queue, function(x, y)
    if x.n ~= y.n then return x.n > y.n end
    return x[1] > y[1]
  end)
  bands[S.zone] = { at = GetTime(), queue = queue }
end

local function dispatch(r, n, levels, here, others, mates)
  if not r.band and n >= 50 then splitLevels(levels) end
  local names, now = { before = 0 }, GetTime()
  for _, list in ipairs({ here, others, mates }) do order(list, names, now) end
  if #names == 0 then
    return S.Stop(names.before > 0 and L["Everyone here was asked recently. Try later or ask your guild."]
      or L["The search found nobody else. Try again in a moment or ask your guild."])
  end
  for i, full in ipairs(names) do r.queue[i] = full end
  S.SendBatch(r)
end

function S.Results()
  local r = S.inFlight
  if not r then S.WhoTrace("WHO_LIST_UPDATE=unmatched") return end
  local okN, n, total = pcall(who.GetNumWhoResults)
  if r.snapshot == S.populationToken then
    S.WhoTrace(("WHO_LIST_UPDATE n=%s total=%s"):format(result(okN, n), result(okN, total)))
  end
  if not okN or S.secret(n) or type(n) ~= "number" then
    n = 0
  elseif not r.band and S.zoneCounts then
    S.CountWho(r, n, total)
  end
  if r.population and r.host then
    r = r.host
    S.inFlight = r
  end
  local mine = S.run == r
  local cache = r.population and S.zoneCounts and r.snapshot == S.populationToken
  local me, own = S.Me(), guildName()
  local here, others, mates, seen, levels = {}, {}, {}, {}, {}
  for i = 1, (mine or cache) and math.min(n, 49) or 0 do
    local ok, info = pcall(who.GetWhoInfo, i)
    if ok and type(info) == "table" and not S.secret(info) then
      if not S.secret(info.level) and type(info.level) == "number" then levels[#levels + 1] = info.level end
      local full = info.fullName
      local name = S.Name(full)
      if name and name ~= me and not seen[name] then
        seen[name] = true
        local area, guild = info.area, info.fullGuildName
        if own and not S.secret(guild) and S.Name(guild) == own then
          mates[#mates + 1] = full
        elseif not S.secret(area) and area == S.zoneName then here[#here + 1] = full
        else others[#others + 1] = full end
      end
    end
  end
  S.WhoRelease(r)
  if cache and next(seen) then
    -- A click just after the automatic query would otherwise hit the server throttle.
    S.zoneCounts.useForSearch = function(search)
      dispatch(search, n, levels, here, others, mates)
    end
  end
  if mine then dispatch(r, n, levels, here, others, mates) end
end

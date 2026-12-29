-- Layer swap messages: name handling and the addon message format between layer swap users.
local _, enhancer = ...
local FLT, S, comms = enhancer.OneForAll, enhancer.LayerSwap, enhancer.PeerComms
if not (FLT and S and comms) then return end
local L, Q = FLT.L, FLT.QoL

function S.Name(name)
  if S.secret(name) or type(name) ~= "string" then return end
  return name:match("^([^%-|%c]+)")
end

function S.Matches(expected, actual)
  local name = S.Name(actual)
  if not name or not expected then return false end
  if expected == actual then return true end
  if expected ~= name and actual ~= name then return false end
  local realm = GetNormalizedRealmName and GetNormalizedRealmName()
  local full = expected == name and actual or expected
  return type(realm) == "string" and full == name .. "-" .. realm
end

function S.Me()
  local name, surname = UnitName("player")
  if S.secret(name) or not name then return end
  if not S.secret(surname) and surname and surname ~= "" then
    local sep = Constants and Constants.CharacterNameSeparatorConsts
    name = name .. (sep and sep.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. surname
  end
  return name
end

function S.Send(text, kind, recipient)
  local ok, result = comms.SendPrefix("LayerSwap", text, kind, recipient)
  if not ok or S.secret(result) then return false end
  return result == 0 or result == true, result
end

-- Requests carry the preferred play settings ("p5.3"); LayerSwap hosts answer with theirs.
local function whole(n)
  return not S.secret(n) and type(n) == "number" and n >= 0 and n % 1 == 0
end
function S.Pref()
  local get = C_AccountServices and C_AccountServices.GetPreferredPlaySettings
  if not get then return end
  local ok, ready, language, region = pcall(get)
  if ok and not S.secret(ready) and ready == true and whole(language) and whole(region) then
    return ("%d.%d"):format(language, region)
  end
end

function S.RequestText(want)
  local route = want and (" want " .. want) or (S.current and " not " .. S.current or "")
  local pref = S.Pref()
  local text = ("inv layer <LS %d%s r3%s"):format(S.zone, route, pref and " p" .. pref or "")
  local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(S.zone, "player")
  if not S.secret(pos) and pos then
    local x, y = pos.x, pos.y
    if pos.GetXY then x, y = pos:GetXY() end
    if not S.secret(x) and not S.secret(y) and x and y and x >= 0 and y >= 0 and x <= 1 and y <= 1 then
      text = text .. (" %.1f,%.1f"):format(x * 100, y * 100)
    end
  end
  return text .. ">"
end

function S.Parse(text)
  local zone, body = text:match("^inv layer <LS (%d+) (.-)>$")
  if not zone then return end
  local ask = { zone = tonumber(zone), avoid = {} }
  local pending, rules
  for token in body:gmatch("%S+") do
    if pending then
      local key = S.Key(token)
      if not key then return end
      if pending == "want" then ask.want = key else ask.avoid[key] = true end
      pending = nil
    elseif token == "want" or token == "not" then pending = token
    elseif token:match("^r%d+$") then rules = tonumber(token:sub(2))
    elseif token:match("^p%d+%.%d+$") then ask.pref = token:sub(2)
    elseif not token:match("^%d+%.?%d*,%d+%.?%d*$") then return end
  end
  if not pending and rules and rules >= 3 then return ask end
end

function S.Channel(text, sender, zoneID, index, channel)
  if not Q.Get("layerHost") or S.secret(text) or type(text) ~= "string" or #text > 255
    or not text:find("^inv layer <LS ") or S.secret(channel) or type(channel) ~= "string" then return end
  local base = channel:lower()
  if base ~= "layer" and base ~= "layerswap" and (S.secret(zoneID) or zoneID ~= 1) then return end
  local name, ask = S.Name(sender), S.Parse(text)
  if not name or name == S.Me() or not ask then return end
  if base == "layer" and not S.secret(index) and type(index) == "number" and index > 0 then ask.channel = index end
  S.Host(name, sender, ask, false)
end

local notes = {}
function S.Receive(kind, text, sender)
  if S.secret(text) or S.secret(sender) or S.secret(kind) or type(text) ~= "string" or #text > 255 then return end
  local name = S.Name(sender)
  if not name or name == S.Me() then return end
  local guild = kind == "GUILD"
  if kind ~= "WHISPER" and not guild and kind ~= "CHANNEL" then return end
  local to, id, zone, mark = text:match("^heard ([^|]+)|([^|]+)|([^|]+)|([hsop%-])$")
  if to then
    if to == S.Me() and tonumber(zone) == S.zone and (S.Key(id) or id == "-") then
      S.Heard(name, sender, id, mark, guild)
    end
    return
  end
  local claimed = text:match("^claim (.+)$")
  if claimed then
    local p = S.pendingHost
    if p and p.name == claimed and ((guild and p.guild) or (kind == "CHANNEL" and p.channel)) then
      S.pendingHost = nil
    end
    return
  end
  if text == "same" or text:match("^pref %d+%.%d+$") then
    S.Feedback(name, text)
    return
  end
  if kind == "CHANNEL" then return end
  local ask = S.Parse(text)
  if ask then S.Host(name, sender, ask, guild) return end
  if not Q.Get("layerHost") or not guild then return end
  -- Older guild requests send routing notes before the visible chat line.
  local now = GetTime()
  for who, n in pairs(notes) do if now - n.at > 10 then notes[who] = nil end end
  if text == "inv layer" then
    local note = notes[name]
    notes[name] = nil
    if note and note.zone and note.route then S.Host(name, sender, note, true) end
    return
  end
  local op, value = text:match("^(%a+) ?([%d%-]*)$")
  local n = notes[name] or { at = now, avoid = {} }
  if op == "zone" then n.zone = tonumber(value)
  elseif op == "any" or ((op == "not" or op == "want") and S.Key(value)) then
    n.want, n.avoid, n.route = nil, {}, true
    if op == "not" then n.avoid[S.Key(value)] = true elseif op == "want" then n.want = S.Key(value) end
  else return end
  notes[name] = n
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q = FLT and FLT.QoL
if not (Q and enhancer.OptionEvents and UnitName and GetTime) then return end

local lower = strlower or string.lower
local function private(v) return issecretvalue and issecretvalue(v) end
local function incoming(author, guid)
  if private(author) or private(guid) or type(author) ~= "string" then return end
  if guid and guid ~= "" and UnitGUID and guid == UnitGUID("player") then return end
  local first, last = UnitName("player")
  if not first or author == first or (last and (author == first.." "..last or author == first.."-"..last)) then return end
  return first, last
end

local function play(name)
  if PlaySoundFile then PlaySoundFile("Interface\\AddOns\\OneForAllEnhancer\\Assets\\"..name..".mp3", "SFX") end
end

local recent = {}
local function whisper(_, _, text, author, ...)
  local guid = select(10, ...)
  if private(text) or type(text) ~= "string" or not incoming(author, guid) then return end
  local now = GetTime()
  for who, time in pairs(recent) do if now-time >= 10 then recent[who] = nil end end
  local key = guid and guid ~= "" and guid or author
  if not recent[key] then play("Whisper") end
  recent[key] = now
end
enhancer.OptionEvents("whisperSound", "CHAT_MSG_WHISPER CHAT_MSG_BN_WHISPER", whisper,
  function(on) if not on then recent = {} end end)

-- Only colour plain words. Skip entire links, textures, protected names and existing colours.
local ends = {H="|h", T="|t", A="|a", K="|k", c="|r", C="|r"}
local function highlight(text, first, last)
  first, last = lower(first), last and lower(last)
  local function matches(word)
    word = lower(word)
    return word == first or word == last
  end
  local function plain(s)
    return (s:gsub("[%w_\128-\255]+", function(word)
      if matches(word) then return "|cffffcc00"..word.."|r" end
    end):gsub("|r |cffffcc00", " "))
  end
  local parts, pos = {}, 1
  while true do
    local start = text:find("|", pos, true)
    if not start then break end
    parts[#parts+1] = plain(text:sub(pos,start-1))
    local code = text:sub(start+1,start+1)
    local stop = ends[code]
    local finish = start+1
    if stop then
      finish = text:find(stop,start+2,true)
      if finish and code == "H" then finish = text:find(stop,finish+2,true) end
      finish = finish and finish+1 or #text
    end
    parts[#parts+1] = text:sub(start,finish)
    pos = finish+1
  end
  parts[#parts+1] = plain(text:sub(pos))
  return table.concat(parts)
end

local nextSound = 0
local function mention(_, event, text, author, ...)
  if private(text) or type(text) ~= "string" then return false end
  local first, last = incoming(author, select(10,...))
  if not first then return false end
  local result = highlight(text, first, last)
  if result == text then return false end
  -- Chat filters run once per tab. A whisper already has its own sound.
  if Q.Get("mentionSound") and GetTime() >= nextSound and not (event == "CHAT_MSG_WHISPER" and Q.Get("whisperSound")) then
    nextSound = GetTime()+3
    play("Mention")
  end
  return false, result, author, ...
end
local active = false
enhancer.OptionEvents("highlightMentions", "", nil, function(on)
  local add = ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter or ChatFrame_AddMessageEventFilter
  local remove = ChatFrameUtil and ChatFrameUtil.RemoveMessageEventFilter or ChatFrame_RemoveMessageEventFilter
  on = not not on
  if not (add and remove) or active == on then return end
  active = on
  local apply = on and add or remove
  for kind in ("SAY YELL EMOTE GUILD OFFICER PARTY PARTY_LEADER RAID RAID_LEADER RAID_WARNING INSTANCE_CHAT INSTANCE_CHAT_LEADER CHANNEL WHISPER"):gmatch("%S+") do
    apply("CHAT_MSG_"..kind, mention)
  end
end)

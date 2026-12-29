-- Enhancer users in guild and group tell each other the scores they know of other players.
-- GSAsk1: "Name;Name", GSKnow1: "Name:score:item level:age in minutes;..."
local _, enhancer = ...
local FLT, GS, comms = enhancer.OneForAll, enhancer.GearScore, enhancer.PeerComms
if not (FLT and FLT.QoL and GS and GS.Finder and comms and C_Timer) then return end

local Q, finder = FLT.QoL, GS.Finder
local ASK, KNOW = "GSAsk1", "GSKnow1"
local AGAIN, WAIT, MAX = 600, 60, 40 -- seconds until a name is asked again, seconds an answer counts, names in a queue
local asked = {} -- [name] = time
local queue, asking = {}, false
local answers, answering = {}, false -- [name] = { channel, age in minutes }

local function active() return Q.Get("gsSharing") and Q.Get("gsRelay") end

local function send(topic, items, channel)
  local limit, packet = comms.PayloadLimit(topic), ""
  for _, item in ipairs(items) do
    if packet ~= "" and #packet + #item + 1 > limit then
      comms.Send(topic, packet, channel)
      packet = ""
    end
    packet = packet == "" and item or packet .. ";" .. item
  end
  if packet ~= "" then comms.Send(topic, packet, channel) end
end

function finder.seek(name)
  local now = GetTime()
  if not active() or #queue >= MAX or name == finder.unit("player") or now < (asked[name] or -AGAIN) + AGAIN then return end
  local group, guild = comms.GroupChannel(), IsInGuild and IsInGuild()
  if not (group or guild) then return end
  asked[name] = now
  queue[#queue + 1] = name
  if asking then return end
  asking = true
  C_Timer.After(0.5, function()
    asking = false
    local names = queue
    queue = {}
    if not active() then return end
    if IsInGuild and IsInGuild() then send(ASK, names, "GUILD") end
    group = comms.GroupChannel()
    if group then send(ASK, names, group) end
  end)
end

-- Everyone waits a random moment; whoever hears an answer at least as recent keeps quiet.
local function answer()
  answering = false
  local lists = {}
  for name, entry in pairs(answers) do
    local score, level, shared, age = finder.lookup(name)
    if score and age and shared ~= "peer" then
      local list = lists[entry[1]] or {}
      lists[entry[1]] = list
      list[#list + 1] = ("%s:%d:%d:%d"):format(name, score, level, math.floor(age / 60))
    end
  end
  answers = {}
  if not active() then return end
  for channel, list in pairs(lists) do send(KNOW, list, channel) end
end

comms.Listen(ASK, function(payload, channel)
  if not active() then return end
  local count = 0
  for _ in pairs(answers) do count = count + 1 end
  for name in payload:gmatch("[^;]+") do
    local score, _, shared, age = finder.lookup(name)
    if score and age and shared ~= "peer" and not answers[name] and count < MAX then
      answers[name], count = { channel, math.floor(age / 60) }, count + 1
    end
  end
  if count > 0 and not answering then
    answering = true
    C_Timer.After(0.5 + math.random() * 2.5, answer)
  end
end, true)

comms.Listen(KNOW, function(payload, channel)
  if not active() then return end
  for item in payload:gmatch("[^;]+") do
    local name, score, level, age = item:match("^([^:]+):(%d+):(%d+):(%d+)$")
    name = name and finder.name(name)
    if name then
      score, level, age = tonumber(score), tonumber(level), tonumber(age)
      local mine = answers[name]
      if mine and mine[1] == channel and age <= mine[2] then answers[name] = nil end
      if asked[name] and GetTime() - asked[name] < WAIT and score > 0 and score <= 5000 and level <= 400 and age <= 90 * 1440 then
        finder.learn(name, score, level, age * 60)
      end
    end
  end
end, true)

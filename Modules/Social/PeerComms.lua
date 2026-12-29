-- enhancer.PeerComms: every addon message the Enhancer sends or receives.
-- Listen/Send: between Enhancer users in group and guild, by topic. ListenPrefix/SendPrefix: the message format of
-- another addon under its own prefix (GearScore, SmartBuff, PallyPower, ...), passed on unchanged.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end

local prefix, maxBytes = "OFAEnhancer", 240
local channels = { GUILD = true, PARTY = true, RAID = true, INSTANCE_CHAT = true }
local handlers, instanceTopics, registered = {}, {}, {}
local foreign = {} -- [prefix] = handler
local frame = CreateFrame("Frame")
local comms = {}
enhancer.PeerComms = comms

local function register(tag)
  local chat = C_ChatInfo
  if not registered[tag] and chat and chat.RegisterAddonMessagePrefix then
    local ok, result = pcall(chat.RegisterAddonMessagePrefix, tag)
    -- false also means "already there": the other addon may have registered its prefix first
    registered[tag] = ok and result ~= false
      or chat.IsAddonMessagePrefixRegistered and chat.IsAddonMessagePrefixRegistered(tag) or false
  end
  return registered[tag] or false
end

local function updateEvent()
  if next(handlers) or next(foreign) then
    frame:RegisterEvent("CHAT_MSG_ADDON")
  else
    frame:UnregisterEvent("CHAT_MSG_ADDON")
  end
end

function comms.Listen(topic, handler, allowInstance)
  handlers[topic] = handler
  instanceTopics[topic] = handler and allowInstance or nil
  updateEvent()
end

-- One handler(text, channel, sender) per prefix; nil stops listening. False when the prefix is not available.
function comms.ListenPrefix(tag, handler)
  if handler and not register(tag) then return false end
  foreign[tag] = handler
  updateEvent()
  return true
end

-- Returns pcall's result: whether the call ran, then what WoW answered.
function comms.SendPrefix(tag, text, channel, target)
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false end
  return pcall(C_ChatInfo.SendAddonMessage, tag, text, channel, target)
end

local function groupChannel()
  if IsInRaid and IsInRaid() then return "RAID" end
  if IsInGroup and IsInGroup() then return "PARTY" end
end

function comms.GroupChannel()
  if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  return groupChannel()
end
comms.HomeGroupChannel = groupChannel

function comms.PayloadLimit(topic)
  return maxBytes - #topic - 3
end

function comms.Send(topic, payload, channel)
  -- Omit the channel to send once to the current group and once to the guild.
  local packet = "1\t" .. topic .. "\t" .. payload
  if #packet > maxBytes or packet:find("%z") then return nil, "invalid packet" end
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage and register(prefix)) then return nil, "prefix or API unavailable" end
  if channel == "INSTANCE_CHAT" then
    if comms.GroupChannel() == channel then return pcall(C_ChatInfo.SendAddonMessage, prefix, packet, channel) end
    return
  end
  local group = groupChannel()
  if (not channel or channel == group) and group then
    if channel then return pcall(C_ChatInfo.SendAddonMessage, prefix, packet, group) end
    pcall(C_ChatInfo.SendAddonMessage, prefix, packet, group)
  end
  if (not channel or channel == "GUILD") and IsInGuild and IsInGuild() then
    return pcall(C_ChatInfo.SendAddonMessage, prefix, packet, "GUILD")
  end
  return nil, "channel unavailable"
end

frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, tag, packet, channel, sender)
  if event == "PLAYER_LOGIN" then
    self:UnregisterEvent(event)
    register(prefix)
    return
  end
  if FLT.IsSecret(tag, packet, channel, sender) or type(sender) ~= "string" or type(packet) ~= "string" then return end
  if foreign[tag] then
    FLT.SafeCall("EnhancerComm", foreign[tag], packet, channel, sender)
    return
  end
  if tag ~= prefix or not channels[channel] or #packet > maxBytes then return end
  local topic, payload = packet:match("^1\t([%w_]+)\t([^%z]*)$")
  local handler = handlers[topic]
  if handler and (channel ~= "INSTANCE_CHAT" or instanceTopics[topic]) then
    FLT.SafeCall("EnhancerComm", handler, payload, channel, sender)
  end
end)

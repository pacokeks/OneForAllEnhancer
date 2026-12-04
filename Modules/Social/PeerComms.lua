local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end

local prefix, maxBytes = "OFAEnhancer", 240
local channels = { GUILD = true, PARTY = true, RAID = true, INSTANCE_CHAT = true }
local handlers, instanceTopics, registered = {}, {}, false
local frame = CreateFrame("Frame")
local comms = {}
enhancer.PeerComms = comms

local function register()
  if not registered and C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    local ok, result = pcall(C_ChatInfo.RegisterAddonMessagePrefix, prefix)
    registered = ok and result ~= false
  end
  return registered
end

function comms.Listen(topic, handler, allowInstance)
  handlers[topic] = handler
  instanceTopics[topic] = handler and allowInstance or nil
  if handler then
    frame:RegisterEvent("CHAT_MSG_ADDON")
  elseif not next(handlers) then
    frame:UnregisterEvent("CHAT_MSG_ADDON")
  end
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
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage and register()) then return nil, "prefix or API unavailable" end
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
    register()
    return
  end
  if FLT.IsSecret(tag, packet, channel, sender) or tag ~= prefix or not channels[channel]
      or type(sender) ~= "string" or type(packet) ~= "string" or #packet > maxBytes then return end
  local topic, payload = packet:match("^1\t([%w_]+)\t([^%z]*)$")
  local handler = handlers[topic]
  if handler and (channel ~= "INSTANCE_CHAT" or instanceTopics[topic]) then
    FLT.SafeCall("EnhancerComm", handler, payload, channel, sender)
  end
end)

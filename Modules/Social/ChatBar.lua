local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and ChatEdit_ChooseBoxForSend and ChatEdit_ActivateChat and ChatEdit_UpdateHeader
  and ChatFrame_OpenChat and GetChannelName and CreateFrame) then return end

local Q = FLT.QoL
local isSecret = FLT.IsSecret or function() return false end
local types = { "SAY", "YELL", "PARTY", "RAID", "RAID_WARNING", "INSTANCE_CHAT", "GUILD", "OFFICER", "WHISPER", "EMOTE" }
local WHISPER_PREFIX = "/w " -- SLASH_WHISPER1 can be /cw
local bar = {}
enhancer.ChatBar = bar

local promptBox, promptText
local function available(kind)
  if kind == "PARTY" then return IsInGroup() end
  if kind == "RAID" then return IsInRaid() end
  if kind == "RAID_WARNING" then return IsInRaid() and (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) end
  if kind == "INSTANCE_CHAT" then return IsInGroup(LE_PARTY_CATEGORY_INSTANCE) end
  if kind == "GUILD" then return IsInGuild() end
  if kind == "OFFICER" then
    return IsInGuild() and C_GuildInfo and C_GuildInfo.CanEditOfficerNote and C_GuildInfo.CanEditOfficerNote()
  end
  return true
end

local function channelKey(name)
  return name:match("^(.-) %- ") or name
end

local function entries(all)
  local list, hidden = {}, Q.Get("chatBarHidden")
  local function add(kind, title, id)
    local key = id and "CHANNEL:" .. channelKey(title) or kind
    if all then
      list[#list + 1] = { key = key, label = id and id .. ". " .. title or title, checked = hidden[key] or false }
    elseif not hidden[key] then
      local label = kind == "RAID_WARNING" and "!" or kind == "INSTANCE_CHAT" and "I" or kind == "WHISPER" and "W"
        or kind == "YELL" and "Y" or kind == "PARTY" and "P"
        or (id and Q.Get("chatBarNumbers") and tostring(id)) or title:match("^.[\128-\191]*")
      list[#list + 1] = { kind = kind, title = title, label = label, id = id }
    end
  end
  for _, kind in ipairs(types) do
    if all or available(kind) then
      -- CHAT_MSG_WHISPER names incoming whispers only
      add(kind, kind == "WHISPER" and WHISPER or _G["CHAT_MSG_" .. kind] or kind)
    end
  end
  local joined = all and {}
  if all or Q.Get("chatBarChannels") then
    for i = 1, 20 do
      local id, name = GetChannelName(i)
      if id and id > 0 and name and name ~= "" and
        (all or not Q.Get("chatBarFilter") or (name ~= "GlobalComm" and name ~= "ttgssync" and not name:match("^Sky"))) then
        add("CHANNEL", name, id)
        if all then joined[channelKey(name)] = true end
      end
    end
  end
  if all then
    for key in pairs(hidden) do
      local name = key:match("^CHANNEL:(.+)")
      if name and not joined[name] then list[#list + 1] = { key = key, label = name, checked = true } end
    end
  end
  return list
end
bar.Entries = entries


function bar.Click(entry, mouse)
  local kind, target = entry.kind
  if mouse == "RightButton" and kind ~= "WHISPER" then return end
  if entry.id then
    local id, name = GetChannelName(entry.id)
    if id ~= entry.id or name ~= entry.title then return bar.Refresh() end
  elseif not available(kind) then return bar.Refresh() end
  local box = ChatEdit_ChooseBoxForSend()
  if not box then return end
  if box == promptBox then
    local text = box:GetText()
    if not isSecret(text) and text == promptText then box:SetText(text:sub(#WHISPER_PREFIX + 1)) end
    promptBox, promptText = nil, nil
  end
  if kind == "WHISPER" then
    local getTarget
    if mouse == "RightButton" then getTarget = ChatEdit_GetLastTellTarget
    elseif IsShiftKeyDown() then getTarget = ChatEdit_GetLastToldTarget end
    if getTarget then
      local name, chat = getTarget()
      if not isSecret(name) and name and name ~= "" then
        target = name
        if chat == "BN_WHISPER" then kind = chat end
      end
    end
    if not target then
      local draft = box:GetText()
      if isSecret(draft) then return end
      if draft:sub(1, #WHISPER_PREFIX) ~= WHISPER_PREFIX then
        draft = WHISPER_PREFIX .. draft
        promptBox, promptText = box, draft
      end
      ChatFrame_OpenChat(draft, box.chatFrame)
      box:SetCursorPosition(#WHISPER_PREFIX)
      return
    end
  end
  ChatEdit_ActivateChat(box)
  if target then box:SetAttribute("tellTarget", target) end
  if entry.id then box:SetAttribute("channelTarget", entry.id) end
  box:SetAttribute("chatType", kind)
  ChatEdit_UpdateHeader(box)
end

local changes = { "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "CHANNEL_UI_UPDATE", "UPDATE_CHAT_COLOR" }
local messages = { "CHANNEL", "BN_WHISPER", "PARTY_LEADER", "RAID_LEADER", "INSTANCE_CHAT_LEADER", "TEXT_EMOTE" }
for _, kind in ipairs(types) do messages[#messages + 1] = kind end
local events = CreateFrame("Frame")
local function apply()
  events:UnregisterAllEvents()
  if Q.Get("chatBar") then
    for _, event in ipairs(changes) do events:RegisterEvent(event) end
    if Q.Get("chatBarFlash") then
      for _, kind in ipairs(messages) do events:RegisterEvent("CHAT_MSG_" .. kind) end
    end
  end
  bar.Refresh()
end

events:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_LOGIN" then return apply() end
  local kind = event:match("^CHAT_MSG_(.+)")
  if not kind then return bar.Refresh() end
  local id = select(8, ...)
  if kind == "CHANNEL" and isSecret(id) then return end
  if kind == "BN_WHISPER" then kind = "WHISPER" end
  if kind == "TEXT_EMOTE" then kind = "EMOTE" end
  bar.Flash((kind:gsub("_LEADER$", "")), id)
end)

function enhancer.ChatBarBrightness()
  local value = Q.Get("chatBarDim")
  -- The original switch stored true for 55% and false for full brightness.
  if type(value) ~= "number" then return value == true and 55 or 100 end
  return math.max(10, math.min(100, value))
end

function bar.Start()
  Q.On("chatBar", apply)
  Q.On("chatBarFlash", apply)
  Q.On("chatBarPosition", function()
    Q.Set("chatBarX", 0)
    Q.Set("chatBarY", 0)
    if enhancer.Settings and enhancer.Settings.ResetChatOffsets then enhancer.Settings.ResetChatOffsets() end
    bar.Refresh()
  end)
  for _, key in ipairs({ "Design", "Vertical", "Reverse", "Size", "Labels", "Inside", "Numbers", "Dim", "Border", "Locked",
    "Thickness", "Spacing", "X", "Y", "Channels", "Hidden", "Filter" }) do Q.On("chatBar" .. key, bar.Refresh) end
  function enhancer.ChatBarOptions() return entries(true) end
  enhancer.ChatBar = nil
  events:RegisterEvent("PLAYER_LOGIN")
end

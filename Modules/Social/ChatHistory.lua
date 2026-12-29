-- Chat history: saves the chat frames' lines and restores them after /reload or login.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local Q = FLT.QoL
local combatLogEvents = CreateFrame("Frame")
combatLogEvents:RegisterEvent("PLAYER_LOGIN")
combatLogEvents:SetScript("OnEvent", function(self, event)
  if event == "PLAYER_LOGIN" then
    self:UnregisterEvent(event)
    if not Q.Get("hideCombatLog") then return end
    if not ChatFrame2.isDocked then
      print(FLT.L["OneForAll Enhancer: Dock the combat log and reload to hide its tab."])
      return
    end
    hooksecurefunc("FCF_SetTabPosition", function()
      ChatFrame2Tab:SetPoint("BOTTOMLEFT", ChatFrame1Tab, "BOTTOMRIGHT", 0, 0)
    end)
    self:RegisterEvent("UPDATE_CHAT_WINDOWS")
  end
  ChatFrame2Tab:EnableMouse(false)
  ChatFrame2Tab:SetText(" ")
  ChatFrame2Tab:SetScale(0.01)
  ChatFrame2Tab:SetWidth(0.01)
  ChatFrame2Tab:SetHeight(0.01)
end)

local function limit()
  local value = tonumber(Q.Get("chatScrollbackLines")) or Q.DEFAULTS.chatScrollbackLines
  return math.max(1, math.min(1000, math.floor(value)))
end
enhancer.ChatHistoryLimit = limit

local function eachChatFrame(callback)
  for i = 1, NUM_CHAT_WINDOWS or 10 do
    local name = "ChatFrame" .. i
    local frame = _G[name]
    if frame and i ~= 2 and frame ~= COMBATLOG and not frame.isTemporary
        and frame.GetNumMessages and frame.GetMessageInfo then
      callback(frame, name)
    end
  end
end

local function plainNumber(value)
  if (not issecretvalue or not issecretvalue(value)) and type(value) == "number" then return value end
end

local function messageCount(frame)
  return plainNumber(frame:GetNumMessages()) or 0
end

local function ensureCapacity(frame, needed)
  if frame.GetMaxLines and frame.SetMaxLines and (plainNumber(frame:GetMaxLines()) or 0) < needed then
    frame:SetMaxLines(needed)
  end
end

local addonNames = {smartbuff = true, dbm = true, ["deadly boss mods"] = true, bagnon = true, questietrace = true}
local excludedEntries = setmetatable({}, {__mode = "k"})
local hookedFrames = {}

local function entryAt(frame, index)
  local buffer = frame.historyBuffer
  local entry = buffer and buffer.GetEntryAtIndex and buffer:GetEntryAtIndex(index)
  if (not issecretvalue or not issecretvalue(entry)) and type(entry) == "table" then return entry end
end

local function watchAddonMessages(frame)
  if hookedFrames[frame] or not (frame.AddMessage and debugstack and hooksecurefunc) then return end
  hookedFrames[frame] = true
  hooksecurefunc(frame, "AddMessage", function(self)
    if not Q.Get("chatScrollback") then return end
    local stack = FLT.Str(debugstack(2, 10, 0))
    if not stack then return end
    stack = stack:lower():gsub("\\", "/")
    for addon in stack:gmatch("/addons/([%w_-]+)/") do
      if addonNames[addon] or addon:match("^dbm%-") or addon:match("^bagnon_") then
        local entry = entryAt(self, 1)
        if entry then excludedEntries[entry] = true end
        return
      end
    end
  end)
end

local function applyCapacity()
  if not Q.Get("chatScrollback") then return end
  local cap = limit()
  eachChatFrame(function(frame)
    watchAddonMessages(frame)
    ensureCapacity(frame, cap)
  end)
end

local function noticeText(text)
  return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    :gsub("|Htimestamp:[^|]*|h.-|h%s*", "")
    :gsub("|H[^|]*|h(.-)|h", "%1")
    :gsub("^%[%d%d?:%d%d[^%]]*%]%s*", ""))
end

local noticePatterns = {}
for _, key in ipairs({
  "CHAT_YOU_JOINED_NOTICE", "CHAT_YOU_JOINED_NOTICE_BN",
  "CHAT_YOU_LEFT_NOTICE", "CHAT_YOU_LEFT_NOTICE_BN",
  "CHAT_YOU_CHANGED_NOTICE", "CHAT_YOU_CHANGED_NOTICE_BN",
  "GUILD_MOTD_TEMPLATE",
}) do
  local template = _G[key]
  if type(template) == "string" and template ~= "" then
    local pattern = noticeText(template):gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
    pattern = pattern:gsub("%%%%%d+%%%$[sd]", ".-"):gsub("%%%%[sd]", ".-")
    noticePatterns[#noticePatterns + 1] = "^" .. pattern .. "$"
  end
end

local function excludedText(text)
  if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return false end
  local visible = noticeText(text)
  local addon = visible:match("^%[([^%]]+)%]") or visible:match("^<([^>]+)>")
    or visible:match("^([%w ]+):") or visible:match("^(%S+) [rRvV]?%d")
  if addon and addonNames[addon:lower()] then return true end
  if visible:match("^Bagnon Character data converted ") or visible:match("^/sbm%s+%-%s+") then return true end
  for _, pattern in ipairs(noticePatterns) do
    if visible:match(pattern) then return true end
  end
  return false
end

local function save()
  if not Q.Get("chatScrollback") then return end
  local cap, windows = limit(), {}
  eachChatFrame(function(frame, name)
    local lines = {}
    local count = messageCount(frame)
    for index = count, 1, -1 do
      local text, r, g, b = frame:GetMessageInfo(index)
      -- The scrollback buffer indexes from newest to oldest, opposite GetMessageInfo.
      local excluded = excludedEntries[entryAt(frame, count - index + 1)]
      if not excluded and (not issecretvalue or not issecretvalue(text)) and type(text) == "string" and not excludedText(text) then
        -- Battle.net account links and protected names are session-specific.
        text = text:gsub("|HBNplayer:[^|]*|h(.-)|h", "%1"):gsub("|K.-|k", "???")
        lines[#lines + 1] = {text, plainNumber(r) or 1, plainNumber(g) or 1, plainNumber(b) or 1}
        if #lines == cap then break end
      end
    end
    for i = 1, math.floor(#lines / 2) do
      local j = #lines - i + 1
      lines[i], lines[j] = lines[j], lines[i]
    end
    if #lines > 0 then windows[name] = lines end
  end)
  -- kept by GUID: on WoW Forever characters with the same first name share this per-character file
  local saved = OneForAllEnhancerChatHistory
  local byChar = type(saved) == "table" and type(saved.byChar) == "table" and saved.byChar or {}
  byChar[FLT.CharKey and FLT.CharKey() or "?"] = windows
  OneForAllEnhancerChatHistory = { byChar = byChar }
end

local function otherHistoryEnabled()
  local prat = Prat and Prat.Addon
  local history = prat and prat.GetModule and prat:GetModule("History", true)
  if history and history:IsEnabled() and history.db and history.db.profile.scrollback then return true end
  local ellesmere = _ECHAT_DB and _ECHAT_DB.profile and _ECHAT_DB.profile.chat
  if ellesmere and ellesmere.persistChatHistory == true then return true end
  local chat = ForeverPlus and ForeverPlus.GetModule and ForeverPlus:GetModule("Chat")
  return chat and chat.enabled and chat.db and chat.db.history
end

-- EllesmereUI's chat shows a copy of each window: its own function adds the line to both, or returns false without a copy
local function backfill(frame, ...)
  local modules = EllesmereUI and EllesmereUI._ModuleNS
  local chat = modules and modules.EllesmereUIChat and modules.EllesmereUIChat.ECHAT
  if not (chat and chat.EngineBackfillLine and chat.EngineBackfillLine(frame, ...)) then frame:BackFillMessage(...) end
end

local function restore()
  if not Q.Get("chatScrollback") then return end
  applyCapacity()
  local saved = OneForAllEnhancerChatHistory
  local windows = type(saved) == "table" and type(saved.byChar) == "table" and saved.byChar[FLT.CharKey and FLT.CharKey() or "?"]
  if type(windows) ~= "table" or otherHistoryEnabled() then return end
  local cap = limit()
  eachChatFrame(function(frame, name)
    local lines = windows[name]
    if type(lines) ~= "table" or #lines == 0 or not frame.BackFillMessage then return end
    local wanted = math.min(#lines, cap)
    ensureCapacity(frame, messageCount(frame) + wanted)
    -- BackFillMessage inserts at the oldest end, behind any startup messages.
    for index = #lines, 1, -1 do
      local line = lines[index]
      if type(line) == "table" and type(line[1]) == "string" and not excludedText(line[1]) then
        backfill(frame, line[1], plainNumber(line[2]) or 1, plainNumber(line[3]) or 1, plainNumber(line[4]) or 1)
        wanted = wanted - 1
        if wanted == 0 then break end
      end
    end
  end)
end

Q.On("chatScrollback", applyCapacity)
Q.On("chatScrollbackLines", applyCapacity)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("UPDATE_CHAT_WINDOWS")
events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGOUT" then
    save()
  elseif event == "PLAYER_LOGIN" then
    C_Timer.After(0, restore)
  else
    applyCapacity()
  end
end)

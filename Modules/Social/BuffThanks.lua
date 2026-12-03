local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL.ThankAction and SendChatMessage and setfenv) then return end

local Q = FLT.QoL
local thankAction = Q.ThankAction
local channels = { say = "SAY", yell = "YELL", whisper = "WHISPER" }
local marker = "\001OFAEnhancerThanks\002"
local pending = {}
local function showNext()
  if pending[1] then StaticPopup_Show("OFA_ENHANCER_BUFF_THANKS", pending[1].message, nil, pending[1]) end
end
StaticPopupDialogs.OFA_ENHANCER_BUFF_THANKS = {
  text = FLT.L["Send buff thanks?\n%s"],
  button1 = YES,
  button2 = NO,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
  OnAccept = function(_, item)
    SendChatMessage(item.message, item.channel)
    table.remove(pending, 1)
    C_Timer.After(0, showNext)
  end,
  OnCancel = function()
    table.remove(pending, 1)
    C_Timer.After(0, showNext)
  end,
}

-- OneForAll sends a text thank as SendChatMessage(text with %n filled in, "EMOTE"); the marker carries
-- the real channel. /say and /yell need a click, so they wait in a confirmation popup.
local function sendThanks(message, chatType, language, target, ...)
  if chatType == "EMOTE" and type(message) == "string" and message:sub(1, #marker) == marker then
    local channel, recipient, body = message:sub(#marker + 1):match("^(%u+)\002([^\002]+)\002(.*)$")
    if channels[channel and channel:lower()] then
      if channel ~= "WHISPER" then
        pending[#pending + 1] = { message = body, channel = channel }
        if #pending == 1 then showNext() end
        return
      end
      return SendChatMessage(body, channel, language, recipient, ...)
    end
  end
  return SendChatMessage(message, chatType, language, target, ...)
end
-- Replacing the global SendChatMessage would taint every chat line Blizzard sends. Only the OneForAll
-- function asking for the thanks text sees sendThanks; all its other globals still come from _G.
local thanksEnv = setmetatable({ SendChatMessage = sendThanks }, { __index = _G, __newindex = _G })

function Q.ThankAction(text)
  local command, message
  if type(text) == "string" then command, message = text:match("^%s*/(%a+)%s*(.-)%s*$") end
  local channel = command and channels[command:lower()]
  if not channel then return thankAction(text) end
  if message == "" then return nil end
  pcall(setfenv, 3, thanksEnv) -- level 3: pcall -> this function -> its caller (OneForAll's sendThank)
  return "text", marker .. channel .. "\002%n\002" .. message, text
end

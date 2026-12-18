local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CreateFrame and C_Timer and GetInboxNumItems and GetInboxHeaderInfo and AutoLootMailItem) then return end
local Q = FLT.QoL

-- Takes gold and items from every mail while the mailbox is open, one mail at a time so the server keeps up.
-- Cash-on-delivery mails stay untouched. Any error (full bags, unique item) stops it until the mailbox opens again.
local STEP = 0.4
local open, busy, halted

local function nextMail()
  for i = GetInboxNumItems(), 1, -1 do -- from the end, so taking a mail does not shift the ones still to come
    local _, _, _, _, money, cod, _, items = GetInboxHeaderInfo(i)
    if (cod or 0) == 0 and ((money or 0) > 0 or (items or 0) > 0) then return i end
  end
end

local function step()
  local index = open and not halted and nextMail()
  busy = index and true or nil
  if not index then return end
  AutoLootMailItem(index)
  C_Timer.After(STEP, step)
end

local frame = CreateFrame("Frame")
for _, event in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_INBOX_UPDATE", "UI_ERROR_MESSAGE" }) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent", function(_, event)
  if event == "MAIL_SHOW" then
    open, halted = true, nil
  elseif event == "MAIL_CLOSED" then
    open = nil
  elseif event == "UI_ERROR_MESSAGE" then
    if busy then halted = true end
  elseif open and not busy and Q.Get("autoCollectMail") then -- MAIL_INBOX_UPDATE: the inbox is loaded
    step()
  end
end)

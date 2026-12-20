local _, enhancer = ...
local FLT = enhancer.OneForAll
local B, D, PA = enhancer.Buffer, enhancer.BufferData, enhancer.PaladinAssign
if not (FLT and B and D and PA) then return end
local Q = FLT.QoL

-- Speaks PallyPower's addon messages (prefix "PLPWR") next to SmartBuff's, so paladins
-- with PallyPower show up in the popup and can change and be changed. PallyPower's rule: a change for another
-- paladin counts when that paladin allows free assignment (not locked here) or comes from a leader or assistant.
local PP = {}
enhancer.PallyPowerSync = PP
local PREFIX = "PLPWR"
local CLASS_ID = { "WARRIOR", "ROGUE", "PRIEST", "DRUID", "PALADIN", "HUNTER", "MAGE", "WARLOCK", "SHAMAN" }
local BLESS_KEY = { "wisdom", "might", "kings", "salvation", "light", "sanctuary" }
local AURA_KEY = { "devotion", "retribution", nil, "shadow", "frost", "fire", "sanctity", nil } -- 3, 8: not in the data
local function index(list, size)
  local ids = {}
  for i = 1, size do if list[i] then ids[list[i]] = i end end
  return ids
end
local CLASS_NUM, BLESS_ID, AURA_ID = index(CLASS_ID, 9), index(BLESS_KEY, 6), index(AURA_KEY, 8)

local function on() return Q.Get("buffer") and Q.Get("bufferPallyPower") end
local isMe = PA.IsMe
local function digit(text, i) return tonumber(text:sub(i, i)) or 0 end
local function knownAt(numbers, i) local c = numbers:sub(i * 2 - 1, i * 2 - 1); return (c ~= "" and c ~= "n") or nil end

local function send(text, channel, target)
  if not (on() and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
  if not channel then
    if not IsInGroup() then return end
    channel = (LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and IsInInstance()) and "INSTANCE_CHAT"
      or (IsInRaid() and "RAID" or "PARTY")
  end
  pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, channel, target)
end

function PA.IsLeader()
  return UnitIsGroupLeader("player") or (IsInRaid() and UnitIsGroupAssistant("player")) or false
end

-- Leader or assistant of the group, found by name.
local function isLeader(name)
  local function check(unit)
    if not UnitExists(unit) then return false end
    local unitName = GetUnitName and GetUnitName(unit, true) or UnitName(unit)
    return PA.Identity(unitName) == name
      and (UnitIsGroupLeader(unit) or (IsInRaid() and UnitIsGroupAssistant(unit))) or false
  end
  if check("player") then return true end
  if IsInRaid() then
    for i = 1, GetNumGroupMembers() do if check("raid" .. i) then return true end end
  else
    for i = 1, 4 do if check("party" .. i) then return true end end
  end
  return false
end

-- Highest known rank of the normal (not Greater) spell of a key, as PallyPower reports it.
local function ranks(keys, field, size)
  local s = ""
  for i = 1, size do
    local r
    for _, entry in ipairs(D.classes.PALADIN) do
      if keys[i] and entry[field] == keys[i] and not entry.greater then r = B.TopRank(entry) end
    end
    s = s .. (r and string.format("%x0", math.min(r, 15)) or "nn")
  end
  return s
end

function PP.SelfMessages()
  local mine = PA.Mine()
  local assign = ""
  for i = 1, 9 do assign = assign .. (BLESS_ID[mine.blessings[CLASS_ID[i]] or ""] or "n") end
  return "SELF " .. ranks(BLESS_KEY, "bless", 6) .. "@" .. assign,
    "ASELF " .. ranks(AURA_KEY, "aura", 8) .. "@" .. (AURA_ID[mine.aura or ""] or 0),
    "FREEASSIGN " .. (mine.lock and "NO" or "YES") .. " | SYMCOUNT 0 | COOLDOWNS:n:n:n:n"
end

function PP.SendSelf(target)
  if not PA.Active() then return end
  for _, text in ipairs({ PP.SelfMessages() }) do send(text, target and "WHISPER", target) end
end
PA.OnPublish = function() PP.SendSelf() end

-- A change for another paladin: PallyPower clients apply it when allowed.
PA.OnSetOther = function(owner, kind, class, value)
  local record = PA.Cache(owner)
  local wire = record and record.wire or owner
  if kind == "bless" then
    send("ASSIGN " .. wire .. " " .. CLASS_NUM[class] .. " " .. (BLESS_ID[value or ""] or 0))
  elseif kind == "aura" then
    send("AASSIGN " .. wire .. " " .. (AURA_ID[value or ""] or 0))
  else
    return
  end
  -- a PallyPower paladin does not announce the change again, so keep its row up to date here
  if on() and record and record.pp then
    if kind == "bless" then record.blessings[class] = value else record.aura = value end
  end
end

local function record(name)
  local found, key = PA.Peer(name)
  found.pp, found.wire = true, key
  return found
end

function PP.OnMessage(text, sender)
  if type(text) ~= "string" or not sender then return end
  local raw = sender
  sender = PA.Identity(sender)
  if not sender or isMe(sender) then return end
  local mineChanged
  -- apply a change to the paladin it names, if the sender may change that paladin
  local function change(name, fn)
    name = PA.Identity(name)
    if not name then return end
    local mine = isMe(name)
    local rec = mine and PA.Mine() or record(name)
    if rec.lock and sender ~= name and not isLeader(sender) then return end
    fn(rec)
    mineChanged = mineChanged or mine
  end

  if text == "REQ" then
    PP.SendSelf(raw)
    return
  elseif text:find("^SELF ") then
    local numbers, assign = text:match("^SELF ([0-9a-fn]*)@([0-9n]*)")
    if not numbers then return end
    local rec = record(sender)
    for i, key in ipairs(BLESS_KEY) do rec.known[key] = knownAt(numbers, i) end
    rec.received = true
    rec.blessings = {}
    for i, class in ipairs(CLASS_ID) do rec.blessings[class] = BLESS_KEY[digit(assign, i)] end
  elseif text:find("^ASELF ") then
    local numbers, assign = text:match("^ASELF ([0-9a-fn]*)@([0-9n]*)")
    if not numbers then return end
    local rec = record(sender)
    for i = 1, 8 do if AURA_KEY[i] then rec.known[AURA_KEY[i]] = knownAt(numbers, i) end end
    rec.aura = AURA_KEY[tonumber(assign) or 0]
  elseif text:find("^ASSIGN ") then
    local name, class, id = text:match("^ASSIGN (.+) (%d+) (%d+)$")
    if not (name and CLASS_ID[tonumber(class)]) then return end
    change(name, function(rec) rec.blessings[CLASS_ID[tonumber(class)]] = BLESS_KEY[tonumber(id)] end)
  elseif text:find("^PASSIGN ") then
    local name, assign = text:match("^PASSIGN (.+)@([0-9n]*)$")
    if not name then return end
    change(name, function(rec)
      for i, class in ipairs(CLASS_ID) do rec.blessings[class] = BLESS_KEY[digit(assign, i)] end
    end)
  elseif text:find("^MASSIGN ") then
    local name, id = text:match("^MASSIGN (.+) (%d+)$")
    if not name then return end
    change(name, function(rec) for _, class in ipairs(CLASS_ID) do rec.blessings[class] = BLESS_KEY[tonumber(id)] end end)
  elseif text:find("^AASSIGN ") then
    local name, id = text:match("^AASSIGN (.+) (%d+)$")
    if not name then return end
    change(name, function(rec) rec.aura = AURA_KEY[tonumber(id)] end)
  elseif text:find("^CLEAR") then
    -- the leader's "Clear" in PallyPower wipes everyone's assignments
    if not isLeader(sender) then return end
    local mine = PA.Mine()
    for class in pairs(mine.blessings) do mine.blessings[class] = nil end
    if not text:find("SKIP") then mine.aura = nil end
    mineChanged = true
  else
    local free = text:match("FREEASSIGN (%u+)")
    if not free then return end
    record(sender).lock = free == "NO"
  end
  if mineChanged then PA.Publish() end
  if PA.OnChange then PA.OnChange() end
end

local events = CreateFrame("Frame")
if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
function PA.RequestPP(target)
  send("REQ", target and "WHISPER", target)
end
events:SetScript("OnEvent", function(_, event, prefix, text, _, sender)
  if on() and prefix == PREFIX then PP.OnMessage(text, sender) end
end)
events:RegisterEvent("CHAT_MSG_ADDON")

local _, enhancer = ...
local FLT, comms = enhancer.OneForAll, enhancer.PeerComms
if not (FLT and comms) then return end

local Q, L = FLT.QoL, FLT.L
local shareKey, showKey = "shareGroupLanguage", "showGroupLanguage"
local requestTopic, statusTopic = "LangRequest", "LangStatus"
local function N(s) return s end -- marks a text that is translated where it is shown
local languages = {
  enUS = N"English", enGB = N"English", frFR = N"French", deDE = N"German",
  esES = N"Spanish", esMX = N"Spanish", ptBR = N"Portuguese", ptPT = N"Portuguese",
  itIT = N"Italian", ruRU = N"Russian", koKR = N"Korean",
  zhCN = N"Simplified Chinese", zhTW = N"Traditional Chinese",
}
local locale = GetLocale()
local tooltipTypes = Enum and Enum.TooltipDataType
local tooltipSupported = TooltipDataProcessor and tooltipTypes and tooltipTypes.Unit

local channel, advertised
local members, senders, learned = {}, {}, {}
local wantRequest, wantStatus, timerPending, nextSend

local function displayEnabled()
  return tooltipSupported and Q.Get(showKey)
end

local function refreshRoster()
  local current = comms.GroupChannel()
  local changed = current ~= channel
  if changed then
    channel, advertised = current, nil
    learned = {}
  end

  local roster, names, aliases = {}, {}, {}
  if current then
    local instance = current == "INSTANCE_CHAT" and LE_PARTY_CATEGORY_INSTANCE or nil
    local raid = IsInRaid(instance)
    local count = raid and GetNumGroupMembers(instance) or GetNumSubgroupMembers(instance)
    local homeRealm = FLT.Str(GetNormalizedRealmName())
    for i = 1, count do
      local unit = (raid and "raid" or "party") .. i
      local isSelf = UnitIsUnit(unit, "player")
      local guid = not FLT.IsSecret(isSelf) and not isSelf and FLT.Str(UnitGUID(unit))
      if guid then
        roster[guid] = true
        local name, realm = UnitFullName(unit)
        if not FLT.IsSecret(name, realm) and name and name ~= "" then
          realm = realm and realm ~= "" and realm:gsub("%s+", "") or homeRealm
          if realm then
            local fullName = name .. "-" .. realm
            names[fullName] = names[fullName] == nil and guid or false
          end
          aliases[name] = aliases[name] == nil and realm == homeRealm and guid or false
        end
      end
    end
  end

  for guid in pairs(members) do
    if not roster[guid] then
      learned[guid] = nil
      changed = true
    end
  end
  for guid in pairs(roster) do
    if not members[guid] then changed = true end
  end
  for name, guid in pairs(aliases) do names[name] = guid end
  members, senders = roster, names
  return changed
end

local function queueExchange(request, status)
  if not channel or not next(members) then return end
  wantRequest, wantStatus = wantRequest or request, wantStatus or status
  if timerPending or not (wantRequest or wantStatus) then return end
  timerPending = true
  C_Timer.After(math.max(0.25, (nextSend or 0) - GetTime()), function()
    timerPending = nil
    local requestQueued, statusQueued = wantRequest, wantStatus
    wantRequest, wantStatus = nil, nil
    refreshRoster()
    if not channel or not next(members) then return end
    nextSend = GetTime() + 2
    if statusQueued and Q.Get(shareKey) and languages[locale] then
      comms.Send(statusTopic, locale, channel)
      advertised = true
    end
    if requestQueued and displayEnabled() then comms.Send(requestTopic, "?", channel) end
  end)
end

local function memberGUID(sender, distribution)
  if distribution ~= channel or distribution ~= comms.GroupChannel() then return end
  return senders[sender]
end

local function receiveStatus(payload, distribution, sender)
  local guid = memberGUID(sender, distribution)
  if not guid then return end
  if payload == "-" then learned[guid] = nil
  elseif languages[payload] then learned[guid] = payload end
end

local function answerRequest(payload, distribution, sender)
  if payload == "?" and Q.Get(shareKey) and memberGUID(sender, distribution) then queueExchange(false, true) end
end

local function updateSettings()
  local changed = refreshRoster()
  local sharing, displaying = Q.Get(shareKey), displayEnabled()
  comms.Listen(requestTopic, sharing and answerRequest or nil, true)
  comms.Listen(statusTopic, displaying and receiveStatus or nil, true)
  if not displaying then learned = {} end
  if not sharing and advertised then
    comms.Send(statusTopic, "-", channel)
    advertised = nil
  end
  queueExchange(displaying, sharing and (changed or not advertised))
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then updateSettings()
  elseif refreshRoster() then queueExchange(displayEnabled(), Q.Get(shareKey)) end
end)
Q.On(shareKey, updateSettings)
Q.On(showKey, updateSettings)

if tooltipSupported then
  TooltipDataProcessor.AddTooltipPostCall(tooltipTypes.Unit, function(frame)
    if frame ~= GameTooltip or not displayEnabled() or channel ~= comms.GroupChannel() then return end
    local _, unit
    if TooltipUtil and TooltipUtil.GetDisplayedUnit then _, unit = TooltipUtil.GetDisplayedUnit(frame) end
    unit = FLT.Str(unit)
    if not unit and frame.GetUnit then
      _, unit = frame:GetUnit()
      unit = FLT.Str(unit)
    end
    local guid = unit and FLT.Str(UnitGUID(unit))
    local language = guid and members[guid] and learned[guid]
    if language then frame:AddLine(L["Game language: %s"]:format(L[languages[language]])) end
  end)
end

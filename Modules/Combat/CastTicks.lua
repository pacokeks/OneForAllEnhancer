-- Cast ticks: channel tick marks and the spell queue zone on the default player cast bar.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q = FLT and FLT.QoL
local spells = enhancer.CastTickSpells
local findBar = enhancer.PlayerCastBar
if not (Q and Q.Get and Q.On and spells and findBar and CreateFrame and UnitCastingInfo and UnitChannelInfo and GetTime) then return end

local MAIN, CHANNEL, QUEUE = "castTicks", "castTicksChannel", "castTicksQueue"
local getSpellName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
local getCVar = (C_CVar and C_CVar.GetCVar) or GetCVar
local bar, events, queue, refresh
local hooked = {}
local marks, visibleMarks = {}, 0
local castGUID, channelStart, interval, tickCount
local dimAlpha, flashTime = 0.6, 0.15

local function secret(value)
  return issecretvalue and issecretvalue(value)
end

local function number(value)
  if not secret(value) and type(value) == "number" and value > -math.huge and value < math.huge then
    return value
  end
end

local function segments(id, name, duration)
  local spell = number(id) and spells[id]
  if spell then return spell[1] end
  if not getSpellName or secret(name) or type(name) ~= "string" then return end
  for knownID, known in pairs(spells) do
    local knownName = getSpellName(knownID)
    if not secret(knownName) and knownName == name then
      return math.floor(duration / known[2] + 0.5)
    end
  end
end

local function queueWindow()
  local value = C_Spell and C_Spell.GetSpellQueueWindow and C_Spell.GetSpellQueueWindow()
  if not number(value) or value < 0 then
    value = getCVar and getCVar("SpellQueueWindow")
    value = not secret(value) and tonumber(value)
  end
  if number(value) and value >= 0 then return value end
  return 400
end

local function updateFlash()
  local now = GetTime()
  for i = 1, visibleMarks do
    local mark = marks[i]
    local age = now - mark.time
    local alpha = age >= 0 and age < flashTime and 1 or dimAlpha
    if mark.alpha ~= alpha then
      mark.alpha = alpha
      mark.texture:SetAlpha(alpha)
    end
  end
end

local function hideMarks(keep)
  for i = keep + 1, visibleMarks do marks[i].texture:Hide() end
  if (visibleMarks > 0) ~= (keep > 0) then
    events:SetScript("OnUpdate", keep > 0 and updateFlash or nil)
  end
  visibleMarks = keep
end

local function clear()
  if queue then queue:Hide() end
  hideMarks(0)
end

local function drawChannel(startTime, endTime, width, height)
  local count = 0
  if interval and Q.Get(CHANNEL) then
    for i = 1, tickCount - 1 do
      local tickTime = channelStart + i * interval
      if tickTime >= endTime - 0.001 then break end
      if tickTime > startTime then
        count = count + 1
        local mark = marks[count]
        if not mark then
          local texture = bar:CreateTexture(nil, "OVERLAY", nil, 1)
          texture:SetColorTexture(1, 0.9, 0.55)
          texture:SetWidth(2)
          mark = { texture = texture }
          marks[count] = mark
        end
        mark.time = tickTime / 1000
        local texture = mark.texture
        texture:ClearAllPoints()
        -- A channel's remaining time is the filled part of the bar.
        texture:SetPoint("CENTER", bar, "LEFT", width * (endTime - tickTime) / (endTime - startTime), 0)
        texture:SetHeight(height)
        texture:Show()
      end
    end
  end
  hideMarks(count)
  updateFlash()
end

local function drawQueue(duration, width, height)
  hideMarks(0)
  local window = Q.Get(QUEUE) and queueWindow() or 0
  if window == 0 then
    if queue then queue:Hide() end
    return
  end
  if not queue then
    queue = bar:CreateTexture(nil, "ARTWORK", nil, 2)
    queue:SetColorTexture(1, 0.2, 0.2, 0.45)
    queue:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
  end
  queue:SetWidth(width * math.min(window / duration, 1))
  queue:SetHeight(height)
  queue:Show()
end

local function attach()
  local candidate = findBar()
  if candidate == bar or not (candidate and candidate.CreateTexture and candidate.HookScript) then return end
  clear()
  bar = candidate
  if queue then
    queue:SetParent(bar)
    queue:ClearAllPoints()
    queue:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
  end
  for _, mark in ipairs(marks) do mark.texture:SetParent(bar) end
  if hooked[bar] then return end
  hooked[bar] = true
  bar:HookScript("OnHide", clear)
  bar:HookScript("OnShow", function() refresh() end)
  bar:HookScript("OnSizeChanged", function() refresh() end)
end

function refresh(event)
  if Q.Get(MAIN) then attach() end
  if not (bar and Q.Get(MAIN)) then
    castGUID, channelStart, interval = nil, nil, nil
    clear()
    return
  end

  local name, _, _, startTime, endTime, _, _, id = UnitChannelInfo("player")
  local channeling = secret(name) or name ~= nil
  if not channeling then
    name, _, _, startTime, endTime = UnitCastingInfo("player")
  end
  startTime, endTime = number(startTime), number(endTime)
  if not (startTime and endTime and endTime > startTime) then
    castGUID, channelStart, interval = nil, nil, nil
    clear()
    return
  end

  if channeling then
    if not channelStart or event == "UNIT_SPELLCAST_CHANNEL_START" then
      channelStart = startTime
      tickCount = segments(id, name, endTime - startTime)
      interval = tickCount and tickCount > 1 and (endTime - startTime) / tickCount or nil
    end
  else
    channelStart, interval = nil, nil
  end

  local width, height = number(bar:GetWidth()), number(bar:GetHeight())
  if not (bar:IsVisible() and width and width > 0 and height and height > 0) then
    clear()
  elseif channeling then
    if queue then queue:Hide() end
    drawChannel(startTime, endTime, width, height)
  else
    drawQueue(endTime - startTime, width, height)
  end
end

events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("CVAR_UPDATE")
for _, event in ipairs({
  "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_STOP",
  "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP",
  "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
}) do
  events:RegisterUnitEvent(event, "player")
end
events:SetScript("OnEvent", function(_, event, unit, guid)
  if not Q.Get(MAIN) then return end
  if event == "PLAYER_LOGIN" then
    refresh()
  elseif event == "CVAR_UPDATE" then
    if unit and unit:lower() == "spellqueuewindow" then refresh() end
  elseif unit == "player" then
    local eventGUID = not secret(guid) and type(guid) == "string" and guid ~= "" and guid or nil
    if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
      castGUID = eventGUID
      refresh(event)
    elseif event == "UNIT_SPELLCAST_DELAYED" or event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
      refresh(event)
    elseif castGUID and eventGUID and castGUID ~= eventGUID then
      refresh()
    elseif (event ~= "UNIT_SPELLCAST_STOP" or not channelStart)
      and (event ~= "UNIT_SPELLCAST_CHANNEL_STOP" or channelStart) then
      castGUID, channelStart, interval = nil, nil, nil
      clear()
    end
  end
end)

for _, key in ipairs({ MAIN, CHANNEL, QUEUE }) do Q.On(key, function() refresh() end) end
refresh()

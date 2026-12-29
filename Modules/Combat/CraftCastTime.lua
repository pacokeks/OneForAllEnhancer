local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q = FLT and FLT.QoL
local view = enhancer.CraftCastTimeView
local findBar = enhancer.PlayerCastBar
enhancer.CraftCastTimeView, enhancer.PlayerCastBar = nil, nil
if not (Q and Q.Get and Q.On and view and findBar and UnitCastingInfo and GetTime and CreateFrame and C_Timer and C_Timer.After) then return end

local keys = { "craftCastTime", "hearthstoneCastTime", "spellCastTime" }
local bar, events, finish, extra, spell, elapsed
local hooked = {}
local function secret(v)
  return issecretvalue and issecretvalue(v)
end

local function stop()
  if not finish then return end
  finish = nil
  events:SetScript("OnUpdate", nil)
  view.hide()
end

local function update()
  local left = finish - GetTime()
  if left <= 0 then return stop() end
  local total
  if extra > 0 then
    -- CraftLeft is populated only while OneForAll displays its own estimate.
    local X = FLT.QoLExtras
    local n, remaining, id
    if X and X.CraftLeft then n, remaining, id = X.CraftLeft() end
    if not (n and remaining and (not id or not spell or id == spell)) then
      total = math.ceil(left + extra)
    end
  end
  view.draw(bar, left, total)
end

local function tick(_, dt)
  elapsed = elapsed + dt
  if elapsed < 0.1 then return end
  elapsed = elapsed % 0.1
  update()
end

local function attach()
  local candidate = findBar()
  if candidate == bar or not (candidate and candidate.CreateFontString and candidate.HookScript) then return end
  bar = candidate
  if hooked[bar] then return end
  hooked[bar] = true
  bar:HookScript("OnHide", stop)
end

local function refresh(eventID)
  attach()
  local _, _, _, startMS, endMS, trade, _, _, id = UnitCastingInfo("player")
  if not secret(startMS) and not startMS and UnitChannelInfo then
    _, _, _, startMS, endMS, trade, _, id = UnitChannelInfo("player")
  end
  if secret(trade) or secret(startMS) or secret(endMS)
      or type(startMS) ~= "number" or type(endMS) ~= "number" or endMS <= startMS then
    return stop()
  end
  if secret(id) then id = nil end
  if not id and not secret(eventID) then id = eventID end
  if not trade and not id and Q.Get("hearthstoneCastTime") ~= Q.Get("spellCastTime") then return stop() end
  local key = trade and "craftCastTime" or id == 8690 and "hearthstoneCastTime" or "spellCastTime"
  if not Q.Get(key) then return stop() end
  local X = FLT.QoLExtras
  local count = trade and X and X.CraftCount and X.CraftCount() or 0
  extra = math.max(0, count - 1) * (endMS - startMS) / 1000
  spell = id
  finish, elapsed = endMS / 1000, 0
  events:SetScript("OnUpdate", tick)
  update()
end

local function apply()
  if not (Q.Get("craftCastTime") or Q.Get("hearthstoneCastTime") or Q.Get("spellCastTime")) then
    if events then events:UnregisterAllEvents() end
    return stop()
  end
  if not events then
    attach()
    if not bar then return end
    events = CreateFrame("Frame")
    events:SetScript("OnEvent", function(_, event, unit, castGUID, spellID)
      if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_DELAYED"
        or event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
        refresh(spellID)
      else
        stop()
      end
    end)
  end
  for _, suffix in ipairs({"START", "DELAYED", "STOP", "FAILED", "INTERRUPTED", "CHANNEL_START", "CHANNEL_UPDATE", "CHANNEL_STOP"}) do
    events:RegisterUnitEvent("UNIT_SPELLCAST_" .. suffix, "player")
  end
  refresh()
end

for _, key in ipairs(keys) do Q.On(key, apply) end
C_Timer.After(0, apply)

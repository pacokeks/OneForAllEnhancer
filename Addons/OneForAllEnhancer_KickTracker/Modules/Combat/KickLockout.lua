local _, enhancer = ...
local FLT, KT = enhancer.OneForAll, enhancer.KickTracker
if not (FLT and FLT.QoL and KT and CreateFrame and UnitGUID and GetTime) then return end
local Q = FLT.QoL
-- Seconds of school lockout, never the interrupter's cooldown.
local seconds = { [1766]=3, [6552]=3, [2139]=6, [57994]=2, [47528]=3, [96231]=3,
  [106839]=3, [147362]=3, [116705]=3, [183752]=3, [187707]=3, [351338]=3,
  [78675]=5, [132409]=5, [119910]=5 }
local function readable(v) return not issecretvalue or not issecretvalue(v) end
local recent, pending, target, expires = {}, {}
local function confirm(dest, spell, at)
  if not (readable(dest) and dest and readable(spell) and seconds[spell]) then return end
  local current = UnitGUID("target")
  if readable(current) and dest == current then
    target, expires = dest, at + seconds[spell]
    if KT.ShowLock then KT.ShowLock() end
  end
end
function KT.LockLeft()
  local id = UnitGUID("target")
  if expires and readable(id) and target == id and Q.Get("kickTrackerLockout") and KT.Enabled() then
    return math.max(0,expires-GetTime())
  end
  return 0
end
local events = CreateFrame("Frame")
local function reset() recent, pending, target, expires = {}, {}, nil, nil end
local function listen(on)
  reset()
  events:UnregisterAllEvents()
  if not on then return end
  events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
  events:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
  events:RegisterEvent("PLAYER_ENTERING_WORLD")
  if CombatLogGetCurrentEventInfo then pcall(events.RegisterEvent, events, "COMBAT_LOG_EVENT_UNFILTERED") end
end
events:SetScript("OnEvent",function(_,event,unit,cast,spell,by)
  if event=="PLAYER_ENTERING_WORLD" then reset(); return end
  if not KT.Enabled() then return end
  local now=GetTime()
  if event=="COMBAT_LOG_EVENT_UNFILTERED" then
    local _,kind,_,_,_,_,_,dest,_,_,_,id=CombatLogGetCurrentEventInfo()
    if readable(kind) and kind=="SPELL_INTERRUPT" then confirm(dest,id,now) end
    return
  end
  if not readable(unit) or not unit then return end
  local guid=UnitGUID(unit)
  if not readable(guid) or not guid then return end
  -- Forever can deliver the matching successful kick on either side of INTERRUPTED.
  if event=="UNIT_SPELLCAST_SUCCEEDED" then
    if not readable(spell) or not seconds[spell] then return end
    local hit=pending[guid]
    if hit and now-hit.at<=.25 then
      confirm(hit.target,spell,hit.at)
      pending[guid]=nil
    else recent[guid]={at=now,id=spell} end
  elseif readable(by) and by and UnitIsUnit(unit,"target") then
    local kick=recent[by]
    if kick and now-kick.at<=.25 then confirm(guid,kick.id,now); recent[by]=nil
    else pending[by]={target=guid,at=now} end
  end
end)
Q.On("kickTrackerLockout",listen)
listen(Q.Get("kickTrackerLockout"))
local login=CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent",function() listen(Q.Get("kickTrackerLockout")) end)

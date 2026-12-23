local _, enhancer = ...
local FLT = enhancer.OneForAll
local Meter, core = enhancer.Meter, enhancer.MeterCore
enhancer.MeterCore = nil -- the files above share it; the rest of the addon talks to enhancer.Meter only
if not (FLT and FLT.QoL and Meter and core and core.NewWindow and core.PlaceAll) then return end
local Q = FLT.QoL

-- The meter's windows: loading, adding and closing them, the menu actions, locking, and the update ticker.
-- How they hang together and get moved or resized is in MeterLayout.lua.
local windows = core.windows

local function shown() return Q.Get("meterEnabled") and true or false end

local function updateAllControls()
  for _, win in pairs(windows) do core.UpdateControls(win) end
end

local function build(cfg)
  local win = core.NewWindow(cfg)
  windows[cfg.id] = win
  return win
end

function Meter.AddWindow()
  local id = 0
  for _, cfg in ipairs(core.list) do id = math.max(id, cfg.id or 0) end
  local cfg = { id = id + 1, mode = "damage", segment = "current", w = 160, h = 75 }
  core.list[#core.list + 1] = cfg
  local win = build(cfg)
  core.PlaceAll()
  win.frame:SetShown(shown())
  win:Refresh()
  core.Save()
  return win
end

local function closeWindow(win)
  core.Ungroup(win)
  for i, cfg in ipairs(core.list) do
    if cfg == win.cfg then table.remove(core.list, i); break end
  end
  windows[win.cfg.id] = nil
  core.SyncThreat()
  win.frame:Hide()
  core.PlaceAll()
  core.Save()
  updateAllControls()
end

local function closeTrackers(enabled)
  if enabled then return end
  for i = #core.list, 1, -1 do
    local cfg = core.list[i]
    if cfg.mode == "kicktracker" then closeWindow(windows[cfg.id]) end
  end
end
Q.On("meterKickTracker", closeTrackers)

local function resetTracker()
  if core.TrackerActive() then enhancer.KickTracker.Reset(); Meter.Refresh() end
end

function core.MenuPick(win, key)
  local kind, value = key:match("^(%a+):(.+)$")
  if kind == "mode" then win.cfg.mode = value
  elseif kind == "seg" then win.cfg.segment = value
  elseif key == "add" then Meter.AddWindow(); return
  elseif key == "ungroup" then core.Ungroup(win); updateAllControls(); return
  elseif key == "lock" then win.cfg.locked = not win.cfg.locked or nil; core.UpdateControls(win)
  elseif key == "close" then
    if #core.list > 1 then closeWindow(win) end
    return
  elseif key == "reset" then
    if core.Mode(win.cfg).key == "threat" then return end
    if core.Mode(win.cfg).key == "kicktracker" then
      if Q.Get("meterKickTrackerSkipConfirm") or not (StaticPopupDialogs and StaticPopup_Show) then
        resetTracker()
      else
        StaticPopup_Show("OFAENHANCER_KICK_RESET")
      end
    else
      Meter.ConfirmReset()
    end
    return
  elseif key == "settings" then Meter.OpenSettings(); return
  end
  core.Save()
  core.SyncThreat()
  win:Refresh()
end

-- OneForAll's settings window on the "DamageMeter (Enh.)" page.
function Meter.OpenSettings()
  enhancer.OpenPage("meter")
end

function Meter.AllLocked()
  for _, cfg in ipairs(core.list) do
    if not cfg.locked then return false end
  end
  return #core.list > 0
end

function Meter.SetAllLocked(on)
  for _, cfg in ipairs(core.list) do cfg.locked = on and true or nil end
  core.Save()
  updateAllControls()
end

function Meter.Refresh()
  core.SyncThreat()
  if not shown() then return end
  -- OneForAll defers setting callbacks in combat, but the saved toggle changes immediately.
  if InCombatLockdown and InCombatLockdown() and not Q.Get("meterKickTracker") then closeTrackers(false) end
  for _, win in pairs(windows) do win:Refresh() end
end
core.Refresh = Meter.Refresh

function Meter.ApplyLook()
  for _, win in pairs(windows) do win:ApplyLook() end
end

-- The meter and tracker have independent prompts. Only the meter also clears Details.
if StaticPopupDialogs then
  StaticPopupDialogs.OFAENHANCER_KICK_RESET = {
    text = FLT.L["Clear all KickTracker counts?"], button1 = YES, button2 = NO,
    OnAccept = resetTracker,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
  StaticPopupDialogs.OFAENHANCER_METER_RESET = {
    text = FLT.L["Reset all meter data? This also clears Details."],
    button1 = YES, button2 = NO, OnAccept = function() Meter.Reset() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
end
function Meter.ConfirmReset()
  if Q.Get("meterSkipConfirm") or not (StaticPopupDialogs and StaticPopup_Show) then
    Meter.Reset()
  else
    StaticPopup_Show("OFAENHANCER_METER_RESET")
  end
end

-- Drawing reads the whole fight from the client, so out of combat and without news from it the windows
-- wait two seconds.
local METER_EVENTS = { DAMAGE_METER_COMBAT_SESSION_UPDATED = true, DAMAGE_METER_CURRENT_SESSION_UPDATED = true,
  DAMAGE_METER_RESET = true }
local news, skipped = true, 0
local ticker, interval
local schedule
local function tick()
  schedule() -- a new interval counts from the next tick, also in combat, when setting callbacks wait
  skipped = skipped + 1
  if not (news or skipped * interval >= 2 or InCombatLockdown and InCombatLockdown()) then return end
  news, skipped = false, 0
  Meter.Refresh()
end

function schedule()
  local speed = math.max(0.2, math.min(3, tonumber(Q.Get("meterUpdateSpeed")) or 0.5))
  if ticker and speed == interval then return end
  if ticker then ticker:Cancel() end
  interval = speed
  ticker = C_Timer.NewTicker(speed, tick)
end

function Meter.SetEnabled(on)
  Q.Set("meterEnabled", on and true or false)
  core.SetLogging(on and true or false)
  for _, win in pairs(windows) do win.frame:SetShown(on) end
  if on and C_Timer and C_Timer.NewTicker then
    schedule()
  elseif not on and ticker then
    ticker:Cancel()
    ticker = nil
  end
  Meter.Refresh()
end

local function load()
  local list = core.Copy(Q.Get("meterWindows"))
  if type(list) ~= "table" then list = { { id = 1, mode = "damage", segment = "current", w = 160, h = 75 } } end
  core.list = list
  for _, cfg in ipairs(list) do build(cfg) end
  core.PlaceAll()
  closeTrackers(Q.Get("meterKickTracker"))
  updateAllControls()
  Meter.SetEnabled(shown())
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
events:RegisterEvent("PLAYER_FOCUS_CHANGED")
events:RegisterEvent("GROUP_ROSTER_UPDATE")
events:RegisterEvent("UNIT_PET")
for event in pairs(METER_EVENTS) do pcall(events.RegisterEvent, events, event) end
events:SetScript("OnEvent", function(_, event)
  if METER_EVENTS[event] then news = true
  elseif event == "PLAYER_LOGIN" then load()
  elseif event ~= "PLAYER_REGEN_ENABLED" then core.SyncThreat(true)
  elseif C_Timer and C_Timer.After then
    core.SyncThreat(true)
    -- after a fight the server drops the secrecy a moment later; then the effective-time numbers can be worked out
    C_Timer.After(1, Meter.Refresh)
    C_Timer.After(3, Meter.Refresh)
  end
end)

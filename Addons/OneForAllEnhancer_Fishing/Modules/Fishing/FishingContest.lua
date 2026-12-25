-- The Stranglethorn fishing contest: Sundays from 14:00 to 16:00 server time, 40 Speckled Tastyfish win. A message and
-- a sound a quarter of an hour before and at the start; the catch so far in the session window while it runs.
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
if not (F and F.Skill and F.Stock and C_Timer and C_DateAndTime and C_DateAndTime.GetCurrentCalendarTime) then return end
local L, Q = FLT.L, FLT.QoL
local START, FINISH, AHEAD, WEEK = 14 * 60, 16 * 60, 15, 7 * 24 * 60 -- minutes since Sunday 0:00
local TASTYFISH, WANTED = 19807, 40

-- "later" or "soon" with the minutes until it starts, "running" with the minutes left; nil without a server time.
function F.Contest()
  local now = C_DateAndTime.GetCurrentCalendarTime()
  if not (now and now.weekday and now.hour and now.minute) then return nil end
  local minute = (now.weekday - 1) * 24 * 60 + now.hour * 60 + now.minute
  if minute >= START and minute < FINISH then return "running", FINISH - minute end
  local left = (START - minute) % WEEK
  return left <= AHEAD and "soon" or "later", left
end

local function wanted() return Q.Get("fishing") and Q.Get("fishingContest") and F.Skill() ~= nil end

function F.ContestText()
  local phase, minutes = F.Contest()
  if not (phase and wanted()) then return nil end
  if phase == "running" then return L["Fishing contest: %d min left"]:format(minutes) end
  return L["Fishing contest in %dd %dh %dm"]:format(minutes / 1440, minutes % 1440 / 60, minutes % 60)
end

-- While it runs: the fish's name and "12 / 40".
function F.ContestCatch()
  if F.Contest() ~= "running" or not wanted() then return nil end
  return F.ItemName(TASTYFISH), ("%d / %d"):format((F.Stock(TASTYFISH)), WANTED)
end

local last, token = nil, 0
local function check()
  local phase, minutes = F.Contest()
  if not phase then return end
  if phase ~= last and phase ~= "later" and wanted() then
    F.Say(phase == "soon" and L["The Stranglethorn fishing contest starts in %d minutes."]:format(minutes)
      or L["The Stranglethorn fishing contest is running: %d minutes left."]:format(minutes), true)
    if F.PlayAlert then F.PlayAlert("contest") end
  end
  if phase ~= last then last = phase; F.Changed() end
  token = token + 1
  local mine = token
  -- the next change of phase; a few seconds later, because the server time only has minutes
  C_Timer.After((phase == "later" and minutes - AHEAD or minutes) * 60 + 5, function() if mine == token then check() end end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function() C_Timer.After(10, check) end) -- the server time needs a moment
F.Watch({ "fishingContest" })

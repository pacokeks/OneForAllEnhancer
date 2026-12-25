-- Goals for a fishing session: catches, value, minutes, and a number of one fish. Kept account-wide until changed:
--   F.Store().goals = { catches = 50, gold = 10, minutes = 60, fish = { [itemID] = 20 } }
-- The session remembers which goals it reached (session.reached), so each is announced once.
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
if not (F and F.Periods and F.ValueOf) then return end
local L, Q = FLT.L, FLT.QoL
local function N(s) return s end

local KINDS = {
  { key = "catches", label = N"Catches", have = function(session) return session.catches end },
  { key = "gold", label = N"Value", unit = 10000, money = true, have = function(session) return F.ValueOf(session.fish) end },
  { key = "minutes", label = N"Minutes", have = function(session) return math.floor(session.time / 60) end },
}

function F.Goal(key) return F.Store().goals[key] or 0 end
function F.FishGoal(id) return F.Store().goals.fish[id] or 0 end

-- Every goal with its progress in this session: { { key, label, have, want, money } }.
function F.GoalRows()
  local list = {}
  if not Q.Get("fishingGoals") then return list end
  local session = F.Periods()
  for _, kind in ipairs(KINDS) do
    local want = F.Goal(kind.key) * (kind.unit or 1)
    if want > 0 then
      list[#list + 1] = { key = kind.key, label = L[kind.label], have = kind.have(session), want = want, money = kind.money }
    end
  end
  local fish = {}
  for id, want in pairs(F.Store().goals.fish) do
    fish[#fish + 1] = { key = id, label = F.ItemName(id), have = session.fish[id] or 0, want = want }
  end
  table.sort(fish, function(a, b) return a.key < b.key end)
  for _, row in ipairs(fish) do list[#list + 1] = row end
  return list
end

local function check(quiet)
  local rows = F.GoalRows()
  if #rows == 0 then return end
  local session = F.Periods()
  session.reached = session.reached or {}
  for _, row in ipairs(rows) do
    local done = row.have >= row.want
    if done and not session.reached[row.key] and not quiet then
      F.Say(L["Goal reached: %s"]:format(row.label), true)
      if F.PlayAlert then F.PlayAlert("goal") end
    end
    -- a value may drop again with the prices; only a changed goal is announced a second time
    session.reached[row.key] = done or (not quiet and session.reached[row.key]) or nil
  end
end

-- A goal that is reached already when it is set is not announced.
local function changed()
  check(true)
  F.Changed()
end

function F.SetGoal(key, value)
  F.Store().goals[key] = value > 0 and value or nil
  changed()
end

function F.SetFishGoal(id, value)
  F.Store().goals.fish[id] = value > 0 and value or nil
  changed()
end

F.OnChange(function() if Q.Get("fishing") and Q.Get("fishingLog") then check() end end)
F.Watch({ "fishingGoals" })

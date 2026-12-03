local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q = FLT and FLT.QoL
local RT = FLT and FLT.RunTracker
if not (Q and Q.Get and Q.Get("dungeonTimes") and RT and RT.Runs and RT.Current
  and RT.Duration and RT.DungeonByKey and RT.Paint and RT.Show) then return end

local history = {}
enhancer.DungeonTimes = history
local archive, character, name

local function record(run)
  if type(run) ~= "table" or not run.done or type(run.key) ~= "string"
    or type(run.t0) ~= "number" or type(run.t1) ~= "number" then return end
  local dungeon = RT.DungeonByKey(run.key)
  if not dungeon or dungeon.raid then return end
  local duration = RT.Duration(run)
  if type(duration) ~= "number" or not (duration > 0 and duration < math.huge) then return end

  local runs = archive[run.key]
  if not runs then
    runs = {}
    archive[run.key] = runs
  end
  local id = character .. ":" .. run.t0
  local prev = runs[id]
  if prev and prev.finished == run.t1 and prev.duration == duration and prev.name == name then return end
  runs[id] = { character = character, name = name, started = run.t0, finished = run.t1, duration = duration }
  return true
end

local function notify()
  if history.OnChange then history.OnChange() end
end

local function sync()
  local changed
  -- The source is newest first. Process older records first so the latest value wins.
  local runs = RT.Runs() or {}
  for i = #runs, 1, -1 do
    if record(runs[i]) then changed = true end
  end
  if changed then notify() end
end

function history.Dungeons(currentOnly)
  local keys = {}
  for key, runs in pairs(archive or {}) do
    for _, run in pairs(runs) do
      if not currentOnly or run.character == character then
        keys[#keys + 1] = key
        break
      end
    end
  end
  return keys
end

function history.Runs(key, currentOnly)
  local list, sum = {}, 0
  local runs = key and archive and archive[key]
  for _, run in pairs(runs or {}) do
    if not currentOnly or run.character == character then
      list[#list + 1] = run
      sum = sum + run.duration
    end
  end
  table.sort(list, function(a, b)
    if a.finished ~= b.finished then return a.finished > b.finished end
    if a.started ~= b.started then return a.started > b.started end
    return a.character < b.character
  end)
  return list, #list > 0 and sum / #list or nil
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    character = UnitGUID("player")
    if not character then return end
    local player, realm = UnitFullName("player")
    if not player then return end
    realm = realm and realm ~= "" and realm or GetRealmName()
    name = player .. "-" .. realm
    if type(OneForAllEnhancerDungeonTimes) ~= "table" then OneForAllEnhancerDungeonTimes = {} end
    archive = OneForAllEnhancerDungeonTimes
  end
  if archive then sync() end
end)

hooksecurefunc(RT, "Paint", function()
  if archive and not RT.testRun and record(RT.Current()) then notify() end
end)
hooksecurefunc(RT, "Show", function()
  if archive and not RT.testRun then sync() end
end)

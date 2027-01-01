-- Dungeon times: records finished runs per character and account; DungeonTimesView.lua draws them.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q = FLT and FLT.QoL
local RT = FLT and FLT.RunTracker
if not (Q and Q.Get and Q.Get("dungeonTimes") and RT and RT.Runs and RT.Current
  and RT.Duration and RT.DungeonByKey and RT.Paint and RT.Show) then return end

local history = {}
enhancer.DungeonTimes = history
local archive, character, name

local current, instance, difficulty
local function splits(run)
  if not (run and run.kills and GetInstanceInfo and run==RT.Current() and not RT.testRun) then return end
  local _,kind,level,_,_,_,_,map=GetInstanceInfo()
  if kind~="party" or not level or level<=0 or not map or map<=0 then return end
  if current~=run then current,instance,difficulty=run,map,level end
  if map~=instance or level~=difficulty then difficulty=nil; return end
  local list={}
  for boss,at in pairs(run.kills) do
    if type(at)~="number" or at<=0 then return end
    list[#list+1]={boss,at}
  end
  table.sort(list,function(a,b) return a[2]<b[2] end)
  for i=2,#list do if list[i][2]==list[i-1][2] then return end end
  return list
end

function history.SplitReport(key,recorded)
  local run=recorded or RT.Current()
  if recorded and not recorded.splits then return "?" end
  local list=recorded and recorded.splits or splits(run)
  local map=recorded and recorded.instance or instance
  local level=recorded and recorded.difficulty or difficulty
  if not list or #list==0 then return "?" end
  local best
  for _,past in ipairs(history.Runs(key or run.key,true)) do
    local match=past.started~=(recorded and run.started or run.t0) and past.instance==map and past.difficulty==level and past.splits
      and (not (recorded or run.done) or #past.splits==#list)
    for i,stage in ipairs(list) do
      if not match or not past.splits[i] or past.splits[i][1]~=stage[1] then match=false; break end
    end
    if match and (not best or past.duration<best.duration) then best=past end
  end
  local out={}
  for i,stage in ipairs(list) do
    local delta=best and stage[2]-best.splits[i][2]
    out[i]=stage[1].."   "..RT.Clock(stage[2]).."   "..(delta and ("%+d s"):format(delta) or "?")
  end
  return table.concat(out,"\n")
end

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
  local stages=Q.Get("dungeonSplits") and splits(run)
  if stages and #stages==0 then stages=nil end
  if prev and prev.finished==run.t1 and prev.duration==duration and prev.name==name
    and (not stages or (prev.splits and #prev.splits==#stages)) then return end
  runs[id] = { character = character, name = name, started = run.t0, finished = run.t1, duration = duration }
  if stages then
    runs[id].instance,runs[id].difficulty,runs[id].splits=instance,difficulty,stages
  end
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
    name = enhancer.FullName("player") -- "First Surname" on WoW Forever
    if not name then return end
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

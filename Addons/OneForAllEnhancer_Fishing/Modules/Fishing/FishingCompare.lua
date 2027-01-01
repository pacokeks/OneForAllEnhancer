local _, enhancer = ...
local FLT,F=enhancer.OneForAll,enhancer.Fishing
if not (FLT and FLT.QoL and F and F.JournalFish) then return end
local L,Q=FLT.L,FLT.QoL
local route, first, window={},nil
function F.Route(entry)
  if not route[entry.id] and not entry.caught and type(entry.where)=="string" then
    route[entry.id]=entry
  else route[entry.id]=nil end
  local stops={}
  for id,fish in pairs(route) do
    if not F.Store().fish[id] then
      for zone in fish.where:gmatch("[^,]+") do
        zone=zone:match("^%s*(.-)%s*$")
        if FLT.ZoneName then zone=FLT.ZoneName(zone) or zone end
        stops[zone]=stops[zone] or {}
        table.insert(stops[zone],fish.name)
      end
    end
  end
  local lines={}
  for zone,names in pairs(stops) do
    table.sort(names)
    lines[#lines+1]=zone.."   "..table.concat(names,", ")
  end
  table.sort(lines)
  return #lines>0 and table.concat(lines,"\n") or "?"
end
function F.CompareSessions(a,b)
  local prices,day=F.Store().prices,nil
  if not a.time or not b.time or a.time<=0 or b.time<=0 then return "?" end
  local function value(period,d)
    local sum=0
    for id,n in pairs(period.fish) do
      local price=prices[id] and prices[id][d]
      if not price or price<=0 then return end
      sum=sum+n*price
    end
    return sum
  end
  local sample=next(a.fish)
  for d in pairs(prices[sample] or {}) do
    if (not day or d>day) and value(a,d) and value(b,d) then day=d end
  end
  if not day then return L["No common price day"] end
  local function line(p)
    local n=value(p,day)
    local original=value(p,math.floor(p.t0/86400))
    return ("%s   %.1f/h   %s   %s/h   %s"):format(date("%d.%m %H:%M",p.t0),p.catches*3600/p.time,
      F.Money(n),F.Money(n*3600/p.time),original and F.Money(original) or "?")
  end
  return date("!%Y-%m-%d",day*86400).."   "..L["Catches/h · estimate · rate · original day"].."\n"..line(a).."\n"..line(b)
end
function F.JournalPick(entry)
  local result
  if entry.kind=="fish" and Q.Get("fishingRoute") then result=F.Route(entry)
  elseif entry.kind=="session" and Q.Get("fishingCompare") then
    if not first or first==entry.period then first=entry.period; print(L["Compare sessions"],entry.name); return end
    result=F.CompareSessions(first,entry.period)
    first=nil
  end
  if result then
    window=window or enhancer.TextReport(L["Fishing"])
    window:Display(result)
  end
end
Q.On("fishingRoute",function() route={} end)
Q.On("fishingCompare",function() first=nil end)

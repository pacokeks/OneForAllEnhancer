local _, enhancer = ...
local FLT, M = enhancer.OneForAll, enhancer.Meter
if not (FLT and FLT.QoL and M) then return end
local L, Q = FLT.L, FLT.QoL
local first, window
local function number(v) return (not issecretvalue or not issecretvalue(v)) and type(v)=="number" end
local function collect(mode, row, names)
  local spells, total=M.Spells(mode,"current",row.guid,row.creatureID)
  if not number(total) then return end
  local values={}
  for _,s in ipairs(spells) do
    if not number(s.id) or not number(s.total) or (issecretvalue and issecretvalue(s.name)) then return end
    local item=values[s.id] or {amount=0,hits=0}
    item.amount=item.amount+s.total
    item.hits=item.hits and number(s.hits) and item.hits+s.hits or nil
    values[s.id]=item
    names[s.id]=s.name or tostring(s.id)
  end
  return function(id)
    local v=values[id]
    if not v then return "-" end
    return ("%s / %s / %.1f%%"):format(M.Short(v.amount),v.hits or "?",total>0 and 100*v.amount/total or 0)
  end
end
function M.Compare(mode,a,b)
  local names,lines={},{}
  local left,right=collect(mode,a,names),collect(mode,b,names)
  if not left or not right then return L["No data"] end
  for id,name in pairs(names) do lines[#lines+1]=name.."   "..left(id).."    |    "..right(id) end
  table.sort(lines)
  return a.name.."    |    "..b.name.."\n"..L["Amount / hits / share"].."\n"..table.concat(lines,"\n")
end
function M.Pick(win,mode,row)
  if not Q.Get("meterCompare") or not row or win.cfg.segment=="overall" or (mode~="damage" and mode~="healing")
    or InCombatLockdown() or (issecretvalue and (issecretvalue(row.guid) or issecretvalue(row.name))) or not row.guid or not row.name then return end
  if not first or first.win~=win or first.mode~=mode or first.guid==row.guid then
    first={win=win,mode=mode,guid=row.guid,name=row.name}
    print(L["Compare players"],row.name)
    return
  end
  local other=first
  first=nil
  window=window or enhancer.TextReport(L["Compare players"])
  window:Display(M.Compare(mode,other,row))
end
local reset=CreateFrame("Frame")
reset:RegisterEvent("PLAYER_REGEN_DISABLED")
reset:RegisterEvent("PLAYER_ENTERING_WORLD")
reset:SetScript("OnEvent",function() first=nil end)
Q.On("meterCompare",function() first=nil; if window then window:Hide() end end)

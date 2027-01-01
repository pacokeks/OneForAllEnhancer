local _, enhancer = ...
local FLT=enhancer.OneForAll
if not (FLT and FLT.QoL and type(FLT._trainerMissing)=="function") or enhancer.Standalone then return end
local prices=enhancer.TrainerCosts or FLT.TRAINER_COST or {}
local L,Q=FLT.L,FLT.QoL
function enhancer.TrainingPlan()
  local list,level=FLT._trainerMissing()
  local lines,skip,blocked={}, {}, {}
  for id in (Q.Get("trainerSkip") or ""):gmatch("%d+") do skip[tonumber(id)]=true end
  local total,unknown=0,false
  local _,token=UnitClass("player")
  local cache=OneForAllDB and OneForAllDB.trainerCosts and OneForAllDB.trainerCosts[token]
  for _,row in ipairs(list) do
    local lvl,id,name,rank,price,quest=row[1],row[2],row[3],row[4],row[5],row[7]
    if lvl<=level+5 then
      local learned=cache and cache[name.."|"..rank]
      local cost=price or (learned and learned.c) or prices[id]
      local excluded=skip[id] or quest
      local previous=blocked[name]
      if excluded and rank and rank>0 then blocked[name]=rank end
      if not excluded then
        if cost then total=total+cost else unknown=true end
      end
      local status=skip[id] and "-" or quest and "!" or previous and rank>previous and "!" or "+"
      lines[#lines+1]=("%s %d   %s #%d   %s"):format(status,lvl,name,id,quest or (cost and GetCoinText(cost) or "?"))
    end
  end
  table.insert(lines,1,L["+ planned   - skipped   ! quest or missing rank"])
  lines[#lines+1]=L["Total: %s"]:format(GetCoinText(total)..(unknown and " + ?" or ""))
  lines[#lines+1]=L["Still needed: %s"]:format(GetCoinText(math.max(0,total-GetMoney()))..(unknown and " + ?" or ""))
  return table.concat(lines,"\n")
end

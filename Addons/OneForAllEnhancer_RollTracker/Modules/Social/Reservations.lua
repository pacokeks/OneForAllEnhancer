local _, enhancer = ...
local FLT, LT = enhancer.OneForAll, enhancer.RollTrackerLoot
if not (FLT and FLT.QoL and LT and SlashCmdList) then return end
local Q,L = FLT.QoL,FLT.L
local lower = strlower or string.lower
function LT.Reserved(id)
  if not Q.Get("rollReservations") then return end
  local names = (Q.Get("rollReservedItems") or {})[tonumber(id)]
  if names and #names>0 then return L["Reserved: %s"]:format(table.concat(names,", ")) end
end
SLASH_ONEFORALL_ENHANCER_RESERVE1 = "/ofareserve"
SlashCmdList.ONEFORALL_ENHANCER_RESERVE = function(msg)
  if not Q.Get("rollReservations") then print(L["Enable reservations in Roll Tracker."]); return end
  local all = Q.Get("rollReservedItems") or {}
  if msg == "" then
    for id in pairs(all) do print(id, LT.Reserved(id)) end
    return
  end
  local number, name = msg:match("^%s*(%d+)%s+([^|%c]+)$")
  local id = tonumber(number)
  if not id or id<1 or id>=2147483648 or not name:match("%S") then
    print(L["/ofareserve 123 Player Name — repeat to remove."]); return
  end
  name = name:gsub("%s+$",""):gsub("%s+"," ")
  local names = all[id] or {}
  local remove
  for i,who in ipairs(names) do if lower(who)==lower(name) then remove=i; break end end
  if remove then table.remove(names,remove) else names[#names+1]=name end
  all[id] = #names>0 and names or nil
  Q.Set("rollReservedItems",all)
  print(id, LT.Reserved(id) or L["No reservations"])
  if LT.OnChange then LT.OnChange() end
end

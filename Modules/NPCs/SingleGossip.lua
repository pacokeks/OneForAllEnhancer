local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and C_GossipInfo and C_GossipInfo.GetOptions and enhancer.OptionEvents) then return end
local Q, api = FLT.QoL, C_GossipInfo
local last

local function single()
  if InCombatLockdown() or IsShiftKeyDown() then return end
  local choices = api.GetOptions()
  if not choices or #choices ~= 1 then return end
  local choice = choices[1]
  if not choice.gossipOptionID or choice.cost and choice.cost > 0 or choice.selectOptionWhenOnlyOption then return end
  if choice.status and choice.status ~= Enum.GossipOptionStatus.Available then return end
  if #(api.GetActiveQuests() or {}) > 0 or #(api.GetAvailableQuests() or {}) > 0 then return end
  if not Q.Get("skipAnyGossip") and choice.type ~= "vendor" and choice.type ~= "trainer" and choice.type ~= "banker"
      and choice.icon ~= 132060 and choice.icon ~= 132058 and choice.icon ~= 132050 then return end
  local id = choice.gossipOptionID
  if last == id then return end
  last = id
  return choice
end

-- Keep OneForAll's service filters and flight handling first. Only one handler selects an option.
local service = Q.ServiceOption
local function choose()
  return service() or single()
end
enhancer.OptionEvents("skipNPCDialogs", service and "GOSSIP_CLOSED" or "GOSSIP_SHOW GOSSIP_CLOSED",
  function(_, event)
    if event == "GOSSIP_CLOSED" then last = nil; return end
    local item = single()
    if item then api.SelectOption(item.gossipOptionID) end
  end, function(on)
    last = nil
    if not service then return end
    if on and Q.ServiceOption == service then Q.ServiceOption = choose
    elseif not on and Q.ServiceOption == choose then Q.ServiceOption = service end
  end)

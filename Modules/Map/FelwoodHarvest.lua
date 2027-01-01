local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.L) then return end
local Q, L = FLT.QoL, FLT.L
local function layer()
  local s = enhancer.LayerSwap
  if s and s.zone == 1448 and s.Key and s.Zone and s.Zone() == 1448 then return s.Key(s.current) end
end

function enhancer.FelwoodHarvest(plant, index, action)
  if not Q.Get("felwoodHarvest") then return end
  local id = layer()
  local key = plant.key..":"..plant[index]..":"..plant[index+1]..":"..(id or "?")
  local saved = Q.Get("felwoodTimes") or {}
  local now = time()
  if action then
    saved[key] = action == "LeftButton" and now or nil
    Q.Set("felwoodTimes", saved)
  end
  local at = saved[key]
  local label = id and L["Layer %s"]:format(id) or L["Unknown layer"]
  if not at then return label end
  -- shortcut: 25 minutes is a community estimate, revisit when Forever supplies spawn data.
  local left = at + 1500 - now
  return label.." · "..date("%d.%m. %H:%M",at), id and (left > 0
    and L["Estimated return: %s (%d min)"]:format(date("%H:%M",at+1500),math.ceil(left/60))
    or L["Estimated time passed"]) or nil
end

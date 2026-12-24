local _, enhancer = ...
local FLT = enhancer.OneForAll
local types = Enum and Enum.TooltipDataType
if not (FLT and FLT.QoL and types and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then return end
local L, Q = FLT.L, FLT.QoL
local function N(s) return s end -- marks a text that is translated where it is shown

local function add(kind, label)
  if not kind then return end
  TooltipDataProcessor.AddTooltipPostCall(kind, function(tooltip, data)
    if not Q.Get("tooltipIDs") or not data or FLT.IsSecret(data) or tooltip:IsForbidden() then return end
    local id = data.id
    if FLT.IsSecret(id) or type(id) ~= "number" then return end
    tooltip:AddLine(L[label]:format(id), 0.6, 0.6, 0.6)
  end)
end
add(types.Item, N"Item ID: %d")
add(types.Spell, N"Spell ID: %d")
add(types.UnitAura, N"Spell ID: %d")

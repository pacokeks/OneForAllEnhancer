local _, enhancer = ...
local FLT, info = enhancer.OneForAll, enhancer.BagItemInfo
if not (FLT and FLT.QoL and info and SlashCmdList) then return end
local Q,L = FLT.QoL, FLT.L

-- Keep enchant, gems, random suffix and bonus IDs. Ignore viewer level and unique instance ID.
function info.markKey(link)
  if (issecretvalue and issecretvalue(link)) or type(link) ~= "string" then return end
  local item = link:match("item:([%d:%-]+)")
  if not item then return end
  local fields = {}
  for field in (item..":"):gmatch("([^:]*):") do fields[#fields+1] = tostring(tonumber(field) or 0) end
  if not fields[1] or fields[1]=="0" then return end
  for i=8,math.min(10,#fields) do fields[i]="0" end
  while fields[#fields]=="0" do fields[#fields]=nil end
  return table.concat(fields,":")
end
function info.mark(link)
  if not Q.Get("bagMarks") then return end
  local key = info.markKey(link)
  return key and (Q.Get("bagMarkedItems") or {})[key]
end
local callbacks = {}
function info.onMarks(fn) callbacks[#callbacks+1]=fn end
local function refresh() for _,fn in ipairs(callbacks) do fn() end end
Q.On("bagMarks",refresh)
Q.On("bagMarkedItems",refresh)
SLASH_ONEFORALL_ENHANCER_MARK1 = "/ofamark"
SlashCmdList.ONEFORALL_ENHANCER_MARK = function(msg)
  local mode, link = msg:match("^%s*(%a+)%s+(.+)")
  local key = info.markKey(link)
  if not Q.Get("bagMarks") or not key or (mode~="keep" and mode~="review" and mode~="clear") then
    print(L["Enable item marks, then /ofamark keep, review or clear followed by an item link."])
    return
  end
  local marks = Q.Get("bagMarkedItems") or {}
  marks[key] = mode ~= "clear" and mode or nil
  Q.Set("bagMarkedItems",marks)
  print(link, marks[key] and (mode == "keep" and L["Keep"] or L["Review"]) or L["Clear"])
end
if TooltipDataProcessor and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,function(tooltip,data)
    if tooltip ~= GameTooltip or not Q.Get("bagMarks") then return end
    if not data or (tooltip.IsForbidden and tooltip:IsForbidden()) or (issecrettable and issecrettable(data)) then return end
    local link = data.hyperlink
    if issecretvalue and issecretvalue(link) then return end
    if not link and tooltip.GetItem then link = select(2,tooltip:GetItem()) end
    local mark = info.mark(link)
    if mark then tooltip:AddLine(mark=="keep" and L["Keep"] or L["Review"],1,.82,0) end
  end)
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
local R = FLT and FLT.Restocking
if not (R and FLT.L and enhancer.TextReport) then return end
local L, window, confirm = FLT.L
local function money(copper)
  return ("%d / %02d / %02d"):format(math.floor(copper/10000), math.floor(copper/100)%100, copper%100)
end
function R.Preview(rows, total, accept)
  local lines = { L["Missing / pack / buy / cost (gold, silver, copper)"] }
  for _, row in ipairs(rows) do
    lines[#lines+1] = ("%s: %d / %d / %d / %s"):format(row.name,row.missing,row.bundle,row.amount,money(row.cost))
  end
  lines[#lines+1] = L["Total: %s"]:format(money(total))
  confirm = accept
  window = window or enhancer.TextReport(L["Preview purchases"], nil, function() if confirm then confirm() end end)
  window:Display(table.concat(lines,"\n"))
end
function R.HidePreview()
  confirm = nil
  if window then window:Hide() end
end

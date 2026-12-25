local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.BagItemInfo and Bagnon and Bagnon.Item) then return end
local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
local info = { external = loaded and loaded("Bagnon_ItemInfo") }
enhancer.BagnonItemInfo = info
if info.external then return end

local shared = enhancer.BagItemInfo
function info.labels(button)
  if not (button.hasItem and button.info) then return end
  if button.IsCached and button:IsCached() then
    return shared.labels(button.info, nil, nil, "bagnon")
  end
  return shared.labels(button.info, button:GetBag(), button:GetID(), "bagnon")
end

function info.junk(button)
  return shared.junk(button.hasItem and button.info, button.locked, "bagnon")
end

local index = 1
for _, alias in ipairs({"/bil", "/bif"}) do
  local free = true
  for command in pairs(SlashCmdList) do
    local i = 1
    while rawget(_G, "SLASH_"..command..i) do
      if _G["SLASH_"..command..i] == alias then free = false; break end
      i = i + 1
    end
    if not free then break end
  end
  if free then
    _G["SLASH_ONEFORALL_ENHANCER_BIL"..index] = alias
    index = index + 1
  end
end
if index > 1 then
  SlashCmdList.ONEFORALL_ENHANCER_BIL = function()
    enhancer.OpenPage("bagnon")
  end
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and Bagnon and Bagnon.Item) then return end
local Q = FLT.QoL
local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
local info = { external = loaded and loaded("Bagnon_ItemInfo") }
enhancer.BagnonItemInfo = info
if info.external then return end

-- Match the client's localized number and bag type placeholders in either order.
local function numberPattern(format)
  if not format then return end
  local pattern = format:gsub("%%%d+%$", "%%")
  pattern = pattern:gsub("([%^%$%(%)%.%[%]%*%+%-%?])", "%%%1")
  return "^" .. pattern:gsub("%%s", ".+"):gsub("%%d", "(%%d+)")
end
local levelPattern, slotsPattern = numberPattern(ITEM_LEVEL), numberPattern(CONTAINER_SLOTS)
local excluded = { INVTYPE_BODY=true, INVTYPE_TABARD=true, INVTYPE_AMMO=true, INVTYPE_QUIVER=true,
  INVTYPE_NON_EQUIP=true, INVTYPE_NON_EQUIP_IGNORE=true }
local function readNumber(lines, first, pattern)
  if not pattern then return end
  for i = first, first + 1 do
    local text = lines[i] and lines[i].leftText
    if not text then break end
    local n = tonumber(text:match(pattern))
    if n and n > 0 then return n end
  end
end

local function bound(lines)
  for i = 2, 6 do
    local text = lines[i] and lines[i].leftText
    if not text then break end
    if (ITEM_SOULBOUND and text:find(ITEM_SOULBOUND, 1, true))
      or (ITEM_ACCOUNTBOUND and text:find(ITEM_ACCOUNTBOUND, 1, true))
      or (ITEM_BNETACCOUNTBOUND and text:find(ITEM_BNETACCOUNTBOUND, 1, true)) then return true end
  end
end

function info.labels(button)
  local item = button.info
  if not (button.hasItem and item) then return end
  local quality, link = item.quality, item.hyperlink
  local equip, level, bind = item.equip, item.level, item.bind
  local numbers, binding = Q.Get("bagnonItemLevel"), Q.Get("bagnonItemBind")
  if numbers and not equip and link then equip = select(4, C_Item.GetItemInfoInstant(link)) end
  local bag = numbers and equip == "INVTYPE_BAG"
  local gear = numbers and not bag and quality and quality > 0 and equip and _G[equip] and not excluded[equip]
  local pet = numbers and Enum.ItemClass.Battlepet and item.class == Enum.ItemClass.Battlepet
  if link and ((binding and not bind) or ((gear or pet) and not level)) then
    local _, _, _, base, _, _, _, _, _, _, _, _, _, kind = C_Item.GetItemInfo(link)
    level, bind = level or base, bind or kind
  end
  local unbound = binding and quality and (bind == 2 or bind == 3) and not item.isBound
  local lines = {}
  -- A cached character's bag coordinates can point at an unrelated item on this character.
  if (gear or bag or unbound) and not (button.IsCached and button:IsCached()) then
    local id, slot = button:GetBag(), button:GetID()
    if unbound and C_Container and C_Container.GetContainerItemInfo then
      local live = C_Container.GetContainerItemInfo(id, slot)
      if live and live.isBound then unbound = false end
    end
    if (gear or bag or unbound) and C_TooltipInfo and C_TooltipInfo.GetBagItem then
      local data = C_TooltipInfo.GetBagItem(id, slot)
      if data then lines = data.lines or lines end
    end
  end
  local minimum = Q.Get("bagnonMinimumLevel")
  local value = (gear or pet) and level
  if gear then
    local actual = readNumber(lines, 2, levelPattern)
    if actual and actual >= minimum then value = actual end
  elseif bag then
    value = readNumber(lines, 3, slotsPattern)
  end
  local label
  if unbound and not bound(lines) then label = bind == 2 and FLT.L["BoE"] or FLT.L["BoU"] end
  return value and value >= minimum and value or nil, label, bag
end

function info.junk(button)
  if button.hasItem and button.info and button.info.quality == 0 and Q.Get("bagnonJunk")
    and not (button.locked or button.info.isLocked) then
    return Q.Get("bagnonJunkGray"), Q.Get("bagnonJunkDark") and Q.Get("bagnonJunkIntensity")
  end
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
    if enhancer.Standalone then return enhancer.OpenSettings("bagnon") end
    FLT:OpenPanel("qol")
    if enhancer.settingsAttached then FLT.UI.QoLSelect("bagnon") end
  end
end

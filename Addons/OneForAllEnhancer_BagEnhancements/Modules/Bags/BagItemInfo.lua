local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL) then return end
local Q = FLT.QoL
local info = {}
enhancer.BagItemInfo = info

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

function info.labels(item, id, slot, prefix)
  if not item then return end
  local quality, link = item.quality, item.hyperlink
  local equip, level, bind = item.equip, item.level, item.bind
  local numbers, binding = Q.Get(prefix .. "ItemLevel"), Q.Get(prefix .. "ItemBind")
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
  if (gear or bag or unbound) and id and slot then
    if unbound and C_Container and C_Container.GetContainerItemInfo then
      local live = C_Container.GetContainerItemInfo(id, slot)
      if live and live.isBound then unbound = false end
    end
    if (gear or bag or unbound) and C_TooltipInfo and C_TooltipInfo.GetBagItem then
      local data = C_TooltipInfo.GetBagItem(id, slot)
      if data then lines = data.lines or lines end
    end
  end
  local minimum = Q.Get(prefix .. "MinimumLevel")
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

function info.junk(item, locked, prefix)
  if item and item.quality == 0 and Q.Get(prefix .. "Junk")
    and not (locked or item.isLocked) then
    return Q.Get(prefix .. "JunkGray"), Q.Get(prefix .. "JunkDark") and Q.Get(prefix .. "JunkIntensity")
  end
end

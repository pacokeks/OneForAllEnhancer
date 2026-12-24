local _, enhancer = ...
local FLT = enhancer.OneForAll
local bag = C_Container
if not (FLT and FLT.QoL and bag and bag.UseContainerItem and C_TooltipInfo and C_TooltipInfo.GetBagItem
    and ITEM_OPENABLE and C_Timer and enhancer.OptionEvents) then return end
local Q, pending, attempted = FLT.QoL, false, {}
local trading, known = {}, {}
local closes = { MERCHANT_CLOSED = "MERCHANT_SHOW", MAIL_CLOSED = "MAIL_SHOW", BANKFRAME_CLOSED = "BANKFRAME_OPENED",
  TRADE_CLOSED = "TRADE_SHOW", AUCTION_HOUSE_CLOSED = "AUCTION_HOUSE_SHOW", GUILDBANKFRAME_CLOSED = "GUILDBANKFRAME_OPENED" }

local function blocked(frame)
  if InCombatLockdown() or UnitIsDeadOrGhost("player") or CursorHasItem() or GetNumLootItems() > 0 then return true end
  -- Using a bag item with a merchant open sells it, even if a skin hid the window.
  if next(trading) or Q._merchantOpen then return true end
  local manager, kinds = C_PlayerInteractionManager, Enum and Enum.PlayerInteractionType
  if manager and manager.IsInteractingWithNpcOfType and kinds and kinds.Merchant
      and manager.IsInteractingWithNpcOfType(kinds.Merchant) then return true end
  if UnitCastingInfo and UnitCastingInfo("player") or UnitChannelInfo and UnitChannelInfo("player") then
    frame:RegisterUnitEvent("UNIT_SPELLCAST_STOP", "player")
    frame:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
    return true
  end
  for _, name in ipairs({"MerchantFrame", "MailFrame", "BankFrame", "GuildBankFrame", "TradeFrame",
      "AuctionHouseFrame", "AuctionFrame", "LootFrame", "ScrappingMachineFrame", "ItemInteractionFrame"}) do
    local f = _G[name]
    if f and f:IsShown() then return true end
  end
end

local function openable(b, s, id)
  if known[id] ~= nil then return known[id] end
  local tip = C_TooltipInfo.GetBagItem(b, s)
  for _, line in ipairs(tip and tip.lines or {}) do
    if FLT.IsSecret(line.leftText) then return end
    if line.leftText == ITEM_OPENABLE then known[id] = true; return true end
  end
  if tip and tip.lines and #tip.lines > 1 then known[id] = false end
end
local function scan(frame)
  pending = false
  if not Q.Get("openContainers") or blocked(frame) then return end
  for b = 0, NUM_BAG_SLOTS do
    for s = 1, bag.GetContainerNumSlots(b) do
      local item = bag.GetContainerItemInfo(b, s)
      local slot = 1000 * b + s
      if not item then attempted[slot] = nil
      elseif not item.isLocked and not item.isReadable and not FLT.IsSecret(item.itemID, item.stackCount) and item.itemID then
        local state = item.itemID .. ":" .. item.stackCount
        if attempted[slot] ~= state and openable(b, s, item.itemID) then
          attempted[slot] = state
          bag.UseContainerItem(b, s)
          return
        end
      end
    end
  end
end
local function queue(frame)
  if pending then return end
  pending = true
  C_Timer.After(0.5, function() scan(frame) end)
end
local events = "BAG_UPDATE_DELAYED LOOT_CLOSED PLAYER_REGEN_ENABLED"
local opens = {}
for close, open in pairs(closes) do
  opens[open] = true
  events = events .. " " .. open .. " " .. close
end
enhancer.OptionEvents("openContainers", events, function(frame, event)
  if opens[event] then trading[event] = true; return end
  if closes[event] then trading[closes[event]] = nil end
  if event:find("^UNIT_") then
    frame:UnregisterEvent("UNIT_SPELLCAST_STOP")
    frame:UnregisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
  end
  queue(frame)
end, function(on, frame)
  attempted, trading, known = {}, {}, {}
  if on then queue(frame) end
end)

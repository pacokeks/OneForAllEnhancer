local _, enhancer = ...
local FLT, info, C = enhancer.OneForAll, enhancer.BagItemInfo, C_Container
if not (FLT and FLT.QoL and info and info.visitBlizzard and C and C.GetContainerItemInfo
    and CreateFrame and C_Timer and C_Timer.After) then return end
local Q = FLT.QoL
local slots, watched, queued, active = {}, {}
local events = CreateFrame("Frame")

local function visit(button, bag, slot)
  local state = slots[button]
  if not state then
    state = { prefix = "blizzard", view = { frame = button } }
    slots[button] = state
  end
  info.updateSlot(button, state, bag, slot, C.GetContainerItemInfo(bag, slot))
end

local function scan()
  queued = nil
  local db = OneForAllEnhancerCharDB
  local enabled = Q.Get("bagMarks") or Q.Get("blizzardItemLevel") or Q.Get("blizzardItemBind") or Q.Get("blizzardJunk")
    or Q.Get("bagSlotLocks") or (Q.Get("bagLockIcons") and db and db.bagLocks)
  if not enabled and not active then return end
  active = enabled
  if not active then
    for button, state in pairs(slots) do info.updateSlot(button, state) end
    return
  end
  for frame in pairs(watched) do
    if frame:IsVisible() then info.visitBlizzard(frame, visit) end
  end
end

local function queue()
  if queued then return end
  queued = true
  C_Timer.After(0, scan)
end

local function watch(frame)
  if not frame or watched[frame] then return end
  watched[frame] = true
  frame:HookScript("OnShow", queue)
  if frame.UpdateItemSlots then hooksecurefunc(frame, "UpdateItemSlots", queue) end
  local panel = frame.BankPanel
  if panel and panel.RefreshBankPanel then
    hooksecurefunc(panel, "RefreshBankPanel", function()
      queue()
      if enhancer.RefreshRecipeBags then enhancer.RefreshRecipeBags() end
    end)
  end
end

local function apply()
  watch(ContainerFrameCombinedBags)
  for i = 1, NUM_CONTAINER_FRAMES or 13 do watch(_G["ContainerFrame" .. i]) end
  watch(BankFrame)
  queue()
end

local function locks()
  for _, state in pairs(slots) do info.lockView(state) end
  for _, state in pairs(enhancer.AddonBagSlots or {}) do info.lockView(state) end
end

info.watchOptions("blizzard", function()
  for _, state in pairs(slots) do state.cached = nil end
  apply()
end)
for _, key in ipairs({"bagSlotLocks", "bagLockIcons", "bagMoveLock"}) do
  Q.On(key, function() locks() apply() end)
end
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
    "PLAYERBANKSLOTS_CHANGED", "ITEM_LOCK_CHANGED", "MODIFIER_STATE_CHANGED", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED", "ITEM_DATA_LOAD_RESULT"}) do
  events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, id, success)
  if event == "MODIFIER_STATE_CHANGED" or event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
    if Q.Get("bagSlotLocks") then locks() end
  elseif event == "ITEM_DATA_LOAD_RESULT" then
    if success then
      for _, state in pairs(slots) do
        if not state.cached and state.itemID == id then queue() break end
      end
    end
  else
    if event == "BANKFRAME_OPENED" then info.bankOpen = true
    elseif event == "BANKFRAME_CLOSED" or event == "PLAYER_ENTERING_WORLD" then info.bankOpen = false end
    apply()
  end
end)

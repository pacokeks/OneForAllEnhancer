local _, enhancer = ...
local FLT, view = enhancer.OneForAll, enhancer.HearthstoneCooldownView
enhancer.HearthstoneCooldownView = nil
local itemID = C_Container and C_Container.GetContainerItemID or GetContainerItemID
local cooldown = C_Container and C_Container.GetContainerItemCooldown or GetContainerItemCooldown
if not (FLT and FLT.QoL and FLT.IsSecret and view and itemID and cooldown and GetTime and CreateFrame and C_Timer) then return end

local Q, key = FLT.QoL, "hearthstoneCooldown"
local events, ticker, queued
local watched, active = {}, {}

local function update()
  view.Clear()
  local running = false
  for button, bag in pairs(active) do
    local slot = button:GetID()
    if button:IsVisible() and itemID(bag, slot) == 6948 then
      local start, duration = cooldown(bag, slot)
      if not FLT.IsSecret(start, duration) and start and start ~= 0 and duration and duration > 1.5 then
        local now = GetTime()
        -- WoW may return a wrapped millisecond clock for cooldowns started before login.
        if start > now then start = start - 4294967.296 end
        local left = math.ceil(start + duration - now)
        if left > 0 then
          view.Show(button, left)
          running = true
        end
      end
    end
  end
  if running and not ticker then ticker = C_Timer.NewTicker(1, update)
  elseif not running and ticker then ticker:Cancel(); ticker = nil end
end

local function inspect(button, bag)
  if bag and bag >= 0 and bag <= (NUM_BAG_SLOTS or 4) and itemID(bag, button:GetID()) == 6948 then
    active[button] = bag
  end
end

local function scan()
  queued = nil
  active = {}
  if Q.Get(key) then
    for frame in pairs(watched) do
      if frame:IsVisible() then
        if frame.EnumerateValidItems then
          for _, button in frame:EnumerateValidItems() do
            inspect(button, button.GetBagID and button:GetBagID() or frame:GetID())
          end
        else
          for _, button in ipairs(frame.Items or {}) do inspect(button, frame:GetID()) end
        end
      end
    end
    if enhancer.AddonBagSlots then
      for button, state in pairs(enhancer.AddonBagSlots) do
        if state.itemID == 6948 and button:IsVisible() then inspect(button, state.bag) end
      end
    end
    if enhancer.VisitBagnonInventory then enhancer.VisitBagnonInventory(inspect) end
  end
  update()
end

local function queue()
  if not queued and Q.Get(key) then queued = true; C_Timer.After(0, scan) end
end
enhancer.RefreshHearthstone = queue

local function watch(frame)
  if not frame or watched[frame] then return end
  watched[frame] = true
  frame:HookScript("OnShow", queue)
  frame:HookScript("OnHide", queue)
end
local function apply()
  if Q.Get(key) then
    if not events then
      events = CreateFrame("Frame")
      events:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_ENTERING_WORLD" then apply() else queue() end
      end)
    end
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    events:RegisterEvent("BAG_UPDATE_COOLDOWN")
    watch(ContainerFrameCombinedBags)
    for i = 1, NUM_CONTAINER_FRAMES or 13 do watch(_G["ContainerFrame" .. i]) end
  elseif events then events:UnregisterAllEvents() end
  scan()
end
Q.On(key, apply)
apply()

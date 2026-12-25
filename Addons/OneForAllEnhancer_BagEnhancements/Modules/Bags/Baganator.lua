local _, enhancer = ...
local info, C = enhancer.BagItemInfo, C_Container
local addon = rawget(_G, "Baganator")
local skins = addon and addon.API and addon.API.Skins
if not (info and skins and skins.RegisterListener and skins.GetAllFrames and hooksecurefunc and C_Timer and C_Timer.After
    and C and C.GetContainerItemInfo) then return end

local slots = enhancer.AddonBagSlots or {}
enhancer.AddonBagSlots = slots

local function update(button)
  local state = slots[button]
  local parent = button:GetParent()
  local bag, slot = parent and parent:GetID(), button:GetID()
  local item
  if bag and slot and slot > 0 and info.supported and info.supported[bag] then
    item = C.GetContainerItemInfo(bag, slot)
  else
    bag, slot = nil, nil
  end
  local previous = state.itemID
  state.view.frame = button.widgetContainer or button
  info.updateSlot(button, state, bag, slot, item)
  if enhancer.RefreshRecipeBags then enhancer.RefreshRecipeBags() end
  if (previous == 6948 or state.itemID == 6948) and enhancer.RefreshHearthstone then
    enhancer.RefreshHearthstone()
  end
end

-- Category layouts reassign slots without calling SetItemDetails and then repaint the icon.
local pending = {}
local function flush()
  for button in pairs(pending) do
    pending[button] = nil
    if button:IsVisible() then update(button) end
  end
end

local function queue(button)
  local first = not next(pending)
  pending[button] = true
  if first then C_Timer.After(0, flush) end
end

local function attach(details)
  local button = details.region
  -- Cached characters, guild slots and category placeholders have no live container cooldown.
  if details.regionType ~= "ItemButton" or slots[button] or not button.BGRUpdateCooldown
      or not button.SetItemDetails then return end
  slots[button] = {prefix = "baganator", view = {frame = button.widgetContainer or button}}
  hooksecurefunc(button, "SetItemDetails", queue)
  hooksecurefunc(button, "SetID", queue)
  button:HookScript("OnShow", queue)
  if button:IsVisible() then queue(button) end
end

skins.RegisterListener(attach)
for _, details in ipairs(skins.GetAllFrames()) do attach(details) end
info.watchOptions("baganator", function()
  for button, state in pairs(slots) do
    if state.prefix == "baganator" then
      state.cached = nil
      if button:IsVisible() then info.paint(button, state) end
    end
  end
end)

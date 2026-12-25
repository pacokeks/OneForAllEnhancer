local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.QoL.On and CreateFrame) then return end
local info = enhancer.BagItemInfo
if not info then return end
local slots = enhancer.AddonBagSlots or {}

local function update(button, data)
  if not button._textOverlay then return end
  local state = slots[button]
  if not state then
    state = { prefix = "ellesmere", view = { frame = button._textOverlay } }
    slots[button] = state
  end
  local oldID = state.itemID
  info.updateSlot(button, state, data.bag, data.slot, data.info, data.itemLink)
  if enhancer.RefreshRecipeBags then enhancer.RefreshRecipeBags() end
  if (oldID == 6948 or state.itemID == 6948) and enhancer.RefreshHearthstone then
    enhancer.RefreshHearthstone()
  end
end

local function refresh()
  for button, state in pairs(slots) do
    if state.prefix == "ellesmere" then
      state.cached = nil
      if state.view.frame:IsVisible() then info.paint(button, state) end
    end
  end
end

local function install()
  if not (EUI_Bags and EUI_Bags.RegisterItemOverlayIcon) then return end
  enhancer.AddonBagSlots = slots
  EUI_Bags.RegisterItemOverlayIcon("OneForAllEnhancer", update)
  info.watchOptions("ellesmere", refresh)
  return true
end

if not install() then
  local events = CreateFrame("Frame")
  events:RegisterEvent("ADDON_LOADED")
  events:SetScript("OnEvent", function(_, _, name)
    if name == "EllesmereUIBags" and install() then events:UnregisterEvent("ADDON_LOADED") end
  end)
end

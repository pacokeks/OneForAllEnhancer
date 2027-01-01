local _, enhancer = ...
local FLT = enhancer.OneForAll
local info = enhancer.BagnonItemInfo
if not (FLT and info and Bagnon and Bagnon.Item) then return end
enhancer.BagnonItemInfo = nil
local Q, item = FLT.QoL, Bagnon.Item
local update = item.UpdateSecondary and "UpdateSecondary" or item.UpdatePrimary and "UpdatePrimary" or "Update"
if not item[update] then return end

local shared = enhancer.BagItemInfo
if shared.mark then
  local marks = setmetatable({}, {__mode="k"})
  local function paintMark(button)
    local view = marks[button] or {frame=button}
    marks[button] = view
    shared.paintMark(view, button.hasItem and button.info and button.info.hyperlink)
  end
  hooksecurefunc(item, update, paintMark)
  shared.onMarks(function() for button in pairs(marks) do paintMark(button) end end)
end
if info.external then
  -- Follow the plugin's number even when its options change without a bag update.
  local watched = setmetatable({}, { __mode = "k" })
  local function watch(button, ...)
    for i = 1, select("#", ...) do
      local region = select(i, ...)
      if region.GetText and region:GetPoint() == "TOPLEFT" then
        local function sync()
          enhancer.RefreshBagnonLock(button, region:IsShown() and tonumber(region:GetText()) ~= nil)
        end
        watched[button] = true
        hooksecurefunc(region, "SetText", sync)
        sync()
        return
      end
    end
  end
  hooksecurefunc(item, update, function(button)
    if watched[button] then return end
    local name = button:GetName()
    local frame = name and _G[name.."ExtraInfoFrame"]
    if frame then watch(button, frame:GetRegions()) end
  end)
  return
end

local seen = setmetatable({}, { __mode = "k" })
local label = enhancer.BagItemInfo.label

local function junk(button)
  local view = seen[button]
  if not view then return end
  local gray, intensity = info.junk(button)
  if gray or view.gray then
    SetItemButtonDesaturated(button, gray or button.searched == false or button.locked or
      (button.info and button.info.isLocked) or false)
    view.gray = gray
  end
  if intensity or view.shade then
    enhancer.BagItemInfo.shade(view, button, button.icon or _G[button:GetName().."IconTexture"], "ARTWORK", intensity)
  end
end

local function paint(button)
  local view = seen[button] or {}
  seen[button] = view
  local number, bind, bag = info.labels(button)
  if (number or bind) and not view.frame then
    view.frame = CreateFrame("Frame", nil, button)
    view.frame:SetAllPoints()
    if button.UpgradeIcon then
      button.UpgradeIcon:ClearAllPoints()
      button.UpgradeIcon:SetPoint("BOTTOMRIGHT", 2, 0)
    end
  end
  local quality = Q.Get("bagnonRarity") and button.info and button.info.quality
  label(view, "number", number, not bag and quality)
  label(view, "bind", bind, quality)
  enhancer.RefreshBagnonLock(button, number ~= nil)
  junk(button)
end

hooksecurefunc(item, update, paint)
local slot = Bagnon.ItemSlot or item
for _, method in ipairs({"UpdateSearch", "UpdateLocked", "SetLocked"}) do
  if slot[method] then hooksecurefunc(slot, method, junk) end
end
local group = Bagnon.ContainerItemGroup
if group and group.ITEM_LOCK_CHANGED then
  hooksecurefunc(group, "ITEM_LOCK_CHANGED", function(self, _, bag, index)
    if self:Delaying("Layout") then return end
    local slots = self.buttons[bag]
    if slots and slots[index] then junk(slots[index]) end
  end)
end

local function refreshLabels()
  for button in pairs(seen) do paint(button) end
end
local function refreshJunk()
  for button in pairs(seen) do junk(button) end
end
for _, suffix in ipairs({"ItemLevel","MinimumLevel","ItemBind","Rarity"}) do
  Q.On("bagnon"..suffix, refreshLabels)
end
for _, suffix in ipairs({"Junk","JunkGray","JunkDark","JunkIntensity"}) do
  Q.On("bagnon"..suffix, refreshJunk)
end

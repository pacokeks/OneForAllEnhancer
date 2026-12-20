local _, enhancer = ...
local FLT = enhancer.OneForAll
local info = enhancer.BagnonItemInfo
if not (FLT and info and Bagnon and Bagnon.Item) then return end
enhancer.BagnonItemInfo = nil
local Q, item = FLT.QoL, Bagnon.Item
local update = item.UpdateSecondary and "UpdateSecondary" or item.UpdatePrimary and "UpdatePrimary" or "Update"
if not item[update] then return end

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
local palette = { [0]="9d9d9d", "f0f0f0", "1ec600", "0070dd", "a335ee", "e16000", "e5cc7f", "4fc4e1", "4fc4e1" }
for quality, hex in pairs(palette) do
  palette[quality] = { tonumber(hex:sub(1,2),16)/255, tonumber(hex:sub(3,4),16)/255, tonumber(hex:sub(5),16)/255 }
end

local function label(view, key, text, quality)
  local font = view[key]
  if not text then
    if font then font:SetText("") end
    return
  end
  local binding = key == "bind"
  if not font then
    font = view.frame:CreateFontString()
    view[key] = font
    font:SetDrawLayer("ARTWORK", 1)
    font:SetFontObject(NumberFont_Outline_Med or NumberFontNormal)
    font:SetShadowOffset(1, -1)
    font:SetShadowColor(0, 0, 0, .5)
    font:SetPoint(binding and "BOTTOMLEFT" or "TOPLEFT", 2, binding and 2 or -2)
    if binding then font:SetFont(font:GetFont(), 12, "OUTLINE") end
  end
  font:SetText(text)
  local rgb = quality and palette[binding and quality == 0 and 1 or quality]
  if rgb then
    local scale = binding and (quality == 2 or quality > 4) and .7 or 1
    font:SetTextColor(rgb[1]*scale, rgb[2]*scale, rgb[3]*scale)
  else
    font:SetTextColor(.94, .94, .94)
  end
end

local function junk(button)
  local view = seen[button]
  if not view then return end
  local gray, intensity = info.junk(button)
  if gray or view.gray then
    SetItemButtonDesaturated(button, gray or button.searched == false or button.locked or
      (button.info and button.info.isLocked) or false)
    view.gray = gray
  end
  if intensity then
    if not view.shade then
      local shade = button:CreateTexture()
      shade:SetDrawLayer("ARTWORK")
      shade:SetAllPoints(button.icon or _G[button:GetName().."IconTexture"])
      shade:SetColorTexture(.04, .013333333, .004705882, .6)
      view.shade = shade
    end
    view.shade:SetAlpha(.35 + .0065 * intensity)
    view.shade:Show()
  elseif view.shade then
    view.shade:Hide()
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

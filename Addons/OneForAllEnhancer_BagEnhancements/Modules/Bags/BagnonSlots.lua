-- Bagnon slot locks: Alt-click locks or unlocks a slot and a small padlock marks it; the sorter skips it.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end

local Q = FLT.QoL
local lockIcons = setmetatable({}, { __mode = "k" })
local numbered = setmetatable({}, { __mode = "k" })
local function anchor(button, icon)
  local right = numbered[button] and Q.Get("bagnonMoveLock")
  icon:ClearAllPoints()
  icon:SetPoint(right and "TOPRIGHT" or "TOPLEFT", right and -1 or 1, -1)
end

function enhancer.RefreshBagnonLock(button, visible)
  if numbered[button] == (visible or nil) then return end
  numbered[button] = visible or nil
  if lockIcons[button] then anchor(button, lockIcons[button]) end
end

Q.On("bagnonMoveLock", function()
  for button, icon in pairs(lockIcons) do anchor(button, icon) end
end)
local hookedGroups = {}
local hookedFrames

local function liveBagCache(button)
  local addon = _G.Bagnon
  local frame, bag = button.frame, button:GetBag()
  local supported = frame.id == "inventory" or (frame.id == "bank" and addon.IsForever and bag <= addon.LastBankBag)
  return supported and frame:GetOwner() == addon.player and not button:IsCached() and button:GetBagInfo(bag)
end

local function updateLockIcon(button)
  local cache = Q.Get("bagnonLockIcons") and liveBagCache(button)
  lockIcons[button]:SetShown(not not (cache and cache.locked and cache.locked[button:GetID()]))
end

local function altClickLock(button, mouseButton, down)
  if mouseButton ~= "LeftButton" or down or not Q.Get("bagnonAltClickLock") or InCombatLockdown() or _G.Bagnon.lockMode
    or not IsAltKeyDown() or IsShiftKeyDown() or IsControlKeyDown()
    or GetCursorInfo() or SpellIsTargeting() then return end
  if Q.Get("sellJunk") and Q.Get("junkKey") == "alt-left" then return end

  local cache = liveBagCache(button)
  if not cache then return end
  local locked = GetOrCreateTableEntry(cache, "locked")
  local slot = button:GetID()
  locked[slot] = not locked[slot] or nil
  updateLockIcon(button)
end

function enhancer.VisitBagnonInventory(visit, id, visitSaved)
  local addon = _G.Bagnon
  local frame = addon and addon.Frames and addon.Frames:Get(id or "inventory")
  local group = frame and rawget(frame, "ItemGroup")
  if not group or not frame:IsVisible() or frame:GetOwner() ~= addon.player then return end
  for _, button in ipairs(group.buttons) do
    if button.GetBag then
      if not button:IsCached() then
        visit(button, button:GetBag())
      elseif visitSaved and button.info then
        local item = button.info.hyperlink or button.info.itemID
        if item then visitSaved(button, item) end
      end
    end
  end
end

local function installLockIcons(group)
  if enhancer.RefreshHearthstone then enhancer.RefreshHearthstone() end
  if enhancer.RefreshRecipeBags then enhancer.RefreshRecipeBags() end
  if InCombatLockdown() then return end
  for _, button in ipairs(group.buttons) do
    if not lockIcons[button] and type(button.GetBagInfo) == "function" then
      -- Blizzard draws the stack count on ARTWORK, above the item icon on BORDER.
      if button.LockedMarker then
        button.LockedMarker:SetDrawLayer("ARTWORK", -1)
      end
      local icon = button:CreateTexture(nil, "OVERLAY", nil, 7)
      icon:SetAtlas("legionmission-lock")
      icon:SetSize(12, 12)
      anchor(button, icon)
      lockIcons[button] = icon
      local refresh = type(button.UpdateEdit) == "function" and "UpdateEdit" or "UpdateIgnored"
      if type(button[refresh]) == "function" then
        hooksecurefunc(button, refresh, updateLockIcon)
      end
      button:HookScript("PostClick", altClickLock)
    end
    if lockIcons[button] then updateLockIcon(button) end
  end
end

local function refreshShownGroup(frames, id)
  if id ~= "inventory" and not (id == "bank" and _G.Bagnon.IsForever) then return end
  local frame = frames:Get(id)
  local group = frame and rawget(frame, "ItemGroup")
  if group then installLockIcons(group) end
end

local function watchLockIcons(addon, id, class)
  if not class then return end
  if not hookedGroups[class] then
    hooksecurefunc(class, "Layout", installLockIcons)
    hookedGroups[class] = true
  end
  refreshShownGroup(addon.Frames, id)
end

local function apply()
  if InCombatLockdown() then return end
  enhancer.ApplyBagnonSort()
  local addon = _G.Bagnon
  if not (addon and addon.Frames) then return end
  if hookedFrames ~= addon.Frames and type(addon.Frames.Show) == "function" then
    -- The first Show can create the grid before it is stored on the frame.
    hooksecurefunc(addon.Frames, "Show", refreshShownGroup)
    hookedFrames = addon.Frames
  end
  watchLockIcons(addon, "inventory", addon.InventoryItemGroup)
  if addon.IsForever then watchLockIcons(addon, "bank", addon.BankItemGroup) end
end
Q.On("bagnonBlizzardStyleSort", apply)
Q.On("bagnonLockIcons", function()
  for button in pairs(lockIcons) do updateLockIcon(button) end
end)
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, name)
  if event == "ADDON_LOADED" and name ~= "Bagnon" and name ~= "Bagnon_Bank" then return end
  apply()
end)

local before = {}
local function field(value)
  return value == nil and "?" or tostring(value)
end

local function snapshot(area)
  local addon = _G.Bagnon
  if not addon then return nil, "Sort debug requires Bagnon to be loaded." end
  local bank = area == "bank"
  if bank and not (addon.Events and addon.Events.AtBank) then
    return nil, "Open your personal bank before capturing its layout."
  end

  local C = C_Container
  local version, build = GetBuildInfo()
  local direction = C.GetSortBagsRightToLeft and tostring(C.GetSortBagsRightToLeft()) or "unknown"
  local lines = { ("WoW %s (%s), %s, area=%s, sortRightToLeft=%s"):format(version, build, GetLocale(), area, direction) }
  local flags = Enum.BagSlotFlags or {}
  local bags = bank and addon.BankBags or addon.InventoryBags
  for _, bag in ipairs(bags) do
    local slots = (not bank or bag <= addon.LastBankBag) and C.GetContainerNumSlots(bag) or 0
    if slots > 0 then
      local _, family = C.GetContainerNumFreeSlots(bag)
      local filters = {}
      if bag == BACKPACK_CONTAINER then
        if C.GetBackpackAutosortDisabled and C.GetBackpackAutosortDisabled() then filters[1] = "DisableAutoSort" end
      elseif bag > BACKPACK_CONTAINER and C.GetBagSlotFlag then
        for name, flag in pairs(flags) do
          if (name:match("^Class") or name == "DisableAutoSort") and C.GetBagSlotFlag(bag, flag) then
            filters[#filters + 1] = name
          end
        end
        table.sort(filters)
      end
      lines[#lines + 1] = ("bag=%d slots=%d family=%s filters=%s"):format(bag, slots, tostring(family), table.concat(filters, ","))
      for slot = 1, slots do
        local item = C.GetContainerItemInfo(bag, slot)
        if item then
          local name, _, _, level, required, _, _, maxStack, equip, _, price, class, subclass, _, expansion, _, reagent = C_Item.GetItemInfo(item.hyperlink or item.itemID)
          local id = item.itemID
          local itemFamily = C_Item.GetItemFamily and C_Item.GetItemFamily(id)
          local variant = item.hyperlink and item.hyperlink:match("|H([^|]+)|h")
          if variant then variant = variant:gsub("Player%-%d+%-%x+", "Player-redacted") end
          lines[#lines + 1] = table.concat({ slot, id, field(item.stackCount), field(item.quality), field(class),
            field(subclass), field(level), field(required), field(maxStack), field(equip), field(itemFamily),
            field(expansion), field(reagent), field(price), field(name), field(variant) }, "\t")
        end
      end
    end
  end
  if #lines == 1 then return nil, "No accessible " .. area .. " slots found." end
  return table.concat(lines, "\n")
end

SLASH_ONEFORALL_ENHANCER_SORTDEBUG1 = "/ofasortdebug"
SlashCmdList.ONEFORALL_ENHANCER_SORTDEBUG = function(message)
  local command = strtrim(message):lower()
  local area = "inventory"
  local bankCommand = command:match("^bank%s+(%a+)$")
  if bankCommand then area, command = "bank", bankCommand end
  if command ~= "before" and command ~= "after" then
    print("Usage: /ofasortdebug before|after for bags, or /ofasortdebug bank before|after for your personal bank.")
    return
  end
  local prefix = area == "bank" and "/ofasortdebug bank " or "/ofasortdebug "
  if command == "after" and not before[area] then
    print("Run " .. prefix .. "before first.")
    return
  end
  local current, reason = snapshot(area)
  if not current then
    print(reason)
  elseif command == "before" then
    before[area] = current
    print("Captured " .. area .. ". Sort with Blizzard Sorting, then run " .. prefix .. "after.")
  else
    local header = "slot\tid\tcount\tquality\tclass\tsubclass\tilvl\trequired\tmaxStack\tequip\titemFamily\texpansion\treagent\tvendorCopper\tname\tlinkData"
    FLT.UI.ShowTextBox("Bagnon sort debug", "Copy the selected text with Ctrl+C.",
      header .. "\n\nBEFORE\n" .. before[area] .. "\n\nAFTER\n" .. current)
  end
end

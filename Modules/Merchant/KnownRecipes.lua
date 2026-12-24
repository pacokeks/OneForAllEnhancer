-- Merchant recipes: highlight learned recipes and show unmet requirements.
local _, enhancer = ...
local FLT, view = enhancer.OneForAll, enhancer.KnownRecipesView
enhancer.KnownRecipesView = nil
local Q = FLT and FLT.QoL
local itemInfo = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local recipeClass = Enum and Enum.ItemClass and Enum.ItemClass.Recipe or LE_ITEM_CLASS_RECIPE
if not (view and Q and Q.Get and Q.On and itemInfo and recipeClass and ITEM_SPELL_KNOWN
    and MerchantFrame and MerchantFrame_UpdateMerchantInfo and MERCHANT_ITEMS_PER_PAGE
    and GetMerchantItemLink and GetMerchantNumItems and CreateFrame and UIParent and hooksecurefunc
    and SetItemButtonNameFrameVertexColor and SetItemButtonSlotVertexColor
    and SetItemButtonTextureVertexColor and SetItemButtonNormalTextureVertexColor) then return end

local key = "merchantKnownRecipes"
local blockedKey = "merchantBlockedRecipes"
local bagLink = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
local bagID = C_Container and C_Container.GetContainerItemID or GetContainerItemID
local tooltip
local pending = {}
local events = CreateFrame("Frame")

-- Localized tooltips can number their format arguments.
local function requirementPattern(template)
  local pattern = template:gsub("%%[12]%$", "%%"):gsub("([().+*?%[%]^-])", "%%%1")
  return "^" .. pattern:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)") .. "$"
end
local skillPattern = requirementPattern(ITEM_MIN_SKILL or "Requires %s (%d)")
local professionPattern = requirementPattern(ITEM_REQ_SKILL or "Requires %s")

local function belowRank(name, needed, red)
  if not (GetProfessions and GetProfessionInfo) then return red end
  local professions = { GetProfessions() }
  for slot = 1, 6 do
    if professions[slot] then
      local profession, _, rank, _, _, _, _, bonus = GetProfessionInfo(professions[slot])
      if profession == name and rank then return rank + (bonus or 0) < tonumber(needed) end
    end
  end
  return red
end

local function inspect(link, checkRequirements)
  if not tooltip then
    tooltip = CreateFrame("GameTooltip", "OneForAllEnhancerKnownRecipeTooltip", UIParent, "GameTooltipTemplate")
  end
  tooltip:SetOwner(UIParent, "ANCHOR_NONE")
  tooltip:ClearLines()
  tooltip:SetHyperlink(link)
  local skillOnly = checkRequirements and Q.Get("recipeUseSkill")
  local required
  for i = 2, tooltip:NumLines() do
    local line = _G[tooltip:GetName() .. "TextLeft" .. i]
    local text = line and line:GetText()
    if text == ITEM_SPELL_KNOWN then return true end
    if checkRequirements and text then
      local r, g, b = line:GetTextColor()
      local red = r > 0.8 and g < 0.3 and b < 0.3
      if skillOnly then
        text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        local name, needed = text:match(skillPattern)
        if name then
          if belowRank(name, needed, red) then required = needed end
        elseif red and not text:find("%d") and text:match(professionPattern) then
          required = required or ""
        end
      elseif red then
        text = text:gsub("|c%x%x%x%x%x%x%x%x", "")
        required = text:match("%((%d+)%)") or text:match("%d+") or required or ""
      end
    end
  end
  return false, required
end

local function clearMarkers()
  pending = {}
  view.Clear(view.merchant)
end

local function markRecipes()
  clearMarkers()
  local highlight, blocked = Q.Get(key), Q.Get(blockedKey)
  if not highlight and not blocked then return end
  local page = MerchantFrame.page or 1
  local count = GetMerchantNumItems()
  for slot = 1, MERCHANT_ITEMS_PER_PAGE do
    local index = (page - 1) * MERCHANT_ITEMS_PER_PAGE + slot
    if index > count then break end
    local link = GetMerchantItemLink(index)
    local item = link or (GetMerchantItemID and GetMerchantItemID(index))
    if item then
      local id, _, _, _, _, class = itemInfo(item)
      if not class or class == recipeClass then
        id = id or (link and tonumber(link:match("item:(%d+)"))) or (type(item) == "number" and item)
        local known, required
        if link and class == recipeClass then known, required = inspect(link, blocked) end
        if known or required then
          local row = _G["MerchantItem" .. slot]
          local button = _G["MerchantItem" .. slot .. "ItemButton"]
          if required and button then
            view.Show(view.merchant, button, required)
          elseif highlight and row and button then
            SetItemButtonNameFrameVertexColor(row, 0, 1, 0)
            SetItemButtonSlotVertexColor(row, 0, 1, 0)
            SetItemButtonTextureVertexColor(button, 0, 0.9, 0)
            SetItemButtonNormalTextureVertexColor(button, 0, 0.9, 0)
          end
        elseif id and not pending[id] and C_Item and C_Item.IsItemDataCachedByID
            and not C_Item.IsItemDataCachedByID(id) then
          pending[id] = true
          if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        end
      end
    end
  end
end

local watched, queued, bagPending = {}, false, {}
-- [link or ID] = unmet requirement or false. Reading a tooltip also runs every other addon's tooltip hooks, and moving
-- items rescans on many frames in a row.
local checked = {}
local function inspectItem(button, item)
  if not item then return end
  local id, _, _, _, _, class = itemInfo(item)
  if class and class ~= recipeClass then return end
  if id and C_Item and C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(id) then
    bagPending[id] = true
    if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
  elseif class == recipeClass then
    local required = checked[item]
    if required == nil then
      local _
      _, required = inspect(type(item) == "string" and item or "item:" .. item, true)
      if tooltip:NumLines() > 1 then checked[item] = required or false end
    end
    if required then view.Show(view.bags, button, required) end
  end
end

local function inspectBag(button, bag)
  local slot = button:GetID()
  inspectItem(button, bagLink(bag, slot) or (bagID and bagID(bag, slot)))
end

local function scanBags()
  queued, bagPending = false, {}
  view.Clear(view.bags)
  if not bagLink or not Q.Get(blockedKey) then return end
  for frame in pairs(watched) do
    if frame:IsVisible() then
      if frame == BankFrame then
        for i = 1, NUM_BANKGENERIC_SLOTS or 28 do
          local button = _G["BankFrameItem" .. i] or (frame.Items and frame.Items[i])
          if button then inspectBag(button, BANK_CONTAINER or -1) end
        end
      elseif frame.EnumerateValidItems then
        for _, button in frame:EnumerateValidItems() do
          inspectBag(button, button.GetBagID and button:GetBagID() or frame:GetID())
        end
      else
        for _, button in ipairs(frame.Items or {}) do inspectBag(button, frame:GetID()) end
      end
    end
  end
  if enhancer.VisitBagnonInventory then
    enhancer.VisitBagnonInventory(inspectBag)
    enhancer.VisitBagnonInventory(inspectBag, "bank", inspectItem)
  end
end

local function queueBags()
  if queued or not (bagLink and C_Timer and C_Timer.After and Q.Get(blockedKey)) then return end
  queued = true
  C_Timer.After(0, scanBags)
end
enhancer.RefreshRecipeBags = queueBags

local function watch(frame)
  if not frame or watched[frame] then return end
  watched[frame] = true
  frame:HookScript("OnShow", queueBags)
  frame:HookScript("OnHide", queueBags)
end

local function applyBags()
  if not (bagLink and C_Timer and C_Timer.After) then return end
  if Q.Get(blockedKey) then
    watch(ContainerFrameCombinedBags)
    for i = 1, NUM_CONTAINER_FRAMES or 13 do watch(_G["ContainerFrame" .. i]) end
    watch(BankFrame)
    queueBags()
  else
    view.Clear(view.bags)
  end
end

local function refresh()
  checked = {}
  applyBags()
  if not (MerchantFrame:IsShown() and MerchantFrame.selectedTab == 1) then return end
  if InCombatLockdown and InCombatLockdown() then
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    return
  end
  MerchantFrame_UpdateMerchantInfo()
end

hooksecurefunc("MerchantFrame_UpdateMerchantInfo", markRecipes)
if MerchantFrame_UpdateBuybackInfo then hooksecurefunc("MerchantFrame_UpdateBuybackInfo", clearMarkers) end
Q.On(key, refresh)
Q.On(blockedKey, refresh)
Q.On("recipeUseSkill", refresh)
Q.On("recipeSwapSides", refresh)
applyBags()
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("BANKFRAME_OPENED")
events:RegisterEvent("PLAYERBANKSLOTS_CHANGED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("SKILL_LINES_CHANGED")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
pcall(events.RegisterEvent, events, "ITEM_DATA_LOAD_RESULT")
events:RegisterEvent("SPELLS_CHANGED")
events:RegisterEvent("UPDATE_FACTION") -- some recipes need a reputation
events:SetScript("OnEvent", function(_, event, id, success)
  if event == "BAG_UPDATE_DELAYED" or event == "BANKFRAME_OPENED" or event == "PLAYERBANKSLOTS_CHANGED"
      or event == "PLAYER_ENTERING_WORLD" then
    if Q.Get(blockedKey) then applyBags() end
    return
  end
  if event == "UPDATE_FACTION" then
    checked = {}
    return
  end
  if event == "PLAYER_REGEN_ENABLED" then
    events:UnregisterEvent(event)
  elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
    if bagPending[id] then
      bagPending[id] = nil
      if success then queueBags() end
    end
    if not pending[id] then return end
    pending[id] = nil
    if not success then return end
  elseif not Q.Get(blockedKey) and (event ~= "SPELLS_CHANGED" or not Q.Get(key)) then
    return
  end
  refresh()
end)

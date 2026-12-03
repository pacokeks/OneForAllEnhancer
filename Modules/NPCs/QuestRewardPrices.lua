local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end

local Q = FLT.QoL
local setting = "questRewardVendorPrices"
local events = CreateFrame("Frame")
local labels, waiting = {}, {}

local function refresh()
  for _, label in pairs(labels) do label:Hide() end
  wipe(waiting)
  events:UnregisterEvent("GET_ITEM_INFO_RECEIVED")

  local quest = QuestInfoFrame
  local rewards = quest and quest.rewardsFrame
  if not Q.Get(setting) or not (rewards and rewards.RewardButtons and rewards:IsShown()) then return end

  local getLink = quest.questLog and GetQuestLogItemLink or GetQuestItemLink
  local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
  for _, button in ipairs(rewards.RewardButtons) do
    local kind = button.type
    if button:IsShown() and button.objectType == "item" and (kind == "choice" or kind == "reward") then
      local link = FLT.Str(getLink(kind, button:GetID()))
      if link then
        local price = select(11, getInfo(link))
        if price == nil then
          local itemID = tonumber(link:match("item:(%d+)"))
          if itemID then waiting[itemID] = true end
        elseif not FLT.IsSecret(price) and price > 0 then
          local label = labels[button]
          if not label then
            label = FLT.NewFS(button, nil, "OVERLAY", "GameFontHighlightSmall")
            label:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -4, 3)
            labels[button] = label
          end
          label:SetText(GetMoneyString(price))
          label:Show()
        end
      end
    end
  end
  if next(waiting) then events:RegisterEvent("GET_ITEM_INFO_RECEIVED") end
end

local function refreshSafely()
  FLT.SafeCall("QuestRewardPrices", refresh)
end

Q.On(setting, refreshSafely)
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, itemID, success)
  if event == "PLAYER_LOGIN" then
    self:UnregisterEvent(event)
    if QuestInfo_Display then hooksecurefunc("QuestInfo_Display", refreshSafely) end
  elseif waiting[itemID] then
    if success then
      refreshSafely()
    else
      waiting[itemID] = nil
      if not next(waiting) then self:UnregisterEvent(event) end
    end
  end
end)

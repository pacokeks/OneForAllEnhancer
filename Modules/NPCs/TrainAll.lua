-- Train All: a class or profession trainer button that learns every available skill in a row.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.QoL.Get and FLT.QoL.On and FLT.L and CreateFrame and UIParent and GameTooltip
    and EventUtil and EventUtil.ContinueOnAddOnLoaded and C_Trainer and C_Trainer.GetTrainerType
    and Enum and Enum.TrainerType and Enum.TooltipDataType and C_TooltipInfo and C_TooltipInfo.GetTrainerService
    and InCombatLockdown and GetNumTrainerServices and GetTrainerServiceInfo
    and GetTrainerServiceCost and GetTrainerServiceStepIndex and GetTrainerServiceTypeFilter
    and SetTrainerServiceTypeFilter and BuyTrainerService and GetMoney and GetMoneyString and C_Timer and C_Timer.After)
then return end

local Q, L = FLT.QoL, FLT.L
local setting = "trainerTrainAll"
local waitingForUI = false
local refresh

local function availableFilter()
  local value = GetTrainerServiceTypeFilter("available")
  return value == true or value == 1
end

local function service(index, step)
  local name, status = GetTrainerServiceInfo(index)
  if not name or status ~= "available" or index == step then return end
  local cost, profession = GetTrainerServiceCost(index)
  -- learning the profession itself takes one of the two slots: never buy that unasked
  if profession or type(cost) ~= "number" then return end
  local data = C_TooltipInfo.GetTrainerService(index)
  if data and data.type == Enum.TooltipDataType.Spell and data.id then
    return data.id, cost
  end
end

local function services()
  local entries, total = {}, 0
  local step = GetTrainerServiceStepIndex()
  for index = 1, GetNumTrainerServices() do
    local id, cost = service(index, step)
    if id then
      entries[#entries + 1] = { index = index, id = id, cost = cost }
      total = total + cost
    end
  end
  return entries, total
end

local function attach()
  local frame = ClassTrainerFrame
  local train = frame and (frame.TrainButton or ClassTrainerTrainButton)
  if not train then return end

  local button = CreateFrame("Button", nil, UIParent, "UIPanelButtonTemplate")
  button:SetText(L["Train All"])
  button:SetSize(math.max(90, button:GetFontString():GetStringWidth() + 16), train:GetHeight())
  button:SetPoint("RIGHT", train, "LEFT", -6, 0)
  button:SetFrameStrata("DIALOG")
  button:SetMotionScriptsWhileDisabled(true)
  local events = CreateFrame("Frame")
  local pending, buying

  local function atTrainer()
    return Q.Get(setting) and frame:IsVisible() and train:IsVisible()
      and C_Trainer.GetTrainerType() ~= Enum.TrainerType.Pet
      and not (frame.trainingPoints and frame.trainingPoints:IsShown())
  end

  refresh = function()
    local shown = atTrainer()
    button:SetShown(not not shown)
    if not shown or buying or InCombatLockdown() then
      button:SetEnabled(false)
      return
    end
    if not availableFilter() then
      button:SetEnabled(not pending)
      return
    end
    local entries, total = services()
    if pending then
      local outstanding = false
      for _, entry in ipairs(entries) do
        if pending[entry.id] then outstanding = true; break end
      end
      if not outstanding then pending = nil end
    end
    button:SetEnabled(not pending and #entries > 0 and GetMoney() >= total)
  end

  local function buyBatch()
    local entries, total = services()
    if #entries == 0 or GetMoney() < total then return end
    local batch = {}
    pending = batch
    C_Timer.After(5, function()
      if pending == batch then pending = nil; refresh() end
    end)
    -- Buying a row can remove it from the list immediately.
    for i = #entries, 1, -1 do
      local entry = entries[i]
      if not atTrainer() or InCombatLockdown() or entry.index > GetNumTrainerServices() then break end
      local id, cost = service(entry.index, GetTrainerServiceStepIndex())
      if id ~= entry.id or cost ~= entry.cost or GetMoney() < cost then break end
      batch[id] = true
      BuyTrainerService(entry.index)
    end
  end

  button:SetScript("OnClick", function()
    if buying or pending or InCombatLockdown() or not atTrainer() then return end
    buying = true
    local restore = not availableFilter()
    local ok, err = pcall(function()
      if restore then SetTrainerServiceTypeFilter("available", true) end
      buyBatch()
    end)
    if restore then
      local restored, restoreError = pcall(SetTrainerServiceTypeFilter, "available", false)
      if ok and not restored then ok, err = false, restoreError end
    end
    buying = false
    refresh()
    if not ok then error(err, 0) end
  end)

  button:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if availableFilter() then
      local entries, total = services()
      GameTooltip:SetText(L["Skills: %d. Total cost: %s"]:format(#entries, GetMoneyString(total)))
    else
      GameTooltip:SetText(L["Show available skills to preview the total cost."])
    end
    GameTooltip:Show()
  end)
  local function hideTooltip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
  end
  button:SetScript("OnLeave", hideTooltip)
  button:SetScript("OnHide", hideTooltip)
  frame:HookScript("OnShow", function() refresh() end)
  frame:HookScript("OnHide", function()
    pending = nil
    refresh()
  end)
  events:SetScript("OnEvent", function(_, event)
    if event == "TRAINER_CLOSED" then pending = nil end
    refresh()
  end)
  for _, event in ipairs({ "TRAINER_UPDATE", "TRAINER_CLOSED", "PLAYER_MONEY",
      "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
    events:RegisterEvent(event)
  end
  refresh()
end

local function apply()
  if refresh then
    refresh()
  elseif Q.Get(setting) and not waitingForUI then
    waitingForUI = true
    EventUtil.ContinueOnAddOnLoaded("Blizzard_TrainerUI", attach)
  end
end

Q.On(setting, apply)
apply()

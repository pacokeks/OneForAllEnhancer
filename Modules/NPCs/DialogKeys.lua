local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.OptionEvents and SetOverrideBindingClick and RegisterStateDriver and C_Timer) then return end
local Q = FLT.QoL
local popupKeys = {
  ABANDON_QUEST = "confirmAbandon", ABANDON_QUEST_WITH_ITEMS = "confirmAbandon",
  LOOT_BIND = "confirmBinding", EQUIP_BIND = "confirmBinding", USE_BIND = "confirmBinding",
  CONFIRM_LOOT_ROLL = "confirmBinding", REPLACE_ENCHANT = "confirmEnchant",
  TRADE_REPLACE_ENCHANT = "confirmEnchant", BIND_ENCHANT = "confirmEnchant",
  END_BOUND_TRADEABLE = "confirmTrade", EQUIP_BIND_TRADEABLE = "confirmTrade",
  CONFIRM_MERCHANT_TRADE_TIMER_REMOVAL = "confirmTrade",
  RECOVER_CORPSE = "deathKeys", RESURRECT = "deathKeys", RESURRECT_NO_SICKNESS = "deathKeys",
  RESURRECT_NO_TIMER = "deathKeys", XP_LOSS = "deathKeys", AREA_SPIRIT_HEAL = "deathKeys", DEATH = "deathKeys",
}
local owner, queued, refresh
local watched, buttons = {}, {}

local function visible(frame)
  return frame and frame:IsVisible()
end
local function bind(key, target)
  if not visible(target) then return end
  local proxy = buttons[key]
  if not proxy then
    proxy = CreateFrame("Button", "OneForAllEnhancerDialog" .. key, UIParent, "SecureActionButtonTemplate")
    proxy:RegisterForClicks("AnyDown", "AnyUp")
    proxy:SetAttribute("type", "click")
    buttons[key] = proxy
  end
  proxy:SetAttribute("clickbutton", target)
  SetOverrideBindingClick(owner, true, key, proxy:GetName(), "LeftButton")
end

local function numbered(n, button)
  if not n or n < 1 or n > 10 or not Q.Get("numberKeys") then return end
  local digit = tostring(n % 10)
  bind(digit, button)
  bind("NUMPAD" .. digit, button)
end

local function popup(dialog)
  local key = popupKeys[dialog.which]
  if not key or not Q.Get(key) or (key ~= "deathKeys" and not Q.Get("confirmKeys")) then return end
  local info = StaticPopupDialogs[dialog.which]
  if info and (info.hasEditBox or info.hasConfirmationEditBox) then return end
  if visible(dialog.EditBox or dialog.editBox or (dialog.GetEditBox and dialog:GetEditBox())) then return end
  if dialog.which == "DEATH" then
    -- The first button releases the spirit. Only offer the self-resurrection button.
    if HasSoulstone and HasSoulstone() then bind("SPACE", dialog:GetButton2()) end
  else
    bind("SPACE", dialog.GetButton1 and dialog:GetButton1() or dialog.button1)
  end
end

local function choices()
  local first, best
  local function offer(button, index, rank)
    if not index or not visible(button) then return end
    numbered(index, button)
    local score = rank and rank * 1000 + index
    if score and (not best or score < best) then first, best = button, score end
  end
  if visible(QuestFrameGreetingPanel) and QuestFrameGreetingPanel.titleButtonPool then
    for button in QuestFrameGreetingPanel.titleButtonPool:EnumerateActive() do
      local i = button:GetID()
      if button.isActive == 1 then
        local _, ready = GetActiveTitle(i)
        offer(button, i, ready and 1)
      else offer(button, GetNumActiveQuests() + i, 2) end
    end
  elseif visible(GossipFrame) then
    local panel = GossipFrame.GreetingPanel
    local list = panel and panel.ScrollBox
    if list and list.ForEachFrame then
      if not watched[list] and list.RegisterCallback and ScrollBoxListMixin then
        watched[list] = true
        list:RegisterCallback(ScrollBoxListMixin.Event.OnUpdate, refresh, owner)
      end
      list:ForEachFrame(function(button, row)
        if not row then return end
        local kind, info = row.buttonType, row.info or {}
        if kind == GOSSIP_BUTTON_TYPE_ACTIVE_QUEST then offer(button, row.index, info.isComplete and 1)
        elseif kind == GOSSIP_BUTTON_TYPE_AVAILABLE_QUEST then offer(button, row.index, 2)
        elseif kind == GOSSIP_BUTTON_TYPE_OPTION and (not info.status or info.status == Enum.GossipOptionStatus.Available) then
          offer(button, row.index, 3)
        end
      end)
    end
  end
  bind("SPACE", first)
end

local function observe(frame)
  if not frame or watched[frame] then return end
  watched[frame] = true
  frame:HookScript("OnShow", refresh)
  frame:HookScript("OnHide", refresh)
end
local function update()
  queued = nil
  if InCombatLockdown() then return end
  if owner then ClearOverrideBindings(owner) end
  if not Q.Get("dialogKeys") then return end
  if not owner then
    owner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    owner:SetAttribute("_onstate-lock", [[if newstate == "combat" then self:ClearBindings() end]])
    RegisterStateDriver(owner, "lock", "[combat] combat; free")
  end
  local top
  for i = 1, STATICPOPUP_NUMDIALOGS or 4 do
    local d = _G["StaticPopup" .. i]
    observe(d)
    if visible(d) then
      if top then return end
      top = d
    end
  end
  if top then popup(top); return end
  observe(QuestFrame)
  observe(GossipFrame)
  if visible(QuestFrameRewardPanel) then
    bind("SPACE", QuestFrameCompleteQuestButton)
    for _, button in ipairs(QuestInfoRewardsFrame and QuestInfoRewardsFrame.RewardButtons or {}) do
      if button.type == "choice" then numbered(button:GetID(), button) end
    end
  elseif visible(QuestFrameDetailPanel) then bind("SPACE", QuestFrameAcceptButton)
  elseif visible(QuestFrameProgressPanel) then bind("SPACE", QuestFrameCompleteButton)
  elseif visible(QuestFrameGreetingPanel) or visible(GossipFrame) then choices()
  elseif Q.Get("craftKeys") and ProfessionsFrame then
    local page = ProfessionsFrame.CraftingPage
    observe(ProfessionsFrame)
    observe(page)
    if page then bind("SPACE", page.CreateButton) end
  end
end
refresh = function()
  if not queued and Q.Get("dialogKeys") then queued = true; C_Timer.After(0, update) end
end
enhancer.OptionEvents("dialogKeys", "GOSSIP_SHOW GOSSIP_CLOSED QUEST_GREETING QUEST_DETAIL QUEST_PROGRESS QUEST_COMPLETE QUEST_FINISHED TRADE_SKILL_SHOW TRADE_SKILL_CLOSE PLAYER_REGEN_ENABLED", refresh, update)
for _, key in ipairs({"numberKeys", "confirmKeys", "confirmAbandon", "confirmBinding", "confirmTrade", "confirmEnchant", "deathKeys", "craftKeys"}) do
  Q.On(key, refresh)
end

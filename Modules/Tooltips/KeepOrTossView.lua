-- Keep or Toss on item tooltips: a thin rule, a Keep or Toss heading and the item's quests,
-- written last so that no other addon's lines end up beneath it.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local core = enhancer.KeepOrTossCore
enhancer.KeepOrTossCore = nil
local itemType = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item
if not (core and FLT and FLT.L and FLT.QoL and FLT.IsSecret and hooksecurefunc and C_Timer and C_Timer.After
    and itemType and TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then return end

local L, Q, isSecret = FLT.L, FLT.QoL, FLT.IsSecret
local MAX_ROWS = 3
local ICON_SIZE = 13
local GOLD, ORANGE, GREY = { 1, 0.82, 0 }, { 1, 0.5, 0.25 }, { 0.5, 0.5, 0.5 }
local WHITE, LIGHT, READY, DAILY = { 1, 1, 1 }, { 0.82, 0.82, 0.82 }, { 0.4, 0.95, 0.4 }, { 0.35, 0.6, 1 }
local RULE, RULE_FADED = { 1, 0.9, 0.6, 0.55 }, { 1, 0.9, 0.6, 0 }
-- [status] = { text, colour of the words in front, icon, tint the icon grey }
local ROWS = {
  ready = { L["Ready to hand in: %s"], READY, "Interface\\GossipFrame\\ActiveQuestIcon" },
  active = { L["In your log: %s"], LIGHT, "Interface\\GossipFrame\\IncompleteQuestIcon" },
  open = { L["Not picked up: %s"], WHITE, "Interface\\GossipFrame\\AvailableQuestIcon" },
  repeatable = { L["Repeatable: %s"], WHITE, "Interface\\GossipFrame\\DailyActiveQuestIcon" },
  done = { L["Done: %s"], GREY, "Interface\\RaidFrame\\ReadyCheck-Ready", true },
  other = { L["Not for you: %s"], GREY, "Interface\\GossipFrame\\AvailableQuestIcon", true },
}
local STARTS = { L["Starts: %s"], WHITE, ROWS.open[3] }

local function hex(color, text)
  return ("|cff%02x%02x%02x%s|r"):format(color[1] * 255 + 0.5, color[2] * 255 + 0.5, color[3] * 255 + 0.5, text)
end

local function icon(path, grey)
  local tint = grey and 128 or 255
  return ("|T%s:%d:%d:0:0:64:64:0:64:0:64:%d:%d:%d|t "):format(path, ICON_SIZE, ICON_SIZE, tint, tint, tint)
end

-- The quest's name with its level in front, in the quest log's colour for the player's level.
local function questName(quest)
  if not quest.keep then return quest.name end
  if quest.status == "repeatable" then return hex(DAILY, quest.name) end
  local level = type(quest.level) == "number" and quest.level > 0 and quest.level
  local name = level and ("[%d] %s"):format(level, quest.name) or quest.name
  local color = level and GetQuestDifficultyColor and GetQuestDifficultyColor(level)
  return color and hex({ color.r, color.g, color.b }, name) or hex(WHITE, name)
end

-- The rule fades in from the left edge and out again to the right: two halves, one gradient each.
local RULE_FADES = { { RULE_FADED, RULE }, { RULE, RULE_FADED } }
local rules = {} -- [tooltip] = { left half, right half }

local function fitRule(rule, width)
  for _, half in ipairs(rule) do half:SetWidth(math.max(width / 2 - 10, 1)) end
end

local function newRule(tooltip)
  local rule = {}
  for i, fade in ipairs(RULE_FADES) do
    local half = tooltip:CreateTexture(nil, "OVERLAY")
    half:SetColorTexture(1, 1, 1, 1)
    if half.SetGradient and CreateColor then
      half:SetGradient("HORIZONTAL", CreateColor(unpack(fade[1])), CreateColor(unpack(fade[2])))
    else
      half:SetVertexColor(unpack(RULE))
    end
    half:SetHeight(1)
    if i > 1 then half:SetPoint("LEFT", rule[i - 1], "RIGHT") end
    rule[i] = half
  end
  -- The tooltip's final width is only known once it has laid out every line.
  tooltip:HookScript("OnSizeChanged", function(_, width)
    if rule[1]:IsShown() then fitRule(rule, width) end
  end)
  return rule
end

-- An empty line with the rule drawn across it.
local function addRule(tooltip)
  tooltip:AddLine(" ")
  local row = _G[("%sTextLeft%d"):format(tooltip:GetName() or "?", tooltip:NumLines())]
  if not (row and tooltip.CreateTexture) then return end
  rules[tooltip] = rules[tooltip] or newRule(tooltip)
  local rule = rules[tooltip]
  rule[1]:ClearAllPoints()
  rule[1]:SetPoint("LEFT", row, "LEFT")
  fitRule(rule, tooltip:GetWidth())
  for _, half in ipairs(rule) do half:Show() end
end

local function write(tooltip, itemID)
  local quests = core.Quests(itemID)
  if #quests == 0 then return false end
  addRule(tooltip)
  if quests[1].keep then
    tooltip:AddLine(L["Keep: still needed for a quest"], unpack(GOLD))
  else
    local bag = enhancer.BagItemInfo
    local marked = bag and bag.mark and tooltip.GetItem and bag.mark(select(2, tooltip:GetItem()))
    if not marked then tooltip:AddLine(L["Toss: no open quest needs it"], unpack(ORANGE)) end
  end
  for i = 1, math.min(#quests, MAX_ROWS) do
    local quest = quests[i]
    local row = quest.starts and quest.status == "open" and STARTS or ROWS[quest.status]
    tooltip:AddLine(icon(row[3], row[4]) .. row[1]:format(questName(quest)), unpack(row[2]))
  end
  if #quests > MAX_ROWS then tooltip:AddLine(L["...and %d more"]:format(#quests - MAX_ROWS), unpack(GREY)) end
  return true
end

-- Other addons add lines to item tooltips as well, some only after the game's call that set the
-- item (SetBagItem, ...) has returned. To stay last, the section is written when that call returns
-- if it is hooked already, else when the tooltip is shown, else on the next frame.
-- state[tooltip]: item = item still to write, holdForCall = skip Show and wait for the call,
-- done = written for this item, setters = calls hooked so far, nextFrame = the timer callback.
local state = {}

local function writeNow(tooltip)
  local s = state[tooltip]
  local itemID = s.item
  if not itemID then return end
  s.item, s.holdForCall = nil, nil
  if s.done or not Q.Get(core.key) then return end
  s.done = true
  -- Showing it again makes the tooltip fit the rows just added.
  if write(tooltip, itemID) then tooltip:Show() end
end

-- Hooks the call that set the item, named after the tooltip info's getter (GetBagItem ->
-- SetBagItem), and tells whether it was hooked before. Hooking it on first sight puts our hook
-- after every other addon's; for that first call it comes too late, so Show takes over then.
local function hookSetter(tooltip, s)
  local info = tooltip.GetPrimaryTooltipInfo and tooltip:GetPrimaryTooltipInfo()
  local getter = not isSecret(info) and type(info) == "table" and info.getterName
  local rest = not isSecret(getter) and type(getter) == "string" and getter:match("^Get(.*)")
  local setter = rest and "Set" .. rest
  if not (setter and type(tooltip[setter]) == "function") then return false end
  if s.setters[setter] then return true end
  s.setters[setter] = true
  hooksecurefunc(tooltip, setter, writeNow)
  return false
end

-- The tooltip moves on to something else: drop what was meant for the last item.
local function reset(tooltip)
  local s = state[tooltip]
  s.item, s.holdForCall, s.done = nil, nil, nil
  for _, half in ipairs(rules[tooltip] or {}) do half:Hide() end
end

local function watch(tooltip)
  if not (tooltip and tooltip.HookScript) then return end
  local s = { setters = {} }
  s.nextFrame = function()
    s.holdForCall = nil
    writeNow(tooltip)
  end
  state[tooltip] = s
  hooksecurefunc(tooltip, "Show", function() if not s.holdForCall then writeNow(tooltip) end end)
  tooltip:HookScript("OnTooltipCleared", reset)
  tooltip:HookScript("OnHide", reset)
end
watch(GameTooltip)
watch(ItemRefTooltip)

TooltipDataProcessor.AddTooltipPostCall(itemType, function(tooltip, data)
  local s = state[tooltip]
  if not s or s.done or tooltip:IsForbidden() or not Q.Get(core.key)
      or isSecret(data) or type(data) ~= "table" or (issecrettable and issecrettable(data)) then return end
  local primary = tooltip.GetPrimaryTooltipData and tooltip:GetPrimaryTooltipData()
  if isSecret(primary) or data ~= primary then return end
  local itemID = data.id
  if isSecret(itemID) or type(itemID) ~= "number" then return end
  s.item = itemID
  s.holdForCall = hookSetter(tooltip, s) or nil
  C_Timer.After(0, s.nextFrame)
end)

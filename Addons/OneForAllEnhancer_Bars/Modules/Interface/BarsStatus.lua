-- Forever status bars use the Blizzard templates for values, tooltips and rested XP.
local _, enhancer = ...
local FLT, C = enhancer.OneForAll, enhancer.BarsCore
if not (FLT and C and C.bars and CreateFrame and UIParent) then return end
local Q = FLT.QoL

-- Text rule of the Blizzard bars: always on by option, or while the bar or Blizzard's manager locks it.
local function textShown(bar)
  local manager = StatusTrackingBarManager
  return GetCVarBool("xpBarText") or bar.textLocked or (manager and manager.IsTextLocked and manager:IsTextLocked())
end

local function row(parent, template, index)
  local r = CreateFrame("Frame", nil, parent)
  local bar = CreateFrame("Frame", nil, r, template)
  assert(bar.StatusBar and bar.UpdateAll, template)
  r.bar, bar.barIndex = bar, index
  bar.ShouldBarTextBeDisplayed = textShown
  bar:Show()
  bar:ClearAllPoints()
  bar:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 1, 2)
  local border = r:CreateTexture(nil, "OVERLAY")
  border:SetAtlas("UI-HUD-ExperienceBar-Frame")
  border:SetAllPoints(r)
  r.dividers = {}
  for i = 1, 19 do
    local tick = bar.StatusBar:CreateTexture(nil, "OVERLAY")
    tick:SetAtlas("ui-hud-experiencebar-divider")
    tick:SetSize(3, 10)
    r.dividers[i] = tick
  end
  return r
end

local function resize(r, width)
  r:SetSize(width, 17)
  r.bar:SetSize(width - 3, 14)
  r.bar.StatusBar:SetSize(width - 3, 14)
  for i, tick in ipairs(r.dividers) do
    tick:ClearAllPoints()
    tick:SetPoint("CENTER", r, "LEFT", i * width / 20, 0)
  end
end

-- OneForAll only discovers Blizzard's original frames. Use its quest calculation on our XP bar.
local function questXP(root)
  local mark = root.quest
  mark:Hide()
  if not (root.experience:IsShown() and Q.CompletedQuestXP and Q.Get("questXP")) then return end
  local total = UnitXPMax("player")
  if total <= 0 then return end
  local now, gain = UnitXP("player"), Q.CompletedQuestXP()
  if not gain or gain <= 0 or now >= total then return end
  local fill = root.experience.bar.StatusBar
  local factor = fill:GetWidth() / total
  mark:ClearAllPoints()
  mark:SetPoint("TOPLEFT", fill, "TOPLEFT", now * factor, 0)
  mark:SetSize(math.min(gain, total - now) * factor, 14)
  mark:Show()
end

local function update(root)
  local xp, rep = root.experience, root.reputation
  local faction = C_Reputation.GetWatchedFactionData()
  if GameRulesUtil.CanShowExperienceBar() then
    xp:Show()
    xp.bar:UpdateAll()
    if xp.bar.UpdateOverlayFrameText then xp.bar:UpdateOverlayFrameText() end
  else
    xp:Hide()
  end
  if faction and faction.name and faction.name ~= "" then
    rep:ClearAllPoints()
    rep:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", 7, xp:IsShown() and 19 or 2)
    rep:Show()
    rep.bar:UpdateAll()
    if rep.bar.UpdateOverlayFrameText then rep.bar:UpdateOverlayFrameText() end
  else
    rep:Hide()
  end
  questXP(root)
end

-- A kill raises XP, reputation and quest events together: work them off once, on the next frame.
local function flush()
  local root = C.bars.xp
  if root.stale then update(root) else questXP(root) end
  root.stale = nil
end

local function onEvent(root, event, key)
  if event == "CVAR_UPDATE" then
    if key == "xpBarText" then
      root.experience.bar:UpdateTextVisibility()
      root.reputation.bar:UpdateTextVisibility()
    end
    return
  end
  if not root:IsShown() then return end -- C.Status updates the bar when it is turned on
  if event == "QUEST_LOG_UPDATE" then
    if not Q.Get("questXP") then return end
  else
    root.stale = true
  end
  C.NextFrame(flush)
end

local function create()
  local root = CreateFrame("Frame", nil, UIParent)
  root:Hide()
  root.id = "xp"
  local ids = StatusTrackingBarInfo.BarsEnum
  root.experience = row(root, "ExpStatusBarTemplate", ids.Experience)
  root.reputation = row(root, "ReputationStatusBarTemplate", ids.Reputation)
  root.experience:SetPoint("BOTTOMLEFT", root, "BOTTOMLEFT", 7, 2)
  root.quest = root.experience.bar.StatusBar:CreateTexture(nil, "ARTWORK", nil, 2)
  root.quest:SetColorTexture(1, 0.82, 0.25, 0.45)
  return root
end

local function listen(root)
  root:SetScript("OnEvent", onEvent)
  for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "UPDATE_FACTION",
    "PLAYER_LEVEL_UP", "ENABLE_XP_GAIN", "DISABLE_XP_GAIN", "CVAR_UPDATE", "QUEST_LOG_UPDATE" }) do
    root:RegisterEvent(event)
  end
  -- QoL.On replaces the previous listener for a key.
  if hooksecurefunc and Q.CompletedQuestXP then
    hooksecurefunc(Q, "Set", function(key)
      if key == "questXP" or key == "questXPTracked" then questXP(root) end
    end)
  end
end

function C.Status(s)
  if not (StatusTrackingBarInfo and StatusTrackingBarInfo.BarsEnum and GameRulesUtil and
      GameRulesUtil.CanShowExperienceBar and C_Reputation and C_Reputation.GetWatchedFactionData) then return end
  local root = C.bars.xp or create()
  root:SetScale(s.scale)
  root:SetAlpha(s.alpha)
  root:ClearAllPoints()
  root:SetPoint("TOPLEFT", UIParent, s.point, s.x / s.scale, s.y / s.scale)
  root:SetSize(s.width, 34)
  resize(root.experience, s.width)
  resize(root.reputation, s.width)
  update(root)
  if not C.bars.xp then
    listen(root)
    C.bars.xp = root
  end
  if s.enabled then root:Show() else root:Hide() end
  -- The containers stay under the hidden manager: Edit Mode calls a manager method on their parent.
  for _, name in ipairs({ "StatusTrackingBarManager", "MainMenuExpBar", "ReputationWatchBar" }) do
    local frame = rawget(_G, name)
    if frame and frame:GetParent() ~= C.hidden then frame:SetParent(C.hidden) end
  end
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
if FLT and not FLT.QoL.Get("infoBarRates") then return end
local IB = FLT and FLT.InfoBar
if not (IB and IB.ELEMENTS and IB.ORDER and IB.Refresh and FLT.UI.OpenDropDown) then return end
local function N(s) return s end -- marks a text that is translated where it is shown

local L, UI = FLT.L, FLT.UI
local menuWidth = 150
local session, started, previousXP, previousMoney, xpQueued, menuAnchor

local function xpSnapshot()
  local level, xp, maximum = UnitLevel("player"), UnitXP("player"), UnitXPMax("player")
  if FLT.IsSecret(level, xp, maximum) or not (level and level > 0 and xp and maximum) then return end
  local cap = GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
  return {level = level, xp = xp, maximum = maximum, capped = level >= cap}
end

local function sampleXP()
  local current = xpSnapshot()
  if not current then return end
  if session and not session.paused then
    local old = previousXP
    local gained = 0
    if old and not old.capped then
      if current.level == old.level then
        gained = current.xp - old.xp
      elseif current.level == old.level + 1 and old.maximum > 0 then
        gained = old.maximum - old.xp + current.xp
      end
    end
    -- shortcut: an unseen intermediate level has no cached XP threshold, use per-level data if multi-level jumps need tracking.
    session.xp = session.xp + math.max(0, gained)
    session.remaining = math.max(0, current.maximum - current.xp)
    session.capped = current.capped
  end
  previousXP = current
end

local function sampleGold()
  local money = GetMoney()
  if FLT.IsSecret(money) or type(money) ~= "number" then return end
  if session and not session.paused and previousMoney then
    session.gold = session.gold + money - previousMoney
  end
  previousMoney = money
end

local function elapsed()
  return session.elapsed + (started and math.max(0, GetTime() - started) or 0)
end

local function begin(saved)
  session = saved or {xp = 0, gold = 0, elapsed = 0}
  started = not session.paused and GetTime() or nil
  previousXP, previousMoney = nil, nil
  sampleXP()
  sampleGold()
end

local function rate(amount)
  local seconds = elapsed()
  return seconds > 0 and (amount * 3600 / seconds) or 0
end

local function stateText(text)
  return session and session.paused and (L["%s (paused)"]):format(text) or text
end

local function xpText()
  if not session then return "—" end
  local xp = math.floor(rate(session.xp) + 0.5)
  return stateText((L["%s XP/h"]):format(BreakUpLargeNumbers and BreakUpLargeNumbers(xp) or xp))
end

local function timeText()
  if not session then return "—" end
  if session.capped then return stateText(L["Max level"]) end
  local xpRate = rate(session.xp)
  if xpRate <= 0 or not session.remaining then return stateText("—") end
  local minutes = math.ceil(session.remaining / xpRate * 60)
  if minutes < 60 then return stateText((L["%d min"]):format(minutes)) end
  return stateText((L["%dh %02dm"]):format(math.floor(minutes / 60), minutes % 60))
end

local function goldText()
  if not session then return "—" end
  local copper = rate(session.gold)
  local rounded = math.floor(math.abs(copper) + 0.5)
  local money = FLT.QoL.Money(rounded)
  return stateText((L["%s/h"]):format(copper < 0 and rounded > 0 and "-" .. money or money))
end

local function choose(key)
  if key == "reset" then
    begin({xp = 0, gold = 0, elapsed = 0, paused = session.paused,
      remaining = session.remaining, capped = session.capped})
  elseif session.paused then
    session.paused = false
    begin(session)
  else
    sampleXP()
    sampleGold()
    session.elapsed, session.paused = elapsed(), true
    started = nil
  end
  IB.Refresh()
end

local function menu(owner)
  if not session then return end
  local settings = OneForAllDB and OneForAllDB.qol
  local bottom = settings and settings.infoBarEdge == "BOTTOM"
  local right = owner:GetRight()
  local offset = right and math.max(0, menuWidth - right * owner:GetEffectiveScale() / UIParent:GetEffectiveScale()) or 0
  if bottom or offset > 0 then
    if not menuAnchor then menuAnchor = CreateFrame("Frame", nil, UIParent); menuAnchor:SetSize(1, 1) end
    menuAnchor:ClearAllPoints()
    menuAnchor:SetPoint("BOTTOMRIGHT", owner, bottom and "TOPRIGHT" or "BOTTOMRIGHT", offset, bottom and 56 or 0)
    owner = menuAnchor
  end
  UI.OpenDropDown(owner, {
    {key = "pause", label = session.paused and L["Resume"] or L["Pause"]},
    {key = "reset", label = L["Reset"]},
  }, nil, choose, menuWidth)
end

for _, element in ipairs({
  {key = "enhancerXPPerHour", label = N"XP per hour", icon = "Interface\\Icons\\INV_Misc_Book_09", text = xpText},
  {key = "enhancerTimeToLevel", label = N"Time to level", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", text = timeText},
  {key = "enhancerGoldPerHour", label = N"Gold per hour", icon = "Interface\\Icons\\INV_Misc_Coin_02", text = goldText},
}) do
  element.tick, element.click = true, menu
  IB.ELEMENTS[element.key] = element
  IB.ORDER[#IB.ORDER + 1] = element.key
end

local events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_ENTERING_WORLD", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_MONEY", "PLAYER_LOGOUT"}) do
  events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, first, reloading)
  if event == "PLAYER_ENTERING_WORLD" then
    if not session then
      local saved = not first and reloading and OneForAllCharDB and OneForAllCharDB.enhancerInfoBarRates
      begin(saved or nil)
    else
      sampleXP()
      sampleGold()
    end
    IB.Refresh()
  elseif not session then
    return
  elseif event == "PLAYER_MONEY" then
    sampleGold()
  elseif event == "PLAYER_LOGOUT" then
    if xpQueued then sampleXP() end
    session.elapsed = elapsed()
    started = nil
    if OneForAllCharDB then OneForAllCharDB.enhancerInfoBarRates = session end
  elseif not xpQueued and (event == "PLAYER_LEVEL_UP" or not first or first == "player") then
    -- The level and XP notifications can arrive in either order for the same award.
    xpQueued = true
    C_Timer.After(0, function()
      xpQueued = nil
      sampleXP()
    end)
  end
end)

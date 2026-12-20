local _, enhancer = ...
local FLT = enhancer.OneForAll
local spawns = enhancer.RareSpawns
if not (FLT and spawns and spawns.npc and CreateMacro and EditMacro and DeleteMacro and GetMacroInfo and GetNumMacros
  and C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition and C_Map.GetMapWorldSize
  and C_Timer and C_Timer.NewTicker) then return end

-- Scan macro: only a key press may target a unit, so an account macro holds /targetexact lines for the rares of
-- this map (the nearest ones when they don't all fit). Pressing it targets a rare in range, and RareAlerts'
-- PLAYER_TARGET_CHANGED alerts. Action buttons holding the macro glow while a rare's spawn spot is near.
local Q, L = FLT.QoL, FLT.L
local MACRO, ICON = "Rares OFAE", "Interface\\Icons\\INV_Misc_Spyglass_02"
local RANGE, TICK, MAX_BODY, LOGIN_DELAY = 140, 2, 255, 5
local events = CreateFrame("Frame")
local byMap, glows, gameNames, retries = {}, {}, {}, {}
local ready, ticker, written, nearby = false, nil, nil, false
local english = GetLocale and (GetLocale() == "enUS" or GetLocale() == "enGB")
local NAME_RETRIES = 10
local update -- defined below; scan asks it again while names are missing

local function active() return Q.Get("nearbyRareAlerts") and Q.Get("rareScanMacro") end
local function inCombat() return InCombatLockdown and InCombatLockdown() end

-- Rares with a spawn spot on a map, one entry per English name: { name, ids = { ... }, points = { x, y, ... } } (0-10000).
local function raresOn(map)
  if byMap[map] then return byMap[map] end
  local list, byName = {}, {}
  for id, rare in pairs(spawns.npc) do
    local points = rare.overlay and rare.overlay[map]
    if not points then
      for i = 1, #rare, 3 do
        if rare[i] == map then
          points = points or {}
          points[#points + 1], points[#points + 2] = rare[i + 1], rare[i + 2]
        end
      end
    end
    if points and rare.name then
      local entry = byName[rare.name]
      if not entry then
        entry = { name = rare.name, ids = {}, points = {} }
        byName[rare.name], list[#list + 1] = entry, entry
      end
      entry.ids[#entry.ids + 1] = id
      for _, value in ipairs(points) do entry.points[#entry.points + 1] = value end
    end
  end
  table.sort(list, function(a, b) return a.name < b.name end) -- a stable order keeps the macro from churning
  byMap[map] = list
  return list
end

-- /targetexact needs the name in the game's language: the client knows it once it has the creature cached,
-- and answers a creature link's tooltip with it. Until then the rare is left out and asked again later.
local function gameName(rare)
  -- shortcut: without C_TooltipInfo the English name is used; a localized table would be needed on such a client.
  if english or not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return rare.name end
  for _, id in ipairs(rare.ids) do
    if gameNames[id] then return gameNames[id] end
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, "unit:Creature-0-0-0-0-" .. id .. "-0")
    local line = ok and data and data.lines and data.lines[1]
    local name = line and line.leftText
    if type(name) == "string" and name ~= "" and not (FLT.IsSecret and FLT.IsSecret(name)) then
      gameNames[id] = name
      return name
    end
  end
end

-- Names to target (every rare of the map if they fit, else the near ones, nearest first),
-- and whether any spawn spot lies within RANGE yards.
local function scan()
  local map = C_Map.GetBestMapForUnit("player")
  if not map then return {}, false end
  local rares, missing = {}, false
  for _, rare in ipairs(raresOn(map)) do
    local name = gameName(rare)
    if name then rares[#rares + 1] = { name = name, points = rare.points } else missing = true end
  end
  if missing and (retries[map] or 0) < NAME_RETRIES then
    retries[map] = (retries[map] or 0) + 1
    C_Timer.After(1, function() update() end)
  end
  local pos = C_Map.GetPlayerMapPosition(map, "player")
  local width, height = C_Map.GetMapWorldSize(map)
  local close = {}
  if pos and width and height and width > 0 then
    local px, py = pos:GetXY()
    for _, rare in ipairs(rares) do
      local best
      for i = 1, #rare.points, 2 do
        local dx, dy = (rare.points[i] / 10000 - px) * width, (rare.points[i + 1] / 10000 - py) * height
        local distance = dx * dx + dy * dy
        if not best or distance < best then best = distance end
      end
      if best and best <= RANGE * RANGE then close[#close + 1] = { name = rare.name, distance = best } end
    end
    table.sort(close, function(a, b) return a.distance < b.distance end)
  end
  local all, length = {}, -1
  for _, rare in ipairs(rares) do
    length = length + #"\n/targetexact " + #rare.name
    all[#all + 1] = rare.name
  end
  if length <= MAX_BODY then return all, #close > 0 end
  local names = {}
  for _, rare in ipairs(close) do names[#names + 1] = rare.name end
  return names, #close > 0
end

local function body(names)
  local text = ""
  for _, name in ipairs(names) do
    local line = (text == "" and "" or "\n") .. "/targetexact " .. name
    if #text + #line > MAX_BODY then break end
    text = text .. line
  end
  return text
end

local function say(text) DEFAULT_CHAT_FRAME:AddMessage("OneForAll Enhancer: " .. text, 1, 1, 1) end

local function ensureMacro()
  if GetMacroInfo(MACRO) then return true end
  if GetMacroInfo("OFAE Rares") then
    EditMacro("OFAE Rares", MACRO, nil, nil)
    return GetMacroInfo(MACRO) ~= nil
  end
  if (GetNumMacros() or 0) >= (MAX_ACCOUNT_MACROS or 120) then return false end
  local icon = GetFileIDFromPath and GetFileIDFromPath(ICON) or ICON
  if not pcall(CreateMacro, MACRO, icon, "", false) or not GetMacroInfo(MACRO) then return false end
  written = ""
  say(L["Created the macro \"%s\". Put it on an action bar and press it while you travel to target rares nearby."]:format(MACRO))
  return true
end

local function isOurs(button)
  local action = button.action
  if not action or not GetActionInfo then return false end
  local kind, index = GetActionInfo(action)
  return kind == "macro" and index ~= nil and GetMacroInfo(index) == MACRO
end

-- Our own glow frame: Blizzard's overlay glow on action buttons taints them.
local function glowOn(button)
  local glow = glows[button]
  if glow then return glow end
  glow = CreateFrame("Frame", nil, button)
  glow:SetAllPoints()
  local ring = glow:CreateTexture(nil, "OVERLAY")
  ring:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  ring:SetBlendMode("ADD")
  ring:SetVertexColor(1, 0.8, 0.2)
  ring:SetPoint("CENTER")
  ring:SetSize(button:GetWidth() * 1.8, button:GetHeight() * 1.8)
  glow.pulse = glow:CreateAnimationGroup()
  glow.pulse:SetLooping("BOUNCE")
  local fade = glow.pulse:CreateAnimation("Alpha")
  fade:SetFromAlpha(1)
  fade:SetToAlpha(0.3)
  fade:SetDuration(0.6)
  glows[button] = glow
  return glow
end

local function paintGlow()
  local frames = ActionBarButtonEventsFrame and ActionBarButtonEventsFrame.frames
  for _, button in pairs(frames or {}) do
    if nearby and isOurs(button) then
      local glow = glowOn(button)
      glow:Show()
      if not glow.pulse:IsPlaying() then glow.pulse:Play() end
    elseif glows[button] and glows[button]:IsShown() then
      glows[button].pulse:Stop()
      glows[button]:Hide()
    end
  end
end

function update()
  if not (ready and active()) then return end
  local names, close = scan()
  if not inCombat() and not (MacroFrame and MacroFrame:IsShown()) and ensureMacro() then
    local text = body(names)
    if text ~= written then
      EditMacro(MACRO, nil, nil, text)
      written = text
    end
  end
  if close ~= nearby then -- after the macro exists, so a new one is found on the buttons
    nearby = close
    paintGlow()
  end
end

local function stopTicker()
  if ticker then ticker:Cancel() end
  ticker = nil
end

local scanEvents = { "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS",
  "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING", "PLAYER_REGEN_ENABLED", "ACTIONBAR_SLOT_CHANGED",
  "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR" }

local function apply()
  local on = active()
  for _, event in ipairs(scanEvents) do
    if on then events:RegisterEvent(event) else events:UnregisterEvent(event) end
  end
  if on then return update() end
  stopTicker()
  nearby, written = false, nil
  paintGlow()
  if ready and not inCombat() and GetMacroInfo(MACRO) then DeleteMacro(MACRO) end
end

events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_LOGIN" then
    events:UnregisterEvent(event)
    apply()
    -- Macros load after login; creating ours earlier would add a second copy.
    C_Timer.After(LOGIN_DELAY, function()
      ready = true
      update()
    end)
  elseif event == "PLAYER_STARTED_MOVING" then
    stopTicker()
    ticker = C_Timer.NewTicker(TICK, update)
    update()
  elseif event == "PLAYER_STOPPED_MOVING" then
    stopTicker()
    update()
  elseif event == "ACTIONBAR_SLOT_CHANGED" or event == "ACTIONBAR_PAGE_CHANGED" or event == "UPDATE_BONUS_ACTIONBAR" then
    C_Timer.After(0, paintGlow) -- after Blizzard has given the buttons their new actions
  else
    update()
  end
end)
enhancer.RareScanMacro = { Apply = apply } -- RareAlerts calls it when "nearbyRareAlerts" changes
Q.On("rareScanMacro", apply)
events:RegisterEvent("PLAYER_LOGIN")

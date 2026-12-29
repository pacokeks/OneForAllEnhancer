-- The action bars. Each bar is a secure frame with buttons from Blizzard's ActionBarButtonTemplate, so Blizzard's own
-- button code draws icons, cooldowns, counts and the range colour through its shared event frame: the bars add no
-- events or OnUpdate per button. Blizzard's bars are moved into a hidden frame while ours are on.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local C = enhancer.BarsCore
if not (FLT and FLT.QoL and C and C.Profile and CreateFrame and RegisterStateDriver and SecureHandlerWrapScript and FLT.QoL.On and UIParent) then return end
local Q, P, data = FLT.QoL, C.Profile, enhancer.BarsData

local bars = {}
C.bars = bars

-- Bar 1 turns to another page in a vehicle, while possessing or shapeshifted, and in the stances below.
local CLASS_PAGES = {
  DRUID = "[bonusbar:1,stealth]8;[bonusbar:1]7;[bonusbar:3]9;", -- prowl, cat, bear
  ROGUE = "[bonusbar:1]7;", -- stealth
  WARRIOR = "[bonusbar:1]7;[bonusbar:2]8;[bonusbar:3]9;", -- battle, defensive, berserker
}
function C.PagingCondition(class)
  return "[vehicleui][overridebar][possessbar][shapeshift]possess;" .. (CLASS_PAGES[class] or "") .. "1"
end

-- restricted code: newstate is a page number, or "possess" for whichever special bar is up
local PAGE_SNIPPET = [[
  local page = tonumber(newstate)
  if not page then
    if HasVehicleActionBar() then page = GetVehicleBarIndex()
    elseif HasOverrideActionBar() then page = GetOverrideBarIndex()
    elseif HasTempShapeshiftActionBar() then page = GetTempShapeshiftBarIndex()
    elseif HasBonusActionBar() then page = GetBonusBarIndex()
    else page = 12 end
  end
  for i = 1, 12 do
    local button = self:GetFrameRef("button" .. i)
    if button then button:SetAttribute("action", (page - 1) * 12 + i) end
  end
]]

local hidden = CreateFrame("Frame")
C.hidden = hidden
hidden:Hide()

local BLIZZARD_BARS = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarLeft",
  "MultiBarRight", "MultiBar5", "MultiBar6", "MultiBar7", "PossessActionBar" }
-- Blizzard's shared frames pass every event (cooldowns: many a second) to all buttons, hidden ones too. Take the hidden
-- ones out. Only by clearing entries: a value written here would taint Blizzard's loop over the list.
local silenced
local function silence(buttons)
  local shared, acting = ActionBarButtonEventsFrame, ActionBarActionEventsFrame
  if not (buttons and shared and shared.frames and acting and acting.frames) then return end
  local off = {}
  for _, button in pairs(buttons) do off[button] = true end
  for i, button in pairs(shared.frames) do
    if off[button] then shared.frames[i] = nil end
  end
  for button in pairs(off) do acting.frames[button] = nil end
  silenced = true
end

-- Lua may put a new button into a gap left above. Ours stay behind Blizzard's: the loop is tainted from ours onwards.
local function moveLast(button)
  local list = ActionBarButtonEventsFrame.frames
  local at, last = nil, 0
  for i, other in pairs(list) do
    if other == button then at = i elseif i > last then last = i end
  end
  if at and at < last then list[at], list[last + 1] = nil, button end
end

-- Parented to a hidden frame they stay invisible whatever Blizzard's code shows. Not Hide(): Edit Mode replaces it.
local function hideBlizzard()
  for _, name in ipairs(BLIZZARD_BARS) do
    local frame = _G[name]
    if frame and frame.SetParent then
      frame:SetParent(hidden)
      silence(frame.actionButtons)
    end
  end
end

local COMBAT_LOCK = [[
  if self:GetParent():GetAttribute("ofaeLockCombatDrag") and SecureCmdOptionParse("[combat] 1") then return false end
]]

-- A pickup result bypasses Blizzard's global lock. A modified drag keeps Blizzard's own handling.
local PICKUP = COMBAT_LOCK .. [[
  if kind then return false end
  if IsModifiedClick("PICKUPACTION") then return end
  if self:GetParent():GetAttribute("ofaeLockSpells") then return false end
  return "action", self:GetAttribute("action")
]]

local function setSpellLocks(bar)
  bar:SetAttribute("ofaeLockSpells", P.Option("barsLockSpells") == true)
  bar:SetAttribute("ofaeLockCombatDrag", P.Option("barsAllowCombatDrag") == false)
end

local lockPending
local function applySpellLock()
  if not C.active then return end
  if InCombatLockdown() then lockPending = true; return end
  lockPending = nil
  for id, bar in pairs(bars) do
    if type(id) == "number" then setSpellLocks(bar) end
  end
end
Q.On("barsLockSpells", applySpellLock)
Q.On("barsAllowCombatDrag", applySpellLock)
P.onLock = applySpellLock

local function newButton(bar, i)
  local slot = (bar.id - 1) * 12 + i
  local name = "OFAEBarsButton" .. slot
  local button = CreateFrame("CheckButton", name, bar, "ActionBarButtonTemplate")
  if silenced then moveLast(button) end
  button:RegisterForDrag("LeftButton")
  SecureHandlerWrapScript(button, "OnDragStart", bar, PICKUP)
  SecureHandlerWrapScript(button, "OnReceiveDrag", bar, COMBAT_LOCK)
  -- the hotkey text shows the keys of this binding
  local command = data.command[bar.id]
  button.commandName = command and command .. i or ("CLICK " .. name .. ":LeftButton")
  if not button:GetScript("OnAttributeChanged") then
    button:HookScript("OnAttributeChanged", function(self, key)
      if key == "action" and self.UpdateAction then self:UpdateAction() end
    end)
  end
  button:SetAttribute("action", slot) -- ID 0 (the default): the slot comes from this attribute, not the main page
  if bar.id == 1 then bar:SetFrameRef("button" .. i, button) end
  bar.buttons[i] = button
  return button
end

local function newBar(id)
  local bar = CreateFrame("Frame", "OFAEBarsBar" .. id, UIParent, "SecureHandlerStateTemplate")
  bar.id, bar.buttons = id, {}
  setSpellLocks(bar)
  if id == 1 then
    bar:SetAttribute("_onstate-page", PAGE_SNIPPET)
  end
  bars[id] = bar
  return bar
end

local function artwork(bar, show, inset)
  if not bar then return end
  if show and not bar.art then
    bar.art = bar:CreateTexture(nil, "BACKGROUND", nil, -3)
    bar.art:SetAtlas("UI-HUD-ActionBar-Frame")
    bar.art:SetPoint("TOPLEFT", bar, "TOPLEFT", -6, 5 + inset)
    bar.art:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 6, -6 - inset)
  end
  if bar.art then
    if show then bar.art:Show() else bar.art:Hide() end
  end
end

local function gryphons(bar, visible, extension)
  if visible and not bar.gryphons then
    bar.gryphons = {}
    bar.capLayer = CreateFrame("Frame", nil, bar)
    bar.capLayer:SetAllPoints(bar)
    bar.capLayer:EnableMouse(false)
    for i, side in ipairs({ "left", "right" }) do
      local cap = bar.capLayer:CreateTexture(nil, "OVERLAY")
      cap:SetAtlas("ui-hud-actionbar-gryphon-" .. side)
      bar.gryphons[i] = cap
    end
  end
  if not bar.gryphons then return end
  -- Texture layers alone cannot draw above another frame's status bars.
  local xp = bars.xp
  local level = bar:GetFrameLevel()
  if xp then
    level = math.max(level, xp.experience.bar.StatusBar:GetFrameLevel(), xp.reputation.bar.StatusBar:GetFrameLevel())
  end
  bar.capLayer:SetFrameLevel(level + 1)
  for i, cap in ipairs(bar.gryphons) do
    cap:ClearAllPoints()
    if extension then
      cap:SetSize(154, 95)
      cap:SetPoint(i == 1 and "BOTTOMRIGHT" or "BOTTOMLEFT", bar,
        i == 1 and "BOTTOMLEFT" or "BOTTOMRIGHT", i == 1 and 32 or extension - 28, -4)
    else
      cap:SetSize(105, 98)
      cap:SetPoint(i == 1 and "BOTTOMRIGHT" or "BOTTOMLEFT", bar,
        i == 1 and "BOTTOMLEFT" or "BOTTOMRIGHT", i == 1 and 9 or -9, -15)
    end
    if visible then cap:Show() else cap:Hide() end
  end
end

local function position(bar, s)
  bar:ClearAllPoints()
  bar:SetPoint("TOPLEFT", UIParent, s.point, s.x / s.scale, s.y / s.scale)
end

local function layout(bar, s)
  for i = #bar.buttons + 1, s.buttons do newButton(bar, i) end
  if bar.id == 1 and not bar.paging then
    bar.paging = true
    RegisterStateDriver(bar, "page", C.PagingCondition(select(2, UnitClass("player"))))
  end
  local size = bar.buttons[1]:GetWidth()
  local perRow = math.ceil(s.buttons / s.rows)
  local step = size + s.padding
  local rows = 0 -- rows actually used: the row of the last shown button
  for i, button in ipairs(bar.buttons) do
    button:ClearAllPoints()
    if i <= s.buttons then
      local row = math.floor((i - 1) / perRow)
      rows = row + 1
      button:SetParent(bar)
      button:SetPoint("TOPLEFT", bar, "TOPLEFT", ((i - 1) % perRow) * step, -row * step)
    else
      button:SetParent(hidden) -- Blizzard's code may Show() a button; under a hidden parent it stays away
    end
  end
  bar:SetSize(perRow * step - s.padding, rows * step - s.padding)
  bar:SetScale(s.scale)
  bar:SetAlpha(s.alpha)
  position(bar, s)
end

-- Runs fn once on the next frame, however often it is asked for until then.
local waiting = {}
function C.NextFrame(fn)
  if waiting[fn] then return end
  if not (C_Timer and C_Timer.After) then return fn() end
  waiting[fn] = true
  C_Timer.After(0, function()
    waiting[fn] = nil
    fn()
  end)
end

local pending
-- Builds, places, shows or hides every bar from the active profile. Waits for the end of combat.
function C.Refresh(only, key)
  if not C.active or not P.Enabled() then return end
  if InCombatLockdown() then pending = true; return end
  pending = false
  local function update(id)
    local s = P.Bar(id)
    local bar = bars[id]
    if key == "position" and bar and s.enabled then
      position(bar, s)
    elseif s.enabled then
      bar = bar or newBar(id)
      layout(bar, s)
      if id ~= 1 then RegisterStateDriver(bar, "visibility", "[vehicleui][overridebar]hide;show") else bar:Show() end
    elseif bar then
      if id ~= 1 then UnregisterStateDriver(bar, "visibility") end
      bar:Hide()
    end
  end
  if not only then
    for _, id in ipairs(data.ids) do update(id) end
  elseif type(only) == "number" then
    update(only)
  end
  if C.Elements and type(only) ~= "number" then C.Elements(only) end
  if bars[1] and (not only or only == 1 or only == "micro" or only == "bags" or only == "xp") then
    local main, menu, bags = P.Bar(1), P.Bar("micro"), P.Bar("bags")
    artwork(bars[1], menu.art, 0)
    for i, button in ipairs(bars[1].buttons) do
      if menu.art and i <= main.buttons then
        if not button.slotArt then
          button.slotArt = bars[1]:CreateTexture(nil, "BACKGROUND")
          button.slotArt:SetAtlas("ui-hud-actionbar-iconframe-slot")
          button.slotArt:SetAllPoints(button)
        end
        button.slotArt:Show()
      elseif button.slotArt then
        button.slotArt:Hide()
      end
    end
    artwork(bars.micro, menu.art and menu.strip, 4)
    artwork(bars.bags, menu.art and bags.strip, 0)
    local function seated(id, s)
      local base = data.presets.Default[id]
      return s.enabled and s.point == base.point and s.x == base.x and s.y == base.y and s.scale == 1
    end
    local joined = seated(1, main) and seated("micro", menu) and seated("bags", bags)
      and bars.bags and bars.micro and main.rows == 1 and main.buttons == 12 and main.padding == 2
    gryphons(bars[1], main.gryphons, joined and (bags.x + bars.bags:GetWidth() - main.x - bars[1]:GetWidth()))
  end
  if C.Bind and (not key or key == "enabled" or key == "buttons") then C.Bind() end
  if C.Paint and key ~= "position" then C.Paint(only) end
  if C.onRefresh then C.onRefresh() end
end
P.onChange = C.Refresh

-- The bars stay off while the option is off or another action bar addon runs.
function C.Blocker()
  local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
  for _, name in ipairs({ "Bartender4", "Dominos", "EllesmereUIActionBars" }) do
    if loaded and loaded(name) then return name end
  end
end

local events = CreateFrame("Frame")
C.events = events
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event, ...)
  if event == "PLAYER_REGEN_ENABLED" and lockPending then applySpellLock() end
  if C.active and C.DisplayEvent then C.DisplayEvent(event, ...) end
  if event == "PLAYER_LOGIN" then
    P.Migrate()
    if not P.Enabled() or C.Blocker() then return end
    C.active = true
    if InCombatLockdown() then pending = true; return end
    C.Refresh()
    hideBlizzard()
  elseif event == "PLAYER_REGEN_ENABLED" and pending and C.active then
    C.Refresh()
    hideBlizzard()
  elseif event == "PLAYER_REGEN_ENABLED" and C.pendingElements then
    C.pendingElements = nil
    C.Elements()
  elseif event == "PLAYER_REGEN_ENABLED" and C.active and C.CheckStance then
    C.CheckStance()
  end
end)

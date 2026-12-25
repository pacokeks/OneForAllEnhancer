local _, enhancer = ...
local FLT, C, data = enhancer.OneForAll, enhancer.BarsCore, enhancer.BarsData
if not (FLT and C and C.bars and data and CreateFrame and UIParent) then return end

local names = {
  micro = "MicroMenu", bags = "MainMenuBarBackpackButton", xp = "StatusTrackingBarManager",
  pet = "PetActionBar", stance = "StanceBar", vehicle = "MainMenuBarVehicleLeaveButton",
  extra = "ExtraActionBarFrame", queue = "QueueStatusButton",
}
local buttons = { stance = "StanceButton", pet = "PetActionButton" }
local micro = { "CharacterMicroButton", "ProfessionMicroButton", "SpellbookMicroButton", "TalentMicroButton",
  "LegacyMicroButton", "QuestLogMicroButton", "GuildMicroButton", "LFDMicroButton", "CollectionsMicroButton",
  "HelpMicroButton", "StoreMicroButton", "MainMenuMicroButton" }
local bags = { "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot",
  "CharacterReagentBag0Slot", "KeyRingButton" }
local stripBags = { "KeyRingButton", "CharacterReagentBag0Slot", "CharacterBag3Slot", "CharacterBag2Slot",
  "CharacterBag1Slot", "CharacterBag0Slot", "MainMenuBarBackpackButton" }
local hooked, queued, applying = {}, {}, false

-- Edit Mode and Blizzard layout managers may re-anchor their children after login.
local function watch(frame, id)
  if not (hooksecurefunc and C_Timer and C_Timer.After) or hooked[frame] then return end
  hooked[frame] = true
  local function queue()
    if applying or queued[id] or not C.active then return end
    queued[id] = true
    C_Timer.After(0, function()
      queued[id] = nil
      if InCombatLockdown() then C.pendingElements = true else C.Elements(id) end
    end)
  end
  hooksecurefunc(frame, "SetPoint", queue)
  if id == "stance" and (frame == StanceBar or frame == StanceButton1) then
    hooksecurefunc(frame, "ClearAllPoints", queue)
    frame:HookScript("OnShow", queue)
  end
  if buttons[id] and frame == rawget(_G, names[id]) then
    hooksecurefunc(frame, "SetParent", queue)
    UIParent:HookScript("OnSizeChanged", queue)
  end
  -- Stance and pet bars get their size only after login; the holder and its mover follow.
  if frame.HookScript then frame:HookScript("OnSizeChanged", queue) end
end

local function anchor(frame, holder, id, x, point)
  watch(frame, id)
  point = point or "TOPLEFT"
  if frame:GetParent() ~= holder then
    -- Opt out before combat, when we can no longer repair Blizzard's layout changes.
    if buttons[id] then
      if frame.SetIgnoreFramePositionManager then
        frame:SetIgnoreFramePositionManager(true)
      else
        frame.ignoreFramePositionManager = true
      end
    end
    frame:SetParent(holder)
  elseif frame:GetNumPoints() == 1 then
    local a, parent, b, dx, dy = frame:GetPoint()
    if a == point and parent == holder and b == point and dx == (x or 0) and dy == 0 then return end
  end
  frame:ClearAllPoints()
  frame:SetPoint(point, holder, point, x or 0, 0)
end

-- The first stance button carries the whole chain. Keep its original inset across layout resets.
local stanceRoot, stanceAnchor
local function stancePlaced(button, holder)
  if button:GetNumPoints() ~= 1 then return false end
  local point, parent, relative, x, y = button:GetPoint()
  if not stanceAnchor then return parent == holder and point == "TOPLEFT" and x == 0 and y == 0 end
  return parent == holder and point == stanceAnchor[1] and relative == stanceAnchor[3]
    and x == stanceAnchor[4] and y == stanceAnchor[5]
end

function C.CheckStance()
  local holder = C.bars.stance
  local first = rawget(_G, "StanceButton1")
  if holder and first and (first ~= stanceRoot or not stancePlaced(first, holder)) then C.Elements("stance") end
end

local function pinStanceRoot(button, frame, holder)
  if button ~= stanceRoot then stanceRoot, stanceAnchor = button, nil end
  if stancePlaced(button, holder) then return end
  if not stanceAnchor and button:GetNumPoints() == 1 then
    local point, parent, relative, x, y = button:GetPoint()
    if parent == frame then stanceAnchor = { point, holder, relative, x, y } end
  end
  button:ClearAllPoints()
  if stanceAnchor then button:SetPoint(unpack(stanceAnchor))
  else button:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0) end
end

-- Keep native visibility and button chains, but detach their anchors from Blizzard's combat layout.
local function pinButtons(frame, holder, id)
  for i = 1, 10 do
    local button = rawget(_G, buttons[id] .. i)
    if button then
      watch(button, id)
      if id == "stance" and i == 1 then
        pinStanceRoot(button, frame, holder)
      elseif button:GetNumPoints() == 1 then
        local point, parent, relative, x, y = button:GetPoint()
        if parent == frame then
          button:ClearAllPoints()
          button:SetPoint(point, holder, relative, x, y)
        end
      end
    end
  end
end

local function strip(frame)
  if not frame then return end
  for _, key in ipairs({ "BorderArt", "BackgroundArt", "Background", "Border" }) do
    local art = frame[key]
    if art and art.SetAlpha then art:SetAlpha(0) end
  end
end

local function hideContainer(name)
  local frame = rawget(_G, name)
  if frame and frame:GetParent() ~= C.hidden then frame:SetParent(C.hidden) end
end

-- Expand the native clamp rectangle to the screen edges at the saved position.
-- Blizzard can change the anchor in combat, when our SetPoint hook cannot repair it.
function C.ClampBar(holder)
  local frame = rawget(_G, names[holder.id])
  local left, top = holder:GetLeft(), holder:GetTop()
  if not (frame and left and top and frame.SetClampRectInsets and frame.SetClampedToScreen) then return end
  local scale = holder:GetScale()
  frame:SetClampRectInsets(-left, UIParent:GetWidth() / scale - left - frame:GetWidth(),
    UIParent:GetHeight() / scale - top, frame:GetHeight() - top)
  frame:SetClampedToScreen(true)
end

local function arrange(id)
  local frame = rawget(_G, names[id])
  if id == "vehicle" then frame = frame or rawget(_G, "VehicleExitButton") end
  if id == "xp" then
    if frame or rawget(_G, "MainStatusTrackingBarContainer") then C.Status(C.Profile.Bar(id)) end
    return
  end
  if not frame then return end
  local s, holder = C.Profile.Bar(id), C.bars[id]
  if not holder then
    holder = CreateFrame("Frame", nil, UIParent)
    holder.id, C.bars[id] = id, holder
  end
  holder:SetScale(s.scale)
  holder:SetAlpha(s.alpha)
  holder:ClearAllPoints()
  holder:SetSize(math.max(1, frame:GetWidth()), math.max(1, frame:GetHeight()))
  if id == "micro" then
    strip(frame)
    strip(MicroMenuContainer)
    strip(MicroButtonAndBagsBar)
    strip(BagsBar)
    local x, step = 0, 24 + s.padding
    if s.strip and s.padding == 3 then
      local count = 0
      for _, name in ipairs(micro) do
        local button = rawget(_G, name)
        if button and button:IsShown() then count = count + 1 end
      end
      if count > 11 then step = 297 / count end
    end
    for _, name in ipairs(micro) do
      local button = rawget(_G, name)
      if button then
        anchor(button, holder, id, x)
        if button:IsShown() then x = x + step end
      end
    end
    holder:SetSize(math.max(x, s.strip and 297 or 32), 36)
    if x > 0 then
      hideContainer("MicroMenu")
      hideContainer("MicroMenuContainer")
      hideContainer("MicroButtonAndBagsBar")
      hideContainer("BagsBar")
    end
  elseif id == "bags" then
    if BagsBar and BagsBar.ExpandToggle then BagsBar.ExpandToggle:SetParent(C.hidden) end
    local x = 0
    if s.strip and not s.oneBag then
      for _, name in ipairs(stripBags) do
        local button = rawget(_G, name)
        if button then
          anchor(button, holder, id, x)
          x = x + button:GetWidth() + 2
        end
      end
      x = x - 2
    else
      anchor(frame, holder, id)
      x = frame:GetWidth()
      for _, name in ipairs(bags) do
        local button = rawget(_G, name)
        if button then
          if s.oneBag or name == "KeyRingButton" then
            button:SetParent(C.hidden)
          else
            anchor(button, holder, id, x + 5)
            x = x + 5 + button:GetWidth()
          end
        end
      end
    end
    holder:SetSize(x, frame:GetHeight())
    hideContainer("BagsBar")
  else
    anchor(frame, holder, id)
  end
  local left = s.rightInset and (-s.rightInset / s.scale - holder:GetWidth()) or s.x / s.scale
  holder:SetPoint("TOPLEFT", UIParent, s.point, left, s.y / s.scale)
  if buttons[id] then
    C.ClampBar(holder)
    pinButtons(frame, holder, id)
  end
  if s.enabled then holder:Show() else holder:Hide() end
end

function C.Elements(only)
  if applying or not C.active then return end
  if InCombatLockdown() then C.pendingElements = true; return end
  applying = true
  for _, id in ipairs(data.elements) do
    if not only or only == id then
      local ok, err = pcall(arrange, id)
      if not ok then geterrorhandler()(err) end
    end
  end
  applying = false
end

local _, enhancer = ...
local FLT, D = enhancer.OneForAll, enhancer.Decurse
if not (D and D.NewSquare) then return end
local Q = FLT.QoL

-- Parent each secure square to its member frame so it follows visibility and movement.
local healBot, blizzard, player = {}, {}, {}
local ticker

-- squares[bar] is the bar's square; the array part keeps the bars in creation order for a stable layout pass
local function track(squares, bar, unit)
  if not squares[bar] then
    squares[bar] = D.NewSquare(bar, unit)
    squares[#squares + 1] = bar
  end
  squares[bar].ofaeMember = unit
end

local function walk(parent, depth)
  for _, child in ipairs({ parent:GetChildren() }) do
    if child:IsObjectType("Button") and child:GetAttribute("unit") then
      track(healBot, child, child:GetAttribute("unit"))
    elseif depth > 1 then
      walk(child, depth - 1)
    end
  end
end

local function addMember(bar, fallback)
  if not bar then return end
  local unit = bar.unit or bar:GetAttribute("unit") or fallback
  if unit then track(blizzard, bar, unit) end
end

local function findBlizzardFrames()
  for i = 1, 4 do
    addMember(_G["PartyMemberFrame" .. i], "party" .. i)
    addMember(PartyFrame and PartyFrame["MemberFrame" .. i], "party" .. i)
  end
  for i = 1, 5 do addMember(_G["CompactPartyFrameMember" .. i]) end
  for i = 1, 40 do addMember(_G["CompactRaidFrame" .. i]) end
  for group = 1, 8 do
    for i = 1, 5 do addMember(_G["CompactRaidGroup" .. group .. "Member" .. i]) end
  end
end

-- EllesmereUI's party and raid frames: secure group headers with their buttons in the array part
local function findEllesmereFrames()
  local function addHeader(header)
    for _, bar in ipairs(header or {}) do addMember(bar) end
  end
  addHeader(ERFPartyHeader)
  addHeader(ERFFlatHeader)
  for group = 1, 8 do addHeader(_G["ERFGroupHeader" .. group]) end
  addMember(ERFPartySelfButton)
  addMember(ERFPartyRaidSelfButton)
end

local function layout(squares, key)
  local size = Q.Get(key .. "Size") or 24
  local x, y = 2 + (Q.Get(key .. "X") or 0), Q.Get(key .. "Y") or 0
  local place = size .. ":" .. x .. ":" .. y
  for _, bar in ipairs(squares) do
    local square = squares[bar]
    local unit = square.ofaeMember
    square.ofaeMember = false -- Only frames found again on the next pass stay bound.
    if unit and (unit ~= square.ofaeUnit or place ~= square.ofaePlace) then
      square.ofaePlace = place
      D.BindSquare(square, unit, size, function(button) button:SetPoint("LEFT", bar, "RIGHT", x, y) end)
    elseif not unit and square.ofaeUnit then
      square:Hide()
      square:SetAttribute("unit", nil)
      square.ofaeUnit = nil
    end
  end
end

local function refresh()
  if InCombatLockdown() then
    D.OutOfCombat(D.RefreshFrames)
    return
  end
  local H = enhancer.Healer
  if H and H.frame and H.frame.colGap and Q.Get("healer") and H.frame.colGap ~= H.ColumnGap(Q.Get("healerColGap")) then
    H.Rebuild()
  end
  local useHealBot = Q.Get("decurseHealBot") and #D.actions > 0
  local usePlayer = Q.Get("decursePlayer") and #D.actions > 0
  local useBlizzard = Q.Get("decurseBlizzard") and #D.actions > 0
  if useHealBot then
    for index = 1, 10 do
      local group = _G["f" .. index .. "_HealBot_Action"]
      if group then walk(group, 3) end
    end
    -- the Healer sub-addon's bars share HealBot's toggle and sliders; it may be turned off
    for _, bar in ipairs(enhancer.Healer and enhancer.Healer.buttons or {}) do
      if bar.unit then track(healBot, bar, bar.unit) end
    end
  end
  if useBlizzard then
    findBlizzardFrames()
    findEllesmereFrames()
  end
  local portrait = EllesmereUIUnitFrames_Player or PlayerFrame
  if usePlayer and portrait then track(player, portrait, "player") end
  layout(player, "decursePlayer")
  layout(healBot, "decurseHealBot")
  layout(blizzard, "decurseBlizzard")
  local on = useHealBot or useBlizzard or usePlayer
  D.PaintSquares()
  if on and not ticker then
    ticker = C_Timer.NewTicker(0.5, function()
      FLT.SafeCall("DecurseFrames", InCombatLockdown() and D.PaintUnlessOpen or refresh)
    end)
  elseif not on and ticker then
    ticker:Cancel()
    ticker = nil
  end
end

D.RefreshFrames = function() FLT.SafeCall("DecurseFrames", refresh) end
for _, key in ipairs({ "decurseHealBot", "decurseBlizzard", "decursePlayer" }) do
  for _, suffix in ipairs({ "", "Size", "X", "Y" }) do Q.On(key .. suffix, D.RefreshFrames) end
end

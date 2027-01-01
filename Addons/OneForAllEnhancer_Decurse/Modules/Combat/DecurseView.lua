local _, enhancer = ...
local FLT, D = enhancer.OneForAll, enhancer.Decurse
if not (D and FLT.NewFS) then return end
local L, Q = FLT.L, FLT.QoL
local function N(s) return s end

-- The Decurse window: one square per group member, five per row, raid sorted by subgroup. A square fills with the
-- colour of a debuff you can remove; the mouse button of the spell that removes it casts that spell on the member.
-- Squares are secure buttons: they move, appear and get their spells only out of combat.
local PER_ROW, GAP = 5, 2
local TYPE_NAMES = { Magic = N"Magic", Curse = N"Curse", Poison = N"Poison", Disease = N"Disease" }
local frame, ticker
local squares = {} -- the window's squares, in member order
local all = {} -- every square, the window's and those beside group frames: painted and given cooldowns together

local function plain(value) if not D.Secret(value) then return value end end
local MOUSE = { LeftButton = "1", RightButton = "2", MiddleButton = "3" }

-- "Veytus Stain" -> "VS"; a single word gives its first two letters ("Anna" -> "AN"). Letters stay whole in UTF-8.
local LETTER = "[%z\1-\127\194-\244][\128-\191]*"
function D.Initials(name)
  local words, letters = {}, {}
  for word in (name or ""):gmatch("%S+") do words[#words + 1] = word end
  if #words == 1 then
    for letter in words[1]:gmatch(LETTER) do
      letters[#letters + 1] = letter
      if #letters == 2 then break end
    end
  else
    for index = 1, math.min(2, #words) do letters[index] = words[index]:match(LETTER) end
  end
  return table.concat(letters):upper()
end

local function typeLabel(kind)
  local c = Q.Get("decurse" .. kind .. "Color")
  return ("|cff%02x%02x%02x%s|r"):format(c[1] * 255, c[2] * 255, c[3] * 255, L[TYPE_NAMES[kind]])
end

local function tooltip(self)
  local unit = self.ofaeUnit
  if not unit then return end
  -- name only, not the full unit tooltip
  local first, surname = UnitName(unit)
  first, surname = plain(first), plain(surname)
  local _, class = UnitClass(unit)
  local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[plain(class) or ""]
  GameTooltip:SetText(first and (surname and first .. " " .. surname or first) or "",
    color and color.r or 1, color and color.g or 1, color and color.b or 1)
  local names, winner
  if Q.Get("decurseTooltip") or Q.Get("decurseRules") then names, winner = D.TooltipDebuffs(self.box) end
  if winner then GameTooltip:AddLine(L["Priority: %s"]:format(winner.name), 1, .82, 0) end
  if not Q.Get("decurseTooltip") then names = nil end
  if names then
    for _, kind in ipairs(D.TYPES) do
      if names[kind] and #names[kind] > 0 then
        local click = ""
        for _, bound in ipairs(self.ofaeClicks) do
          if bound.action and bound.action.spell == D.curable[kind] then click = L[bound.label]; break end
        end
        for _, name in ipairs(names[kind]) do
          GameTooltip:AddDoubleLine(name .. " (" .. typeLabel(kind) .. ")", click, 1, 1, 1, 1, 0.82, 0)
        end
      end
    end
  end
  for _, bound in ipairs(self.ofaeClicks) do
    local text = bound.text
    if bound.action then
      local types = {}
      for i, kind in ipairs(bound.action.types) do types[i] = typeLabel(kind) end
      text = bound.action.spell .. " (" .. table.concat(types, ", ") .. ")"
    end
    GameTooltip:AddDoubleLine(L[bound.label], text, 1, 0.82, 0, 1, 1, 1)
  end
  if self.ofaeMovable and not Q.Get("decurseLocked") then GameTooltip:AddDoubleLine(L["Alt-drag"], L["Move window"], 1, 0.82, 0, 1, 1, 1) end
  GameTooltip:Show()
end

local tooltipTicker
local function stopTooltip()
  if tooltipTicker then tooltipTicker:Cancel(); tooltipTicker = nil end
end

local function showTooltip(self)
  stopTooltip()
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  tooltip(self)
  if Q.Get("decurseTooltip") then
    tooltipTicker = C_Timer.NewTicker(0.25, function()
      if not GameTooltip:IsOwned(self) or not GameTooltip:IsShown() then return stopTooltip() end
      if not self:IsVisible() or not self.ofaeUnit then
        GameTooltip:Hide()
        return stopTooltip()
      end
      tooltip(self)
      if not Q.Get("decurseTooltip") then stopTooltip() end
    end)
  end
end

-- The cure macro of one mouse button. Both help and harm conditions name the unit, so the cast never falls back to
-- the targeting cursor; a pet's spell needs our own cast stopped first.
local function cureMacro(action, unit)
  local target = "@" .. unit
  local line = "/cast [" .. target .. ", help][" .. target .. ", harm] " .. action.spell
  if action.pet then return "/stopcasting\n" .. line end
  return line
end

-- A member's state colour: gone (no unit), out of sight, or in sight. Out of sight also when the level reads below
-- 1, which the client reports for far members it still calls visible.
local function memberState(unit)
  if plain(UnitExists(unit)) == false then return D.STATES.absent end
  local level = plain(UnitLevel(unit)) or 1
  if plain(UnitIsVisible(unit)) == false or level < 1 then return D.STATES.far end
  return D.STATES.normal
end

-- A secure square on `parent` that casts the cure spells on its unit; `movable` squares drag the window along.
local function stopMoving()
  if not frame.ofaeMoving then return end
  frame.ofaeMoving = nil
  frame:StopMovingOrSizing()
  enhancer.SavePosition(frame, "decursePos")
end

local function resetPosition()
  if frame and frame.ofaeMoving then stopMoving() end
  local pos = Q.DEFAULTS.decursePos
  Q.Set("decursePos", { pos[1], pos[2] })
  if frame then
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", pos[1], pos[2])
  end
end

function D.ResetPosition() D.OutOfCombat(resetPosition) end

-- Blizzard supplies the icon and countdown, including when aura values are secret.
local function styleAura(detail, size)
  if detail.icon then
    local edge = math.min(size - 4, size * Q.Get("decurseIconSize") / 100)
    detail.icon:SetSize(edge, edge)
    detail.icon:SetAlpha(Q.Get("decurseIcon") and 1 or 0)
  end
  if detail.time then
    detail.time:SetFont(STANDARD_TEXT_FONT, Q.Get("decurseTimeSize"), "OUTLINE")
    detail.time:SetAlpha(Q.Get("decurseTime") and 1 or 0)
  end
end

function D.NewSquare(parent, unit, movable)
  -- SecureUnitButtonTemplate like Decursive: SecureActionButtonTemplate drops up-clicks while the client casts on
  -- key down (ActionButtonUseKeyDown), so neither the cure nor the target ever ran
  local button = CreateFrame("Button", nil, parent, "SecureUnitButtonTemplate")
  button:RegisterForClicks("AnyUp")
  button.bg = button:CreateTexture(nil, "BACKGROUND")
  button.bg:SetAllPoints()
  -- the Enhancer frames' class-coloured fill inside the edges, so the centre fades apart from the border
  button.fill = button:CreateTexture(nil, "BACKGROUND")
  button.fill:SetPoint("TOPLEFT", 2, -2)
  button.fill:SetPoint("BOTTOMRIGHT", -2, 2)
  button.fill:SetAlpha(0)
  -- the centre shows the member's state; the class colour stays a thin border around it
  button.inner = button:CreateTexture(nil, "BORDER")
  button.inner:SetPoint("TOPLEFT", 2, -2)
  button.inner:SetPoint("BOTTOMRIGHT", -2, 2)
  button.inner:SetColorTexture(unpack(D.STATES.normal))
  -- the Enhancer frames' border: the class colour on four 2 px edges
  button.edges = {}
  for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" },
    { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    -- two corners of one side; the thickness comes from a fixed height (top, bottom) or width (left, right)
    local edge = button:CreateTexture(nil, "BORDER")
    edge:SetPoint(side[1])
    edge:SetPoint(side[2])
    if side[1]:sub(1, 3) == side[2]:sub(1, 3) then edge:SetHeight(2) else edge:SetWidth(2) end
    edge:SetAlpha(0)
    button.edges[#button.edges + 1] = edge
  end
  -- the cooldown of the cure spell last clicked, over the debuff colour
  button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
  button.cooldown:SetPoint("TOPLEFT", 2, -2)
  button.cooldown:SetPoint("BOTTOMRIGHT", -2, 2)
  button.cooldown:SetFrameLevel(button:GetFrameLevel() + #D.TYPES + 2)
  button.cooldown:SetDrawEdge(false)
  button.cooldown:SetSwipeColor(0, 0, 0, 0.75)
  button.cooldown:SetHideCountdownNumbers(false)
  -- the initials sit on their own frame above the debuff colour and the cooldown
  local holder = CreateFrame("Frame", nil, button)
  holder:SetAllPoints()
  holder:SetFrameLevel(button:GetFrameLevel() + #D.TYPES + 3)
  button.label = FLT.NewFS(holder, nil, "OVERLAY", "GameFontHighlightSmall")
  button.label:SetPoint("CENTER")
  button.details = {}
  button.ofaeSize = 20
  button.box = D.NewAuras(button, function(aura, harmful)
    local fill = aura:CreateTexture(nil, "OVERLAY")
    fill:SetPoint("TOPLEFT", 2, -2)
    fill:SetPoint("BOTTOMRIGHT", -2, 2)
    fill:SetColorTexture(1, 1, 1, 1)
    if harmful then
      local detail = {}
      if aura.SetIcon then
        detail.icon = aura:CreateTexture(nil, "OVERLAY", nil, 1)
        detail.icon:SetPoint("CENTER")
        aura:SetIcon(detail.icon)
      end
      if aura.SetDurationText then
        detail.time = FLT.NewFS(aura, nil, "OVERLAY", "GameFontHighlightSmall")
        detail.time:SetPoint("BOTTOM", 0, 1)
        aura:SetDurationText(detail.time)
      end
      styleAura(detail, button.ofaeSize)
      button.details[aura] = detail
    end
    return { fill }
  end, true, unit)
  -- remember which cure spell this click casts: its cooldown then shows on every square
  button:SetScript("PreClick", function(_, mouse)
    local index, shift, ctrl = MOUSE[mouse] or "", IsShiftKeyDown(), IsControlKeyDown()
    local cure = shift ~= ctrl and button.ofaeCures[(shift and "shift-" or "ctrl-") .. index]
    if not cure then cure = button.ofaeCures["*" .. index] end
    if cure and cure ~= "" then D.lastCure = cure end
  end)
  -- Alt + left drag moves the window; alt-type1 has no action, so the click after the drag casts nothing
  button.ofaeMovable = movable and true or false
  if movable then
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function()
      if IsAltKeyDown() and not Q.Get("decurseLocked") and not InCombatLockdown() then
        frame.ofaeMoving = true
        frame:StartMoving()
      end
    end)
    -- the window holds secure buttons, so stopping it is protected in combat: only stop a move we started, and
    -- wait for combat to end when it began mid-drag
    button:SetScript("OnDragStop", function()
      if frame.ofaeMoving then D.OutOfCombat(stopMoving) end
    end)
  end
  button:SetScript("OnEnter", showTooltip)
  button:SetScript("OnLeave", function(self)
    stopTooltip()
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
  end)
  all[#all + 1] = button
  return button
end

local function square(index, unit)
  squares[index] = squares[index] or D.NewSquare(frame, unit, true)
  return squares[index]
end

-- Like Decursive: the centre is dark green, grey while the member is gone and purple while out of sight, faded by
-- the frame opacity; a class-coloured border around it. The debuff colour dims while out of range of the first
-- cure spell. Alpha only on our own regions: the secure button itself stays untouched in combat.
local function paint()
  local first = D.actions[1]
  local idle = (Q.Get("decurseFrameAlpha") or 35) / 100
  local border = Q.Get("decurseBorder") and (Q.Get("decurseBorderAlpha") or 20) / 100 or 0
  local enhanced = Q.Get("decurseEnhancerFrames")
  local edgesOnly = enhanced and Q.Get("decurseEnhancerBorderOnly")
  local seen = (Q.Get("decurseEnhancerAlpha") or 100) / 100
  local filled = edgesOnly and 0 or (Q.Get("decurseEnhancerFillAlpha") or 100) / 100
  local green = Q.Get("decurseGreen") and (Q.Get("decurseGreenAlpha") or 35) / 100 or 0
  local initials = Q.Get("decurseInitials")
  for _, button in ipairs(all) do
    local unit = button.ofaeUnit
    if unit then
      local _, class = UnitClass(unit)
      local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[plain(class) or ""]
      local r, g, b = color and color.r or 0.5, color and color.g or 0.5, color and color.b or 0.5
      button.bg:SetColorTexture(r, g, b, 1)
      button.fill:SetColorTexture(r, g, b, 1)
      local range = first and C_Spell and C_Spell.IsSpellInRange and C_Spell.IsSpellInRange(first.spell, unit)
      local away = plain(range) == false
      for _, edge in ipairs(button.edges) do edge:SetColorTexture(r, g, b, 1) end
      if enhanced then
        -- the Enhancer frames: a class-coloured border, and inside it a class-coloured fill under a dark grey
        -- centre with its own visibility (none with border only); dead or offline members fade too
        away = away or plain(UnitIsDeadOrGhost(unit)) or plain(UnitIsConnected(unit)) == false
        local frameAlpha = (away and 0.3 or 1) * seen
        for _, edge in ipairs(button.edges) do edge:SetAlpha(frameAlpha) end
        button.bg:SetAlpha(0)
        button.fill:SetAlpha(frameAlpha * filled)
        button.inner:SetColorTexture(0.08, 0.08, 0.08, 0.9)
        button.inner:SetAlpha((away and 0.4 or 1) * seen * filled)
      else
        for _, edge in ipairs(button.edges) do edge:SetAlpha(0) end
        button.fill:SetAlpha(0)
        button.bg:SetAlpha(color and border or 0)
        local state = memberState(unit)
        button.inner:SetColorTexture(state[1], state[2], state[3], 1)
        local alpha = state == D.STATES.normal and green or idle -- the green background has its own toggle and visibility
        button.inner:SetAlpha(state[4] * alpha)
      end
      if initials then
        local first, surname = UnitName(unit) -- WoW Forever: the second value is the surname
        first, surname = plain(first), plain(surname)
        if first then button.label:SetText(D.Initials(first .. " " .. (surname or ""))) end
        button.label:Show()
      else
        button.label:Hide()
      end
      button.box:SetAlpha(away and 0.4 or 1)
    end
  end
end

-- The cooldown of the cure spell last clicked, on every square, like Decursive on this client.
function D.OnCooldown()
  local cure = Q.Get("decurseCooldown") and D.lastCure
  local duration = cure and cure.id and C_Spell and C_Spell.GetSpellCooldownDuration
    and C_Spell.GetSpellCooldownDuration(cure.id, true)
  for _, button in ipairs(all) do
    if duration then
      button.cooldown:SetCooldownFromDurationObject(duration, true)
      button.cooldown:Show()
    else
      button.cooldown:Hide()
    end
  end
end

local function create()
  frame = CreateFrame("Frame", "OFAEnhancerDecurse", UIParent)
  local pos = Q.Get("decursePos") or { 0, -150 }
  frame:SetPoint("CENTER", UIParent, "CENTER", pos[1], pos[2])
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:SetScript("OnShow", function()
    if not ticker then ticker = C_Timer.NewTicker(0.5, paint) end
    paint()
  end)
  frame:SetScript("OnHide", function()
    if ticker then ticker:Cancel(); ticker = nil end
  end)
end

-- Places a square per member and gives it the unit and the spell of each mouse button. Out of combat only.
function D.Layout()
  if not (Q.Get("decurse") and #D.actions > 0) then
    if frame then frame:Hide() end
    return
  end
  if not frame then create() end
  local units, size = D.Units(), Q.Get("decurseSize") or 20
  for index, unit in ipairs(units) do
    D.BindSquare(square(index, unit), unit, size, function(button)
      button:SetPoint("TOPLEFT", ((index - 1) % PER_ROW) * (size + GAP), -math.floor((index - 1) / PER_ROW) * (size + GAP))
    end)
  end
  for index = #units + 1, #squares do
    squares[index]:Hide()
    squares[index]:SetAttribute("unit", nil)
    squares[index].ofaeUnit = nil
  end
  frame:SetSize(PER_ROW * (size + GAP) - GAP, math.ceil(#units / PER_ROW) * (size + GAP) - GAP)
  frame:Show()
  paint()
end

-- What a click does on a unit: its macro, then its tooltip text or the cure it casts. Nothing without a spell for it.
local function clickMacro(choice, unit)
  if choice == "target" then return "/target " .. unit, L["Target"] end
  if choice == "focus" then return "/focus " .. unit, L["Focus"] end
  if not Q.Get("decurseClick") then return end
  if choice == "polymorph" then
    return D.polymorph and "/cast [@" .. unit .. ", harm] " .. D.polymorph, D.polymorph
  end
  local action = D.actions[tonumber(choice:match("%d")) or 0]
  if action then return cureMacro(action, unit), nil, action end
end

-- A macro for every click: it casts with or without a debuff, since the client hides debuffs from addons in combat.
local function bindClicks(button, unit)
  button.ofaeClicks, button.ofaeCures = {}, {} -- for the tooltip; the cure of each click ("" = none) for PreClick
  for _, click in ipairs(D.CLICKS) do
    local choice = Q.Get(click.key)
    local macro, text, action = clickMacro(choice, unit)
    -- an empty type stops a modifier click from falling back to the plain left click
    local kind = macro and "macro" or click.prefix ~= "*" and choice ~= "left" and "" or nil
    button:SetAttribute(click.prefix .. "type" .. click.mouse, kind)
    button:SetAttribute(click.prefix .. "macrotext" .. click.mouse, macro or nil)
    if kind then button.ofaeCures[click.prefix .. click.mouse] = action or "" end
    if macro then
      button.ofaeClicks[#button.ofaeClicks + 1] = { label = click.label, text = text, action = action }
    end
  end
  if button.ofaeMovable then button:SetAttribute("alt-type1", "") end -- alt + left is the drag, no action
end

-- Gives a square its size, place (place(button) anchors it), unit and the spell of each mouse button, then shows
-- it. Out of combat only.
function D.BindSquare(button, unit, size, place)
  button:SetSize(size, size)
  button.ofaeSize = size
  for _, detail in pairs(button.details) do styleAura(detail, size) end
  button.label:SetFont(STANDARD_TEXT_FONT, math.max(7, math.floor(size * 0.45)), "OUTLINE")
  button:ClearAllPoints()
  place(button)
  button:SetAttribute("unit", unit)
  button.ofaeUnit = unit
  -- the aura container shows only the debuffs of the unit it is bound to
  if button.box.unit ~= unit then button.box:SetUnit(unit) end
  button.box.unit = unit
  bindClicks(button, unit)
  button:Show()
end

local function refreshClicks()
  for _, button in ipairs(all) do
    if button.ofaeUnit then bindClicks(button, button.ofaeUnit) end
  end
end
local function refreshDetails()
  for _, button in ipairs(all) do
    for _, detail in pairs(button.details) do styleAura(detail, button.ofaeSize) end
  end
end
Q.On("decurseClick", function() D.OutOfCombat(refreshClicks) end)
local function reassign()
  D.AssignButtons()
  refreshClicks()
end
for _, click in ipairs(D.CLICKS) do Q.On(click.key, function() D.OutOfCombat(reassign) end) end
for _, key in ipairs({ "decurseIcon", "decurseIconSize", "decurseTime", "decurseTimeSize" }) do
  Q.On(key, function() D.OutOfCombat(refreshDetails) end)
end

D.PaintSquares = paint
-- For the ticker of DecurseFrames.lua: while the window is open its own ticker already paints every square.
function D.PaintUnlessOpen() if not ticker then paint() end end

Q.On("decurse", function() D.OutOfCombat(D.Layout) end)
Q.On("decursePets", function() D.OutOfCombat(D.Layout) end)
Q.On("decurseInitials", paint)
Q.On("decurseFrameAlpha", function()
  D.PaintCurves()
  paint()
end)
Q.On("decurseBorder", paint)
Q.On("decurseEnhancerFrames", paint)
Q.On("decurseEnhancerAlpha", paint)
Q.On("decurseEnhancerBorderOnly", paint)
Q.On("decurseEnhancerFillAlpha", paint)
Q.On("decurseGreen", paint)
Q.On("decurseGreenAlpha", paint)
Q.On("decurseBorderAlpha", paint)
Q.On("decurseCooldown", D.OnCooldown)
Q.On("decurseSize", function() D.OutOfCombat(D.Layout) end)

-- /ofae decursedebug: what each square's aura container shows, next to Decursive's for the same unit when it is
-- loaded. Tells "no debuff found" (no aura button shown) from "found but not drawn" (shown, yet hidden or faded).
local function describe(box)
  if not box then return "-" end
  local parts = {}
  for _, child in ipairs({ box:GetChildren() }) do
    local ok, text = pcall(function()
      return ("%s%s L%d a%.2f %dx%d"):format(child:IsShown() and "shown" or "hidden", child:IsVisible() and "" or "(invisible)",
        child:GetFrameLevel(), child:GetEffectiveAlpha(), child:GetWidth(), child:GetHeight())
    end)
    parts[#parts + 1] = ok and text or "closed"
  end
  return ("%s L%d, %d aura buttons: %s"):format(box:IsVisible() and "visible" or "invisible", box:GetFrameLevel(),
    #parts, #parts > 0 and table.concat(parts, "; ") or "none")
end

SLASH_ONEFORALL_ENHANCER_DECURSEDEBUG1 = "/ofadecursedebug"
SlashCmdList.ONEFORALL_ENHANCER_DECURSEDEBUG = function()
  local spells = {}
  for _, action in ipairs(D.actions) do spells[#spells + 1] = (action.button or "-") .. "=" .. action.spell end
  print(("Decurse: spells %s, window %s"):format(#spells > 0 and table.concat(spells, ", ") or "none",
    frame and frame:IsVisible() and "visible" or "hidden"))
  local decursive = DecursiveRootTable and DecursiveRootTable.Dcr and DecursiveRootTable.Dcr.MicroUnitF
  for index, button in ipairs(squares) do
    local unit = button.ofaeUnit
    if unit then
      print(("%d %s: ours %s"):format(index, unit, describe(button.box)))
      local theirs = decursive and decursive.UnitToMUF and decursive.UnitToMUF[unit]
      if theirs then print(("   Decursive %s"):format(describe(theirs.auraContainer))) end
    end
  end
end

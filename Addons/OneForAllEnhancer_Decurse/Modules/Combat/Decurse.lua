local _, enhancer = ...
local FLT = enhancer.OneForAll
local STYLE = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
if not (FLT and FLT.QoL and FLT.SafeCall and C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor and STYLE
  and Enum.LuaCurveType) then return end
local Q = FLT.QoL
local function N(s) return s end

-- Decurse: which group member carries a debuff you can remove, and one click to cast the right spell on them.
-- Blizzard's AuraContainer paints the squares even when combat restrictions hide debuff names.
local D = {}
enhancer.Decurse = D

D.TYPES = { "Magic", "Curse", "Poison", "Disease" } -- earlier types get the first mouse buttons and draw on top
D.BUTTONS = { "1", "2", "3" } -- left, right, middle click
-- The clicks a player can assign; the plain buttons come first, in the order of D.BUTTONS. "*" is any modifier
-- without an entry of its own.
D.CLICKS = {
  { key = "decurseClickLeft", label = N"Left click", prefix = "*", mouse = "1" },
  { key = "decurseClickRight", label = N"Right click", prefix = "*", mouse = "2" },
  { key = "decurseClickMiddle", label = N"Middle click", prefix = "*", mouse = "3" },
  { key = "decurseClickShift", label = N"Shift-click", prefix = "shift-", mouse = "1" },
  { key = "decurseClickCtrl", label = N"Ctrl-click", prefix = "ctrl-", mouse = "1" },
}
-- Decursive's defaults: a colour per mouse button, and the colours of a square without a debuff (r, g, b, alpha).
local buttonColors = { "decurseLeftColor", "decurseRightColor", "decurseMiddleColor" }
D.STATES = { normal = { 0, 0.3, 0.1, 0.9 }, absent = { 0.4, 0.4, 0.4, 0.9 }, far = { 0.4, 0.1, 0.4, 0.85 },
  stealth = { 0.4, 0.6, 0.4, 1 } }
-- Stealth buffs every rank of them: Prowl, Stealth, Shadowmeld, Lesser Invisibility (pet spell and potion).
local STEALTH = { 5215, 6783, 9913, 1784, 1785, 1786, 1787, 20580, 58984, 7870, 3680 }
local CURVE_INDEX = { Magic = 1, Curse = 2, Disease = 3, Poison = 4 } -- the client's numbers for dispel types
-- Best spell first; every rank's ID that may be the known one, and the types it removes.
local SPELLS = {
  { ids = { 4987 }, types = { "Magic", "Poison", "Disease" } }, -- Cleanse
  { ids = { 1152 }, types = { "Poison", "Disease" } }, -- Purify
  { ids = { 527, 988 }, types = { "Magic" } }, -- Dispel Magic
  { ids = { 552 }, types = { "Disease" } }, -- Abolish Disease
  { ids = { 528 }, types = { "Disease" } }, -- Cure Disease (priest)
  { ids = { 2870 }, types = { "Disease" } }, -- Cure Disease (shaman)
  { ids = { 2893 }, types = { "Poison" } }, -- Abolish Poison
  { ids = { 526 }, types = { "Poison" } }, -- Cure Poison (shaman)
  { ids = { 8946 }, types = { "Poison" } }, -- Cure Poison (druid)
  { ids = { 412113 }, types = { "Magic", "Curse" } }, -- Remove Greater Curse (mage rune)
  { ids = { 475 }, types = { "Curse" } }, -- Remove Lesser Curse
  { ids = { 2782 }, types = { "Curse" } }, -- Remove Curse
  { ids = { 19505, 19731, 19734, 19736 }, types = { "Magic" }, pet = true }, -- Devour Magic (felhunter)
}
local POLYMORPH = { 118, 12824, 12825, 12826 } -- every rank: for a mind-controlled member

D.actions, D.curable = {}, {} -- actions[i] = { button, spell, types, pet }, button = nil without a plain click; curable[type] = spell name
local boxes = {}
-- step curves: every dispel type index keeps its own colour, no blending between them
local function stepCurve()
  local result = C_CurveUtil.CreateColorCurve()
  result:SetType(Enum.LuaCurveType.Step)
  return result
end
local curve = stepCurve()
local TEXTURE = { showIcon = false, showWhenHarmful = true, showWhenHelpful = false, showWithoutDispelType = false,
  style = STYLE.PreserveAsset, customDispelColorCurve = curve }
-- a stealth buff has no dispel type, so only the base point (index 0) of its curve ever colours it
local hiddenCurve = stepCurve()
local STEALTH_TEXTURE = { showIcon = false, showWhenHarmful = false, showWhenHelpful = true,
  showWithoutDispelType = true, style = STYLE.PreserveAsset, customDispelColorCurve = hiddenCurve }

function D.Secret(value) return issecretvalue and issecretvalue(value) or false end

-- Cures that tick: while one is on a member, its square leaves that type out (the debuff goes on its own).
-- Auras are secret in combat, so the combat log says when they start and end; the duration ends a missed removal.
local ABOLISH = { [552] = { "Disease", 20 }, [2893] = { "Poison", 8 } } -- Abolish Disease, Abolish Poison
local abolished = {} -- guid -> { [type] = expiry time }

local function ticking(box, kind)
  local guid = box.unit and UnitGUID and UnitGUID(box.unit)
  if not D.Secret(guid) and guid then box.guid = guid end -- remembered: the GUID may turn secret in combat
  local ends = Q.Get("decurseAbolish") and abolished[box.guid or ""]
  return ends and ends[kind] and ends[kind] > GetTime() or false
end

local function known(id, pet)
  if IsPlayerSpell and IsPlayerSpell(id) then return true end
  return IsSpellKnown and IsSpellKnown(id, pet) or false
end
local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  return GetSpellInfo and (GetSpellInfo(id))
end

local function highlighted(box, kind)
  return D.curable[kind] and Q.Get("decurseHighlight" .. kind) and not ticking(box, kind)
end

local function ids(key)
  local list, rank = {}, 0
  for number in (Q.Get(key) or ""):gmatch("%d+") do
    local id = tonumber(number)
    if id > 0 and id < 2147483648 and not list[id] then
      rank = rank+1
      list[id] = rank
    end
  end
  return list
end
local priority, ignored = {}, {}
local function rules()
  priority, ignored = {}, {}
  if not Q.Get("decurseRules") then return end
  priority = ids("decursePriority")
  for id in pairs(ids("decurseIgnore")) do ignored[id] = true end
end
-- Native slots still work when the client hides names from the tooltip.
function D.TooltipDebuffs(box)
  local read = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  local restricted = C_Secrets and C_Secrets.ShouldAurasBeSecret
  local hidden = restricted and restricted()
  if not read or D.Secret(hidden) or hidden then return end
  local names, winner, best, others = {}, nil, math.huge, {}
  for _, kind in ipairs(D.TYPES) do
    if highlighted(box, kind) then names[kind] = {} end
  end
  for i = 1, 40 do
    local aura = read(box.unit, i, "HARMFUL")
    if D.Secret(aura) or not aura then break end
    local list = not D.Secret(aura.dispelName) and names[aura.dispelName]
    local id = not D.Secret(aura.spellId) and aura.spellId
    if list and not ignored[id] and not D.Secret(aura.name) and aura.name then
      list[#list + 1] = aura.name
      if id then
        others[id] = true
        if priority[id] and priority[id] < best then best, winner = priority[id], aura end
      end
    end
  end
  if winner then others[winner.spellId] = nil end
  return names, winner, others
end

local function filter(box)
  local excluded = ignored
  if box.unit and next(priority) then
    local _, winner, others = D.TooltipDebuffs(box)
    if winner then
      for id in pairs(ignored) do others[id] = true end
      excluded = others
    end
  end
  for _, kind in ipairs(D.TYPES) do
    local show = highlighted(box, kind)
    box:SetAuraSlotCandidateFilters("OFAE_" .. kind, { includeDispelTypes = show and { [kind] = true } or {}, excludeSpellIDs = next(excluded) and excluded or nil })
  end
  if box.stealth then
    local ids = {}
    if Q.Get("decurseStealth") then for _, id in ipairs(STEALTH) do ids[id] = true end end
    box:SetAuraSlotCandidateFilters("OFAE_Stealth", { includeSpellIDs = ids })
  end
end

-- Debuff colours by mouse button (Decursive) or by type; stealth in pale green, faded like an idle square.
local function paintCurves()
  local byButton = Q.Get("decurseColorByButton")
  curve:ClearPoints()
  curve:AddPoint(0, CreateColor(0, 0, 0, 0))
  for kind, index in pairs(CURVE_INDEX) do
    local c = Q.Get("decurse" .. kind .. "Color")
    if byButton then
      for _, action in ipairs(D.actions) do
        for _, other in ipairs(action.types) do if other == kind and action.button then c = Q.Get(buttonColors[tonumber(action.button)]) end end
      end
    end
    curve:AddPoint(index, D.curable[kind] and CreateColor(c[1], c[2], c[3], 1) or CreateColor(0, 0, 0, 0))
  end
  local s = D.STATES.stealth
  hiddenCurve:ClearPoints()
  hiddenCurve:AddPoint(0, CreateColor(s[1], s[2], s[3], s[4] * (Q.Get("decurseFrameAlpha") or 35) / 100 * 0.87))
end

-- The plain mouse button that casts each cure, which also gives the cure its colour.
function D.AssignButtons()
  for i, action in ipairs(D.actions) do
    action.button = nil
    for index = #D.BUTTONS, 1, -1 do
      if Q.Get(D.CLICKS[index].key) == "cure" .. i then action.button = D.BUTTONS[index] end
    end
  end
  paintCurves()
end

-- The spells the player knows now: each type its best spell, the spells numbered in type order for the clicks.
function D.Scan()
  local curable, actions, pets, ids = {}, {}, {}, {}
  for _, spell in ipairs(SPELLS) do
    for _, id in ipairs(spell.ids) do
      local name = known(id, spell.pet) and spellName(id)
      if name then
        pets[name], ids[name] = spell.pet, id
        for _, kind in ipairs(spell.types) do curable[kind] = curable[kind] or name end
        break
      end
    end
  end
  for _, kind in ipairs(D.TYPES) do
    local name, action = curable[kind], nil
    for _, other in ipairs(actions) do if other.spell == name then action = other end end
    if name and not action and #actions < #D.BUTTONS then
      action = { spell = name, types = {}, pet = pets[name], id = ids[name] }
      actions[#actions + 1] = action
    end
    if action then action.types[#action.types + 1] = kind else curable[kind] = nil end
  end
  D.curable, D.actions = curable, actions
  D.polymorph = nil
  for _, id in ipairs(POLYMORPH) do if known(id) then D.polymorph = spellName(id) end end
  D.AssignButtons()
  for _, box in ipairs(boxes) do filter(box) end
  if D.Layout then D.OutOfCombat(D.Layout) end
  if D.RefreshFrames then D.RefreshFrames() end
end

-- Draws the removable debuffs of a unit over `parent`, one native slot per type, the first type on top; with
-- `stealth`, a stealth buff under them. decorate(auraButton, harmful) returns the textures the client colours. It runs
-- inside Blizzard's setup, because the aura buttons are closed to addons once auras turn secret.
function D.NewAuras(parent, decorate, stealth, unit)
  local box = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
  box:SetAllPoints(parent)
  local function slot(key, kind, level, texture)
    box:AddAuraSlot(key, kind, {
      sortMethod = 0, sortDirection = 0, candidateFilters = { includeDispelTypes = {} },
      initializeFrame = function(button)
        button:EnableMouse(false)
        button:ClearAllPoints()
        button:SetAllPoints(box)
        button:SetFrameLevel(parent:GetFrameLevel() + level)
        button:ClearDispelTypeTextures()
        for _, region in ipairs(decorate(button, kind == "HARMFUL")) do button:AddDispelTypeTexture(region, texture) end
      end,
    })
  end
  if stealth then slot("OFAE_Stealth", "HELPFUL", 1, STEALTH_TEXTURE) end
  for index = #D.TYPES, 1, -1 do
    slot("OFAE_" .. D.TYPES[index], "HARMFUL", #D.TYPES - index + 2, TEXTURE)
  end
  box.stealth = stealth
  boxes[#boxes + 1] = box
  box.unit = unit
  filter(box)
  -- bind the unit before the container turns on, so its first update already reads the right unit
  if unit then box:SetUnit(unit) end
  box:SetShown(true)
  box:SetEnabled(true)
  return box
end

-- Unit tokens of the group: the player and party, or the raid sorted by subgroup.
function D.Units()
  local units = {}
  if IsInRaid and IsInRaid() then
    local order = {}
    for index = 1, GetNumGroupMembers() do
      local _, _, group = GetRaidRosterInfo(index)
      order[#order + 1] = { index = index, group = group or 9 }
    end
    table.sort(order, function(a, b)
      if a.group ~= b.group then return a.group < b.group end
      return a.index < b.index
    end)
    for _, member in ipairs(order) do units[#units + 1] = "raid" .. member.index end
  else
    units[1] = "player"
    for index = 1, GetNumSubgroupMembers and GetNumSubgroupMembers() or 0 do units[#units + 1] = "party" .. index end
  end
  if Q.Get("decursePets") then
    -- Raid slots already include our own pet. Keep every player's square in place.
    for i = 1, #units do
      local owner = units[i]
      local pet = owner == "player" and "pet" or owner:gsub("(%d+)$", "pet%1")
      if UnitExists(pet) then units[#units + 1] = pet end
    end
  end
  return units
end

local function refilter() for _, box in ipairs(boxes) do filter(box) end end

local function combatLog()
  if #boxes == 0 then return end -- no squares (switched off): skips unpacking every combat log event
  local _, subevent, _, _, _, _, _, guid, _, _, _, spell = CombatLogGetCurrentEventInfo()
  if D.Secret(subevent) or D.Secret(guid) or D.Secret(spell) or not guid then return end
  local abolish = ABOLISH[spell]
  if not abolish then return end
  local kind, seconds = abolish[1], abolish[2]
  if subevent == "SPELL_AURA_APPLIED" or subevent == "SPELL_AURA_REFRESH" then
    abolished[guid] = abolished[guid] or {}
    abolished[guid][kind] = GetTime() + seconds
    C_Timer.After(seconds, refilter)
  elseif subevent == "SPELL_AURA_REMOVED" then
    if abolished[guid] then abolished[guid][kind] = nil end
  else
    return
  end
  refilter()
end

-- Secure buttons change only out of combat: runs fn now, or once when combat ends.
local waiting = {}
function D.OutOfCombat(fn)
  if InCombatLockdown() then waiting[fn] = true else fn() end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_LOGIN", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "UNIT_PET", "GROUP_ROSTER_UPDATE",
  "PLAYER_REGEN_ENABLED", "SPELL_UPDATE_COOLDOWN" }) do
  pcall(events.RegisterEvent, events, event)
end
if CombatLogGetCurrentEventInfo then pcall(events.RegisterEvent, events, "COMBAT_LOG_EVENT_UNFILTERED") end
local function applyRules()
  rules()
  if next(priority) then events:RegisterEvent("UNIT_AURA") else events:UnregisterEvent("UNIT_AURA") end
  refilter()
end
for _, key in ipairs({"decurseRules","decursePriority","decurseIgnore"}) do
  Q.On(key, function() D.OutOfCombat(applyRules) end)
end
events:SetScript("OnEvent", function(_, event, unit)
  if event == "UNIT_AURA" then
    for _, box in ipairs(boxes) do if box.unit == unit then filter(box) end end
    return
  end
  if event == "PLAYER_LOGIN" and Q.Get("decurseRules") then applyRules() end
  if event == "COMBAT_LOG_EVENT_UNFILTERED" then
    combatLog()
  elseif event == "SPELL_UPDATE_COOLDOWN" then
    if D.OnCooldown then D.OnCooldown() end
  elseif event == "PLAYER_REGEN_ENABLED" then
    local queue = waiting
    waiting = {}
    for fn in pairs(queue) do FLT.SafeCall("Decurse", fn) end
  elseif event == "UNIT_PET" and unit ~= "player" then
    if D.Layout and Q.Get("decursePets") and unit and (unit:match("^party%d+$") or unit:match("^raid%d+$")) then
      D.OutOfCombat(D.Layout)
    end
  elseif event == "GROUP_ROSTER_UPDATE" then
    if D.Layout then D.OutOfCombat(D.Layout) end
    if D.RefreshFrames then D.RefreshFrames() end
  else
    FLT.SafeCall("Decurse", D.Scan)
  end
end)

Q.On("decurseColorByButton", paintCurves)
for _, key in ipairs(buttonColors) do Q.On(key, paintCurves) end
for _, kind in ipairs(D.TYPES) do
  Q.On("decurse" .. kind .. "Color", paintCurves)
  Q.On("decurseHighlight" .. kind, refilter)
end
Q.On("decurseStealth", refilter)
Q.On("decurseAbolish", refilter)
D.PaintCurves = paintCurves -- the view also repaints it when the frame opacity changes (one Q.On per key)

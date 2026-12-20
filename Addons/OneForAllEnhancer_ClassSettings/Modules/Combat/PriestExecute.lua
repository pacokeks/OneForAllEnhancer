local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CreateFrame) then return end
local Q = FLT.QoL
local Priest = {}
enhancer.Priest = Priest

-- Forever spell IDs and unmodified minimum hits, highest rank first.
local ranks = { {1309636,447}, {1309635,402}, {1309633,368}, {1309595,294} }
local function readable(v)
  return not (issecretvalue and issecretvalue(v))
end

local function rank()
  local known = C_SpellBook and C_SpellBook.IsSpellKnown or IsPlayerSpell or IsSpellKnown
  if not known then return end
  for _, r in ipairs(ranks) do
    local learned = known(r[1])
    if readable(learned) and learned then return r[1], r[2] end
  end
end

function Priest.Minimum(id, base)
  local description = C_Spell and C_Spell.GetSpellDescription or GetSpellDescription
  local text = description and description(id)
  if readable(text) and type(text) == "string" then
    -- Match a damage range, ignoring color escapes and unrelated single numbers.
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\194\160", ""):gsub("\226\128\175", "")
    text = text:gsub("(%d)[.,](%d%d%d)", "%1%2")
    local previous
    for number in text:gmatch("%d+") do
      local value = tonumber(number)
      if previous and previous >= base * 0.5 and previous <= base * 4
          and value >= previous and value <= previous * 1.25 then return previous end
      previous = value
    end
  end
  local power = GetSpellBonusDamage and GetSpellBonusDamage(6)
  return base + (readable(power) and tonumber(power) or 0) * 0.429
end

function Priest.Limits(minimum, form)
  local hit = minimum * (1 - Q.Get("priestMargin") / 100)
  if Q.Get("priestWeaving") then hit = hit * 1.1 end
  return math.floor(hit), math.floor(hit * (form and 2 or 1.5))
end

local function inForm()
  local id = GetShapeshiftFormID and GetShapeshiftFormID()
  if readable(id) and id then return id == 28 end
  if GetShapeshiftForm and GetShapeshiftFormInfo then
    local index = GetShapeshiftForm()
    if readable(index) and index and index > 0 then
      local _, _, _, spell = GetShapeshiftFormInfo(index)
      return readable(spell) and spell == 15473
    end
  end
  return false
end

local events = CreateFrame("Frame")
local active, state
local revision = 0
local function update()
  state = nil
  if active then
    local id, base = rank()
    local form = inForm()
    local _, instance = IsInInstance()
    if id and (not Q.Get("priestForm") or form)
        and (not Q.Get("priestCombat") or UnitAffectingCombat("player"))
        and not (Q.Get("priestInstances") and (instance == "party" or instance == "raid")) then
      local hit, crit = Priest.Limits(Priest.Minimum(id, base), form)
      state = { id = id, hit = hit, crit = crit, revision = revision }
      if C_Spell and C_Spell.GetSpellCooldownDuration then
        local duration = C_Spell.GetSpellCooldownDuration(id, true)
        if readable(duration) then state.duration = duration end
      end
    end
  end
  Priest.DrawAll(state)
end

local function configure()
  revision = revision + 1
  local enabled = Q.Get("priestExecute")
  if not enabled and Priest.Close then Priest.Close() end
  local _, class = UnitClass("player")
  active = enabled and class == "PRIEST" and (Q.Get("priestPlates") or Q.Get("priestTarget"))
  events:UnregisterAllEvents()
  if active then
    for _, name in ipairs({ "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "SPELL_TEXT_UPDATE",
        "SPELL_UPDATE_COOLDOWN", "PLAYER_EQUIPMENT_CHANGED", "UPDATE_SHAPESHIFT_FORM",
        "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED",
        "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_HEALTH", "UNIT_MAXHEALTH" }) do
      events:RegisterEvent(name)
    end
    events:RegisterUnitEvent("UNIT_AURA", "player")
  end
  update()
end

events:SetScript("OnEvent", function(_, event, unit)
  if event == "PLAYER_LOGIN" then configure()
  elseif event == "NAME_PLATE_UNIT_REMOVED" then Priest.Remove(unit)
  elseif event == "NAME_PLATE_UNIT_ADDED" then
    Priest.Draw(unit, state)
    -- Other plate addons may build their bar later in this event.
    C_Timer.After(0, function() if active then Priest.Draw(unit, state) end end)
  elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
    if unit == "target" or unit:match("^nameplate%d+$") then Priest.Draw(unit, state) end
  elseif event == "PLAYER_TARGET_CHANGED" then Priest.Draw("target", state)
  else update() end
end)
events:RegisterEvent("PLAYER_LOGIN")

function Priest.Set(key, value)
  Q.Set(key, value)
  -- The QoL store defers notifications in combat. These overlays are purely visual.
  if InCombatLockdown and InCombatLockdown() then
    configure()
    if Priest.RefreshWindow then Priest.RefreshWindow() end
  end
end

for key in pairs(Q.DEFAULTS) do
  if key:match("^priest") then
    local reconfigure = key == "priestExecute" or key == "priestPlates" or key == "priestTarget"
    Q.On(key, function()
      if reconfigure then configure()
      elseif active then revision = revision + 1; update() end
      if Priest.RefreshWindow then Priest.RefreshWindow() end
    end)
  end
end

SLASH_ONEFORALL_ENHANCER_PRIEST1 = "/ofapriest"
SlashCmdList.ONEFORALL_ENHANCER_PRIEST = function()
  if Q.Get("priestExecute") and Priest.Toggle then Priest.Toggle() end
end

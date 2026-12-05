-- Native implementation inspired by ShieldBoard 1.0.20 (Billie Jeanne) and nanShield.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local Q = FLT.QoL
local SB = {}
enhancer.ShieldBoard = SB
local function N(s) return s end -- marks a text that is translated where it is shown

SB.options = {
  { N"Display",
    { "minShield", N"Ignore shields smaller than", 40, 0, 1000 },
    { "flashHit", N"Flash when a hit is absorbed", true },
    { "warnLow", N"Low shield warning", true },
    { "showNumber", N"Show absorb amount", true },
    { "showTime", N"Show time left", true },
    { "redSeconds", N"Red countdown in the last 5 seconds", false },
    { "numFont", N"Number font", "Forced Square" },
    { "numSize", N"Number size", 20, 8, 48 },
    { "numX", N"Number horizontal offset", 0, -300, 300 },
    { "numY", N"Number vertical offset", 0, -300, 300 },
  },
  { N"Arc geometry",
    { "mainScale", N"Main arc size (%)", 50, 25, 150, 5 },
    { "curveAngle", N"Curve", 15, 1, 360 },
    { "rotationOffset", N"Rotation", 0, -180, 180 },
    { "segmentCount", N"Segments", 20, 3, 100 },
    { "direction", N"Clockwise", false },
    { "mainX", N"Main arc horizontal offset", -25, -300, 300 },
    { "mainY", N"Main arc vertical offset", -50, -300, 300 },
  },
  { N"Class settings",
    { "wsTimer", N"Weakened Soul timer", true },
    { "showIF", N"Show Inner Fire arc", true },
    { "ifCombatOnly", N"Inner Fire arc only in combat", false },
    { "ifShowCharges", N"Show Inner Fire charges", false },
    { "ifChargesSize", N"Inner Fire charge text size", 20, 8, 48 },
    { "ifShowTime", N"Show Inner Fire time in the last 60 seconds", false },
    { "ifWarn", N"Inner Fire low warning", true },
    { "ifWarnAt", N"Warn at Inner Fire charges", 5, 1, 20 },
    { "flashIF", N"Flash on Inner Fire charge loss", true },
    { "ifUnlock", N"Unlock secondary arc for dragging", false },
    { "ifScale", N"Secondary arc size (%)", 100, 25, 150, 5 },
  },
  { N"Diagnostics",
    { "ifDebug", N"Print Inner Fire combat events", false },
    { "debugEnabled", N"Print ShieldBoard state changes", false },
    { "fixRemoveAura", N"Rescan after aura removal", false },
  },
}

SB.colors = {
  { "shield", N"Shield", { 0.95, 0.89, 0.56 }, { 1, 1, 0.85 } },
  { "ice", N"Ice Barrier", { 0.10, 0.28, 0.75 }, { 0.55, 0.85, 1 } },
  { "fire", N"Fire Ward", { 1, 0.55, 0.10 }, { 1, 0.85, 0.30 } },
  { "frost", N"Frost Ward", { 0.55, 0.85, 1 }, { 0.85, 0.95, 1 } },
  { "mana", N"Mana Shield", { 0.18, 0.48, 0.95 }, { 0.55, 0.80, 1 } },
  { "if", N"Inner Fire", { 1, 0.45, 0 }, { 1, 0.80, 0.20 } },
}
SB.alerts = {
  { "sndGone", N"Shield gone", 1 }, { "sndLow", N"Shield low", 2 },
  { "sndIF", N"Inner Fire low", 3 }, { "sndWS", N"Weakened Soul over", 4 },
}
SB.sounds = {
  { N"Alarm clock (high)", 12889, "ALARM_CLOCK_WARNING_3" },
  { N"Alarm clock (low)", 12867, "ALARM_CLOCK_WARNING_2" },
  { N"Raid warning", 8959, "RAID_WARNING" }, { N"Ready check", 8960, "READY_CHECK" },
  { N"Level up", 888, "LEVEL_UP" }, { N"Whisper", 3081, "TELL_MESSAGE" },
  { N"Map ping", 3175, "MAP_PING" }, { N"PvP queue", 8459, "PVP_THROUGH_QUEUE" },
  { N"Water Drop", 12867 }, { N"Robot Blip", 12867 }, { N"Temple Bell", 12889 },
  { N"Bike Horn", 8959 }, { N"Air Horn", 8959 }, { N"Warning Siren", 8959 },
  { N"Group invite", 880, "IG_PLAYER_INVITE" }, { N"Battle.net toast", 18019, "UI_BNET_TOAST" },
  { N"Spellbook", 829, "IG_SPELLBOOK_OPEN" }, { N"Auction house", 5274, "AUCTION_WINDOW_OPEN" },
  { N"Coins", 120, "LOOT_WINDOW_COIN_SOUND" }, { N"Quest abandoned", 846, "IG_QUEST_LOG_ABANDON_QUEST" },
  { N"Custom" },
}

local ranges = {}
local function default(key, value) Q.DEFAULTS["sb_" .. key] = value end
function SB.Get(key)
  local name = "sb_" .. key
  local value, fallback = Q.Get(name), Q.DEFAULTS[name]
  if type(value) ~= type(fallback) then return fallback end
  if type(value) == "table" then
    for i = 1, #fallback do
      local part = value[i]
      if type(part) ~= "number" or part ~= part or math.abs(part) == math.huge
        or (key ~= "secondaryPosition" and (part < 0 or part > 1)) then return fallback end
    end
  elseif ranges[key] then
    local option = ranges[key]
    if value ~= value then return fallback end
    return math.floor(math.max(option[4], math.min(option[5], value)) + 0.5)
  end
  return value
end
local get = SB.Get
Q.DEFAULTS.shieldBoard = false
default("ownColor", false)
default("secondaryPosition", { 0, 0 })
default("innerMax", 20)
for _, group in ipairs(SB.options) do
  for i = 2, #group do
    local option = group[i]
    default(option[1], option[3])
    if option[4] then ranges[option[1]] = option end
  end
end
ranges.innerMax = { [4] = 20, [5] = 100 }
for _, color in ipairs(SB.colors) do
  local key = color[1]
  default(key .. "Color", color[3])
  default(key .. "Grad", false)
  default(key .. "GradColor", color[4])
end
for _, alert in ipairs(SB.alerts) do
  default(alert[1], false)
  default(alert[1] .. "Sound", alert[3])
  ranges[alert[1] .. "Sound"] = { [4] = 1, [5] = #SB.sounds }
  default(alert[1] .. "Custom", "")
end

function SB.Media(kind, name)
  local media = LibStub and LibStub("LibSharedMedia-3.0", true)
  return media and media:Fetch(kind, name, true)
end

local function play(api, value)
  if api and value then
    local ok, played = pcall(api, value, "Master")
    return ok and played
  end
end

function SB.Preview(key)
  local index = get(key .. "Sound")
  local sound = SB.sounds[index]
  if index == #SB.sounds then
    local custom = get(key .. "Custom"):match("^%s*(.-)%s*$")
    if custom ~= "" and (play(PlaySoundFile, SB.Media("sound", custom))
      or play(PlaySound, tonumber(custom))
      or ((custom:find("[/\\]") or custom:find("%.%a+$")) and play(PlaySoundFile, custom))) then return end
    sound = SB.sounds[Q.DEFAULTS["sb_" .. key .. "Sound"]]
  elseif index and index >= 9 and index <= 14 and sound
    and play(PlaySoundFile, SB.Media("sound", sound[1])) then
    return
  end
  if sound then
    local kit = sound[3] and SOUNDKIT and SOUNDKIT[sound[3]]
    if not play(PlaySound, kit) and sound[2] ~= kit then play(PlaySound, sound[2]) end
  end
end

local function alert(key)
  if get(key) then SB.Preview(key) end
end

local spells = {}
local function ranks(kind, duration, school, ids, amounts)
  for i, id in ipairs(ids) do
    spells[id] = { kind = kind, duration = duration, school = school, capacity = amounts and amounts[i] }
  end
end
ranks("pws", 30, nil, { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901, 27607, 20706 },
  { 44, 88, 158, 234, 301, 381, 484, 605, 763, 942, 942, 500 })
ranks("ice", 60, nil, { 11426, 13031, 13032, 13033 }, { 438, 549, 678, 818 })
ranks("fire", 30, 4, { 543, 8457, 8458, 10223, 10225, 15041, 412214, 412218, 412230, 412231, 412232 },
  { 166, 290, 470, 675, 920, 120, 331, 581, 941, 1351, 1841 })
ranks("frost", 30, 16, { 6143, 8461, 8462, 10177, 28609, 15044, 412202, 412205, 412207, 412209, 412210 },
  { 165, 290, 470, 675, 920, 120, 331, 581, 941, 1351, 1841 })
ranks("mana", 60, 1, { 1463, 8494, 8495, 10191, 10192, 10193, 17740, 17741, 412116, 412118,
  412120, 412121, 412122, 412123 }, { 120, 210, 300, 390, 480, 570, 120, 120, 241, 421, 601, 781, 961, 1141 })
ranks("shadow", 30, 32, { 6229, 11739, 11740, 28610 }, { 290, 470, 675, 920 })
ranks("sacrifice", 30, nil, { 7812, 19438, 19440, 19441, 19442, 19443 }, { 305, 510, 770, 1095, 1470, 1905 })
ranks("if", 600, nil, { 588, 7128, 602, 1006, 10951, 10952 })
-- Other absorb auras whose remaining amount can be read from aura points.
for _, id in ipairs({
  7848, 25750, 25747, 25746, 23991, 11657, 7447, 8373, 7423, 3288, 21956,
  7245, 16892, 7246, 7247, 7248, 7249, 17545, 27536, 408916, 29432, 17543, 18942,
  7230, 12561, 7231, 7232, 7233, 16894, 7234, 27533, 4057, 17546, 7250, 7251,
  7252, 7253, 7254, 16893, 27538, 17544, 7240, 7236, 7241, 7238, 7237, 7239,
  16895, 27534, 4077, 435206, 17548, 7235, 16891, 7243, 7244, 27535, 17549, 27540,
  10618, 20620, 23506, 11445, 16431, 27688, 413548, 370391, 435168, 13234, 9800,
  17252, 459161, 11835, 11974, 22187, 17139, 11647, 20697, 437930, 453593, 436373,
  12040, 22417, 450654, 27759, 29506, 1234, 10368, 440329, 28810, 431624, 27779,
  425225, 26470, 428895, 17729, 17730, 128, 13744, 410144, 412018, 458857, 470279,
  474116, 1213232, 1213375, 1213761, 1215509, 1215510, 1215511, 1215512, 1215513,
  1215514, 1220538, 1249073, 1277463, 1277464, 1277465, 1277466, 1277467,
  1291097, 1293733, 1302362, 1310927, 1311015, 1314412, 1316048,
}) do
  spells[id] = { kind = "other", duration = 30 }
end

local function secret(value) return issecretvalue and issecretvalue(value) end
local function plain(value, kind)
  if not secret(value) and type(value) == kind then return value end
end
local function readable(value)
  return plain(value, "table") and not (issecrettable and issecrettable(value))
end
local function read(api, ...)
  if api then
    local ok, value = pcall(api, ...)
    if ok then return value end
  end
end

local function scan(filter, visit)
  local api = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  if not api or (C_Secrets and plain(read(C_Secrets.ShouldAurasBeSecret), "boolean")) then return false end
  local complete = true
  for i = 1, 255 do
    local ok, aura = pcall(api, "player", i, filter)
    if not ok then return false end
    if secret(aura) or (issecrettable and type(aura) == "table" and issecrettable(aura)) then
      complete = false
    elseif aura == nil then
      return complete
    elseif type(aura) == "table" and plain(aura.spellId, "number") then
      visit(aura, aura.spellId)
    else
      complete = false
    end
  end
  return false
end

local eventFrame = CreateFrame("Frame")
local active, state, elapsed
local function readAbsorbs()
  local value = read(UnitGetTotalAbsorbs, "player")
  state.hasRestrictedTotal = secret(value) and type(value) == "number"
  if state.hasRestrictedTotal then
    state.restrictedTotal, state.nativeUntil = value, GetTime() + 0.15
  else
    state.restrictedTotal, state.nativeUntil = nil, nil
  end
  state.rawTotal = plain(value, "number")
end
local function remember(id, spell, now, cast)
  local capacity = spell.capacity
  if capacity and (spell.kind == "mana" or spell.kind == "fire" or spell.kind == "frost") and id < 400000 then
    local rune = C_Engraving and read(C_Engraving.GetRuneForEquipmentSlot, 1)
    if readable(rune) and readable(rune.learnedAbilitySpellIDs) then
      for _, ability in pairs(rune.learnedAbilitySpellIDs) do
        if plain(ability, "number") == 428738 then capacity = capacity * 2; break end
      end
    end
  end
  local entry = { aura = id, spell = spell, at = now, expiry = now + spell.duration,
    capacity = capacity, remaining = capacity, cast = cast }
  state.shields[spell.kind == "other" and id or spell.kind] = entry
  return entry
end

local function absorbAura(aura, id, now)
  local spell = spells[id]
  if not spell then return end
  local key = spell.kind == "other" and id or spell.kind
  if key == "mana" and state.depletedMana == id then return key end
  local entry = state.shields[key]
  if not entry or entry.aura ~= id then entry = remember(id, spell, now) end
  entry.cast = nil
  entry.instance = plain(aura.auraInstanceID, "number") or entry.instance
  local expiry = plain(aura.expirationTime, "number")
  if expiry and expiry > 0 then entry.expiry = expiry end
  if key == "if" then
    local charges = plain(aura.applications, "number")
    if charges and charges > get("innerMax") then Q.Set("sb_innerMax", charges) end
    entry.charges = charges and charges > 0 and charges or entry.charges or get("innerMax")
  elseif key ~= "mana" then
    local points = aura.points
    local amount = readable(points) and plain(points[1], "number")
    if amount and amount >= 0 then
      entry.remaining = amount
      entry.capacity = math.max(entry.capacity or 0, amount)
      entry.static = nil
    elseif key == "fire" or key == "frost" or key == "shadow" then
      if (not secret(points) and points == nil) or (readable(points) and not secret(points[1]) and points[1] == nil) then
        entry.static = true
      end
    end
  end
  return key
end

local function weakenedSoul(aura, now)
  local expiry = plain(aura.expirationTime, "number")
  if expiry and expiry > 0 then state.ws = expiry
  elseif not state.ws then state.ws = now + 15 end
  state.wsInstance = plain(aura.auraInstanceID, "number") or state.wsInstance
end

local function rescan(now)
  local seen = {}
  local complete = scan("HELPFUL", function(aura, id)
    local key = absorbAura(aura, id, now)
    if key then seen[key] = true end
  end)
  if complete then
    for key, entry in pairs(state.shields) do
      if not seen[key] and (not entry.cast or now - entry.at >= 0.5) then state.shields[key] = nil end
    end
    if not seen.mana then state.depletedMana = nil end
  end
  local wsSeen
  local wsComplete = scan("HARMFUL", function(aura, id)
    if id ~= 6788 then return end
    wsSeen = true
    weakenedSoul(aura, now)
  end)
  if wsComplete and not wsSeen and state.ws and now < state.ws
    and (not state.wsAt or now - state.wsAt >= 0.5) then state.ws, state.wsInstance = nil, nil end
end

local function combatHit(now, action, flag, amount, school)
  action, flag = plain(action, "string"), plain(flag, "string")
  amount, school = plain(amount, "number"), plain(school, "number")
  if action ~= "WOUND" then return end
  local absorbed = flag == "ABSORB"
  local leaked = amount and amount > 0 or (amount == nil and flag ~= nil and not absorbed)
  if absorbed then state.flash = now + 0.25 end
  local inner, mana = state.shields["if"], state.shields.mana
  if school == 1 then
    if leaked and inner and inner.charges > 0 then
      inner.charges = inner.charges - 1
      inner.flash = now + 0.25
    end
    if leaked and amount then state.average = state.average and (state.average * 0.7 + amount * 0.3) or amount end
    if mana and now - mana.at > 0.3 then
      if absorbed and (amount == nil or amount == 0) then
        local other
        for key, entry in pairs(state.shields) do
          if key ~= "if" and key ~= "mana" and entry.expiry > now and not entry.spell.school
            and (entry.remaining or 0) > 0 then other = true; break end
        end
        if not other then mana.remaining = math.max(0, mana.remaining - (state.average or mana.capacity / 30)) end
      elseif leaked then
        state.depletedMana, state.shields.mana = mana.aura, nil
      end
    end
  end
  if leaked then
    for key, entry in pairs(state.shields) do
      if key ~= "if" and key ~= "mana" and (not entry.spell.school or entry.spell.school == school)
        and now - entry.at > 0.5 then
        entry.remaining = 0
      end
    end
  end
  if get("ifDebug") and inner then
    print(FLT.L["ShieldBoard Inner Fire"], action, flag or "?", amount or "?", school or "?", inner.charges)
  end
end

local function update(now, quiet)
  local total = state.rawTotal
  local amount, capacity, count, kind, expiry = 0, 0, 0, "shield", 0
  local staticAmount, staticCount = 0, 0
  local mana, inner = state.shields.mana, state.shields["if"]
  for key, entry in pairs(state.shields) do
    if entry.expiry <= now then
      state.shields[key] = nil
    elseif key ~= "mana" and key ~= "if" and entry.remaining and entry.remaining > 0 then
      amount, capacity, count = amount + entry.remaining, capacity + entry.capacity, count + 1
      kind, expiry = key, expiry == 0 and entry.expiry or math.min(expiry, entry.expiry)
      if entry.static then staticAmount, staticCount = staticAmount + entry.remaining, staticCount + 1 end
    end
  end
  if mana and mana.expiry > now and mana.remaining > 0 then
    mana = { fraction = mana.remaining / mana.capacity, time = mana.expiry - now }
  else
    mana = nil
  end
  if total then
    if mana then
      -- The API can include Mana Shield. Cap its contribution at the estimated rank ceiling.
      amount = math.max(0, total - math.min(state.shields.mana.capacity, math.max(0, total - amount)))
    else
      amount = total
    end
    if amount == 0 then amount = staticAmount end
  end
  if state.count ~= count and capacity > 0 then state.peak = capacity end
  state.count = count
  if amount > 0 then state.peak = math.max(state.peak or 0, amount)
  else state.peak = nil end
  local fraction = amount > 0 and amount / math.max(amount, capacity, state.peak) or 0
  local low = amount > 0 and fraction <= 0.25
  local visible = amount > 0 and amount >= get("minShield")
  if state.ws and state.ws <= now then
    state.ws, state.wsInstance = nil, nil
    if not quiet then alert("sndWS") end
  end
  local innerView
  if inner and inner.expiry > now then
    local innerLow = inner.charges <= get("ifWarnAt")
    if innerLow and not inner.low and not quiet then alert("sndIF") end
    inner.low = innerLow
    innerView = { charges = inner.charges, time = inner.expiry - now, low = innerLow,
      flash = inner.flash and inner.flash > now }
  end
  if get("debugEnabled") and (state.lastAmount ~= amount or state.lastCount ~= count) then
    print(FLT.L["ShieldBoard absorbs"], amount, FLT.L["tracked shields"], count)
    state.lastAmount, state.lastCount = amount, count
  end
  local restricted = state.hasRestrictedTotal and (count > staticCount or (not mana and staticCount == 0))
  local up, nearlyGone = SB.Render({
    amount = visible and amount or nil, count = count,
    kind = count == 1 and type(kind) == "string" and kind or "shield", fraction = fraction, low = low,
    time = expiry > now and expiry - now or nil, flash = state.flash and state.flash > now,
    mana = mana, inner = innerView, ws = state.ws and state.ws - now,
    restricted = restricted,
    restrictedTotal = state.restrictedTotal,
    capacity = math.max(capacity, state.peak or 0, get("minShield"), 1),
    inCombat = plain(read(UnitAffectingCombat, "player"), "boolean"),
  })
  if up == nil then up = visible end
  if nearlyGone == nil then nearlyGone = low end
  if mana and not up then up, nearlyGone = true, mana.fraction <= 0.25 end
  if up then
    if nearlyGone and state.lowArmed and not quiet then alert("sndLow") end
    state.lowArmed = not nearlyGone
  elseif restricted or (amount <= 0 and not mana) then
    if state.wasUp and not quiet then alert("sndGone") end
    state.lowArmed = false
  end
  if up or restricted or amount <= 0 then state.wasUp = up end
  local ticking = (restricted and state.nativeUntil > now) or expiry > now or mana or innerView or state.ws
    or state.rescanAt or (state.flash and state.flash > now)
  eventFrame:SetScript("OnUpdate", ticking and SB.Tick or nil)
end

function SB.Tick(_, delta)
  elapsed = elapsed + delta
  if elapsed >= 0.05 then
    elapsed = 0
    local now = GetTime()
    if state.rescanAt and now >= state.rescanAt then
      state.rescanAt = nil
      rescan(now)
    end
    update(now)
  end
end

local function onEvent(_, event, unit, a, b, c, d)
  if event == "PLAYER_LOGIN" then SB.Apply(); return end
  local now = GetTime()
  if event == "UNIT_SPELLCAST_SENT" then
    local guid = plain(b, "string")
    if guid then state.sent = { guid = guid, target = plain(a, "string"), id = plain(c, "number"), at = now } end
    return
  end
  local previousTotal = state.rawTotal
  readAbsorbs()
  if event == "UNIT_SPELLCAST_SUCCEEDED" then
    local id = plain(b, "number")
    local spell = spells[id]
    if not spell or spell.kind == "other" or (unit == "pet" and spell.kind ~= "sacrifice") then return end
    if spell.kind == "pws" then
      local sent = state.sent
      local name = plain(read(UnitName, "player"), "string")
      local target = sent and sent.guid == plain(a, "string") and sent.id == id and now - sent.at < 3 and sent.target
      if target and target ~= "" and name then
        local realm = plain(read(GetNormalizedRealmName), "string")
        if target ~= name and (not realm or target:gsub("%s", "") ~= name .. "-" .. realm) then return end
        state.ws, state.wsAt = now + 15, now
      elseif state.lastIncrease and now - state.lastIncrease < 0.3 then
        state.ws, state.wsAt = now + 15, now
      else
        state.pending = { id = id, expiry = now + 0.5 }
        return
      end
    elseif spell.kind == "mana" then
      state.depletedMana = nil
    end
    local entry = remember(id, spell, now, true)
    if spell.kind == "if" then entry.charges = get("innerMax") end
  elseif event == "UNIT_COMBAT" then
    combatHit(now, a, b, c, d)
  elseif event == "UNIT_ABSORB_AMOUNT_CHANGED" then
    if state.rawTotal and state.rawTotal > (previousTotal or 0) then
      state.lastIncrease = now
      if state.pending and state.pending.expiry >= now then
        remember(state.pending.id, spells[state.pending.id], now, true)
        state.ws, state.wsAt, state.pending = now + 15, now, nil
      end
    end
  elseif event == "UNIT_AURA" then
    if readable(a) and readable(a.addedAuras) then
      for _, aura in ipairs(a.addedAuras) do
        if readable(aura) then
          local id = plain(aura.spellId, "number")
          if id == 6788 then weakenedSoul(aura, now)
          elseif id then absorbAura(aura, id, now) end
        end
      end
    end
    if readable(a) and readable(a.removedAuraInstanceIDs) then
      for _, instance in ipairs(a.removedAuraInstanceIDs) do
        instance = plain(instance, "number")
        if instance then
          if state.wsInstance == instance and state.ws and state.ws > now then
            state.ws, state.wsInstance = nil, nil
          end
          for key, entry in pairs(state.shields) do
            if entry.instance == instance then
              state.shields[key] = nil
              if key == "mana" then state.depletedMana = nil end
            end
          end
        end
      end
    end
    rescan(now)
    if get("fixRemoveAura") and readable(a) and readable(a.removedAuraInstanceIDs) then
      state.rescanAt = now + 0.1
    end
  else
    rescan(now)
  end
  update(now)
end

function SB.Apply()
  local enabled = Q.Get("shieldBoard")
  if enabled == active then return end
  active = enabled
  eventFrame:UnregisterAllEvents()
  eventFrame:SetScript("OnUpdate", nil)
  state, elapsed = nil, 0
  if not enabled then SB.Render(nil); return end
  state = { shields = {} }
  readAbsorbs()
  for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do
    eventFrame:RegisterEvent(event)
  end
  for _, event in ipairs({ "UNIT_AURA", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_COMBAT", "UNIT_SPELLCAST_SENT" }) do
    eventFrame:RegisterUnitEvent(event, "player")
  end
  eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "pet")
  local now = GetTime()
  rescan(now)
  update(now, true)
end

function SB.Set(key, value)
  Q.Set("sb_" .. key, value)
  if active and InCombatLockdown and InCombatLockdown() then update(GetTime(), true) end
end

function SB.SetEnabled(enabled)
  Q.Set("shieldBoard", enabled)
  SB.Apply()
end

for key in pairs(Q.DEFAULTS) do
  if key:sub(1, 3) == "sb_" and key ~= "sb_innerMax" then
    Q.On(key, function() if active then update(GetTime(), true) end end)
  end
end
Q.On("shieldBoard", SB.Apply)
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:SetScript("OnEvent", onEvent)

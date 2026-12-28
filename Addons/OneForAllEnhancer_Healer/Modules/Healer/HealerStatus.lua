local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.QoL and H) then return end
local Q = FLT.QoL

-- Status texts of a bar: offline, summon, dead, ghost and resurrection replace the health number, "OOR" stands before it.
H.DEAD_TAG, H.OFFLINE_TAG = "RIP", "DC"
local FAR_TAG = "|cffff9933OOR|r"
local PENDING = 1 -- Enum.SummonStatus.Pending

local function plain(value) -- secret flags may not even be compared
  if FLT.IsSecret and FLT.IsSecret(value) then return nil end
  return value
end

-- healerStatusHidden lists the texts (H.STATUSES keys) switched off.
local function on(key)
  return Q.Get("healerStatus") and not Q.Get("healerStatusHidden"):find(key, 1, true)
end

-- The text in place of the health number, or nil, and whether the unit is dead.
function H.Status(unit, api)
  api = api or _G
  local function ask(name) return api[name] and plain(api[name](unit)) end
  if ask("UnitIsConnected") == false then return on("DC") and H.OFFLINE_TAG or nil end
  local dead = ask("UnitIsDeadOrGhost") == true and not ask("UnitIsFeignDeath")
  local summon = api.C_IncomingSummon and api.C_IncomingSummon.IncomingSummonStatus
  if summon and on("SUM") and plain(summon(unit)) == PENDING then return "SUM", dead end
  if not dead then return nil, false end
  if on("RES") and ask("UnitHasIncomingResurrection") then return "RES", true end
  if on("RIP") then return ask("UnitIsGhost") and "GHOST" or H.DEAD_TAG, true end
  return nil, true
end

-- Whether someone is casting a resurrection on this dead unit right now.
function H.BeingRaised(unit)
  local function ask(fn) return fn and plain(fn(unit)) end
  return ask(UnitIsDeadOrGhost) == true and not ask(UnitIsFeignDeath) and ask(UnitHasIncomingResurrection) == true
end

-- "OOR 3.2K" is a text of its own over the health number: range is secret, so only the client can choose between them.
-- It ignores the fading of the bar, which hides healthy players almost completely.
function H.NewFarText(button, parent)
  button.far = parent:CreateFontString(nil, "OVERLAY")
  button.far:SetPoint("CENTER", button.value, "CENTER")
  button.far:SetIgnoreParentAlpha(true)
  button.far:SetAlpha(0)
end

-- `text` may be secret (a health number): then it is only joined, never compared.
function H.SetFarText(button, text)
  button.far:SetText(plain(text) == "" and FAR_TAG or FAR_TAG .. " " .. text)
end

local function inGroup(unit)
  return plain(UnitInParty and UnitInParty(unit)) or plain(UnitInRaid and UnitInRaid(unit))
end

-- inRange: true, false, a secret boolean, or nil when unknown. The target and focus bars (group 0) may show someone
-- outside the group, whose range the client does not know.
function H.PaintRange(button, inRange)
  local far, value = button.far, button.value
  local secret = FLT.IsSecret and FLT.IsSecret(inRange)
  local known = secret and far.SetAlphaFromBoolean or not secret and inRange ~= nil
  if not known or button.offline or not on("OOR") or button.entry and button.entry.group == 0 and not inGroup(button.unit) then
    far:SetAlpha(0)
    value:SetAlpha(1)
  elseif secret then
    far:SetAlphaFromBoolean(inRange, 0, 1)
    value:SetAlphaFromBoolean(inRange, 1, 0)
  else
    far:SetAlpha(inRange and 0 or 1)
    value:SetAlpha(inRange and 1 or 0)
  end
end

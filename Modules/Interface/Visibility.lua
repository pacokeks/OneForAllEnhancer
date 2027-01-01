local _, enhancer = ...
local FLT = enhancer.OneForAll
local Q = FLT and FLT.QoL
if not (Q and enhancer.OptionEvents) then return end

local fading = {}
local function keepChat()
  for i = 1, NUM_CHAT_WINDOWS or 10 do
    local f = _G["ChatFrame"..i]
    if i ~= 2 and f and f ~= COMBATLOG and not (f.IsForbidden and f:IsForbidden()) and not f.isTemporary and f.GetFading and f.SetFading then
      if fading[f] == nil then fading[f] = f:GetFading() end
      f:SetFading(false)
    end
  end
end
enhancer.OptionEvents("noChatFade", "UPDATE_CHAT_WINDOWS", keepChat, function(on)
  if on then keepChat(); return end
  for f, old in pairs(fading) do
    if not f:GetFading() then f:SetFading(old) end
    fading[f] = nil
  end
end)

local hooked = {}
local function hideBanner(frame)
  if Q.Get("hideZoneBanner") and frame:IsShown() then frame:Hide() end
end
enhancer.OptionEvents("hideZoneBanner", "", nil, function(on)
  if not on then return end
  for _, name in ipairs({"ZoneTextFrame","SubZoneTextFrame"}) do
    local frame = _G[name]
    if frame and frame.HookScript then
      if not hooked[frame] then frame:HookScript("OnShow", hideBanner); hooked[frame] = true end
      hideBanner(frame)
    end
  end
end)

-- Remember manual changes as the new restore value, including across reloads.
local function plates(_, event)
  if not (GetCVar and SetCVar and UnitAffectingCombat) then return end
  local key = "nameplateShowEnemies"
  local current = GetCVar(key)
  if not current then return end
  local db = OneForAllEnhancerDB
  if type(db) ~= "table" then
    if not Q.Get("combatPlates") then return end
    db = {}
    OneForAllEnhancerDB = db
  end
  if not Q.Get("combatPlates") then
    if db.platePrevious and current == db.plateApplied then SetCVar(key, db.platePrevious) end
    db.platePrevious, db.plateApplied = nil, nil
    return
  end
  if current ~= db.plateApplied then db.platePrevious = current end
  local combat = event == "PLAYER_REGEN_DISABLED" or (not event and UnitAffectingCombat("player"))
  db.plateApplied = combat and "1" or "0"
  if current ~= db.plateApplied then SetCVar(key, db.plateApplied) end
end
enhancer.OptionEvents("combatPlates", "PLAYER_REGEN_DISABLED PLAYER_REGEN_ENABLED", plates, function() plates() end)

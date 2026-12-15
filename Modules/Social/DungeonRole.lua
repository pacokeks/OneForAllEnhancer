-- Default dungeon role: sets your chosen role when you join a group or list in the group finder.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.QoL.Get and FLT.QoL.Set) then return end

local Q = FLT.QoL
local DungeonRole = {}
enhancer.DungeonRole = DungeonRole

function DungeonRole.Get()
  local roles = Q.Get("defaultDungeonRoleByChar")
  local key = FLT.CharKey and FLT.CharKey()
  -- Keep the old account choice for characters without a selection.
  return (type(roles) == "table" and roles[key]) or Q.Get("defaultDungeonRole")
end

function DungeonRole.Set(role)
  local key = FLT.CharKey and FLT.CharKey()
  if not key then return end
  local roles = Q.Get("defaultDungeonRoleByChar")
  if type(roles) ~= "table" then roles = {} end
  roles[key] = role
  Q.Set("defaultDungeonRoleByChar", roles)
end

if not (Q.On and CreateFrame and InCombatLockdown
    and IsInGroup and LE_PARTY_CATEGORY_HOME and UnitGroupRolesAssigned and UnitSetRole
    and C_LFGListRoles and C_LFGListRoles.GetRoles and C_LFGListRoles.SetRoles
    and C_LFGList and C_LFGList.HasActiveEntryInfo and C_Timer and C_Timer.After) then return end

local events = CreateFrame("Frame")
local join = "defaultDungeonRoleJoin"
local pending, waitingFor

local function apply()
  local trigger = pending
  if not trigger then return end
  pending, waitingFor = nil, nil
  if not Q.Get("defaultDungeonRoleEnabled") or not Q.Get(trigger) then return end
  local role = DungeonRole.Get()
  if role ~= "TANK" and role ~= "HEALER" and role ~= "DAMAGER" then return end
  if InCombatLockdown() then
    pending, waitingFor = trigger, "PLAYER_REGEN_ENABLED"
    return
  end

  if IsInGroup(LE_PARTY_CATEGORY_HOME) then
    if UnitGroupRolesAssigned("player") ~= role then UnitSetRole("player", role) end
  elseif trigger ~= join then
    if C_LFGList.HasActiveEntryInfo() then
      pending, waitingFor = trigger, "LFG_LIST_ACTIVE_ENTRY_UPDATE"
      return
    end
    local current = C_LFGListRoles.GetRoles()
    local tank, healer, dps = role == "TANK", role == "HEALER", role == "DAMAGER"
    if current and current.tank == tank and current.healer == healer and current.dps == dps then return end
    if not current or not C_LFGListRoles.SetRoles({ tank = tank, healer = healer, dps = dps }) then
      pending, waitingFor = trigger, "ADDON_LOADED"
    end
  end
end

local function request(trigger)
  pending, waitingFor = nil, nil
  if not Q.Get("defaultDungeonRoleEnabled") or not Q.Get(trigger) then return end
  pending = trigger
  -- Let Blizzard finish restoring the listing or group roster first.
  C_Timer.After(0, apply)
end

local function changed()
  request("defaultDungeonRoleEnabled")
end
Q.On("defaultDungeonRoleEnabled", changed)
Q.On("defaultDungeonRoleByChar", changed)

events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("LFG_LIST_ACTIVE_ENTRY_UPDATE")
events:SetScript("OnEvent", function(self, event, first, reload)
  if event == "PLAYER_ENTERING_WORLD" then
    self:UnregisterEvent(event)
    -- Ignore group restoration during login and reload.
    self:RegisterEvent("GROUP_JOINED")
    if reload then request("defaultDungeonRoleReload")
    elseif first then request("defaultDungeonRoleLogin") end
  elseif event == "GROUP_JOINED" then
    if first == LE_PARTY_CATEGORY_HOME then request(join) end
  elseif event == waitingFor and (event ~= "ADDON_LOADED" or first == "Blizzard_GroupFinder_VanillaStyle") then
    apply()
  end
end)

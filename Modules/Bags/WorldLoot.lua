local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.L and CreateFrame and IsInInstance and IsInRaid
  and UnitIsGroupLeader and GetNumSubgroupMembers and UnitName and InCombatLockdown
  and StaticPopupDialogs and StaticPopup_Show and StaticPopup_Hide) then return end
local Q, L = FLT.QoL, FLT.L
local get = C_PartyInfo and C_PartyInfo.GetLootMethod or GetLootMethod
local set = C_PartyInfo and C_PartyInfo.SetLootMethod or SetLootMethod
if not (get and set) then return end
local methods = Enum and Enum.LootMethod or {}
local free, group = methods.Freeforall or methods.FreeForAll or 0, methods.Group or 3
local modern = C_PartyInfo and C_PartyInfo.SetLootMethod
local dialog = "ONEFORALL_ENHANCER_WORLD_LOOT"
local lower = strlower or string.lower
local handled, pending

local function roster()
  if not Q.Get("worldFreeLoot") or IsInInstance() or IsInRaid() or not UnitIsGroupLeader("player") then return end
  local count = GetNumSubgroupMembers()
  if count == 0 then return end
  local trusted, names, matches = {}, {}, 0
  for name in pairs(Q.Get("worldLootNames")) do trusted[lower(name)] = true end
  for i = 1, count do
    local unit = "party" .. i
    local name = enhancer.FullName(unit)
    if not name or name == UNKNOWNOBJECT or name == UNKNOWN then return end
    names[i] = name
    if trusted[lower(name)] or trusted[lower(UnitName(unit))] then matches = matches + 1 end
  end
  if matches == 0 then return end
  table.sort(names)
  return table.concat(names, ","), matches == count
end

StaticPopupDialogs[dialog] = {
  text = L["Someone in your party is off your trusted list. Switch from Free for All to Group Loot?"],
  button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
  OnAccept = function(_, offered)
    local key, all = roster()
    if not key or key ~= offered or all or InCombatLockdown() then return end
    local method = get()
    if method == free or method == "freeforall" then set(modern and group or "group") end
  end,
  OnHide = function() pending = nil end,
}

local function update()
  local key, all = roster()
  if pending and (pending ~= key or all or InCombatLockdown()) then
    pending = nil
    StaticPopup_Hide(dialog)
    handled = nil
  end
  if not key then handled = nil; return end
  if pending or handled == key or InCombatLockdown() then return end
  local method = get()
  if method == nil then return end
  handled = key
  local isFree = method == free or method == "freeforall"
  if all and not isFree then
    set(modern and free or "freeforall")
  elseif not all and isFree then
    pending = key
    if not StaticPopup_Show(dialog, nil, nil, key) then pending, handled = nil, nil end
  end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("PARTY_LEADER_CHANGED")
frame:RegisterEvent("UNIT_NAME_UPDATE")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function(_, event, unit)
  if event == "UNIT_NAME_UPDATE" and not (unit and unit:match("^party%d$")) then return end
  update()
end)
Q.On("worldFreeLoot", update)
Q.On("worldLootNames", function() handled = nil; update() end)

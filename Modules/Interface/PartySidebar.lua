local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CreateFrame and IsInGroup and IsInRaid and InCombatLockdown) then return end
local Q = FLT.QoL

-- A hidden parent lets Blizzard keep managing its own panel and collapsed state.
local host = CreateFrame("Frame")
host:Hide()
local previous

local function refresh()
  local enabled = Q.Get("hidePartySidebar")
  if enabled then host:RegisterEvent("GROUP_ROSTER_UPDATE")
  else host:UnregisterEvent("GROUP_ROSTER_UPDATE") end
  local panel = CompactRaidFrameManager
  if not panel then return end
  local hide = enabled and IsInGroup() and (not IsInRaid() or Q.Get("hideRaidSidebar"))
  if InCombatLockdown() then
    if hide or previous then host:RegisterEvent("PLAYER_REGEN_ENABLED") end
    return
  end
  host:UnregisterEvent("PLAYER_REGEN_ENABLED")
  if hide and not previous then
    previous = panel:GetParent()
    panel:SetParent(host)
  elseif not hide and previous then
    if panel:GetParent() == host then panel:SetParent(previous) end
    previous = nil
  end
end

host:RegisterEvent("PLAYER_ENTERING_WORLD")
host:SetScript("OnEvent", refresh)
Q.On("hidePartySidebar", refresh)
Q.On("hideRaidSidebar", refresh)

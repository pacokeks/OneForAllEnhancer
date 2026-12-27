local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.QoL and H and CreateFrame and InCombatLockdown) then return end
local L, Q = FLT.L, FLT.QoL

-- Hides Blizzard's party and raid frames while Healer is on. They move under a hidden frame, so Blizzard keeps managing
-- them without a changed function or script. The raid sidebar (CompactRaidFrameManager) stays.
-- They return with a reload only: showing them from here would run Blizzard's setup of the party frames tainted.
local FRAMES = { "PartyFrame", "CompactRaidFrameContainer" } -- CompactPartyFrame is a child of PartyFrame
local host = CreateFrame("Frame")
host:Hide()
local hidden

local function refresh()
  if not (Q.Get("healer") and Q.Get("healerHideBlizzard")) then
    host:UnregisterEvent("PLAYER_REGEN_ENABLED")
    if hidden then print("OneForAll Enhancer: " .. L["Type /reload to bring Blizzard's group frames back."]) end
    hidden = nil -- say it once
    return
  end
  if InCombatLockdown() then host:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
  host:UnregisterEvent("PLAYER_REGEN_ENABLED")
  for _, name in ipairs(FRAMES) do
    local frame = _G[name]
    if frame then
      if frame:GetParent() ~= host then frame:SetParent(host) end
      hidden = true
    end
  end
end

host:RegisterEvent("PLAYER_ENTERING_WORLD")
host:SetScript("OnEvent", refresh)
Q.On("healer", refresh)
Q.On("healerHideBlizzard", refresh)

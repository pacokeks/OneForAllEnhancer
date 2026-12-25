-- Quiet view: the interface is invisible while the line is out. Only the alpha of UIParent changes, never its Show or
-- Hide, which are locked in combat; the line display ignores that alpha (FishingHud.lua).
local _, enhancer = ...
local F = enhancer.Fishing
local Q = enhancer.OneForAll and enhancer.OneForAll.QoL
if not (F and UIParent and UIParent.SetAlpha and UIParent.GetAlpha and C_Timer) then return end
local STAY = 1.5 -- a moment to cast again without flicker

local before -- the alpha to go back to, while the interface is hidden
local blocked, token = false, 0 -- blocked: a fight has begun

local function show()
  token = token + 1
  if before and UIParent:GetAlpha() == 0 then UIParent:SetAlpha(before) end
  before = nil
end

local function update()
  if not (Q.Get("fishing") and Q.Get("fishingFocus")) then show() return end
  if F.fishing and not blocked and not InCombatLockdown() then
    token = token + 1
    if not before then
      before = UIParent:GetAlpha()
      UIParent:SetAlpha(0)
    end
  elseif before then
    token = token + 1
    local mine = token
    C_Timer.After(STAY, function() if mine == token then show() end end)
  end
end
F.OnChange(update)
F.Watch({ "fishing", "fishingFocus" })

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT" }) do
  events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_REGEN_ENABLED" then blocked = false return end
  if event == "PLAYER_REGEN_DISABLED" then blocked = true end
  show()
end)

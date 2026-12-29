-- Fishing on screen: a round badge at the player portrait while the pole is in hand (its ring runs down with the lure,
-- click: weapons back) and an element for OneForAll's Info Bar (click: fishing gear on or off).
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
if not (F and FLT.NewFS) then return end
local L, Q = FLT.L, FLT.QoL
local ICON = "Interface\\Icons\\Trade_Fishing"
local LURE_SECONDS = 600 -- a lure lasts ten minutes; the ring shows what is left of that

-- seconds of lure left on the pole, or nil without one
local function lureLeft()
  if not GetWeaponEnchantInfo then return nil end
  local has, msLeft = GetWeaponEnchantInfo()
  return has and msLeft and msLeft / 1000 or nil
end

local function badgeTip(self)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:AddLine(L["Fishing"])
  local left = lureLeft()
  GameTooltip:AddLine(left and L["Lure: %d min"]:format(math.ceil(left / 60)) or L["No lure"], 1, 1, 1)
  if F.GearActive() then GameTooltip:AddLine(L["Click to put your usual gear back on."], 0.7, 0.7, 0.7) end
  GameTooltip:Show()
end

local badge
local function makeBadge()
  -- WoW Forever keeps the portrait in PlayerFrame.PlayerFrameContainer; the badge sits on its lower right edge
  local container = PlayerFrame.PlayerFrameContainer
  local portrait = container and container.PlayerPortrait
  badge = CreateFrame("Button", nil, container or PlayerFrame)
  badge:SetSize(26, 26)
  if portrait then
    badge:SetPoint("CENTER", portrait, "BOTTOMRIGHT", -6, 8)
  else
    badge:SetPoint("CENTER", PlayerFrame, "TOPLEFT", 80, -64)
  end
  badge:SetFrameLevel(PlayerFrame:GetFrameLevel() + 10)
  local back = badge:CreateTexture(nil, "BACKGROUND")
  back:SetSize(20, 20)
  back:SetPoint("CENTER")
  back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  local icon = badge:CreateTexture(nil, "ARTWORK")
  icon:SetSize(17, 17)
  icon:SetPoint("CENTER")
  icon:SetTexture(ICON)
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  badge.ring = CreateFrame("Cooldown", nil, badge, "CooldownFrameTemplate")
  badge.ring:SetAllPoints(icon)
  if badge.ring.SetHideCountdownNumbers then badge.ring:SetHideCountdownNumbers(true) end
  if badge.ring.SetUseCircularEdge then badge.ring:SetUseCircularEdge(true) end
  local border = badge:CreateTexture(nil, "OVERLAY")
  border:SetSize(44, 44)
  border:SetPoint("TOPLEFT", -1, 1)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  badge:SetScript("OnEnter", badgeTip)
  badge:SetScript("OnLeave", function() GameTooltip:Hide() end)
  badge:SetScript("OnClick", function() F.RestoreGear() end)
end

-- EllesmereUI hides Blizzard's player frame and may build its own after the badge was made
local moved
local function followEllesmere()
  local frame = EllesmereUIUnitFrames_Player
  if not frame or moved then return end
  moved = true
  badge:SetParent(frame)
  badge:ClearAllPoints()
  badge:SetPoint("CENTER", frame, "BOTTOMLEFT", 0, 0)
  badge:SetFrameLevel(frame:GetFrameLevel() + 10)
end

local function updateBadge()
  local shown = PlayerFrame and Q.Get("fishing") and Q.Get("fishingHook") and F.PoleEquipped()
  if not badge then
    if not shown then return end -- made the first time a pole is in hand
    makeBadge()
  end
  followEllesmere()
  badge:SetShown(shown and true or false)
  if not shown then return end
  local left = lureLeft()
  if left then
    local total = math.max(LURE_SECONDS, left)
    badge.ring:SetCooldown(GetTime() + left - total, total)
  elseif badge.ring.Clear then
    badge.ring:Clear()
  end
end
F.OnChange(updateBadge)
F.Watch({ "fishing", "fishingHook" })

local IB = FLT.InfoBar
if IB and IB.ELEMENTS and IB.ORDER then
  local function text()
    return F.GearActive() and ("|cff33ff33" .. L["Fishing"] .. "|r") or L["Fishing"]
  end
  IB.ELEMENTS.enhancerFishing = {
    key = "enhancerFishing", label = "Fishing", icon = ICON, text = text,
    tip = function(tip)
      tip:AddLine(L["Fishing"])
      tip:AddLine(F.GearActive() and L["Wearing fishing gear"] or L["Fishing gear inactive"], 1, 1, 1)
      local contest = F.ContestText and F.ContestText()
      if contest then tip:AddLine(contest, 0.2, 0.8, 1) end
      tip:AddLine(L["Click to switch outfits."], 0.7, 0.7, 0.7)
    end,
    click = function() if Q.Get("fishing") then F.ToggleGear() end end,
  }
  IB.ORDER[#IB.ORDER + 1] = "enhancerFishing"
  if IB.Refresh then F.OnChange(IB.Refresh) end
end

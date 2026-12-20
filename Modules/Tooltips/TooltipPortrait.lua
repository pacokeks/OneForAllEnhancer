local _, enhancer = ...
local T, tip = enhancer.TooltipView, GameTooltip
if not (T and CreateFrame and UIParent) then return end
local Q, plain = enhancer.OneForAll.QoL, T.Plain
local panel, model, image, side, elapsed
local function dock()
  local left, right = plain(tip:GetLeft()), plain(tip:GetRight())
  if not (left and right) then return end
  local scale = tip:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local room = UIParent:GetWidth() / scale - right
  local width = panel:GetWidth() + 6
  local requested = Q.Get("tipDock") and Q.Get("tipSide") or "left"
  local onRight = requested == "right" or (requested == "auto" and room > left)
  if left < width or room < width then onRight = room > left end
  local nextSide = onRight and "RIGHT" or "LEFT"
  if side == nextSide then return end
  side = nextSide
  panel:ClearAllPoints()
  panel:SetPoint(onRight and "TOPLEFT" or "TOPRIGHT", tip, "TOP" .. side, onRight and 5 or -5, 0)
end

function T.HidePortrait()
  if not panel then return end
  panel:Hide()
  if model and model:IsShown() then model:ClearModel(); model:Hide() end
  image:Hide()
  side = nil
end

function T.Portrait(unit, player)
  if Q.Get(player and "tipNoPlayers" or "tipNoNPC") then return end
  if not panel then
    panel = CreateFrame("Frame", nil, tip)
    panel:SetClampedToScreen(true)
    image = panel:CreateTexture(nil, "ARTWORK")
    image:SetAllPoints()
    image:Hide()
    elapsed = 0
    panel:SetScript("OnUpdate", function(_, dt)
      elapsed = elapsed + dt
      if elapsed >= 0.1 then elapsed = 0; dock() end
    end)
  end
  local custom = Q.Get("tipResize")
  local size = custom and Q.Get("tipSize") or 100
  panel:SetSize(size, size)
  if Q.Get("tipFlat") then
    SetPortraitTexture(image, unit)
    image:Show()
  else
    if not model then
      model = CreateFrame("PlayerModel", nil, panel)
      model:SetAllPoints()
    end
    model:Show()
    model:SetUnit(unit)
    model:SetPortraitZoom(custom and Q.Get("tipZoom") / 100 or 0.7)
  end
  panel:Show()
  dock()
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and Minimap and GetPlayerFacing and C_CVar and C_CVar.GetCVarBool) then return end

local Q = FLT.QoL
local overlay

local function refresh()
  if not Q.Get("minimapArrowOnTop") then
    if overlay then overlay:Hide() end
    return
  end
  if not overlay then
    overlay = CreateFrame("Frame", nil, Minimap)
    overlay:SetFrameStrata("HIGH")
    overlay:SetFrameLevel(Minimap:GetFrameLevel() + 2)
    overlay:SetSize(32, 32)
    overlay:SetPoint("CENTER")
    overlay:EnableMouse(false)
    local arrow = overlay:CreateTexture(nil, "OVERLAY")
    arrow:SetAllPoints()
    arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
    local last
    overlay:SetScript("OnUpdate", function()
      local angle = C_CVar.GetCVarBool("rotateMinimap") and 0 or GetPlayerFacing() or 0
      if angle ~= last then
        arrow:SetRotation(angle)
        last = angle
      end
    end)
  end
  overlay:Show()
end

Q.On("minimapArrowOnTop", refresh)
refresh()

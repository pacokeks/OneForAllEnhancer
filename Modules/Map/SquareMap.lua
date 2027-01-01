local _, enhancer = ...
local FLT=enhancer.OneForAll
if not (FLT and FLT.QoL and Minimap and Minimap.SetMaskTexture and CreateFrame) then return end
if FLT.ApplySquareMinimap then return end
local Q=FLT.QoL
local mask="Interface\\ChatFrame\\ChatFrameBackground"
local function rim(x,y)
  local scale=math.max(math.abs(x),math.abs(y))
  if scale>0 then return x/scale,y/scale end
  return x,y
end
-- Opt in on reload. Only move uncollected buttons anchored at the minimap centre.
local function arrange()
  if not enhancer.SquareRim or InCombatLockdown() then return end
  local half=Minimap:GetWidth()/2
  if half<=14 then return end
  for _,button in ipairs({Minimap:GetChildren()}) do
    if not (button.IsForbidden and button:IsForbidden()) and button:IsObjectType("Button") and not button:IsProtected() and button:GetNumPoints()==1 then
      local point,parent,relative,x,y=button:GetPoint()
      if point=="CENTER" and parent==Minimap and relative=="CENTER" and x and y then
        local distance=math.sqrt(x*x+y*y)
        if distance>half-14 and distance<half+14 and math.max(math.abs(x),math.abs(y))<half-1 then
          local dx,dy=rim(x,y)
          button:SetPoint("CENTER",Minimap,"CENTER",dx*half,dy*half)
        end
      end
    end
  end
end
local events=CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent",function(self,event)
  if event=="PLAYER_LOGIN" then
    if not Q.Get("squareMap") or (C_AddOns and C_AddOns.IsAddOnLoaded and (C_AddOns.IsAddOnLoaded("EllesmereUIMinimap") or C_AddOns.IsAddOnLoaded("ElvUI")))
      or (GetMinimapShape and GetMinimapShape()~="ROUND") then return end
    enhancer.SquareRim=rim
    Minimap:SetMaskTexture(mask)
    for _,ring in pairs({MinimapCompassTexture,MinimapCompassTextureUnderlay}) do ring:Hide() end
    if enhancer.PlaceMapButton then enhancer.PlaceMapButton() end
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
    self:RegisterEvent("PLAYER_REGEN_ENABLED")
    self:RegisterEvent("ADDON_LOADED")
    Minimap:HookScript("OnSizeChanged",arrange)
  end
  if not self.queued then
    self.queued=true
    C_Timer.After(.2,function() self.queued=nil; arrange() end)
  end
end)

local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and CreateFrame and UIParent) then return end
local Q = FLT.QoL

-- Saves where a window stands under a setting key: its centre, counted from the middle of the screen.
function enhancer.SavePosition(frame, key)
  local x, y = frame:GetCenter()
  local px, py = UIParent:GetCenter()
  Q.Set(key, { math.floor(x - px), math.floor(y - py) })
end

-- Lets the player drag a window with the left mouse button. `save` is the setting key for its place, or a function that
-- runs after the drag; without it the window forgets its place on a reload.
function enhancer.DragWindow(frame, save)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if type(save) == "function" then save(self) elseif save then enhancer.SavePosition(self, save) end
  end)
end

-- The grip in a window's lower right corner; onStop() runs when the player lets go of it.
function enhancer.ResizeGrip(frame, onStop)
  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -2, 2)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnMouseUp", function() frame:StopMovingOrSizing(); onStop() end)
end

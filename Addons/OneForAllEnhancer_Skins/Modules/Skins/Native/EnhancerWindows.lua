local _, enhancer = ...
local Skins = enhancer.Skins
local FLT = enhancer.OneForAll
local UI = FLT and FLT.UI
-- also without OneForAll (the other Native files need OneForAll and stay off there)
if not (Skins and Skins.IsNative() and UI and type(UI.FramedPanel) == "function"
    and NineSliceUtil and NineSliceUtil.ApplyLayoutByName) then return end

-- Native UI skin: Enhancer's own windows get the metal frame of the skinned main window (Window.lua), the layout
-- "ButtonFrameTemplateNoPortrait", with the flat dark background inside it. Told apart by their frame names.
local WINDOWS = {
  OFAEnhancerKickTracker = true,
  OFAEnhancerBufferList = true,
  OFAEnhancerPaladinAssign = true,
  OFAEnhancerRollTracker = true,
  OFAEnhancerBarsSettings = true,
  OneForAllEnhancerSettings = true, -- the settings window without OneForAll
}

-- The X (Blizzard's red close button, Panels.lua or Core/StandaloneWidgets.lua) goes to the frame's corner, where
-- Blizzard's own windows have it. The windows still place it 8 px in, on the metal frame's thick top border.
local origCloseButton = UI.CloseButton
if type(origCloseButton) == "function" then
  local function noop() end
  function UI.CloseButton(parent, ...)
    local button = origCloseButton(parent, ...)
    local name = type(parent) == "table" and parent.GetName and parent:GetName()
    if button and name and WINDOWS[name] then
      button:ClearAllPoints(); button:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 1, 0)
      button.SetPoint, button.ClearAllPoints = noop, noop -- the window's own placement comes after this
    end
    return button
  end
end

local origFramedPanel = UI.FramedPanel
function UI.FramedPanel(f, ...)
  local name = type(f) == "table" and f.GetName and f:GetName()
  if not (name and WINDOWS[name]) then return origFramedPanel(f, ...) end
  -- the pieces go on the window itself, so its title and buttons draw above them
  if not pcall(NineSliceUtil.ApplyLayoutByName, f, "ButtonFrameTemplateNoPortrait") then return origFramedPanel(f, ...) end
  local background = f:CreateTexture(nil, "BACKGROUND")
  background:SetPoint("TOPLEFT", 7, -18); background:SetPoint("BOTTOMRIGHT", -3, 3) -- inside the layout's borders
  -- :SetColor like OneForAll's background, for the window opacity setting (Modules/Interface/WindowOpacity.lua)
  function background:SetColor(r, g, b, a) self:SetColorTexture(r, g, b, a) end
  background:SetColor(0.045, 0.045, 0.055, 0.96)
  return background
end

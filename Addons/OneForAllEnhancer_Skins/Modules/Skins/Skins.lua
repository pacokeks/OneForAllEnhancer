local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.QoL.Get) then return end
local function N(s) return s end -- marks a text that is translated where it is shown

-- The look of OneForAll's windows (QoL "uiSkin"). OneForAll's own look is the default and leaves OneForAll as it is.
-- A skin is swapped before OneForAll builds its windows (on first open), so a change needs a reload.
local Skins = {
  list = {
    { key = "oneforall", label = N"OneForAll" },
    { key = "native", label = N"Native UI" },
  },
}
enhancer.Skins = Skins

local active = FLT.QoL.Get("uiSkin")
function Skins.Active() return active end
function Skins.IsNative() return active == "native" end

-- Shared state of the Native UI skin's files (Modules/Skins/Native/*.lua); they do nothing without it.
-- Without OneForAll only EnhancerWindows.lua applies: the others restyle OneForAll's own windows.
if Skins.IsNative() and not enhancer.Standalone then enhancer.NativeSkin = {} end

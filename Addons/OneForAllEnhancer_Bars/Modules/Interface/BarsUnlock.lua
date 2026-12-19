-- Only the active mover tracks the cursor. Save once on release.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local C = enhancer.BarsCore
if not (FLT and FLT.QoL and C and C.bars and C.Snap and CreateFrame and UIParent) then return end
local L, Q, P = FLT.L, FLT.QoL, C.Profile
local bars, Snap = C.bars, C.Snap
enhancer.BarsCore = nil

local Bars = { Profile = P, bars = bars, Refresh = C.Refresh, Blocker = C.Blocker, PagingCondition = C.PagingCondition }
enhancer.Bars = Bars
local unlocked = false


function Bars.IsActive() return C.active == true end
function Bars.IsUnlocked() return unlocked end

-- the bar's rectangle in UIParent units
local function rect(bar)
  local scale = bar:GetScale()
  return { left = bar:GetLeft() * scale, right = bar:GetRight() * scale, top = bar:GetTop() * scale,
    bottom = bar:GetBottom() * scale }
end

local dragging, position
local function stop(save)
  local bar = dragging
  if not bar then return end
  local final = position
  dragging, position = nil, nil
  bar.mover:SetScript("OnUpdate", nil)
  if InCombatLockdown() then C.Refresh(bar.id, "position"); return end
  if save then
    local left, top = final(true)
    P.SetPosition(bar.id, Snap.Anchor(left, top, UIParent:GetWidth(), UIParent:GetHeight()))
  else
    C.Refresh(bar.id, "position")
  end
end

local function start(bar)
  if InCombatLockdown() or dragging then return end
  dragging = bar
  local others = {}
  for _, other in pairs(bars) do
    if other ~= bar and other:IsShown() then others[#others + 1] = rect(other) end
  end
  local width, height = UIParent:GetWidth(), UIParent:GetHeight()
  local scale, ui = bar:GetScale(), UIParent:GetEffectiveScale()
  local origin, x, y = rect(bar), GetCursorPosition()
  position = function(release)
    local cx, cy = GetCursorPosition()
    local dx, dy = (cx - x) / ui, (cy - y) / ui
    local r = { left = origin.left + dx, right = origin.right + dx,
      top = origin.top + dy, bottom = origin.bottom + dy }
    local sx, sy = 0, 0
    if P.Option("barsSnap") and (release or P.Option("barsSnapLive") ~= false) and not IsShiftKeyDown() then
      sx, sy = Snap.Offset(r, others, width, height, P.Option("barsSnapDistance") or 15)
    end
    return r.left + sx, r.top + sy
  end
  local function move()
    if InCombatLockdown() then return stop(false) end
    local left, top = position(false)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / scale, top / scale)
    if bar.id == "stance" then C.ClampStance(bar) end
  end
  bar.mover:SetScript("OnUpdate", move)
end

local function overlay(bar)
  if bar.mover then return bar.mover end
  local box = CreateFrame("Frame", nil, bar)
  box:SetAllPoints()
  -- Blizzard bars we adopt keep their own high levels (StanceBar: 70); the settings window is DIALOG.
  box:SetFrameStrata("HIGH")
  box:SetFrameLevel(bar:GetFrameLevel() + 20)
  local fill = box:CreateTexture(nil, "OVERLAY")
  fill:SetAllPoints()
  fill:SetColorTexture(0.2, 0.8, 0.3, 0.35)
  local label = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  label:SetPoint("CENTER")
  label:SetText(type(bar.id) == "number" and L["Bar %d"]:format(bar.id) or L[enhancer.BarsData.labels[bar.id]])
  box:EnableMouse(true)
  box:RegisterForDrag("LeftButton")
  box:SetScript("OnDragStart", function() box.dragged = true; start(bar) end)
  box:SetScript("OnDragStop", function() if dragging == bar then stop(true) end end)
  -- A click without a drag opens this bar's settings, like selecting a frame in Edit Mode.
  box:SetScript("OnMouseDown", function() box.dragged = false end)
  box:SetScript("OnMouseUp", function(_, button)
    if button == "LeftButton" and not box.dragged and Bars.OpenWindow then Bars.OpenWindow(bar.id) end
  end)
  bar.mover = box
  return box
end

local function showOverlays()
  for _, bar in pairs(bars) do
    if unlocked then overlay(bar):Show() elseif bar.mover then bar.mover:Hide() end
  end
end
C.onRefresh = showOverlays
P.onFirstEdit = function()
  if Bars.UpdateWindow then Bars.UpdateWindow() end
  if Bars.RefreshPage then Bars.RefreshPage() end
end

function Bars.SetUnlocked(on)
  if on and (not C.active or not P.Enabled()) then print(L["The Enhancer action bars are off."]); return end
  if on and InCombatLockdown() then print(L["Bars cannot be moved in combat."]); return end
  if not on then stop(false) end
  if on and Bars.IsKeybinding and Bars.IsKeybinding() then Bars.SetKeybinding(false) end
  unlocked = on and true or false
  showOverlays()
  if C.Grid then C.Grid(unlocked) end
  if Bars.UpdateWindow then Bars.UpdateWindow() end
end

-- Blizzard's Edit Mode can't adopt addon frames; show our movers while it is open instead.
local editMode = EditModeManagerFrame
if editMode and editMode.HookScript then
  editMode:HookScript("OnShow", function()
    if C.active and P.Enabled() and P.Option("barsEditMode") ~= false then Bars.SetUnlocked(true) end
  end)
  editMode:HookScript("OnHide", function() if unlocked then Bars.SetUnlocked(false) end end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function() if unlocked then Bars.SetUnlocked(false) end end)

function Bars.Slash(msg)
  local cmd = (msg or ""):lower():match("^%s*(%S*)")
  if cmd == "unlock" then return Bars.SetUnlocked(true) end
  if cmd == "lock" then return Bars.SetUnlocked(false) end
  if cmd == "bind" and Bars.SetKeybinding then return Bars.SetKeybinding(not Bars.IsKeybinding()) end
  if cmd == "status" then
    local count, buttons, size = 0, 0, 0
    for id, bar in pairs(bars) do
      if type(id) == "number" and bar:IsShown() then
        count, buttons, size = count + 1, buttons + P.Bar(id).buttons, bar.buttons[1]:GetWidth()
      end
    end
    print(L["%s | %s | Bars %d | Buttons %d | Size %g"]:format(C.Blocker() or (C.active and L["Enabled"] or L["Disabled"]), P.Active(), count, buttons, size))
    return
  end
  if Bars.ToggleWindow then return Bars.ToggleWindow(cmd == "settings") end
  FLT:OpenPanel("qol")
  FLT.UI.QoLSelect("bars")
end
SLASH_ONEFORALL_ENHANCER_BARS1 = "/ofabars"
SlashCmdList.ONEFORALL_ENHANCER_BARS = Bars.Slash

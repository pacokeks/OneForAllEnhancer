local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local OFA, UI, HEAD_BOTTOM, OVER_MODEL, BACKDROP_FULL = S.OFA, S.UI, S.HEAD_BOTTOM, S.OVER_MODEL, S.BACKDROP_FULL

-- 5c. Character model controls -----------------------------------------------
-- The Forever character window shows a row of control buttons over the model while the mouse is on it: zoom in,
-- zoom out, turn left, turn right, reset. It is Blizzard's ModelSceneControlFrameTemplate
-- (Blizzard_SharedXML/ModelSceneControlFrame.xml and .lua): 32 px square grey buttons with a 16 px icon, each
-- overlapping the last by 6 px, half see-through until a button is hovered, placed 4 px under the window's top strip
-- (Camelot/PaperDollFrame.xml: TOP of the left pane, y = -40, under a 36 px strip). The Gear Planner's model gets
-- the same row, built by hand because that template's buttons call methods of Blizzard's model scene. The buttons
-- drive OneForAll's own handlers: its mouse-wheel script for the zoom (so its zoom value stays right) and its
-- "Reset" button for the reset. (A first version used the older UI-ModelControlPanel art; it did not match the
-- character window, seen 2026-12-02.)
function S.addModelControls(model, resetButton)
  if model._nativeControls then return end
  model._nativeControls = true
  -- the model starts lower with the side slots, under the taller head (it is anchored TOPLEFT 58, -40 and
  -- BOTTOMRIGHT -58, 60; GearPlanner.lua:951)
  -- The model fills the whole area under the strip, as Blizzard's model scene does (Camelot/PaperDollFrame.xml: from
  -- the strip's bottom edge to the pane's bottom, full width), with the slots drawn over it. OneForAll keeps its
  -- model between the slot columns and above the weapon row (58 px in, 60 px up), so a zoomed character was cut
  -- off at those edges (seen 2026-12-02). The bottom edge is the backdrop's (11 px below the panel).
  -- Its bottom edge 10 px above the backdrop's: the character stands in the middle of the model's box, so that
  -- lifts it 5 px (Larry 2026-12-02: "needs to go up some 5 pixels at its base positioning").
  model:ClearAllPoints(); model:SetPoint("TOPLEFT", 3, -HEAD_BOTTOM); model:SetPoint("BOTTOMRIGHT", -3, 3 - 11 + 10)
  -- What the model now lies behind must stay clickable and drawn over it. OneForAll lifts every part of this panel
  -- to one frame level, the model included; the buttons and checkboxes already made go 10 above that (the slots,
  -- made later, in slotCard; the enchant fields already sit above the model, GearPlanner.lua:1049).
  for _, c in ipairs({ (model:GetParent()):GetChildren() }) do
    local kind = c ~= model and c.GetObjectType and c:GetObjectType()
    if kind == "Button" or kind == "CheckButton" then c:SetFrameLevel((c:GetFrameLevel() or 1) + OVER_MODEL) end
  end
  local panel = model:GetParent()
  -- the planner's own top fade over the backdrop (GearPlanner.lua:939): the backdrop's third child
  if BACKDROP_FULL and panel._nativeBackdrop then
    local _, _, topFade = panel._nativeBackdrop:GetChildren()
    if topFade then topFade:Hide() end
  end
  local bar = CreateFrame("Frame", nil, model)
  -- The row never disappears: dimmed to half while the mouse is elsewhere, full while it is on the character or
  -- the row.
  local BW, BH, STEP = 32, 32, 26
  bar:SetSize(4 * STEP + BW, BH)
  bar:SetPoint("TOP", panel, "TOP", 0, -(HEAD_BOTTOM + 4)) -- 4 px under the head strip
  bar:SetAlpha(0.5)

  local turning -- +1 / -1 while a turn button is held
  local previous
  local function button(iconAtlas, title, hint, onClick, turn)
    local b, icon
    b = CreateFrame("Button", nil, bar); b:SetSize(BW, BH)
    b:SetNormalAtlas("common-button-square-gray-up")
    b:SetPushedAtlas("common-button-square-gray-down")
    local pushed = b:GetPushedTexture()
    if pushed then pushed:ClearAllPoints(); pushed:SetPoint("TOPLEFT", 1, -1); pushed:SetPoint("BOTTOMRIGHT", 1, -1) end
    icon = b:CreateTexture(nil, "OVERLAY")
    icon:SetSize(16, 16); icon:SetPoint("CENTER"); icon:SetAtlas(iconAtlas)
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAtlas(iconAtlas); hover:SetAllPoints(icon); hover:SetBlendMode("ADD"); hover:SetAlpha(0.4)
    if previous then b:SetPoint("LEFT", previous, "LEFT", STEP, 0) else b:SetPoint("LEFT", 0, 0) end
    previous = b
    b:SetScript("OnMouseDown", function()
      icon:ClearAllPoints(); icon:SetPoint("CENTER", 1, -1)
      turning = turn
    end)
    b:SetScript("OnMouseUp", function()
      icon:ClearAllPoints(); icon:SetPoint("CENTER", 0, 0)
      turning = nil
    end)
    b:SetScript("OnClick", function()
      if onClick then onClick() end
      if PlaySound and type(SOUNDKIT) == "table" and SOUNDKIT.IG_INVENTORY_ROTATE_CHARACTER then
        pcall(PlaySound, SOUNDKIT.IG_INVENTORY_ROTATE_CHARACTER)
      end
    end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(title or "", 1, 1, 1)
      if hint then GameTooltip:AddLine(hint) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end
  -- "Reset" puts a moved character back where it stood. One click has to do it (seen 2026-12-02: it took two).
  -- OneForAll's reset loads the character's model again (SetUnit), and the position set right after that click
  -- did not last; so it is set at once, again on the next frame, and again when the model reports it has loaded.
  local home, resetPending
  local function resetPosition()
    if not model.SetPosition then return end
    local x, y, z = 0, 0, 0
    if home then x, y, z = home[1], home[2], home[3] end
    model:SetPosition(x, y, z)
    if not resetPending and C_Timer and C_Timer.After then
      resetPending = true
      C_Timer.After(0, function() model:SetPosition(x, y, z) end)
      C_Timer.After(0.3, function() model:SetPosition(x, y, z); resetPending = nil end)
    end
  end
  local function wheel(delta)
    local script = model:GetScript("OnMouseWheel")
    if script then script(model, delta) end
  end
  button("common-icon-zoomin", ZOOM_IN, KEY_MOUSEWHEELUP, function() wheel(1) end)
  button("common-icon-zoomout", ZOOM_OUT, KEY_MOUSEWHEELDOWN, function() wheel(-1) end)
  button("common-icon-rotateleft", ROTATE_LEFT, ROTATE_TOOLTIP, nil, 1)
  button("common-icon-rotateright", ROTATE_RIGHT, ROTATE_TOOLTIP, nil, -1)
  button("common-icon-undo", RESET_POSITION, nil, function()
    local script = resetButton and resetButton:GetScript("OnClick")
    if script then script(resetButton) end
    resetPosition()
  end)

  -- A held turn button turns half a turn a second. The row is at full strength while the mouse is on the character
  -- or the row and at half otherwise; gone only while OneForAll hides the model itself (planning for another
  -- character it shows a portrait instead and makes the model see-through, UI/GearPlanner.lua loadModel).
  bar:SetScript("OnUpdate", function(self, elapsed)
    if turning and model.GetFacing and model.SetFacing then
      model:SetFacing((model:GetFacing() or 0) + turning * elapsed * math.pi)
    end
    local alpha = (model:IsMouseOver() or self:IsMouseOver()) and 1 or 0.5
    if (model:GetAlpha() or 1) < 0.1 then alpha = 0 end
    if alpha ~= self.shownAlpha then self.shownAlpha = alpha; self:SetAlpha(alpha) end
  end)
  bar:SetScript("OnHide", function() turning = nil end)

  -- Holding the left mouse button and dragging moves the character in its box (Larry 2026-12-02: "left click and
  -- hold to move"); the right button turns it. OneForAll has it the other way round with no moving at all (left
  -- turns, UI/GearPlanner.lua:988-998), so its mouse-down handler is replaced; turning uses its own speed (one
  -- radian per 80 px). Moving is Blizzard's maths (Mainline/ModelFrameMixin.lua OnUpdate, panning): cursor
  -- movement divided by panValue * 2 ^ (2 * zoom) * UI scale / model scale, with 38 for panValue (Blizzard's
  -- per-race values run 36 - 40) and its usual limits. "Reset" puts the character back.
  local dragger = CreateFrame("Frame", nil, model); dragger:Hide()
  local dragButton, startX, startY, baseX, baseY, baseZ, baseFacing
  dragger:SetScript("OnUpdate", function(self)
    if not (IsMouseButtonDown and IsMouseButtonDown(dragButton)) then self:Hide(); return end
    local cursorX, cursorY = GetCursorPosition()
    if dragButton == "RightButton" then
      model:SetFacing(baseFacing + (cursorX - startX) / (80 * (model:GetEffectiveScale() or 1)))
      return
    end
    local scale = UIParent:GetEffectiveScale()
    local modelScale = (model.GetModelScale and model:GetModelScale()) or 1
    local zoom = 1 + ((model.GetPortraitZoom and model:GetPortraitZoom()) or 0)
    local ratio = 38 * 2 ^ (zoom * 2) * scale / modelScale
    local limit = scale * modelScale
    local y = math.max(-0.5 * limit, math.min(0.5 * limit, baseY + (cursorX - startX) / ratio))
    local z = math.max(-0.5 * limit, math.min(1.3 * limit, baseZ + (cursorY - startY) / ratio))
    model:SetPosition(baseX, y, z)
  end)
  model:SetScript("OnMouseDown", function(self, mouseButton)
    if mouseButton == "LeftButton" and self.GetPosition and self.SetPosition then
      baseX, baseY, baseZ = self:GetPosition()
      baseX, baseY, baseZ = baseX or 0, baseY or 0, baseZ or 0
      if not home then home = { baseX, baseY, baseZ } end -- where it stood before it was first moved
    elseif mouseButton == "RightButton" and self.GetFacing and self.SetFacing then
      baseFacing = self:GetFacing() or 0
    else
      return
    end
    dragButton = mouseButton
    startX, startY = GetCursorPosition()
    dragger:Show()
  end)
  if resetButton and resetButton.HookScript then resetButton:HookScript("OnClick", resetPosition) end
  if model.HookScript then pcall(model.HookScript, model, "OnModelLoaded", function() if resetPending then resetPosition() end end) end
end

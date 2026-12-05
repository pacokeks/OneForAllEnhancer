local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local OFA, UI, noop, sticky = S.OFA, S.UI, S.noop, S.sticky

-- Native UI skin: the Gear Planner's list buttons, sliders, colour swatches and dropdown buttons.
-- 5d. Gear Planner: the row of list buttons ------------------------------------
-- "Suggested / Wishlist / Cheap Upgrades / BiS List" is a UI.ButtonRow starting 12 px in (UI/GearPlanner.lua:1224);
-- the row under it ends with "All", 32 px in from the pane's right edge (line 1524). The four buttons share the
-- room between them, so both rows end at the same place (Larry 2026-12-02). Done once the pane has a width (the
-- first time it is shown), after OneForAll's own layout of the row.
local origButtonRow = UI.ButtonRow
if type(origButtonRow) == "function" then
  function UI.ButtonRow(parent, buttons, widths, gap, x, y, ...)
    origButtonRow(parent, buttons, widths, gap, x, y, ...)
    local isListRow = type(widths) == "table" and #widths == 4 and widths[1] == 92 and widths[3] == 128
      and x == 12 and y == -10
    if not isListRow then return end
    local done
    local function widen()
      if done then return end
      local room = (parent:GetWidth() or 0) - x - 32
      if room <= 0 then return end
      local used = gap * (#buttons - 1)
      for _, b in ipairs(buttons) do used = used + (b:GetWidth() or 0) end
      local extra = (room - used) / #buttons
      if extra > 0 then
        for _, b in ipairs(buttons) do b:SetWidth((b:GetWidth() or 0) + extra) end
      end
      done = true
    end
    widen()
    if not done and parent.HookScript then
      parent:HookScript("OnShow", function() if C_Timer and C_Timer.After then C_Timer.After(0, widen) else widen() end end)
    end
  end
end

-- 6. Sliders ------------------------------------------------------------------
-- Every slider in OneForAll 6.7.1 is made by UI.Slider (10 call sites: UI/QoL.lua x6, UI/Settings.lua, UI/MapButton.lua,
-- UI/RunTracker.lua; no other "Slider" frame exists). OneForAll's slider keeps its behaviour (steps, wheel, onChange);
-- its gold track goes and Blizzard's minimal slider art comes: track, diamond thumb, a stepper arrow on each side
-- (atlases and sizes from Blizzard_SharedXML/Shared/Slider/MinimalSlider.xml).
local origSlider = UI.Slider
if type(origSlider) == "function" then
  function UI.Slider(parent, w, minV, maxV, step, onChange)
    local s = origSlider(parent, w, minV, maxV, step, onChange)
    for _, c in ipairs({ s:GetChildren() }) do c:Hide() end -- its track frame (the gold fill is drawn on it)
    local left, right, mid = s:CreateTexture(nil, "BACKGROUND"), s:CreateTexture(nil, "BACKGROUND"), s:CreateTexture(nil, "BACKGROUND")
    left:SetAtlas("Minimal_SliderBar_Left", true); left:SetPoint("LEFT")
    right:SetAtlas("Minimal_SliderBar_Right", true); right:SetPoint("RIGHT")
    mid:SetAtlas("_Minimal_SliderBar_Middle", true)
    mid:SetPoint("TOPLEFT", left, "TOPRIGHT"); mid:SetPoint("TOPRIGHT", right, "TOPLEFT")
    local thumb = s:GetThumbTexture()
    if thumb then thumb:SetAtlas("Minimal_SliderBar_Button", true) end
    local function stepper(atlas, bw, bh, dir)
      local b = CreateFrame("Button", nil, s); b:SetSize(bw, bh)
      local t = b:CreateTexture(nil, "BACKGROUND"); t:SetAtlas(atlas, true); t:SetPoint("CENTER")
      b:SetScript("OnClick", function()
        local lo, hi = s:GetMinMaxValues()
        s:SetValue(math.max(lo, math.min(hi, (s:GetValue() or lo) + dir * step)))
      end)
      return b
    end
    stepper("Minimal_SliderBar_Button_Left", 11, 19, -1):SetPoint("RIGHT", s, "LEFT", -4, 0)
    stepper("Minimal_SliderBar_Button_Right", 9, 18, 1):SetPoint("LEFT", s, "RIGHT", 4, 0)
    return s
  end
end

-- 7. Colour swatches ----------------------------------------------------------
-- OneForAll's two colour pickers (UI/QoL.lua info bar colour, UI/Settings.lua colorRow) are a GoldButton with no text
-- and no icon, with a wide colour chip made on it right after. On the red button art that read as a stretched box.
-- Blizzard's swatch instead: a small square of the colour with a white edge, no button plate.
local origGoldButton = UI.GoldButton
if type(origGoldButton) == "function" then
  -- Blizzard's dropdown (WowStyle1DropdownTemplate, Mainline/MenuTemplates.xml) on one of OneForAll's buttons: the
  -- dark text holder (8 px over the button's edges, as there), the arrow button on the right, white text, no plate.
  S.dropdownLook = function(b)
    if b._nativeDropdown then return end
    b._nativeDropdown = true
    for _, region in ipairs({ b:GetRegions() }) do
      if region.GetObjectType and region:GetObjectType() == "Texture" then sticky(region) end
    end
    local holder = b:CreateTexture(nil, "BACKGROUND")
    holder:SetAtlas("common-dropdown-textholder")
    holder:SetPoint("TOPLEFT", -8, 7); holder:SetPoint("BOTTOMRIGHT", 8, -9)
    local arrow = b:CreateTexture(nil, "OVERLAY")
    arrow:SetAtlas("common-dropdown-a-button", true); arrow:SetPoint("RIGHT", 1, -3)
    local label = b._label or b.text
    if label then
      label:SetTextColor(1, 1, 1); label.SetTextColor = noop -- OneForAll re-colours it on every state change
      -- Left justified, 8 px in, as Blizzard's dropdown text is (WowStyle1DropdownTemplate Text: TOPLEFT x = 8,
      -- justifyH LEFT), and ending before the arrow; OneForAll centres its button text (Larry 2026-12-02: "all
      -- dropdowns should be left justified")
      label:ClearAllPoints()
      label:SetPoint("LEFT", b, "LEFT", 8, 0); label:SetPoint("RIGHT", b, "RIGHT", -22, 0)
      if label.SetJustifyH then label:SetJustifyH("LEFT") end
      if label.SetWordWrap then label:SetWordWrap(false) end
      -- OneForAll places the text again on every press and release, centred and 1 px off while pressed
      -- (UI/Widgets.lua:364-371): it stays where it is put here
      label.ClearAllPoints, label.SetPoint = noop, noop
    end
  end
  function UI.GoldButton(parent, text, w, h, icon, ...)
    -- Blizzard's panel button is 22 high; OneForAll makes 51 of its buttons 18 or 20 (counted over all its files)
    if type(h) == "number" and h >= 18 and h < 22 then h = 22 end
    local b = origGoldButton(parent, text, w, h, icon, ...)
    b._goldButton = true
    -- the Gear Planner's "Reset" is made right after its character model, on the same panel: the model's controls
    -- are added here and their reset runs this button
    if type(parent) == "table" and parent.GetChildren and text == ((OFA.L and OFA.L["Reset"]) or "Reset") then
      for _, c in ipairs({ parent:GetChildren() }) do
        if c.GetObjectType and c:GetObjectType() == "DressUpModel" then
          S.addModelControls(c, b)
          -- OneForAll puts it in the panel's bottom right corner right after making it; centred under the weapon
          -- row instead (Larry 2026-12-02)
          local setPoint = b.SetPoint
          function b:SetPoint() setPoint(self, "BOTTOM", parent, "BOTTOM", 0, -2) end
        end
      end
    end
    if text ~= "" or icon ~= nil or type(w) ~= "number" then return b end
    -- only the two swatches (50 x 22 and 60 x 22): seven other buttons also start without text and get it later
    -- (dropdowns, a tab, popup buttons), all 110 wide or more
    if w > 60 then
      -- OneForAll's dropdowns (Settings: Language, profile) are such a button whose text ends in a grey "v".
      -- They get the look of Blizzard's dropdown (WowStyle1DropdownTemplate, Mainline/MenuTemplates.xml): the dark
      -- text holder and the arrow button on the right, white text, no "v".
      local setLabel = b.SetLabel
      function b:SetLabel(t)
        if type(t) == "string" then
          local plain, n = t:gsub("%s*|cff9d9d9dv|r$", "")
          if n > 0 then
            t = plain
            S.dropdownLook(self)
          end
        end
        return setLabel(self, t)
      end
      return b
    end
    for _, region in ipairs({ b:GetRegions() }) do
      if region.GetObjectType and region:GetObjectType() == "Texture" then sticky(region) end
    end
    local edge = b:CreateTexture(nil, "ARTWORK"); edge:SetSize(18, 18); edge:SetPoint("CENTER"); edge:SetColorTexture(1, 1, 1, 1)
    local hover = b:CreateTexture(nil, "HIGHLIGHT"); hover:SetSize(22, 22); hover:SetPoint("CENTER")
    hover:SetColorTexture(1, 0.82, 0, 0.5)
    -- the next texture made on it is the caller's colour chip: square, inside the white edge
    local create = b.CreateTexture
    function b:CreateTexture(...)
      self.CreateTexture = nil
      local chip = create(self, ...)
      local setSize = chip.SetSize
      function chip:SetSize() setSize(self, 14, 14) end
      return chip
    end
    return b
  end
end

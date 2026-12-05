local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local OFA, UI, sticky = S.OFA, S.UI, S.sticky

-- 4. Main window --------------------------------------------------------------
-- OneForAllFrame is Blizzard's BasicFrameTemplateWithInset with its art made see-through and OneForAll's own drawn
-- over it (decorateWindow in UI/MainFrame.lua, a file-local function). After it is built: the template's art back,
-- OneForAll's banner and lines out, Blizzard tabs.
function S.restyleWindow()
  local f = _G.OneForAllFrame
  if not f or f._nativeSkin then return end
  f._nativeSkin = true

  -- the template's own textures hang on the frame by name (Bg, TitleBg, InsetBg, the borders ...)
  local own = {}
  for k, v in pairs(f) do
    if type(k) == "string" and type(v) == "table" and type(v.GetObjectType) == "function" then
      local ok, kind = pcall(v.GetObjectType, v)
      if ok and kind == "Texture" and v:GetParent() == f then own[v] = true; v:SetAlpha(1) end
    end
  end
  -- the background of Blizzard's options window (SettingsFrameTemplate): FlatPanelBackgroundTemplate, a flat dark
  -- panel, placed with the same offsets, below the window's own level like there (frameLevel 0). The rock and marble
  -- backgrounds of BasicFrameTemplateWithInset, its streaks and the inset's inner border go.
  local flatOK, flat, metalFrame
  flatOK, flat = pcall(CreateFrame, "Frame", nil, f, "FlatPanelBackgroundTemplate")
  if flatOK and flat then
    -- at the offsets of this window's own background (BasicFrameTemplate Bg: 2, -21 and -2, 2). The options
    -- window's offsets (7, -18 and -3, 3) suit its thicker frame; here they left a see-through strip inside the
    -- left edge (seen 2026-12-02).
    flat:SetPoint("TOPLEFT", 2, -21); flat:SetPoint("BOTTOMRIGHT", -2, 2)
    flat:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1))
    -- The frame art itself. BasicFrameTemplateWithInset draws the older grey frame pieces; Blizzard's character
    -- window on Forever (PortraitFrameBaseTemplate) draws its frame as a nine-slice of the UI-Frame-Metal atlases,
    -- which is the bronze look there (Larry 2026-12-02: "match the native coloring on the character sheet"). The
    -- same atlases without the portrait corner are the layout "ButtonFrameTemplateNoPortrait", the one Blizzard's
    -- options window uses; it goes over the window, the template's own border and title-bar pieces are hidden,
    -- and the background takes that layout's offsets (7, -18 and -3, 3). The title text and the close button are
    -- lifted above it, as Blizzard's title container and close button are.
    if NineSliceUtil and NineSliceUtil.ApplyLayoutByName then
      local nine = CreateFrame("Frame", nil, f)
      nine:SetAllPoints(f)
      if pcall(NineSliceUtil.ApplyLayoutByName, nine, "ButtonFrameTemplateNoPortrait") then
        metalFrame = nine
        for _, key in ipairs({ "TopLeftCorner", "TopRightCorner", "TopBorder", "BotLeftCorner", "BotRightCorner",
          "BottomBorder", "LeftBorder", "RightBorder", "TitleBg" }) do
          if type(f[key]) == "table" and f[key].Hide then f[key]:Hide() end
        end
        flat:ClearAllPoints(); flat:SetPoint("TOPLEFT", 7, -18); flat:SetPoint("BOTTOMRIGHT", -3, 3)
        local over = CreateFrame("Frame", nil, f)
        over:SetAllPoints(f); over:SetFrameLevel((nine:GetFrameLevel() or 1) + 5)
        if f.TitleText and f.TitleText.SetParent then f.TitleText:SetParent(over) end
        if f.CloseButton then f.CloseButton:SetFrameLevel((nine:GetFrameLevel() or 1) + 6) end
      else
        nine:Hide()
      end
    end
    for k, v in pairs(f) do
      if own[v] and (k == "Bg" or k == "InsetBg" or k == "TopTileStreaks" or k:find("^InsetBorder")) then v:Hide() end
    end
  end
  local name = UI.DISPLAY_NAME
  local bottomLeft, bottomRight -- the credit and the version
  for _, region in ipairs({ f:GetRegions() }) do
    local kind = region.GetObjectType and region:GetObjectType()
    if kind == "Texture" then
      if not own[region] and region ~= UI.brandLogo then
        sticky(region) -- banner picture, its shades, the rounded background, the line under the tabs
      end
    elseif kind == "FontString" and region ~= f.TitleText and region:GetText() == name then
      region:ClearAllPoints(); region:SetPoint("TOPLEFT", f, "TOPLEFT", 74, -36) -- the name: below the title bar
    elseif kind == "FontString" and region ~= f.TitleText then
      -- credit and version sit 4 px above the window's bottom edge, on Blizzard's border: up 5 px, clear of it
      local point, rel, relPoint, x, y = region:GetPoint(1)
      if type(point) == "string" and point:find("^BOTTOM") and rel == f then
        -- the lift clears Blizzard's thicker bottom border
        local lift = 5
        region:ClearAllPoints()
        if point == "BOTTOMLEFT" then bottomLeft = region elseif point == "BOTTOMRIGHT" then bottomRight = region end
        region:SetPoint(point, rel, relPoint, x, (y or 0) + lift)
      end
    end
  end
  -- The window's bottom row (Larry 2026-12-02), in place of OneForAll's "made by Smoergi" at the left, its version
  -- at the right and the footer line of the Settings page: at the left the credit and the version together, at the
  -- right the invitation, shortened (then swapped, see below). Each stays where OneForAll anchors that corner's text.
  if bottomLeft and bottomRight then
    -- (swapped the same day: the invitation at the left, credit and version at the right)
    local credit = "Made by Smoergi - " .. (bottomRight:GetText() or "")
    bottomRight:SetText(credit)
    -- The invitation is not in the window's bottom row after all: it sits on the Settings page, under the left
    -- column's last box (Larry 2026-12-02; see addSwitch). The bottom row's left text is empty and hidden.
    bottomLeft:SetText(""); bottomLeft:Hide()
  end
  -- OneForAll's header picture (Assets/header_banner: the griffin and the city at sunset) also in the native look
  -- (Larry 2026-12-02), in the band between Blizzard's title bar and the tabs: from 22 px to 84 px down, inside the
  -- frame's side borders. OneForAll shows it 76 px high over the window's top; here it is 62, so the same width
  -- shows with a little cut off its top and bottom. As there, it is dark behind the logo and name on the left
  -- (solid for 150 px, then fading out over 240) so they stay readable.
  local art = f:CreateTexture(nil, "BORDER")
  art:SetTexture((UI.ASSET_ROOT or "") .. "header_banner")
  -- Lower than the band (Larry, same day): down to the bottom of the tab row (84 + 31 = 115 px), behind the tabs,
  -- the whole picture, and fading into the window's background over its last 45 px (the shade below).
  if metalFrame then -- inside the metal frame's thicker sides and under its title bar, to the same bottom line
    art:SetPoint("TOPLEFT", f, "TOPLEFT", 7, -20); art:SetPoint("TOPRIGHT", f, "TOPRIGHT", -3, -20); art:SetHeight(95)
  else
    art:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -22); art:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -22); art:SetHeight(93)
  end
  local solid = f:CreateTexture(nil, "BORDER", nil, 1)
  solid:SetColorTexture(0.05, 0.045, 0.04, 1)
  solid:SetPoint("TOPLEFT", art, "TOPLEFT"); solid:SetPoint("BOTTOMLEFT", art, "BOTTOMLEFT"); solid:SetWidth(150)
  local fade = f:CreateTexture(nil, "BORDER", nil, 1)
  fade:SetPoint("TOPLEFT", solid, "TOPRIGHT"); fade:SetPoint("BOTTOMLEFT", solid, "BOTTOMRIGHT"); fade:SetWidth(240)
  fade:SetColorTexture(1, 1, 1, 1)
  if not (fade.SetGradient and CreateColor
      and pcall(fade.SetGradient, fade, "HORIZONTAL", CreateColor(0.05, 0.045, 0.04, 1), CreateColor(0.05, 0.045, 0.04, 0))) then
    fade:Hide()
  end
  local shade = f:CreateTexture(nil, "BORDER", nil, 2)
  shade:SetPoint("BOTTOMLEFT", art, "BOTTOMLEFT"); shade:SetPoint("BOTTOMRIGHT", art, "BOTTOMRIGHT"); shade:SetHeight(45)
  shade:SetColorTexture(1, 1, 1, 1)
  if not (shade.SetGradient and CreateColor
      and pcall(shade.SetGradient, shade, "VERTICAL", CreateColor(0.04, 0.04, 0.04, 1), CreateColor(0.04, 0.04, 0.04, 0))) then
    shade:Hide()
  end
  if UI.brandLogo then
    UI.brandLogo:ClearAllPoints(); UI.brandLogo:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -30); UI.brandLogo:SetSize(44, 44)
  end
  if f.TitleText then
    f.TitleText:ClearAllPoints(); f.TitleText:SetPoint("TOP", f, "TOP", 0, -5); f.TitleText:Show()
    f.TitleText:SetText(name) -- the name only; OneForAll's title also carries "- made by Smoergi" (still at the bottom left)
  end
  if f.CloseButton then f.CloseButton:Show() end

  -- While the window is being scaled with its corner grip, a tooltip at the grip shows the size, just the number
  -- ("99%"), following the drag (Larry 2026-12-02). OneForAll's grip only has its hover tooltip, whose size line is
  -- written once when the mouse enters. The grip is the 16 x 16 button in the window's bottom right corner
  -- (createResizeGrip in UI/MainFrame.lua).
  for _, c in ipairs({ f:GetChildren() }) do
    local point = c:GetPoint(1)
    local w, h = c:GetSize()
    if point == "BOTTOMRIGHT" and c.GetObjectType and c:GetObjectType() == "Button"
        and w and h and math.abs(w - 16) < 0.5 and math.abs(h - 16) < 0.5 then
      local watcher = CreateFrame("Frame", nil, c); watcher:Hide()
      local shown
      watcher:SetScript("OnUpdate", function(self)
        if not (IsMouseButtonDown and IsMouseButtonDown("LeftButton")) then
          self:Hide(); GameTooltip:Hide()
          return
        end
        -- Every 1 % step is taken (Larry 2026-12-02: "it jumps 2% a lot"). OneForAll's own drag (UI/MainFrame.lua
        -- createResizeGrip) rounds the size to whole per cent and then only applies it when it differs from the
        -- current one by ">= 0.01"; two neighbouring sizes differ by 0.01 less a rounding error about half the
        -- time, so that step was skipped and the next one was 2 %. The same size is worked out here (cursor to the
        -- window's left edge, over the window's own width) and applied through OneForAll's public SetWindowScale
        -- as soon as it is half a per cent away; OneForAll's drag then finds nothing left to do.
        local cursorX = GetCursorPosition and GetCursorPosition()
        local left, own = f:GetLeft(), f:GetWidth()
        local parentScale = UIParent and UIParent:GetEffectiveScale()
        if cursorX and left and own and own > 0 and parentScale and parentScale > 0 and OFA.SetWindowScale then
          local wide = cursorX - left * f:GetEffectiveScale()
          if wide > 0 then
            local size = math.floor(wide / (own * parentScale) * 100 + 0.5) / 100
            size = math.max(0.6, math.min(1.4, size)) -- OneForAll's own limits (MIN_SCALE, MAX_SCALE)
            if math.abs(size - (f:GetScale() or 1)) > 0.005 then OFA:SetWindowScale(size) end
          end
        end
        local percent = math.floor((f:GetScale() or 1) * 100 + 0.5)
        -- At the mouse, not at the grip (Larry, same day): the grip's own mouse-leave handler hides the tooltip as
        -- soon as the cursor runs ahead of the grip during a drag, so it is also put back whenever it is gone.
        if percent ~= shown or not GameTooltip:IsShown() then
          shown = percent
          GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR_RIGHT")
          GameTooltip:SetText(percent .. "%", 1, 0.82, 0); GameTooltip:Show()
        end
      end)
      c:HookScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then shown = nil; watcher:Show() end
      end)
      -- OneForAll's hover tooltip on the grip ("Resize window / Drag to scale ... / Current size") is not needed
      -- (Larry 2026-12-02): the grip no longer opens one, and so has none to close when the mouse leaves.
      c:SetScript("OnEnter", nil); c:SetScript("OnLeave", nil)
    end
  end

  S.windowButtons(f)
end

-- The window is built inside these calls (createUI in UI/MainFrame.lua is file-local); restyle right after.
for _, method in ipairs({ "ToggleUI", "OpenPanel", "SetWindowScale" }) do
  local orig = OFA[method]
  if type(orig) == "function" then
    OFA[method] = function(...)
      local a, b, c = orig(...)
      S.restyleWindow()
      return a, b, c
    end
  end
end
-- and for any other way in: the window's build ends with UI.LayoutTabs
local origLayoutTabs = UI.LayoutTabs
if type(origLayoutTabs) == "function" then
  function UI.LayoutTabs(...)
    local a = origLayoutTabs(...)
    local f = _G.OneForAllFrame
    if f and f._tabsFill then
      S.fillTabs(f) -- OneForAll just laid them out again (a tab shown, hidden or moved), leaving its Settings gap
    elseif f and not f._nativeSkin and C_Timer and C_Timer.After then
      C_Timer.After(0, S.restyleWindow)
    end
    return a
  end
end

local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local OFA, UI, noop = S.OFA, S.UI, S.noop

-- 2. Blizzard controls stay Blizzard -----------------------------------------
-- OneForAll turns UICheckButtonTemplate boxes into switches and UIPanelScrollFrameTemplate bars into thin lines here.
-- UIPanelScrollBarTemplate has arrows and a thumb but no track of its own; it gets the art of Blizzard's
-- MinimalScrollBar (below).
local function nativeTrack(bar)
  if type(bar) ~= "table" or bar._nativeTrack or not bar.CreateTexture then return end
  bar._nativeTrack = true
  -- The look of Blizzard's MinimalScrollBar instead (Larry 2026-12-02, matching the character window's stats pane,
  -- which uses it: Camelot/CharacterFrame.xml CharacterStatsPaneScrollBoxTemplate; atlases from
  -- Blizzard_SharedXML/Shared/Scroll/MinimalScrollBar.xml): a thin track, small arrows, a slim rounded thumb. The
  -- bar stays OneForAll's UIPanelScrollBarTemplate slider, so only its art changes.
  local top = bar:CreateTexture(nil, "BACKGROUND")
  top:SetAtlas("minimal-scrollbar-track-top", true); top:SetPoint("TOP", bar, "TOP")
  local bottom = bar:CreateTexture(nil, "BACKGROUND")
  bottom:SetAtlas("minimal-scrollbar-track-bottom", true); bottom:SetPoint("BOTTOM", bar, "BOTTOM")
  local middle = bar:CreateTexture(nil, "BACKGROUND")
  middle:SetAtlas("!minimal-scrollbar-track-middle", true); middle:SetVertTile(true)
  middle:SetPoint("TOPLEFT", top, "BOTTOMLEFT"); middle:SetPoint("BOTTOMRIGHT", bottom, "TOPRIGHT")
  -- the thumb: the slider moves its own thumb texture, which stays as the 18 wide grab area but draws nothing;
  -- Blizzard's three thumb pieces ride on it, centred
  local thumb = bar.ThumbTexture or (bar.GetThumbTexture and bar:GetThumbTexture())
  if thumb then
    thumb:SetColorTexture(0, 0, 0, 0)
    local tTop = bar:CreateTexture(nil, "OVERLAY")
    tTop:SetAtlas("minimal-scrollbar-small-thumb-top", true); tTop:SetPoint("TOP", thumb, "TOP")
    local tEnd = bar:CreateTexture(nil, "OVERLAY")
    tEnd:SetAtlas("minimal-scrollbar-small-thumb-bottom", true); tEnd:SetPoint("BOTTOM", thumb, "BOTTOM")
    local tMid = bar:CreateTexture(nil, "OVERLAY")
    tMid:SetAtlas("minimal-scrollbar-small-thumb-middle", true)
    tMid:SetPoint("TOPLEFT", tTop, "BOTTOMLEFT"); tMid:SetPoint("BOTTOMRIGHT", tEnd, "TOPRIGHT")
    -- As long as the share of the list in view, like Blizzard's (its scroll bar sizes the thumb by the visible
    -- extent, at least 23: MinimalScrollBar minThumbExtent); OneForAll's knob was always 24 high (Larry 2026-12-02:
    -- "the slide part is longer on native Blizzard")
    local view = bar:GetParent()
    local function fitThumb()
      local range = view and view.GetVerticalScrollRange and view:GetVerticalScrollRange() or 0
      local seen, track = view and view:GetHeight() or 0, bar:GetHeight() or 0
      if seen > 0 and track > 0 then thumb:SetHeight(math.max(23, math.min(track, track * seen / (seen + range)))) end
    end
    if view and view.HookScript then
      view:HookScript("OnScrollRangeChanged", fitThumb); view:HookScript("OnSizeChanged", fitThumb)
    end
    bar:HookScript("OnShow", fitThumb); bar:HookScript("OnSizeChanged", fitThumb)
    fitThumb()
    -- Lights up under the mouse and while dragged, with Blizzard's -over / -down thumb art (MinimalScrollBar.lua
    -- OnButtonStateChanged; Larry 2026-12-02). The thumb is a slider texture, not a button, so the bar watches the
    -- cursor itself and only swaps art when the state changes.
    local held, state = false, "up"
    local function over()
      local x, y = GetCursorPosition()
      local s = bar:GetEffectiveScale()
      local l, r, t, b = thumb:GetLeft(), thumb:GetRight(), thumb:GetTop(), thumb:GetBottom()
      if not (l and s and s > 0) then return false end
      x, y = x / s, y / s
      return x >= l and x <= r and y >= b and y <= t
    end
    local function paint()
      local now = held and "down" or (over() and "over") or "up"
      if now == state then return end
      state = now
      local suffix = now == "up" and "" or "-" .. now
      tTop:SetAtlas("minimal-scrollbar-small-thumb-top" .. suffix, true)
      tEnd:SetAtlas("minimal-scrollbar-small-thumb-bottom" .. suffix, true)
      tMid:SetAtlas("minimal-scrollbar-small-thumb-middle" .. suffix, true)
    end
    bar:HookScript("OnMouseDown", function() held = over() paint() end)
    bar:HookScript("OnMouseUp", function() held = false paint() end)
    bar:HookScript("OnHide", function() held = false paint() end)
    bar:HookScript("OnUpdate", paint)
  end
  -- the arrows: Blizzard's 17 x 11 minimal arrows, with their hover and pressed art, 6 px off the track's ends
  -- (Blizzard's track starts 8 px past its arrow; OneForAll's buttons touched the bar, seen 2026-12-02). Disabled
  -- (at the list's top or end) they are only greyed, as Blizzard's are (DesaturateIfDisabled), not dimmed.
  for key, art in pairs({ ScrollUpButton = "minimal-scrollbar-arrow-top", ScrollDownButton = "minimal-scrollbar-arrow-bottom" }) do
    local b = bar[key]
    if b and b.SetNormalAtlas then
      b:SetSize(17, 11)
      b:ClearAllPoints()
      if key == "ScrollUpButton" then b:SetPoint("BOTTOM", bar, "TOP", 0, 6) else b:SetPoint("TOP", bar, "BOTTOM", 0, -6) end
      -- The template's own button textures crop to the middle of their art (UIPanelScrollBarButton: TexCoords
      -- 0.2-0.8 x 0.25-0.75), which zoomed the arrow in: same atlas, size and scale as Blizzard's (measured in game
      -- 2026-12-02), yet thicker heads (Larry: "native arrow heads are thinner"). So they draw nothing, and one
      -- fresh texture shows the arrow the way Blizzard's stepper does (MinimalScrollBar.lua OnButtonStateChanged):
      -- pressed, hover or normal art at the atlas's own size, greyed when disabled.
      for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }) do
        local t = b[get] and b[get](b); if t then t:SetAlpha(0) end
      end
      local arrow = b:CreateTexture(nil, "BACKGROUND")
      arrow:SetPoint("CENTER")
      local function show()
        local on = b:IsEnabled()
        local name = not on and art or (b:GetButtonState() == "PUSHED" and art .. "-down")
          or (b:IsMouseOver() and art .. "-over") or art
        arrow:SetAtlas(name, true); arrow:SetDesaturated(not on)
      end
      for _, ev in ipairs({ "OnEnter", "OnLeave", "OnMouseDown", "OnMouseUp", "OnEnable", "OnDisable", "OnShow" }) do
        b:HookScript(ev, function() if C_Timer and (ev == "OnMouseUp" or ev == "OnMouseDown") then C_Timer.After(0, show) end show() end)
      end
      show()
    end
  end
  -- A bar in the window's bottom right corner ends above the resize grip (Larry 2026-12-02: the down arrow of the
  -- Settings bar ran into it). The grip is 16 px square, 9 px in from the corner (UI/MainFrame.lua
  -- createResizeGrip), so its top is 25 px above the window's bottom edge; the down arrow (16 high, hung under the
  -- bar) stops 2 px above that. OneForAll's own thin bar has no arrows and never reached the grip. Measured when
  -- the bar is shown and when its scroll frame changes size; bars elsewhere are left alone.
  local sf = bar:GetParent()
  if not sf or not sf.GetBottom or not bar.GetNumPoints then return end
  local function clearGrip()
    local win = _G.OneForAllFrame
    local winRight, winBottom = win and win:GetRight(), win and win:GetBottom()
    local barRight, sfBottom = bar:GetRight(), sf:GetBottom()
    if not (winRight and winBottom and barRight and sfBottom) or barRight < winRight - 40 then return end
    local lift = (winBottom + 27) - sfBottom
    if lift <= 0 then return end
    for i = 1, bar:GetNumPoints() do
      local point, rel, relPoint, x = bar:GetPoint(i)
      if point == "BOTTOMLEFT" and rel == sf then bar:SetPoint(point, rel, relPoint, x or 0, 16 + lift) end
    end
  end
  local function later() if C_Timer and C_Timer.After then C_Timer.After(0, clearGrip) else clearGrip() end end
  bar:HookScript("OnShow", later); sf:HookScript("OnSizeChanged", later)
  later()
end
function OFA.SkinBlizz(f)
  if type(f) == "table" and f.GetObjectType then
    local kind = f:GetObjectType()
    if kind == "CheckButton" and not f.Paint then f.Paint = noop
    elseif kind == "ScrollFrame" then nativeTrack(f.ScrollBar)
    elseif kind == "DropdownButton" and f.Text and f.Arrow then
      -- WowStyle1DropdownTemplate hangs its text 8 px under the top, the middle of its own 25 px height; the
      -- Enhancer pages make it 22 high, which left the text low in the box (Larry 2026-12-04). Held by the
      -- middle instead, it sits right at any height.
      f.Text:ClearAllPoints()
      f.Text:SetPoint("LEFT", f, "LEFT", 8, 0); f.Text:SetPoint("RIGHT", f.Arrow, "LEFT", 0, 3) -- the arrow hangs 3 px under the middle
      -- the same letters as OneForAll's other dropdowns (Larry 2026-12-04, two shots side by side): its button
      -- text is its GameFontNormal text at 12 (UI/Widgets.lua GoldButton), white under the dropdown look
      if OFA.NewFS then
        local probe = OFA.NewFS(f, nil, "OVERLAY", "GameFontNormal")
        local font, _, flags = probe:GetFont()
        probe:Hide()
        if font then f.Text:SetFont(font, 12, flags); f.Text:SetTextColor(1, 1, 1) end
      end
    end
  end
  return f
end
UI.SlimScrollBar = noop
-- scroll frames that reach the toolkit without passing SkinBlizz get the track here
for _, name in ipairs({ "PlaceScrollBar", "AutoHideScrollBar" }) do
  local orig = UI[name]
  if type(orig) == "function" then
    UI[name] = function(sf, ...)
      if type(sf) == "table" then nativeTrack(sf.ScrollBar) end
      return orig(sf, ...)
    end
  end
end
function UI.SkinBlizzButton(b) return b end -- UIPanelButtonTemplate buttons keep their own look

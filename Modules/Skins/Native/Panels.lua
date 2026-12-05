local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local UI, TOOLTIP_BORDER, BUTTON_UP, BUTTON_DOWN, BUTTON_HIGHLIGHT, PW, PH, STUB, TREE_TOP_EXTRA, raw = S.UI, S.TOOLTIP_BORDER, S.BUTTON_UP, S.BUTTON_DOWN, S.BUTTON_HIGHLIGHT, S.PW, S.PH, S.STUB, S.TREE_TOP_EXTRA, S.raw

-- Native UI skin: popups, section boxes and menus.
-- 3. Popups -------------------------------------------------------------------
-- OneForAll draws its thin gold window line here, for the main window and every popup.
local origWindowFrame = UI.WindowFrame
if type(origWindowFrame) == "function" then
  function UI.WindowFrame(deco, frame, ...)
    if frame == _G.OneForAllFrame or frame == UI.mainWindow then return STUB end -- Blizzard's own frame art comes back
    local bd = CreateFrame("Frame", nil, deco, "BackdropTemplate")
    bd:SetPoint("TOPLEFT", frame, "TOPLEFT", -3, 3); bd:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 3, -3)
    bd:SetBackdrop({ edgeFile = TOOLTIP_BORDER, edgeSize = 16 })
    bd:SetBackdropBorderColor(0.8, 0.8, 0.8, 1)
    return STUB
  end
end

-- 3b. Section boxes -----------------------------------------------------------
-- Blizzard's options window has no boxes around its groups: a title, a divider, the rows on the flat background.
-- OneForAll frames its groups with UI.FramedPanel, the same call it uses for popups. A section is a panel inside
-- the main window that cannot be dragged; popups hang on UIParent, are movable or carry _ofaNoBG, and keep theirs.
local function isSection(f)
  local win = UI.mainWindow
  if not win or type(f) ~= "table" or f._ofaNoBG or (f.IsMovable and f:IsMovable()) then return false end
  -- a panel that lies over other content (the Wishlist overview) is marked by its maker and keeps its background
  if f._nativeSkinKeepFrame then return false end
  -- the three talent tree panels keep their frame (Larry 2026-12-01): the only panels 483 high (TalentPlanner.lua:716)
  local h = f.GetHeight and f:GetHeight()
  if type(h) == "number" and math.abs(h - 483) < 0.5 then return false end
  local p = f.GetParent and f:GetParent()
  for _ = 1, 40 do
    if not p or p._ofaNoBG then return false end
    if p == win then return true end
    p = p.GetParent and p:GetParent()
  end
  return false
end
-- Talent Trees: with the text strip over the trees gone (see nativeTalentTrees) each tree's box reaches up into
-- its place, so Blizzard's tree header fits at its own size (Larry 2026-12-04: "extend the top to fit it like
-- normal"). The strip lay 26 px over the trees (TalentPlanner.lua: header at -74, trees at -100). Everything in
-- a tree hangs from the tree panel's top left (talents, lines, picture), so the panel itself stays as it is and
-- its box is drawn on a taller frame behind it.
local function isTreePanel(f)
  local h = type(f) == "table" and f.GetHeight and f:GetHeight()
  return type(h) == "number" and math.abs(h - 483) < 0.5 and not f._ofaNoBG and not (f.IsMovable and f:IsMovable())
end
local openingDropDown, dropDownMenu
local openingCascade, cascadeMenu
local origFramedPanel = UI.FramedPanel
if type(origFramedPanel) == "function" then
  function UI.FramedPanel(f, ...)
    if openingDropDown and not dropDownMenu then dropDownMenu = f end -- see below
    -- The first level of OneForAll's cascade menu (UI.OpenCascadeMenu, UI/Widgets.lua) is made once, on its first
    -- opening, and hangs by the right edges 2 px under its button on every showing. Under a button with the
    -- dropdown look it hangs as the plain menu does below: left edges together, under the box.
    if openingCascade and not cascadeMenu then
      cascadeMenu = f
      local setPoint = f.SetPoint
      function f:SetPoint(point, anchor, relPoint, x, y, ...)
        if point == "TOPRIGHT" and relPoint == "BOTTOMRIGHT" and type(anchor) == "table" and anchor._nativeDropdown then
          return setPoint(self, "TOPLEFT", anchor, "BOTTOMLEFT", -5, -8)
        end
        return setPoint(self, point, anchor, relPoint, x, y, ...)
      end
    end
    -- The three boxes of the Professions overview (UI/Professions.lua:142-162, each framed right after it is
    -- placed): "Trade hub" hangs 10 px under "How it works" and the rewards box starts 12 px right of them (407 px
    -- in, beside 395 px wide boxes). 8 px under and 10 px beside instead (Larry 2026-12-02). They are told by
    -- exactly those offsets.
    local point, _, relPoint, x, y = f:GetPoint(1)
    if point == "TOPLEFT" and relPoint == "BOTTOMLEFT" and x == 0 and y == -10 and f:GetWidth() == 395 then
      local _, above = f:GetPoint(1)
      f:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -8)
    elseif point == "TOPLEFT" and relPoint == "TOPLEFT" and x == 407 and y == -72 then
      local _, parent = f:GetPoint(1)
      f:SetPoint("TOPLEFT", parent, "TOPLEFT", 405, -72)
    end
    if isSection(f) then return STUB end
    if isTreePanel(f) and f.GetParent and f:GetParent() then
      -- one box for the three trees, as the game's talent window has (Larry 2026-12-04: "the trees should touch
      -- sides like native"): made with the first tree, laid over all three by nativeTalentTrees
      local page = f:GetParent()
      local shell = page._nativeTreesShell
      if not shell then
        shell = CreateFrame("Frame", nil, page)
        shell:SetPoint("TOPLEFT", f, "TOPLEFT", 0, TREE_TOP_EXTRA); shell:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT")
        shell:SetFrameLevel(f:GetFrameLevel())
        page._nativeTreesShell = shell
        shell._extra = TREE_TOP_EXTRA -- read by the talent code at the end of the file, which cannot see this local
        -- the box's border is the game's own talent frame (Larry 2026-12-04: "swap the border for Blizzard's
        -- talent frame art"): BackgroundBorder, atlas Talents-inner-frame-c60, laid 2 px out at the sides and 4 px
        -- out at top and bottom of the picture (Blizzard_ClassTalentsFrame.xml). The atlas is 170 x 170 with
        -- 40 px slice margins (wago.tools UiTextureAtlasElementSliceData, branch wowf), so it stretches cleanly.
        -- Without that atlas the box keeps OneForAll's thin line.
        if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Talents-inner-frame-c60") then
          local back = shell:CreateTexture(nil, "BACKGROUND")
          back:SetAllPoints(); back:SetColorTexture(0.045, 0.045, 0.055, 0.96) -- UI.FramedPanel's own dark fill
          local border = shell:CreateTexture(nil, "OVERLAY")
          border:SetAtlas("Talents-inner-frame-c60")
          border:SetPoint("TOPLEFT", -2, 4); border:SetPoint("BOTTOMRIGHT", 2, -4)
          shell._frameArt = true
          shell._bg = STUB
        else
          shell._bg = origFramedPanel(shell, ...)
        end
      end
      f:SetFrameLevel(f:GetFrameLevel() + 1) -- the box under the tree
      f._nativeTreeShell = shell
      return shell._bg
    end
    return origFramedPanel(f, ...)
  end
end
-- OneForAll hangs its one shared menu under a dropdown by the right edges, 2 px below the button
-- (UI.OpenDropDown in UI/Widgets.lua: TOPRIGHT to the owner's BOTTOMRIGHT). Under Blizzard's dropdown box, which
-- reaches 8 px past the button's sides and 9 px below it, that left the menu off to the left and over the box's
-- bottom (seen 2026-12-02). Under a button that got the dropdown look it hangs the usual way: left edges together,
-- below the box. The menu frame is file-local there; it is the first frame given to UI.FramedPanel while a menu
-- is being opened.
local origOpenCascadeMenu = UI.OpenCascadeMenu
if type(origOpenCascadeMenu) == "function" then
  function UI.OpenCascadeMenu(...)
    openingCascade = true
    local ok, err = pcall(origOpenCascadeMenu, ...)
    openingCascade = false
    if not ok then error(err, 0) end
  end
end
local origOpenDropDown = UI.OpenDropDown
if type(origOpenDropDown) == "function" then
  function UI.OpenDropDown(owner, ...)
    openingDropDown = true
    local ok, err = pcall(origOpenDropDown, owner, ...)
    openingDropDown = false
    if not ok then error(err, 0) end
    local menu = dropDownMenu
    local boxed = type(owner) == "table" and owner._nativeDropdown
    if menu and type(owner) == "table" and (boxed or owner._menuBelow) and menu.owner == owner and menu:IsShown() then
      -- (the Gear Planner's spec picker is bare text: its menu starts at its left edge 2 px below it, OneForAll's
      -- own distance)
      menu:ClearAllPoints()
      if boxed then menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", -5, -8)
      else menu:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2) end
      -- and no wider than its longest entry needs (tick 22 px before the text, 14 after), or the dropdown's box if
      -- that is wider: the menu came out far wider than its entries (seen 2026-12-02, about 95 px of empty space)
      local widest = 0
      local rows = { menu:GetChildren() }
      for _, row in ipairs(rows) do
        if row:IsShown() and type(row.text) == "table" and row.text.GetStringWidth then
          local measure = row.text.GetUnboundedStringWidth or row.text.GetStringWidth
          widest = math.max(widest, measure(row.text) or 0)
        end
      end
      if widest > 0 then
        local width = math.ceil(math.max(widest + 22 + 14 + 8, (owner:GetWidth() or 0) + (boxed and 10 or 0)))
        menu:SetWidth(width)
        for _, row in ipairs(rows) do
          if type(row.text) == "table" and row.SetWidth then row:SetWidth(width - 8) end
        end
      end
    end
  end
end
-- the darker band behind a Settings section's title (UI/Settings.lua section(): 0.09, 0.075, 0.05) goes with the box
local origSetBGColor = UI.SetBGColor
if type(origSetBGColor) == "function" then
  function UI.SetBGColor(t, r, g, b, a)
    if r == 0.09 and g == 0.075 and b == 0.05 then a = 0 end
    -- OneForAll's older flat button (makeButton in UI/Widgets.lua: dark fill, brown inset, four gold edge lines,
    -- gold hover), copied into file-locals at load so it cannot be replaced; its pieces are told apart by their
    -- colours, which nothing else uses. One live user in 6.7.1: "Share" in the quest sharing window. It gets
    -- Blizzard's panel button art, and the pressed art where OneForAll re-colours the fill on mouse down.
    if r == 0.075 and g == 0.065 and b == 0.050 then
      t:SetTexture(BUTTON_UP); t:SetTexCoord(0, PW / 128, 0, PH / 32)
      function t:SetColorTexture(cr)
        raw(self, "SetTexture")(self, (type(cr) == "number" and cr > 0.1) and BUTTON_DOWN or BUTTON_UP)
      end
      return t
    elseif r == 0.78 and g == 0.55 and b == 0.18 and a == 0.18 then
      t:SetTexture(BUTTON_HIGHLIGHT); t:SetTexCoord(0, PW / 128, 0, PH / 32); t:SetBlendMode("ADD")
      return t
    elseif (r == 0.30 and g == 0.22 and b == 0.10) or (r == 0.72 and g == 0.50 and b == 0.16 and a == 0.72) then
      a = 0
    end
    return origSetBGColor(t, r, g, b, a)
  end
end

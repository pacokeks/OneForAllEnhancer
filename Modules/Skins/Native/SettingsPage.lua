local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local UI, L = S.UI, S.L

-- Native UI skin: OneForAll's Settings page.
local function addSwitch(panel)
  local page
  for _, c in ipairs({ panel:GetChildren() }) do
    if c.GetObjectType and c:GetObjectType() == "ScrollFrame" and c.GetScrollChild then page = c:GetScrollChild() end
  end
  if not page then return end
  -- The section boxes are the page's child frames, hung from the page's TOPLEFT: the left column at x = 8, the right
  -- at 508, each 488 wide, 12 px apart both ways (UI/Settings.lua COL_X, COL_W, s:finish). Every box is placed again
  -- with 10 px between columns and 10 px between boxes (Larry 2026-12-02).
  local GAP = 10
  local left, right = {}, {}
  for _, child in ipairs({ page:GetChildren() }) do
    local point, rel, relPoint, x, y = child:GetPoint(1)
    if point == "TOPLEFT" and x and y and (rel == nil or rel == page) then
      local col = (x < 100) and left or right
      col[#col + 1] = { box = child, rel = rel, relPoint = relPoint, x = x, y = y }
    end
  end
  if #left == 0 then return end
  table.sort(left, function(a, b) return a.y > b.y end)
  table.sort(right, function(a, b) return a.y > b.y end)
  local topY, leftX = left[1].y, left[1].x

  -- The note at the end of the Profiles section runs to three rows; reworded to fit two (Larry 2026-12-02), and
  -- the box is shortened by the height the text loses. Only the English text is replaced: a translated note
  -- (OneForAll's L[...] returns another string) is left as it is.
  local PROFILE_NOTE = "A profile holds the Settings and Quality of Life options and the shown tabs. Window size and"
    .. " position, lists and collected data are not part of it. Switching reloads the interface."
  local PROFILE_NOTE_SHORT = "A profile holds Settings, Quality of Life options and shown tabs, not window size,"
    .. " position, lists or collected data. Switching reloads the interface."
  for _, c in ipairs(right) do
    for _, region in ipairs({ c.box:GetRegions() }) do
      if region.GetObjectType and region:GetObjectType() == "FontString" and region:GetText() == PROFILE_NOTE then
        local before = region:GetStringHeight() or 0
        region:SetText(PROFILE_NOTE_SHORT)
        -- whole pixels only: a text height is a fraction, and a box shortened by a fraction puts every box under
        -- it on a part pixel, where OneForAll's 1 px button lines can drop out (the top line of two "Default"
        -- buttons in the Window section was missing, seen 2026-12-02; taken to be this, not proven)
        local saved = math.floor(before - (region:GetStringHeight() or before) + 0.5)
        if saved > 0 then c.box:SetHeight((c.box:GetHeight() or 0) - saved) end
      end
    end
  end

  local box = left[1].box -- the column's width is read from its first box
  local function stack(col, x)
    local y = topY
    for _, c in ipairs(col) do
      c.box:ClearAllPoints(); c.box:SetPoint("TOPLEFT", page, "TOPLEFT", x, y)
      y = math.floor(y - (c.box:GetHeight() or 0) - GAP + 0.5) -- whole pixels, see the Profiles note above
    end
    return y -- where a further box of this column would start
  end
  local underLeft = stack(left, leftX)
  stack(right, leftX + (box:GetWidth() or 488) + GAP)

  -- The page's footer ("Like OneForAll or have an idea? ...") is the only text drawn on the page itself, one line
  -- under both columns. It carries the shortened invitation instead, centred under the left column's last box
  -- (Larry 2026-12-02): on the page, so it shows on Settings only and stays with that box when the page scrolls.
  for _, region in ipairs({ page:GetRegions() }) do
    if region.GetObjectType and region:GetObjectType() == "FontString" then
      region:SetText(L["Feedback and Suggestions are Always Welcome - Post on our Discord!"])
      region:ClearAllPoints(); region:SetPoint("TOPLEFT", page, "TOPLEFT", leftX, underLeft + 4)
      region:SetWidth(box:GetWidth() or 488); region:SetJustifyH("CENTER")
      -- A click on the line opens OneForAll's Discord popup, the one its Discord button opens (UI.ShowDiscord;
      -- Larry 2026-12-02). A text cannot take clicks, so a button the size of the words lies over it; the line
      -- turns gold under the mouse to show it can be clicked.
      if UI.ShowDiscord then
        local hit = CreateFrame("Button", nil, page)
        hit:SetSize((region:GetStringWidth() or 300) + 12, 18); hit:SetPoint("TOP", region, "TOP", 0, 3)
        local r, g, b = region:GetTextColor()
        hit:SetScript("OnClick", function() UI.ShowDiscord() end)
        hit:SetScript("OnEnter", function() region:SetTextColor(1, 0.82, 0) end)
        hit:SetScript("OnLeave", function() region:SetTextColor(r or 0.5, g or 0.5, b or 0.5) end)
      end
    end
  end
end

-- a page is built by its panel spec's create function the first time it is opened
for _, spec in ipairs(UI.panels or {}) do
  if spec.key == "settings" and type(spec.create) == "function" then
    local create = spec.create
    spec.create = function(...)
      local panel = create(...)
      if panel then pcall(addSwitch, panel) end
      return panel
    end
  end
end

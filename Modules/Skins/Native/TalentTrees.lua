local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local UI, TREE_DOWN, try, atlasInfo = S.UI, S.TREE_DOWN, S.try, S.atlasInfo

-- Native UI skin: the Talent Trees page in the look of the game's talent window.
-- Room over the trees for a top bar like the game's talent window has ("Unspent Talents", a divider; Larry
-- 2026-12-04: "move the Talent frames down so we can fit this stuff on the top"). The game's own band is 70 px on
-- a 1212 px window (ClassBackground starts 70 under Background's top); on OneForAll's 816 px that is 46. The
-- tops of the trees come down that far and their bottoms stay, so the row under them stays in the window
-- (Larry: "rescale these so your not pushing the bottom stuff out of frame"): each tree is drawn smaller, by
-- what is left of its height, and stays in the middle of its column.
-- left: where this tree's column starts on the page; column: its width (both nil: the tree's own place)
local TALENT_GRID_SCALE = 0.9
local function fitTree(f, left, column)
  local point, anchor, relPoint, x, y = f:GetPoint(1)
  if not (point and type(x) == "number" and type(y) == "number" and f:GetNumPoints() == 1) then return end
  local extra = f._nativeTreeShell and f._nativeTreeShell._extra or 0
  local full = f:GetHeight() + extra
  local scale = (full - TREE_DOWN) / full
  left, column = left or x, column or f:GetWidth()
  local px, py = left + (column - f:GetWidth() * scale) / 2, y - TREE_DOWN + extra * (1 - scale) -- the tree's top left on the page
  -- the header and its divider hang on a frame of the tree's size and place that stays as it is
  local host = CreateFrame("Frame", nil, f:GetParent())
  host:SetScale(scale); host:SetSize(f:GetWidth(), f:GetHeight())
  host:SetPoint(point, anchor, relPoint, px / scale, py / scale)
  host:SetFrameLevel(f:GetFrameLevel())
  f._nativeTreeHost = host
  -- the talents and their lines alone are drawn a bit smaller, around the middle of their grid, which leaves room
  -- over the first row and under the last (Larry 2026-12-04: "Scale JUST the icons a bit smaller which should
  -- give us some padding top and bottom"). The grid runs from 52 to 476 under the tree's top (TalentPlanner.lua:
  -- GRID_Y0 52, seven rows 64 apart, talents 40 high), its middle is 264.
  local grid = scale * TALENT_GRID_SCALE
  f:SetScale(grid)
  f:ClearAllPoints()
  f:SetPoint(point, anchor, relPoint, (px + f:GetWidth() / 2 * (scale - grid)) / grid, (py - 264 * (scale - grid)) / grid)
end

-- the planner's three tree panels: the children of its page that carry a title, a points line and a picture
local function nativeTalentTrees(panel)
  local trees, strip = {}
  for _, child in ipairs({ panel:GetChildren() }) do
    -- the text strip over the trees ("Level: 9  Available: 51  Spent: 0  Remaining: 51"; TalentPlanner's header,
    -- 816 x 22 with nothing in it but those four texts) is taken off (Larry 2026-12-04: "remove this - we are
    -- going to change how it looks and where its placed")
    if type(child) == "table" and not child.title and child.GetNumChildren and child:GetNumChildren() == 0
      and math.abs(child:GetWidth() - 816) < 1 and math.abs(child:GetHeight() - 22) < 1
      and select("#", child:GetRegions()) == 4 then
      child:Hide()
      strip = child
    end
    S.talentFooter(child)
    if type(child) == "table" and child.title and child.points and child.art then
      local _, _, _, x = child:GetPoint(1)
      trees[#trees + 1] = { frame = child, x = type(x) == "number" and x or #trees }
    end
  end
  if #trees ~= 3 then return end
  table.sort(trees, function(a, b) return a.x < b.x end)
  -- the shared box: from the first tree's left to the last tree's right, in three equal columns that touch, and
  -- up over the top bar's room, as the game's window has it: the bar lies on the dark top of the class picture
  -- inside the one border, and nothing but that border is drawn (Larry 2026-12-04, with a shot of the game's
  -- window: "like this with only an outside border")
  local first = trees[1].frame
  local shell = first._nativeTreeShell
  local point, anchor, relPoint, x, y = first:GetPoint(1)
  local left, column
  if shell and not shell._placed and point == "TOPLEFT" and type(y) == "number" then
    shell._placed = true
    left, column = x, (trees[3].x + trees[3].frame:GetWidth() - x) / 3
    shell._left, shell._column = left, column
    shell:ClearAllPoints()
    shell:SetPoint(point, anchor, relPoint, left, y + shell._extra)
    shell:SetSize(3 * column, first:GetHeight() + shell._extra)
    -- the game's upright line where two trees meet (Larry 2026-12-04, with a shot of it: "add these lines where
    -- the edges meet"): Talents-divider-vertical-c60, 2 x 468 on the game's 595 high picture, from 22 px under
    -- its top bar to 35 px over the bottom (DividerVerticalLeft/Right). The same shares of this box's height.
    local share = shell:GetHeight() / 595
    for i = 1, 2 do
      local line = shell:CreateTexture(nil, "ARTWORK")
      if atlasInfo("Talents-divider-vertical-c60") then line:SetAtlas("Talents-divider-vertical-c60") else line:SetColorTexture(0.5, 0.42, 0.3, 0.85) end
      line:SetSize(2, shell:GetHeight() - TREE_DOWN - (22 + 35) * share)
      line:SetPoint("TOP", shell, "TOPLEFT", i * column, -TREE_DOWN - 22 * share)
    end
  elseif shell then
    left, column = shell._left, shell._column
  end
  for index, tree in ipairs(trees) do
    if not tree.frame._nativeMovedDown then
      tree.frame._nativeMovedDown = true
      try(fitTree, tree.frame, left and left + (index - 1) * column, column)
    end
    try(S.nativeTreeHeader, tree.frame, index)
    try(S.nativeTreeArt, tree.frame, index, column)
  end
  if strip then try(S.nativeTalentBar, panel, strip, first) end
end

-- a page is built by its panel spec's create function the first time it is opened
for _, spec in ipairs(UI.panels or {}) do
  if spec.key == "talents" and type(spec.create) == "function" then
    local create = spec.create
    spec.create = function(...)
      local panel = create(...)
      if panel then try(nativeTalentTrees, panel) end
      return panel
    end
  end
end

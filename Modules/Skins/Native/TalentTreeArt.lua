local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local OFA, UI, TREE_TOP_EXTRA, atlasInfo = S.OFA, S.UI, S.TREE_TOP_EXTRA, S.atlasInfo

-- Talent Trees: Blizzard's own tree header and background ------------------------
-- (Larry 2026-12-04: "make the top of the OFA Talent tree look like native ui", "find the backgrounds also in the
-- blizzard files to use".) Both are read from the game's talent window for this client,
-- Blizzard_PlayerSpells/Camelot/ClassTalents (Blizzard_ClassTalentsFrame.xml / .lua, Blizzard_ClassTalentUtil.lua).

-- The game's talent background is one picture per class across all three trees (SpecializationVisuals:
-- "talent-background-<class>"). One tree shows its third of it at the file's own proportions (2046 x 1177 on this
-- client, wago.tools UiTextureAtlasMember, branch wowf), centred across and down, and what does not fit is cut
-- evenly: the sides when the tree is narrower than the third, top and bottom when it is wider (Larry 2026-12-04:
-- "center them clip the sides if they dont fit", "center vertically and horizontally").
-- Returns left, right, top, bottom texture coordinates.
local BACKGROUND_W, BACKGROUND_H = 2046, 1177
local function treeThird(info, index, w, h)
  local l, r, t, b = info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
  if not (l and r and t and b and w > 0 and h > 0) then
    return nil
  end
  local fileW, fileH = info.width, info.height
  if not (type(fileW) == "number" and type(fileH) == "number" and fileW > 0 and fileH > 0) then
    fileW, fileH = BACKGROUND_W, BACKGROUND_H
  end
  local fit = (w / h) / ((fileW / 3) / fileH) -- the tree's shape against the third's
  local across, down = math.min(1, fit), math.min(1, 1 / fit) -- the shares of the third that are shown
  local middle, half = (index - 0.5) / 3, across / 6
  return l + (r - l) * (middle - half), l + (r - l) * (middle + half),
    t + (b - t) * (0.5 - down / 2), t + (b - t) * (0.5 + down / 2)
end

-- column: the width of this tree's third of the shared box, when the trees have one (nativeTalentTrees)
function S.nativeTreeArt(p, index, column)
  if p._nativeTreeArt or type(p.art) ~= "table" or not p.art[1] or not p.art.veil then return end
  p._nativeTreeArt = true
  local shell = column and p._nativeTreeShell
  local bg, artW, artH
  if shell then
    -- the picture fills this tree's third of the box, so the three pictures meet (3 px in at the box's own edges)
    -- under the game's frame the picture fills the box, as in the game; under OneForAll's line it stays 3 px in
    local inset = shell._frameArt and 0 or 3
    local left, right = (index - 1) * column + (index == 1 and inset or 0), index * column - (index == 3 and inset or 0)
    bg = shell:CreateTexture(nil, "BACKGROUND", nil, 6)
    bg:SetPoint("TOPLEFT", shell, "TOPLEFT", left, -inset); bg:SetPoint("BOTTOMRIGHT", shell, "BOTTOMLEFT", right, inset)
    artW, artH = right - left, shell:GetHeight() - 2 * inset
  else
    bg = p:CreateTexture(nil, "BACKGROUND", nil, 6)
    bg:SetPoint("TOPLEFT", 3, -3); bg:SetPoint("BOTTOMRIGHT", -3, 3) -- where OneForAll's own picture lies (treeArt, inset 3)
    artW, artH = p:GetWidth() - 6, p:GetHeight() - 6
  end
  bg:Hide()
  local on = false
  local function show(class)
    p._nativeClass = class
    if p._nativeOnClass then p._nativeOnClass(class) end -- the top bar names the class (S.nativeTalentBar)
    local atlas = class and ("talent-background-" .. class:lower())
    local info = atlas and atlasInfo(atlas)
    on = false
    if info then
      local l, r, t, b = treeThird(info, index, artW, artH)
      if l then
        bg:SetAtlas(atlas)
        bg:SetTexCoord(l, r, t, b)
        on = true
      end
    end
    bg:SetShown(on)
  end
  -- OneForAll names the picture when the class changes: "Interface\TalentFrame\<Class><Tree>-<piece>" on each
  -- piece (setTreeArt), then shows or hides the pieces and their dark veil. The class is read off the first piece;
  -- the pieces and the veil stay hidden while Blizzard's picture is up.
  local first = p.art[1]
  local setTexture = first.SetTexture
  first.SetTexture = function(self, path, ...)
    show(type(path) == "string" and path:match("TalentFrame\\(%u%l+)") or nil)
    return setTexture(self, path, ...)
  end
  local function quiet(t)
    local setShown = t.SetShown
    t.SetShown = function(self, shown)
      if not shown then on = false; bg:Hide() end -- no picture for this class
      return setShown(self, shown and not on)
    end
  end
  for _, t in ipairs(p.art) do quiet(t) end
  quiet(p.art.veil)
end

-- the three trees of the class the planner is showing, as the game's talent window reads them for its headers
-- (ClassTalentsFrameMixin:RefreshTreeHeaders): name and icon, left to right
local function viewedTrees()
  if not (C_Traits and C_Traits.GetConfigInfo and C_Traits.GetGroupDisplayInfoByTreeID
    and Constants and Constants.TraitConsts and Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID) then return nil end
  local ok, config = pcall(C_Traits.GetConfigInfo, Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID)
  local treeID = ok and type(config) == "table" and type(config.treeIDs) == "table" and config.treeIDs[1]
  if not treeID then return nil end
  local ok2, infos = pcall(C_Traits.GetGroupDisplayInfoByTreeID, treeID)
  if not ok2 or type(infos) ~= "table" then return nil end
  local list = {}
  for _, info in ipairs(infos) do list[#list + 1] = info end
  table.sort(list, function(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end)
  return list
end

-- ClassTalentTreeHeaderTemplate, piece for piece: a 48 px frame with the round tree icon (36 px under a 40 px
-- round mask), Talents-Main-Ring-c60 around it, the points on talents-main-ring-box-c60 at its lower right, the
-- name to its right (GameFontWhiteLarge, outlined) and Talents-small-divider-c60 under it.
-- Across, the header stands where Blizzard puts it: 140 of each tree's 400 px (TREE_HEADER_OFFSET_X / _SPACING_X).
-- Down: the first talent row starts 52 px under the panel's top (GRID_Y0) and the box reaches TREE_TOP_EXTRA over
-- it, 78 px in all. The header is centred 34 px under the box's top and the divider's line lies 6 px over the
-- first row. The line was measured in game 55 px under the top of its atlas (screenshot 2026-12-04).
local DIVIDER_LINE = 55
function S.nativeTreeHeader(p, index)
  if p._nativeTreeHeader or not (p.title and p.points) then return end
  if not (atlasInfo("Talents-Main-Ring-c60") and atlasInfo("talents-main-ring-box-c60")) then return end
  local width = p:GetWidth()
  if type(width) ~= "number" or width < 100 then return end
  local host = p._nativeTreeHost or p -- the header does not shrink with the talents (fitTree)
  local h = CreateFrame("Frame", nil, host)
  p._nativeTreeHeader = h
  local extra = p._nativeTreeShell and p._nativeTreeShell._extra or 0
  h:SetSize(48, 48)
  if extra == 0 then h:SetScale(0.85) end -- no taller box (OneForAll without UI.FramedPanel): the small header
  h:SetPoint("CENTER", host, "TOPLEFT", width * 140 / 400 / h:GetScale(), (extra - (52 + extra - 6) / 2 + 2) / h:GetScale())
  local icon = h:CreateTexture(nil, "BORDER")
  icon:SetSize(36, 36); icon:SetPoint("CENTER", -3, 3)
  local mask = h:CreateMaskTexture()
  mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  mask:SetSize(40, 40); mask:SetPoint("CENTER", -2, 2)
  icon:AddMaskTexture(mask)
  local name = h:CreateFontString(nil, "OVERLAY", _G.GameFontWhiteLarge and "GameFontWhiteLarge" or "GameFontHighlightLarge")
  name:SetPoint("LEFT", 54, 2)
  local font, size = name:GetFont()
  if font then name:SetFont(font, size, "OUTLINE") end
  local ring = h:CreateTexture(nil, "OVERLAY")
  ring:SetAtlas("Talents-Main-Ring-c60", true); ring:SetPoint("CENTER", icon, "CENTER")
  local box = h:CreateTexture(nil, "OVERLAY", nil, 1)
  box:SetAtlas("talents-main-ring-box-c60", true); box:SetPoint("CENTER", 14, -12)
  local count = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  count:SetPoint("CENTER", box, "CENTER")
  if atlasInfo("Talents-small-divider-c60") then
    local divider = host:CreateTexture(nil, "ARTWORK")
    divider:SetAtlas("Talents-small-divider-c60", true)
    if divider:GetWidth() > width - 16 then divider:SetWidth(width - 16) end -- made for a 400 px tree
    divider:SetPoint("TOP", host, "TOP", 0, DIVIDER_LINE - (52 - 6))
  end

  local function showIcon()
    local trees = viewedTrees()
    local tree
    for _, info in ipairs(trees or {}) do
      if info.displayName == name:GetText() then tree = info end
    end
    tree = tree or (trees and trees[index])
    if tree and tree.icon then icon:SetTexture(tree.icon) end
    icon:SetShown(tree ~= nil and tree.icon ~= nil)
  end
  -- OneForAll's own two lines ("Holy", "0 points") feed the header and are not shown themselves. The points line
  -- is written again after the planner has loaded the class's trees, so the icon is read then.
  p.title:Hide(); p.points:Hide()
  local setTitle, setPoints = p.title.SetText, p.points.SetText
  p.title.SetText = function(self, text, ...)
    name:SetText(text)
    return setTitle(self, text, ...)
  end
  p.points.SetText = function(self, text, ...)
    count:SetText(type(text) == "string" and text:match("%d+") or "0")
    pcall(showIcon)
    return setPoints(self, text, ...)
  end
  name:SetText(p.title:GetText())
  local now = p.points:GetText()
  count:SetText(type(now) == "string" and now:match("%d+") or "0")
  pcall(showIcon)
end

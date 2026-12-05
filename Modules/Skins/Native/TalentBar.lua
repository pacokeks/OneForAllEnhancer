local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local UI, unpack, TREE_DOWN, atlasInfo = S.UI, S.unpack, S.TREE_DOWN, S.atlasInfo

-- The top bar of the game's talent window, in that room (Larry 2026-12-04: "build the top bar with unspent
-- talents", "add this line"): the long divider (Talents-divider-left-c60 591 x 56 and -right-c60 595 x 56, meeting
-- in the middle, 4 px under the top) and ClassTalentCurrencyDisplayTemplate at the top right, 20 in and 6 down
-- (box Talents-Square-Box-c60 125 x 45, the label ending 60 px right of the box's left edge, the number centred in
-- 48 x 36 at the box's right end, 4 in). Atlas sizes: wago.tools UiTextureAtlasMember, branch wowf.
-- The game's bar is 60 px high on 1216; this room is 46 on 816. So it is drawn at 75 % and each half of the
-- divider is narrowed to half the room.
-- The number is the planner's "Remaining: 51" (the last of the four texts of the strip that was taken off).
local BAR_SCALE = 0.75
function S.nativeTalentBar(panel, strip, firstTree)
  if panel._nativeTalentBar or not atlasInfo("Talents-Square-Box-c60") then return end
  local point, anchor, relPoint, x, y = strip:GetPoint(1)
  if not (point == "TOPLEFT" and type(x) == "number" and type(y) == "number") then return end
  local bar = CreateFrame("Frame", nil, panel)
  panel._nativeTalentBar = bar
  bar:SetScale(BAR_SCALE)
  bar:SetPoint("TOPLEFT", anchor or panel, relPoint or "TOPLEFT", x / BAR_SCALE, y / BAR_SCALE)
  bar:SetSize(strip:GetWidth() / BAR_SCALE, TREE_DOWN / BAR_SCALE)
  local shell = panel._nativeTreesShell
  if shell then bar:SetFrameLevel(shell:GetFrameLevel() + 1) end -- the bar lies inside the trees' box, over its picture
  local half = bar:GetWidth() / 2 - 15 -- the game's line ends 15 px inside its border (1186 of 1216)
  if atlasInfo("Talents-divider-left-c60") and atlasInfo("Talents-divider-right-c60") then
    local left = bar:CreateTexture(nil, "ARTWORK")
    left:SetAtlas("Talents-divider-left-c60", true); left:SetWidth(half)
    left:SetPoint("TOPRIGHT", bar, "TOP", 0, -4)
    local right = bar:CreateTexture(nil, "ARTWORK")
    right:SetAtlas("Talents-divider-right-c60", true); right:SetWidth(half)
    right:SetPoint("TOPLEFT", bar, "TOP", 0, -4)
  end
  local box = bar:CreateTexture(nil, "ARTWORK", nil, 1)
  box:SetAtlas("Talents-Square-Box-c60", true)
  box:SetPoint("TOPRIGHT", -20, -6)
  local label = bar:CreateFontString(nil, "ARTWORK", _G.SystemFont_Shadow_Med1 and "SystemFont_Shadow_Med1" or "GameFontHighlight")
  label:SetJustifyH("RIGHT")
  label:SetPoint("RIGHT", box, "LEFT", 60, 0)
  label:SetText(_G.UNSPENT_POINTS or "Unspent Talents")
  local amount = bar:CreateFontString(nil, "OVERLAY", _G.Game32Font_Shadow2 and "Game32Font_Shadow2" or "GameFontNormalHuge")
  amount:SetPoint("CENTER", box, "RIGHT", -4 - 24, 0)
  -- in the middle of the bar: the class's icon, "Paladin : Level" and the level in the same box as on the right
  -- (Larry 2026-12-04: "Center it and do like this  [ic] Class : Level [##]"). The box is the very same art: it
  -- is the right end of the 125 px atlas (the label lies over the rest: it ends 60 px in, and the number's 48 px
  -- end starts 73 px in), so that end alone is shown, with the number in the same place inside it. The level is
  -- the planner's "Level: 9" (the first text of the strip that was taken off); the class is the one whose trees
  -- are shown (S.nativeTreeArt reads it off the first tree's picture).
  local BOX_START = 65 -- of the atlas's 125 px: where the label's room ends and the box begins
  -- The ":" stands in the middle of the bar, straight over the divider's middle ornament, whatever the class is
  -- called (Larry 2026-12-04: "I want the : to remain center"): the class's name ends before it with the icon
  -- before that, "Level" and the box follow it. The row's middle is the boxes' middle: 6 down, half of 45.
  local labelFont = _G.SystemFont_Shadow_Med1 and "SystemFont_Shadow_Med1" or "GameFontHighlight"
  local colon = bar:CreateFontString(nil, "ARTWORK", labelFont)
  colon:SetPoint("CENTER", bar, "TOP", 0, -6 - 45 / 2)
  colon:SetText(":")
  local classText = bar:CreateFontString(nil, "ARTWORK", labelFont)
  classText:SetJustifyH("RIGHT")
  classText:SetPoint("RIGHT", colon, "LEFT", -4, 0)
  local classIcon = bar:CreateTexture(nil, "ARTWORK")
  classIcon:SetSize(30, 30)
  -- The icon stands 6 px before the name. It is placed from the ":" by the name's measured width, not hung on
  -- the name itself: hung on the name's left edge it did not draw in game (2026-12-04; the name is held by its
  -- right edge alone and has no width of its own). Placed again a frame later, once the text is laid out.
  local function placeIcon()
    classIcon:ClearAllPoints()
    classIcon:SetPoint("RIGHT", colon, "LEFT", -4 - (classText:GetStringWidth() or 0) - 6, 0)
  end
  placeIcon()
  local levelWord = bar:CreateFontString(nil, "ARTWORK", labelFont)
  levelWord:SetJustifyH("LEFT")
  levelWord:SetPoint("LEFT", colon, "RIGHT", 4, 0)
  levelWord:SetText(_G.LEVEL or "Level")
  -- The frame behind a number, drawn exactly as the working one on the right is: the whole atlas, uncut (Larry
  -- 2026-12-04, with a shot of that one: "I want that behind the numbers on the top bar" - the cut-out version
  -- showed no frame in game). The frame is the atlas's right end; its empty left part just lies under whatever
  -- stands before it. So a box is placed by its RIGHT edge, and BOX_W is the room the frame itself takes.
  local BOX_W = 125 - BOX_START
  local function numberBox(parent)
    local art = parent:CreateTexture(nil, "ARTWORK", nil, 1)
    art:SetAtlas("Talents-Square-Box-c60", true)
    local number = parent:CreateFontString(nil, "OVERLAY", _G.Game32Font_Shadow2 and "Game32Font_Shadow2" or "GameFontNormalHuge")
    number:SetPoint("CENTER", art, "RIGHT", -4 - 24, 0)
    return art, number
  end
  local levelBox, level = numberBox(bar)
  levelBox:SetPoint("RIGHT", levelWord, "RIGHT", 8 + BOX_W, 0)
  -- at the top left, the mirror of "Unspent Talents": the box, then "Spent Talents" (Larry 2026-12-04: "add [BOX]
  -- Spent Talents"; he wrote upper right, where Unspent Talents already is, so it took the free left end). The
  -- number is the planner's "Spent: 0" (the third text of the strip).
  local spentBox, spent = numberBox(bar)
  spentBox:SetPoint("TOPRIGHT", bar, "TOPLEFT", 20 + BOX_W, -6)
  local spentLabel = bar:CreateFontString(nil, "ARTWORK", _G.SystemFont_Shadow_Med1 and "SystemFont_Shadow_Med1" or "GameFontHighlight")
  spentLabel:SetJustifyH("LEFT")
  spentLabel:SetPoint("LEFT", spentBox, "RIGHT", 8, 0)
  spentLabel:SetText("Spent Talents")
  local function showClass(class)
    local token = type(class) == "string" and class:upper() or nil
    local names, coords = _G.LOCALIZED_CLASS_NAMES_MALE, _G.CLASS_ICON_TCOORDS
    local name = token and (type(names) == "table" and names[token] or class)
    classText:SetText(name or "")
    placeIcon()
    if C_Timer and C_Timer.After then C_Timer.After(0, placeIcon) end
    local atlas = token and ("classicon-" .. token:lower())
    if atlas and atlasInfo(atlas) then
      classIcon:SetAtlas(atlas); classIcon:Show()
    elseif token and type(coords) == "table" and coords[token] then
      classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
      classIcon:SetTexCoord(unpack(coords[token])); classIcon:Show()
    else
      classIcon:Hide()
    end
  end
  if firstTree then
    firstTree._nativeOnClass = showClass
    showClass(firstTree._nativeClass)
  else
    showClass(nil)
  end

  -- a box shows the number in one of the strip's texts, and follows it
  local regions = { strip:GetRegions() }
  local function feed(region, number)
    if not (region and region.GetText and region.SetText) then return end
    local function show(text) number:SetText(type(text) == "string" and text:match("%d+") or "0") end
    local setText = region.SetText
    region.SetText = function(self, text, ...)
      show(text)
      return setText(self, text, ...)
    end
    show(region:GetText())
  end
  feed(regions[#regions], amount)
  feed(regions[1], level)
  feed(regions[3], spent)
end

-- the row under the trees (TalentPlanner's footer, 816 x 24): the click hint at its right end ("Left click +
-- / right click -", held by its RIGHT edge alone, 6 in) is taken off, and the text that stays ("Click the
-- talents in the order you want to spend the points...", held between the row's left and that hint) is
-- centred in the row (Larry 2026-12-04: "remove img 2 > center the text that remains")
-- With or without the skin (same day, on the normal look: "match this to native ui").
function S.talentFooter(child)
  if type(child) == "table" and not child.title and not child._nativeFooter
    and math.abs(child:GetWidth() - 816) < 1 and math.abs(child:GetHeight() - 24) < 1 then
    child._nativeFooter = true
    for _, region in ipairs({ child:GetRegions() }) do
      if region.GetObjectType and region:GetObjectType() == "FontString" then
        local point, _, _, x = region:GetPoint(1)
        if region:GetNumPoints() == 1 and point == "RIGHT" and type(x) == "number" and math.abs(x + 6) < 0.5 then -- the game hands back -5.99...
          region:Hide()
        elseif region:GetNumPoints() == 2 then
          region:ClearAllPoints()
          region:SetPoint("LEFT", child, "LEFT", 6, 0); region:SetPoint("RIGHT", child, "RIGHT", -6, 0)
          region:SetJustifyH("CENTER")
        end
      end
    end
  end
end

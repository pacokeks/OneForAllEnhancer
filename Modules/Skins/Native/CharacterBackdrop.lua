local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local OFA, UI, TOOLTIP_BORDER, BACKDROP_FULL = S.OFA, S.UI, S.TOOLTIP_BORDER, S.BACKDROP_FULL

-- 5b. Character backdrop ------------------------------------------------------
-- The dimmed dressing-room picture behind the character (UI.RaceBackdrop; the Gear Planner) ended in a hard edge
-- against the window background. It gets Blizzard's tooltip border around it, 3 px outside the picture, above the
-- picture and its shade.
-- Under the character sheet, when the window is tall enough to leave room there: one row with the five primary
-- attributes, name over value (Larry 2026-12-02), as wide as the sheet. The values are the player's current ones
-- (UnitStat's effective value), green while buffed above the base and red while lowered, as in Blizzard's character
-- window. The sheet's frame ends 14 px under OneForAll's panel; the row starts 4 px below that and is 26 high.
local function addStatsRow(panel)
  local page = panel:GetParent()
  if not page or not UnitStat then return end
  local row = CreateFrame("Frame", nil, page)
  -- Centred on the frame drawn around the sheet (the picture's area, panel._nativeBackdrop), not on OneForAll's
  -- panel (Larry 2026-12-02: "center them on the window above"); the third attribute hangs from the row's middle
  -- and the others step out from it, so the group is centred whatever the width turns out to be.
  local area = panel._nativeBackdrop or panel
  local drop = area == panel and -21 or -13 -- the area ends 8 px under the panel; the box starts 8 px over the row
  row:SetPoint("TOPLEFT", area, "BOTTOMLEFT", 0, drop); row:SetPoint("TOPRIGHT", area, "BOTTOMRIGHT", 0, drop)
  row:SetHeight(26)
  -- Its own box, the same line as the frame around the sheet above and as wide (Larry 2026-12-02): 3 px outside the
  -- row at the sides like that frame around its area, 5 px of room over and under the text; it starts 2 px under
  -- the sheet's frame. Blizzard's tooltip border in grey.
  local box = CreateFrame("Frame", nil, row, "BackdropTemplate")
  -- 8 px over and under the text (5 at first; "little more padding top and bottom", Larry 2026-12-02), and a flat
  -- grey fill behind it inside the line (same message, from his picture: the grey is read off that picture, about
  -- 58 / 56 / 54 of 255, not from a Blizzard file).
  box:SetPoint("TOPLEFT", row, "TOPLEFT", -3, 8); box:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 3, -8)
  -- the fill belongs to the row, not the box: the box is the row's child and draws over the row's text, which
  -- the fill then covered (seen 2026-12-02)
  local fill = row:CreateTexture(nil, "BACKGROUND")
  fill:SetPoint("TOPLEFT", box, "TOPLEFT", 3, -3); fill:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -3, 3)
  fill:SetColorTexture(0.23, 0.22, 0.21, 0.9)
  box:SetBackdrop({ edgeFile = TOOLTIP_BORDER, edgeSize = 14 })
  box:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
  local width = area:GetWidth()
  if type(width) ~= "number" or width < 50 then width = 344 end
  local cell = width / 5
  local values = {}
  for i = 1, 5 do
    local statName = _G["SPELL_STAT" .. i .. "_NAME"] or ("Stat " .. i)
    local name = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    name:SetPoint("TOP", row, "TOP", (i - 3) * cell, 0)
    name:SetText(statName)
    values[i] = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    values[i]:SetPoint("TOP", name, "BOTTOM", 0, -2)
    -- The tooltip of Blizzard's character window (Larry 2026-12-02), made by Blizzard's own functions so the lines
    -- are the client's: PaperDollFrame_SetStatTooltip (title: name, value, base and bonus) and
    -- PaperDollFrame_SetStatTooltip2 (what the attribute gives this class), shown by PaperDollStatTooltip
    -- (Blizzard_UIPanels_Game, Vanilla and Camelot PaperDollFrameStats.lua, Camelot PaperDollFrame.lua). They
    -- compare the values, which fails while unit stats are secret: then the tooltip is the attribute's name only.
    local hover = CreateFrame("Frame", nil, row)
    hover:SetPoint("TOP", name, "TOP", 0, 2); hover:SetSize(cell, 30)
    hover:EnableMouse(true)
    hover:SetScript("OnEnter", function(self)
      local ok = PaperDollFrame_SetStatTooltip and PaperDollFrame_SetStatTooltip2 and PaperDollStatTooltip
        and pcall(function()
          local base, effective, raised, lowered = UnitStat("player", i)
          local shown = BreakUpLargeNumbers and BreakUpLargeNumbers(effective) or effective
          PaperDollFrame_SetStatTooltip(self, statName, base, shown, raised, lowered)
          PaperDollFrame_SetStatTooltip2(self, statName, i, effective, "player")
          PaperDollStatTooltip(self)
        end)
      if not ok then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(statName, 1, 1, 1); GameTooltip:Show()
      end
    end)
    hover:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  local function update()
    for i = 1, 5 do
      local base, effective, raised, lowered = UnitStat("player", i)
      -- UnitStat's returns are secret values while unit stats are restricted (SecretWhenUnitStatsRestricted in
      -- Blizzard's API documentation): they may be shown but not compared or tested. Then the value is handed to
      -- the text as it is, in white, with no buff colour.
      if issecretvalue and (issecretvalue(effective) or issecretvalue(raised) or issecretvalue(lowered)) then
        pcall(values[i].SetText, values[i], effective)
        values[i]:SetTextColor(1, 1, 1)
      else
        values[i]:SetText(effective or base or "")
        if (raised or 0) > 0 and (raised or 0) + (lowered or 0) > 0 then values[i]:SetTextColor(0.1, 1, 0.1)
        elseif (lowered or 0) < 0 then values[i]:SetTextColor(1, 0.1, 0.1)
        else values[i]:SetTextColor(1, 1, 1) end
      end
    end
  end
  -- Whether it fits is measured, not worked out: the row is shown, and on the next frame hidden again if its
  -- bottom edge is not at least 4 px above the window's. (A first version asked for a page height of 545 and never
  -- showed on a window that had the room, seen 2026-12-02: the page ends 15 px above the window's bottom edge, and
  -- that strip is free under the sheet.)
  local function fit()
    row:Show()
    local function check()
      local win = _G.OneForAllFrame
      local rowBottom, winBottom = row:GetBottom(), win and win:GetBottom()
      if rowBottom and winBottom then row:SetShown(rowBottom - 8 >= winBottom + 2) end -- 8: the box under the row
    end
    if C_Timer and C_Timer.After then C_Timer.After(0, check) else check() end
  end
  row:RegisterEvent("UNIT_STATS"); row:RegisterEvent("PLAYER_EQUIPMENT_CHANGED"); row:RegisterEvent("PLAYER_LEVEL_UP")
  row:SetScript("OnEvent", function(self, event, unit)
    if event == "UNIT_STATS" and unit ~= "player" then return end
    if self:IsVisible() then update() end
  end)
  row:SetScript("OnShow", update)
  page:HookScript("OnSizeChanged", fit); page:HookScript("OnShow", fit)
  fit(); update()
end
local origRaceBackdrop = UI.RaceBackdrop
if type(origRaceBackdrop) == "function" then
  function UI.RaceBackdrop(parent, x1, y1, x2, y2, ...)
    local clip = origRaceBackdrop(parent, x1, y1, x2, y2, ...)
    -- The area (and with it the frame drawn around it below) reaches 11 px further down than OneForAll's panel, so
    -- "Reset", now under the weapon row at the panel's very bottom, has room under it; and the picture stands on
    -- the area's bottom edge instead of in its middle (Larry 2026-12-02). The picture is the area's first child.
    clip:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", x2 or 0, (y2 or 0) - 11)
    local picture = clip:GetChildren()
    -- The picture is four pieces, 255 px over 128 px tall, and the scene only fills the top 62 % of the lower pieces:
    -- Blizzard's character window crops them there (Camelot/PaperDollFrame.xml BackgroundBotLeft / BotRight,
    -- TexCoords bottom = 0.62). OneForAll draws the whole 128 px and hid the empty strip under its bottom fade; with
    -- the fade off the scene stopped about 60 px above the frame (seen 2026-12-02). The picture is scaled so the
    -- scene itself, top to its real bottom edge, is as tall as the area; the empty strip falls outside and is
    -- clipped, as is the extra width at both sides.
    if picture then
      local areaHeight = (parent:GetHeight() or 481) + (y1 or 0) - ((y2 or 0) - 11)
      -- 0.58, not 0.62: at Blizzard's figure the scene still ended about 6 px above the frame (seen 2026-12-02)
      local sceneHeight = (picture:GetHeight() or areaHeight) * (255 + 128 * 0.58) / (255 + 128)
      if sceneHeight > 0 then picture:SetScale(areaHeight / sceneHeight) end
      picture:ClearAllPoints(); picture:SetPoint("TOP")
    end
    -- OneForAll dims the picture with a black shade at 42 % on a second frame over it (UI/Widgets.lua RaceBackdrop:
    -- the picture frame first, then the shade frame, the shade on its BACKGROUND layer). Blizzard's character window
    -- shows the same picture nearly undimmed; the shade goes down to 12 % (Larry 2026-12-02). Its fades stay.
    local _, shadeFrame = clip:GetChildren()
    parent._nativeBackdrop = clip
    -- For now (Larry 2026-12-02: "make it 100% for me so I can see it clearly for now"): nothing over the picture at
    -- all. The shade frame holds the 12 % shade and OneForAll's bottom fade; the planner's top fade is a third
    -- child, made later, and is hidden where the model controls are added. Set BACKDROP_FULL to false for the
    -- dimmed look again.
    if shadeFrame and BACKDROP_FULL then
      shadeFrame:Hide()
    end
    if shadeFrame and not BACKDROP_FULL then
      for _, region in ipairs({ shadeFrame:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "Texture" and region:GetDrawLayer() == "BACKGROUND" then
          region:SetColorTexture(0, 0, 0, 0.12)
        end
      end
    end
    -- The character panel (the backdrop's parent, 350 wide, at the page's left edge) sat 12 px right of the side
    -- list's line: off centre in its column (Larry 2026-12-01). The whole panel, with slots, model and frame, goes
    -- 6 px left.
    local point, rel, relPoint, x, y = parent:GetPoint(1)
    -- And 10 px down (Larry 2026-12-02): the frame around the sheet starts at the page's top edge, the buttons of
    -- the pane to its right ("Suggested" ...) 10 px below it (GearPlanner.lua:1207, 1224); their tops now line up.
    if point then parent:ClearAllPoints(); parent:SetPoint(point, rel, relPoint, (x or 0) - 6, (y or 0) - 10) end
    addStatsRow(parent)
    local edge = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    edge:SetPoint("TOPLEFT", clip, "TOPLEFT", -3, 3); edge:SetPoint("BOTTOMRIGHT", clip, "BOTTOMRIGHT", 3, -3)
    edge:SetFrameLevel((clip:GetFrameLevel() or 1) + 2)
    edge:SetBackdrop({ edgeFile = TOOLTIP_BORDER, edgeSize = 14 })
    edge:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    return clip
  end
end

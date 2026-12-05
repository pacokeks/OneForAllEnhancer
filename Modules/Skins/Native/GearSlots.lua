local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local UI, noop, PART, OVER_MODEL, SHEET_DROP, SLOT_STEP = S.UI, S.noop, S.PART, S.OVER_MODEL, S.SHEET_DROP, S.SLOT_STEP

-- 5. Armory > Gear Planner ----------------------------------------------------
-- Its 19 item slots are 38 x 38 buttons framed with UI.Card(b, b, 4, ...) (UI/GearPlanner.lua slotButton). They get
-- the character window's slot frame instead (atlas from PaperDollItemSlotButtonTemplate, Camelot/PaperDollFrame.xml),
-- Blizzard's item quality border and the action-button highlight for the chosen slot.
local origCard = UI.Card
local function isGearSlot(owner, anchor, c)
  if c ~= 4 or owner ~= anchor or not owner.GetObjectType or owner:GetObjectType() ~= "Button" then return false end
  local w, h = owner:GetSize()
  return type(w) == "number" and math.abs(w - 38) < 0.5 and math.abs(h - 38) < 0.5
end
local function slotCard(b)
  -- the two side columns hang from the panel's top (TOPLEFT / TOPRIGHT): down with the taller head. The weapon
  -- row hangs from the bottom and stays.
  local point, rel, relPoint, x, y = b:GetPoint(1)
  if point == "TOPLEFT" or point == "TOPRIGHT" then
    local row = math.floor((-(y or -40) - 40) / 46 + 0.5) -- 0 for the first slot of a column
    b:ClearAllPoints(); b:SetPoint(point, rel, relPoint, x or 0, -(40 + SHEET_DROP) - row * SLOT_STEP)
  elseif point == "BOTTOM" then
    -- The weapon row as in Blizzard's character window (Larry 2026-12-02): the three slots side by side with their
    -- frames meeting (Camelot/PaperDollFrame.xml: the off hand 6 px right of the main hand, so 38 px slots step
    -- 44; OneForAll steps 46), and raised from 14 to 33 px above the panel's bottom so "Reset" fits centred under
    -- the row. 33 is the lowest that fits: "Reset" (22 high) sits 3 px above the panel's bottom and the slot frame
    -- art reaches about 8 px below its slot. At 44 the row sat too high against the side columns (seen 2026-12-02).
    b:ClearAllPoints(); b:SetPoint(point, rel, relPoint, (x or 0) / 46 * 44, 28) -- 5 lower again (Larry, same day)
  end
  b:SetFrameLevel((b:GetFrameLevel() or 1) + OVER_MODEL) -- over the character model, which fills the whole area
  -- behind the icon: the slot art is not see-through in the middle (on OVERLAY it covered every item, seen 2026-12-01)
  local frame = b:CreateTexture(nil, "BACKGROUND")
  frame:SetAtlas("UI-Character-Info-GearSlot", true); frame:SetPoint("CENTER")
  local quality = b:CreateTexture(nil, "OVERLAY", nil, 2)
  quality:SetTexture("Interface\\Common\\WhiteIconFrame"); quality:SetAllPoints(b); quality:Hide()
  local chosen = b:CreateTexture(nil, "OVERLAY", nil, 3)
  chosen:SetTexture("Interface\\Buttons\\CheckButtonHilight"); chosen:SetBlendMode("ADD"); chosen:SetAllPoints(b); chosen:Hide()
  local card = { border = PART, fill = PART, SetFill = noop }
  local iconDone
  -- OneForAll colours the card's line: gold = the chosen slot, an item quality colour, or its quiet brown for none
  function card:SetBorder(r, g, bl)
    if not iconDone and b.icon then -- the icon is made after the card: full size, uncropped, like Blizzard's slot
      iconDone = true
      b.icon:ClearAllPoints(); b.icon:SetAllPoints(b); b.icon:SetTexCoord(0, 1, 0, 1)
      -- OneForAll's mouseover highlight is 3 px in from each edge, as its icon was (GearPlanner.lua:1010): it read
      -- as a small box inside the full-size icon (Larry 2026-12-02). Out to the slot's edge, like the icon.
      for _, region in ipairs({ b:GetRegions() }) do
        if region.GetDrawLayer and region:GetDrawLayer() == "HIGHLIGHT" then
          region:ClearAllPoints(); region:SetAllPoints(b)
        end
      end
    end
    local isChosen = r == 1 and math.abs(g - 0.82) < 0.01 and math.abs(bl - 0.25) < 0.01
    local plain = (r < 0.35 and g < 0.35) or (r > 0.95 and g > 0.95 and bl > 0.95) -- none, or common quality
    chosen:SetShown(isChosen)
    quality:SetShown(not isChosen and not plain)
    if not isChosen and not plain then quality:SetVertexColor(r, g, bl) end
  end
  return card
end
-- The small enchant field beside a slot (UI/GearPlanner.lua: a 19 x 19 button framed with UI.Card(e, e, 3, ...) and
-- a "+" text while nothing is on the item) becomes a little plus icon like the expand box of GSE's sequence tree
-- (Larry 2026-12-01): GSE's own expand.png where GSE is installed, else Blizzard's plus button art. An enchant's
-- icon still draws over it; the chosen field gets the action-button highlight.
local function isEnchantField(owner, anchor, c)
  if c ~= 3 or owner ~= anchor or not owner.GetObjectType or owner:GetObjectType() ~= "Button" then return false end
  local w, h = owner:GetSize()
  return type(w) == "number" and math.abs(w - 19) < 0.5 and math.abs(h - 19) < 0.5
end
local function plusArt()
  if C_AddOns and C_AddOns.DoesAddOnExist and C_AddOns.DoesAddOnExist("GSE_GUI") then
    return "Interface\\AddOns\\GSE_GUI\\Assets\\expand.png"
  end
  return "Interface\\Buttons\\UI-PlusButton-Up"
end
-- Exactly on the slot's middle (Larry 2026-12-02: "they keep moving off center"; a 3 px drop tried the same day
-- read low).
local PLUS_DY = 0
-- a plus is dimmed until the mouse is on the plus itself
local PLUS_MUTED = 0.6
local PLUS_SLIDE = 0.15 -- seconds to slide out or back
local function enchantCard(e)
  -- OneForAll lines a side field up with its slot's bottom edge (GearPlanner.lua:1052-1053: BOTTOMLEFT to the slot's
  -- BOTTOMRIGHT, or the mirror); centred on the slot's height instead (Larry 2026-12-01). The field above a weapon
  -- slot (BOTTOM to TOP) is already centred on its width.
  local point, slot, _, x, y = e:GetPoint(1)
  -- place(t): t = 1 is the field's own spot beside its slot, t = 0 is tucked 19 px in, under the slot (the slot
  -- draws over the field: slotCard raises it by OVER_MODEL, the field is 5 over the model)
  local place
  if point == "BOTTOMLEFT" then
    local out = x or 3
    place = function(t) e:ClearAllPoints(); e:SetPoint("LEFT", slot, "RIGHT", -19 + (out + 19) * t, PLUS_DY) end
  elseif point == "BOTTOMRIGHT" then
    local out = x or -3
    place = function(t) e:ClearAllPoints(); e:SetPoint("RIGHT", slot, "LEFT", 19 + (out - 19) * t, PLUS_DY) end
  elseif point == "BOTTOM" then
    local out = y or 3
    place = function(t) e:ClearAllPoints(); e:SetPoint("BOTTOM", slot, "TOP", 0, -19 + (out + 19) * t) end
  end
  local plus, isChosen
  -- A field that only offers the plus (nothing on the item yet) stays away until the mouse is on its slot, then
  -- slides out from under it, dimmed, and back when the mouse leaves (Larry 2026-12-02). It is at full strength
  -- under the mouse. A field showing what is on the item, or the chosen one, stays out.
  if place and slot and slot.IsMouseOver then
    local t = 1
    e:HookScript("OnUpdate", function(self, elapsed)
      local offering = (plus and plus:IsShown()) or (not plus and self.plus and self.plus:IsShown())
      local onField = self:IsMouseOver()
      local want = (not offering or isChosen or onField or slot:IsMouseOver(6, -6, -6, 6)) and 1 or 0
      if t ~= want then
        local step = (elapsed or 0) / PLUS_SLIDE
        t = want > t and math.min(1, t + step) or math.max(0, t - step)
        place(t)
      end
      self:SetAlpha(t * ((offering and not onField and not isChosen) and PLUS_MUTED or 1))
    end)
    place(t)
  end
  plus = e:CreateTexture(nil, "BACKGROUND")
  plus:SetTexture(plusArt()); plus:SetAllPoints(e)
  local chosen = e:CreateTexture(nil, "OVERLAY")
  chosen:SetTexture("Interface\\Buttons\\CheckButtonHilight"); chosen:SetBlendMode("ADD"); chosen:SetAllPoints(e); chosen:Hide()
  local card = { border = PART, fill = PART, SetFill = noop }
  local textDone
  function card:SetBorder(r, g, bl)
    if not textDone and e.plus then -- the "+" text is made after the card
      textDone = true
      -- OneForAll shows the "+" text exactly while the item has no enchant: the plus icon follows that instead
      e.plus.Show = noop
      e.plus.SetShown = function(_, shown) plus:SetShown(shown and true or false) end
      e.plus:Hide()
    end
    isChosen = r == 1 and math.abs(g - 0.82) < 0.01 and math.abs(bl - 0.25) < 0.01
    chosen:SetShown(isChosen)
  end
  return card
end
if type(origCard) == "function" then
  function UI.Card(owner, anchor, c, ...)
    if isGearSlot(owner, anchor or owner, c) then return slotCard(owner) end
    if isEnchantField(owner, anchor or owner, c) then return enchantCard(owner) end
    return origCard(owner, anchor, c, ...)
  end
end

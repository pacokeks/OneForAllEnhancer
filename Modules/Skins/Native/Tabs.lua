local _, enhancer = ...
local S = enhancer.NativeSkin
if not S then return end
local UI, sticky = S.UI, S.sticky

-- Native UI skin: Blizzard's top tabs on the main window.
local TAB_ART = {
  off = { "uiframe-tab-left", "_uiframe-tab-center", "uiframe-tab-right", -3, 7 },
  on = { "uiframe-activetab-left", "_uiframe-activetab-center", "uiframe-activetab-right", -1, 8 },
}
local function tabArt(b, key, layer)
  local a = TAB_ART[key]
  local left, mid, right = b:CreateTexture(nil, layer), b:CreateTexture(nil, layer), b:CreateTexture(nil, layer)
  left:SetAtlas(a[1], true); mid:SetAtlas(a[2], true); right:SetAtlas(a[3], true)
  -- the art is a bottom tab; a tab above its page shows it upside down (PanelTopTabButtonMixin does the same)
  for _, t in ipairs({ left, mid, right }) do t:SetTexCoord(0, 1, 1, 0) end
  left:SetPoint("TOPLEFT", b, "TOPLEFT", a[4], 0); left:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", a[4], 0)
  right:SetPoint("TOPRIGHT", b, "TOPRIGHT", a[5], 0); right:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", a[5], 0)
  mid:SetPoint("TOPLEFT", left, "TOPRIGHT"); mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
  local set = { left, mid, right }
  if layer == "HIGHLIGHT" then for _, t in ipairs(set) do t:SetBlendMode("ADD"); t:SetAlpha(0.4) end end
  return set
end
-- OneForAll spreads its tabs over the bar but keeps 40 px + a gap free at the right end for its Settings tab
-- (UI.LayoutTabs in UI/MainFrame.lua). Settings is a button above the bar now, so the tabs take the whole width
-- (Larry 2026-12-02): the same order, the same 4 px between them, each as wide as its glyph and name plus an equal
-- share of the free width, the last one ending exactly at the right margin.
function S.fillTabs(f)
  local inset, gap = UI.PANEL_INSET or 18, (UI.HDR and UI.HDR.tabGap) or 4
  local tabs, content = {}, 0
  for _, c in ipairs({ f:GetChildren() }) do
    if c._isTab and c:IsShown() then
      local _, _, _, x = c:GetPoint(1)
      tabs[#tabs + 1] = { b = c, x = x or 0 }; content = content + c:ContentWidth()
    end
  end
  if #tabs == 0 then return end
  table.sort(tabs, function(a, b) return a.x < b.x end)
  local total = (f:GetWidth() or 1040) - 2 * inset - gap * (#tabs - 1)
  local pad = math.max(8, math.floor((total - content) / (2 * #tabs)))
  local x = inset
  for i, t in ipairs(tabs) do
    local w = t.b:ContentWidth() + 2 * pad
    if i == #tabs then w = math.max(w, (f:GetWidth() or 1040) - inset - x) end
    local point, rel, relPoint, _, y = t.b:GetPoint(1)
    t.b:ClearAllPoints(); t.b:SetPoint(point or "TOPLEFT", rel or f, relPoint or "TOPLEFT", x, y or 0); t.b:SetWidth(w)
    x = x + w + gap
  end
end
function S.nativeTab(b)
  if b._nativeTab then return end
  b._nativeTab = true
  -- OneForAll marks the open tab with a brighter text
  local r = b._label and b._label:GetTextColor()
  local active = type(r) == "number" and r > 0.95
  for _, region in ipairs({ b:GetRegions() }) do
    if region ~= b.glyph and region.GetObjectType and region:GetObjectType() == "Texture" then sticky(region) end
  end
  local off, on = tabArt(b, "off", "BACKGROUND"), tabArt(b, "on", "BACKGROUND")
  tabArt(b, "off", "HIGHLIGHT")
  -- Blizzard's top tabs carry their text 4 px lower than OneForAll places it (PanelTemplates_SelectTab: -(-3) - 7);
  -- OneForAll re-places glyph and text on every click, so the shift sits on their SetPoint
  local function lower(region)
    if not region then return end
    local set = region.SetPoint
    function region:SetPoint(point, a, b2, c, d)
      if type(a) == "number" then return set(self, point, a, (b2 or 0) - 4) end
      if a == b then return set(self, point, a, b2, c, (d or 0) - 4) end
      return set(self, point, a, b2, c, d)
    end
  end
  lower(b.glyph); lower(b._label)
  if b._place then b._place(0, 0) end
  local origSetActive = b.SetActive
  function b:SetActive(isOn)
    origSetActive(self, isOn)
    isOn = isOn and true or false
    for _, t in ipairs(on) do t:SetShown(isOn) end
    for _, t in ipairs(off) do t:SetShown(not isOn) end
    if self._label then
      if isOn then self._label:SetTextColor(1, 1, 1) else self._label:SetTextColor(1, 0.82, 0) end
    end
    if self.glyph then self.glyph:SetVertexColor(1, 1, 1) end
  end
  b:SetActive(active)
end

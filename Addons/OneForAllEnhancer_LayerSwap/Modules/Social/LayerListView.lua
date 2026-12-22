-- The list of known layers and hosts in the layer window.
local _, enhancer = ...
local FLT, S = enhancer.OneForAll, enhancer.LayerSwap
if not (FLT and S) then return end
local L, Q = FLT.L, FLT.QoL

local UI = FLT.UI
if not (UI and UI.GoldButton) then return end

function S.BuildList(parent)
  local list = CreateFrame("Frame", nil, parent)
  local width = 320
  list:SetPoint("TOP", 0, -144)
  list:SetSize(width, 189)
  list:Hide()
  local offset, buttons = 0, {}
  local function choose(self)
    S.target = self.row
    list:Hide()
    S.Refresh()
  end
  for i = 1, 7 do
    local b = UI.GoldButton(list, "", width, 24)
    b:SetPoint("TOPLEFT", 0, -(i - 1) * 27)
    enhancer.Settings.Hint(b, L["Layer Swap"], L["Choose a destination before searching. A previously seen layer may have no host now."])
    b:SetScript("OnClick", choose)
    buttons[i] = b
  end
  function list:Update()
    local rows = S.Rows()
    offset = math.max(0, math.min(offset, #rows - 6))
    buttons[1]:SetLabel(L["Any other layer"])
    for i = 2, 7 do
      local b, row = buttons[i], rows[offset + i - 1]
      b.row = row
      if row then
        local state = row.here and L["You are here"] or row.count > 0 and L["Hosts: %d"]:format(row.count) or L["Previously seen"]
        b:SetLabel(row.label .. "    " .. (row.here and "|cff78ed99" or row.count > 0 and "|cff88caff" or "|cffaaaaaa") .. state .. "|r")
        b:SetEnabled(not row.here)
        b:Show()
      else b:Hide() end
    end
  end
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(self, delta) offset = offset - delta self:Update() end)
  list:SetScript("OnShow", function(self) offset = 0 self:Update() end)
  return list
end

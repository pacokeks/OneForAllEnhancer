local _, enhancer = ...
local FLT = enhancer.OneForAll
if not FLT then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL

-- Row helpers shared by all Enhancer settings pages. Rows stack downwards from
-- self.y inside self.rowParent; self.refreshers run whenever the page is shown.
local Builder = {}
Builder.__index = Builder

function Builder.New(parent)
  local content = CreateFrame("Frame", nil, parent)
  content:SetSize(parent:GetWidth() - 8, 1)
  return setmetatable({ parent = parent, content = content, rowParent = content, y = -4, refreshers = {} }, Builder)
end

function Builder:row(label, description, indent, tip)
  local holder = CreateFrame("Button", nil, self.rowParent)
  holder:SetPoint("TOPLEFT", 0, self.y)
  holder:SetPoint("TOPRIGHT", 0, self.y)
  holder:SetHeight(34)
  self.y = self.y - 36
  local highlight = holder:CreateTexture(nil, "HIGHLIGHT")
  highlight:SetAllPoints()
  highlight:SetColorTexture(FLT.SkinC(0.90, 0.66, 0.22, 0.06))
  local title = FLT.NewFS(holder, nil, "OVERLAY", "GameFontHighlight")
  title:SetPoint("TOPLEFT", 60 + (indent or 0), -3)
  title:SetText(L[label])
  local subtitle = FLT.NewFS(holder, nil, "OVERLAY", "GameFontDisableSmall")
  subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
  subtitle:SetText(description and L[description] or "")
  if tip then
    holder:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_NONE")
      GameTooltip:ClearAllPoints()
      GameTooltip:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 56, 2)
      GameTooltip:AddLine(L[label], 1, 0.82, 0)
      GameTooltip:AddLine(L[tip], 1, 1, 1, true)
      GameTooltip:Show()
    end)
    holder:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  return holder
end

function Builder:heading(label)
  UI.SectionTitle(self.rowParent, L[label], 4, self.y, -8)
  self.y = self.y - 30
end

function Builder:checkbox(label, description, indent, get, set, tip)
  local holder = self:row(label, description, indent, tip)
  local check = FLT.SkinBlizz(CreateFrame("CheckButton", nil, holder, "UICheckButtonTemplate"))
  check:SetSize(24, 24)
  check:SetPoint("LEFT", 8 + (indent or 0), 0)
  check:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
  holder:SetScript("OnClick", function() check:Click() end)
  self:addRefresher(function() check:SetChecked(get()) end)
  return holder
end

-- On/off row bound to a OneForAll QoL setting.
function Builder:option(key, label, description, indent, tip)
  self:checkbox(label, description, indent, function() return Q.Get(key) end, function(value) Q.Set(key, value) end, tip)
end

function Builder:addRefresher(refresh)
  self.refreshers[#self.refreshers + 1] = refresh
end

function Builder:resize(height)
  self.content:SetHeight(height)
  self.parent:SetHeight(height + 8)
end

-- pages[category](builder) fills one settings page; Panel.lua decides which page to show.
enhancer.Settings = { Builder = Builder, pages = {} }

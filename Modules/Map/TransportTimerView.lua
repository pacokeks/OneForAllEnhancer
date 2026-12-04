local _, enhancer = ...
local FLT = enhancer.OneForAll
local UI, L = FLT and FLT.UI, FLT and FLT.L
local Q = FLT and FLT.QoL
if not (UI and UI.FramedPanel and L and Q and FLT.NewFS and FLT.SetTex and CreateFrame) then return end

local view = {}
enhancer.TransportTimerView = view

local panel, rows = nil, {}
local width, rowHeight = 290, 40
local position = "nearbyTransportTimerPos"

local function placePanel(self)
  local offset = Q.Get(position) or { 0, -110 }
  self:ClearAllPoints()
  self:SetPoint("TOP", UIParent, "TOP", offset[1], offset[2])
end

local function stopDragging(self)
  if not self.moving then return end
  self.moving = nil
  self:StopMovingOrSizing()
  local x = self:GetCenter() - UIParent:GetCenter()
  local y = self:GetTop() - UIParent:GetTop()
  Q.Set(position, { x, y })
  placePanel(self)
end
local function createRow(index)
  local row = CreateFrame("Frame", nil, panel)
  row:SetPoint("TOPLEFT", 0, -(index - 1) * rowHeight)
  row:SetSize(width, rowHeight)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetSize(22, 22)
  row.icon:SetPoint("LEFT", 8, 2)
  row.title = FLT.NewFS(row, nil, "OVERLAY", "GameFontNormal")
  row.title:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
  row.title:SetJustifyH("LEFT")
  row.title:SetWordWrap(false)
  row.time = FLT.NewFS(row, nil, "OVERLAY", "GameFontHighlightSmall")
  row.time:SetPoint("RIGHT", -8, 2)
  row.title:SetPoint("RIGHT", row.time, "LEFT", -6, 0)
  local track = row:CreateTexture(nil, "ARTWORK")
  track:SetPoint("BOTTOMLEFT", 8, 5)
  track:SetSize(width - 16, 3)
  track:SetColorTexture(0, 0, 0, 0.55)
  row.fill = row:CreateTexture(nil, "OVERLAY")
  row.fill:SetPoint("LEFT", track, "LEFT")
  row.fill:SetHeight(3)
  row.fill:SetColorTexture(1, 0.78, 0.25, 0.95)
  rows[index] = row
  return row
end

function view.Row(index, icon, title, message, progress)
  if not panel then
    panel = CreateFrame("Frame", "OneForAllEnhancerTransportTimer", UIParent)
    placePanel(panel)
    panel:SetFrameStrata("MEDIUM")
    panel:SetClampedToScreen(true)
    UI.FramedPanel(panel)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", function(self)
      self.moving = true
      self:StartMoving()
    end)
    panel:SetScript("OnDragStop", stopDragging)
    panel:SetScript("OnHide", stopDragging)
  end
  local row = rows[index] or createRow(index)
  FLT.SetTex(row.icon, icon)
  row.title:SetText(title)
  row.time:SetText(message or L["No Timer Available"] or "No Timer Available")
  row.fill:SetShown(progress ~= nil and progress > 0)
  if progress and progress > 0 then row.fill:SetWidth(progress * (width - 16)) end
  row:Show()
end

function view.Finish(count)
  for i = count + 1, #rows do rows[i]:Hide() end
  if panel then
    if count > 0 then panel:SetSize(width, rowHeight * count) end
    panel:SetShown(count > 0)
  end
end

local LM = FLT.MapLandmarks
local labels = {}
local hookedMap
local function clearMap()
  for _, label in pairs(labels) do label:Hide() end
end

function view.Map(render, enabled)
  if not (enabled and LM and LM._pool and WorldMapFrame and WorldMapFrame:IsShown()) then
    clearMap()
    return
  end
  if not hookedMap then
    hookedMap = true
    WorldMapFrame:HookScript("OnHide", clearMap)
  end
  local mapID = WorldMapFrame:GetMapID()
  for _, pin in ipairs(LM._pool) do
    local entry, label = pin.entry, labels[pin]
    local text
    if type(entry) == "table" and pin:IsShown() then text = render(entry, mapID) end
    if text then
      if not label then
        label = FLT.NewFS(pin, nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("TOP", pin, "BOTTOM", 0, -1)
        label:SetJustifyH("CENTER")
        label:SetShadowOffset(1, -1)
        labels[pin] = label
      end
      label:SetText(text)
      label:Show()
    elseif label then label:Hide() end
  end
end

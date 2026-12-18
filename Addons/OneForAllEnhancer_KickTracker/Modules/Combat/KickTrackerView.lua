local _, enhancer = ...
local FLT, KT = enhancer.OneForAll, enhancer.KickTracker
local UI = FLT and FLT.UI
if not (KT and UI and UI.FramedPanel and UI.GoldButton and UI.CloseButton and FLT.NewFS) then return end
local L, Q = FLT.L, FLT.QoL
local function N(s) return s end

-- The KickTracker window: one row per group member with their kicks, dispels and removed debuffs. Five rows high at
-- first; drag the bottom right corner to resize. Hover a row for what was done how often.
local MIN_W, MAX_W = 190, 1024
local TOP, ROW_H, BOTTOM, SHOWN = 50, 16, 12, 5
local MIN_H, MAX_H = TOP + ROW_H + BOTTOM, TOP + 40 * ROW_H + BOTTOM
local COLUMNS = { -- right to left
  { kind = "cleanse", icon = "Interface\\Icons\\Spell_Holy_RemoveCurse", label = N"Debuffs removed" },
  { kind = "dispel", icon = "Interface\\Icons\\Spell_Holy_DispelMagic", label = N"Dispels" },
  { kind = "kick", icon = "Interface\\Icons\\Ability_Kick", label = N"Kicks" },
}
local LABELS = {}
for _, column in ipairs(COLUMNS) do LABELS[column.kind] = column.label end
local COL_W = 34
local frame, rows = nil, {}

local function classColor(class)
  local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if color then return color.r, color.g, color.b end
  return 1, 1, 1
end

KT.Columns = COLUMNS
local function showEffect(effect, spell)
  local source = effect.source
  local label = source and source ~= spell and (source .. " → " .. effect.name) or effect.name
  GameTooltip:AddDoubleLine("   → " .. label, effect.count .. "x", 0.6, 0.85, 1, 0.8, 0.9, 1)
  for _, target in ipairs(effect.targets) do
    GameTooltip:AddDoubleLine("       " .. target.name, target.count .. "x", 0.75, 0.75, 0.75, 0.75, 0.75, 0.75)
  end
end

function KT.ShowTooltip(owner, row)
  if not row.guid then return end
  GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
  GameTooltip:AddLine(row.name, classColor(row.class))
  local kind
  local list, casts, extra = KT.Details(row.guid, Q.Get("kickTrackerDetailed"), Q.Get("kickTrackerShowEffects"))
  for _, detail in ipairs(list) do
    if detail.kind ~= kind then
      kind = detail.kind
      GameTooltip:AddLine(L[LABELS[kind]], 1, 0.82, 0)
    end
    GameTooltip:AddDoubleLine(detail.spell, detail.count .. "x", 1, 1, 1, 1, 1, 1)
    for _, effect in ipairs(detail.effects) do showEffect(effect, detail.spell) end
    for _, target in ipairs(detail.targets) do -- detailed: whom it hit
      GameTooltip:AddDoubleLine("   → " .. target.name, target.count .. "x", 0.75, 0.75, 0.75, 0.75, 0.75, 0.75)
    end
  end
  if #casts > 0 then -- detailed: which casts the player's kicks stopped
    GameTooltip:AddLine(L["Interrupted casts"], 1, 0.82, 0)
    for _, cast in ipairs(casts) do
      GameTooltip:AddDoubleLine(cast.mob .. ": " .. cast.spell, cast.count .. "x", 1, 1, 1, 1, 1, 1)
    end
  end
  if extra and #extra > 0 then
    GameTooltip:AddLine(L["Other removals seen in the combat log"], 1, 0.82, 0)
    for _, effect in ipairs(extra) do
      GameTooltip:AddLine(effect.spell, 1, 1, 1)
      showEffect(effect, effect.spell)
    end
  elseif not kind and #casts == 0 then GameTooltip:AddLine(L["Nothing yet."], 0.6, 0.6, 0.6) end
  GameTooltip:Show()
end

local function row(index)
  if rows[index] then return rows[index] end
  local button = CreateFrame("Button", nil, frame)
  button:SetHeight(ROW_H)
  button:SetPoint("TOPLEFT", 10, -(TOP + (index - 1) * ROW_H))
  button:SetPoint("TOPRIGHT", -10, -(TOP + (index - 1) * ROW_H))
  local highlight = button:CreateTexture(nil, "HIGHLIGHT")
  highlight:SetAllPoints()
  highlight:SetColorTexture(1, 1, 1, 0.08)
  button.label = FLT.NewFS(button, nil, "OVERLAY", "GameFontHighlightSmall")
  button.label:SetPoint("LEFT", 2, 0)
  button.label:SetPoint("RIGHT", -(#COLUMNS * COL_W + 4), 0)
  button.label:SetJustifyH("LEFT")
  button.counts = {}
  for position, column in ipairs(COLUMNS) do
    local count = FLT.NewFS(button, nil, "OVERLAY", "GameFontHighlightSmall")
    count:SetWidth(COL_W)
    count:SetPoint("RIGHT", -(position - 1) * COL_W, 0)
    count:SetJustifyH("CENTER")
    button.counts[column.kind] = count
  end
  button:RegisterForDrag("LeftButton")
  button:SetScript("OnDragStart", function() frame:StartMoving() end)
  button:SetScript("OnDragStop", function() frame:StopMovingOrSizing(); frame.save() end)
  button:SetScript("OnEnter", function(self) KT.ShowTooltip(self, self) end)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[index] = button
  return button
end

function KT.SetCounts(counts, data)
  for kind, count in pairs(counts) do
    local live = data.live and data.live[kind]
    if live then -- the running fight, maybe secret: shown, never added (like the DamageMeter)
      count:SetText(("%d|cff33ff33+%s|r"):format(data[kind], live[1]))
    else
      count:SetText(data[kind] > 0 and data[kind] or "|cff6666660|r")
    end
  end
end

function KT.Refresh()
  if not (frame and frame:IsShown()) then return end
  local fit = math.max(1, math.floor((frame:GetHeight() - TOP - BOTTOM) / ROW_H + 0.01))
  local list = KT.Rows()
  for index = 1, math.max(#list, #rows) do
    local data = list[index]
    if data and index <= fit then
      local button = row(index)
      button.guid, button.name, button.class = data.guid, data.name, data.class
      button.label:SetText(Q.Get("kickTrackerFirstName") and data.name:match("^%S+") or data.name)
      button.label:SetTextColor(classColor(data.class))
      KT.SetCounts(button.counts, data)
      button:Show()
    elseif rows[index] then
      rows[index]:Hide()
    end
  end
end

local function create()
  frame = CreateFrame("Frame", "OFAEnhancerKickTracker", UIParent)
  local pos = Q.Get("kickTrackerPos") or { 0, 0 }
  local width = math.min(MAX_W, math.max(MIN_W, Q.Get("kickTrackerWidth") or 230))
  frame:SetSize(width, math.min(MAX_H, math.max(MIN_H, Q.Get("kickTrackerHeight") or (TOP + SHOWN * ROW_H + BOTTOM))))
  frame:SetPoint("CENTER", UIParent, "CENTER", pos[1], pos[2])
  frame:SetFrameStrata("MEDIUM")
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:SetResizable(true)
  if frame.SetResizeBounds then frame:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
  elseif frame.SetMinResize then frame:SetMinResize(MIN_W, MIN_H); frame:SetMaxResize(MAX_W, MAX_H) end
  frame:RegisterForDrag("LeftButton")
  function frame.save()
    local x, y = frame:GetCenter()
    local px, py = UIParent:GetCenter()
    Q.Set("kickTrackerPos", { math.floor(x - px), math.floor(y - py) })
    Q.Set("kickTrackerWidth", math.floor(frame:GetWidth()))
    Q.Set("kickTrackerHeight", math.floor(frame:GetHeight()))
  end
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); self.save() end)
  if enhancer.WindowBackground then enhancer.WindowBackground(frame, "kickTrackerBgAlpha") else UI.FramedPanel(frame) end

  local title = FLT.NewFS(frame, nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText(L["KickTracker"])
  local reset = UI.GoldButton(frame, "|TInterface\\Buttons\\UI-RefreshButton:12|t", 24, 18)
  local close = UI.CloseButton(frame, KT.Toggle)
  close:SetPoint("TOPRIGHT", -8, -8)
  reset:SetPoint("RIGHT", close, "LEFT", -4, 0)
  reset:SetScript("OnClick", KT.ConfirmReset)
  reset:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(L["Clear all counts"])
    GameTooltip:Show()
  end)
  reset:SetScript("OnLeave", function() GameTooltip:Hide() end)

  for position, column in ipairs(COLUMNS) do -- column heads: icons with their meaning on hover
    local head = CreateFrame("Frame", nil, frame)
    head:SetSize(COL_W, 16)
    head:SetPoint("TOPRIGHT", -10 - (position - 1) * COL_W, -TOP + 18)
    local icon = head:CreateTexture(nil, "ARTWORK")
    icon:SetSize(14, 14)
    icon:SetPoint("CENTER")
    icon:SetTexture(column.icon)
    head:EnableMouse(true)
    head:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(L[column.label])
      GameTooltip:Show()
    end)
    head:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end

  local grip = CreateFrame("Button", nil, frame)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -2, 2)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
  grip:SetScript("OnMouseUp", function() frame:StopMovingOrSizing(); frame.save() end)
  frame:SetScript("OnSizeChanged", KT.Refresh)
  frame:SetScript("OnShow", KT.Refresh)
end

function KT.SetShown(shown)
  if shown and not frame then create() end
  if frame then frame:SetShown(shown and true or false) end
end
KT.Apply()

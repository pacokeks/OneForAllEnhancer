-- The layer swap window opened by /layer.
local _, enhancer = ...
local FLT, S = enhancer.OneForAll, enhancer.LayerSwap
if not (FLT and S) then return end
local L, Q = FLT.L, FLT.QoL

local UI = FLT.UI
if not (S.BuildList and UI and UI.FramedPanel and UI.CloseButton and FLT.NewFS) then return end
local frame, current, area, selectLayer, swap, guild, host, status, list, count
local population, totals
local WIDTH, INNER = 260, 228

local function position()
  local pos = Q.Get("layerPosition") or { 0, 0 }
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER", pos[1], pos[2])
end

-- The status line wraps, so the window grows with long or translated messages.
local function layout()
  local top = list:IsShown() and 339 or 214
  status:SetPoint("TOPLEFT", 16, -top)
  local h = status.GetStringHeight and status:GetStringHeight() or 14
  frame:SetHeight(top + math.max(14, h or 14) + 30)
end

local function number(row, side)
  return row[side] and (row[side] .. (row.limited and "+" or "")) or "?"
end

local function line(row, label)
  local blue, red = number(row, "Alliance"), number(row, "Horde")
  if label then
    return label .. "  |cff529aff" .. blue .. "|r  ||  |cffff5050" .. red .. "|r"
  end
  return "|cff529aff" .. L["Alliance"] .. " " .. blue .. "|r  ||  |cffff5050" .. red .. " " .. L["Horde"] .. "|r"
end

function S.PaintPopulation()
  if not population then return end
  local near, zone = S.nearby, S.zoneCounts
  population:SetShown(near ~= nil or zone ~= nil)
  local zoneText
  if zone and zone.total ~= nil and not zone.Alliance and not zone.Horde then
    zoneText = L["Zone"] .. "  " .. zone.total .. (zone.truncated and "+" or "")
  elseif zone and not zone.ready then
    local pending = S.inFlight and S.inFlight.population and S.inFlight.snapshot == S.populationToken
    zoneText = L["Zone"] .. (pending and "  …" or zone.failed and "  —" or "  |cff80cfff/who|r")
  end
  if near and zone then
    totals:SetText(line(near, L["Nearby"]) .. "\n" .. (zoneText or line(zone, L["Zone"])))
    population:SetHeight(28)
  elseif near or zone then
    totals:SetText(zoneText or line(near or zone))
    population:SetHeight(22)
  end
  layout()
end

function S.Refresh()
  if not frame or not frame:IsShown() then return end
  local enabled, busy = S.Enabled(), S.run ~= nil
  if not enabled or busy then list:Hide() end
  current:SetText(S.Label())
  area:SetText(S.zoneName or "—")
  count:SetText((S.swaps or 0) .. " / 10")
  selectLayer:SetLabel((S.target and S.target.label or L["Any other layer"]) .. "  |TInterface\\Buttons\\Arrow-Down-Up:14|t")
  selectLayer:SetEnabled(enabled and not busy)
  if list:IsShown() then list:Update() end
  swap:SetLabel(busy and L["Cancel search"] or L["Swap layer"])
  guild:SetLabel(L["Ask guild"])
  host:SetLabel(Q.Get("layerHost") and "|cff78ed99" .. L["Hosting on"] .. "|r" or L["Hosting off"])
  for _, b in ipairs({ swap, guild, host }) do
    b:SetShown(not list:IsShown())
    b:SetEnabled(enabled and (not busy or b == swap))
  end
  status:SetText(S.message or (enabled and L["Ready"] or L["Layer Swap is disabled."]))
  layout()
end

local function build()
  frame = CreateFrame("Frame", "OFAEnhancerLayerSwap", UIParent)
  frame:Hide()
  frame:SetSize(WIDTH, 242)
  frame:SetFrameStrata("FULLSCREEN_DIALOG")
  frame:SetToplevel(true)
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) if not Q.Get("layerLocked") then self:StartMoving() end end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    local cx, cy = UIParent:GetCenter()
    Q.Set("layerPosition", { x - cx, y - cy })
  end)
  position()
  if enhancer.WindowBackground then enhancer.WindowBackground(frame, "layerBgAlpha") else UI.FramedPanel(frame) end
  UI.CloseButton(frame, function() frame:Hide() end):SetPoint("TOPRIGHT", -8, -8)
  local function label(y, font)
    local fs = FLT.NewFS(frame, nil, "OVERLAY", font or "GameFontNormal")
    fs:SetPoint("TOPLEFT", 16, -y)
    fs:SetWidth(INNER)
    fs:SetJustifyH("LEFT")
    return fs
  end
  label(12):SetText(L["Layer Swap"])
  label(40, "GameFontDisableSmall"):SetText(L["Your layer"])
  current, area = label(54, "GameFontNormalLarge"), label(78, "GameFontHighlightSmall")
  label(100, "GameFontDisableSmall"):SetText(L["Target layer"])
  status = label(214, "GameFontHighlightSmall")
  status:SetJustifyH("CENTER")

  local counter = CreateFrame("Button", nil, frame)
  counter:SetSize(64, 22)
  counter:SetPoint("BOTTOMLEFT", 12, 6)
  counter:SetFrameLevel(frame:GetFrameLevel() + 5)
  counter:EnableMouse(true)
  count = FLT.NewFS(counter, nil, "OVERLAY", "GameFontHighlightSmall")
  count:SetPoint("LEFT", 4, 0)
  counter:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(L["Layer Swap"] .. "  " .. count:GetText(), 1, 0.82, 0)
    GameTooltip:AddLine(L["Blizzard may temporarily block further layer swaps after about 10 in one zone. This counter resets when you change zones."], 1, 1, 1, true)
    GameTooltip:Show()
  end)
  local function hideTip(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
  end
  counter:SetScript("OnLeave", hideTip)
  counter:SetScript("OnHide", hideTip)
  population = CreateFrame("Button", nil, frame)
  population:SetScript("OnClick", S.RequestPopulation)
  population:SetPoint("BOTTOMRIGHT", -16, 3)
  population:SetSize(168, 22)
  population:SetFrameLevel(frame:GetFrameLevel() + 5)
  population:EnableMouse(true)
  totals = FLT.NewFS(population, nil, "OVERLAY", "GameFontHighlightSmall")
  totals:SetPoint("RIGHT", 0, 0)
  totals:SetJustifyH("RIGHT")
  population:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("|cff529aff" .. L["Alliance"] .. "|r  ||  |cffff5050" .. L["Horde"] .. "|r")
    if S.nearby then
      GameTooltip:AddLine(L["Counts visible players only. Hidden nameplates can reduce the count."], 1, 1, 1, true)
    end
    if S.zoneCounts then
      GameTooltip:AddLine(L["Zone players across layers"], 1, 0.82, 0)
      GameTooltip:AddLine(L["Click to refresh outside combat."], 1, 1, 1, true)
      if S.zoneCounts.failed then
        GameTooltip:AddLine(L["No usable /who reply. Type /layer debug for details."], 1, 0.65, 0.3, true)
      end
      GameTooltip:AddLine(L["Shows /who matches. A single number is the total without faction data. ? means unknown, + a minimum, and — no response."], 1, 1, 1, true)
    end
    GameTooltip:Show()
  end)
  population:SetScript("OnLeave", hideTip)
  population:SetScript("OnHide", hideTip)
  local function button(x, y, width, click)
    local b = UI.GoldButton(frame, "", width, 25)
    b:SetPoint("TOPLEFT", x, -y)
    b:SetScript("OnClick", click)
    return b
  end
  local settings = UI.GoldButton(frame, "|TInterface\\Buttons\\UI-OptionsButton:14|t", 26, 22)
  settings:SetPoint("TOPRIGHT", -40, -8)
  enhancer.Settings.Hint(settings, L["Layer Swap"], L["Open with /layer or /ofalayer. Searches share your zone and rounded map position."])
  settings:SetScript("OnClick", function()
    FLT:OpenPanel("qol")
    if UI.QoLSelect then UI.QoLSelect("layers") end
  end)
  list = S.BuildList(frame)
  selectLayer = button(16, 114, INNER, function() list:SetShown(not list:IsShown()) S.Refresh() end)
  swap = button(16, 148, 112, function()
    if S.run then S.Stop() else S.Search(false) end
  end)
  host = button(132, 148, 112, function() Q.Set("layerHost", not Q.Get("layerHost")) end)
  guild = button(16, 180, INNER, function() S.Search(true) end)
  enhancer.Settings.Hint(selectLayer, L["Layer Swap"], L["Choose a destination before searching. A previously seen layer may have no host now."])
  enhancer.Settings.Hint(host, L["Layer Swap"], L["Invite matching players while solo."])
  enhancer.Settings.Hint(guild, L["Layer Swap"], L["Posts a layer request in guild chat. The search stops after two minutes without an invitation."])
  enhancer.Settings.Hint(swap, L["Layer Swap"], L["Starts or cancels the host search. Requests include your zone and approximate position."])
  list:SetScript("OnHide", layout)
  list:HookScript("OnShow", layout)
  frame:SetScript("OnHide", function() S.PopulationOpen(false) list:Hide() end)
  frame:SetScript("OnShow", function() S.PopulationOpen(true) S.Refresh() end)
  Q.On("layerPosition", position)
end

function S.Toggle()
  if not frame then build() end
  if frame:IsShown() then frame:Hide() return end
  if S.Enabled() then S.UpdateZone() S.Scan() end
  frame:Show()
  frame:Raise()
end

SLASH_ONEFORALL_ENHANCER_LAYER1 = "/layer"
SLASH_ONEFORALL_ENHANCER_LAYER2 = "/ofalayer"
SlashCmdList.ONEFORALL_ENHANCER_LAYER = function(message)
  if type(message) == "string" and message:lower():match("^%s*debug%s*$") then
    print(L["Layer Swap"] .. " /who\n" .. S.WhoDebug())
    return
  end
  S.Toggle()
end

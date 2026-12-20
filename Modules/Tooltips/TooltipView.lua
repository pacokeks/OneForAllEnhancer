local _, enhancer = ...
local FLT, tip = enhancer.OneForAll, GameTooltip
local types = Enum and Enum.TooltipDataType
if not (FLT and FLT.QoL and tip and types and types.Unit and TooltipDataProcessor) then return end
local Q, L = FLT.QoL, FLT.L
local T = {}
enhancer.TooltipView = T
local function plain(v)
  if not (issecretvalue and issecretvalue(v)) then return v end
end
T.Plain = plain

local original, edges, tint, revision = {}, {}, nil, 0
local function save(region)
  if not region or original[region] then return end
  local text = plain(region:GetText())
  if not text then return end
  original[region] = {text, region:GetTextColor()}
  return text
end

local function reset()
  revision = revision + 1
  for region, old in pairs(original) do
    if plain(region:GetText()) == old.changed then
      region:SetText(old[1])
      region:SetTextColor(unpack(old, 2))
    end
    original[region] = nil
  end
  for _, edge in ipairs(edges) do edge:Hide() end
  if tint then tint:Hide() end
  if T.center then T.center:SetAlpha(T.alpha); T.center = nil end
  if T.scale then tip:SetScale(T.scale); T.scale = nil end
  if T.HidePortrait then T.HidePortrait() end
  if T.HideBars then T.HideBars() end
end

local function appearance(colour, border, background)
  if Q.Get("tipScale") then
    T.scale = tip:GetScale()
    tip:SetScale(T.scale * Q.Get("tipScalePct") / 100)
  end
  if Q.Get("tipOpacity") then
    local center = tip.NineSlice and tip.NineSlice.Center or tip.Center
    if center and center.GetAlpha then
      T.center, T.alpha = center, center:GetAlpha()
      center:SetAlpha(Q.Get("tipOpacityPct") / 100)
    end
  end
  if background and colour then
    if not tint then
      tint = tip:CreateTexture(nil, "BACKGROUND", nil, 7)
      tint:SetPoint("TOPLEFT", 3, -3)
      tint:SetPoint("BOTTOMRIGHT", -3, 3)
    end
    tint:SetColorTexture(colour.r, colour.g, colour.b, Q.Get("tipIntensity") / 100)
    tint:Show()
  end
  if not (border and colour) then return end
  local width = Q.Get("tipWidth")
  for i, side in ipairs({"TOP", "BOTTOM", "LEFT", "RIGHT"}) do
    local edge = edges[i] or tip:CreateTexture(nil, "OVERLAY")
    edges[i] = edge
    if i < 3 then
      edge:SetPoint(side .. "LEFT")
      edge:SetPoint(side .. "RIGHT")
      edge:SetHeight(width)
    else
      edge:SetPoint("TOP" .. side)
      edge:SetPoint("BOTTOM" .. side)
      edge:SetWidth(width)
    end
    edge:SetColorTexture(colour.r, colour.g, colour.b)
    edge:Show()
  end
end

local function icon(path, size)
  return ("|TInterface\\%s:%d:%d|t "):format(path, size, size)
end
local classifications = { rare = 4, elite = 1, rareelite = 6, worldboss = 8 }
local roles = { TANK = "tank", HEALER = "healer", DAMAGER = "dps" }
-- OneForAll registers its target row at login, after our tooltip post-call.
local function markTarget(unit, size)
  local stamp, guid = revision, plain(UnitGUID(unit))
  if not guid then return end
  C_Timer.After(0, function()
    if revision ~= stamp or tip:IsForbidden() or not tip:IsShown() or plain(UnitGUID(unit)) ~= guid then return end
    if not plain(UnitIsUnit(unit .. "target", "player")) then return end
    for i = 2, tip:NumLines() do
      local line = _G["GameTooltipTextLeft" .. i]
      local text = line and plain(line:GetText())
      if text and text:find(L["Target:"], 1, true) and save(line) then
        original[line].changed = icon("TargetingFrame\\UI-RaidTargetingIcon_8", size) .. text
        line:SetText(original[line].changed)
        return
      end
    end
  end)
end

local function details(unit, player, class, colour)
  local size = Q.Get("tipIcons") and Q.Get("tipIconSize") or 16
  local prefix, suffix = "", ""
  if player then
    local coords = Q.Get("tipClass") and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then
      prefix = ("|TInterface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES:%d:%d:0:0:256:256:%d:%d:%d:%d|t "):format(
        size, size, coords[1]*256, coords[2]*256, coords[3]*256, coords[4]*256)
    end
    if Q.Get("tipFaction") then
      local side = plain(UnitFactionGroup(unit))
      if side == "Alliance" or side == "Horde" then
        suffix = " " .. icon("TargetingFrame\\UI-PVP-" .. side, Q.Get("tipFactionSize"))
      end
    end
    if Q.Get("tipPvP") and plain(UnitIsPVP(unit)) then suffix = suffix .. " " .. icon("Icons\\INV_BannerPVP_03", size) end
    if Q.Get("tipRole") and UnitGroupRolesAssigned then
      local role = roles[plain(UnitGroupRolesAssigned(unit))]
      if role then suffix = suffix .. (" |A:roleicon-tiny-%s:%d:%d|a"):format(role, size, size) end
    end
    if Q.Get("tipStatus") then
      local flag = plain(UnitIsAFK(unit)) and (AFK or CHAT_FLAG_AFK) or plain(UnitIsDND(unit)) and (DND or CHAT_FLAG_DND)
      if flag then suffix = suffix .. " [" .. flag .. "]" end
    end
  elseif Q.Get("tipRare") then
    local mark = classifications[plain(UnitClassification(unit))]
    if mark then prefix = icon("TargetingFrame\\UI-RaidTargetingIcon_" .. mark, size) end
  end
  local name = GameTooltipTextLeft1
  if prefix ~= "" or suffix ~= "" or (player and Q.Get("tipName") and colour) then
    local text = save(name)
    if text then
      original[name].changed = prefix .. text .. suffix
      name:SetText(original[name].changed)
      if player and Q.Get("tipName") and colour then name:SetTextColor(colour.r, colour.g, colour.b) end
    end
  end
  local guild, rank
  if player and (Q.Get("tipRank") or Q.Get("tipGuild")) then
    guild, rank = GetGuildInfo(unit)
    guild, rank = plain(guild), plain(rank)
  end
  if Q.Get("tipTarget") and C_Timer then markTarget(unit, size) end
  if not guild then return end
  for i = 2, tip:NumLines() do
    local line = _G["GameTooltipTextLeft" .. i]
    local text = line and plain(line:GetText())
    if text and guild and text:find(guild, 1, true) and save(line) then
      if Q.Get("tipGuild") and guild == plain(GetGuildInfo("player")) then line:SetTextColor(0.35, 1, 0.45) end
      if Q.Get("tipRank") and rank and not text:find(rank, 1, true) then text = text .. " · " .. rank end
      original[line].changed = text
      line:SetText(text)
      break
    end
  end
end

tip:HookScript("OnTooltipCleared", reset)
tip:HookScript("OnHide", reset)
TooltipDataProcessor.AddTooltipPostCall(types.Unit, function(frame)
  if frame ~= tip or tip:IsForbidden() then return end
  reset()
  if not (Q.Get("tipBorder") or Q.Get("tipTint") or Q.Get("tipName") or Q.Get("tipScale")
      or Q.Get("tipOpacity") or Q.Get("tipPortrait") or Q.Get("tipHealth") or Q.Get("tipPower")
      or Q.Get("tipFaction") or Q.Get("tipClass") or Q.Get("tipPvP") or Q.Get("tipRank")
      or Q.Get("tipGuild") or Q.Get("tipRole") or Q.Get("tipRare") or Q.Get("tipStatus") or Q.Get("tipTarget")) then return end
  local _, unit = tip:GetUnit()
  if not plain(unit) and TooltipUtil and TooltipUtil.GetDisplayedUnit then
    _, unit = TooltipUtil.GetDisplayedUnit(tip)
  end
  unit = plain(unit)
  if not unit then return end
  local player = plain(UnitIsPlayer(unit))
  local class = player and plain(select(2, UnitClass(unit)))
  local colour = player and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if not player and FACTION_BAR_COLORS then colour = FACTION_BAR_COLORS[plain(UnitReaction(unit, "player"))] end
  appearance(colour, Q.Get("tipBorder"), Q.Get("tipTint"))
  details(unit, player, class, colour)
  if T.Portrait and Q.Get("tipPortrait") then T.Portrait(unit, player) end
  if T.Bars and (Q.Get("tipHealth") or Q.Get("tipPower")) then T.Bars(unit, colour) end
end)
if types.Item then
  TooltipDataProcessor.AddTooltipPostCall(types.Item, function(frame)
    if frame ~= tip or tip:IsForbidden() then return end
    reset()
    local colour
    if Q.Get("tipQuality") then
      local _, link = tip:GetItem()
      local info = C_Item and C_Item.GetItemInfo or GetItemInfo
      if plain(link) and info then
        local _, _, quality, _, _, _, _, _, slot = info(link)
        if slot and slot ~= "" and slot ~= "INVTYPE_NON_EQUIP_IGNORE" then colour = ITEM_QUALITY_COLORS[quality] end
      end
    end
    appearance(colour, true)
  end)
end

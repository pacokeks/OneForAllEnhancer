local _, enhancer = ...
local FLT, GS = enhancer.OneForAll, enhancer.GearScore
if not (FLT and FLT.QoL and FLT.L and GS and GS.Finder and hooksecurefunc) then return end

local Q, L, finder = FLT.QoL, FLT.L, GS.Finder
local plain = finder.plain
local rows = setmetatable({}, { __mode = "k" })
local browse, hovered, panel

local function listing(id)
  if not (Q.Get("gsGroupFinder") and plain(id)) then return end
  local result = plain(C_LFGList.GetSearchResultInfo(id))
  local count = result and plain(result.numMembers)
  if not count or count < 1 then return end
  local leader = finder.name(result.leaderName)
  if not leader then
    local first = plain(C_LFGList.GetSearchResultPlayerInfo(id, 1))
    leader = first and finder.name(first.name)
  end
  return leader, count, result
end

local function paint(row)
  local label = rows[row]
  if label then label:Hide() end
  local leader, _, result = listing(row.resultID)
  if not leader then return end
  if not label then
    local layer = CreateFrame("Frame", nil, row)
    layer:SetFrameLevel(row:GetFrameLevel() + 10)
    layer:SetAllPoints(row)
    label = layer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOPRIGHT", layer, "TOPRIGHT", -10, -4)
    rows[row] = label
  end
  local score = finder.lookup(leader)
  label:SetText(L["GS"] .. " " .. (score or "?"))
  if score and not plain(result.isDelisted) then
    label:SetTextColor(GS.Color(score))
  else
    label:SetTextColor(0.6, 0.6, 0.6)
  end
  label:Show()
end

local function details()
  if panel then panel:Hide() end
  local leader, count, result = listing(hovered)
  if not count then return end
  if leader and not plain(result.hasSelf) and not plain(result.isDelisted) then finder.query(leader) end
  local list, found = {}, false
  for i = 1, math.min(10, count) do
    local member = plain(C_LFGList.GetSearchResultPlayerInfo(hovered, i))
    local name = member and finder.name(member.name)
    if not name and count == 1 then name = leader end
    if name then
      local score, level, shared, age = finder.lookup(name)
      local class = member and plain(member.classFilename)
      local line = { name = name, color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class], text = "-" }
      if score then
        found = true
        line.score = score
        line.text = L["GS"] .. " " .. score .. "   " .. L["iLvl"] .. " " .. level
        if shared then line.text = line.text .. " " .. L["shared"] end
        if age and age >= 3600 then
          local ago = age >= 86400 and L["%dd ago"]:format(math.floor(age / 86400))
            or L["%dh ago"]:format(math.floor(age / 3600))
          line.text = line.text .. " " .. ago
        end
      end
      if name == leader or (member and plain(member.isLeader)) then
        table.insert(list, 1, line)
      else
        list[#list+1] = line
      end
    end
  end
  if not found then return end
  panel = panel or CreateFrame("GameTooltip", "OneForAllEnhancerGearScoreFinderTooltip", browse, "GameTooltipTemplate")
  panel:SetOwner(browse, "ANCHOR_NONE")
  panel:ClearLines()
  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", browse, "BOTTOMLEFT", 0, 0)
  panel:SetClampedToScreen(true)
  for _, line in ipairs(list) do
    local c = line.color
    local r, g, b = 0.6, 0.6, 0.6
    if line.score then r, g, b = GS.Color(line.score) end
    panel:AddDoubleLine(line.name, line.text, c and c.r or 1, c and c.g or 1, c and c.b or 1, r, g, b)
  end
  panel:Show()
  -- Blizzard positions the listing tooltip after the update hook.
  local id = hovered
  C_Timer.After(0, function()
    if hovered ~= id or not panel:IsShown() then return end
    local bottom = plain(browse:GetBottom())
    if bottom and bottom < panel:GetHeight() then
      panel:ClearAllPoints()
      panel:SetPoint("BOTTOMLEFT", browse, "TOPLEFT", 0, 0)
    end
  end)
end

function finder.refresh()
  for row in pairs(rows) do
    if row:IsVisible() then paint(row) end
  end
  if browse and browse:IsVisible() then details() end
end

function finder.install()
  if not (C_LFGList and C_LFGList.GetSearchResultInfo and C_LFGList.GetSearchResultPlayerInfo
    and LFGBrowseGroupDataDisplay_Update and LFGBrowseSearchEntryTooltip_UpdateAndShow) then return end
  hooksecurefunc("LFGBrowseGroupDataDisplay_Update", function(display)
    local row = display:GetParent()
    if row and row.ActivityName then
      if rows[row] == nil then rows[row] = false end
      paint(row)
    end
  end)
  hooksecurefunc("LFGBrowseSearchEntryTooltip_UpdateAndShow", function(frame, id)
    if not browse then
      frame:HookScript("OnHide", function()
        hovered = nil
        if panel then panel:Hide() end
      end)
    end
    browse, hovered = frame, plain(id)
    details()
  end)
  Q.On("gsGroupFinder", finder.refresh)
  return true
end

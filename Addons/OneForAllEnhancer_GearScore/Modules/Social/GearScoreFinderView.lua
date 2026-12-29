local _, enhancer = ...
local FLT, GS = enhancer.OneForAll, enhancer.GearScore
if not (FLT and FLT.QoL and FLT.L and GS and GS.Finder and hooksecurefunc) then return end

local Q, L, finder = FLT.QoL, FLT.L, GS.Finder
local plain = finder.plain
local rows = setmetatable({}, { __mode = "k" })
local browse, hovered, panel, hookedTooltip

-- mark: "~" in front of a score that includes enchants although they are not to be counted
local function lookup(name)
  local score, level, shared, age, enchanted, raw = finder.lookup(name)
  if Q.Get("gsEnchanted") then return enchanted or score, level, shared, age, "" end
  return score, level, shared, age, raw and "~" or ""
end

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
    if row.slots then -- EllesmereUI's row: role icons fill its right side
      label:SetPoint("LEFT", row.level, "RIGHT", 6, 0)
    else
      label:SetPoint("TOPRIGHT", layer, "TOPRIGHT", -10, -4)
    end
    rows[row] = label
  end
  local score, _, _, _, mark = lookup(leader)
  label:SetText(L["GS"] .. " " .. (score and mark .. score or "?"))
  if score and not plain(result.isDelisted) then
    label:SetTextColor(GS.Color(score))
  else
    label:SetTextColor(0.6, 0.6, 0.6)
  end
  label:Show()
  if not score then finder.want(leader) elseif mark == "~" and finder.exact then finder.exact() end
end

-- The first leader on screen that accept(name) agrees to; not ourselves, not a listing that is gone.
function finder.visibleLeader(accept)
  for row, label in pairs(rows) do
    if label and row:IsVisible() then
      local leader, _, result = listing(row.resultID)
      if leader and not plain(result.hasSelf) and not plain(result.isDelisted) and accept(leader) then return leader end
    end
  end
end

-- A leader on screen without a score who may be asked for it.
function finder.nextUnknown(askable)
  return finder.visibleLeader(function(name) return not finder.lookup(name) and askable(name) end)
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
      local score, level, shared, age, mark = lookup(name)
      local class = member and plain(member.classFilename)
      local line = { name = name, color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class], text = "-" }
      if score then
        found = true
        line.score = score
        line.text = L["GS"] .. " " .. mark .. score .. "   " .. L["iLvl"] .. " " .. level
        if mark == "~" and finder.exact then finder.exact(name) end
        if shared then line.text = line.text .. " " .. L["shared"] end
        if age and age >= 3600 then
          local ago = age >= 86400 and L["%dd ago"]:format(math.floor(age / 86400))
            or L["%dh ago"]:format(math.floor(age / 3600))
          line.text = line.text .. " " .. ago
        end
        local talents = GS.Talents and GS.Talents.text(name)
        if talents then line.text = talents .. "   " .. line.text end
      else
        finder.want(name)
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

local function leave()
  hovered = nil
  if panel then panel:Hide() end
end

-- EllesmereUI's group finder hides Blizzard's rows and draws its own, made as needed, three levels below the browser.
-- They carry the same resultID and are filled again for other players.
local findRows
local function adopt(row)
  if rows[row] ~= nil then return end
  rows[row] = false
  local function hover()
    browse, hovered = GameTooltip, plain(row.resultID)
    details()
  end
  row:HookScript("OnEnter", hover)
  row:HookScript("OnLeave", leave)
  hooksecurefunc(row.name, "SetText", function()
    paint(row)
    if GameTooltip:IsOwned(row) then hover() end
    findRows() -- a longer list comes with new rows
  end)
  paint(row)
end

local function walk(parent, depth)
  for _, child in ipairs({ parent:GetChildren() }) do
    if child.resultID and child.slots and child.act and child.level and child.name then
      adopt(child)
    elseif depth > 1 then
      walk(child, depth - 1)
    end
  end
end

local searching
function findRows()
  if searching then return end
  searching = true
  C_Timer.After(0.1, function() -- after EllesmereUI has drawn its list
    searching = false
    walk(LFGBrowseFrame, 3)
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
    if not hookedTooltip then
      hookedTooltip = true
      frame:HookScript("OnHide", leave)
    end
    browse, hovered = frame, plain(id)
    details()
  end)
  if C_AddOns and C_AddOns.IsAddOnLoaded("EllesmereUIGroupFinder") and LFGBrowseFrame and LFGBrowseFrame.UpdateResults then
    hooksecurefunc(LFGBrowseFrame, "UpdateResults", findRows)
  end
  Q.On("gsGroupFinder", finder.refresh)
  return true
end

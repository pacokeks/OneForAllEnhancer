-- Group finder filters: hides solo players of excluded roles and classes from the group browser and sorts the others.
local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.L and FLT.QoL and FLT.QoL.Get and FLT.QoL.On and CreateFrame and hooksecurefunc
    and InCombatLockdown and C_LFGList and C_LFGList.GetSearchResultInfo and C_LFGList.GetSearchResultPlayerInfo) then return end

local Q, L = FLT.QoL, FLT.L
local key = "groupSearchFilter"
local function N(s) return s end
local roles = {
  { "tank", N"Tank" },
  { "healer", N"Healer" },
  { "dps", N"DD" },
}
local classes = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local classOrder = {}
for i, class in ipairs(classes) do classOrder[class] = i end
local sortOrders = {
  { "default", N"Default order" },
  { "levelDown", N"Level, highest first" },
  { "levelUp", N"Level, lowest first" },
  { "class", N"Class" },
}
local sortBy = "default"
local excludedRoles, excludedClasses = {}, {}
local hiddenByID = {}
local browser, button, events

local function readable(value, expected)
  return (not issecretvalue or not issecretvalue(value)) and type(value) == expected
end

local function readableTable(value)
  return readable(value, "table") and (not canaccesstable or canaccesstable(value))
end

local function filterText(key)
  local v=Q.Get("groupPresets") and Q.Get(key)
  return type(v)=="string" and v or ""
end

local function hasExclusions()
  return filterText('groupArea')~='' or next(excludedRoles) ~= nil or next(excludedClasses) ~= nil
end

-- another player's listing without a group
local function isSolo(id)
  local info = C_LFGList.GetSearchResultInfo(id)
  return readableTable(info) and readable(info.hasSelf, "boolean") and not info.hasSelf
    and readable(info.numMembers, "number") and info.numMembers == 1
end

local function isExcluded(id)
  if not isSolo(id) then return false end
  local player = C_LFGList.GetSearchResultPlayerInfo(id, 1)
  if not readableTable(player) then return false end
  local zone=filterText("groupArea")
  if zone~="" and readable(player.areaName,"string") and player.areaName~=""
    and not (strlower or string.lower)(player.areaName):find((strlower or string.lower)(zone),1,true) then return true end
  local class = player.classFilename
  if readable(class, "string") and excludedClasses[class] then return true end
  local offered = player.lfgRoles
  if not next(excludedRoles) or not readableTable(offered) then return false end
  local hasRole = false
  for _, entry in ipairs(roles) do
    local role = entry[1]
    local value = offered[role]
    local known = readable(value, "boolean")
    if not excludedRoles[role] and (not known or value) then return false end
    if known and value then hasRole = true end
  end
  return hasRole
end

local function prune(parent)
  local nodes = parent:GetNodes()
  local changed = false
  for i = #nodes, 1, -1 do
    local node = nodes[i]
    local data = node:GetData()
    local remove
    if readable(data.resultID, "number") then
      remove = isExcluded(data.resultID)
      hiddenByID[data.resultID] = remove
    elseif data.dividerType and prune(node) then
      changed = true
      remove = #node:GetNodes() == 0
    end
    if remove then
      parent:Remove(node, true)
      changed = true
    end
  end
  return changed
end

-- lower ranks come first, unreadable players last
local function rank(id)
  local player = C_LFGList.GetSearchResultPlayerInfo(id, 1)
  if not readableTable(player) then return math.huge end
  local level = readable(player.level, "number") and player.level
  if sortBy == "class" then
    local class = readable(player.classFilename, "string") and classOrder[player.classFilename]
    return class and class * 1000 - (level or 0) or math.huge
  end
  return level and (sortBy == "levelDown" and -level or level) or math.huge
end

-- Sorts the drawn rows, not Blizzard's result table: that one feeds its protected search, which taint would block.
local function sortRows(parent)
  local nodes, places, rows = parent:GetNodes(), {}, {}
  local changed = false
  for i, node in ipairs(nodes) do
    local data = node:GetData()
    if readable(data.resultID, "number") then
      if isSolo(data.resultID) then
        places[#places + 1] = i
        rows[#rows + 1] = { node = node, rank = rank(data.resultID), place = i }
      end
    elseif data.dividerType and sortRows(node) then
      changed = true
    end
  end
  table.sort(rows, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    return a.place < b.place
  end)
  for i, row in ipairs(rows) do
    if row.place ~= places[i] then changed = true end
    nodes[places[i]] = row.node
  end
  return changed
end

local function afterResults(frame)
  hiddenByID = {}
  local filtering, sorting = hasExclusions(), sortBy ~= "default"
  if not (Q.Get(key) and (filtering or sorting)) or frame.searching or frame.searchFailed then return end
  if InCombatLockdown() then
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    return
  end
  local provider = frame.ScrollBox:GetDataProvider()
  if not (provider and provider.GetRootNode and provider.Invalidate) then return end
  local root = provider:GetRootNode()
  local pruned = filtering and prune(root)
  local sorted = sorting and sortRows(root)
  if not (pruned or sorted) then return end
  provider:Invalidate()
  if #root:GetNodes() == 0 then
    frame.NoResultsFound:SetText(L["No results match your filters."])
    frame.NoResultsFound:Show()
  end
end

local function refresh()
  if not browser then return end
  if InCombatLockdown() then
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
  elseif browser:IsVisible() then
    browser:UpdateResults()
  end
end

local function addCheck(menu, label, excluded, value)
  menu:CreateCheckbox(label, function() return not excluded[value] end, function()
    excluded[value] = not excluded[value] or nil
    refresh()
  end)
end

local function copy(t)
  local out={}
  for k,v in pairs(t or {}) do out[k]=v end
  return out
end
local function search()
  refresh()
  local api=C_LFGList
  if not (browser and browser.CategoryDropdown and browser.ActivityDropdown and api.Search
      and api.GetDefaultLanguageSearchFilter and api.GetAvailableLanguageSearchFilter)
    or browser.searching or InCombatLockdown() then return end
  local category=browser.CategoryDropdown:GetValue()
  if not category or category<=0 then return end
  local allowed=copy(api.GetDefaultLanguageSearchFilter())
  local wanted=filterText("groupLanguage"):lower()
  for _,locale in ipairs(api.GetAvailableLanguageSearchFilter()) do
    if wanted:find(locale:lower(),1,true) then allowed[locale]=true end
  end
  local activities=browser.ActivityDropdown.selectedValues
  if not activities or #activities==0 then
    if not LFGUtil_GetFilteredActivities then return end
    activities=LFGUtil_GetFilteredActivities(category)
  end
  api.Search(category,0,0,allowed,false,nil,activities)
end
local function presets(menu)
  local all=Q.Get("groupFilters") or {}
  menu:CreateButton(L["Search"],search)
  for i=1,3 do
    local preset=all[i]
    if preset then
      menu:CreateButton(("%d · %s %s"):format(i,preset.zone,preset.lang),function()
        excludedRoles,excludedClasses,sortBy=copy(preset.roles),copy(preset.classes),preset.sort
        Q.Set("groupArea",preset.zone)
        Q.Set("groupLanguage",preset.lang)
        search()
      end)
    end
    menu:CreateButton(L["Save preset %d"]:format(i),function()
      local slots=copy(Q.Get("groupFilters"))
      slots[i]={roles=copy(excludedRoles),classes=copy(excludedClasses),sort=sortBy,
        zone=filterText("groupArea"),lang=filterText("groupLanguage")}
      Q.Set("groupFilters",slots)
    end)
  end
end

local function createButton()
  button = CreateFrame("DropdownButton", nil, browser, "WowStyle1DropdownTemplate")
  button:SetSize(135, 24)
  button:SetPoint("BOTTOM", browser, "BOTTOM", 0, 18)
  button:OverrideText(L["Filter"])
  button:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(L["Group finder filters"], 1, .82, 0)
    GameTooltip:AddLine(L["Look for the Filter button in the group browser. Only solo players are filtered; groups are always shown."], 1, 1, 1, true)
    GameTooltip:Show()
  end)
  button:HookScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
  button:SetupMenu(function(_, menu)
    if Q.Get("groupPresets") then presets(menu) end
    menu:CreateTitle(L["Roles"])
    for _, entry in ipairs(roles) do addCheck(menu, L[entry[2]], excludedRoles, entry[1]) end
    menu:CreateDivider()
    menu:CreateTitle(L["Classes"])
    for _, class in ipairs(classes) do
      local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]
      if name then addCheck(menu, name, excludedClasses, class) end
    end
    menu:CreateDivider()
    menu:CreateButton(L["Select all"], function()
      for role in pairs(excludedRoles) do excludedRoles[role] = nil end
      for class in pairs(excludedClasses) do excludedClasses[class] = nil end
      refresh()
    end)
    menu:CreateDivider()
    menu:CreateTitle(L["Sort order"])
    for _, entry in ipairs(sortOrders) do
      menu:CreateRadio(L[entry[2]], function(order) return sortBy == order end, function(order)
        sortBy = order
        refresh()
      end, entry[1])
    end
  end)
end

-- EllesmereUI's group finder turns Blizzard's list invisible and draws its own from the same results; our filters only
-- reach Blizzard's rows
local function showButton()
  local list = browser.ScrollBox
  button:SetShown(Q.Get(key) and not (list.GetAlpha and list:GetAlpha() == 0))
end

local function applySetting()
  if not browser then return end
  if InCombatLockdown() then
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    return
  end
  local enabled = Q.Get(key)
  if enabled and not button then createButton() end
  if button then showButton(); refresh() end
  if enabled then
    events:RegisterEvent("LFG_LIST_SEARCH_RESULT_UPDATED")
  else
    events:UnregisterEvent("LFG_LIST_SEARCH_RESULT_UPDATED")
  end
end

local function attach()
  local frame = LFGBrowseFrame
  if not (frame and frame.UpdateResults and frame.NoResultsFound and frame.ScrollBox
      and frame.ScrollBox.GetDataProvider) then return false end
  browser = frame
  hooksecurefunc(browser, "UpdateResults", afterResults)
  if EllesmereUI and browser.ScrollBox.SetAlpha then
    hooksecurefunc(browser.ScrollBox, "SetAlpha", function() if button then showButton() end end)
  end
  return true
end

local function onEvent(_, event, id)
  if event == "ADDON_LOADED" then
    if attach() then
      events:UnregisterEvent(event)
      applySetting()
    end
  elseif event == "PLAYER_REGEN_ENABLED" then
    events:UnregisterEvent(event)
    applySetting()
  elseif Q.Get(key) and browser:IsVisible() and readable(id, "number") and hiddenByID[id] ~= nil then
    if InCombatLockdown() then
      events:RegisterEvent("PLAYER_REGEN_ENABLED")
    elseif hiddenByID[id] ~= isExcluded(id) then
      refresh()
    end
  end
end

local function update()
  if Q.Get(key) then
    if not events then
      events = CreateFrame("Frame")
      events:SetScript("OnEvent", onEvent)
    end
    if not browser and not attach() then events:RegisterEvent("ADDON_LOADED"); return end
  end
  if events then events:UnregisterEvent("ADDON_LOADED") end
  applySetting()
end

Q.On(key, update)
update()

-- Settings page of the Bagnon sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL

local function N(s) return s end

local function bagnonSortSettings(page)
  local key = "bagnonBlizzardStyleSort"
  local refresh
  page:checkbox("Blizzard-style Bagnon sorting", "Use Blizzard-style ordering with Bagnon's slot locks in your bags and personal bank.", nil,
    function() return Q.Get(key) end, function(value)
      Q.Set(key, value)
      if refresh then refresh() end
    end)
  if not enhancer.GetBagnonSortOrder then return end

  local holder = page:row("Sort order", "Reorder groups and free slots for the next Bagnon sort.", 16)
  local edit = UI.GoldButton(holder, L["Edit"], 110, 22)
  edit:SetPoint("RIGHT", -10, 0)
  local opened, rows, order = false, {}
  local finish = page:collapsible(function() return opened end)
  local function move(index, offset)
    if not opened or not Q.Get(key) or not order[index + offset] then return end
    order[index], order[index + offset] = order[index + offset], order[index]
    Q.Set("bagnonSortOrder", order)
    refresh()
  end
  local function editorRow()
    local blank = ""
    local row = page:row(blank, nil, 16, "Reorder groups and free slots for the next Bagnon sort.")
    -- The editor's changing labels are reached via the searchable Sort order row.
    page.rows[#page.rows] = nil
    return row
  end
  for index in ipairs(enhancer.GetBagnonSortOrder()) do
    local row = editorRow()
    local up = UI.GoldButton(row, L["Move up"], 96, 22)
    local down = UI.GoldButton(row, L["Move down"], 96, 22)
    down:SetPoint("RIGHT", -10, 0)
    up:SetPoint("RIGHT", down, "LEFT", -4, 0)
    up:SetScript("OnClick", function() move(index, -1) end)
    down:SetScript("OnClick", function() move(index, 1) end)
    rows[index] = { title = row.title, up = up, down = down }
  end
  local resetRow = editorRow()
  local reset = UI.GoldButton(resetRow, L["Restore default order"], 190, 22)
  Settings.Hint(reset, L["Restore default order"], L["Restores the default group order immediately. Bag contents move only on the next sort."])
  reset:SetPoint("RIGHT", -10, 0)
  reset:SetScript("OnClick", function()
    Q.Set("bagnonSortOrder", {})
    refresh()
  end)
  finish()

  refresh = function()
    local enabled = not not Q.Get(key)
    if not enabled then opened = false end
    edit:SetEnabled(enabled)
    if opened then
      local labels, customized
      order, labels, customized = enhancer.GetBagnonSortOrder()
      reset:SetEnabled(customized)
      for index, row in ipairs(rows) do
        row.title:SetText(L[labels[order[index]]])
        row.up:SetEnabled(index > 1)
        row.down:SetEnabled(index < #rows)
      end
    end
    page.refreshLayout()
  end
  local function toggle()
    if not Q.Get(key) then return end
    opened = not opened
    refresh()
  end
  edit:SetScript("OnClick", toggle)
  holder:SetScript("OnClick", toggle)
  page:addRefresher(refresh)
end

local function itemSettings(page)
  page:heading("Item information")
  page:option("bagnonMoveLock", "Automatically reposition padlocks", "Move the padlock to the top right while a number is shown.")
  local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  if loaded and loaded("Bagnon_ItemInfo") then
    page:row("Bagnon_ItemInfo is active", "Disable Bagnon_ItemInfo and type /reload to use Enhancer's item labels and junk effects.")
    return
  end
  local function toggle(key, tip)
    return function() return Q.Get(key) end, function(value)
      Q.Set(key, value)
      page.refreshLayout()
    end, tip
  end
  page:checkbox("Show item levels and bag capacity", nil, nil, toggle("bagnonItemLevel", N"Use the same minimum for equipment level and bag slots. For example, 16 hides labels on bags with fewer than 16 slots."))
  local finish = page:collapsible(function() return Q.Get("bagnonItemLevel") end)
  local minimum = page:row("Minimum item level", "Also applies to bag capacity.")
  page:slider(minimum, 1, 60,
    function() return Q.Get("bagnonMinimumLevel") end, function(v) Q.Set("bagnonMinimumLevel", v) end)
  finish()
  page:checkbox("Show unbound items", "Mark items that bind on equip (BoE) or use (BoU).", nil, toggle("bagnonItemBind"))
  finish = page:collapsible(function() return Q.Get("bagnonItemLevel") or Q.Get("bagnonItemBind") end)
  page:option("bagnonRarity", "Color labels by item quality", nil, nil, "Colors item labels by rarity. Enable item numbers or binding labels first.")
  finish()
  page:checkbox("Highlight junk items", nil, nil, toggle("bagnonJunk", N"Enable this to choose greyscale, darkening or both for poor-quality items."))
  finish = page:collapsible(function() return Q.Get("bagnonJunk") end)
  page:option("bagnonJunkGray", "Desaturate junk items", nil, nil, "Greyscale removes color. Darkening reduces brightness by the chosen amount. Both effects skip locked items.")
  page:checkbox("Darken junk items", nil, nil, toggle("bagnonJunkDark", N"Greyscale removes color. Darkening reduces brightness by the chosen amount. Both effects skip locked items."))
  finish()
  finish = page:collapsible(function() return Q.Get("bagnonJunk") and Q.Get("bagnonJunkDark") end)
  local intensity = page:row("Darkening intensity (%)", nil, nil, "Greyscale removes color. Darkening reduces brightness by the chosen amount. Both effects skip locked items.")
  page:slider(intensity, 10, 100,
    function() return Q.Get("bagnonJunkIntensity") end, function(v) Q.Set("bagnonJunkIntensity", v) end, 5)
  finish()
end

-- The "Bagnon (Enh.)" tab.
function Settings.pages.bagnon(page)
  page:heading("Bagnon")
  bagnonSortSettings(page)
  page:option("bagnonAltClickLock", "Alt-click to lock Bagnon slots", "Alt-left-click a slot in your bags or personal bank to lock or unlock it for Bagnon's local sort.")
  page:option("bagnonLockIcons", "Show Bagnon slot padlocks", "Mark locked slots even outside Bagnon's lock mode.")
  itemSettings(page)
end

-- Bag Enhancements keeps the original page key for existing shortcuts.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL

local function sortSettings(page)
  page:heading("Sorting and slot locks")
  local refresh
  if not enhancer.GetBagnonSortOrder then return end

  local holder = page:row("Sort order", "Item groups and free slots.", 16, "Shared by the Enhancer commands and Bagnon’s Blizzard-style sort.")
  local edit = UI.GoldButton(holder, L["Edit"], 110, 22)
  edit:SetPoint("RIGHT", -10, 0)
  local opened, rows, order = false, {}
  local finish = page:collapsible(function() return opened end)
  local function move(index, offset)
    if not opened or not order[index + offset] then return end
    order[index], order[index + offset] = order[index + offset], order[index]
    Q.Set("bagnonSortOrder", order)
    refresh()
  end
  local function editorRow()
    local blank = ""
    local row = page:row(blank, nil, 16, "Shared by the Enhancer commands and Bagnon’s Blizzard-style sort.")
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
    opened = not opened
    refresh()
  end
  edit:SetScript("OnClick", toggle)
  holder:SetScript("OnClick", toggle)
  page:addRefresher(refresh)
end

local function itemSettings(page)
  page:heading("Bagnon item information")
  page:option("bagnonMoveLock", "Automatically reposition padlocks", "Move the padlock to the top right while a number is shown.")
  local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  if loaded and loaded("Bagnon_ItemInfo") then
    page:row("Bagnon_ItemInfo is active", "Disable Bagnon_ItemInfo and type /reload to use Enhancer's item labels and junk effects.")
    return
  end
  Settings.BagItemOptions(page, "bagnon")
end

function Settings.pages.bagnon(page)
  local tips = Settings.setupTips or {}
  page:heading("All supported bags")
  page:option("bagMarks", "Item marks", "Enable item marks, then /ofamark keep, review or clear followed by an item link.")
  page:option("openContainers", "Automatically open loot containers in your bags", "Includes containers already in your bags. Close vendors and mail first.")
  Settings.OpenContainersList(page)
  page:option("hearthstoneCooldown", "Hearthstone cooldown", "Shows time left on the Hearthstone in your bags when no timer is visible.")
  page:option("easyItemDestroy", "Easy item destroy", "Skip typing the confirmation text when destroying items. You still confirm with a click.", nil,
    tips.easyItemDestroy)
  page:heading("Recipes")
  page:option("merchantKnownRecipes", "Highlight learned recipes", "Marks recipes you already know in green at merchants.", nil,
    tips.merchantKnownRecipes)
  page:option("bagKnownRecipes", "Highlight learned recipes in bags and bank",
    "Marks learned recipes green in your bags and personal bank, independently of merchants.")
  page:option("merchantBlockedRecipes", "Mark recipes you can't learn yet", "Shows a red X and the required skill or level at vendors, in bags and in the bank.")
  page:option("recipeUseSkill", "Compare profession skill", "Turn off to use the crafted item’s required level instead.", 16)
  page:option("recipeSwapSides", "Swap X and level", "Puts the red X on the left and the level on the right.", 16)
  local crossRow = page:row("Recipe X size", "Adjusts the red X in pixels.", 16)
  page:slider(crossRow, 12, 22, function() return Q.Get("recipeXSize") end,
    function(value) Q.Set("recipeXSize", value) end)
  page:option("recipeXOutline", "Outline the X", "Adds a dark outline for contrast on bright icons.", 16)

  sortSettings(page)
  page:heading("Blizzard, Baganator and Ellesmere")
  page:option("bagSlotLocks", "Alt-click to lock slots",
    "Alt-left-click a slot to lock or unlock it for /ofae bagsort and /ofae banksort.", nil,
    "Use /ofae bagsort for bags and /ofae banksort at your personal bank. These commands skip specialty bags. Native sort buttons ignore Enhancer locks. Baganator item locks are separate.")
  page:option("bagLockIcons", "Show slot padlocks", "Marks the physical slot. The lock stays there when you move the item.")
  page:option("bagMoveLock", "Automatically reposition padlocks", "Move the padlock to the top right while a number is shown.", 16)
  page:heading("Blizzard Bags")
  Settings.BagItemOptions(page, "blizzard")
  local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  if loaded and loaded("Baganator") then
    page:heading("Baganator")
    page:row("Applies to the current character in single-bag and category views.", nil, nil, "Live bags and personal bank only. Enhancer replaces matching Baganator labels while enabled.")
    Settings.BagItemOptions(page, "baganator")
  end
  if loaded and loaded("EllesmereUIBags") then
    page:heading("EllesmereUI Bags")
    Settings.BagItemOptions(page, "ellesmere")
  end
  if not (loaded and loaded("Bagnon")) then return end
  page:heading("Bagnon")
  page:option("bagnonBlizzardStyleSort", "Blizzard-style Bagnon sorting",
    "Use Blizzard-style ordering with Bagnon's slot locks in your bags and personal bank.")
  page:option("bagnonAltClickLock", "Alt-click to lock Bagnon slots", "Alt-left-click a slot in your bags or personal bank to lock or unlock it for Bagnon's local sort.")
  page:option("bagnonLockIcons", "Show Bagnon slot padlocks", "Mark locked slots even outside Bagnon's lock mode.")
  itemSettings(page)
end

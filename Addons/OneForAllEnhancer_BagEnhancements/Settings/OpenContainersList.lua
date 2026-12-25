local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL
local function N(s) return s end -- marks a text that is translated where it is shown
local HELP = N"Listed containers stay closed in your bags. You can still open them yourself. Enter names in your game language. Capitalization does not matter."

-- The containers that stay shut: a box to add an item ID or name, below it one row per entry.
function Settings.OpenContainersList(page)
  local key = "openContainersSkip"
  local holder = page:row("Never open these containers", "Item ID or exact item name.", 16, HELP)
  local add = UI.GoldButton(holder, L["Add"], 90, 22, nil, 11)
  add:SetPoint("RIGHT", -10, 0)
  local box = FLT.SkinBlizz(CreateFrame("EditBox", nil, holder, "InputBoxTemplate"))
  box:SetSize(170, 20)
  box:SetPoint("RIGHT", add, "LEFT", -10, 0)
  box:SetAutoFocus(false)
  local rows, refresh = {}, nil
  page:collapsible(function() return #Q.Get(key) > 0 end)()
  local block = page.blocks[#page.blocks]

  -- Saves a changed copy: Q.Get may hand out the default table.
  local function change(edit)
    local list = {}
    for i, entry in ipairs(Q.Get(key)) do list[i] = entry end
    edit(list)
    Q.Set(key, list)
    refresh()
  end
  local function entryRow(index)
    local parent, y, blank = page.rowParent, page.y, ""
    page.rowParent, page.y = block.body, -(index - 1) * 36
    local row = page:row(blank, nil, 16, HELP)
    page.rows[#page.rows] = nil -- the search finds the list by its own row
    page.rowParent, page.y = parent, y
    local remove = UI.GoldButton(row, L["Remove"], 90, 22, nil, 11)
    remove:SetPoint("RIGHT", -10, 0)
    remove:SetScript("OnClick", function() change(function(list) table.remove(list, index) end) end)
    return row
  end
  refresh = function()
    local list = Q.Get(key)
    for index, entry in ipairs(list) do
      rows[index] = rows[index] or entryRow(index)
      local label = entry
      if type(entry) == "number" then
        local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(entry)
        if not name and Item and Item.CreateFromItemID and C_Item.DoesItemExistByID and C_Item.DoesItemExistByID(entry) then
          Item:CreateFromItemID(entry):ContinueOnItemLoad(function()
            if C_Item.GetItemNameByID(entry) then refresh() end
          end)
        end
        label = name and ("%s (%d)"):format(name, entry) or L["Item ID: %d"]:format(entry)
      end
      rows[index].title:SetText(label)
    end
    for index, row in ipairs(rows) do row:SetShown(index <= #list) end
    block.height = #list * 36
    block.body:SetHeight(math.max(1, block.height))
    page.refreshLayout()
  end
  local function addTyped()
    local entry = box:GetText():match("^%s*(.-)%s*$")
    if entry == "" then return end
    if entry:match("^%d+$") then entry = tonumber(entry) end
    box:SetText("")
    box:ClearFocus()
    for _, listed in ipairs(Q.Get(key)) do if listed == entry then return end end
    change(function(list) list[#list + 1] = entry end)
  end
  add:SetScript("OnClick", addTyped)
  box:SetScript("OnEnterPressed", addTyped)
  box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
  page:addRefresher(refresh)
end

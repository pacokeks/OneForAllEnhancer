local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings = enhancer.Settings
if not (FLT and Settings) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL
local function N(s) return s end -- marks a text that is translated where it is shown

-- Set arrows: an on/off row, then one row per arrow (colour, equipment set, spec) that collapses while it is off.
function Settings.SetArrowsSection(page)
  local SA = enhancer.SetArrows
  if not SA then return end
  page:heading("Equipment set arrows")
  page:checkbox("Show set arrows in the Armory", "Marks Armory items that are an upgrade for a saved equipment set, in that set's colour.", nil,
    function() return Q.Get("setArrows") end, function(value)
      Q.Set("setArrows", value)
      page.refreshLayout()
    end, "Uses OneForAll's Gear Value to compare. Set up to three arrows below.")
  local finish = page:collapsible(function() return Q.Get("setArrows") end)
  for i, label in ipairs({ N"First arrow", N"Second arrow", N"Third arrow" }) do
    local colorKey = "setArrowColor" .. i
    local function slot() return SA.Slots()[i] or {} end
    local holder = page:row(label, nil, nil,
      "Choose the equipment set this arrow compares with, the specialization whose stat weights decide what is an upgrade, and the arrow's colour.")
    local button = UI.GoldButton(holder, "", 50, 22, nil, 11)
    button:SetPoint("RIGHT", -10, 0)
    local swatch = button:CreateTexture(nil, "OVERLAY")
    swatch:SetSize(30, 12)
    swatch:SetPoint("CENTER")
    button:SetScript("OnClick", function()
      UI.PickColor(Q.Get(colorKey), function(r, g, b)
        Q.Set(colorKey, { r, g, b })
        swatch:SetColorTexture(r, g, b)
      end)
    end)
    local function picker(anchor, width)
      local p = FLT.SkinBlizz(CreateFrame("DropdownButton", nil, holder, "WowStyle1DropdownTemplate"))
      p:SetSize(width, 22)
      p:SetPoint("RIGHT", anchor, "LEFT", -6, 0)
      return p
    end
    local specs = picker(button, 140)
    local sets = picker(specs, 140)
    local function refresh()
      swatch:SetColorTexture(unpack(Q.Get(colorKey)))
      sets:OverrideText(slot().set or L["None"])
      local label = L["Active spec"]
      for _, o in ipairs(SA.Specs()) do if o.key and o.key == slot().spec then label = o.label end end
      specs:OverrideText(label)
    end
    sets:SetupMenu(function(_, menu)
      menu:SetScrollMode(240)
      menu:CreateRadio(L["None"], function() return slot().set == nil end, function() SA.SetSlot(i, "set", nil); refresh() end)
      local names = SA.SetNames()
      if #names == 0 then menu:CreateTitle(L["No equipment sets found"]) end
      for _, name in ipairs(names) do
        menu:CreateRadio(name, function(n) return slot().set == n end, function(n) SA.SetSlot(i, "set", n); refresh() end, name)
      end
    end)
    specs:SetupMenu(function(_, menu)
      menu:SetScrollMode(240)
      for _, o in ipairs(SA.Specs()) do
        menu:CreateRadio(o.label, function(key) return slot().spec == key end, function(key) SA.SetSlot(i, "spec", key); refresh() end, o.key)
      end
    end)
    page:addRefresher(refresh)
  end
  finish()
end

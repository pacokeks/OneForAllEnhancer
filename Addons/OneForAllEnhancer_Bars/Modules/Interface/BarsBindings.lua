-- Key bindings of the bars. A bar that stands for a Blizzard bar takes over the keys bound to that bar's buttons
-- (override bindings, so WoW's own key binding settings stay as they are); the other bars have their own entries in
-- WoW's key binding menu (Bindings.xml), named here.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local C = enhancer.BarsCore
if not (FLT and C and C.bars and CreateFrame and SetOverrideBindingClick and ClearOverrideBindings and GetBindingKey) then
  return
end
local L, P, data = FLT.L, C.Profile, enhancer.BarsData

for _, id in ipairs(data.ids) do
  if not data.command[id] then
    _G["BINDING_HEADER_OFAEBARS" .. id] = L["Enhancer action bar %d"]:format(id)
    for i = 1, 12 do
      _G["BINDING_NAME_CLICK OFAEBarsButton" .. ((id - 1) * 12 + i) .. ":LeftButton"] = L["Button %d"]:format(i)
    end
  end
end

local owner = CreateFrame("Frame")
local last, pending

-- key -> button name for every shown button of an enabled bar
local function wanted()
  local list = {}
  for id, command in pairs(data.command) do
    local bar, s = C.bars[id], P.Bar(id)
    if bar and s.enabled then
      for i = 1, s.buttons do
        local keys = { GetBindingKey(command .. i) }
        for _, key in ipairs(keys) do
          if key ~= "" then list[#list + 1] = { key, bar.buttons[i]:GetName() } end
        end
      end
    end
  end
  table.sort(list, function(a, b) return a[1] < b[1] end)
  return list
end

-- Only out of combat, and only when something changed: setting overrides can itself raise UPDATE_BINDINGS.
function C.Bind()
  if not C.active then return end
  if InCombatLockdown() then pending = true; return end
  pending = false
  local list = wanted()
  local signature = {}
  for _, pair in ipairs(list) do signature[#signature + 1] = pair[1] .. "=" .. pair[2] end
  signature = table.concat(signature, ";")
  if signature == last then return end
  last = signature
  ClearOverrideBindings(owner)
  for _, pair in ipairs(list) do SetOverrideBindingClick(owner, false, pair[1], pair[2]) end
end

owner:RegisterEvent("UPDATE_BINDINGS")
owner:RegisterEvent("PLAYER_REGEN_ENABLED")
owner:SetScript("OnEvent", function(_, event)
  if event == "UPDATE_BINDINGS" then C.NextFrame(C.Bind) elseif pending then C.Bind() end
end)

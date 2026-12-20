local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.L) then return end
local L = FLT.L

-- Match a command line as well as the old name so personal macros stay untouched.
local legacy = {
  ["Buffer OFAE"] = { "Buffer", "/buffer" },
  ["Fishing OFAE"] = { "Fishing journal", "/ofafishing" },
  ["KickTracker OFAE"] = { "KickTracker", "/kt" },
  ["LayerSwap OFAE"] = { "LayerSwap", "/layer" },
  ["RollTracker OFAE"] = { "RollTracker", "/rt" },
  ["Priest OFAE"] = { "OFA Priest", "/ofapriest" },
  ["Bars OFAE"] = { "OFA Bars", "/ofabars settings" },
  ["Enhancer OFAE"] = { "OFA Enhancer", "/ofae" },
}
for n = 1, 5 do legacy["Set " .. n .. " OFAE"] = { "OFA Set " .. n, "#set" .. n } end

local function findMacro(name)
  local index = GetMacroIndexByName(name)
  if (index and index > 0) or not legacy[name] then return index end
  local oldName, command = unpack(legacy[name])
  for _, candidate in ipairs({ "OFAE " .. name:sub(1, -6), oldName }) do
    index = GetMacroIndexByName(candidate)
    if index and index > 0 then
      local _, _, body = GetMacroInfo(index)
      for line in (body or ""):gmatch("[^\r\n]+") do
        if line:match("^%s*(.-)%s*$") == command then return index, true end
      end
    end
  end
end

if CreateFrame and GetMacroIndexByName and GetMacroInfo and EditMacro then
  local events = CreateFrame("Frame")
  events:RegisterEvent("PLAYER_LOGIN")
  events:SetScript("OnEvent", function(self, event)
    self:UnregisterEvent(event)
    if InCombatLockdown and InCombatLockdown() then
      self:RegisterEvent("PLAYER_REGEN_ENABLED")
      return
    end
    for name in pairs(legacy) do
      local index, rename = findMacro(name)
      if rename then EditMacro(index, name, nil, nil) end
    end
  end)
end

-- "Copy Macro" on the settings pages: an account-wide macro that runs a module's slash command, with a fitting Blizzard
-- icon, put on the cursor to drop on an action bar. An existing macro of that name is reused and gets the command back.
local function say(text) DEFAULT_CHAT_FRAME:AddMessage("OneForAll Enhancer: " .. text, 1, 1, 1) end

function enhancer.CopyMacro(name, body, icon)
  if not (CreateMacro and EditMacro and GetMacroIndexByName and GetMacroInfo and PickupMacro) then return end
  if InCombatLockdown and InCombatLockdown() then say(L["Macros cannot be changed in combat."]); return end
  icon = GetFileIDFromPath and GetFileIDFromPath("Interface\\Icons\\" .. icon) or icon
  local index = findMacro(name)
  if index and index > 0 then
    index = EditMacro(index, name, icon, body) or index
  else
    index = CreateMacro(name, icon, body, false)
  end
  if not index or index == 0 then say(L["No free macro slot."]); return end
  PickupMacro(index)
end

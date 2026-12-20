-- Will to Survive action: writes the macro and key binding that run the emergency steps.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local W = enhancer.WillToSurvive
if not (FLT and W and CreateFrame and UIParent and InCombatLockdown and SetOverrideBindingClick
  and ClearOverrideBindings and C_Timer and C_Timer.NewTimer) then return end

local Q, L, read = FLT.QoL, FLT.L, W.Read
local buttonName = "OFAEnhancerSurvivalButton"
local button, eventFrame, queued, activeRows, activeBody, activeShift, owner
local bindingProblem, macroProblem
local hooked
local inert = "#showtooltip\n/stopmacro"
-- One macro only, always under this name; an existing one is updated in place.
local macroName, prefixedName, oldName = "Survival OFAE", "OFAE Survival", "Will to Survive"

-- Character macros first, then account macros.
local function lookup(name)
  name = name or macroName
  if not GetMacroInfo then return end
  local account = MAX_ACCOUNT_MACROS or 120
  for index = account + 1, account + (MAX_CHARACTER_MACROS or 18) do
    if read(GetMacroInfo, index) == name then return index end
  end
  for index = 1, account do
    if read(GetMacroInfo, index) == name then return index end
  end
end

-- Only a macro still holding the body we wrote follows automatic updates; player edits stay.
local function owned(profile)
  local macro = profile.macro
  if type(macro) ~= "table" or macro.name ~= macroName then return end
  local index = lookup()
  if index and read(GetMacroBody, index) == macro.body then return index end
end

local function saveMacro(body)
  W.Save("macro", { name = macroName, body = body })
end

local function migrateMacro(macro)
  if type(macro) ~= "table" or (macro.name ~= oldName and macro.name ~= prefixedName) or lookup() then return end
  local index = lookup(macro.name)
  if not index or read(GetMacroBody, index) ~= macro.body then return end
  index = read(EditMacro, index, macroName, nil, nil) or index
  if read(GetMacroInfo, index) == macroName then
    saveMacro(macro.body)
    return true
  end
end

local function syncMacro(profile, body)
  local index = owned(profile)
  if not index or profile.macro.body == body then return index end
  read(EditMacro, index, nil, nil, body)
  if read(GetMacroBody, index) == body then saveMacro(body); return index end
  macroProblem = L["Could not update the survival macro."]
  return index
end

local function occupied(key)
  local action = read(GetBindingAction, key, true)
  return type(action) == "string" and action ~= "" and action ~= ("CLICK " .. buttonName .. ":LeftButton")
end

local boundKeys = ""
local function bind(key)
  bindingProblem = nil
  local keys = {}
  if type(key) == "string" and key ~= "" then
    if occupied(key) then
      bindingProblem = L["Key already in use: %s"]:format(key)
    else
      keys[1] = key
      if Q.Get("willToSurviveShift") ~= "off" then
        local shifted = "SHIFT-" .. key
        if occupied(shifted) then bindingProblem = L["Key already in use: %s"]:format(shifted)
        else keys[2] = shifted end
      end
    end
  end
  -- A rebind while a key is held swallows its key-up (the pressed ability never fires), and it fires
  -- UPDATE_BINDINGS, which would schedule the next rebuild: only touch bindings when they change.
  local wanted = table.concat(keys, " ")
  if wanted == boundKeys then return end
  boundKeys = wanted
  ClearOverrideBindings(owner)
  for _, bound in ipairs(keys) do SetOverrideBindingClick(owner, false, bound, buttonName, "LeftButton") end
end

local function ensureButton()
  if button then return end
  owner = CreateFrame("Frame")
  button = CreateFrame("Button", buttonName, UIParent, "SecureActionButtonTemplate")
  button:Hide()
  button:RegisterForClicks("AnyUp", "AnyDown")
  button:SetAttribute("useOnKeyDown", false)
  button:SetAttribute("type", "macro")
  button:HookScript("PreClick", function(_, _, down) if not down and W.Pressed then W.Pressed() end end)
end

local function rebuild()
  if InCombatLockdown() then return end
  local enabled = Q.Get("willToSurvive")
  local profile = W.Character()
  if not enabled and not button and not profile.macro then return end
  local rows, body
  if enabled then rows, body = W.Build(profile) else rows, body = {}, inert end
  macroProblem = nil
  if migrateMacro(profile.macro) then profile = W.Character() end
  if activeBody ~= body or (type(profile.macro) == "table" and profile.macro.body ~= body) then
    syncMacro(profile, body)
  end
  if enabled or button then
    ensureButton()
    if activeBody ~= body then button:SetAttribute("macrotext", body) end
    bind(enabled and profile.key or nil)
  end
  activeRows, activeBody, activeShift = rows, body, Q.Get("willToSurviveShift")
  if not enabled and W.ClearFeedback then W.ClearFeedback() end
  if W.RefreshEditor then W.RefreshEditor() end
  if W.RefreshSettings then W.RefreshSettings() end
end

local function schedule()
  if queued or InCombatLockdown() then return end
  queued = C_Timer.NewTimer(.15, function()
    queued = nil
    rebuild()
  end)
end

function W.Active()
  return activeRows or {}, activeBody, activeShift
end

function W.ActionStatus()
  if InCombatLockdown() then return L["Action changes apply after combat."] end
  return bindingProblem or macroProblem
end

function W.SetKey(key)
  if type(key) ~= "string" or key:find("SHIFT%-") or InCombatLockdown() then return end
  W.Save("key", key)
end

-- An explicit save also reuses an edited legacy macro.
local function storeMacro()
  rebuild()
  local index = lookup() or lookup(prefixedName) or lookup(oldName)
  if index then
    if read(GetMacroInfo, index) ~= macroName or read(GetMacroBody, index) ~= activeBody then
      index = read(EditMacro, index, macroName, nil, activeBody) or index
    end
  else
    read(CreateMacro, macroName, 134400, activeBody, true)
    index = lookup()
  end
  if index and read(GetMacroInfo, index) == macroName and read(GetMacroBody, index) == activeBody then
    saveMacro(activeBody)
    return index
  end
  macroProblem = index and L["Could not update the survival macro."] or L["No free character macro slot or name."]
end

local function macroAPI()
  return CreateMacro and EditMacro and GetMacroInfo and GetMacroBody and PickupMacro
end

function W.PlaceMacro()
  if InCombatLockdown() or not Q.Get("willToSurvive") or not macroAPI() then return end
  if read(GetCursorInfo) then
    macroProblem = L["Clear the cursor before placing the macro."]
  else
    local index = storeMacro()
    if index then read(PickupMacro, index) end
  end
  if W.RefreshSettings then W.RefreshSettings() end
end

-- /willtosurvive (or /ofae willtosurvive): saves the macro without picking it up and returns a chat message.
function W.SaveMacro()
  if InCombatLockdown() then return L["Macros cannot be changed in combat."] end
  if not Q.Get("willToSurvive") then return L["Enable the Will to Survive macro in Enhancer settings."] end
  if not macroAPI() then return end
  local index = storeMacro()
  if W.RefreshSettings then W.RefreshSettings() end
  return index and L["Will to Survive macro saved."] or macroProblem
end

SLASH_ONEFORALL_ENHANCER_WILLTOSURVIVE1 = "/willtosurvive"
SlashCmdList.ONEFORALL_ENHANCER_WILLTOSURVIVE = function()
  local result = W.SaveMacro()
  if result then print(result) end
end

local function watch()
  if not eventFrame then
    eventFrame = CreateFrame("Frame")
    for _, event in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
      "PLAYER_LEVEL_UP", "SPELLS_CHANGED", "PLAYER_TALENT_UPDATE", "UNIT_PET", "BAG_UPDATE_DELAYED",
      "GET_ITEM_INFO_RECEIVED", "UPDATE_BINDINGS" }) do
      pcall(eventFrame.RegisterEvent, eventFrame, event)
    end
    eventFrame:SetScript("OnEvent", function(_, event, unit)
      if event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_LOGIN" then rebuild()
      elseif event == "PLAYER_REGEN_DISABLED" then
        if W.RefreshEditor then W.RefreshEditor() end
        if W.RefreshSettings then W.RefreshSettings() end
      elseif event == "UNIT_PET" and unit ~= "player" then return
      elseif Q.Get("willToSurvive") then schedule() end
    end)
  end
  if not hooked and hooksecurefunc and UseAction and GetActionInfo then
    hooked = true
    hooksecurefunc("UseAction", function(slot, _, _, down)
      if not W.Pressed or not Q.Get("willToSurvive") or down == true then return end
      local kind, index = read(GetActionInfo, slot)
      if kind == "macro" and type(index) == "number" and index == owned(W.Character()) then W.Pressed() end
    end)
  end
  rebuild()
end

function W.Start()
  Q.On("willToSurvive", watch)
  Q.On("willToSurviveCharacters", schedule)
  Q.On("willToSurviveDiscolored", schedule)
  Q.On("willToSurviveShift", schedule)
  if Q.Get("willToSurvive") or W.Character().macro then watch() end
end

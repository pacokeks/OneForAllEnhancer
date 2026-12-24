local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.OptionEvents and UIErrorsFrame and UIErrorsFrame.SetMessageTypeEnabled) then return end
local Q = FLT.QoL

-- Hides chosen kinds of red error messages through the error frame's own switch per message type; their sound goes with
-- them. Names the client does not know are skipped. General spell failures share one type and stay visible.
local kinds = {
  errorHidePower = "OUT_OF_MANA OUT_OF_RAGE OUT_OF_ENERGY OUT_OF_FOCUS OUT_OF_COMBO_POINTS OUT_OF_POWER_DISPLAY",
  errorHideCooldown = "ABILITY_COOLDOWN SPELL_COOLDOWN ITEM_COOLDOWN",
  errorHideRange = "OUT_OF_RANGE SPELL_OUT_OF_RANGE USE_TOO_FAR BADATTACKPOS",
  errorHideTarget = "GENERIC_NO_TARGET GENERIC_NO_VALID_TARGETS NO_ATTACK_TARGET INVALID_ATTACK_TARGET",
}

local hidden = {} -- only what this module turned off is turned on again
local function apply()
  for key, names in pairs(kinds) do
    local hide = Q.Get("errorFilter") and Q.Get(key)
    for name in names:gmatch("%S+") do
      local id = _G["LE_GAME_ERR_" .. name]
      if type(id) == "number" then
        if hide and not hidden[id] and not (BLACK_LISTED_MESSAGE_TYPES and BLACK_LISTED_MESSAGE_TYPES[id]) then
          hidden[id] = true
          UIErrorsFrame:SetMessageTypeEnabled(id, false)
        elseif not hide and hidden[id] then
          hidden[id] = nil
          UIErrorsFrame:SetMessageTypeEnabled(id, true)
        end
      end
    end
  end
end
enhancer.OptionEvents("errorFilter", "", nil, apply)
for key in pairs(kinds) do Q.On(key, apply) end

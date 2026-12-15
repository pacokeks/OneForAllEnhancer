local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL) then return end

local labels = {}
enhancer.HearthstoneCooldownView = {
  Clear = function()
    for _, label in pairs(labels) do label:Hide() end
  end,
  Show = function(button, seconds)
    local cooldown = button.Cooldown or button.cooldown
    local native = cooldown and cooldown.GetCountdownFontString and cooldown:GetCountdownFontString()
    if native and native:IsVisible() then
      local text = native:GetText()
      if not FLT.IsSecret(text) and text and text ~= "" then return end
    end
    local label = labels[button]
    if not label then
      -- Bagnon can hide the cooldown swipe independently of the item.
      label = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
      label:SetPoint("CENTER", button, "CENTER")
      labels[button] = label
    end
    label:SetFormattedText("%d:%02d", math.floor(seconds / 60), seconds % 60)
    label:Show()
  end,
}

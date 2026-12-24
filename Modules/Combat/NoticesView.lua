local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and UIParent and C_Timer) then return end
local lines = {}
local function line(key, offset)
  local text = lines[key]
  if not text then
    text = UIParent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    text:SetPoint("CENTER", UIParent, "CENTER", 0, offset)
    text:SetShadowOffset(1, -1)
    lines[key] = text
  end
  return text
end

function enhancer.Notice(key, offset, message, seconds)
  if not message and not lines[key] then return end
  local text = line(key, offset)
  if text.expiry then text.expiry:Cancel(); text.expiry = nil end
  text:SetText(message or "")
  if seconds then
    text.expiry = C_Timer.NewTimer(seconds, function() text.expiry = nil; text:SetText("") end)
  end
end

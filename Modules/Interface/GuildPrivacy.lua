local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.OptionEvents) then return end
local Q = FLT.QoL
local chat, cover, alpha

local function reveal()
  if alpha then chat:SetAlpha(alpha); alpha = nil end
  if cover then cover:Hide() end
end

local function protect()
  if not (Q.Get("guildPrivacy") and chat:IsVisible()) or alpha then return end
  alpha = chat:GetAlpha()
  chat:SetAlpha(0)
  cover:Show()
end

local function install()
  local panel = CommunitiesFrame and CommunitiesFrame.Chat
  if chat or not (panel and panel.MessageFrame) then return end
  chat = panel.MessageFrame
  cover = CreateFrame("Button", nil, panel)
  cover:SetAllPoints(chat)
  cover:SetFrameLevel(chat:GetFrameLevel() + 2)
  cover:SetNormalFontObject("GameFontNormal")
  cover:SetText(FLT.L["Click to reveal chat"])
  cover:SetScript("OnClick", reveal)
  cover:Hide()
  chat:HookScript("OnShow", protect)
  chat:HookScript("OnHide", reveal)
  protect()
end
enhancer.OptionEvents("guildPrivacy", "ADDON_LOADED", function(self)
  install()
  if chat then self:UnregisterEvent("ADDON_LOADED") end
end, function(on, self)
  if not on then reveal(); return end
  install()
  if chat then self:UnregisterEvent("ADDON_LOADED"); protect() end
end)

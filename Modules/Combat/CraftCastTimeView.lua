local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.L) then return end

local L = FLT.L
local comma = { deDE = true, frFR = true, esES = true, ptBR = true, ruRU = true }
local decimalComma = GetLocale and comma[GetLocale()]
local label, owner
local function hide()
  if label then label:Hide() end
end

local function draw(bar, seconds, total)
  local host = bar == ERB_CastBar and ERB_CastBarFrame or bar -- EllesmereUI clips that bar at its edge
  if not label then
    label = host:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  elseif host ~= owner then
    label:SetParent(host)
  end
  owner = host
  local value = string.format("%.1f", seconds)
  if decimalComma then value = value:gsub("%.", ",") end
  local text = L["%s s"]:format(value)
  if total then
    text = L["%s · Total %d:%02d"]:format(text, math.floor(total / 60), total % 60)
  end
  label:SetText(text)
  -- Leave Blizzard's centred recipe name and its anchors untouched.
  -- EllesmereUI's bars have their own timer inside, so there the text always goes beside the bar.
  local name = bar == (PlayerCastingBarFrame or CastingBarFrame) and (bar.Text or bar.TextBorder and bar.TextBorder.Text)
  local width = name and name.GetStringWidth and name:GetStringWidth()
  label:ClearAllPoints()
  if not (issecretvalue and issecretvalue(width)) and width and width + 2 * (label:GetStringWidth() + 8) <= bar:GetWidth() then
    label:SetPoint("RIGHT", bar, "RIGHT", -5, 0)
  else
    label:SetPoint("LEFT", bar, "RIGHT", 6, 0)
  end
  label:Show()
end

enhancer.CraftCastTimeView = { draw = draw, hide = hide }

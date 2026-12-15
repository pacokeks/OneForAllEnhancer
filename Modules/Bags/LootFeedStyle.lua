-- Loot Feed text styles: restyles the rows of OneForAll's Loot Feed after each loot.
local addon, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL.TestLootFeed) then return end -- styles OneForAll's Loot Feed

local Q = FLT.QoL
local key = "lootFeedTextStyle"
local function N(s) return s end -- marks a text that is translated where it is shown
enhancer.LootFeedStyles = {
  { key = "standard", label = N"Standard outline" },
  { key = "thin", label = N"Thin outline" },
  { key = "shadow", label = N"Shadow only" },
}

local blankTexture = "Interface\\AddOns\\" .. addon .. "\\Assets\\LootFeedBlank.tga"
local offsets = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }
local entries = {}

local function thinLayers(row, text, state)
  if not state.layers then
    state.layers = {}
    local pixel = 1 / row:GetEffectiveScale()
    for i, offset in ipairs(offsets) do
      local layer = row:CreateFontString(nil, "ARTWORK")
      local x, y = pixel * offset[1], pixel * offset[2]
      layer:SetPoint("TOPLEFT", text, "TOPLEFT", x, y)
      layer:SetPoint("BOTTOMRIGHT", text, "BOTTOMRIGHT", x, y)
      layer:SetFont(state.font, state.size, "")
      layer:SetJustifyH("LEFT")
      layer:SetJustifyV(text:GetJustifyV())
      layer:SetWordWrap(false)
      layer:SetTextColor(0, 0, 0, 0.65)
      state.layers[i] = layer
    end
  end
  local value = FLT.Str(text:GetText()) or ""
  -- Keep the inline icons' layout space without drawing them again.
  value = value:gsub("|T[^:|]+(:[^|]*)|t", function(params) return "|T" .. blankTexture .. params .. "|t" end)
  for _, layer in ipairs(state.layers) do layer:SetText(value); layer:Show() end
end

local function applyStyle()
  local feed = _G.OneForAllLootFeed
  if not feed then return end
  local style = Q.Get("lootFeedStyling") and Q.Get(key) or "standard"
  if style ~= "thin" and style ~= "shadow" then style = "standard" end
  for _, row in ipairs({ feed:GetChildren() }) do
    local text = row.text
    if text and row.icon and (style ~= "standard" or entries[text]) then
      local state = entries[text]
      if not state then
        local font, size, flags = text:GetFont()
        state = { font = font, size = size, flags = flags or "", color = { text:GetShadowColor() }, offset = { text:GetShadowOffset() } }
        entries[text] = state
      end
      if state.style ~= style then
        state.style = style
        if style == "standard" then
          text:SetFont(state.font, state.size, state.flags)
          text:SetShadowColor(unpack(state.color))
          text:SetShadowOffset(unpack(state.offset))
        else
          text:SetFont(state.font, state.size, "")
          text:SetShadowOffset(1, -1)
          text:SetShadowColor(0, 0, 0, style == "shadow" and 0.85 or 0)
        end
      end
      if style == "thin" then
        thinLayers(row, text, state)
      elseif state.layers then
        for _, layer in ipairs(state.layers) do layer:Hide() end
      end
    end
  end
end

local pending
local function updateAfterLoot()
  if not Q.Get("lootFeedStyling") then return end
  local style = Q.Get(key)
  if pending or (style ~= "thin" and style ~= "shadow") then return end
  pending = true
  C_Timer.After(0, function()
    pending = false
    applyStyle()
  end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "CHAT_MSG_LOOT", "CHAT_MSG_MONEY", "PLAYER_MONEY", "CHAT_MSG_SKILL" }) do
  events:RegisterEvent(event)
end
events:SetScript("OnEvent", updateAfterLoot)
hooksecurefunc(Q, "TestLootFeed", applyStyle)
Q.On(key, applyStyle)
Q.On("lootFeedStyling", applyStyle)

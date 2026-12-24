local _, enhancer = ...
local FLT, C = enhancer.OneForAll, enhancer.BarsCore
if not (FLT and C and C.events and HasAction) then return end

local slots = {}
local moving, dragging = false, false
local function showSlot(button, slot)
  if type(slot) ~= "number" or (issecretvalue and issecretvalue(slot)) then return end
  if button.ofaeSlot ~= slot then
    if button.ofaeSlot then slots[button.ofaeSlot][button] = nil end
    slots[slot] = slots[slot] or {}
    slots[slot][button], button.ofaeSlot = true, slot
  end
  button:SetAlpha((moving or dragging or button.ofaeGrid or HasAction(slot)) and 1 or 0)
end

local function caption(button)
  local text = button.HotKey
  if not (text and type(text) == "table" and text.SetText and GetBindingKey) then return end
  local key = GetBindingKey(button.commandName)
  if not key then key = GetBindingKey("CLICK " .. button:GetName() .. ":LeftButton") end
  if not button.ofaeKeys or not key then text:Hide(); return end
  local short = GetBindingText and GetBindingText(key, "KEY_", 1) or key
  text:SetText((short:gsub("SHIFT%-", "S-"):gsub("CTRL%-", "C-"):gsub("ALT%-", "A-")))
  text:Show()
end

local function label(text, button, point, size, x, y)
  if type(text) ~= "table" or not text.GetFont then return end
  local font, _, flags = text:GetFont()
  if font then text:SetFont(font, size, flags) end
  text:ClearAllPoints()
  text:SetPoint(point, button, point, x, y)
  text:SetWidth(button:GetWidth() - 4)
  text:SetJustifyH(point == "BOTTOM" and "CENTER" or "RIGHT")
  text:SetWordWrap(false)
end

local function paintBar(id, bar, gridOnly, keysOnly)
  local s = C.Profile.Bar(id)
  if not s.enabled then return end
  for i = 1, s.buttons do
    local button = bar.buttons[i]
    if button then
      local slot = button:GetAttribute("action")
      if gridOnly then
        showSlot(button, slot)
      else
        if not button.ofaeReady then
          button.ofaeReady = true
          label(button.HotKey, button, "TOPRIGHT", 13, -2, -4)
          label(button.Name, button, "BOTTOM", 10, 0, 2)
          button:HookScript("OnAttributeChanged", function(self, attr, value)
            if attr == "action" then showSlot(self, value) end
          end)
          if hooksecurefunc and type(button.UpdateHotkeys) == "function" and type(button.HotKey) == "table" then
            hooksecurefunc(button, "UpdateHotkeys", caption)
          end
        end
        button.ofaeKeys, button.ofaeGrid = s.hotkeys, s.grid
        if not keysOnly then
          showSlot(button, slot)
          if button.Name and type(button.Name) == "table" and button.Name.SetAlpha then button.Name:SetAlpha(s.macros and 1 or 0) end
        end
        caption(button)
      end
    end
  end
end

function C.Paint(only, gridOnly, keysOnly)
  for id, bar in pairs(C.bars) do
    if type(id) == "number" and (not only or only == id) then paintBar(id, bar, gridOnly, keysOnly) end
  end
end
function C.Grid(on)
  moving = on
  C.Paint(nil, true)
end
for _, event in ipairs({ "ACTIONBAR_SHOWGRID", "ACTIONBAR_HIDEGRID", "ACTIONBAR_SLOT_CHANGED", "UPDATE_BINDINGS" }) do
  C.events:RegisterEvent(event)
end
local function paintKeys() C.Paint(nil, nil, true) end
local function paintGrid() C.Paint(nil, true) end
function C.DisplayEvent(event, slot)
  if event == "ACTIONBAR_SHOWGRID" or event == "ACTIONBAR_HIDEGRID" then
    dragging = event == "ACTIONBAR_SHOWGRID"
    C.NextFrame(paintGrid) -- moving several spells or items raises both events many times in one frame
  elseif event == "ACTIONBAR_SLOT_CHANGED" then
    if not (issecretvalue and issecretvalue(slot)) and slot and slot > 0 then
      if slots[slot] then
        for button in pairs(slots[slot]) do showSlot(button, slot) end
      end
    else
      C.Paint(nil, true)
    end
  elseif event == "UPDATE_BINDINGS" then
    C.NextFrame(paintKeys) -- one key change raises the event for every binding set
  end
end

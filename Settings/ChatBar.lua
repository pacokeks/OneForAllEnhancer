local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.UI and enhancer.Settings and enhancer.ChatBarOptions) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL
local function N(s) return s end

function enhancer.Settings.ChatBar(page)
  local function chatEnabled() return Q.Get("chatBar") end
  page:checkbox("Chat bar", "Click a button to open chat. Drag the bar to move it.", nil, chatEnabled,
    function(value) Q.Set("chatBar", value); page.refreshLayout() end)
  local finishChat = page:collapsible(chatEnabled)
  local design = page:row("Chat button design", nil, nil, "Turn off Chat bar background to show only the buttons.")
  page:picker(design, 164, {
    { key = "bubble", label = N"Bubbles" }, { key = "square", label = N"Squares" },
    { key = "rectangle", label = N"Rectangles" }, { key = "line", label = N"Lines" },
  }, "chatBarDesign")
  local function slider(label, tip, key, lo, hi)
    local row = page:row(label, nil, nil, tip)
    return page:slider(row, lo, hi, function() return Q.Get(key) end, function(value) Q.Set(key, value) end)
  end
  slider(N"Chat button size", N"Button size or line length in pixels.", "chatBarSize", 12, 64)
  slider(N"Line thickness", N"Thickness in pixels for the Lines design. Labels can be placed outside.", "chatBarThickness", 2, 12)
  slider(N"Button spacing", N"Gap between adjacent chat buttons in pixels.", "chatBarSpacing", 0, 30)
  local x, xb = slider(N"Horizontal offset", N"Fine-tune the position after dragging. Positive values move right.", "chatBarX", -500, 500)
  local y, yb = slider(N"Vertical offset", N"Fine-tune the position after dragging. Positive values move up.", "chatBarY", -500, 500)
  function enhancer.Settings.ResetChatOffsets()
    x:SetValue(0); xb:SetText("0")
    y:SetValue(0); yb:SetText("0")
  end
  page:option("chatBarVertical", "Vertical chat bar", "Stack the buttons from top to bottom.")
  page:option("chatBarReverse", "Reverse button order", "Start with the last channel.")
  page:option("chatBarLabels", "Show button labels", "Show chat abbreviations or channel numbers.")
  page:option("chatBarInside", "Labels inside buttons", "Turn off to place labels outside the buttons.")
  page:option("chatBarChannels", "Show joined channels", "Add a button for each numbered channel.")
  page:option("chatBarNumbers", "Use channel numbers", "Turn off to use the first letter of each channel.")
  page:option("chatBarFilter", "Hide addon channels", "Hide GlobalComm, ttgssync and channels starting with Sky.")
  local brightness = page:row("Chat button brightness (%)", nil, nil, "Adjusts buttons, borders and flashes. Labels stay bright.")
  page:slider(brightness, 10, 100, enhancer.ChatBarBrightness, function(value) Q.Set("chatBarDim", value) end)
  page:option("chatBarFlash", "Flash on messages", "Briefly light up the matching chat button.")
  page:option("chatBarBorder", "Chat bar background", "Show a dark background around the buttons.")
  page:option("chatBarLocked", "Lock position", "Prevent dragging the chat bar.")
  local hidden = page:row("Hidden chat buttons", nil, nil, "Checked buttons stay hidden until you uncheck them. You remain in the channels.")
  local picker = UI.GoldButton(hidden, "", 164, 22, nil, 11)
  picker:SetPoint("RIGHT", -10, 0)
  local arrow = picker:CreateTexture(nil, "OVERLAY")
  arrow:SetSize(12, 12)
  arrow:SetPoint("RIGHT", -8, 0)
  FLT.SetTex(arrow, UI.ASSET_ROOT .. "chevron")
  arrow:SetRotation(-math.pi / 2)
  local function showHidden()
    local count = 0
    for _ in pairs(Q.Get("chatBarHidden")) do count = count + 1 end
    picker:SetLabel(count == 0 and L["None"] or L["%d excluded"]:format(count))
  end
  local function openHidden(self)
    UI.OpenDropDown(self, enhancer.ChatBarOptions(), nil, function(key)
      local copy = {}
      for name in pairs(Q.Get("chatBarHidden")) do copy[name] = true end
      copy[key] = not copy[key] or nil
      Q.Set("chatBarHidden", copy)
      showHidden()
      openHidden(self)
    end, 220)
  end
  picker:SetScript("OnClick", openHidden)
  page:addRefresher(showHidden)
  local position = page:row("Chat bar position", nil, nil, "Move the bar back above the main chat.")
  local reset = UI.GoldButton(position, L["Reset position"], 164, 22)
  reset:SetPoint("RIGHT", -10, 0)
  reset:SetScript("OnClick", function() Q.Set("chatBarPosition", {}) end)
  finishChat()
end

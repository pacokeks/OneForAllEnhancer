-- Settings page of the Decurse sub-addon.
local _, enhancer = ...
local FLT = enhancer.OneForAll
local Settings, D = enhancer.Settings, enhancer.Decurse
if not (FLT and Settings and D) then return end
local Q = FLT.QoL

function Settings.pages.decurse(page)
  local function on() return Q.Get("decurse") end
  page:heading("Decurse")
  page:checkbox("Decurse window", "One square per group member; click it to cure.", nil, on, function(value)
    Q.Set("decurse", value)
    page.refreshLayout()
  end, "One square per group member. It fills with the colour of a debuff you can remove; click it to cast the spell that removes it. Hover a square to see which mouse button casts which spell. Hold Alt and drag a square to move the window.")
  -- collapsible blocks follow each other; the builder cannot nest them
  local finish = page:collapsible(on)
  page:option("decursePets", "Show pets",
    "Show pets after players. Changes wait until combat ends.")
  local size = page:row("Square size", "Size of each square in pixels. Changes wait until you leave combat.")
  page:slider(size, 12, 40,
    function() return Q.Get("decurseSize") or 20 end, function(value) Q.Set("decurseSize", value) end)
  page:option("decurseLocked", "Lock Decurse window", "Prevent Alt-dragging the window.")
  local L = FLT.L
  local position = page:row("Window position", nil, nil, "Restores the Decurse window’s default position after combat. Other settings stay unchanged.")
  local reset = FLT.UI.GoldButton(position, L["Reset position"], 160, 22)
  page:shareHelp(position, reset)
  reset:SetPoint("RIGHT", -10, 0)
  reset:SetScript("OnClick", D.ResetPosition)
  finish()
  page:option("decurseEnemy", "Enemy dispels", "Shows enemy Magic buffs. Drag the title to move.",
    nil, "Tracks your target and visible enemy nameplates. Indicators only. Dispel manually.")
  local function frameOptions(key, label, description, tip, size, sizeText, x, xText, y, yText)
    page:checkbox(label, description, nil,
      function() return Q.Get(key) end,
      function(value) Q.Set(key, value); page.refreshLayout() end, tip)
    local close = page:collapsible(function() return Q.Get(key) end)
    local function slider(suffix, title, text, low, high, default)
      local setting = key .. suffix
      page:slider(page:row(title, text), low, high,
        function() return Q.Get(setting) or default end, function(value) Q.Set(setting, value) end)
    end
    slider("Size", size, sizeText, 10, 60, 24)
    slider("X", x, xText, -50, 50, 0)
    slider("Y", y, yText, -50, 50, 0)
    close()
  end
  local function N(s) return s end
  frameOptions("decurseHealBot",
    N"Decurse squares beside HealBot and Healer",
    N"A clickable Decurse square beside every HealBot and Healer bar.",
    N"Puts a Decurse square to the right of every HealBot and Healer bar, for that bar's member. It works like the window's squares: click to cure, Shift-click to target. Independent of the Decurse window.",
    N"HealBot / Healer square size",
    N"Size in pixels. Changes wait until combat ends.",
    N"HealBot / Healer square left / right",
    N"Minus moves left, plus right. Waits until combat ends.",
    N"HealBot / Healer square up / down",
    N"Minus moves down, plus up. Waits until combat ends.")
  frameOptions("decurseBlizzard",
    N"Decurse squares beside Blizzard frames",
    N"One square per Blizzard party or raid frame.",
    N"Click to cure or Shift-click to target the member. Works independently of HealBot and the Decurse window.",
    N"Blizzard square size",
    N"Size in pixels. Changes wait until combat ends.",
    N"Blizzard square left / right",
    N"Minus moves left, plus right. Waits until combat ends.",
    N"Blizzard square up / down",
    N"Minus moves down, plus up. Waits until combat ends.")

  frameOptions("decursePlayer",
    N"Decurse square beside your player frame",
    N"Click to cure yourself, even when solo.",
    nil,
    N"Player square size",
    N"Size in pixels. Changes wait until combat ends.",
    N"Player square left / right",
    N"Minus moves left, plus right. Waits until combat ends.",
    N"Player square up / down",
    N"Minus moves down, plus up. Waits until combat ends.")

  page:heading("All Decurse squares")
  local decurseFrameAlphaRow = page:row("Frame opacity", "Members who are gone or out of sight, and stealth.")
  page:slider(decurseFrameAlphaRow, 0, 100,
    function() return Q.Get("decurseFrameAlpha") or 35 end, function(value) Q.Set("decurseFrameAlpha", value) end, 5)
  page:checkbox("Green background", "Decursive's dark green centre on a member without a debuff.", nil,
    function() return Q.Get("decurseGreen") end,
    function(value) Q.Set("decurseGreen", value); page.refreshLayout() end)
  finish = page:collapsible(function() return Q.Get("decurseGreen") end)
  local decurseGreenAlphaRow = page:row("Green background visibility", "0 is invisible, 100 fully visible. Decursive uses 35.", 16)
  page:slider(decurseGreenAlphaRow, 0, 100,
    function() return Q.Get("decurseGreenAlpha") or 35 end, function(value) Q.Set("decurseGreenAlpha", value) end, 5)
  finish()
  page:checkbox("Enhancer frames", "A stronger class-coloured frame with its own options.", nil,
    function() return Q.Get("decurseEnhancerFrames") end,
    function(value) Q.Set("decurseEnhancerFrames", value); page.refreshLayout() end,
    "A full frame in the member's class colour around a dark grey centre. Dead, offline or out-of-range members fade.")
  finish = page:collapsible(function() return Q.Get("decurseEnhancerFrames") end)
  local enhancedRow = page:row("Enhancer frame visibility", "0 is invisible, 100 fully visible.", 16)
  page:slider(enhancedRow, 0, 100,
    function() return Q.Get("decurseEnhancerAlpha") or 100 end, function(value) Q.Set("decurseEnhancerAlpha", value) end, 5)
  page:checkbox("Border only", "Colours only the frame in the class colour; the centre stays clear.", 16,
    function() return Q.Get("decurseEnhancerBorderOnly") end,
    function(value) Q.Set("decurseEnhancerBorderOnly", value); page.refreshLayout() end)
  finish()
  finish = page:collapsible(function()
    return Q.Get("decurseEnhancerFrames") and not Q.Get("decurseEnhancerBorderOnly")
  end)
  local fillRow = page:row("Fill visibility", "How visible the centre inside the frame is.", 16)
  page:slider(fillRow, 0, 100, function() return Q.Get("decurseEnhancerFillAlpha") or 100 end,
    function(value) Q.Set("decurseEnhancerFillAlpha", value) end, 5)
  finish()
  local function byButton() return Q.Get("decurseColorByButton") end
  page:checkbox("Colour by mouse button", "Turn off to choose colours by debuff type.", nil, byButton,
    function(value) Q.Set("decurseColorByButton", value); page.refreshLayout() end)
  local function colour(label, key)
    local row = page:row(label, nil, 16, "Click the swatch to change this color. Switch off mouse button colors to set colors by debuff type.")
    page:swatch(row, function() return Q.Get(key) end, function(picked) Q.Set(key, picked) end, true)
  end
  finish = page:collapsible(byButton)
  colour(N"Left click", "decurseLeftColor")
  colour(N"Right click", "decurseRightColor")
  colour(N"Middle click", "decurseMiddleColor")
  finish()
  finish = page:collapsible(function() return not byButton() end)
  colour(N"Magic", "decurseMagicColor")
  colour(N"Curse", "decurseCurseColor")
  colour(N"Poison", "decursePoisonColor")
  colour(N"Disease", "decurseDiseaseColor")
  finish()
  page:option("decurseBorder", "Class border", "A thin border in the member's class colour around each square.")
  local decurseBorderAlphaRow = page:row("Border opacity", "How visible the class border is. Decursive uses 20.")
  page:slider(decurseBorderAlphaRow, 0, 100,
    function() return Q.Get("decurseBorderAlpha") or 20 end, function(value) Q.Set("decurseBorderAlpha", value) end, 5)
  page:option("decurseStealth", "Show stealth",
    "Paints the square of a stealthed member pale green: Prowl, Stealth, Shadowmeld, Lesser Invisibility.")
  page:option("decurseAbolish", "Hide while Abolish ticks",
    "Leaves out a disease or poison while Abolish Disease or Abolish Poison is on the member.",
    nil, "Abolish Disease and Abolish Poison remove their type over a few seconds. While one is on a member, that member's square does not show the type, so you don't cure it twice.")
  page:option("decurseCooldown", "Cooldown on the squares",
    "Shows the cooldown of the cure spell you clicked last on every square.")
  page:option("decurseInitials", "Show initials", "Writes the initials of each member into their square, e.g. VS for Veytus Stain.")

  page:heading("Mouse clicks")
  page:option("decurseClick", "Click to cure", "Target and focus still work. Changes wait until combat ends.")
  for _, click in ipairs(D.CLICKS) do
    local choices = {
      { key = "cure1", label = N"First cure spell" }, { key = "cure2", label = N"Second cure spell" },
      { key = "cure3", label = N"Third cure spell" }, { key = "target", label = N"Target" },
      { key = "focus", label = N"Focus" }, { key = "polymorph", label = N"Polymorph" },
      { key = "none", label = N"Nothing" },
    }
    if click.prefix ~= "*" then table.insert(choices, 1, { key = "left", label = N"Same as left click" }) end
    local row = page:row(click.label, nil, nil, "Cure spells are numbered in the order Magic, Curse, Poison, Disease, counting only spells you know. Hover a square to see what each click does. Polymorph is for mages and works on mind-controlled members. Changes wait until combat ends.")
    page:picker(row, 170, choices, click.key)
  end
  page:heading("Debuff highlights")
  page:option("decurseHighlightMagic", "Highlight Magic", nil, nil, "Only highlights effects your class can remove. Disabling this type also excludes it from icon selection.")
  page:option("decurseHighlightCurse", "Highlight Curse", nil, nil, "Only highlights effects your class can remove. Disabling this type also excludes it from icon selection.")
  page:option("decurseHighlightPoison", "Highlight Poison", nil, nil, "Only highlights effects your class can remove. Disabling this type also excludes it from icon selection.")
  page:option("decurseHighlightDisease", "Highlight Disease", nil, nil, "Only highlights effects your class can remove. Disabling this type also excludes it from icon selection.")
  page:option("decurseRules", "Debuff ID rules", "Enter IDs separated by spaces. First match wins. Ignored IDs take precedence.")
  if FLT.SkinBlizz then
    local function field(key, label)
      local row = page:row(label, nil, 16, "Enter IDs separated by spaces. First match wins. Ignored IDs take precedence.")
      local box = FLT.SkinBlizz(CreateFrame("EditBox", nil, row, "InputBoxTemplate"))
      box:SetSize(250, 22)
      box:SetPoint("RIGHT", -10, 0)
      box:SetAutoFocus(false)
      page:shareHelp(row, box)
      box:SetMaxLetters(300)
      local function show() box:SetText(Q.Get(key) or "") end
      box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
      box:SetScript("OnEscapePressed", function(self) show(); self:ClearFocus() end)
      box:SetScript("OnEditFocusLost", function(self)
        local text = self:GetText()
        if text:match("^[%d,%s]*$") then Q.Set(key, text) else show() end
      end)
      show()
      page:addRefresher(show)
    end
    field("decursePriority", N"Priority IDs")
    field("decurseIgnore", N"Ignored IDs")
  end
  page:option("decurseTooltip", "Show active debuffs in the tooltip", "WoW may hide debuff names in combat.")
  page:option("decurseIcon", "Show debuff icon", "Show the highest priority highlighted debuff.")
  local icon = page:row("Debuff icon size", "Percentage of the square, limited by its border.", 16)
  page:slider(icon, 20, 100,
    function() return Q.Get("decurseIconSize") end, function(value) Q.Set("decurseIconSize", value) end, 5)
  page:option("decurseTime", "Show remaining debuff time", "The cure cooldown stays separate.")
  local timer = page:row("Debuff timer font size", nil, 16, "Changes the countdown text on the debuff icon. Enable the timer to see it.")
  page:slider(timer, 6, 20,
    function() return Q.Get("decurseTimeSize") end, function(value) Q.Set("decurseTimeSize", value) end)
end

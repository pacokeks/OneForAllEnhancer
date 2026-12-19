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
  local size = page:row("Square size", "Size of each square in pixels. Changes wait until you leave combat.")
  page:slider(size, 12, 40,
    function() return Q.Get("decurseSize") or 20 end, function(value) Q.Set("decurseSize", value) end)
  finish()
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
    N"Decurse squares beside HealBot",
    N"A clickable Decurse square beside every HealBot bar.",
    N"Puts a Decurse square to the right of every HealBot bar, for that bar's member. It works like the window's squares: click to cure, Shift-click to target. Independent of the Decurse window.",
    N"HealBot square size",
    N"Size of each square beside HealBot in pixels. Changes wait until you leave combat.",
    N"HealBot square left / right",
    N"Minus moves left, plus right. Waits until combat ends.",
    N"HealBot square up / down",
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
  page:option("decurseColorByButton", "Colour by mouse button", "Left red, right blue, middle orange. Off: by debuff type.", nil,
    "Paints a debuff in the colour of the mouse button that removes it, like Decursive: left red, right blue, middle orange. Off: by type, Magic blue, Curse purple, Poison green, Disease brown.")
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
end

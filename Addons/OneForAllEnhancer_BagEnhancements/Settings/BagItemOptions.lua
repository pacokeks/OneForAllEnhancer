local _, enhancer = ...
local FLT, Settings = enhancer.OneForAll, enhancer.Settings
if not (FLT and Settings) then return end
local Q = FLT.QoL
local function N(s) return s end

function Settings.BagItemOptions(page, prefix)
  local function toggle(key, tip)
    return function() return Q.Get(key) end, function(value)
      Q.Set(key, value)
      page.refreshLayout()
    end, tip
  end
  page:checkbox("Show item levels and bag capacity", "Shows equipment levels and the number of slots on bag items.", nil, toggle(prefix .. "ItemLevel", N"Use the same minimum for equipment level and bag slots. For example, 16 hides labels on bags with fewer than 16 slots."))
  local finish = page:collapsible(function() return Q.Get(prefix .. "ItemLevel") end)
  local minimum = page:row("Minimum item level", "Also applies to bag capacity.")
  page:slider(minimum, 1, 60,
    function() return Q.Get(prefix .. "MinimumLevel") end, function(v) Q.Set(prefix .. "MinimumLevel", v) end)
  finish()
  page:checkbox("Show unbound items", "Mark items that bind on equip (BoE) or use (BoU).", nil, toggle(prefix .. "ItemBind"))
  finish = page:collapsible(function() return Q.Get(prefix .. "ItemLevel") or Q.Get(prefix .. "ItemBind") end)
  page:option(prefix .. "Rarity", "Color labels by item quality", "Equipment and binding labels use quality colors. Bag capacity stays white.")
  finish()
  page:checkbox("Highlight junk items", "Choose greyscale, darkening or both for poor-quality items.", nil, toggle(prefix .. "Junk"))
  finish = page:collapsible(function() return Q.Get(prefix .. "Junk") end)
  page:option(prefix .. "JunkGray", "Desaturate junk items", "Remove color from poor-quality item icons.", nil, "Applies to poor-quality items. Items temporarily locked by the game are skipped.")
  page:checkbox("Darken junk items", "Dim poor-quality icons by the amount below.", nil, toggle(prefix .. "JunkDark", N"Applies to poor-quality items. Items temporarily locked by the game are skipped."))
  finish()
  finish = page:collapsible(function() return Q.Get(prefix .. "Junk") and Q.Get(prefix .. "JunkDark") end)
  local intensity = page:row("Darkening intensity (%)", "Higher values make icons darker.", nil, "Applies to poor-quality items. Items temporarily locked by the game are skipped.")
  page:slider(intensity, 10, 100,
    function() return Q.Get(prefix .. "JunkIntensity") end, function(v) Q.Set(prefix .. "JunkIntensity", v) end, 5)
  finish()
end

local _, enhancer = ...
local FLT, info = enhancer.OneForAll, enhancer.BagItemInfo
if not (FLT and FLT.QoL and info) then return end
local Q = FLT.QoL

function info.canLock()
  return Q.Get("bagSlotLocks") and not InCombatLockdown()
    and IsAltKeyDown() and not IsShiftKeyDown() and not IsControlKeyDown()
    and not (Q.Get("sellJunk") and Q.Get("junkKey") == "alt-left")
    and not GetCursorInfo() and not SpellIsTargeting()
end

function info.paint(button, state, repaint)
  local gray, intensity
  if state.itemID then
    if not state.cached then
      state.number, state.binding, state.container = info.labels(state, state.bag, state.slot, state.prefix)
      state.cached = C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(state.itemID)
    end
    gray, intensity = info.junk(state, false, state.prefix)
  else
    state.number, state.binding, state.container = nil, nil, nil
  end
  info.paintSlot(button, state, gray, intensity, repaint)
end

function info.updateSlot(button, state, bag, slot, item, link)
  -- Renderers reuse their data. Keep only the current slot's values.
  link = link or (item and (item.hyperlink or item.itemID))
  if not item or state.itemID ~= item.itemID or state.hyperlink ~= link or state.quality ~= item.quality
      or state.isBound ~= item.isBound or state.bag ~= bag or state.slot ~= slot then
    state.cached = nil
  end
  state.bag, state.slot = bag, slot
  state.itemID = item and item.itemID
  state.hyperlink = link
  state.quality = item and item.quality
  state.isBound, state.isLocked = item and item.isBound, item and item.isLocked
  info.paint(button, state, state.prefix ~= "blizzard")
end

function info.watchOptions(prefix, refresh)
  if info.onMarks then info.onMarks(refresh) end
  for _, suffix in ipairs({"ItemLevel","MinimumLevel","ItemBind","Rarity","Junk","JunkGray","JunkDark","JunkIntensity"}) do
    Q.On(prefix .. suffix, refresh)
  end
end

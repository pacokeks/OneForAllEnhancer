local _, enhancer = ...
local FLT, info = enhancer.OneForAll, enhancer.BagItemInfo
if not (FLT and FLT.QoL and info) then return end
local Q = FLT.QoL

local function nativeLabel(state, key, font, replace)
  if not font then return end
  if replace then
    state[key] = state[key] or font:GetAlpha()
    font:SetAlpha(0)
  elseif state[key] then
    font:SetAlpha(state[key])
    state[key] = nil
  end
end

function info.lockView(state)
  local view, bag, slot = state.view, state.bag, state.slot
  local valid = info.supported and info.supported[bag] and slot and slot > 0
  local locked = valid and Q.Get("bagLockIcons") and info.locked(bag, slot)
  if locked then
    if not view.lock then
      view.lock = view.frame:CreateTexture(nil, "OVERLAY", nil, 7)
      view.lock:SetAtlas("legionmission-lock")
      view.lock:SetSize(12, 12)
    end
    local right = Q.Get("bagMoveLock") and state.number
    view.lock:ClearAllPoints()
    view.lock:SetPoint(right and "TOPRIGHT" or "TOPLEFT", right and -1 or 1, -1)
  end
  if view.lock then view.lock:SetShown(not not locked) end

  -- A separate button consumes Alt-click before the item button can pick up the item.
  local active = valid and info.canLock()
  if active and not view.catch then
    local click = CreateFrame("Button", nil, view.frame)
    click:SetAllPoints()
    click:RegisterForClicks("LeftButtonUp")
    if click.SetPassThroughButtons then click:SetPassThroughButtons("RightButton") end
    click:SetScript("OnClick", function(_, mouse)
      if mouse ~= "LeftButton" or not info.canLock() then return end
      info.toggleLock(state.bag, state.slot)
      info.lockView(state)
    end)
    view.catch = click
  end
  if view.catch then view.catch:SetShown(not not active) end
end

function info.paintSlot(button, state, gray, intensity, repaint)
  if state.prefix == "ellesmere" then
    nativeLabel(state, "levelAlpha", button.ItemLevelText, Q.Get("ellesmereItemLevel"))
    nativeLabel(state, "bindAlpha", button.BindTypeText, Q.Get("ellesmereItemBind"))
  elseif state.prefix == "baganator" and button.cornerPlugins then
    nativeLabel(state, "levelAlpha", button.cornerPlugins.item_level, Q.Get("baganatorItemLevel"))
    nativeLabel(state, "bindAlpha", button.cornerPlugins.boe, Q.Get("baganatorItemBind"))
  end
  local quality = Q.Get(state.prefix .. "Rarity") and state.quality
  if info.mark then info.paintMark(state.view, state.hyperlink) end
  info.label(state.view, "number", state.number, not state.container and quality)
  info.label(state.view, "bind", state.binding, quality)

  -- Preserve the host’s own search, junk and temporary lock desaturation.
  local icon = button._lvIcon or button.icon
  if icon then
    if repaint and (state.prefix == "ellesmere" or state.isLocked
        or (button.BGR and button.BGR.persistIconGrey)) then state.gray = nil end
    if gray and not icon:IsDesaturated() then
      icon:SetDesaturated(true)
      state.gray = true
    elseif not gray and state.gray then
      icon:SetDesaturated(false)
      state.gray = nil
    end
  end
  info.shade(state.view, state.view.frame, icon, state.prefix == "blizzard" and "ARTWORK" or "BACKGROUND", intensity)
  info.lockView(state)
end

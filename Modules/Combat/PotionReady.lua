local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.Notice and C_Container and C_Container.GetItemCooldown
    and C_Item and C_Item.GetItemSpell and C_Item.GetItemInfoInstant and C_Timer) then return end
local Q, L = FLT.QoL, FLT.L
local spells, pending, timer, armed = {}
local function collect()
  if not Q.Get("potionAlert") then return end
  wipe(spells)
  for b = 0, NUM_BAG_SLOTS do
    for s = 1, C_Container.GetContainerNumSlots(b) do
      local id = C_Container.GetContainerItemID(b, s)
      if id then
        local _, _, _, _, _, class, kind = C_Item.GetItemInfoInstant(id)
        if class == 0 and kind == 1 then
          local _, spell = C_Item.GetItemSpell(id)
          if spell then spells[spell] = id end
        end
      end
    end
  end
end
local function check()
  if timer then timer:Cancel(); timer = nil end
  if not pending or not Q.Get("potionAlert") then return end
  local start, duration, enabled = C_Container.GetItemCooldown(pending)
  if FLT.IsSecret(start, duration, enabled) or not start or not duration or enabled == 0 then return end
  local left = start + duration - GetTime()
  if duration > 1.5 and left > 0 then
    armed = true
    timer = C_Timer.NewTimer(left + 0.1, check)
  elseif armed then
    if C_Item.GetItemCount(pending) > 0 then enhancer.Notice("potion", 176, L["Potion ready"], 3) end
    pending, armed = nil, nil
  end
end
enhancer.OptionEvents("potionAlert", "BAG_UPDATE_DELAYED BAG_UPDATE_COOLDOWN PLAYER_REGEN_ENABLED", function(_, event, unit, _, spell)
  if event == "BAG_UPDATE_DELAYED" then collect()
  elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
    if FLT.IsSecret(spell) or not spells[spell] then return end
    pending, armed = spells[spell], false
    check()
  elseif pending then check() end
end, function(on, frame)
  if timer then timer:Cancel(); timer = nil end
  pending, armed = nil, nil
  if on then frame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player"); collect() end
end)

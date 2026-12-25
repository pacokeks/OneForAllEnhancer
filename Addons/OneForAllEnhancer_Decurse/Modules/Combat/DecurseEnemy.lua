local _, enhancer = ...
local FLT, D = enhancer.OneForAll, enhancer.Decurse
if not (FLT and D and D.EnemyWindow and C_NamePlate and C_NamePlate.GetNamePlates
  and UnitCanAttack and UnitIsUnit and UnitName and UnitExists and UnitIsDeadOrGhost) then return end
local Q = FLT.QoL
local window
local active, pool = {}, {}
local renew = {
  [139] = true, [6074] = true, [6075] = true, [6076] = true, [6077] = true,
  [6078] = true, [10927] = true, [10928] = true, [10929] = true, [25315] = true,
}

local function readableBuff(unit)
  local read = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  if not read then return end
  for i = 1, 40 do
    local ok, aura = pcall(read, unit, i, "HELPFUL")
    if not ok or D.Secret(aura) or not aura or (issecrettable and issecrettable(aura)) then return end
    if (not D.Secret(aura.dispelName) and aura.dispelName == "Magic")
      or (not D.Secret(aura.spellId) and renew[aura.spellId]) then return aura end
  end
end

local function paint(box)
  local buff = readableBuff(box.enemyUnit)
  local art = box.enemyArt
  if buff then art.icon:SetTexture(buff.icon) end
  art:SetShown(buff ~= nil)
  if box.native ~= (not buff) then
    box.native = not buff
    box:SetEnabled(box.native)
  end
  if box.native and box.UpdateAllAuras then box:UpdateAllAuras() end
end

local function release(unit)
  local box = active[unit]
  if not box then return end
  box:Hide()
  box.enemyArt:Hide()
  box:SetEnabled(false)
  box.native = false
  active[unit], box.enemyUnit = nil, false
end

local function update(unit)
  if D.Secret(unit) or not unit then return end
  local enemy, dead = UnitCanAttack("player", unit), UnitIsDeadOrGhost(unit)
  local duplicate = unit ~= "target" and UnitIsUnit(unit, "target")
  if D.Secret(enemy) or not enemy or (not D.Secret(dead) and dead)
    or (not D.Secret(duplicate) and duplicate) then
    return release(unit)
  end
  local box = active[unit]
  if not box then
    for _, slot in ipairs(pool) do
      if not slot.enemyUnit then box = slot; break end
    end
    if not box then
      box = D.EnemySquare(window, #pool, renew)
      pool[#pool + 1] = box
    end
    active[unit], box.enemyUnit = box, unit
    box:SetUnit(unit)
    box:Show()
  end
  paint(box)
  for _, label in ipairs(box.enemyLabels) do label:SetText((UnitName(unit))) end
end

local function refresh()
  for unit in pairs(active) do
    local exists = UnitExists(unit)
    if D.Secret(exists) or not exists then release(unit) end
  end
  update("target")
  for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
    update(plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
  end
end

local function onEvent(_, event, unit)
  if D.Secret(unit) then return end
  if event == "UNIT_AURA" then
    local box = active[unit]
    if box then paint(box) end
  elseif event == "NAME_PLATE_UNIT_REMOVED" then release(unit)
  elseif event == "NAME_PLATE_UNIT_ADDED" then update(unit)
  elseif event == "UNIT_FACTION" or event == "UNIT_NAME_UPDATE" or event == "UNIT_FLAGS" then
    if unit and (unit == "target" or unit:match("^nameplate%d+$")) then update(unit) end
  else refresh() end
end

local function toggle()
  if not Q.Get("decurseEnemy") then
    if window then
      window:UnregisterAllEvents()
      for unit in pairs(active) do release(unit) end
      window:Hide()
    end
    return
  end
  window = window or D.EnemyWindow()
  window:SetScript("OnEvent", onEvent)
  for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED",
    "NAME_PLATE_UNIT_REMOVED", "UNIT_FACTION", "UNIT_NAME_UPDATE", "UNIT_FLAGS", "UNIT_AURA" }) do
    window:RegisterEvent(event)
  end
  window:Show()
  refresh()
end
Q.On("decurseEnemy", toggle)
toggle()

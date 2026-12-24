local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and enhancer.OptionEvents and C_Timer) then return end
local queued
local function unwrap()
  queued = nil
  if not FLT.QoL.Get("unwrapCollections") or InCombatLockdown() then return end
  local m, p, t = C_MountJournal, C_PetJournal, C_ToyBoxInfo
  if m and m.GetMountIDs and m.NeedsFanfare and m.ClearFanfare then
    for _, id in ipairs(m.GetMountIDs() or {}) do
      if m.NeedsFanfare(id) then m.ClearFanfare(id) end
    end
  end
  if p and p.GetOwnedPetIDs and p.PetNeedsFanfare and p.ClearFanfare then
    for _, id in ipairs(p.GetOwnedPetIDs() or {}) do
      if p.PetNeedsFanfare(id) then p.ClearFanfare(id) end
    end
  end
  if t and t.NeedsFanfare and t.ClearFanfare and C_ToyBox and C_ToyBox.GetNumToys and C_ToyBox.GetToyFromIndex then
    for i = 1, C_ToyBox.GetNumToys() do
      local id = C_ToyBox.GetToyFromIndex(i)
      if id and t.NeedsFanfare(id) then t.ClearFanfare(id) end
    end
  end
end
local function refresh(frame)
  if InCombatLockdown() then frame:RegisterEvent("PLAYER_REGEN_ENABLED"); return end
  frame:UnregisterEvent("PLAYER_REGEN_ENABLED")
  if not queued then queued = true; C_Timer.After(0, unwrap) end
end
enhancer.OptionEvents("unwrapCollections", "NEW_MOUNT_ADDED NEW_PET_ADDED NEW_TOY_ADDED", refresh,
  function(on, frame) if on then refresh(frame) end end)

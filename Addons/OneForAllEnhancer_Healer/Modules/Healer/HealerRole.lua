local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.QoL and H and H.IconSize) then return end
local Q = FLT.QoL

-- The role icon of a bar: tank, healer or damage dealer. It lies on the bar and never moves the texts.

function H.NewRole(button, parent)
  button.role = parent:CreateTexture(nil, "ARTWORK") -- under the name and the aggro dots
end

function H.StyleRole(button)
  local size = H.IconSize(Q.Get("healerHeight"), Q.Get("healerRoleIconSize"))
  button.role:SetSize(size, size)
  button.role:SetPoint("TOPLEFT", button.health, "TOPLEFT", Q.Get("healerRoleIconX"), -Q.Get("healerRoleIconY"))
  button.role:Hide() -- the bar may show someone else now; H.PaintRole brings it back
end

-- The role may be secret in combat: the icon stays as it was, except on
-- the target and focus bars (group 0), where the player changes.
function H.PaintRole(button, unit)
  local role = Q.Get("healerRoleIcons") and UnitGroupRolesAssigned and UnitGroupRolesAssigned(unit)
  if FLT.IsSecret and FLT.IsSecret(role) then
    if not (button.entry and button.entry.group == 0) then return end
    role = nil
  end
  local atlas
  for _, entry in ipairs(H.ROLES) do
    if entry.key == role and not Q.Get("healerRoleIconsHidden"):find(role, 1, true) then atlas = entry.atlas end
  end
  if atlas then button.role:SetAtlas(atlas) end
  button.role:SetShown(atlas ~= nil)
end

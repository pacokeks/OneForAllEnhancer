local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and hooksecurefunc and CompactUnitFrame_UpdateName
  and UnitIsPlayer and UnitClass and RAID_CLASS_COLORS) then return end
local Q = FLT.QoL

-- Keep frames seen while disabled too, so both toggle directions apply immediately.
local originals = {}
local function update(frame)
  if frame:IsForbidden() then return end
  local name = frame.name
  if not name then return end
  local original = originals[frame]
  if original == nil then
    local id = frame:GetName()
    if not id or not (id:match("^CompactPartyFrameMember%d+$")
      or id:match("^CompactRaidFrame%d+$") or id:match("^CompactRaidGroup%d+Member%d+$")) then return end
    originals[frame] = false
  end

  local unit = frame.unit
  if Q.Get("raidClassNames") and unit and UnitIsPlayer(unit) then
    local _, class = UnitClass(unit)
    local color = not (issecretvalue and issecretvalue(class)) and RAID_CLASS_COLORS[class]
    if color then
      original = original or { name:GetTextColor() }
      originals[frame] = original
      name:SetTextColor(color.r, color.g, color.b, original[4])
      return
    end
  end
  if original then
    name:SetTextColor(unpack(original))
    originals[frame] = false
  end
end

hooksecurefunc("CompactUnitFrame_UpdateName", update)
Q.On("raidClassNames", function()
  for frame in pairs(originals) do update(frame) end
end)

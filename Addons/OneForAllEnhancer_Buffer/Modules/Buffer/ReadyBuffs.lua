local addon, enhancer = ...
local FLT, B, D = enhancer.OneForAll, enhancer.Buffer, enhancer.BufferData
if not (FLT and FLT.QoL and B and D and CreateFrame) then return end
local Q, L = FLT.QoL, FLT.L
local flasks = {17624,17626,17627,17628,17629,28518,28519,28520,28521,28540,42735}
local function scan(unit)
  if not (UnitIsConnected(unit) and UnitIsVisible(unit) and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex)
    or (C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()) then return end
  if not UnitIsUnit(unit,"player") then
    if not UnitInRange then return end
    local near, checked = UnitInRange(unit)
    if not near or checked == false then return end
  else unit = "player" end
  local found, fed = {}, false
  for i=1,80 do
    local aura = C_UnitAuras.GetAuraDataByIndex(unit,i,"HELPFUL")
    if not aura then break end
    if i == 80 or not aura.name or not aura.spellId then return end
    found[aura.name], found[aura.spellId] = true, true
    if D.fed[aura.spellId] then fed = true end
  end
  local missing, seen = {}, {}
  for _,entry in ipairs(B.List()) do
    if B.Kind(entry) == "group" and B.Rank(entry,unit) and B.ReadyEnabled(entry,unit,{}) then
      local key = entry.link or entry[1]
      local name = B.SpellName(entry[1])
      if not name then return end
      if not seen[key] then
        seen[key] = true
        local got = found[name]
        for _,id in ipairs(D.groups[entry.link] or {}) do
          if found[id] or found[B.SpellName(id)] then got = true end
        end
        if not got then missing[#missing+1] = name end
      end
    end
  end
  if not fed and not found[B.SpellName(19705)] and not found[B.SpellName(1249519)] then missing[#missing+1] = L["Food"] end
  local flask, known
  for _,id in ipairs(flasks) do
    local name = B.SpellName(id)
    if name then known = true end
    if found[id] or found[name] then flask = true; break end
  end
  if not flask then missing[#missing+1] = known and L["Flask"] or L["Flask"].." (?)" end
  return #missing > 0 and table.concat(missing,", ") or L["All checked buffs present"]
end
function B.ReadyStatus(unit)
  local ok, result = pcall(scan,unit)
  return ok and result or L["Buffs unknown"]
end
if addon == "OneForAll_Buffer" then
  local link = OneForAllEnhancer or rawget(FLT,"EnhancerPlugins") or {}
  if not OneForAllEnhancer then FLT.EnhancerPlugins = link end
  link.Buffer = B
end
local window
local events = CreateFrame("Frame")
events:RegisterEvent("READY_CHECK")
events:RegisterEvent("READY_CHECK_FINISHED")
events:SetScript("OnEvent",function(_,event)
  B.readyCheck = nil
  if window then window:Hide() end
  if event ~= "READY_CHECK" or not Q.Get("buffer") or not Q.Get("bufferReadyCheck") then return end
  B.readyCheck = true
  local lines = {}
  local raid = IsInRaid()
  for i=raid and 1 or 0, raid and GetNumGroupMembers() or GetNumSubgroupMembers() do
    local unit = raid and "raid"..i or i==0 and "player" or "party"..i
    local first,last = UnitName(unit)
    if (issecretvalue and (issecretvalue(first) or issecretvalue(last))) or not first then first,last=unit,nil end
    lines[#lines+1] = first..(last and " "..last or "").." — "..B.ReadyStatus(unit)
  end
  window = window or enhancer.TextReport(L["Missing buffs"])
  window:Display(table.concat(lines,"\n"))
end)
Q.On("bufferReadyCheck", function() B.readyCheck=nil; if window then window:Hide() end end)

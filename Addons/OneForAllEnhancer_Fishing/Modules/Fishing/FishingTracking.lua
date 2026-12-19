-- Find Fish on the minimap while a fishing pole is in hand. The client tracks one thing at a time, so the tracking that
-- was on before (Find Herbs, Find Minerals, ...) comes back when the pole goes away. Only what we switched is undone.
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
if not (F and F.PoleEquipped and C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo) then return end
local Q = FLT.QoL
local FIND_FISH = 43308

-- Index, name and state of every tracking type (Classic: name, texture, active; newer clients: one table).
local function entries()
  local list = {}
  local ok, count = pcall(C_Minimap.GetNumTrackingTypes)
  for i = 1, ok and tonumber(count) or 0 do
    local okInfo, a, _, active = pcall(C_Minimap.GetTrackingInfo, i)
    if okInfo and a then
      local name, spell = a, nil
      if type(a) == "table" then name, active, spell = a.name, a.active, a.spellID end
      list[#list + 1] = { index = i, name = name, active = active and true or false, fish = spell == FIND_FISH or name == F.SpellNameOf(FIND_FISH) }
    end
  end
  return list
end

local function set(index, on)
  local setter = C_Minimap.SetTracking or SetTracking
  if setter then pcall(setter, index, on) end
end

local switched, previous = false, nil -- previous: name of the tracking that was on before ours

local function update()
  local want = Q.Get("fishing") and Q.Get("fishingFindFish") and F.PoleEquipped()
  if want == switched then return end
  local list, fish, active = entries(), nil, nil
  for _, entry in ipairs(list) do
    if entry.fish then fish = entry elseif entry.active then active = entry end
  end
  if not fish then return end -- Find Fish not learned
  if want then
    if fish.active then return end -- on already: nothing of ours to undo later
    previous = active and active.name
    set(fish.index, true)
    switched = true
    return
  end
  switched = false
  if not fish.active then return end -- switched away by hand meanwhile
  for _, entry in ipairs(list) do
    if entry.name == previous then set(entry.index, true) previous = nil return end
  end
  set(fish.index, false)
end

F.OnChange(update)
F.Watch({ "fishing", "fishingFindFish" })

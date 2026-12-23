local _, enhancer = ...
local FLT = enhancer.OneForAll
local positions = enhancer.MinimapGroupPositions
enhancer.MinimapGroupPositions = nil
if not (FLT and FLT.QoL and positions) then return end

local Q = FLT.QoL
local layer, used
local visible = 0
local dots = {}
local function place(x, y, classID)
  used = used + 1
  local dot = dots[used]
  if not dot then
    dot = layer:CreateTexture(nil, "OVERLAY")
    dot:SetSize(16, 16)
    dot:SetTexture(249183) -- Blizzard PartyRaidBlips
    dots[used] = dot
  end
  if dot.x ~= x or dot.y ~= y then
    dot:SetPoint("CENTER", layer, "CENTER", x, y)
    dot.x, dot.y = x, y
  end
  if dot.classID ~= classID then
    -- PartyRaidBlips uses an 8 by 4 grid in class ID order.
    local slot = classID - 1
    local u, v = (slot % 8) / 8, math.floor(slot / 8) / 4
    dot:SetTexCoord(u, u + 1/8, v, v + 1/4)
    dot.classID = classID
  end
  if used > visible then dot:Show() end
end

local elapsed = 0
local function update(_, dt)
  elapsed = elapsed + dt
  if elapsed < 0.05 then return end
  elapsed, used = 0, 0
  positions(place)
  for i = used + 1, visible do dots[i]:Hide() end
  visible = used
end

local function refresh()
  if not Q.Get("minimapGroupOnTop") then
    if layer then layer:Hide() end
    return
  end
  if not layer then
    layer = CreateFrame("Frame", nil, Minimap)
    layer:SetAllPoints()
    layer:SetFrameStrata("HIGH")
    layer:EnableMouse(false)
    layer:SetScript("OnUpdate", update)
  end
  update(layer, 1)
  layer:Show()
end

Q.On("minimapGroupOnTop", refresh)
refresh()

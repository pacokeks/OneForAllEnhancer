local _, enhancer = ...
local FLT, P = enhancer.OneForAll, enhancer.Priest
if not (FLT and P and enhancer.Settings) then return end

function P.Preview(parent)
  local bar = CreateFrame("StatusBar", nil, parent)
  bar:SetSize(250, 18)
  bar:SetPoint("TOP", -50, -16)
  bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
  bar:SetStatusBarColor(.68, .15, .12)
  bar:SetMinMaxValues(0, 1000)
  local bg = bar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(.15, .13, .14, 1)
  local overlay = P.NewOverlay(bar)
  local health, cooling, target = 28, false, false
  local function draw()
    local hit, crit = P.Limits(400, true)
    bar:SetValue(health * 10)
    P.Render(overlay, { id = 1309636, hit = hit, crit = crit, simulate = cooling }, target, health * 10, 1000)
  end
  local page = enhancer.Settings.Builder.New(parent)
  page.content:SetPoint("TOPLEFT", 0, -58)
  local row = page:row("Preview health (%)", nil, nil, "Lower the sample health to test both thresholds. The preview assumes Shadowform and 400 base damage.")
  page:slider(row, 1, 100, function() return health end,
    function(value) health = value; draw() end)
  page:checkbox("Simulate cooldown", nil, 0, function() return cooling end,
    function(value) cooling = value; draw() end, "Lower preview health until the icon appears, then toggle this to test hiding or the cooldown sweep.")
  page:resize(-page.y)
  for _, refresh in ipairs(page.refreshers) do refresh() end
  return function(useTarget)
    target = useTarget
    draw()
  end
end

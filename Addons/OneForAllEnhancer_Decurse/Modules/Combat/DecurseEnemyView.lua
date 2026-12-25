local _, enhancer = ...
local FLT, D = enhancer.OneForAll, enhancer.Decurse
if not (FLT and FLT.NewFS and D and enhancer.DragWindow and UIParent and CreateFrame) then return end

function D.EnemyWindow()
  local window = CreateFrame("Frame", nil, UIParent)
  local pos = FLT.QoL.Get("decurseEnemyPos")
  window:SetSize(154, 22)
  window:SetPoint("CENTER", UIParent, "CENTER", pos[1], pos[2])
  window:SetMovable(true)
  window:SetClampedToScreen(true)
  window:EnableMouse(true)
  enhancer.DragWindow(window, "decurseEnemyPos")
  local bg = window:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(0, 0, 0, 0.65)
  local title = FLT.NewFS(window, nil, "OVERLAY", "GameFontNormalSmall")
  title:SetPoint("CENTER")
  title:SetText(FLT.L["Enemy dispels"])
  return window
end

function D.PlaceEnemySquare(box, window, place)
  box.enemyPlace = place
  box:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 49 + (place % 4) * 126, -3 - math.floor(place / 4) * 46)
end

function D.EnemySquare(window, name, renew)
  local box = CreateFrame("AuraContainer", nil, window, "CustomAuraContainerTemplate")
  box.enemyLabels, box.enemyUnit, box.enemyName = {}, false, name
  box:SetSize(28, 28)
  -- The client controls visibility even when combat hides aura data from Lua.
  local function decorate(aura)
    aura:EnableMouse(false)
    aura:ClearAllPoints()
    aura:SetAllPoints(box)
    local border = aura:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.2, 0.6, 1, 1)
    local icon = aura:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    local label = FLT.NewFS(aura, nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOP", aura, "BOTTOM", 0, -1)
    label:SetWidth(124)
    label:SetWordWrap(false)
    box.enemyLabels[#box.enemyLabels + 1] = label
    label:SetText(box.enemyName)
    return icon
  end
  local art = CreateFrame("Frame", nil, window)
  art.icon = decorate(art)
  art:Hide()
  box.enemyArt = art
  local function initialize(aura)
    aura:SetIcon(decorate(aura))
  end
  box:AddAuraSlot("OFAE_EnemyMagic", "HELPFUL", {
    sortMethod = 0, sortDirection = 0, candidateFilters = { includeDispelTypes = { Magic = true } },
    initializeFrame = initialize,
  })
  box:AddAuraSlot("OFAE_EnemyRenew", "HELPFUL", {
    sortMethod = 0, sortDirection = 0, candidateFilters = { includeSpellIDs = renew },
    initializeFrame = initialize,
  })
  return box
end

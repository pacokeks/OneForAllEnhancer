local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and H) then return end

-- WoW allows three masks per texture, so one sliced mask rounds all four corners of a bar or background.
-- Border pieces use separate quarter discs and holes.

local ROOT = "Interface\\AddOns\\OneForAllEnhancer\\Assets\\HealerRound\\"
-- corner, anchor point, x and y direction into the shape
local CORNERS = { { "TL", "TOPLEFT", 1, -1 }, { "TR", "TOPRIGHT", -1, -1 }, { "BL", "BOTTOMLEFT", 1, 1 },
  { "BR", "BOTTOMRIGHT", -1, 1 } }

-- The radius that fits a shape: never more than half its shorter side.
function H.CornerRadius(radius, width, height)
  return math.max(0, math.min(radius or 0, math.floor(math.min(width, height) / 2)))
end

local function newMask(owner, file)
  local mask = owner:CreateMaskTexture()
  mask:SetTexture(ROOT .. file, "CLAMPTOWHITE", "CLAMPTOWHITE")
  return mask
end

-- adds or removes a mask once (adding one twice is not allowed)
local function setMasked(texture, mask, on)
  texture.ofaeMasks = texture.ofaeMasks or {}
  if (texture.ofaeMasks[mask] or false) == on then return end
  if on then texture:AddMaskTexture(mask) else texture:RemoveMaskTexture(mask) end
  texture.ofaeMasks[mask] = on
end

-- Rounds the corners of `textures` (all of `owner`, which owns the masks) to the rectangle of `region` shrunk by
-- `inset`. radius 0 takes the masks off again. Safe in combat: masks are not protected.
function H.RoundCorners(owner, textures, region, inset, radius)
  local mask = owner.ofaeCorners
  if radius > 0 and owner.CreateMaskTexture then
    -- slices keep their size in pixels, so each radius has its own file (Dev/generate_healer_round.py)
    local file = "Round-" .. radius
    if not mask then
      mask = newMask(owner, file)
      owner.ofaeCorners = mask
    else
      mask:SetTexture(ROOT .. file, "CLAMPTOWHITE", "CLAMPTOWHITE")
    end
    mask:SetTextureSliceMargins(radius, radius, radius, radius)
    mask:SetTextureSliceMode(0) -- Enum.UITextureSliceMode.Stretched
    mask:ClearAllPoints()
    mask:SetPoint("TOPLEFT", region, "TOPLEFT", inset, -inset)
    mask:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", -inset, inset)
  end
  if not mask then return end
  for _, texture in ipairs(textures) do setMasked(texture, mask, radius > 0) end
end

local function newRing(frame)
  local ring = { edges = {}, corners = {} }
  for i = 1, 4 do ring.edges[i] = frame:CreateTexture(nil, "BORDER") end
  for i, corner in ipairs(CORNERS) do
    local piece = frame:CreateTexture(nil, "BORDER")
    piece.outer = newMask(frame, "Disc-" .. corner[1])
    piece.inner = newMask(frame, "Hole-" .. corner[1])
    piece:AddMaskTexture(piece.outer)
    ring.corners[i] = piece
  end
  frame.ofaeRing = ring
  return ring
end

-- Shows or hides (radius or thickness 0) a rounded line inside `frame`: `thickness` pixels wide, its outer edge
-- `inset` pixels in, its outer corners `radius` pixels round. colour: { r, g, b[, a] }.
function H.RoundRing(frame, inset, thickness, radius, colour)
  local ring = frame.ofaeRing
  local shown = radius > 0 and thickness > 0
  if not ring then
    if not shown or not frame.CreateMaskTexture then return end
    ring = newRing(frame)
  end
  local r = math.max(radius, thickness)
  local hole = r - thickness -- radius of the line's inner curve; 0: the corner is a full quarter disc
  local near, a = inset + r, colour[4] or 1
  local e = ring.edges
  for _, piece in ipairs(e) do piece:ClearAllPoints() end
  e[1]:SetPoint("TOPLEFT", frame, "TOPLEFT", near, -inset)
  e[1]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -near, -inset)
  e[2]:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", near, inset)
  e[2]:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -near, inset)
  e[3]:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -near)
  e[3]:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", inset, near)
  e[4]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset, -near)
  e[4]:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, near)
  for i, piece in ipairs(e) do
    if i <= 2 then piece:SetHeight(thickness) else piece:SetWidth(thickness) end
    piece:SetColorTexture(colour[1], colour[2], colour[3], a)
    piece:SetShown(shown)
  end
  for i, corner in ipairs(CORNERS) do
    local piece, point, sx, sy = ring.corners[i], corner[2], corner[3], corner[4]
    for _, part in ipairs({ piece, piece.outer }) do
      part:ClearAllPoints()
      part:SetPoint(point, frame, point, sx * inset, sy * inset)
      part:SetSize(r, r)
    end
    piece:SetColorTexture(colour[1], colour[2], colour[3], a)
    piece:SetShown(shown)
    -- the hole's square ends where the outer one does, so both curves share one centre
    piece.inner:ClearAllPoints()
    piece.inner:SetPoint(point, frame, point, sx * (inset + thickness), sy * (inset + thickness))
    piece.inner:SetSize(math.max(hole, 1), math.max(hole, 1))
    setMasked(piece, piece.inner, hole > 0)
  end
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and CreateFrame) then return end

-- Adapted from OneForAll 6.14.0 UI/NodeGlow.lua (GPL-3.0-or-later), based on Lueur 1.4.0.
--[[
MIT License

Copyright (c) 2026 Armytille

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
]]
local ASSET = (FLT.UI and FLT.UI.ASSET_ROOT) or "Interface\\AddOns\\OneForAll\\Assets\\"
local sin, cos, sqrt, random, min, max, pi = math.sin, math.cos, math.sqrt, math.random, math.min, math.max, math.pi
local GOLD = { 1.00, 0.76, 0.26 }
local SIZE, OFFSET_Y = 120, -45
local STARS, DUST = 6, 3
local function layer(glow, file, drawLayer)
  local t = glow:CreateTexture(nil, drawLayer)
  t:SetTexture(ASSET .. file); t:SetBlendMode("ADD"); t:SetPoint("CENTER"); t:SetVertexColor(1, 1, 1, 0)
  return t
end
local function sized(t, w) t:SetSize(max(w, 0.01), max(w, 0.01)) end
local function tint(t, r, g, b, a) t:SetVertexColor(r, g, b, a <= 0 and 0 or (a >= 1 and 1 or a)) end
local function animate(self, elapsed)
  local glow = self
  if elapsed > 0.1 then elapsed = 0.1 end
  glow.appear = min(1, glow.appear + elapsed / 0.45)
  glow.phase = glow.phase + elapsed * 2 * pi / 2.5
  glow.spin = glow.spin - elapsed
  local a = 1 - (1 - glow.appear) ^ 3
  local breath = 0.5 + 0.5 * sin(glow.phase)
  local r, g, b = GOLD[1], GOLD[2], GOLD[3]
  sized(glow.shade, SIZE * 1.9); tint(glow.shade, 0, 0, 0, a * 0.28)
  sized(glow.haze, SIZE * (1.55 + 0.12 * breath)); tint(glow.haze, r, g, b, a * glow.hazeAlpha * (0.85 + 0.15 * breath))
  for i, d in ipairs(glow.dust) do -- motes slowly rising through the light
    local climb = (-glow.spin * 0.14 + i / DUST) % 1
    d:SetPoint("CENTER", self, "CENTER", (i - 2) * SIZE * 0.24 + sin(-glow.spin * 0.9 + i * 2.3) * SIZE * 0.05, (climb - 0.45) * SIZE * 0.8)
    sized(d, SIZE * 0.11); tint(d, r + (1 - r) * 0.55, g + (1 - g) * 0.55, b + (1 - b) * 0.55, a * sin(pi * climb) * 0.75)
  end
  for _, s in ipairs(glow.stars) do -- stars light up somewhere in the disc, fade and come back elsewhere
    s.age = s.age + elapsed
    if s.age >= s.life then
      local angle, reach = random() * 2 * pi, sqrt(random())
      s.x, s.y = cos(angle) * reach, sin(angle) * reach
      s.life, s.scale, s.age = 0.7 + 0.9 * random(), 0.55 + 0.75 * random(), -0.5 * random()
    end
    local shine = s.age > 0 and sin(pi * s.age / s.life) or 0
    s.t:SetPoint("CENTER", self, "CENTER", s.x * SIZE * 0.40, s.y * SIZE * 0.40)
    sized(s.t, SIZE * 0.55 * s.scale * (0.4 + 0.6 * shine))
    tint(s.t, r + (1 - r) * 0.75, g + (1 - g) * 0.75, b + (1 - b) * 0.75, a * shine * 0.85)
  end
end
local function build(plate)
  local glow = CreateFrame("Frame", nil, plate)
  glow:SetSize(1, 1); glow:Hide()
  glow:EnableMouse(false)
  glow.shade = layer(glow, "nodeglow_glow", "BACKGROUND"); glow.shade:SetBlendMode("BLEND")
  glow.haze = layer(glow, "nodeglow_glow", "BACKGROUND")
  glow.dust, glow.stars = {}, {}
  for i = 1, DUST do glow.dust[i] = layer(glow, "nodeglow_glow", "ARTWORK") end
  for i = 1, STARS do glow.stars[i] = { t = layer(glow, "nodeglow_flare", "OVERLAY"), age = 0, life = 0 } end
  if glow.SetIgnoreParentAlpha then glow:SetIgnoreParentAlpha(true) end
  return glow
end

local frames = {}
-- drop: pixels to move the sparkle below its usual spot (corpses, set in the options).
function enhancer.SetMobGlow(plate, guid, drop)
  local glow = frames[plate]
  if not guid then
    if glow then glow:SetScript("OnUpdate", nil); glow:Hide(); glow.guid = nil end
    return
  end
  if not glow then glow = build(plate); frames[plate] = glow end
  glow:ClearAllPoints()
  glow:SetPoint("CENTER", plate, "CENTER", 0, OFFSET_Y - (drop or 0))
  if glow.guid == guid then return end
  local ok, level = pcall(plate.GetFrameLevel, plate)
  if ok and type(level) == "number" then glow:SetFrameLevel(max(level - 1, 0)) end
  -- Quest objects without a readable GUID use the softinteract token.
  glow.hazeAlpha = (guid == "softinteract" or guid:match("^GameObject%-")) and 0.2 or 0.5
  glow.guid, glow.appear, glow.phase, glow.spin = guid, 0, 0, random() * 2 * pi
  for _, star in ipairs(glow.stars) do star.age, star.life = 0, 0 end
  glow:SetScript("OnUpdate", animate)
  glow:Show()
end

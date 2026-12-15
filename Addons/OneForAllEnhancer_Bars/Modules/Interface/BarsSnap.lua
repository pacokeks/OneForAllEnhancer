-- Maths of moving a bar: snapping to the screen edges and to other bars, and turning a screen position into a saved
-- anchor that survives a change of resolution. Rectangles are { left, right, top, bottom } in UIParent units.
local _, enhancer = ...
local C = enhancer.BarsCore
if not C then return end

local S = {}
C.Snap = S

-- best = the smallest shift within reach that moves one of the edges onto one of the targets
local function closest(best, from, to, reach)
  local delta = to - from
  if math.abs(delta) <= reach and (not best or math.abs(delta) < math.abs(best)) then return delta end
  return best
end

-- Shift (dx, dy) that snaps rect: its edges onto the screen edges, onto the touching or the same edge of a bar beside
-- it, and its centre onto the centre of a bar above or below it. A bar only counts when it is near on the other axis.
function S.Offset(rect, others, width, height, reach)
  local dx = closest(closest(nil, rect.left, 0, reach), rect.right, width, reach)
  local dy = closest(closest(nil, rect.bottom, 0, reach), rect.top, height, reach)
  local midX = (rect.left + rect.right) / 2
  for _, o in ipairs(others) do
    if rect.bottom <= o.top + reach and rect.top >= o.bottom - reach then
      dy = closest(dy, (rect.top + rect.bottom) / 2, (o.top + o.bottom) / 2, reach)
      for _, edge in ipairs({ o.left, o.right }) do
        dx = closest(closest(dx, rect.left, edge, reach), rect.right, edge, reach)
      end
    end
    if rect.left <= o.right + reach and rect.right >= o.left - reach then
      for _, edge in ipairs({ o.top, o.bottom }) do
        dy = closest(closest(dy, rect.top, edge, reach), rect.bottom, edge, reach)
      end
      dx = closest(dx, midX, (o.left + o.right) / 2, reach)
    end
  end
  return dx or 0, dy or 0
end

-- The UIParent point nearest to the bar's top left corner (screen split in thirds) and the corner's offset from it.
function S.Anchor(left, top, width, height)
  local h, x = "", left - width / 2
  if left < width / 3 then h, x = "LEFT", left elseif left > width * 2 / 3 then h, x = "RIGHT", left - width end
  local v, y = "", top - height / 2
  if top < height / 3 then v, y = "BOTTOM", top elseif top > height * 2 / 3 then v, y = "TOP", top - height end
  local point = v .. h
  return point == "" and "CENTER" or point, x, y
end

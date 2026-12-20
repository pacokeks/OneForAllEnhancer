local _, enhancer = ...
local FLT = enhancer.OneForAll
local B = enhancer.Buffer
if not (FLT and B) then return end
local L, Q = FLT.L, FLT.QoL

-- The reminder in the middle of the screen: every 5 seconds while a buff is due it shows
-- "<target> needs <icon> <buff>" (or how long the buff still lasts when it is renewed early) and fades out after 2.
local EVERY, VISIBLE, ICON = 5, 2, 20
local frame, last, moving = nil, -EVERY, false

local function create()
  frame = CreateFrame("MessageFrame", "OFAEnhancerBufferReminder", UIParent)
  frame:SetSize(500, 100)
  frame:SetFrameStrata("MEDIUM")
  frame:SetFontObject(GameFontNormalHuge)
  pcall(frame.SetInsertMode, frame, "TOP")
  frame:SetFading(true)
  frame:SetFadeDuration(VISIBLE)
  frame:SetTimeVisible(VISIBLE)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetCenter()
    local px, py = UIParent:GetCenter()
    Q.Set("bufferReminderPos", { math.floor(x - px), math.floor(y - py) })
  end)
  local pos = Q.Get("bufferReminderPos") or { 0, 0 }
  frame:SetPoint("CENTER", UIParent, "CENTER", pos[1], pos[2])
end

local function icon(cast)
  local texture
  if cast.custom then
    texture = cast.custom.icon
  elseif cast.item then
    texture = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(cast.item)
  else
    texture = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(cast.spell)
  end
  return texture and ("|T" .. texture .. ":" .. ICON .. ":" .. ICON .. ":1:0|t ") or ""
end

function B.ReminderText(cast)
  local target, name
  if cast.slot then
    target = cast.slot == 17 and L["Off hand"] or L["Main hand"]
    name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(cast.item) or ("item:" .. cast.item)
  else
    target = UnitName(cast.unit) or cast.unit
    name = cast.name
  end
  if cast.left then
    return target .. "\n" .. L["Rebuff %s: %d sec left"]:format(icon(cast) .. name, math.floor(cast.left))
  end
  return L["%s needs %s"]:format(target, icon(cast) .. name)
end

-- Called by B.Refresh with the buff that is due (nil when none).
-- The sound has its own interval and a limit per streak, so a buff you don't want to cast stops nagging.
local lastSound, streak = -math.huge, 0
-- Everyone really buffed: not just paused (combat, food, a city...) and not just out of range, as the group is
-- spread out after every pull in a dungeon.
local function allBuffed()
  if B.Paused and B.Paused() then return false end
  if not B.Next then return true end
  local due, manaOnly = B.Next(false, true)
  return not (due or manaOnly)
end

function B.Remind(cast)
  -- the next missing buff may sound again
  if not cast and allBuffed() then streak = 0 end
  if moving or not (cast and Q.Get("bufferReminder")) then return end
  local now = GetTime()
  if now - last < EVERY then return end
  last = now
  if not frame then create() end
  frame:AddMessage(B.ReminderText(cast), 1, 1, 1, 1)
  local max = Q.Get("bufferSoundMax") or 0
  if Q.Get("bufferReminderSound") and now - lastSound >= (Q.Get("bufferSoundEvery") or EVERY)
    and (max == 0 or streak < max) then
    lastSound, streak = now, streak + 1
    PlaySound(SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master")
  end
end

-- Unlocked, the reminder stays visible with a sample text and can be dragged; locking again fades it as usual.
function B.MoveReminder()
  if not frame then create() end
  moving = not moving
  frame:EnableMouse(moving)
  frame:Clear()
  if moving then
    frame:SetTimeVisible(600)
    frame:AddMessage(L["%s needs %s"]:format(UnitName("player") or "", L["Buffs"]) .. "\n" .. L["Drag to move."], 1, 1, 1, 1)
  else
    frame:SetTimeVisible(VISIBLE)
  end
  return moving
end

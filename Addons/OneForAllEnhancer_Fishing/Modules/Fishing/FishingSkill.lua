-- Your fishing skill with its bonus (gear, lure, food), and what the zone asks for (Modules/Map/FishingLevels.lua).
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
if not (F and F.Zone and FLT.IsSecret) then return end
local L = FLT.L
local FISHING_LINE = 356 -- the skill line of Fishing

local function number(value) return type(value) == "number" and not FLT.IsSecret(value) and value or nil end

-- skill, cap, bonus; nil without Fishing. The client's own info is the only one with the bonus.
function F.Skill()
  local read = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID
  local ok, info
  if read then ok, info = pcall(read, FISHING_LINE) end
  if ok and type(info) == "table" and not FLT.IsSecret(info) then
    local rank = number(info.skillLevel)
    if rank and rank > 0 then return rank, number(info.maxSkillLevel) or rank, number(info.skillModifier) or 0 end
  end
  if not FLT.ProfSkill then return nil end
  local rank, max = FLT.ProfSkill("Fishing")
  if rank then return rank, max or rank, 0 end
end

-- "Skill: 150 +25 (zone: 130)", and whether that is enough. Some zones have two values, "130 (205)": the lower one counts.
function F.SkillText()
  local rank, _, bonus = F.Skill()
  if not rank then return nil end
  local own = bonus > 0 and ("%d +%d"):format(rank, bonus) or tostring(rank)
  local needed = enhancer.FishingZoneSkill and enhancer.FishingZoneSkill[F.Zone()]
  if not needed then return L["Skill: %s"]:format(own), true end
  return L["Skill: %s (zone: %s)"]:format(own, needed), rank + bonus >= tonumber(tostring(needed):match("%d+"))
end

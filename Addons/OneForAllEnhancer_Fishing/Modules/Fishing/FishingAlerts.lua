-- Fishing sounds, each with its own switch: catch, lost fish, time to cast again, full bags, and a reached goal or the
-- contest. FishingLog.lua reports what happens to a cast through F.Alert.
local _, enhancer = ...
local FLT, F = enhancer.OneForAll, enhancer.Fishing
if not (F and F.FreeSlots and F.Swapping and PlaySound and C_Timer and InCombatLockdown) then return end
local L, Q = FLT.L, FLT.QoL
local KITS = SOUNDKIT or {}
local SOUNDS = {
  catch = { KITS.LOOT_WINDOW_COIN_SOUND or 120, "fishingSoundCatch" },
  lost = { KITS.IG_QUEST_LOG_ABANDON_QUEST or 846, "fishingSoundEscaped" },
  recast = { KITS.READY_CHECK or 8960, "fishingSoundRecast" },
  bags = { KITS.RAID_WARNING or 8959, "fishingBagsFull" },
  goal = { KITS.IG_QUEST_LIST_COMPLETE or 878, "fishingGoals" },
  contest = { KITS.READY_CHECK or 8960, "fishingContest" },
}

local function play(name)
  local sound = SOUNDS[name]
  if Q.Get("fishing") and Q.Get(sound[2]) then PlaySound(sound[1], "Master") end
end
F.PlayAlert = play

-- Full bags: said once, and again only after there was room. The loot needs a moment to arrive.
local full = false
local function checkBags()
  local now = F.FreeSlots() == 0
  if now and not full and Q.Get("fishing") and Q.Get("fishingBagsFull") then
    F.Say(L["Your bags are full."], true)
    play("bags")
  end
  full = now
end

local pause = 0 -- counts casts and their ends, so an older timer knows it is out of date
local function remindLater()
  local mine = pause
  C_Timer.After(Q.Get("fishingRecastDelay") or 10, function()
    if mine == pause and F.PoleEquipped() and not F.Swapping() and not InCombatLockdown() then play("recast") end
  end)
end

-- what: "cast" the line goes out, "ended" it is in again, "catch" or "lost"
function F.Alert(what)
  if what == "cast" or what == "ended" then
    pause = pause + 1
    if what == "ended" and Q.Get("fishingSoundRecast") then remindLater() end
    return
  end
  play(what)
  if what == "catch" then C_Timer.After(1, checkBags) end
end

local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and GetRepairAllCost and RepairAllItems and C_Timer and enhancer.OptionEvents) then return end
local Q, L = FLT.QoL, FLT.L
local key = enhancer.Standalone and "autoRepair" or "enhancerAutoRepair"
local pending

local function enabled()
  return Q.Get(key) and (enhancer.Standalone or not Q.Get("autoRepair"))
end

local function repair(frame, event)
  if event == "PLAYER_MONEY" then
    if pending then
      local balance = GetMoney()
      pending.debit = pending.debit + math.max(0, pending.money - balance)
      pending.money = balance
    end
    return
  end
  if event == "MERCHANT_CLOSED" then
    frame:UnregisterEvent("PLAYER_MONEY")
    pending = nil
    return
  end
  if pending then return end
  if not enabled() or IsShiftKeyDown() or InCombatLockdown() or not CanMerchantRepair() then return end
  local cost, possible = GetRepairAllCost()
  if not possible or not cost or cost <= 0 then return end
  local guild = Q.Get("guildRepair") and CanGuildBankRepair and CanGuildBankRepair()
  local bill = { money = GetMoney(), debit = 0 }
  local function pay()
    if guild and pending ~= bill then return end
    pending = nil
    frame:UnregisterEvent("PLAYER_MONEY")
    if not enabled() or InCombatLockdown() or not CanMerchantRepair() then return end
    if guild and (not Q.Get("guildRepair") or not MerchantFrame or not MerchantFrame:IsShown()) then return end
    local left = GetRepairAllCost()
    if not left or left > cost then return end
    -- Server-side guild repairs can already include the personal remainder.
    local paid = math.min(cost - left, bill.debit + math.max(0, bill.money - GetMoney()))
    local covered = cost - left - paid
    if left > 0 and left <= GetMoney() then
      RepairAllItems(false)
      paid, left = paid + left, 0
    end
    print(L["Repairs requested · Guild %s · Personal %s · Unpaid %s"]:format(
      GetCoinTextureString(covered), GetCoinTextureString(paid), GetCoinTextureString(left)))
  end
  if guild then
    pending = bill
    frame:RegisterEvent("PLAYER_MONEY")
    RepairAllItems(true)
    C_Timer.After(0.6, pay)
  else pay() end
end

enhancer.OptionEvents(key, "MERCHANT_SHOW MERCHANT_CLOSED", repair, function() pending = nil end)

local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and GetRepairAllCost and RepairAllItems and C_Timer and enhancer.OptionEvents) then return end
local Q, L = FLT.QoL, FLT.L
local get = Q.Get
local handled, pending

-- OneForAll reads autoRepair immediately after opening the merchant and before selling junk.
-- Suppress that one purchase while the guild option owns the bill.
local function merchantGet(key)
  if key == "autoRepair" and Q._merchantOpen and not handled then
    handled = true
    return false
  end
  return get(key)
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
    handled, pending = nil, nil
    return
  end
  if pending then return end
  if not get("autoRepair") or IsShiftKeyDown() or InCombatLockdown() or not CanMerchantRepair() then return end
  local cost, possible = GetRepairAllCost()
  if not possible or not cost or cost <= 0 then return end
  local guild = Q.Get("guildRepair") and CanGuildBankRepair and CanGuildBankRepair()
  local bill = { money = GetMoney(), debit = 0 }
  local function pay()
    if guild and pending ~= bill then return end
    pending = nil
    frame:UnregisterEvent("PLAYER_MONEY")
    if InCombatLockdown() or not MerchantFrame or not MerchantFrame:IsShown() or not get("autoRepair")
        or guild and not Q.Get("guildRepair") then return end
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

if enhancer.Standalone then
  enhancer.OptionEvents("autoRepair", "MERCHANT_SHOW MERCHANT_CLOSED", repair, function() pending = nil end)
else
  enhancer.OptionEvents("guildRepair", "MERCHANT_SHOW MERCHANT_CLOSED", repair, function(on)
    handled, pending = nil, nil
    if on and Q.Get == get then Q.Get = merchantGet
    elseif not on and Q.Get == merchantGet then Q.Get = get end
  end)
end

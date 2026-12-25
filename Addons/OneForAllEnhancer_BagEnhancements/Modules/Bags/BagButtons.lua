local _, enhancer = ...
local info = enhancer.BagItemInfo
if not info then return end

function info.visitBlizzard(frame, visit)
  if frame == BankFrame then
    local panel = frame.BankPanel
    if panel and panel.EnumerateValidItems then
      -- Bank pools return the button first. Container frames return an index first.
      for button in panel:EnumerateValidItems() do
        local bag, slot = button:GetBankTabID(), button:GetContainerSlotID()
        if bag and slot then visit(button, bag, slot) end
      end
    else
      for i = 1, NUM_BANKGENERIC_SLOTS or 28 do
        local button = _G["BankFrameItem" .. i] or (frame.Items and frame.Items[i])
        if button then visit(button, BANK_CONTAINER or -1, button:GetID()) end
      end
    end
  elseif frame.EnumerateValidItems then
    for _, button in frame:EnumerateValidItems() do
      visit(button, button.GetBagID and button:GetBagID() or frame:GetID(), button:GetID())
    end
  else
    for _, button in ipairs(frame.Items or {}) do visit(button, frame:GetID(), button:GetID()) end
  end
end

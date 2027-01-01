local _, enhancer = ...
local FLT, H = enhancer.OneForAll, enhancer.Healer
if not (FLT and FLT.QoL and H and H.Binds) then return end

-- The player's own keys as extra clicks, kept per character ("NUMPAD1"). While the mouse is over a bar its secure
-- snippets bind them, with their modifiers, to a click on that bar; so they also work in combat.

H.MODIFIER_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
  LMETA = true, RMETA = true }

-- Returns false for a key that is there already or cannot be used.
function H.AddKey(key)
  if H.MODIFIER_KEYS[key] or key == "UNKNOWN" then return false end
  local keys = H.OwnKeys()
  for _, known in ipairs(keys) do if known == key then return false end end
  keys[#keys + 1] = key
  if H.RefreshBinds then H.RefreshBinds() end
  return true
end

-- The key's actions stay stored, so adding it again brings them back.
function H.RemoveKey(key)
  local keys = H.OwnKeys()
  for i = #keys, 1, -1 do if keys[i] == key then table.remove(keys, i) end end
  if H.RefreshBinds then H.RefreshBinds() end
end

function H.KeyLabel(key)
  local text = GetBindingText and GetBindingText(key)
  return text and text ~= "" and text or key
end

local ENTER = [[
  local i = 1
  local key = self:GetAttribute("ofaekey1")
  while key do
    self:SetBindingClick(true, key, self, self:GetAttribute("ofaeclick" .. i))
    i = i + 1
    key = self:GetAttribute("ofaekey" .. i)
  end
]]
local LEAVE = "self:ClearBindings()"

-- Called by H.ApplyBinds, so out of combat only. Keys without an action keep their normal job.
function H.ApplyKeys(button)
  local binds, count = H.Binds(), 0
  for _, mod in ipairs(H.MODIFIERS) do
    for _, key in ipairs(H.OwnKeys()) do
      if H.ParseBind(binds[mod .. key]) then
        count = count + 1
        button:SetAttribute("ofaekey" .. count, (mod == "" and "" or mod:upper() .. "-") .. key)
        button:SetAttribute("ofaeclick" .. count, key)
      end
    end
  end
  if count > 0 and not button.ofaeKeys then
    button:SetAttribute("_onenter", ENTER)
    button:SetAttribute("_onleave", LEAVE)
    button:SetAttribute("_onhide", LEAVE)
    -- the template skips _onleave when the bar moved and not the mouse, which happens out of combat only
    button:HookScript("OnLeave", function(self) if not InCombatLockdown() then ClearOverrideBindings(self) end end)
  end
  for i = count + 1, button.ofaeKeys or 0 do button:SetAttribute("ofaekey" .. i, nil) end
  if count > 0 or button.ofaeKeys then button.ofaeKeys = count end
end

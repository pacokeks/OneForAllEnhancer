local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.UI and enhancer.Settings) then return end
local UI, L, Q = FLT.UI, FLT.L, FLT.QoL

function enhancer.Settings.WorldLoot(page)
  page:option("worldFreeLoot", "Free for All in the open world", "As leader, enable Free for All with trusted players only. Ask before switching back to Group Loot.")
  local row = page:row("Trusted players", "Enter a name or pick from the list.", 16,
    "Press Enter to add a name. Type to filter friends and party members. Select a checked name to remove it. A first name matches every surname.")
  local picker = UI.GoldButton(row, "", 130, 22, nil, 11)
  picker:SetPoint("RIGHT", -10, 0)
  local box = FLT.SkinBlizz(CreateFrame("EditBox", nil, row, "InputBoxTemplate"))
  box:SetSize(135, 22)
  box:SetPoint("RIGHT", picker, "LEFT", -12, 0)
  box:SetAutoFocus(false)
  box:SetMaxLetters(64)
  local lower = strlower or string.lower
  local function input() return (box:GetText() or ""):match("^%s*(.-)%s*$") end
  local function refresh()
    local count = 0
    for _ in pairs(Q.Get("worldLootNames")) do count = count + 1 end
    picker:SetLabel(L["Players (%d)"]:format(count))
  end
  local function save(name, remove)
    if name == "" or name:find("[%c|,]") then return end
    local copy = {}
    for saved in pairs(Q.Get("worldLootNames")) do
      if lower(saved) ~= lower(name) then copy[saved] = true end
    end
    if not remove then copy[name] = true end
    Q.Set("worldLootNames", copy)
    box:SetText("")
    box:ClearFocus()
    refresh()
  end
  box:SetScript("OnEnterPressed", function() save(input()) end)
  box:SetScript("OnEscapePressed", function() box:SetText(""); box:ClearFocus() end)
  picker:SetScript("OnClick", function(self)
    local options, seen, saved = {}, {}, Q.Get("worldLootNames")
    local filter = lower(input())
    local function add(name)
      if not name or FLT.IsSecret(name) or name == "" then return end
      local key = lower(name)
      if seen[key] or not key:find(filter, 1, true) then return end
      seen[key] = true
      options[#options + 1] = { key = name, label = name, checked = saved[name] or false }
    end
    for name in pairs(saved) do add(name) end
    if GetNumSubgroupMembers then
      for i = 1, GetNumSubgroupMembers() do add(enhancer.FullName("party" .. i)) end
    end
    if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
      for i = 1, C_FriendList.GetNumFriends() do
        local info = C_FriendList.GetFriendInfoByIndex(i)
        if info then add(info.name) end
      end
    end
    if #options == 0 then options[1] = { header = true, label = L["No players found"] } end
    UI.OpenDropDown(self, options, nil, function(name) save(name, saved[name]) end, 220)
  end)
  page:addRefresher(refresh)
end

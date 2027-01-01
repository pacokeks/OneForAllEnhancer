local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.UI and enhancer.OptionEvents and UnitName) then return end
local Q, L = FLT.QoL, FLT.L
local lower = strlower or string.lower
local function full(name)
  if (issecretvalue and issecretvalue(name)) or type(name) ~= "string" or name:find("[|%c]") then return end
  return name:match("^%s*(%S+%s+%S+)%s*$")
end
local function names()
  local known = {}
  local function add(name)
    name = full(name)
    if name then known[lower(name)] = name end
  end
  if not enhancer.Standalone and OneForAllDB and type(OneForAllDB.chars) == "table" then
    for _, row in pairs(OneForAllDB.chars) do if type(row) == "table" then add(row.full) end end
  end
  for _, name in pairs(Q.Get("mailCharacters") or {}) do add(name) end
  for _, name in pairs(Q.Get("mailFavorites") or {}) do add(name) end
  return known
end
enhancer.MailNames = names
local menu, warning
local function refresh()
  if not menu then return end
  local on = Q.Get("mailRecipients")
  menu:SetShown(on)
  if not on then warning:Hide(); return end
  local name = SendMailNameEditBox:GetText()
  if issecretvalue and issecretvalue(name) then warning:Hide(); return end
  warning:SetShown(name ~= "" and not names()[lower(name)])
end
local function open()
  if not (SendMailNameEditBox and SendMailFrame) then return end
  if not menu then
    menu = FLT.SkinBlizz(CreateFrame("DropdownButton",nil,SendMailFrame,"WowStyle1DropdownTemplate"))
    menu:SetSize(150,24)
    menu:SetPoint("TOPLEFT", SendMailFrame, "TOPRIGHT", 6,-45)
    menu:OverrideText(L["My characters"])
    menu:SetupMenu(function(_,root)
      local typed = full(SendMailNameEditBox:GetText())
      if typed then
        local favorites = Q.Get("mailFavorites") or {}
        local key = lower(typed)
        root:CreateButton(favorites[key] and L["Remove favorite"] or L["Add favorite"],function()
          if favorites[key] then favorites[key]=nil else favorites[key]=typed end
          Q.Set("mailFavorites",favorites)
          refresh()
        end)
      end
      local list = {}
      for _,name in pairs(names()) do list[#list+1]=name end
      table.sort(list)
      for _,name in ipairs(list) do
        root:CreateButton(name,function() SendMailNameEditBox:SetText(name); refresh() end)
      end
    end)
    warning = SendMailFrame:CreateFontString(nil,"OVERLAY","GameFontRed")
    warning:SetPoint("TOP", menu, "BOTTOM", 0,-6)
    warning:SetWidth(160)
    warning:SetText(L["Unknown recipient. Check the full name before sending."])
    SendMailNameEditBox:HookScript("OnTextChanged",refresh)
  end
  refresh()
end
local function remember()
  local first,last = UnitName("player")
  local id = UnitGUID("player")
  if first and last and last ~= "" and id then
    local list = Q.Get("mailCharacters") or {}
    list[id] = first.." "..last
    Q.Set("mailCharacters",list)
  end
end
enhancer.OptionEvents("mailRecipients","MAIL_SHOW PLAYER_ENTERING_WORLD",function(_,event)
  remember()
  if event == "MAIL_SHOW" then open() end
end,function(on)
  if on then remember(); if MailFrame and MailFrame:IsShown() then open() end end
  refresh()
end)

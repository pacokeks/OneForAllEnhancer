local _,enhancer=...
local FLT,S=enhancer.OneForAll,enhancer.Settings
if not (FLT and S and S.Builder) then return end
local Q,L=FLT.QoL,FLT.L
function S.Input(page,key,label)
  local holder=page:row(label,nil,16,"Enter to save. Escape to cancel.")
  local box=FLT.SkinBlizz(CreateFrame("EditBox",nil,holder,"InputBoxTemplate"))
  box:SetSize(250,22)
  box:SetPoint("RIGHT",-14,0)
  box:SetAutoFocus(false)
  box:SetMaxLetters(400)
  local function sync() box:SetText(Q.Get(key) or "") end
  box:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
  box:SetScript("OnEscapePressed",function(self) sync(); self:ClearFocus() end)
  box:SetScript("OnEditFocusLost",function(self)
    local text=self:GetText()
    if type(text)=="string" and text~=(Q.Get(key) or "") then Q.Set(key,text) end
  end)
  page:addRefresher(sync)
  page:shareHelp(holder,box)
end
function S.Report(page,key,label,make,action)
  local window
  local holder=page:row(label,nil,16,action and L["Restore"] or L["Open report"])
  local button=FLT.UI.GoldButton(holder,action and L["Restore"] or L["Open report"],125,22)
  button:SetPoint("RIGHT",-10,0)
  button:SetScript("OnClick",function()
    if not Q.Get(key) then return end
    if action then action(); return end
    window=window or enhancer.TextReport(L[label])
    window:Display(make() or "?")
  end)
  page:shareHelp(holder,button)
  page:addRefresher(function() button:SetEnabled(Q.Get(key) and true or false) end)
end

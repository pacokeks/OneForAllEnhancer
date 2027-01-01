local _, enhancer = ...
local FLT = enhancer.OneForAll
if not (FLT and FLT.QoL and FLT.L) then return end
local Q, L = FLT.QoL, FLT.L
local lower = strlower or string.lower
local function plain(s)
  if type(s) ~= "string" then return "" end
  return (s:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|H[^|]*|h(.-)|h","%1")
    :gsub("|T.-|t",""):gsub("|A.-|a",""):gsub("|",""))
end
local function contains(text, query)
  return query == "" or lower(text):find(query,1,true)
end
function enhancer.SearchChat(text, sender, channel)
  local saved = OneForAllEnhancerChatHistory
  local byChar = type(saved)=="table" and saved.byChar
  local windows = type(byChar)=="table" and byChar[FLT.CharKey and FLT.CharKey() or "?"]
  if type(windows) ~= "table" then return L["No matches"] end
  local results = {}
  text, sender, channel = lower(text), lower(sender), lower(channel)
  sender = sender:gsub("%-"," ")
  for tab, lines in pairs(windows) do
    if type(lines) == "table" then
      local last = -1
      for i,line in ipairs(lines) do
        local raw = type(line) == "table" and line[1]
        if type(raw) == "string" then
          local visible = plain(raw)
          local prefix = visible:gsub("^%[?%d%d?:%d%d[^%s]*%]?%s*","")
          local label = prefix:match("%[([^%]]+)%]%s*:") or ""
          local who = raw:match("|Hplayer:([^:|]+)") or label
          local where = raw:match("|Hchannel:[^|]*|h(.-)|h") or prefix:match("^%[([^%]]+)%]") or ""
          if where == who or where == label then where = "" end
          if contains(visible,text) and (contains(who:gsub("%-"," "),sender) or contains(label,sender)) and contains(plain(where),channel) then
            if last < i-1 then results[#results+1] = "["..tab.."]" end
            for n=math.max(last+1,i-1,1),math.min(i+1,#lines) do
              results[#results+1] = "  "..plain(type(lines[n])=="table" and lines[n][1])
            end
            results[#results-(i<#lines and 1 or 0)] = "> "..visible
            last = math.min(i+1,#lines)
          end
        end
      end
    end
  end
  return #results > 0 and table.concat(results,"\n") or L["No matches"]
end
local window
function enhancer.OpenChatSearch()
  if not Q.Get("chatSearch") then return end
  window = window or enhancer.TextReport(L["Search saved chat"], {L["Text"], L["Sender"], L["Channel"]}, enhancer.SearchChat)
  window:Display(L["Press Enter to search. Select text and press Ctrl+C."])
end
Q.On("chatSearch", function() if window then window:Hide() end end)

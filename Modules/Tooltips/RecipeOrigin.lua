local _, enhancer = ...
local FLT=enhancer.OneForAll
if not (FLT and FLT.QoL and TooltipDataProcessor and Enum and Enum.TooltipDataType and FLT.PROFESSION_RECIPES) then return end
local L,Q=FLT.L,FLT.QoL
local index
local function origin(id,item)
  if not index then
    index={items={},spells={}}
    for _,list in pairs(FLT.PROFESSION_RECIPES) do
      for _,r in ipairs(list) do
        if r.ri then index.items[r.ri]=r end
        if r.s then index.spells[r.s]=r end
      end
    end
  end
  local recipe=(item and index.items or index.spells)[id]
  local data=recipe and recipe.src
  if not data then return end
  local sources={}
  if data.t then sources[#sources+1]=L["Trainer"] end
  if data.v and next(data.v) then sources[#sources+1]=L["Vendor"] end
  if data.wd or (data.dn or 0)>0 or (data.d and next(data.d)) then sources[#sources+1]=L["Dropped loot"] end
  if #sources>0 then return table.concat(sources,", ") end
end
local function register(kind,item)
  if not kind then return end
  TooltipDataProcessor.AddTooltipPostCall(kind,function(tip,data)
    if not Q.Get("tipRecipeOrigin") or not data or (tip.IsForbidden and tip:IsForbidden())
      or (issecrettable and issecrettable(data)) or (issecretvalue and issecretvalue(data.id)) or not data.id then return end
    local result=origin(data.id,item)
    if result then tip:AddLine(L["Recipe sources"]..": "..result,1,.82,0,true) end
  end)
end
register(Enum.TooltipDataType.Item,true)
register(Enum.TooltipDataType.Spell,false)

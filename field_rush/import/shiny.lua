-- Match PMD colours to the most common regular/shiny game portrait
-- pairs, in perceptual OKLab space. Keep their relative shading.
local rules,portraitPixels=...
local Pokemon=require("src.core.game3.pokemon")
local function channel(n)
  return n<=10 and n/3294.6 or ((n/255+0.055)/1.055)^2.4
end
local colors={}
local function lab(rgb)
  if colors[rgb] then return colors[rgb] end
  local r,g,b=channel(rgb:byte(1)),channel(rgb:byte(2)),channel(rgb:byte(3))
  local l=(0.41222147*r+0.53633254*g+0.05144599*b)^(1/3)
  local m=(0.21190350*r+0.68069955*g+0.10739696*b)^(1/3)
  local s=(0.08830246*r+0.28171884*g+0.62997870*b)^(1/3)
  local v={0.21045426*l+0.79361779*m-0.00407205*s,
    1.97799850*l-2.42859221*m+0.45059371*s,
    0.02590404*l+0.78277177*m-0.80867577*s}
  colors[rgb]=v
  return v
end
return function(dex,form)
  local counts,ordered={},{}
  local species=assert(Pokemon.speciesFromNational(dex))
  -- Use the base palette even when a game displays a different Deoxys form.
  for _,picture in ipairs({Pokemon.frontPicDontHandleDeoxys,Pokemon.backPicDontHandleDeoxys}) do
    local regular,shiny=picture(species,form,false),picture(species,form,true)
    assert(regular and shiny,"Missing game portraits for species "..dex)
    local a,b=portraitPixels(regular,shiny)
    for i=1,#a,4 do
      if a:byte(i+3)>0 then
        local key=a:sub(i,i+2)..b:sub(i,i+2)
        if not counts[key] then ordered[#ordered+1]=key end
        counts[key]=(counts[key] or 0)+1
      end
    end
  end
  -- Stable ties follow original front, then back, scan order.
  local pairsList={}
  for _,key in ipairs(ordered) do
    local i=#pairsList+1
    while i>1 and counts[pairsList[i-1]]<counts[key] do i=i-1 end
    table.insert(pairsList,i,key)
  end
  local overrides=rules.shiny[tostring(dex)] or {}
  return function(color)
    local rgb=string.char(unpack(color))
    if rgb=="\0\0\0" or rgb=="\255\255\255" then return color end
    local want=overrides[string.format("%02x%02x%02x",unpack(color))]
    local v,best,score=lab(rgb),nil,math.huge
    for _,pair in ipairs(pairsList) do
      local ref=pair:sub(1,3)
      if want and string.format("%02x%02x%02x",ref:byte(1,3))==want then best=pair;break end
      local t=lab(ref)
      local d=(0.85*(v[1]-t[1]))^2+(v[2]-t[2])^2+(v[3]-t[3])^2
      if d<score then best,score=pair,d end
    end
    if best:sub(1,3)==best:sub(4) then return color end
    local delta=math.floor(160*(v[1]-lab(best:sub(1,3))[1])+0.5)
    local function adjust(i) return math.max(0,math.min(255,best:byte(i)+delta)) end
    return {adjust(4),adjust(5),adjust(6)}
  end
end

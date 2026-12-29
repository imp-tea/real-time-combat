-- A layout is local to one encounter. Tiles are zero-based, like the field
-- collision grid. A private Park-Miller stream keeps map variation independent
-- of encounter, capture and AI rolls.
local L={}
function L.random(seed)
  local n=seed%2147483646+1
  return function(lo,hi)
    n=n*16807%2147483647
    return lo+math.floor(n*(hi-lo+1)/2147483647)
  end
end

-- Floor, obstacle, edge material. Features are painted over this base.
L.themes={
  route={"meadow","bush","bush"}, forest={"meadow","tree","tree"},
  cave={"stone","rock","rock"}, mountain={"alpine","cliff","cliff"},
  beach={"sand","rock","rock"}, ocean={"water","reef","reef"},
  harbor={"plank","crate","post"}, urban={"paving",nil,"hedge"},
  indoor={"tile","column","column"}, industrial={"steel","coil","crate"},
  desert={"sand","rock","rock"}, volcanic={"ash","basalt","basalt"},
  underwater={"shelf","crag","crag"}, ruins={"stone","column","rock"},
}
local kanto={[414]="brock",[415]="misty",[416]="surge",[417]="erika",
  [418]="koga",[419]="blaine",[420]="sabrina",[350]="giovanni"}
local hoenn={"roxanne","brawly","wattson","flannery","norman","winona","twins","wallace"}
function L.leader(game,id)
  if not id then return end
  if game=="firered" or game=="leafgreen" then return kanto[id] end
  if game=="emerald" and id>=770 and id<=801 then id=265+math.floor((id-770)/4) end
  if game=="emerald" and id==272 then return "juan" end
  return hoenn[id-264]
end

-- Authored courts. Coordinates are offsets from the centre seam. A mirrored
-- pair of 2x2 footprints always leaves the same approach from either side.
local courts={
  brock={"cave","ring","stone",{-1,-4,-7,-2,4,-6},"boulders"},
  misty={"harbor","pool","tile",{-7,-4,4,-6},"canals"},
  surge={"industrial","grid","steel",{-6,-4,3,-6},"charge"},
  erika={"forest","garden","meadow",{-7,-3,-2,-5,4,-5},"garden"},
  koga={"indoor","maze","plank",{-6,-3,0,-5,4,-4},"poison"},
  blaine={"volcanic","ring","ash",{-7,-4,1,-5},"fire"},
  sabrina={"indoor","grid","violet",{-7,-2,2,-5},"warp"},
  giovanni={"desert","ring","earth",{-5,-5,3,-5},"sand"},
  roxanne={"ruins","grid","stone",{-6,-4,-1,-5,4,-4},"exhibit"},
  brawly={"beach","ring","sand",{-7,-5,5,-5},"tide"},
  wattson={"industrial","grid","steel",{-7,-3,1,-5,5,-5},"pulse"},
  flannery={"volcanic","pool","stone",{-7,-4,3,-5},"steam"},
  norman={"indoor","ring","mat",{-8,-5,6,-5},"dojo"},
  winona={"forest","garden","plank",{-7,-4,1,-5},"wind"},
  twins={"indoor","grid","violet",{-7,-5,5,-5},"orbit"},
  wallace={"harbor","pool","tile",{-7,-4,3,-5},"fountain"},
  juan={"harbor","pool","ice",{-6,-5,-2,-5,5,-4},"current"},
}
L.courts=courts

function L.make(theme,leader,seed,plain)
  local court=courts[leader]
  if court then theme=court[1] end
  local palette=L.themes[theme]
  local rng=L.random(seed)
  local cols,rows=24,18
  local cx,cy=cols/2,rows/2
  local floor=court and court[3] or palette[1]
  local t={theme=theme,leader=leader,seed=seed,columns=cols,rows=rows,
    base=floor,floor={},blocks={},cover={},pads={},pattern=court and court[2],
    effect=court and court[5],plain=plain}
  local function key(x,y)return (cy+y)*cols+cx+x end
  local function paint(x,y,w,h,kind)
    for j=math.max(-cy+1,y),math.min(cy-2,y+h-1) do
      for i=math.max(-cx+1,x),math.min(cx-2,x+w-1) do
        t.floor[key(i,j)]=kind
      end
    end
  end
  local function block(x,y,w,h,kind)
    for j=y,y+h-1 do for i=x,x+w-1 do
      local k=key(i,j)
      local base=t.floor[k]
      if (kind=="reef" and base=="water") or (kind~="reef" and base~="water" and base~="deep") then
        t.blocks[k]=kind
      end
    end end
  end
  local function mirror(x,y,w,h,kind)
    paint(x,y,w,h,kind);paint(-x-w,-y-h,w,h,kind)
  end
  local function spots(x,y,kind,list)
    for _,d in ipairs({1,-1}) do
      list[#list+1]={x=(cx+d*x)*16,y=(cy+d*y)*16,kind=kind}
    end
  end
  -- A breakable rock straddles grid seams. Its crown extends 19 pixels
  -- above its origin, farther than the ten-pixel collision radius.
  local function dryRock(x,y)
    for j=y-2,y do for i=x-1,x do
      local tile=t.floor[key(i,j)]
      if tile=="water" or tile=="deep" then return end
    end end
    t.cover[#t.cover+1]={x=(cx+x)*16,y=(cy+y)*16,kind="stone"}
  end
  for y=-cy,cy-1 do for x=-cx,cx-1 do
    local i=key(x,y)
    t.floor[i]=floor
    if x==-cx or x==cx-1 or y==-cy or y==cy-1 then t.blocks[i]=palette[3] end
  end end
  if court then
    local rocks=court[4]
    for i=1,#rocks,2 do
      local x,y=rocks[i],rocks[i+1]
      local kind=leader=="erika" and "hedge" or leader=="roxanne" and "rock"
        or leader=="flannery" and "rock" or leader=="winona" and "tree"
        or theme=="harbor" and "post" or palette[2]
      block(x,y,2,2,kind);block(-x-2,-y-2,2,2,kind)
    end
    local e=t.effect
    if e=="boulders" or e=="sand" or e=="exhibit" then
      spots(e=="exhibit" and 2 or 0,e=="boulders" and 4.5 or 3,"stone",t.cover)
      spots(5,-2,"stone",t.cover)
    elseif e=="garden" then
      mirror(-5,-3,4,2,"grass");mirror(1,-4,4,2,"grass")
      spots(0,3,"hedge",t.cover)
    elseif e=="canals" or e=="fountain" or e=="current" then
      mirror(-cx,-5,cx+2,3,"water")
      mirror(-6,-2,2,4,"water")
      if e=="canals" then paint(-1,-3,2,6,"water");paint(-1,-1,2,2,"plank")
      elseif e=="fountain" then mirror(-3,-4,2,3,"tile");paint(-1,-1,2,2,"water")
      else mirror(-2,-2,2,2,"water");mirror(-3,-4,2,2,"ice") end
    elseif e=="tide" then
      mirror(-cx,-cy,2*cx,cy-3,"water");mirror(-6,-3,4,2,"water")
    elseif e=="charge" or e=="pulse" then
      mirror(-4,-3,5,1,"wire");mirror(2,-3,3,1,"wire")
    elseif e=="steam" then
      mirror(-5,-4,6,2,"water")
    elseif e=="wind" then
      mirror(-cx,-cy,2*cx,cy-4,"meadow");mirror(-4,-4,5,2,"grass")
    end
    if e=="warp" or e=="pulse" or e=="charge" or e=="fire" or e=="poison"
        or e=="steam" or e=="orbit" or e=="sand" then
      spots(-3,-2.5,e,t.pads)
      spots(2.5,-2.5,e,t.pads)
    end
  elseif not plain then
    local variant=rng(1,3)
    t.variant=variant
    if theme=="route" or theme=="forest" then
      if theme=="forest" then
        -- A continuous band of undergrowth on both sides of the path.
        for x=-cx+1,cx-2 do
          paint(x,-cy+1,1,rng(4,6),"grass")
          paint(x,rng(2,4),1,cy,"grass")
        end
      end
      for x=-cx+1,cx-2 do
        local offset=math.floor(math.sin(x*.38+variant)*1.4)
        paint(x,offset-1,1,2,"earth")
      end
      for i=1,8 do
        paint(rng(-cx+1,cx-4),rng(-cy+1,cy-3),rng(2,5),rng(2,4),"grass")
      end
      mirror(-5,-3,3,2,"grass")
    elseif theme=="beach" or theme=="harbor" then
      for x=-cx+1,cx-2 do
        local y=theme=="beach" and 2+math.floor(math.sin(x*.36+variant)*1.5) or 2
        paint(x,y,1,cy,"water")
        if theme=="harbor" then paint(x,-cy,1,cy-2,"water") end
      end
      if theme=="harbor" then mirror(-5,1,3,cy,"plank") end
    elseif theme=="ocean" then
      -- Taper the ends independently. Each shore shares a connected core.
      for _,d in ipairs({-1,1}) do
        local x=d*rng(5,7)
        local top=d<0 and -7 or 3
        for j=0,4 do
          local taper=math.max(0,math.abs(j-2)-1)
          local l,r=rng(2,4)-taper,rng(2,4)-taper
          paint(x-l,top+j,l+r,1,"sand")
        end
      end
    elseif theme=="urban" then
      mirror(-cx,-rng(5,7),rng(8,14),rng(2,3),"meadow")
    elseif theme=="mountain" then
      -- Two cliffs frame a broad valley. The stairs are real gaps in
      -- the wall, wide enough to take the largest fighter up either side.
      for _,y in ipairs({-rng(4,5),rng(3,4)}) do
        local a,b=-rng(5,9),rng(2,6)
        local stairWidth=rng(2,3)
        -- Leave three full rows above and below the opening for dodges.
        local step=(y==-5 or y==3) and 1 or -1
        for x=-cx+1,cx-2 do
          local ledge=y+((x<a-1 or x>b+stairWidth) and step or 0)
          if y<0 then paint(x,-cy+1,1,ledge+cy-1,"summit")
          else paint(x,ledge+1,1,cy,"shale") end
          if x>=a and x<a+stairWidth or x>=b and x<b+stairWidth then
            paint(x,ledge,1,1,"stairs")
          else
            block(x,ledge,1,1,"cliff")
            if x==a-1 or x==b+stairWidth then block(x,y+step,1,1,"cliff") end
          end
        end
        -- A spur projects from the centre of each ridge, clear of both stairs.
        local spur=rng(a+stairWidth,b-2)
        block(spur,y+step,2,1,"cliff")
      end
      for _,x in ipairs({-11,9}) do
        block(x,-8,rng(1,2),2,"cliff")
        block(x,6,2,2,"cliff")
      end
      block(-11,-2,1,rng(2,4),"cliff")
      block(10,-2,1,rng(2,4),"cliff")
      mirror(-rng(5,9),-3,rng(3,5),2,"grass")
      paint(rng(-9,2),-7,rng(3,6),2,"grass")
      paint(rng(-8,4),6,rng(3,5),2,"alpine")
    elseif theme=="cave" or theme=="ruins" or theme=="desert" then
      mirror(rng(-6,-2),-4,rng(3,6),2,theme=="desert" and "earth"
        or variant==2 and "water" or "earth")
    elseif theme=="industrial" then
      mirror(-cx,-3,cx+1,1,"wire")
    elseif theme=="indoor" then
      paint(-cx,-2,cols,4,"mat")
    elseif theme=="volcanic" then
      mirror(-5,-4,6,2,"stone")
    elseif theme=="underwater" then
      -- A winding trench between two violet shelves. Let the channel
      -- widen beyond the shallows where the trainers stand.
      for y=-cy+1,cy-2 do
        local bend=math.floor(2.5*math.sin(y*.53+variant)+.5)
        local width=rng(4,6)
        paint(bend-width,y,2*width,1,"deep")
      end
    end
    -- Reserve a wide opening, then stagger cover along the flanks. Templates
    -- control density and orientation, random offsets keep lanes varied.
    if theme=="urban" or theme=="mountain" then return t end
    local woodland=theme=="forest" or theme=="route"
    for _,side in ipairs({-1,1}) do
      for x=-cx+3,cx-4,woodland and 4 or 5 do
        local width=rng(1,2)
        local depth=variant==2 and 3 or rng(1,2)
        local y=rng(3,cy-depth-2)
        block(x+rng(-1,1),side<0 and -y-depth or y,width,depth,palette[2])
      end
      local x=side==-1 and -rng(7,9) or rng(6,8)
      if theme=="forest" then block(x,rng(-2,1),1,1,"stump")
      else block(x,rng(-3,1),1,rng(1,3),palette[2]) end
    end
    if variant~=3 then
      local x=variant==1 and 0 or 2
      if theme=="route" then spots(x,3,"hedge",t.cover)
      elseif not woodland and theme~="harbor" and theme~="underwater" and theme~="ocean" then
        dryRock(x,3);dryRock(-x,-3)
      end
    end
  end
  if theme=="harbor" and not court then
    -- Terminate narrow piers at the cargo stacks.
    for y=-cy+1,cy-2 do for x=-cx+1,cx-2 do
      if t.blocks[key(x,y)]=="crate" and t.floor[key(x,y)]=="water" then
        paint(x,math.min(y,0),1,math.abs(y)+1,"plank")
      end
    end end
  end
  return t
end
return L

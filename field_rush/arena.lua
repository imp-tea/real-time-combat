-- Coordinates are in the battle grid. Only the renderer pans. The avatar,
-- event scripts and battle completion callback keep their original map.
local Map=require("src.core.game3.map")
local View=require("src.core.game3.field_view")
local C=require("src.core.game3.collision")
local P=require("src.core.game3.player")
local Objects=require("src.core.game3.objects")
local Permissions=require("src.core.CollPermissions")
local Connections=require("src.core.game3.connections")
local Arena={}
local jumps={[0]={right=true},{left=true},{up=true},{down=true},{down=true,right=true},
  {down=true,left=true},{up=true,right=true},{up=true,left=true}}
local function layout(game)
  local maps,id=game.data.maps,game.session.map
  local root=maps[id]
  local tiles={{def=root,id=id,ox=0,oy=0}}
  local l,t,r,b=0,0,0,0
  if #Connections.each(root)>0 then
    for _,p in ipairs(Map.computeWorld(maps,id,1,nil,nil,function(k,def)
      Map.ensureMidLayout(game,k,def)
    end)) do
      if p.def.midLayout then tiles[#tiles+1]=p end
    end
  end
  for _,p in ipairs(tiles) do
    local m=p.def.midLayout
    p.w,p.h=m.trueWidth or m.width,m.trueHeight or m.height
    l,t=math.min(l,p.ox),math.min(t,p.oy)
    r,b=math.max(r,p.ox+p.w),math.max(b,p.oy+p.h)
  end
  return tiles,l,t,r-l,b-t
end
function Arena.build(s,sim,region)
  local world=s.world
  local tiles,left,top,cols,rows=layout(s.game)
  local stage={columns=cols,rows=rows,ox=left*16,oy=top*16,passable={},ledges={},water={},
    elevation=P.elevation,trainerCrossings={},tiles=tiles}
  s.ground=stage
  world.w,world.h,world.walls,world.solidBodies=cols*16,rows*16,{},{}
  local red={x=P.px+8-stage.ox,y=P.py+8-stage.oy,r=6,trainerCrossing=true}
  stage.trainer=red
  stage.trainerCrossings[1]=red
  local bounds=setmetatable({left=left,top=top,byId={}},region)
  for _,p in ipairs(tiles) do bounds.byId[p.id]=p end
  for n,p in ipairs(tiles) do
    if #tiles>1 then bounds:addEdges(p,world.walls) end
    for y=0,p.h-1 do
      for x=0,p.w-1 do
        local key=(p.oy+y-top)*cols+x+p.ox-left
        local wet,free
        if n==1 then
          wet=C.isWater(x,y) or C.isSurfable(C.behavior(x,y))
          local ledge=Permissions.isLedge(C.cell(x,y))
          if ledge then stage.ledges[key]=jumps[C.cell(x,y)%8] end
          free=(C.isWalkable(x,y) or ledge or wet) and not Objects.blocks(x,y,nil,0)
          if free and not wet and not ledge and not P.surfing and C.elevationMismatchOn(p.def,P.elevation,x,y) then free=false end
        else
          local col=p.def.midLayout:collAt(x,y)
          wet=C.isWaterOn(p.def,x,y,col)
          free=wet or Permissions.isWalkable(col)
        end
        if wet then stage.water[key]=true end
        if free then stage.passable[key]=true end
      end
    end
  end
  -- Merge horizontal runs, including gaps outside the connected maps.
  for y=0,rows-1 do
    local start
    for x=0,cols do
      if x==cols or stage.passable[y*cols+x] then
        if start then
          table.insert(world.walls,{x=start*16,y=y*16,w=(x-start)*16,h=16})
          start=nil
        end
      elseif not start then start=x end
    end
  end
  local function fits(actor,x,y)
    if (x-red.x)^2+(y-red.y)^2<16^2 or sim.wallTime(world,x,y,0,0,actor.r) then return false end
    for j=1,actor.id-1 do
      local other=world.actors[j]
      if (other.x-x)^2+(other.y-y)^2<30^2 or sim.wallTime(world,other.x,other.y,x-other.x,y-other.y,1) and j==1 then return false end
    end
    return true
  end
  for _,a in ipairs(world.actors) do
    local goalX=red.x+(a.team==1 and -33 or 33)
    local goalY=red.y+(a.id<=2 and 24 or -24)
    local best=math.huge
    for y=red.y-56,red.y+56,4 do for x=red.x-88,red.x+88,4 do
      local d=(x-goalX)^2+(y-goalY)^2
      if d<best and fits(a,x,y) then a.x,a.y,best=x,y,d end
    end end
    if best==math.huge then return false end
  end
  s.basePanX,s.basePanY=View.cameraPanX,View.cameraPanY
  return true
end
function Arena.pan(s,opts)
  local u=math.min(1,s.age/.55)
  u=u*u*(3-2*u)
  local x,y=math.floor(P.px-112),math.floor(P.py-72)
  local cx=x+s.basePanX
  local cy=y+s.basePanY
  cx=math.floor(cx+(opts.cameraX-cx)*u+.5)
  cy=math.floor(cy+(opts.cameraY-cy)*u+.5)
  s.camera={x=cx,y=cy}
  View.setCameraPanning(cx-x,cy-y)
end
function Arena.close(s)
  if s.camera and s.session==s.game.session then View.setCameraPanning(s.basePanX,s.basePanY);s.camera=nil end
  if s.hud then s.hud:close() end
  if s.audio then s.audio:close() end
end
return Arena

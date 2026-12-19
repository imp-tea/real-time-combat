-- Coordinates are in the battle grid. Only the renderer pans. The avatar,
-- event scripts and battle completion callback keep their original map.
local Map=require("src.core.game3.map")
local View=require("src.core.game3.field_view")
local C=require("src.core.game3.collision")
local P=require("src.core.game3.player")
local Objects=require("src.core.game3.objects")
local Permissions=require("src.core.CollPermissions")
local Policy=...
local Effects=require("src.core.game3.field_effects")
local Ghosts=require("src.core.game3.ghosts")
local Sight=require("src.core.game3.trainer_sight")
local Arena={}
-- The native renderer already merges field effects into its elevation passes.
-- Chain this for the lifetime of the modal, leaving the NPC pool untouched.
function Arena.attach(s)
  local prior=Effects.collectActors
  local function collect(list,cx,cy)
    prior(list,cx,cy)
    if s.closed or s.failed or s.evolving or not s.frame then return end
    if s.staticNpc then
      for j=#list,1,-1 do
        if list[j].eventObject==s.staticNpc then table.remove(list,j);break end
      end
    end
    local n=#list
    local ok,err=pcall(s.frame.collectActors,list)
    if not ok then
      for j=#list,n+1,-1 do list[j]=nil end
      s.failed=tostring(err)
      return
    end
    s.paintCamera={x=cx,y=cy}
    if s.group and not s.cut then
      for _,a in ipairs(s.world.actors) do
        if a.hp>0 and not a.withdrawn and not (s.transfer and s.transfer.actor==a) then
          local x,y=a.x+s.ground.ox,a.y+s.ground.oy
          list[#list+1]={kind="fighter",x=x,y=y,i=#list+1,fixedPriority=true,priority=1,subpriority=0,
            draw=function(_,camX,camY)
              local g=love.graphics
              local left,top=math.floor(x-camX)-10,math.floor(y-camY)+3
              g.push("all")
              g.setColor(.05,.12,.14,.95);g.rectangle("fill",left,top,20,4)
              if a.team==1 then g.setColor(.32,1,.77) else g.setColor(1,.49,.31) end
              g.rectangle("fill",left+1,top+1,math.ceil(18*a.hp/a.maxHP),2)
              g.pop()
            end}
        end
      end
    end
    for j=n+1,#list do
      local actor=list[j]
      local draw=actor.draw
      if actor.sortY==-math.huge then
        actor.fixedPriority,actor.priority,actor.subpriority=true,2,255
      end
      actor.draw=function(...)
        if s.failed then return end
        local depth=love.graphics.getStackDepth()
        local painted,msg=pcall(draw,...)
        if not painted then
          while love.graphics.getStackDepth()>depth do love.graphics.pop() end
          s.failed=tostring(msg)
        end
      end
    end
  end
  Effects.collectActors=collect
  local refresh=Map.refreshWorld
  local function extend(game,width,height,id)
    local region=s.ground.region
    if not s.closed and game==s.game and (id or Map.current)==s.session.map then
      return refresh(game,region.reach,region.reach,id)
    end
    return refresh(game,width,height,id)
  end
  if s.ground.region then Map.refreshWorld=extend end
  s.detach=function()
    if Effects.collectActors==collect then Effects.collectActors=prior end
    if Map.refreshWorld==extend then
      Map.refreshWorld=refresh
      if s.session==s.game.session then refresh(s.game,15,10) end
    end
  end
end
local jumps={[0]={right=true},{left=true},{up=true},{down=true},{down=true,right=true},
  {down=true,left=true},{up=true,right=true},{up=true,left=true}}
-- The stock collision module exposes individual cell queries. Compose the
-- two extra queries needed by Kanto Rush's lazy region loader here.
Arena.ghosts={poolOn=function(id,def)
  Ghosts.blocksOn(id,def,-1,-1)
  return Ghosts._pools[id]
end}
Arena.terrain={battleTerrainOn=function(_,def,x,y,elevation,warp)
  local col=def.midLayout:collAt(x,y)
  local wet=C.isWaterOn(def,x,y,col) or C.isSurfable(C.behaviorOn(def,x,y))
  local ridge=Permissions.isLedge(col) and jumps[col%8]
  local free=warp or wet or ridge or Permissions.isWalkable(col)
  if free and not wet and not ridge and not P.surfing and C.elevationMismatchOn(def,elevation,x,y) then free=false end
  return free,wet,ridge
end}
function Arena.build(s,sim,region,ground,o)
  local world=s.world
  local id=s.session.map
  local root=s.game.data.maps[id]
  local m=root.midLayout
  local bounds=not o.safari and region.new(s.game)
  local tiles=bounds and bounds.maps or {{def=root,id=id,ox=0,oy=0,w=m.trueWidth or m.width,h=m.trueHeight or m.height}}
  local left,top=bounds and bounds.left or 0,bounds and bounds.top or 0
  local cols,rows=bounds and bounds.right-left or tiles[1].w,bounds and bounds.bottom-top or tiles[1].h
  local stage={columns=cols,rows=rows,ox=left*16,oy=top*16,passable={},ledges={},water={},
    elevation=P.elevation,trainerCrossings={},tiles=tiles,region=bounds}
  s.ground=stage
  world.w,world.h,world.walls,world.solidBodies=cols*16,rows*16,{},{}
  local red={x=P.px+8-stage.ox,y=P.py+8-stage.oy,r=6,trainerCrossing=true}
  stage.trainer=red
  stage.trainerCrossings[1]=red
  local opponent,partner
  if s.trainerId and not s.foeHalf then
    local fixed=Policy.trainers[id] and Policy.trainers[id][s.trainerId]
    local nearest=129
    for _,lid in ipairs(Objects._order) do
      local npc=Objects.find(lid)
      if npc and npc.visible and not npc.hidden and (lid==fixed or Sight.getTrainerId(npc)==s.trainerId) then
        local d=math.abs(npc.px-P.px)+math.abs(npc.py-P.py)
        if d<nearest then opponent,nearest=npc,d end
      end
    end
    if opponent and s.double then
      local pair=Policy.pairOwners(id,s.trainerId,Objects,Sight)
      if pair then partner=Objects.find(pair[1]==opponent.localId and pair[2] or pair[1]) end
    end
  elseif o.wild and (o.wildScripted or o.legendary) then
    s.staticNpc=Policy.wildObject(id,world.actors[2].species,Objects,P.cellX,P.cellY)
  end
  local skip=opponent or s.staticNpc
  for y=0,tiles[1].h-1 do
    local run
    for x=0,tiles[1].w-1 do
      local key=(y-top)*cols+x-left
      local wet=C.isWater(x,y) or C.isSurfable(C.behavior(x,y))
      local ledge=Permissions.isLedge(C.cell(x,y))
      if ledge then stage.ledges[key]=jumps[C.cell(x,y)%8] end
      local free=(C.isWalkable(x,y) or ledge or wet) and not Objects.blocks(x,y,skip and skip.localId,0)
      if free and not wet and not ledge and not P.surfing and C.elevationMismatchOn(root,P.elevation,x,y) then free=false end
      if wet then stage.water[key]=true end
      if free then stage.passable[key]=true;run=nil
      elseif run then run.w=run.w+16
      else
        run={x=(x-left)*16,y=(y-top)*16,w=16,h=16}
        world.walls[#world.walls+1]=run
      end
    end
  end
  if bounds then
    for _,a in ipairs(world.actors) do a.x,a.y=red.x,red.y end
    bounds:attach(stage,world,P.elevation)
  end
  if opponent then
    local rival={npc=opponent,x=opponent.px+8-stage.ox,y=opponent.py+8-stage.oy,r=6,trainerCrossing=true}
    stage.rival,stage.trainerCrossings[2]=rival,rival
    ground.planTrainers(stage.passable,world,red,rival,cols,rows,sim,{
      fixedOpponent=partner or Policy.holdsPosition(s.trainerClass or o.trainerClass)})
    if partner then
      stage.partner={x=partner.px+8-stage.ox,y=partner.py+8-stage.oy,npc=partner}
    end
  end
  local function fits(actor,x,y)
    for _,body in ipairs(stage.trainerCrossings)do
      if (x-body.x)^2+(y-body.y)^2<16^2 then return false end
    end
    if sim.wallTime(world,x,y,0,0,actor.r) then return false end
    for j=1,actor.id-1 do
      local other=world.actors[j]
      if (other.x-x)^2+(other.y-y)^2<30^2 or sim.wallTime(world,other.x,other.y,x-other.x,y-other.y,1) and j==1 then return false end
    end
    return true
  end
  for _,a in ipairs(world.actors) do
    local goalX=red.x+(a.team==1 and -33 or 33)
    local goalY=red.y+(a.id<=2 and 24 or -24)
    if stage.rival then
      local t=a.team==1 and .3 or .7
      local dx,dy=stage.rival.x-red.x,stage.rival.y-red.y
      local offset=s.double and (a.id<=2 and .22 or -.22) or 0
      goalX,goalY=red.x+dx*t-dy*offset,red.y+dy*t+dx*offset
    end
    if a.team==2 and s.staticNpc then
      goalX,goalY=s.staticNpc.px+8-stage.ox,s.staticNpc.py+8-stage.oy
    end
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
  if s.cut and s.cut.origin then
    local t=math.min(1,s.cut.time/s.cut.returnDuration)
    u=1-t*t*(3-2*t)
    opts=s.cut.origin
  end
  local x,y=math.floor(P.px-112),math.floor(P.py-72)
  local cx=x+s.basePanX
  local cy=y+s.basePanY
  cx=math.floor(cx+(opts.cameraX-cx)*u+.5)
  cy=math.floor(cy+(opts.cameraY-cy)*u+.5)
  s.camera={x=cx,y=cy}
  View.setCameraPanning(cx-x,cy-y)
end
function Arena.close(s)
  s.closed=true
  if s.detach then s.detach() end
  if s.camera and s.session==s.game.session then View.setCameraPanning(s.basePanX,s.basePanY);s.camera=nil end
  if s.hud then s.hud:close() end
  if s.audio then s.audio:close() end
end
return Arena

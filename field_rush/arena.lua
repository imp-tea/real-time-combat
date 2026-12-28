-- Coordinates are in the battle grid. Only the renderer pans. The avatar,
-- event scripts and battle completion callback keep their original map.
local Map=require("src.core.game3.map")
local View=require("src.core.game3.field_view")
local C=require("src.core.game3.collision")
local P=require("src.core.game3.player")
local Objects=require("src.core.game3.objects")
local Permissions=require("src.core.CollPermissions")
local Policy,module=...
local Effects=require("src.core.game3.field_effects")
local Ghosts=require("src.core.game3.ghosts")
local Stage=module("staging",Policy)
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
    Stage.collect(list,s.ground,s.ground.rival)
    Stage.collect(list,s.ground,s.ground.partner)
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
    -- Apply Confusion in the last actor pass on the stock flat canvas.
    -- Leave other mods' render targets and the HUD alone.
    if s.frame.fieldEffect then
      local renderer=require("src.render.Renderer")
      list[#list+1]={kind="fighter",x=cx,y=cy,i=#list+1,fixedPriority=true,priority=1,subpriority=-1,
        draw=function()
          local canvas=love.graphics.getCanvas()
          if canvas and canvas==renderer.worldCanvas and not renderer.worldOverride then
            s.frame.fieldEffect(canvas:getWidth(),canvas:getHeight(),false,s.frame.fieldEffectState)
          end
        end}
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
  local opponent,partner,leftGfx,rightGfx,reversed
  if s.trainerId then
    opponent,partner,leftGfx,rightGfx,reversed=Stage.find(s)
  elseif o.wild and (o.wildScripted or o.legendary) then
    s.staticNpc=Policy.wildObject(id,world.actors[2].species,Objects,P.cellX,P.cellY)
  end
  if s.trainerId then stage.dry={} end
  local skip=opponent or s.staticNpc
  for y=0,tiles[1].h-1 do
    local run
    for x=0,tiles[1].w-1 do
      local key=(y-top)*cols+x-left
      local wet=C.isWater(x,y) or C.isSurfable(C.behavior(x,y))
      local ledge=Permissions.isLedge(C.cell(x,y))
      if ledge then stage.ledges[key]=jumps[C.cell(x,y)%8] end
      local except=partner and x==partner.cellX and y==partner.cellY and partner or skip
      local free=(C.isWalkable(x,y) or ledge or wet) and not Objects.blocks(x,y,except and except.localId,0)
      if free and not wet and not ledge and not P.surfing and C.elevationMismatchOn(root,P.elevation,x,y) then free=false end
      if wet then stage.water[key]=true end
      if stage.dry and free and not wet and not ledge and not C.warpAt(x,y)
          and not (x==P.cellX and y==P.cellY) then stage.dry[key]=true end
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
  if not opponent and leftGfx then opponent=Stage.project(stage,world,sim,leftGfx,partner,rightGfx and -1 or 0) end
  if not partner and rightGfx then partner=Stage.project(stage,world,sim,rightGfx,opponent,1) end
  if rightGfx and not partner or partner and not opponent then return false end
  if reversed then opponent,partner=partner,opponent end
  if opponent then
    local rival={npc=opponent,x=opponent.px+8-stage.ox,y=opponent.py+8-stage.oy,r=6,trainerCrossing=true}
    stage.rival=rival
    stage.trainerCrossings[#stage.trainerCrossings+1]=rival
    world.solidBodies[#world.solidBodies+1]=red
    world.solidBodies[#world.solidBodies+1]=rival
    if partner then
      local x,y=partner.px+8-stage.ox,partner.py+8-stage.oy
      local other={x=x,y=y,startX=x,startY=y,path={{x=x,y=y}},r=6,npc=partner,trainerCrossing=true}
      stage.partner=other
      world.solidBodies[#world.solidBodies+1]=other
      stage.trainerCrossings[#stage.trainerCrossings+1]=other
      s.pairTrainers=reversed and {other,rival} or {rival,other}
      stage.dry[math.floor(y/16)*cols+math.floor(x/16)]=nil
    end
    local floor=ground.leagueFloors[id]
    local fixed=partner or Policy.holdsPosition(s.trainerClass or o.trainerClass)
    ground.planTrainers(stage.dry,world,red,rival,cols,rows,sim,{
      fixedOpponent=fixed,
      redRetreat=fixed and id=="FR_PEWTER_CITY_GYM" and {x=0,y=1} or nil,
      laneCenter=floor and {x=(floor[1]+.5)*16-stage.ox,y=(floor[2]+.5)*16-stage.oy}})
    stage.retreatDuration=math.max(.82,(math.max(#red.path,#rival.path)-1)*16/64)
  end
  stage.dry=nil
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
      local owner=s.pairTrainers and s.pairTrainers[a.id<=2 and 1 or 2] or stage.rival
      if a.team==2 then a.fieldTrainer=owner end
      local dx,dy=owner.x-red.x,owner.y-red.y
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
  if stage.rival then
    -- The initial search already checked sight and clearance. In a narrow
    -- room the lead can have a safe spot but no walk from the script tile.
    -- Keep that spot if the authored approach cannot be walked.
    if not s.double then ground.placeSendOut(stage,world,world.actors[1],red,stage.rival,sim) end
    for _,a in ipairs(world.actors) do
      if a.team==2 then
        local target=world.actors[1]
        if not ground.placeSendOut(stage,world,a,a.fieldTrainer,target,sim) then return false end
        a.facing=sim.facing(target.x-a.x,target.y-a.y)
      end
    end
  elseif s.staticNpc then
    stage.staticNpc=s.staticNpc
    world.solidBodies[#world.solidBodies+1]=red
    if not ground.placeWild(stage,world,world.actors[2],sim) then return false end
  end
  s.basePanX,s.basePanY=View.cameraPanX,View.cameraPanY
  return true
end
function Arena.close(s)
  s.closed=true
  if s.detach then s.detach() end
  if s.lastCamera and s.session==s.game.session then View.setCameraPanning(s.basePanX,s.basePanY) end
  if s.hud then s.hud:close() end
  if s.audio then s.audio:close() end
end
return Arena

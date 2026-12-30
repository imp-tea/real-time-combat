-- Coordinates are in the battle grid. Only the renderer pans. The avatar,
-- event scripts and battle completion callback keep their original map.
local Map=require("src.core.game3.map")
local View=require("src.core.game3.field_view")
local C=require("src.core.game3.collision")
local P=require("src.core.game3.player")
local Objects=require("src.core.game3.objects")
local Field=require("src.core.game3.field")
local Permissions=require("src.core.CollPermissions")
local Policy,module=...
local Effects=require("src.core.game3.field_effects")
local Ghosts=require("src.core.game3.ghosts")
local Stage=module("staging",Policy)
local Layout=module("arena_layout")
local Venue=module("arena_stage",Layout,module("arena_space"),Stage)
local Scene=module("arena_scene",module("arena_tiles",Layout,module("arena_landscape")))
local Arena={step=module("arena_effects")}
-- The native renderer already merges field effects into its elevation passes.
-- Chain this for the lifetime of the modal, leaving the NPC pool untouched.
function Arena.attach(s)
  if s.ground.layout then return Scene.attach(s) end
  local prior=Effects.collectActors
  -- Papermon needs the field providers without recursively adding RTC's
  -- fighters. Both views must filter the same copies of combatants.
  local function fieldActors(list,cx,cy)
    prior(list,cx,cy)
    if s.closed or s.failed or s.evolving or not s.frame then return end
    if s.filterFieldActors then s.filterFieldActors(list) end
    return true
  end
  s.fieldActors=fieldActors
  local function collect(list,cx,cy)
    if not fieldActors(list,cx,cy) then return end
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
-- Keep the native collision grid authoritative. A surf behavior or warp
-- event on an impassable metatile must never turn a wall into floor.
Arena.terrain={}
function Arena.terrain.battleTerrainOn(id,def,x,y,elevation,warp,active)
  local col=active and C.cell(x,y) or def.midLayout:collAt(x,y)
  local override=Field.metatileOverrideAt(id,x,y)
  if override and override.impassable or Permissions.isWall(col) then return false end
  local behavior=C.behaviorOn(def,x,y)
  local wet=C.isWaterOn(def,x,y,col)
  local ridge=Permissions.isLedge(col) and jumps[col%8]
  local walkable=active and C.isWalkable(x,y) or not active and Permissions.isWalkable(col)
  local free=wet or ridge or walkable and not C.elevationMismatchOn(def,P.surfing and 3 or elevation,x,y)
  -- Field puzzle scripts pause in combat. Keep throws and retreats off
  -- arrows, fragile ice and waterfalls without blocking movement across them.
  local hazard=id:sub(1,3)=="FR_" and (C.isSpinTile(behavior) or C.isWaterfall(behavior)
    or C.isThinIce(behavior) or C.isCrackedIce(behavior))
  return free,wet,ridge,warp or ridge or hazard or C.isWarpMetatileBehavior(behavior),behavior
end

-- Some fences block a side of a walkable tile. Use the same narrow wall
-- for movement, placement sweeps and the battlefield space check.
function Arena.terrain.edges(walls,x,y,behavior)
  if C.isEastBlocked(behavior) then walls[#walls+1]={x=x+15,y=y,w=1,h=16} end
  if C.isWestBlocked(behavior) then walls[#walls+1]={x=x,y=y,w=1,h=16} end
  if C.isNorthBlocked(behavior) then walls[#walls+1]={x=x,y=y,w=16,h=1} end
  if C.isSouthBlocked(behavior) then walls[#walls+1]={x=x,y=y+15,w=16,h=1} end
end
local function deploy(s,sim,ground)
  local stage,world=s.ground,s.world
  local red=stage.trainer
  -- Exclude unplaced actors from clearance tests. All party members walk
  -- from the trainer. Every opponent walks from the placed lead.
  for _,a in ipairs(world.actors) do a.withdrawn=true end
  local lead=world.actors[1]
  for _,a in ipairs(world.actors) do
    local owner=s.pairTrainers and s.pairTrainers[a.id<=2 and 1 or 2] or stage.rival
    local placed
    if a.team==1 then
      local x,y=red.x-33,red.y+(a.id==1 and 24 or -24)
      if s.staticNpc and s.session.map=="FR_NAVEL_ROCK_SUMMIT" then
        -- Ho-Oh flies in from beyond a one-tile ridge. Send the lead
        -- back to the open shelf so the two sprites start clear of each other.
        x,y=7.5*16-stage.ox,18.5*16-stage.oy
      elseif owner then
        local dx,dy=owner.x-red.x,owner.y-red.y
        local offset=s.double and (a.id==1 and .22 or -.22) or 0
        x,y=red.x+dx*.3-dy*offset,red.y+dy*.3+dx*offset
      end
      placed=ground.placeLead(stage,world,a,x,y,sim)
    elseif owner then
      a.fieldTrainer=owner
      placed=ground.placeSendOut(stage,world,a,owner,lead,sim)
    else
      local function rank(x,y)
        local gap=(x-lead.x)^2+(y-lead.y)^2
        if gap<32^2 or gap>112^2 then return end
        return (x-red.x-33)^2+(y-red.y-(a.id==2 and 24 or -24))^2
      end
      placed=ground.placeWild(stage,world,a,sim,nil,not s.staticNpc and rank or nil)
    end
    if not placed then
      for _,b in ipairs(world.actors) do b.withdrawn=nil end
      return false
    end
    a.withdrawn=nil
    if a.team==2 then a.facing=sim.facing(lead.x-a.x,lead.y-a.y) end
  end
  return true
end

local function field(s,sim,region,ground,o)
  local world=s.world
  local id=s.session.map
  local root=s.game.data.maps[id]
  local m=root.midLayout
  local bounds=region.new(s.game)
  local tiles=bounds and bounds.maps or {{def=root,id=id,ox=0,oy=0,w=m.trueWidth or m.width,h=m.trueHeight or m.height}}
  local left,top=bounds and bounds.left or 0,bounds and bounds.top or 0
  local cols,rows=bounds and bounds.right-left or tiles[1].w,bounds and bounds.bottom-top or tiles[1].h
  local stage={columns=cols,rows=rows,ox=left*16,oy=top*16,passable={},ledges={},water={},noSpawn={},surfing=P.surfing,
    elevation=P.elevation,trainerCrossings={},tiles=tiles,region=bounds}
  s.ground=stage
  world.w,world.h,world.walls=cols*16,rows*16,{}
  local red={x=P.px+8-stage.ox,y=P.py+8-stage.oy,r=6,trainerCrossing=true}
  stage.trainer=red
  stage.trainerCrossings[1]=red
  world.solidBodies={red}
  local opponent,partner,leftGfx,rightGfx,reversed
  if s.trainerId then
    opponent,partner,leftGfx,rightGfx,reversed=Stage.find(s)
  elseif s.birch then
    -- The attacker is already an event object in the chase. Replace it in
    -- the paint list only, so the script can resume with its own actors.
    local gfx=require("src.core.game3.constants").active().event_objects.byName
    local attacker=world.actors[2].species==261 and gfx.OBJ_EVENT_GFX_POOCHYENA or gfx.OBJ_EVENT_GFX_ZIGZAGOON_1
    for _,lid in ipairs(Objects.listActive()) do
      local npc=Objects.find(lid)
      if npc.visible and not npc.hidden and npc.graphicsId==attacker then s.staticNpc=npc;break end
    end
  elseif o.wild and (o.wildScripted or o.legendary) then
    s.staticNpc=Policy.wildObject(id,world.actors[2].species,Objects,P.cellX,P.cellY)
  end
  if s.trainerId then stage.dry={} end
  -- Fuchsia's invisible panels share a floor pattern. Keep each blocked
  -- metatile separate so contact reveals only the panel the fighter hit.
  if id=="FR_FUCHSIA_CITY_GYM" then stage.barriers={} end
  local skip=opponent or s.staticNpc
  for y=0,tiles[1].h-1 do
    local run
    for x=0,tiles[1].w-1 do
      local key=(y-top)*cols+x-left
      local free,wet,ridge,restricted,behavior=Arena.terrain.battleTerrainOn(id,root,x,y,P.elevation,C.warpAt(x,y),true)
      local except=partner and x==partner.cellX and y==partner.cellY and partner or skip
      if free and Objects.blocks(x,y,except and except.localId,0) then free=false end
      if free then Arena.terrain.edges(world.walls,(x-left)*16,(y-top)*16,behavior) end
      if ridge then stage.ledges[key]=ridge end
      if restricted then stage.noSpawn[key]=true end
      if wet then stage.water[key]=true end
      if stage.dry and free and not wet and not restricted
          and not (x==P.cellX and y==P.cellY) then stage.dry[key]=true end
      if free then stage.passable[key]=true;run=nil
      elseif stage.barriers and m:midAt(x,y)==0x282 and not C.isWalkable(x,y) then
        local panel={x=(x-left)*16,y=(y-top)*16,w=16,h=16}
        ground.addBarrier(stage.barriers,panel)
        world.walls[#world.walls+1]=panel
        run=nil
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
    local fixed=partner or not s.hoenn and Policy.holdsPosition(s.trainerClass or o.trainerClass)
    -- Giovanni's desk blocks every straight lane from his post. Let both
    -- trainers walk around it to the open floor in front of the desk.
    if id=="FR_ROCKET_HIDEOUT_B4F" and s.trainerId==348 then fixed=false end
    ground.planTrainers(stage.dry,world,red,rival,cols,rows,sim,{
      fixedOpponent=fixed,
      redRetreat=fixed and id=="FR_PEWTER_CITY_GYM" and {x=0,y=1} or nil,
      laneCenter=floor and {x=(floor[1]+.5)*16-stage.ox,y=(floor[2]+.5)*16-stage.oy}})
    stage.retreatDuration=math.max(.82,(math.max(#red.path,#rival.path)-1)*16/64)
  end
  stage.dry=nil
  stage.staticNpc=s.staticNpc
  return deploy(s,sim,ground)
end
function Arena.build(s,sim,region,ground,o)
  return Venue.choose(s,sim,region,ground,o,field,deploy)
end
function Arena.close(s)
  s.closed=true
  if s.detach then s.detach() end
  if s.lastCamera and s.session==s.game.session then View.setCameraPanning(s.basePanX,s.basePanY) end
  if s.hud then s.hud:close() end
  if s.audio then s.audio:close() end
end
return Arena

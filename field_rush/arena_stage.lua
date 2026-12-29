local Layout,Space,Stage=...
local P=require("src.core.game3.player")
local C=require("src.core.game3.collision")
local Bg=require("src.core.game3.battle.bg")
local View=require("src.core.game3.field_view")
local profile=require("src.core.game3.profile").active()
local V={}

-- Map names distinguish settings that share a native battle background.
local landmarks={
  {"forest","FOREST","WOODS","SAFARI_ZONE"},
  {"harbor","HARBOR","HARBOUR","DOCK","SHIPYARD","FERRY","SS_ANNE","ABANDONED_SHIP"},
  {"volcanic","CHIMNEY","FIERY_PATH","JAGGED_PASS","MT_EMBER","MAGMA_HIDEOUT"},
  {"industrial","POWER_PLANT","HIDEOUT","SILPH_CO","NEW_MAUVILLE","FACTORY","WAREHOUSE","SPACE_CENTER"},
  {"ruins","RUINS","CHAMBER","ANCIENT_TOMB","PILLAR","POKEMON_TOWER","MEMORIAL"},
  {"desert","DESERT","MIRAGE_TOWER"},
  {"mountain","SUMMIT","MOUNTAIN","MT_PYRE_EXTERIOR"},
  {"beach","BEACH","SHORE","CAPE_BRINK"},
}
function V.theme(s,hook)
  local id=s.session.map
  local map=s.game.data.maps[id]
  local T=Bg.TERRAIN
  local env=Bg.resolveFromBehavior(C.behavior(P.cellX,P.cellY),map.kind,map.mapType)
  if env==T.UNDERWATER or s.terrain=="underwater" then return "underwater" end
  if hook then return "harbor" end
  if P.surfing or s.terrain=="surf" or s.terrain=="water" or env==T.WATER or env==T.POND then return "ocean" end
  for _,row in ipairs(landmarks) do
    for i=2,#row do if id:find(row[i],1,true) then return row[1] end end
  end
  if env==T.CAVE then return "cave" end
  if env==T.MOUNTAIN then return "mountain" end
  if env==T.BUILDING then return "indoor" end
  local city=map.kind=="city" or map.kind=="town" or map.mapType==1 or map.mapType==2
  if env==T.SAND or env==T.PLAIN then
    for dy=-3,3 do for dx=-3,3 do
      local x,y=P.cellX+dx,P.cellY+dy
      if C.inBounds(x,y) and C.isSurfable(C.behavior(x,y)) then
        if env==T.SAND then return "beach" end
        if city then return "harbor" end
      end
    end end
    if env==T.SAND then return "desert" end
    if city then return "urban" end
  end
  return "route"
end

local function seedFor(s)
  local foe=s.foes[1]
  local seed=(foe.personality or 0)+(s.trainerId or 0)*241+P.cellX*31+P.cellY
  local key=profile.id..s.session.map
  for i=1,#key do seed=(seed*131+key:byte(i))%2147483646 end
  return seed
end
local function people(s,leader)
  if not s.trainerId then return {} end
  local a,b,g1,g2,reverse=Stage.find(s)
  if leader then
    local gfx=require("src.core.game3.constants").active().event_objects.byName
    if leader=="twins" then
      -- This is a single trainer record with two visible owners.
      a,b=nil,nil
      g1,g2=gfx.OBJ_EVENT_GFX_TATE,gfx.OBJ_EVENT_GFX_LIZA
      reverse=false
    else
      local name=leader=="surge" and "LT_SURGE" or leader:upper()
      g1=g1 or gfx["OBJ_EVENT_GFX_"..name]
    end
  end
  local function standin(npc,gid)
    return npc or gid and {projected=true,graphicsId=gid}
  end
  a,b=standin(a,g1),standin(b,g2)
  if reverse then a,b=b,a end
  return {first=a,second=b,reverse=reverse}
end

local function arrange(s,t,owners,hook,sim)
  local w=s.world
  local cols,rows=t.columns,t.rows
  local stage={columns=cols,rows=rows,ox=0,oy=0,elevation=3,layout=t,
    passable={},water={},ledges={},trainerCrossings={},tiles={}}
  s.ground,s.staticNpc,s.pairTrainers=stage,nil,nil
  w.w,w.h,w.walls,w.solidBodies=cols*16,rows*16,{},{}
  local x,y=w.w/2,w.h/2
  -- Keep spectators and their throws clear. Even an ocean battle has two
  -- small dry platforms. Offset each side away from its corner of the HUD.
  local platformFloor=(t.leader=="misty" or t.theme=="underwater" or t.theme=="beach") and t.base or "plank"
  local function platform(side)
    for j=0,1 do for i=4,6 do
      local key=(rows/2+(side==1 and -1-j or j))*cols+cols/2+(side==1 and i or -1-i)
      t.blocks[key]=nil
      local tile=t.floor[key]
      if tile=="water" or tile=="deep" then t.floor[key]=platformFloor end
    end end
  end
  platform(-1)
  if owners.first then platform(1) end
  if hook then
    -- Cast from the pier. The fishing arc and landing use arena coordinates.
    hook.x,hook.y=x-88,y+40
    local i=(rows/2+2)*cols+cols/2-6
    t.floor[i],t.floor[i+1]="water","water"
    t.blocks[i],t.blocks[i+1]=nil,nil
  end
  for j=0,rows-1 do
    local wall
    for i=0,cols-1 do
      local key=j*cols+i
      if t.blocks[key] then
        if wall then wall.w=wall.w+16
        else
          wall={x=i*16,y=j*16,w=16,h=16}
          w.walls[#w.walls+1]=wall
        end
      else
        wall=nil
        stage.passable[key]=true
        if t.floor[key]=="water" or t.floor[key]=="deep" then stage.water[key]=true end
      end
    end
  end
  for _,site in ipairs(t.cover) do
    if not sim.wallTime(w,site.x,site.y,0,0,10) then
      w.solidBodies[#w.solidBodies+1]={x=site.x,y=site.y,r=10,
        breakable=true,material=site.kind,hp=2,maxHp=2,permanent=true}
    end
  end
  local function trainer(px,py,npc)
    local b={x=px,y=py,startX=px,startY=py,r=6,trainerCrossing=true,
      npc=npc,path={{x=px,y=py}}}
    stage.trainerCrossings[#stage.trainerCrossings+1]=b
    w.solidBodies[#w.solidBodies+1]=b
    return b
  end
  stage.trainer=trainer(x-88,y+14,nil)
  if owners.first then
    stage.rival=trainer(x+(owners.second and 76 or 88),y-14,owners.first)
    stage.retreatDuration=.35
    if owners.second then
      stage.partner=trainer(x+102,y-14,owners.second)
      s.pairTrainers=owners.reverse and {stage.partner,stage.rival} or {stage.rival,stage.partner}
    end
  end
  local counts,order={0,0},{0,0}
  for _,a in ipairs(w.actors) do counts[a.team]=counts[a.team]+1 end
  for _,a in ipairs(w.actors) do
    local team=a.team
    order[team]=order[team]+1
    local rank=order[team]
    a.x=x+(team==1 and -40 or 40)
    a.y=y+(rank-(counts[team]+1)/2)*40
    a.spawnPath,a.spawnPathRadius=nil,nil
    a.fieldTrainer=team==2 and (s.pairTrainers and s.pairTrainers[rank] or stage.rival) or nil
    a.facing=sim.facing(team==1 and 1 or -1,0)
    local owner=team==1 and stage.trainer or a.fieldTrainer
    if owner then
      local from={x=owner.x,y=owner.y}
      local to={x=a.x,y=a.y}
      local function blocked(b,c)
        return sim.wallTime(w,b.x,b.y,c.x-b.x,c.y-b.y,owner.r)
      end
      if blocked(from,to) then
        local turn={x=a.x,y=y}
        if blocked(from,turn) or blocked(turn,to) then return false end
        a.spawnPath={from,turn,to}
      else
        a.spawnPath={from,to}
      end
      a.spawnPathRadius=owner.r
    end
  end
  return true
end

function V.choose(s,sim,region,ground,o,field,deploy)
  local mode=(s.session.modData.field_rush or {}).arenaMode
  local enabled=mode~="field" and not o.oldManTutorial
  local leader=enabled and not s.exhibition and not s.foeHalf and Layout.leader(profile.id,s.trainerId)
  local hook=ground.fishingCast({method=s.method})
  s.basePanX,s.basePanY=View.cameraPanX,View.cameraPanY
  if not leader and (not enabled or mode~="always") then
    local safe=field(s,sim,region,ground,o)
    if safe and hook then
      local stage,map=s.ground,s.game.data.maps[s.session.map]
      hook.x,hook.y=(hook.cellX+.5)*16-stage.ox,(hook.cellY+.5)*16-stage.oy
      hook.events,hook.mapWidth={},map.width
      for _,events in ipairs({map.coordEvents or {},map.bgEvents or {}}) do
        for _,event in ipairs(events) do hook.events[event.y*map.width+event.x]=true end
      end
      safe=ground.placeWild(stage,s.world,s.world.actors[2],sim,hook)
    end
    if not enabled then return safe,hook end
    s.fieldRating=safe and Space.rate(s.ground,s.world,sim,ground) or {ok=false,reason="placement",score=0}
    if s.fieldRating.ok then return true,hook end
    -- Keep the trainers, map and opening paths' origins fixed. Retry only
    -- ordinary encounters, never a scripted landing or a fishing cast.
    if safe and not hook and not s.special and not s.staticNpc and (s.trainerId or s.method=="step") then
      local stage=s.ground
      stage.openingRank=Space.nearby(s.world,sim,ground)
      local placed=deploy(s,sim,ground)
      stage.openingRank=nil
      if placed then
        local retry=Space.rate(stage,s.world,sim,ground)
        if retry.ok then
          s.initialFieldRating,s.fieldRating=s.fieldRating,retry
          return true
        end
      end
    end
  end
  local owners=people(s,leader)
  if s.foeHalf and not (owners.first and owners.second) then return false end
  local theme=leader and Layout.courts[leader][1] or V.theme(s,hook)
  local seed=leader and 1 or seedFor(s)
  for attempt=1,5 do
    local plain=attempt==5
    local t=Layout.make(theme,leader,seed,plain)
    if arrange(s,t,owners,hook,sim) then
      t.rating=Space.rate(s.ground,s.world,sim,ground)
      if t.rating.ok then return true,hook end
    end
    -- Keep authored layouts fixed. An unusually large custom fighter can
    -- still use an open version of the same theme if its court will not fit.
    if leader then leader=nil end
    seed=(seed+7919)%2147483646
  end
  return false
end
return V

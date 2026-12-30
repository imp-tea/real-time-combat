-- Pure Lua collision and generation checks against the packaged simulator.
local dir=assert(arg[1]).."/"
local function read(name,...)return assert(loadfile(dir..name..".lua"))(...)end
local profile={id="firered"}
local prefix="src.core.game3."
local p={cellX=8,cellY=6}
package.loaded[prefix.."profile"]={active=function()return profile end}
package.loaded[prefix.."player"]=p
package.loaded[prefix.."collision"]={}
package.loaded[prefix.."field_view"]={}
package.loaded[prefix.."battle.bg"]={}
package.loaded[prefix.."constants"]={active=function()return {event_objects={byName={OBJ_EVENT_GFX_TATE=132,OBJ_EVENT_GFX_LIZA=131}}}end}
for _,name in ipairs({"field","objects"})do package.loaded[prefix..name]={} end
package.loaded["src.world.game3.Follower"]={}
local sim=read("kernel").sim
local ground=read("ground")
local layout,space=read("arena_layout"),read("arena_space")
for score=69,73 do
  local rating={score=score,dodges=3,lanes=1}
  assert(space.accepts(rating,space.fieldCutoff)==(score>=70))
  assert(space.accepts(rating,space.arenaCutoff)==(score>=73))
end
assert(not space.accepts({score=85,dodges=2,lanes=3},space.fieldCutoff))
assert(not space.accepts({score=85,dodges=5,lanes=0},space.fieldCutoff))
print("PASS field and arena thresholds, dodge and firing lane minimums")
local venue=read("arena_stage",layout,space,{find=function()return {graphicsId=8}end})
local env,shore
local C=package.loaded[prefix.."collision"]
C.behavior=function()return 0 end
C.inBounds=function()return true end
C.isSurfable=function()return shore end
local bg=package.loaded[prefix.."battle.bg"]
bg.resolveFromBehavior=function()return env end
bg.TERRAIN={PLAIN=0,GRASS=1,SAND=2,CAVE=3,MOUNTAIN=4,BUILDING=5,POND=6,WATER=7,UNDERWATER=8}
local places={
  {"FR_ROUTE_1","route",1},{"FR_VIRIDIAN_FOREST","forest",1},
  {"FR_SEAFOAM_ISLANDS_B4F","cave",3},{"RU_ROUTE112","mountain",4},
  {"EM_ROUTE109","beach",2,true},{"EM_ROUTE124","ocean",7},
  {"FR_VERMILION_CITY","harbor",0,true,2},{"FR_SAFFRON_CITY","urban",0,false,2},
  {"FR_OAKS_LAB","indoor",5},{"FR_POWER_PLANT","industrial",5},
  {"EM_ROUTE111","desert",2},{"EM_MAGMA_HIDEOUT_1F","volcanic",3},
  {"RU_UNDERWATER_ROUTE124","underwater",8},{"EM_ANCIENT_TOMB","ruins",3},
}
for _,row in ipairs(places) do
  local id=row[1]
  env,shore=row[3],row[4]
  local s={session={map=id},game={data={maps={[id]={mapType=row[5]}}}}}
  assert(venue.theme(s)==row[2],id)
  if row[3]~=8 then assert(venue.theme(s,{})=="harbor",id) end
end
print("PASS all environment selectors and fishing")
local theme
venue.theme=function()return theme end
local function setup(n,id,seed,radius)
  local w={actors={},rules={dodge={distance=40}}}
  for i=1,n do
    w.actors[i]={id=i,team=(i==1 or i==3 and n==4) and 1 or 2,r=radius or 6.5,hp=10}
  end
  local s={world=w,session={map="route",modData={field_rush={arenaMode="always"}}},
    foes={{personality=seed}},trainerId=id}
  assert(venue.choose(s,sim,nil,ground,{}),table.concat({profile.id,tostring(id or theme),n,seed}," "))
  local t=s.ground.layout
  assert(t.rating.ok and t.rating.dodges>=3)
  assert(t.columns==24 and t.rows==18 and w.w==384 and w.h==288)
  for j,a in ipairs(w.actors) do
    assert(not sim.wallTime(w,a.x,a.y,0,0,a.r))
    if a.team==1 or id then assert(a.spawnPath and a.spawnPathRadius) end
    for k=1,j-1 do
      local b=w.actors[k]
      assert((a.x-b.x)^2+(a.y-b.y)^2>=(a.r+b.r+4)^2)
    end
  end
  return s
end
local function signature(t)
  local cells={}
  for i=0,t.columns*t.rows-1 do cells[i+1]=t.blocks[i] or t.floor[i] end
  return table.concat(cells,",")
end
local function checkTerrain(s,name)
  local g=s.ground
  local t=g.layout
  local grass,water,area,stumps,stairs,north,south=0,0,0,0,0,0,0
  for k=0,t.rows*t.columns-1 do
    local x,y=k%t.columns,math.floor(k/t.columns)
    local edge=x==0 or x==t.columns-1 or y==0 or y==t.rows-1
    local b,f=t.blocks[k],t.floor[k]
    if edge then assert(b) end
    if b=="rock" then assert(f~="water" and f~="deep") end
    if name=="forest" then
      if edge then assert(b=="tree") end
      assert(not b or b=="tree" or b=="stump")
      if b=="stump" then stumps=stumps+1 end
    elseif name=="urban" then
      assert(edge or not b)
      assert(f=="paving" or f=="meadow")
    elseif name=="mountain" then
      assert(not edge or b=="cliff")
      if f=="stairs" then
        assert(g.passable[k] and g.passable[k-t.columns] and g.passable[k+t.columns])
        stairs=stairs+1
      end
    elseif name=="ocean" and f=="sand" then
      assert(not b and (y<=6 or y>=12))
      if y<9 then north=north+1 else south=south+1 end
    elseif name=="underwater" or name=="beach" then
      assert(f~="plank")
    end
    if g.passable[k] then
      area=area+1
      if f=="grass" then grass=grass+1 end
      if g.water[k] then water=water+1 end
    end
  end
  for _,site in ipairs(t.cover) do
    if site.kind=="stone" then
      for y=math.floor((site.y-19)/16),math.floor((site.y+10)/16) do
        for x=math.floor((site.x-13)/16),math.floor((site.x+13)/16) do
          local f=t.floor[y*t.columns+x]
          assert(f~="water" and f~="deep",name.." boulder over water")
        end
      end
    end
  end
  if name=="urban" or name=="harbor" or name=="forest" then assert(#t.cover==0) end
  if name=="route" then assert(grass>0 and grass<150) end
  if name=="forest" then assert(grass>150 and stumps>0) end
  if name=="mountain" then assert(stairs>=8) end
  if name=="ocean" then assert(north>=16 and south>=16) end
  if name=="underwater" then assert(water/area>=.38 and water/area<=.62) end
end
-- Check the private Papermon grid against actual movement across every
-- seed. The in-engine sweep separately checks real atlas availability.
package.loaded[prefix.."map"]={}
package.loaded[prefix.."tileset_native"]={ready=function(pair)return pair~=nil end}
local paper=read("papermon_arena")
local catalog=setmetatable({},{__index=function(_,id)return {pair=id} end})
local function checkCoast(t,grid,k,x,y)
  local mid=grid:midAt(x,y)
  if t.floor[k]=="plank" and not t.blocks[k] then
    assert(mid==0x1c6,"missing pier panel")
  elseif t.blocks[k]=="crate" then
    assert(grid.pair=="FR_SSANNE_EXTERIOR" and mid==0x31f,"missing dock cargo")
  elseif t.blocks[k]=="reef" then
    assert(mid==0x110 or mid==0x111 or mid==0x118 or mid==0x119,"missing offshore rock")
    -- The native model sits on the shared corner of four cells.
    local left,top=x-(mid-0x110)%8,y-math.floor((mid-0x110)/8)
    for j=top,top+1 do for i=left,left+1 do
      assert(grid:midAt(i,j)~=0x1c6,"reef overlaps trainer platform")
    end end
  end
  assert(mid~=0x9f,"land boulder at sea")
end
local function checkPaper(stage,supported)
  local t=stage.layout
  local before=signature(t)
  local def,dx,dy=paper({ground=stage,game={data={maps=catalog}}})
  if not supported then assert(not def);return end
  local grid=assert(def.midLayout)
  assert(signature(t)==before)
  assert(grid:collAt(-1,0)==255 and grid:collAt(grid.width,0)==255)
  for k=0,t.rows*t.columns-1 do
    local x,y=k%t.columns+dx,math.floor(k/t.columns)+dy
    local c=grid:collAt(x,y)
    assert(grid:midAt(x,y) and (c~=7)==(stage.passable[k]==true))
    if not t.leader and (t.theme=="ocean" or t.theme=="harbor") then
      checkCoast(t,grid,k,x,y)
    end
    -- The seabed uses a dry cave mesh under RTC's trench layer.
    local wet=t.theme~="underwater" and stage.water[k]==true
    assert((c==0x29)==wet and (grid:elevAt(x,y)==1)==wet)
  end
end
local count,fallback=0,0
for name in pairs(layout.themes) do
  theme=name
  local a,b=setup(2,nil,41),setup(2,nil,41)
  assert(signature(a.ground.layout)==signature(b.ground.layout))
  local distinct={}
  for seed=1,48 do for n=2,4 do
    local s=setup(n,nil,seed*359,seed%2==0 and 6.5 or 11)
    if s.ground.layout.plain then fallback=fallback+1 else checkTerrain(s,name) end
    checkPaper(s.ground,true)
    distinct[signature(s.ground.layout)]=true
    count=count+1
  end end
  local variants=0
  for _ in pairs(distinct) do variants=variants+1 end
  assert(variants>24,name)
end
print("PASS layouts",count,"plain fallbacks",fallback)
assert(fallback==0)
-- Force four unsuccessful candidate checks to exercise the bounded retry.
local attempts=0
local original=space.rate
space.rate=function(...)
  attempts=attempts+1
  if attempts<5 then return {ok=false} end
  return original(...)
end
local fallbackStage=setup(2,nil,400)
assert(fallbackStage.ground.layout.plain and attempts==5)
space.rate=original
print("PASS bounded retries and clear fallback")
local leaders={}
for _,game in ipairs({"firered","leafgreen","ruby","sapphire","emerald"}) do
  profile.id=game
  local kanto=game=="firered" or game=="leafgreen"
  local ids=kanto and {414,415,416,417,418,419,420,350} or {265,266,267,268,269,270,271,272}
  if game=="emerald" then for id=770,801 do ids[#ids+1]=id end end
  for _,id in ipairs(ids) do
    local leader=assert(layout.leader(game,id))
    local n=(leader=="twins" or game=="emerald" and id>=770) and 4 or 2
    local a,b=setup(n,id,1),setup(n,id,99,11)
    assert(a.ground.layout.leader==leader and signature(a.ground.layout)==signature(b.ground.layout))
    checkPaper(a.ground,kanto)
    if leader=="misty" then
      local g=a.ground
      for _,body in ipairs({g.trainer,g.rival}) do
        local x,y=math.floor(body.x/16),math.floor(body.y/16)
        for j=0,1 do for i=-1,1 do
          local k=(y+(body==g.trainer and j or -j))*g.columns+x+i
          assert(g.layout.floor[k]=="tile" and g.passable[k] and not g.water[k])
        end end
      end
      assert(g.layout.floor[g.rows/2*g.columns+g.columns/2]=="plank")
    end
    leaders[leader]=true
  end
end
for name in pairs(layout.courts) do assert(leaders[name],name) end
assert(not layout.leader("emerald",335) and not layout.leader("ruby",414))
assert(not layout.leader("firered",348) and not layout.leader("leafgreen",349))
print("PASS leaders, rematches and unrelated trainer IDs")
local s=setup(2,nil,1)
local w,g=s.world,s.ground
local y=w.h/2
w.walls={{x=0,y=0,w=w.w,h=y-9},{x=0,y=y+9,w=w.w,h=y-9}}
assert(not space.rate(g,w,sim,ground).ok)
w.walls={{x=w.w/2-8,y=0,w=16,h=w.h}}
assert(not space.rate(g,w,sim,ground).ok)
w.walls={{x=w.w/2-8,y=0,w=16,h=y},{x=w.w/2-8,y=y+16,w=16,h=y-16}}
w.solidBodies={}
assert(space.rate(g,w,sim,ground).reason=="bottleneck")
w.walls,w.solidBodies={},{}
assert(space.rate(g,w,sim,ground).ok)
print("PASS corridor, bottleneck, disconnected rooms and open ground")

-- Both sides have open, highly ranked landing tiles. A narrow fence face
-- between them is the only obstruction. An endpoint check alone will fail.
local trainer={x=40,y=56,r=6,trainerCrossing=true}
local lead={x=120,y=56,r=6,hp=10,team=1}
local wild={r=6,hp=10,team=2,withdrawn=true}
local field={columns=12,rows=8,passable={},trainer=trainer,noSpawn={},water={}}
for i=0,95 do field.passable[i]=true end
local world={w=192,h=128,walls={{x=79,y=0,w=1,h=128}},solidBodies={trainer},actors={lead,wild}}
local function path(actor,from)
  local nodes=assert(actor.spawnPath)
  assert(nodes[1].x==from.x and nodes[1].y==from.y)
  assert(nodes[#nodes].x==actor.x and nodes[#nodes].y==actor.y)
  for j=2,#nodes do
    local a,b=nodes[j-1],nodes[j]
    assert(not ground.walkBlocked(world,a.x,a.y,b.x-a.x,b.y-a.y,from.r,sim))
  end
end
assert(ground.placeLead(field,world,lead,120,56,sim) and lead.x<79)
path(lead,trainer)
wild.withdrawn=nil
local function preferFarSide(x,y)return (x-120)^2+(y-56)^2 end
assert(ground.placeWild(field,world,wild,sim,nil,preferFarSide) and wild.x<79)
path(wild,lead)
world.walls={}
for j=0,7 do field.noSpawn[j*12+5]=true end
assert(ground.placeWild(field,world,wild,sim,nil,preferFarSide) and wild.x<80)
wild.withdrawn=true
field.water,field.noSpawn=field.noSpawn,{}
assert(ground.placeLead(field,world,lead,120,56,sim) and lead.x<80)
field.surfing=true
assert(ground.placeLead(field,world,lead,120,56,sim) and lead.x==120)
path(lead,trainer)
-- Only the trainer's cell is legal. A send-out must fail safely.
field.passable={[3*12+2]=true}
assert(not ground.placeLead(field,world,lead,120,56,sim))
print("PASS reachable send-outs, wild spawns, restricted tiles and surf access")

-- The original pair is too close together. Automatic may adjust the
-- opening once. Field only and scripted encounters must not.
local function closePair(mode,special)
  local t={x=88,y=88,r=6,trainerCrossing=true}
  local a={x=120,y=88,r=6,team=1,hp=10,id=1}
  local b={x=136,y=88,r=6,team=2,hp=10,id=2}
  local g={columns=16,rows=14,passable={},trainer=t}
  for i=0,16*14-1 do g.passable[i]=true end
  local w={w=256,h=224,actors={a,b},walls={},solidBodies={t},rules={dodge={distance=40}}}
  local s={ground=g,world=w,method="step",special=special,foes={{}},
    session={map="route",modData={field_rush={arenaMode=mode}}}}
  local calls=0
  local function retry()
    calls=calls+1
    assert(g.openingRank and not g.openingRank(a,184,88,0))
    b.withdrawn=true
    assert(ground.placeLead(g,w,a,120,88,sim))
    b.withdrawn=nil
    assert(ground.placeWild(g,w,b,sim,nil,function(x,y)return (x-136)^2+(y-88)^2 end))
    return true
  end
  assert(venue.choose(s,sim,nil,ground,{},function()return true end,retry))
  assert(not g.openingRank)
  if mode=="field" then assert(calls==0 and not s.ground.layout and not s.fieldRating)
  elseif special then assert(calls==0 and s.ground.layout)
  else
    assert(calls==1 and not s.ground.layout and s.initialFieldRating.reason=="point blank")
    assert(s.fieldRating.ok and s.fieldRating.gap>=32)
    assert(a.spawnPath[1].x==t.x and b.spawnPath[1].x==a.x)
  end
end
theme="route"
closePair("auto")
closePair("field")
closePair("auto",true)
print("PASS nearby opening retry and preservation of explicit or scripted placement")

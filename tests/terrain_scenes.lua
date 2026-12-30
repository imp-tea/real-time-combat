-- Stage the same patch of Route 8 at different points in a fight. These
-- are the surface grid and obstacle callbacks used by the combat simulation.
return function(s,place,shot)
  local w,grid=s.world,s.surfaces
  local a,b=w.actors[1],w.actors[2]
  place(a,37.8,5.6);place(b,42.2,4.6)
  a.facing,b.facing=2,6
  s.age=s.age+5
  local x,y=(a.x+b.x)/2,(a.y+b.y)/2
  -- Use the normal landing and hit rules, with no actors inside the radius.
  local function module(name)
    return assert(love.filesystem.load("mods/field_rush/"..name..".lua"))()
  end
  local sim,rock=module("kernel").sim,module("rock_terrain")
  local function stepRock()
    rock.step(w,sim)
    -- Hold the settled frame, after the impact chips have faded.
    s.vfx:update(2)
    w.effects={}
  end
  local tomb=assert(w.library.moves["027:MOVE_ROCK_TOMB"])
  local cast={groundX=x,groundY=y,dx=1,dy=0,facing=2,key=tomb.id}
  w.placeGround(a,cast,tomb)
  w.time=assert(w.groundMarks[1]).landsAt
  stepRock()
  local stone=w.solidBodies[#w.solidBodies]
  assert(stone and stone.breakable and stone.x==x and stone.hp==2,"Rock Tomb did not land")
  shot("boulders")
  local scratch=assert(w.library.moves["004:MOVE_SCRATCH"])
  assert(w.hitObstacle(stone,scratch,{}) and stone.hp==1)
  stepRock()
  shot("cracked")
  assert(w.hitObstacle(stone,scratch,{}) and stone.hp==0)
  stepRock()
  for _,pair in ipairs({{"087:MOVE_SHEER_COLD","ice"},
      {"003:MOVE_FRENZY_PLANT","hedge"},{"104:MOVE_ROCK_SLIDE","stone"}}) do
    local recipe=assert(w.library.moves[pair[1]],pair[1])
    local n=#w.solidBodies
    w.placeCover({key=recipe.id,dx=0,dy=1},recipe,x,y,x,y)
    assert(#w.solidBodies>n and w.solidBodies[n+1].material==pair[2],pair[1])
    w.time=w.time+.65
    stepRock()
    shot("cover-"..pair[2])
    w.time=w.time+8
    stepRock()
    assert(#w.solidBodies==n)
  end
  grid:depositSludge(x-12,y,17,b,w.time+2,904)
  grid:webPatch(x+17,y+2,16)
  assert(grid:at(x-12,y).sludge and grid.webCount>0)
  shot("sludge-web")
  grid:clearWeb(x,y,50)
  grid:heat(x,y,44,a,900,0)
  s.vfx:update(2)
  grid:wet(x-13,y-5,14,true)
  grid:wet(x+5,y+2,15,true)
  grid:wet(x+21,y-8,9,true)
  grid:wet(x-16,y+15,6,true)
  w.time=w.time+.35
  assert(grid:wetAt(x,y))
  shot("puddles")
  grid:freeze(x,y,42,a,0)
  assert(grid:iceAt(x,y) and not grid:wetAt(x,y))
  shot("ice")
  grid:heat(x,y,44,a,901,0)
  assert(grid:wetAt(x,y))
  grid:heat(x,y,44,a,902,0)
  s.vfx:update(2)
  grid:plant(x-14,y-5,a,17)
  grid:plant(x+8,y+4,a,19)
  grid:plant(x+20,y-7,a,10)
  assert(grid:at(x,y).grassTeam==a.team)
  shot("planted")
  assert(grid:heat(x-7,y,17,a,903,1))
  for _=1,24 do grid:step(1/120) end
  assert(grid:burningAt(x,y))
  shot("burning")
end

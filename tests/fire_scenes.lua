-- Use the Route 12 boardwalk, then exaggerate the rise for RTC.
-- The stress case changes the projected support heights, not the map.
return function(s,place,shot,attack,measure,api,ctx)
  local w=s.world
  local a,b=w.actors[1],w.actors[2]
  local function cast()
    s.age=s.age+5
    local group={id=19}
    local length=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
    local dx,dy=(b.x-a.x)/length,(b.y-a.y)/length
    w.projectiles={}
    for i=1,15 do
      local d=i*length/16
      local p=attack("004:MOVE_FLAMETHROWER",a.x+dx*d,a.y-8+dy*d)
      p.attack,p.shot,p.distance,p.dx,p.dy,p.range=group,i,d,dx,dy,length
      w.projectiles[i]=p
    end
    for _=1,14 do w.afterStep(1/60) end
    assert(#s.flameFields==1)
  end
  local function cool()
    w.projectiles={}
    for _=1,40 do w.afterStep(1/60) end
    assert(not s.flameFields)
  end
  local function check(name)
    shot(name)
    local trace={}
    local pixels=measure(false,trace)
    -- A hole or a one-column step in the middle of this jet indicates
    -- the plume is still following individual cliff treads.
    local first,previous,largest,missing=nil,nil,0,0
    for x=math.floor(ctx.width*.18)*2,ctx.width*.64,2 do
      local col=trace[x]
      if col then
        local y=col.sum/col.n
        if previous then largest=math.max(largest,math.abs(y-previous)) end
        first,previous=first or y,y
      else missing=missing+1 end
    end
    print("Jet",name,pixels,missing,largest/ctx.height)
    assert(pixels>500 and missing==0,name.." has a gap")
    assert(largest<ctx.height*.06,name.." jumped at the edge")
    if name~="boardwalk" then
      assert(previous-first>ctx.height*.1,name.." ignored the drop")
    end
  end
  a.facing,b.facing=2,6
  place(a,8,103);place(b,12,104.5)
  cast()
  check("boardwalk")
  cool()
  place(a,8.5,42);place(b,12.5,42)
  local project=api.project
  api.project=function(x,y,lift)
    return project(x,y,(lift or 0)+(x<10.5 and 2 or 0))
  end
  cast()
  check("cliff")
  w.projectiles={}
  for _=1,4 do w.afterStep(1/60) end
  check("cliff-wake")
  cool()
  -- Multiple grounded inlets share a texture, including a ring's lower
  -- edge. Its light stays on the treads underneath the fire.
  local saved=w.combatZones
  w.combatZones={{kind="fire_ring",cast={id=20},x=(a.x+b.x)/2,y=a.y-8,emitterY=-8,radius=21,age=.18}}
  for _=1,12 do w.afterStep(1/60) end
  assert(#s.flameFields==1 and s.flameFields[1].lights)
  shot("cliff-ring")
  assert(measure()>100,"missing fire ring")
  w.combatZones=saved
  cool()
  api.project=project
end

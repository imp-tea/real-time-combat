-- Route 12. Capture only real map elevations. The artificial drop below
-- is for measurements of the isolated plume, never for the fighters.
return function(s,place,shot,attack,measure,api,ctx,isolated)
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
  local function check(name,steep)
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
    if steep then
      assert(previous-first>ctx.height*.1,name.." ignored the drop")
    end
  end
  -- Compare Squirtle's opaque pixels relative to the projected feet, in
  -- native pixels. Transparent ripples and shadows don't count as feet.
  local function pose(name,x,bx,y,wet)
    place(a,x,y);place(b,bx,y)
    s.age=s.age+5
    assert(a.waterBlend==0 and b.waterBlend==wet,"stale water state")
    shot(name)
    -- The lock brackets can overlap the ripples below the waterline.
    local target=a.lockTarget
    a.lockTarget=nil
    local data=isolated(function(part)
      return part.combatant and part.x==bx*16
    end)
    a.lockTarget=target
    local _,deck=s.paintCamera.project(x,y)
    local u,v,tile=s.paintCamera.project(bx,y)
    if wet==0 then assert(math.abs(v-deck)<.001,"uneven deck")
    else assert(v>deck,"expected lower water") end
    local cx,cy,scale=u*ctx.width,v*ctx.height,tile*ctx.height/16
    local top,bottom
    local atSurface=0
    for row=math.floor(cy-24*scale),math.floor(cy+6*scale) do
      for col=math.floor(cx-16*scale),math.floor(cx+16*scale),2 do
        local _,_,_,alpha=data:getPixel(col,row)
        if alpha==1 then
          top,bottom=top or row,row+1
          if row>=cy-2*scale then atSurface=atSurface+1 end
        end
      end
    end
    data:release()
    assert(top,"missing fighter")
    return (top-cy)/scale,(bottom-cy)/scale,atSurface
  end
  a.facing,b.facing=2,6
  place(a,8,103);place(b,12,104.5)
  cast()
  shot("boardwalk")
  check("boardwalk")
  cool()
  local wetTop,wetBottom,open=pose("open-water",8,10.5,44,1)
  local behindTop,_,covered=pose("behind-dock",9,12,41,1)
  local top,bottom=pose("dock",9,12,42,0)
  print("Squirtle bounds",top,bottom,wetTop,wetBottom,"waterline pixels",open,covered)
  -- Side-on Squirtle has a 19-pixel idle pose, including two pixels
  -- below the foot anchor. The bob can expose one extra row.
  local hidden=(bottom-top)-(wetBottom-wetTop)
  assert(wetTop-top>1.5 and wetTop-top<3.5,"expected a small dip")
  assert(math.abs(wetBottom)<.5 and hidden>3.5 and hidden<5.5,"waterline missed feet")
  -- The gaps between planks can expose part of the lowest row.
  assert(math.abs(wetTop-behindTop)<.5 and covered<open*.85,"dock did not occlude the waterline")
  place(a,8.5,42);place(b,12.5,42)
  assert(a.waterBlend==0 and b.waterBlend==0)
  cast()
  shot("dock-flames")
  check("dock")
  local project=api.project
  api.project=function(x,y,lift)
    return project(x,y,(lift or 0)+(x<10.5 and 2 or 0))
  end
  check("cliff",true)
  w.projectiles={}
  for _=1,4 do w.afterStep(1/60) end
  check("cliff-wake",true)
  cool()
  -- Multiple grounded inlets share a texture, including a ring's lower
  -- edge. Its light stays on the treads underneath the fire.
  local saved=w.combatZones
  w.combatZones={{kind="fire_ring",cast={id=20},x=(a.x+b.x)/2,y=a.y-8,emitterY=-8,radius=21,age=.18}}
  for _=1,12 do w.afterStep(1/60) end
  assert(#s.flameFields==1 and s.flameFields[1].lights)
  assert(measure()>100,"missing fire ring")
  api.project=project
  shot("dock-ring")
  w.combatZones=saved
  cool()
end

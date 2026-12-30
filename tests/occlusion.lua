-- Run in the disposable FireRed profile with --with-mod papermon-*.zip.
return function(game,U,out)
  local g=love.graphics
  local bind=g.setCanvas
  local pipes=require("src.render.Pipelines")
  local pipeline=pipes.worldPipeline()
  local draw=pipes.drawWorld
  local session=game.session
  local api=assert(game.mods.exports.papermon,"Papermon required").battle
  local case=os.getenv("RTB_CASE")
  local cover=case=="cover" or case=="surfaces" or case=="ridge" or case=="shore" or case=="crowd"
  local bridge=session.map=="FR_ROUTE_12"
  assert((bridge or session.map=="FR_ROUTE_1" or session.map=="FR_ROUTE_8") and pipeline=="papermon:hd")
  -- Exercise cleanup even when a view throws before it can return a canvas.
  local newDepth=assert(love.filesystem.load("mods/field_rush/papermon_depth.lua"))()
  for _,version in ipairs({"1.14.1","1.14.2","1.15.0","1.15.1","1.15.2"}) do
    local observer=newDepth(version)
    local observed=false
    local function fail()
      observed=g.setCanvas~=bind
      error("failed battle draw")
    end
    assert(not pcall(observer.view,observer,{draw=fail}) and observed and g.setCanvas==bind,version)
  end
  local future=newDepth("unknown")
  local image,extra=future:view({draw=function()
    assert(g.setCanvas==bind)
    return "colour","additional result"
  end})
  assert(image=="colour" and extra==nil)
  -- A future version with the optional accessor must work immediately,
  -- even when its internal renderer has never been inspected by RTC.
  local colour,texture,scale=future:view({
    draw=function() assert(g.setCanvas==bind);return "scene" end,
    depth=function() return "texture",.021 end,
  })
  assert(colour=="scene" and texture=="texture" and scale==.021)
  local original=api.draw
  api.draw=function(...)
    if api.depth then assert(g.setCanvas==bind,"observed a view with a depth accessor") end
    return original(...)
  end
  session.modData.field_rush=session.modData.field_rush or {}
  session.modData.field_rush.arenaMode="field"
  assert(require("src.core.game3.battle_bridge").startWild(nil,game,{species=cover and 7 or 19,level=cover and 45 or 4},{}))
  local s=assert(out.active)
  for _=1,300 do
    if s.world.time>0 then break end
    if s.introPrompt then
      game:keypressed("z");U.wait(3);game:keyreleased("z");U.wait(3)
    else U.wait(2) end
  end
  assert(s.world.time>0 and s.paintCamera.depth,"no battle depth")
  local stage=s.ground
  local ground=assert(love.filesystem.load("mods/field_rush/ground.lua"))()
  local water=assert(love.filesystem.load("mods/field_rush/water.lua"))()
  local function place(a,x,y)
    assert(stage.passable[(math.floor(y+.5)-stage.oy/16)*stage.columns+math.floor(x+.5)-stage.ox/16])
    a.x=(x+.5)*16-stage.ox
    a.y=(y+.5)*16-stage.oy
    -- These are instant placements. No movement ticks run to finish a
    -- shoreline crossing, so initialize the same way as a fresh spawn.
    if a.waterBlend~=nil then
      a.waterBlend=nil
      water.sync(a,ground.inWater(stage,a.x,a.y))
    end
  end
  local depth=api.depth
  local function unavailable() end
  local function shot(name)
    assert(U.still(game,os.getenv("RTB_OUT").."/"..name..".png"))
    assert(g.setCanvas==bind and out.active==s and s.paintCamera.paper and not s.failed)
    assert(not not s.paintCamera.depth==(api.depth~=unavailable))
  end

  -- Count surviving pixels of a solid patch through each render pass.
  -- Nothing in the field has this colour. Only the test reads pixels back.
  local camera=s.paintCamera
  local ctx={game=game,width=camera.width,height=camera.height,vw=s.fieldCanvas.width,vh=s.fieldCanvas.height}
  local a,b=s.world.actors[1],s.world.actors[2]
  local function pixels(kind)
    local body=kind=="fighter"
    local collect=s.frame.collectActors
    s.frame.collectActors=function(list,project,drop)
      if kind=="attack" then
        -- Keep the real attack's geometry, render order and depth path.
        -- Replace only its ink so every pixel is easy to identify.
        collect(list,project,drop)
        for _,part in ipairs(list) do
          if part.footY then
            part.draw=function(self,cx,cy)
              g.setColor(1,0,1,1)
              g.translate(self.x+8-cx,self.y+8-cy)
              local dx,dy=self.rayX or 0,self.rayY or 0
              if self.rayX then g.rotate(math.atan2(dy,dx)) end
              g.rectangle("fill",-4,-3,math.sqrt(dx*dx+dy*dy)+8,6)
            end
          end
        end
        return
      end
      local x,y=a.x+stage.ox,a.y+stage.oy
      local radius=bridge and 1 or 6
      list[2]={x=x-8,y=y-8,i=2,kind=kind,combatant=body,draw=function(_,cx,cy)
        g.setColor(1,0,1,1)
        g.rectangle("fill",x-cx-radius,y-cy-(body and 14 or radius),radius*2,body and 14 or radius*2)
      end}
    end
    local image=assert(pipes.drawWorld(pipeline,ctx))
    s.frame.collectActors=collect
    assert(g.setCanvas==bind)
    local data=image:newImageData()
    local w,h=data:getDimensions()
    local count,left,rows=0,0,0
    for y=0,h-1,2 do
      for x=0,w-1,2 do
        local r,green,blue=data:getPixel(x,y)
        if r>.97 and green<.03 and blue>.97 then
          count=count+1
          if x<w/2 then left=left+1 end
          rows=rows+y+.5
        end
      end
    end
    data:release()
    return count,left,count-left,rows/math.max(1,count)/h
  end
  local function compare(name,x,y,bx,by)
    place(a,x,y);place(b,bx,by)
    s.age=s.age+5 -- settle the camera without advancing the simulation
    api.depth=unavailable
    shot(name.."-before")
    local base,ground=pixels("fighter"),pixels("combat_ground")
    assert(base>100 and ground>100)
    api.depth=depth
    shot(name)
    local body,floor=pixels("fighter")/base,pixels("combat_ground")/ground
    assert(pixels("aim_indicator")/ground>.98,"aim indicator hidden")
    print("Visible fraction",name,body,floor)
    return body,floor
  end
  local w=s.world
  local beams,shots=w.beams,w.projectiles
  local function attack(key,x,y)
    assert(w.library.moves[key],key)
    return {key=key,x=x,y=y,owner=1,dx=1,dy=0,age=.11,duration=.36,attack={},
      length=b.x-a.x,distance=x-a.x,range=b.x-a.x,shot=1,facing=2,groundOffset=8}
  end
  if case=="shore" or case=="crowd" then
    dofile(os.getenv("RTB_PREPARE"):gsub("prepare.lua$",case..".lua"))(game,U,s,place)
  elseif cover then
    -- Preserve the real depth buffer, but measure selected actors alone
    -- against a transparent colour canvas. Leave the game captures intact.
    local clear=g.newCanvas(ctx.width,ctx.height,{dpiscale=1})
    g.push("all")
    g.setCanvas(clear)
    g.clear(0,0,0,0)
    g.pop()
    local function isolated(include)
      local view,collect=api.draw,s.frame.collectActors
      api.draw=function(...) assert(view(...));return clear end
      s.frame.collectActors=function(list,project,drop)
        local all={}
        collect(all,project,drop)
        for i=#list,1,-1 do list[i]=nil end
        for _,part in ipairs(all) do
          if include(part) then list[#list+1]=part end
        end
      end
      local image=assert(pipes.drawWorld(pipeline,ctx))
      api.draw,s.frame.collectActors=view,collect
      return image:newImageData()
    end
    local function measure(onlyDrops,trace)
      local data=isolated(function(part)
        if part.plume or part.onTerrain or part.trail or part.rayX or (s.ball and part.footY) then
          if onlyDrops then
            local paint=part.draw
            part.draw=function(...)
              g.push("all")
              g.setColorMask(false,false,false,false)
              paint(...)
              g.pop()
            end
          end
          return true
        end
      end)
      local n=0
      for y=0,ctx.height-1,2 do
        for x=0,ctx.width-1,2 do
          local r,g,b=data:getPixel(x,y)
          if r+g+b>.05 then
            n=n+1
            if trace then
              local col=trace[x] or {sum=0,n=0}
              col.sum,col.n=col.sum+y,col.n+1
              trace[x]=col
            end
          end
        end
      end
      data:release()
      return n
    end
    local function compareCover(name,kind)
      local water=kind=="water"
      api.depth=unavailable;shot(name.."-before")
      local base,drops=measure(),water and measure(true)
      api.depth=depth;shot(name)
      local shown,spray=measure(),water and measure(true)
      print("Cover",name,base,shown,drops,spray)
      assert(base>100 and shown>base*.05,name.." disappeared")
      if kind=="open" then
        assert(shown>base*.95,name.." clipped on the open path")
      else
        assert(shown<base*.95,name.." drew over foreground scenery")
      end
      if water then
        assert(drops>50 and spray>drops*.05 and spray<drops*.95,name.." spray failed depth test")
      end
    end
    -- Build a single cast with the normal flame solver. A flame coming
    -- towards the camera should still reach the near end of the path.
    local function fire(dx,dy,name,kind)
      s.age=s.age+5
      local cast={id=19}
      w.projectiles={}
      for i=1,15 do
        local p=attack("004:MOVE_FLAMETHROWER",a.x+dx*i,a.y-8+dy*i)
        p.dx,p.dy,p.distance,p.range=dx/6,dy/6,i*6,96
        p.attack,p.shot=cast,i
        w.projectiles[i]=p
      end
      for i=1,14 do w.afterStep(1/60) end
      assert(#s.flameFields==1)
      compareCover(name,kind)
      w.projectiles={}
      for i=1,40 do w.afterStep(1/60) end
    end
    if case=="surfaces" then
      dofile(os.getenv("RTB_PREPARE"):gsub("prepare.lua$","terrain_scenes.lua"))(s,place,shot,isolated)
    elseif case=="ridge" then
      dofile(os.getenv("RTB_PREPARE"):gsub("prepare.lua$","fire_scenes.lua"))(
        s,place,shot,attack,measure,api,ctx,isolated)
    else
      place(a,12,17);place(b,12,24)
      fire(0,6,"flames-open","open")
      place(a,7,23.1);place(b,13,22)
      fire(6,-.85,"flames")
      -- Travel far enough that the centre of the texture lags behind
      -- the live projectile. Only the live shot should anchor the pose.
      local blast=attack("004:MOVE_FIRE_BLAST",a.x,a.y-8)
      w.projectiles={blast}
      for i=1,14 do
        blast.x,blast.distance=a.x+4*i,4*i
        w.afterStep(1/60)
      end
      local parts={}
      s.frame.collectActors(parts,api.project)
      local anchored=false
      for _,part in ipairs(parts) do
        if part.footY and math.abs(part.x+8-stage.ox-blast.x)<.01
            and math.abs(part.footY+8-stage.oy-a.y)<.01 then anchored=true end
      end
      assert(anchored,"Fire Blast lost the projectile's ground position")
      shot("fire-blast")
      w.projectiles={}
      for _=1,40 do w.afterStep(1/60) end
      local water={}
      place(a,7,22);place(b,13,21);s.age=s.age+5
      for i=-6,6 do
        local angle=i*.085
        local p=attack("009:MOVE_HYDRO_PUMP",a.x+48+math.sin(angle)*76,a.y+8+(math.cos(angle)-1)*76)
        p.shot,p.water,p.attack,p.distance=i+7,true,water,76
        p.dx,p.dy=math.sin(angle),math.cos(angle)
        w.projectiles[#w.projectiles+1]=p
      end
      compareCover("wave","water")
      s.vfx.splashes={{name="HYDRO_PUMP",first=w.projectiles[1],last=w.projectiles[#w.projectiles],age=.06}}
      w.projectiles={}
      compareCover("splash","water")
      s.vfx.splashes={}
      for i=1,4 do
        local p=attack("007:MOVE_WATER_GUN",a.x+18*i,a.y+14)
        s.vfx.splashes[i]={name="WATER_GUN",x=p.x,y=p.y,lift=8,shot=p,
          dx=0,dy=1,span=48,age=.105}
      end
      compareCover("spray","water")
      s.vfx.splashes={}
      local red=stage.trainer
      local x,y,path=red.x,red.y,red.path
      red.path=nil
      s.transfer={actor=a,trainer=red,mode="send",side=-1,duration=.9,time=.295}
      -- The hand is seven tiles closer than the landing. Using the
      -- landing depth for the whole curve hides the start of this throw.
      place(red,12,24);place(b,14,24);place(a,12,17)
      s.age=s.age+5
      compareCover("throw-open","open")
      place(red,12.1,24.35);place(b,14,22);place(a,7,24.35)
      s.age=s.age+5
      compareCover("throw")
      s.transfer.mode,s.transfer.duration,s.transfer.time="recall",.7,.675
      compareCover("recall")
      s.transfer=nil
      place(a,14,22);place(b,7,24.35)
      s.ball={itemId=4,start=s.age-.15,actor=b}
      compareCover("ball")
      s.ball=nil
      red.x,red.y,red.path=x,y,path
    end
    clear:release()
  elseif bridge then
    -- Measure the position of a two-pixel mark on each shoulder of
    -- the raised boardwalk, including the fractional transition to water.
    place(b,12,44)
    for _,x in ipairs({9,9.25,9.75,10}) do
      place(a,x,44)
      s.age=s.age+5
      local n,_,_,centre=pixels("aim_indicator")
      local _,v,tile=s.paintCamera.project(x,44)
      print("Bridge error in tiles",x,math.abs(centre-v)/tile)
      assert(n>4 and math.abs(centre-v)<tile*.045,"terrain projection drift")
    end
    place(a,8,44);place(b,11,44)
    s.age=s.age+5
    w.beams={attack("009:MOVE_ICE_BEAM",a.x,a.y-8)}
    shot("bridge")
    -- Kanto's route decks are shallow. Stress a sudden two-tile drop
    -- with the same projection, moving the patch so its mesh is rebuilt.
    local project=api.project
    api.project=function(x,y,lift)
      return project(x,y,(lift or 0)+(y<42.5 and 2 or 0))
    end
    place(b,12,42)
    for _,y in ipairs({42.375,42.625}) do
      place(a,10,y)
      s.age=s.age+5
      local n,_,_,centre=pixels("aim_indicator")
      local _,v,tile=s.paintCamera.project(10,y)
      print("Cliff error in tiles",y,math.abs(centre-v)/tile)
      assert(n>4 and math.abs(centre-v)<tile*.045,"mark stretched over cliff")
    end
    api.project=project
  else
    local open,ground=compare("open",12,21,15,21)
    local canopy,floor=compare("canopy",9,24,11,24)
    local grass=compare("grass",13,25,15,24.5)
    local edge=compare("edge",11.2,24,13,24)
    assert(open>.98 and ground>.98,"open path clipped")
    assert(canopy<.7 and floor<.5,"canopy did not occlude the body and ground")
    assert(grass>.15 and grass<.99,"standing grass should cover only the feet")
    assert(edge>0 and edge<1,"tree edge should cover part of the body")
    -- Freeze real attack records on the same ray. The left half passes
    -- under a tree, the right half crosses open ground.
    place(a,7,24);place(b,14,24)
    s.age=s.age+5
    w.beams={attack("009:MOVE_HYDRO_CANNON",a.x,a.y-8)}
    w.projectiles={}
    local function pair(name)
      api.depth=unavailable;shot(name.."-before")
      local _,covered,open=pixels("attack")
      api.depth=depth;shot(name)
      local _,left,right=pixels("attack")
      print("Visible attack",name,left/covered,right/open)
      assert(covered>30 and open>30 and left<covered*.55 and right>open*.6,"incorrect attack occlusion")
    end
    pair("cannon")
    w.beams={attack("009:MOVE_ICE_BEAM",a.x,a.y-8)}
    pair("beam")
    w.beams={}
    for _,i in ipairs({2,5}) do
      w.projectiles[#w.projectiles+1]=attack("007:MOVE_BUBBLE",a.x+16*i,a.y-8)
    end
    pair("shots")
    -- A beam aimed toward the near edge has a different depth at
    -- either end. Testing the whole strip at the muzzle clips its tail.
    place(a,12,17);place(b,12,24)
    s.age=s.age+5
    local ray=attack("009:MOVE_HYDRO_CANNON",a.x,a.y-8)
    ray.dx,ray.dy,ray.length,ray.facing=0,1,b.y-a.y,0
    w.projectiles,w.beams={},{ray}
    api.depth=unavailable;shot("approach-before")
    local base=pixels("attack")
    api.depth=depth;shot("approach")
    local visible=pixels("attack")
    print("Visible attack","approach",visible/base)
    assert(base>100 and visible>base*.8,"approaching beam cut short")
  end
  w.beams,w.projectiles=beams,shots
  api.draw=original
  s.finish("run");U.wait(100)
  assert(not out.active and not s.failed and draw==pipes.drawWorld and g.setCanvas==bind)
  if depth then assert(not depth(),"stale depth after returning to the field") end
  print(cover and "PASS Papermon "..case or bridge and "PASS Papermon elevation" or "PASS Papermon scenery occlusion")
end

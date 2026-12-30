-- Run in the disposable FireRed profile with --with-mod papermon-*.zip.
return function(game,U,out)
  local g=love.graphics
  local bind=g.setCanvas
  local pipes=require("src.render.Pipelines")
  local pipeline=pipes.worldPipeline()
  local draw=pipes.drawWorld
  local session=game.session
  local api=assert(game.mods.exports.papermon,"Papermon required").battle
  local bridge=session.map=="FR_ROUTE_12"
  assert((bridge or session.map=="FR_ROUTE_1") and pipeline=="papermon:hd")
  -- Exercise cleanup even when a view throws before it can return a canvas.
  local newDepth=assert(love.filesystem.load("mods/field_rush/papermon_depth.lua"))()
  local observer=newDepth("1.14.1")
  local function fail() error("failed battle draw") end
  assert(not pcall(observer.view,observer,{draw=fail}) and g.setCanvas==bind)
  local future=newDepth("unknown")
  local image,extra=future:view({draw=function()
    assert(g.setCanvas==bind)
    return "colour","additional result"
  end})
  assert(image=="colour" and extra==nil)
  local original=api.draw
  api.draw=function(...)
    if api.depth then assert(g.setCanvas==bind,"observed a view with a depth accessor") end
    return original(...)
  end
  session.modData.field_rush=session.modData.field_rush or {}
  session.modData.field_rush.arenaMode="field"
  assert(require("src.core.game3.battle_bridge").startWild(nil,game,{species=19,level=4},{}))
  local s=assert(out.active)
  for _=1,300 do
    if s.world.time>0 then break end
    if s.introPrompt then
      game:keypressed("z");U.wait(3);game:keyreleased("z");U.wait(3)
    else U.wait(2) end
  end
  assert(s.world.time>0 and s.paintCamera.depth,"no battle depth")
  local stage=s.ground
  local function place(a,x,y)
    assert(stage.passable[(math.floor(y+.5)-stage.oy/16)*stage.columns+math.floor(x+.5)-stage.ox/16])
    a.x=(x+.5)*16-stage.ox
    a.y=(y+.5)*16-stage.oy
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
    s.frame.collectActors=function(list,project)
      if kind=="attack" then
        -- Keep the real attack's geometry, render order and depth path.
        -- Replace only its ink so every pixel is easy to identify.
        collect(list,project)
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
  if bridge then
    -- Measure the position of a two-pixel mark on each shoulder of
    -- the raised boardwalk, including the fractional transition to water.
    place(b,12,44)
    for _,x in ipairs({9,9.25,9.75,10}) do
      place(a,x,44)
      s.age=s.age+5
      local n,_,_,centre=pixels("aim_indicator")
      local _,v,tile=api.project(x,44)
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
      local _,v,tile=api.project(10,y)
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
  print(bridge and "PASS Papermon elevation" or "PASS Papermon scenery occlusion")
end

-- Run in the disposable FireRed profile with --with-mod papermon-*.zip.
return function(game,U,out)
  local g=love.graphics
  local bind=g.setCanvas
  local pipes=require("src.render.Pipelines")
  local pipeline=pipes.worldPipeline()
  local draw=pipes.drawWorld
  local session=game.session
  local api=assert(game.mods.exports.papermon,"Papermon required").battle
  assert(session.map=="FR_ROUTE_1" and pipeline=="papermon:hd")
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
    s.frame.collectActors=function(list)
      local x,y=a.x+stage.ox,a.y+stage.oy
      list[2]={x=x-8,y=y-8,i=2,kind=kind,combatant=body,draw=function(_,cx,cy)
        g.setColor(1,0,1,1)
        g.rectangle("fill",x-cx-6,y-cy-(body and 14 or 6),12,body and 14 or 12)
      end}
    end
    local image=assert(pipes.drawWorld(pipeline,ctx))
    s.frame.collectActors=collect
    assert(g.setCanvas==bind)
    local data=image:newImageData()
    local w,h=data:getDimensions()
    local count=0
    for y=0,h-1,2 do
      for x=0,w-1,2 do
        local r,green,blue=data:getPixel(x,y)
        if r>.97 and green<.03 and blue>.97 then count=count+1 end
      end
    end
    data:release()
    return count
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
  local open,ground=compare("open",12,21,15,21)
  local canopy,floor=compare("canopy",9,24,11,24)
  local grass=compare("grass",13,25,15,24.5)
  local edge=compare("edge",11.2,24,13,24)
  assert(open>.98 and ground>.98,"open path clipped")
  assert(canopy<.7 and floor<.5,"canopy did not occlude the body and ground")
  assert(grass>.15 and grass<.99,"standing grass should cover only the feet")
  assert(edge>0 and edge<1,"tree edge should cover part of the body")
  api.draw=original
  s.finish("run");U.wait(100)
  assert(not out.active and not s.failed and draw==pipes.drawWorld and g.setCanvas==bind)
  if depth then assert(not depth(),"stale depth after returning to the field") end
  print("PASS Papermon scenery occlusion")
end

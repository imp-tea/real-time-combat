-- Native Pewter court and HGSS field battles on a disposable Kanto save.
return function(game,U,out)
  local P=require("src.core.game3.player")
  local Objects=require("src.core.game3.objects")
  local Map=require("src.core.game3.map")
  local Bridge=require("src.core.game3.battle_bridge")
  local Trainers=require("src.core.game3.scripting.trainers")
  local pipes=require("src.render.Pipelines")
  local api=assert(game.mods.exports.papermon.battle)
  local session=game.session
  local id="papermon:hd"
  local original,draw=pipes.level(id),pipes.drawWorld
  session.modData.field_rush=session.modData.field_rush or {}
  local prefs=session.modData.field_rush
  local function shot(tag)
    assert(U.shot(game,os.getenv("RTB_OUT").."/"..tag..".png"))
  end
  local function run(level,gym)
    local tag=(gym and "brock" or "route")..(level==3 and "-hgss" or "-3d")
    prefs.arenaMode=gym and "auto" or "field"
    pipes.setLevel(id,level)
    U.wait(12)
    local x,y,map=P.px,P.py,session.map
    local def=game.data.maps[map]
    local layout=def.midLayout
    shot(tag.."-before")
    local raw,span,frames=api.draw,nil,0
    api.draw=function(x,y,height,...)
      if not gym then
        span=span or height
        assert(height==span,"streamed map resized during a pan")
      end
      frames=frames+1
      return raw(x,y,height,...)
    end
    if gym then
      assert(Bridge.start(nil,game,assert(Trainers.foeFromId(414)),{trainerId=414,npcId=1,done=function()end}))
    else
      assert(Bridge.startWild(nil,game,{species=19,level=4},{}))
    end
    local s=assert(out.active)
    U.wait(25)
    assert(not gym or s.ground.layout.leader=="brock")
    shot(tag.."-intro")
    for i=1,260 do
      if s.world.time>0 then break end
      if s.introPrompt or s.tutorial then game:keypressed("z");U.wait(2);game:keyreleased("z") end
      U.wait(2)
    end
    U.wait(6)
    shot(tag)
    assert(s.world.time>0 and not s.failed,tostring(s.failed))
    assert(s.paintCamera.paper and s.paintCamera.depth and not s.floorCanvas,tag)
    -- Gen 3 Colors adds a presentation pass on newer engines. Exercise it
    -- with the battle view and HUD active, then return to native colors.
    if not gym and love.filesystem.getInfo("src/core/ds/Colors.lua") then
      local colors=require("src.core.ds.Colors")
      if colors.key(3)=="gen3Colors" then
        colors.apply({gen3Colors="og"},3)
        assert(colors.active())
        shot(tag.."-palette")
        colors.reset()
        assert(s.paintCamera.paper and s.paintCamera.depth and not s.failed)
      end
    end
    assert(session.map==map and game.data.maps[map]==def and def.midLayout==layout)
    assert(x==P.px and y==P.py and pipes.level(id)==level)
    for _,a in ipairs(s.world.actors) do
      local u,v=s.paintCamera.project((a.x+s.ground.ox-8)/16,(a.y+s.ground.oy-8)/16)
      assert(u>0 and u<1 and v>0 and v<1)
    end
    local _,_,near=s.paintCamera.project(s.paintCamera.x,s.paintCamera.y+3)
    local _,_,far=s.paintCamera.project(s.paintCamera.x,s.paintCamera.y-3)
    if level==3 then assert(math.abs(near/far-1)<.002) else assert(near>far*1.05) end
    -- Cross both halves of the arena fade and re-enter the same fight.
    local resumed
    s.toField(function() s.resumeCapture(function() resumed=true end) end)
    U.wait(108)
    assert(resumed and s.paintCamera.paper and not s.failed and not s.floorCanvas)
    assert(frames>2)
    s.finish(gym and "win" or "run")
    U.wait(100)
    assert(not out.active and not s.failed and pipes.drawWorld==draw)
    assert(session.map==map and game.data.maps[map]==def and def.midLayout==layout)
    assert(x==P.px and y==P.py and pipes.level(id)==level)
    api.draw=raw
    shot(tag.."-after")
    print("PASS",tag)
  end
  local gym="FR_PEWTER_CITY_GYM"
  Map.load(nil,game,gym,{x=5,y=5,facing="up"})
  local npc=assert(Objects.find(1))
  local x,y=npc.cellX,npc.cellY+1
  Map.load(nil,game,gym,{x=x,y=y,facing="up"})
  session.x,session.y,session.facing=x,y,"up"
  P.cellX,P.cellY,P.px,P.py=x,y,x*16,y*16
  P.targetX,P.targetY,P.facing=x,y,"up"
  U.wait(20)
  run(1,true)
  run(3,true)
  Map.load(nil,game,"FR_ROUTE_1",{x=9,y=18,facing="right"})
  U.wait(20)
  run(1,false)
  run(3,false)
  pipes.setLevel(id,original)
  print("PASS Papermon courts and field cameras")
end

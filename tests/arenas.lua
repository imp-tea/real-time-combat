-- Run from gen3.lua after import and the shared scenario setup. All bridge
-- calls below run on a disposable profile. No native map data is modified.
return function(game,U,profile,out)
  local Bridge=require("src.core.game3.battle_bridge")
  local Trainers=require("src.core.game3.scripting.trainers")
  local View=require("src.core.game3.field_view")
  local P=require("src.core.game3.player")
  local C=require("src.core.game3.collision")
  local session=game.session
  local function tap(k)game:keypressed(k);U.wait(2);game:keyreleased(k);U.wait(2)end
  tap("m");tap("o");tap("up")
  assert(out.book.option==4)
  local prefs=session.modData.field_rush
  tap("right");assert(prefs.arenaMode=="always")
  tap("left");assert(prefs.arenaMode=="auto")
  tap("left");assert(prefs.arenaMode=="field")
  tap("x");tap("x")
  local prior=View.draw
  local x,y,map=P.px,P.py,session.map
  local panX,panY=View.cameraPanX,View.cameraPanY
  local calls
  local function done() calls=calls+1 end
  local function begin(id,double)
    calls=0
    if id then
      local foe=assert(Trainers.foeFromId(id))
      assert(Bridge.start(nil,game,foe,{trainerId=id,double=double,done=done}))
    else
      assert(Bridge.startWild(nil,game,{species=1,level=25},{done=done}))
    end
    for _=1,180 do if out.active then break end;U.wait(1) end
    local s=assert(out.active,"native fallback "..tostring(id))
    U.wait(20)
    assert(out.active==s and not s.failed,tostring(s.failed))
    return s
  end
  local function rendered(s)
    if profile.family=="frlg" and game.mods.exports.papermon then
      return s.paintCamera and s.paintCamera.paper and s.paintCamera.depth and not s.floorCanvas
    end
    return s.floorCanvas and s.paintCamera
  end
  local function play(s)
    for _=1,500 do
      if s.world.time>0 then break end
      if s.introPrompt or s.tutorial then tap("z") end
      U.wait(2)
    end
    assert(s.world.time>0 and not s.failed and rendered(s),tostring(s.failed))
    assert(s.ground.layout.rating.ok and s.world.w==384 and s.world.h==288)
    assert(session.map==map and x==P.px and y==P.py)
    assert(U.shot(game,os.getenv("RTB_OUT").."/arena-"..(s.ground.layout.leader or s.ground.layout.theme)..".png"))
  end
  local function finish(s)
    s.finish(s.wild and "run" or "win")
    U.wait(85)
    assert(out.active==nil and calls==1 and not s.failed,tostring(s.failed))
    assert(View.draw==prior and not s.floorCanvas)
    assert(session.map==map and x==P.px and y==P.py)
    assert(View.cameraPanX==panX and View.cameraPanY==panY)
  end
  local s=begin()
  assert(not s.ground.layout and View.draw==prior)
  finish(s)
  prefs.arenaMode="auto"
  s=begin()
  print("Route",s.fieldRating.reason,s.fieldRating.score,s.fieldRating.area)
  assert(s.fieldRating.ok and not s.ground.layout and View.draw==prior)
  finish(s)
  -- Force an impossible spawn on the current map for one bridge invocation.
  local walkable,water,surf=C.isWalkable,C.isWater,C.isSurfable
  local function closed()return false end
  C.isWalkable,C.isWater,C.isSurfable=closed,closed,closed
  s=begin()
  C.isWalkable,C.isWater,C.isSurfable=walkable,water,surf
  assert(s.fieldRating and not s.fieldRating.ok and s.ground.layout)
  play(s);finish(s)
  prefs.arenaMode="always"
  s=begin()
  assert(not s.fieldRating and not s.ground.layout.leader)
  play(s)
  local function tile(state,material,kind)
    local g=state.ground
    for i,name in pairs(g.layout.floor) do
      if g.passable[i] and name==material then
        local px,py=(i%g.columns+.5)*16,(math.floor(i/g.columns)+.5)*16
        local index=state.surfaces:index(px,py)
        assert(state.world.groundTerrainAt(px,py).kind==kind)
        assert(state.surfaces:baseAt(index)==kind)
        return {x=px,y=py},index
      end
    end
    error("No passable "..material)
  end
  local grass=tile(s,"grass","grass")
  assert(s.world.natureMove(grass):match(":MOVE_STUN_SPORE$"))
  s.surfaces:wet(grass.x,grass.y,12)
  assert(s.world.natureMove(grass):match(":MOVE_BUBBLEBEAM$"))
  -- Leave and re-enter without losing a wet patch, a used portal or cover.
  local back
  s.toField(function()s.resumeCapture(function()back=true end)end)
  U.wait(106)
  assert(back and s.surfaces:wetAt(grass.x,grass.y) and rendered(s))
  finish(s)
  prefs.arenaMode="auto"
  local ids=profile.family=="frlg" and {414,415,416,417,418,419,420,350} or {265,266,267,268,269,270,271,272}
  if profile.id=="emerald" then ids[#ids+1]=801 end
  for _,id in ipairs(ids) do
    s=begin(id,id==271 or id==801)
    local t=assert(s.ground.layout,"missing court "..id)
    print("Court",id,t.leader,t.rating.score)
    assert(t.leader and s.ground.rival)
    if id==271 then assert(t.leader=="twins" and s.ground.partner and #s.world.actors==4) end
    if id==272 then assert(t.leader==(profile.id=="emerald" and "juan" or "wallace")) end
    play(s)
    for _,actor in ipairs(s.world.actors) do if actor.team==2 then actor.sleep=10 end end
    local w,a=s.world,s.world.actors[1]
    if t.effect=="canals" or t.effect=="current" or t.effect=="fountain" then
      local water,index=tile(s,"water","water")
      assert(w.natureMove(water):match(":MOVE_BUBBLEBEAM$") and s.surfaces:conductive(index))
    elseif t.effect=="pulse" or t.effect=="charge" then
      local _,index=tile(s,"wire","stone")
      assert(s.surfaces:conductive(index))
    end
    if #t.pads>0 then
      local pad=t.pads[1]
      local hp,sp=a.hp,a.stamina
      if t.effect~="orbit" then a.x,a.y=pad.x+2,pad.y end
      w.time=(t.effect=="pulse" and 4 or 6)-.11
      U.wait(15)
      assert(not s.failed and out.active==s,tostring(s.failed))
      local cell=s.surfaces:at(pad.x,pad.y)
      if t.effect=="warp" then assert(a.padExit==t.pads[2])
      elseif t.effect=="poison" then assert(cell and cell.sludge)
      elseif t.effect=="sand" then assert(cell and cell.sand)
      elseif t.effect=="fire" then assert(a.hp<hp)
      elseif t.effect=="steam" then assert(s.surfaces.steamCount>0 and a.x>pad.x+5)
      elseif t.effect=="orbit" then assert(w.coverRevision and w.coverRevision>0)
      else assert(a.stamina<sp) end
    end
    finish(s)
  end
  print("PASS arenas",profile.id)
end

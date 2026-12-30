-- Run with tests/gen3.lua's party and map. A companion ZIP is optional.
return function(game,U,profile,out)
  local exports=game.mods.exports
  local bridge=require("src.core.game3.battle_bridge")
  local battle=require("src.core.game3.battle")
  local pipes=require("src.render.Pipelines")
  local effects=require("src.core.game3.field_effects")
  local view=require("src.core.game3.field_view")
  local field=require("src.core.game3.field")
  local session=game.session
  local vivid=exports.wilds_of_hoenn
  local journal=exports.woob_os and exports.woob_os._test.journal
  local wildWins=journal and journal.count("wild")
  local world,owner,draw,collect=pipes.worldPipeline,pipes.fieldOwner,view.draw,effects.collectActors
  local pipeline,drawWorld=world(),pipes.drawWorld
  if exports.papermon then assert(pipeline=="papermon:hd") end
  if exports.supervoxel69 then assert(pipeline=="supervoxel69") end
  local level=pipeline and pipes.level(pipeline)
  local function shot(name)
    assert(U.shot(game,os.getenv("RTB_OUT").."/compat-"..name..".png"))
  end
  local function tap(key)
    game:keypressed(key);U.wait(3);game:keyreleased(key);U.wait(3)
  end
  local function ready(s)
    for _=1,250 do
      if s.world.time>0 then return end
      if s.introPrompt then tap("z") else U.wait(2) end
    end
    error("battle intro did not finish")
  end
  tap("m");assert(out.book and out.book.index==1,"Known Moves shortcut")
  tap("x");assert(not out.book)
  local starts,ends={},{}
  game.mods.events:on("battle.started",function(ev) starts[#starts+1]=ev end)
  game.mods.events:on("battle.ended",function(ev) ends[#ends+1]=ev end)
  session.modData.field_rush.arenaMode="field"
  local pending
  local function spawn(dx)
    local manager=vivid.spawnManager
    local p=require("src.core.game3.player")
    local cell={x=p.cellX+dx,y=p.cellY}
    local ok,e=manager:_place("land",cell,manager:encounterFor(19,4),true,true)
    assert(ok)
    return e,cell
  end
  if vivid then
    assert(vivid.engineReady)
    local trigger=vivid.battleTrigger
    local e,cell=spawn(0)
    e.owWild={hp=7,ivs={hp=10,atk=9,def=8,spe=7,spa=6,spd=5}}
    e.heldRolled,e.heldItem=true,13
    pending=e
    assert(trigger:meet(e,cell.x,cell.y))
    for _=1,120 do if out.active or battle.isActive() then break end; U.wait(1) end
    assert(trigger.pendingStarted and trigger.pendingId==e.id,"visible encounter did not start")
  else
    assert(bridge.startWild(nil,game,{species=19,level=4},{}))
  end
  local s=assert(out.active,"expected a real-time encounter")
  U.wait(45)
  assert(not s.ground.layout and s.paintCamera and not s.failed,tostring(s.failed))
  local paper=exports.papermon and exports.papermon.battle
  if paper and paper.api==1 and level==1 then
    assert(pipes.worldPipeline()==pipeline and pipes.fieldOwner()==pipeline)
    assert(s.paintCamera.paper,"Papermon declined a Route 1 battle")
  else
    assert(not pipes.worldPipeline() and not pipes.fieldOwner())
  end
  if pending then
    assert(vivid.battleTrigger.pendingId==pending.id and #s.foes==1)
    assert(s.foes[1].personality==pending.personality)
    assert(s.foes[1].hp==7 and s.foes[1].ivs.atk==9 and s.foes[1].item==13)
    local list={}
    local follower=require("src.world.game3.Follower").actor()
    if follower then list[1]=follower end
    effects.collectActors(list,s.paintCamera.x,s.paintCamera.y)
    for _,a in ipairs(list) do
      assert(a.kind~="wild_mon" or a.i~=pending.id,"duplicate spawn")
      assert(a~=follower,"duplicate partner")
    end
  end
  ready(s)
  shot("field")
  if s.paintCamera.paper then
    -- Both projected feet must land in the image. Move the lead and
    -- check that the camera follows without walking the field player.
    local a=s.world.actors[1]
    local p=require("src.core.game3.player")
    local x,y,px,py,cam=a.x,a.y,p.px,p.py,s.paintCamera
    tap("q")
    game:keypressed("d");U.wait(18);game:keyreleased("d")
    U.wait(5)
    assert(p.px==px and p.py==py and (a.x~=x or a.y~=y))
    assert(s.paintCamera.paper and (s.paintCamera.x~=cam.x or s.paintCamera.y~=cam.y))
    for _,fighter in ipairs(s.world.actors) do
      local u,v,size=s.paintCamera.project((s.ground.ox+fighter.x-8)/16,(s.ground.oy+fighter.y-8)/16)
      assert(u>0 and u<1 and v>0 and v<1 and size>0)
    end
    shot("move")
    print("PASS Papermon projection and tracking")
  end
  -- Force a KO, letting RTC process the rewards and the bridge result.
  local exp=session.party[1].exp
  s.world.actors[2].hp=0
  for _=1,400 do
    if not out.active then break end
    if s.cut then tap("z") else U.wait(4) end
  end
  assert(session.party[1].exp>exp,"missing EXP")
  U.wait(30)
  assert(not out.active and not field.locked and out.result=="win")
  if pending then
    assert(not vivid.battleTrigger:isPending() and not vivid.spawnManager:get(pending.id))
  end
  if journal then assert(journal.count("wild")==wildWins+1) end
  session.modData.field_rush.arenaMode="always"
  assert(bridge.startWild(nil,game,{species=25,level=5},{}))
  s=assert(out.active)
  U.wait(35)
  assert(s.paintCamera and not s.failed,tostring(s.failed))
  if paper and paper.api==1 and level==1 then
    assert(s.paintCamera.paper and s.paintCamera.depth and not s.floorCanvas)
    assert(pipes.worldPipeline()==pipeline and pipes.fieldOwner()==pipeline)
  else
    assert(s.floorCanvas and not pipes.worldPipeline() and not pipes.fieldOwner())
  end
  shot("arena")
  if s.paintCamera.paper then
    local original=paper.draw
    paper.draw=function()return nil end
    U.wait(10)
    paper.draw=original
    assert(out.active==s and not s.paintCamera.paper and s.floorCanvas and not s.failed)
    assert(not pipes.worldPipeline() and not pipes.fieldOwner())
  end
  if journal then
    -- WoobOS renders the replacement prompt itself. Drive its actual
    -- menu and check the chosen battler instead of native menu state.
    ready(s)
    s.world.actors[1].hp=0
    for _=1,400 do
      if s.choosingReplacement then break end
      if s.cut or s.lossText then tap("z") else U.wait(4) end
    end
    U.wait(30)
    shot("replacement")
    assert(s.choosingReplacement,"expected a forced replacement")
    assert(exports.woob_os._test.menus.kind()=="party","expected WoobOS party menu")
    tap("down");tap("down");tap("z");tap("z")
    U.wait(96)
    assert(not s.choosingReplacement and s.index==3 and s.introPrompt)
    tap("z")
    print("PASS WoobOS replacement")
  end
  s.finish("run");U.wait(90)
  -- Vivid animates the new follower once control returns to the field.
  if vivid then
    for _=1,180 do if not vivid.followerAdapter.swap then break end; U.wait(1) end
  end
  assert(not out.active and out.result=="run" and not field.locked)
  assert(#starts==2 and #ends==2 and ends[1].result=="win" and ends[2].result=="run")
  for i,id in ipairs({19,25}) do
    assert(starts[i].speciesId==id and starts[i].kind=="wild")
    assert(starts[i].battle.fieldRush and ends[i].battle.wild and ends[i].battle.enemy.mon.species==id)
  end
  assert(view.draw==draw and effects.collectActors==collect and not battle.isActive())
  assert(world==pipes.worldPipeline and owner==pipes.fieldOwner and world()==pipeline and drawWorld==pipes.drawWorld)
  if pipeline then assert(pipes.level(pipeline)==level) end
  shot("after")
  if paper and paper.api==1 and not vivid then
    -- Simulate the battle view becoming unavailable on the next frame.
    -- The same fight must continue on the flat map, with no second start.
    session.modData.field_rush.arenaMode="field"
    assert(bridge.startWild(nil,game,{species=19,level=4},{}))
    s=assert(out.active)
    U.wait(30)
    assert(s.paintCamera.paper)
    local original=paper.draw
    local declines=0
    paper.draw=function() declines=declines+1;return nil end
    U.wait(10)
    paper.draw=original
    assert(declines==1 and out.active==s and not s.paintCamera.paper and not s.failed)
    assert(not pipes.worldPipeline() and not pipes.fieldOwner() and not battle.isActive())
    ready(s)
    shot("fallback")
    s.finish("run");U.wait(90)
    assert(not out.active and not field.locked and #starts==3 and #ends==3)
    assert(world==pipes.worldPipeline and owner==pipes.fieldOwner and drawWorld==pipes.drawWorld)
    assert(world()==pipeline and pipes.level(pipeline)==level)
    print("PASS Papermon mid-battle fallback")
  end
  if vivid then
    local trigger,patch=vivid.battleTrigger,vivid.enginePatch
    for _,kind in ipairs({"herd","double","lured"}) do
      local e=spawn(0)
      if kind=="herd" then
        local other=spawn(1)
        e.group={leader=e.id,members={e.id,other.id}}
      elseif kind=="double" then
        e.caught=vivid.spawnManager:encounterFor(129,3)
      else
        e.lured={ticks=180,age=0}
      end
      trigger:onPlayerBumped(e)
      for _=1,300 do if out.active or battle.isActive() then break end; U.wait(1) end
      assert(battle.isActive() and not out.active,"expected native "..kind)
      if kind=="herd" then assert(patch.wildHerdActive()) end
      if kind=="double" then assert(patch.wildDoubleActive()) end
      battle.abort("run")
      U.wait(120)
      assert(not trigger:isPending() and not field.locked,"unfinished "..kind)
      print("PASS native Vivid encounter",kind)
    end
  end
  local suite,comp=exports["frlg-qol-suite"],exports.qol_comp
  if profile.family=="frlg" and (suite or comp) then
    local bag=require("src.core.game3.bag")
    local use=require("src.core.game3.item_use")
    local party=require("src.core.game3.party")
    local manager=require("src.mods.ManagerState").new(game)
    local tm=323 -- Flamethrower
    assert(bag.add(session.bag,tm,1))
    for _,keep in ipairs({true,false}) do
      if suite then assert(suite.set("frlg_qol_reusable_tms","enabled",keep)) end
      if comp then manager:setOption("qol_comp","keep_tms",keep) end
      party.giveMon(session,4,10)
      assert(use.useTm(session,session.bag,tm,6))
      assert(use.checkTmPreflight(session.party[6],tm)=="knows")
      assert(bag.get(session.bag,tm)==(keep and 1 or 0),"TM option ignored")
      session.party[6]=nil
    end
    print("PASS reusable and single-use TMs")
  end
  print("PASS compatibility",profile.id,pipeline,level)
end

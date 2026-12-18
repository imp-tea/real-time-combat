-- The driver sets up a disposable party and map. Only movement triggers rolls.
local U = require("tests.drivers.util")
return function(game)
  assert(love.filesystem.getIdentity():match("^rtb%-test%-"))
  local Map = require("src.core.game3.map")
  local Player = require("src.core.game3.player")
  local Party = require("src.core.game3.party")
  local Field = require("src.core.game3.field")
  local Battle = require("src.core.game3.battle")
  local Encounters = require("src.core.game3.encounters")
  local Collision = require("src.core.game3.collision")
  local Rng = require("src.core.game3.rng")
  local Stack = require("src.ui.game3.stack")
  local mode = assert(os.getenv("RTB_CASE"))
  local doublesDemo=mode=="doubles-demo"
  local trainer=doublesDemo or mode=="trainer" or mode=="double"
  local tower=mode=="ghost" or mode=="mother"
  local special=tower or mode=="roamer" or mode=="legend" or mode=="scripted" or mode=="rival"
  local enabled = mode ~= "control"
  local loaded = false
  for _, loadedMod in ipairs(game.mods.loaded) do
    if loadedMod.manifest.id == "field_rush" then loaded = true end
  end
  assert(loaded == enabled, "unexpected enabled state")
  local route = "FR_ROUTE_1"
  game:_handleBootAction({action=(mode=="reload" or mode=="continue" or mode=="doubles-continue") and "continue" or "new_game", name="RED"})
  U.wait(240)
  local session = assert(game.session)
  local out=game.mods.exports.field_rush
  local Bag=require("src.core.game3.bag")
  if mode=="doubles-continue" then
    assert(session.map=="FR_ROUTE_8" and session.x==40 and session.y==4 and #session.party==2)
    assert(session.party[1].species==4 and session.party[2].species==7)
    print("PASS doubles-continue")
    return
  end
  if mode=="continue" then
    assert(session.map==route and #session.party==3 and Bag.get(session.bag,4)>=10)
    assert(session.party[1].species==4 and session.party[2].species==7 and session.party[3].species==1)
    print("PASS continue")
    return
  end
  if mode~="reload" then
  session.party = {}
  Rng.SeedRng(0x2026)
  Party.giveMon(session, mode=="water" and 7 or 4, ({water=14,trainer=25,mother=66,roamer=64,scripted=60,legend=60,double=39,["doubles-demo"]=39,rival=5,learn=6,evolve=15})[mode] or 10)
  if doublesDemo or mode=="double" then Party.giveMon(session,7,37) end
  if mode=="legend" or mode=="scripted" then assert(Bag.add(session.bag,1,1)) end
  if mode=="catch" or mode=="box" then
    if mode=="box" then for j=2,6 do Party.giveMon(session,7,6) end end
    assert(Bag.add(session.bag,1,1))
  end
  if mode=="demo" or mode=="switch" or mode=="terrain" or mode=="controls" then
    Party.giveMon(session,7,10)
    Party.giveMon(session,1,10)
    assert(Bag.add(session.bag,4,10))
  end
  if mode=="loss" or mode=="rival" then session.party[1].hp=1 end
  if mode=="learn" or mode=="evolve" then
    local m=session.party[1]
    m.exp=require("src.core.game3.battle.experience").expForLevel(m,m.level+1)-1
  end
  end
  local lead = assert(session.party[1])
  local hp, exp, level = lead.hp, lead.exp, lead.level
  local originalAbility=lead.ability
  local pp=lead.pp[1]
  local function place(x, y)
    Rng.SeedRng(0x8100)
    Map.load(nil, game, route, {x=x, y=y, facing="right"})
    session.x, session.y, session.facing = x, y, "right"
    Player.cellX, Player.cellY = x, y
    Player.px, Player.py = x*16, y*16
    Player.targetX, Player.targetY = x, y
    Player.facing = "right"
    U.wait(90)
  end
  local done
  local function screen()return out and out.active end
  local money=session.money
  if tower or mode=="roamer" then
    local bridge=require("src.core.game3.battle_bridge")
    local calls={}
    local function complete(result) calls[#calls+1]=result end
    done=function()return #calls==1 and calls[1]==out.result end
    if tower then
      route="FR_POKEMON_TOWER_6F"
      place(10,10)
      local m=Map._def.midLayout
      local found
      for y=3,m.height-4 do
        for x=4,m.width-5 do
          local free=true
          for dx=-3,3 do if not Collision.isWalkable(x+dx,y) then free=false end end
          if free then found={x,y};break end
        end
        if found then break end
      end
      assert(found,"no tower floor");place(found[1],found[2])
      if mode=="mother" then assert(Bag.add(session.bag,359,1)) end
      assert(Bag.add(session.bag,1,1))
      assert(bridge.startWild(nil,game,{species=105,level=30,wildScripted=true,ghost=true,
        ghostUnveiled=mode=="mother"},{done=complete}))
    else
      place(10,6)
      local roamer=require("src.core.game3.roamer")
      assert(roamer.init(session,1))
      local enemy=roamer.instance(session)
      assert(bridge.startWild(nil,game,enemy,{roamer=true,done=complete}))
    end
  elseif trainer then
    local Objects = require("src.core.game3.objects")
    local Sight = require("src.core.game3.trainer_sight")
    local Space = require("src.core.game3.scripting.space")
    local Flags = require("src.core.game3.scripting.flags")
    local Trainers = require("src.core.game3.scripting.trainers")
    local route = (doublesDemo or mode=="double") and "FR_ROUTE_8" or "FR_VIRIDIAN_FOREST"
    Map.load(nil, game, route, {x = 5, y = 5, facing = "down"})
    U.wait(120)
    local function choose()
      for n = 2, 1, -1 do
        for _, lid in ipairs(Objects._order) do
          local o = Objects._byId[lid]
          local id = o and tonumber(o.trainerType) == 1 and Sight.getTrainerId(o)
          local t = id and Trainers.foeFromId(id)
          if t and t.party and #t.party >= n and (not not t.doubleBattle)==(doublesDemo or mode=="double") then
            for _, dir in ipairs({{0, 1, "up"}, {0, -1, "down"}, {1, 0, "left"}, {-1, 0, "right"}}) do
              local x, y = o.cellX+dir[1], o.cellY+dir[2]
              if Collision.canEnter(game, x, y, {}) and not Objects.at(x, y) then return id, x, y, dir[3] end
            end
          end
        end
      end
    end
    local id, x, y, face = choose()
    assert(id, "no trainer")
    print("TRAINER", route, id, x, y, face)
    Map.load(nil, game, route, {x = x, y = y, facing = face})
    session.x, session.y, session.facing = x, y, face
    Player.cellX, Player.cellY, Player.px, Player.py, Player.facing = x, y, x*16, y*16, face
    Player.targetX, Player.targetY = x, y
    U.wait(90)
    done = function()
      return not Battle.isActive() and not Field.locked and Flags.getFlag(Space.store, nil, Flags.trainerFlagId(id))
    end
    assert(not done())
    if doublesDemo then
      assert(game:saveGame()~=false)
      print("PASS doubles-demo")
      return
    end
    U.tap(game, "a")
    for n=1,400 do
      if screen() or Battle.isActive() then break end
      U.tap(game,"a")
      U.wait(4)
    end
  else
  place(9, 18)
  local function grass(x, y)
    return Encounters.terrainAt(x,y) == "land" and Collision.isGrass(x,y)
        and Collision.isWalkable(x,y) and Collision.canEnter(game,x,y,{}) ~= false
  end
  local function grassPair()
    local layout = Map._def.midLayout
    for y = 4,layout.height-5 do
      for x = 4,layout.width-6 do
        if grass(x,y) and grass(x+1,y) then return x,y end
      end
    end
    error("No Route 1 grass pair")
  end
  local x,y = grassPair()
  place(x,y)
  assert(Map.current == route and session.map == route and not Field.locked and not Stack.busy())
  if mode=="demo" then
    assert(game:saveGame()~=false)
    print("PASS demo")
    return
  end
  print("START Route 1 grass", x,y, "HP",hp)
  Rng.SeedRng(0x1234)
  Rng.SeedWildEncounterRng(0x1234)
  -- Startup and overworld activity consume the general RNG differently on
  -- different boots. Align that stream at tile entry for the A/B/control
  -- comparison. The wild rate stream runs continuously from the initial seed.
  local stepsTaken = 0
  local function step()
    stepsTaken = stepsTaken + 1
    local from = Player.cellX
    local dir = from == x and "right" or "left"
    for i=1,30 do
      U.hold(game,dir,1)
      if Player.moving then break end
    end
    for i=1,60 do
      if not Player.moving then break end
      if Player.progress + 1 == Player.stepFrames then
        Rng.SeedRng(0x1234 + stepsTaken)
      end
      U.wait(1)
    end
    U.wait(3)
    assert(Player.cellX ~= from and Player.cellY == y and Map.current == route, "did not walk")
  end
  local function walkToEncounter()
    for n=1,150 do
      step()
      if screen() or Battle.isActive() or Field.locked then
        print("Encounter after steps", n)
        return n
      end
    end
    error("No encounter after 150 steps")
  end
  if special then
    local bridge=require("src.core.game3.battle_bridge")
    local calls={}
    local function complete(result) calls[#calls+1]=result end
    if mode=="rival" then
      local t=require("src.core.game3.scripting.trainers").foeFromId(326)
      assert(bridge.start(nil,game,t,{trainerId=326,earlyRival=true,rivalFlags=1,
        firstBattle=true,noWhiteout=true,done=complete}))
    else
      local legend=mode=="legend"
      assert(bridge.startWild(nil,game,{species=legend and 144 or 143,level=legend and 50 or 30,
        legendary=legend,wildScripted=true},{done=complete}))
    end
    done=function()return #calls==1 and calls[1]==out.result end
  else walkToEncounter() end
  end
  U.wait(10)
  if mode=="control" then
    for n=1,200 do if Battle.isActive() then break end;U.wait(2) end
    assert(Battle.isActive() and not screen())
    print("PASS control")
    return
  end
  local s=assert(screen(),"no takeover")
  assert(s.world.actors[1].battler.ability==0 and s.world.actors[1].battler.customPassive)
  assert(s.world.actors[2].battler.ability==0)
  print("ACTIVE",s.world.actors[1].passiveName,s.world.actors[2].passiveName,table.concat(s.world.actors[1].moves,","))
  assert(not Battle.isActive())
  U.wait(30)
  for n=1,4 do
    if s.world.actors[1].moves[s.choice]:match("EMBER") then break end
    U.tap(game,"select")
  end
  assert(U.shot(game,os.getenv("RTB_OUT").."/"..mode..".png"))
  local function choose(key)
    U.tap(game,"start");U.wait(3)
    assert(s.menu,"options did not open")
    for j=1,#s.menu do
      if s.menu[s.cursor][key] then return end
      U.tap(game,"down");U.wait(2)
    end
    error("Missing "..key)
  end
  if tower or mode=="roamer" then
    if mode=="ghost" then
      assert(s.towerGhost=="hidden" and s.ghostOpacity==1)
      game:keypressed("1");U.wait(12);game:keyreleased("1")
      assert(not s.world.actors[1].attack)
      game:keypressed("r");U.wait(75);game:keyreleased("r")
      assert(out.result=="run")
    elseif mode=="mother" then
      U.wait(42)
      assert(s.towerGhost=="mother" and not s.ghostOpacity)
      assert(U.shot(game,os.getenv("RTB_OUT").."/revealed.png"))
      game:keypressed("x");U.wait(1);game:keyreleased("x")
      assert(Bag.get(session.bag,1)==1)
      local slot
      for j,key in ipairs(s.world.actors[1].moves) do if key:match("FLAMETHROWER") then slot=j end end
      assert(slot,"missing Flamethrower")
      game:keypressed(tostring(slot))
      for n=1,1500 do if not screen() then break end;U.wait(1) end
      game:keyreleased(tostring(slot))
      assert(out.result=="win")
    else
      assert(s.roamer)
      local b=s.world.actors[2]
      b.hp=b.hp-7
      local species,pid=b.species,b.battler.mon.personality
      game:keypressed("r");U.wait(75);game:keyreleased("r")
      local r=session.roamer
      assert(out.result=="run" and r.active and r.hp==b.hp and r.species==species and r.personality==pid)
    end
    U.wait(50)
    assert(done() and not screen() and not Field.locked)
    print("PASS "..mode);return
  end
  if special then
    assert(s.special)
    if mode=="rival" then
      for n=1,1300 do if not screen() then break end;U.hold(game,"right",1) end
      U.wait(60)
      assert(out.result=="lose" and session.map==route and session.money==money and lead.hp>1)
    else
      game:keypressed("x");U.wait(1);game:keyreleased("x");U.wait(325)
      assert(out.result=="catch" and #session.party==2 and session.party[2].species==(mode=="legend" and 144 or 143))
    end
    assert(done() and not Field.locked and not screen())
    print("PASS "..mode);return
  end
  if mode=="double" then
    local a=s.world.actors
    assert(s.double and #a==4 and a[1].team==a[3].team and a[2].team==a[4].team)
    assert(a[1].lockTarget==2)
    game:keypressed("e");U.wait(2);game:keyreleased("e")
    assert(a[1].lockTarget==4 and s.targetId==4)
    print("Four live battlers",a[1].label,a[2].label,a[3].label,a[4].label)
  end
  if mode=="water" then
    local w=s.world
    local a=w.actors[1]
    local slot
    for j,key in ipairs(a.moves) do if key:match("WATER_GUN") then slot=j end end
    assert(slot,"no Water Gun")
    local function pressed(on)
      if slot>2 then
        game:gamepadaxis(nil,slot==3 and "triggerleft" or "triggerright",on and 1 or 0)
      else
        local button=slot==1 and "leftshoulder" or "rightshoulder"
        if on then game:gamepadpressed(nil,button) else game:gamepadreleased(nil,button) end
      end
    end
    pressed(true)
    local count=0
    for n=1,150 do
      U.wait(1)
      for _,c in pairs(w.surfaces.cells) do if c.wet then count=count+1 end end
      if count>0 or not screen() then break end
    end
    pressed(false)
    print("Water Gun wet cells",count,"slot",slot)
    assert(count>0 and a.stamina<100 and not s.keyboard)
    assert(U.shot(game,os.getenv("RTB_OUT").."/puddle.png"))
    if not w.winner then
      game:gamepadpressed(nil,"back");U.wait(75);game:gamepadreleased(nil,"back")
    end
    U.wait(120)
    assert(not screen() and (out.result=="run" or out.result=="win"))
    print("PASS water");return
  end
  if mode=="controls" or mode=="terrain" or mode=="scroll" then
    local w=s.world
    local a=w.actors[1]
    local pan=require("src.core.game3.field_view")
    local function key(k,frames)
      game:keypressed(k);U.wait(frames or 2);game:keyreleased(k);U.wait(1)
    end
    assert(s.moveHud and s.selectorHud and s.portraits)
    assert(w.w>240 and w.h>160 and #s.ground.tiles>=2)
    local ox,oy=Player.cellX,Player.cellY
    if mode=="controls" then
      key("p");assert(s.menu);key("p");assert(not s.menu)
      key("q");assert(not a.lockTarget)
      game:keypressed("j");U.wait(2)
      assert(a.manualAim and s.ax<-.9)
      key("3",8)
      game:keyreleased("j")
      assert(a.stamina<100 and s.choice==3)
      key("q");assert(a.lockTarget==2)
      for n=1,120 do
        if not a.attack and a.hurt==0 and s.hitLag<=0 and a.stamina>=45 then break end
        U.wait(1)
      end
      key("space");assert(a.dodge or a.dodgeCooldown>0)
      key("]");assert(s.selectedSlot==3)
      key("tab");assert(s.index==3 and s.world==w)
      assert(s.moveHud.slots[1].name and s.selectorHud.partyIcon)
    elseif mode=="scroll" then
      -- Only the test places a fighter near a seam. Cross it using the
      -- ordinary game input while the native avatar stays in Route 1.
      local g=s.ground
      local seam=-g.oy/16
      local row
      for x=2,g.tiles[1].w-3 do
        local free=true
        for dy=-3,2 do if not g.passable[(seam+dy)*g.columns+x-g.ox/16] then free=false end end
        if free then row=x;break end
      end
      assert(row,"no connected north exit")
      a.x,a.y=(row+.5)*16-g.ox,28-g.oy
      U.wait(4)
      local before=s.camera.y
      U.hold(game,"up",52)
      print("Scroll",before,s.camera.y,"world y",a.y+g.oy,"neighbors",#g.tiles-1)
      assert(a.y+g.oy<0 and s.camera.y<before-27)
      assert(math.abs((a.y+g.oy)-s.camera.y-80)<3)
      assert(session.map==route and Player.cellX==ox and Player.cellY==oy)
      assert(U.shot(game,os.getenv("RTB_OUT").."/seam.png"))
    else
      local g=s.ground
      local grid=w.surfaces
      local x,y=ox*16+4-g.ox,oy*16+4-g.oy
      assert(grid:baseAt(grid:index(x,y))=="grass")
      grid:wet(x,y,9);assert(grid:wetAt(x,y))
      local steam=grid.steamCount
      grid:heat(x,y,9,a,900,1)
      assert(grid.steamCount>steam and not grid:wetAt(x,y) and not grid:burningAt(x,y))
      assert(grid:heat(x,y,9,a,901,1))
      U.wait(12)
      assert(U.shot(game,os.getenv("RTB_OUT").."/grass.png"))
      key("tab")
      assert(s.index==2 and s.world==w and grid:burningAt(x,y))
      grid:wet(x,y,10);assert(not grid:burningAt(x,y))
      grid:freeze(x,y,10);assert(grid:iceAt(x,y))
      grid:heat(x,y,10,a,902,1);assert(grid:wetAt(x,y) and not grid:iceAt(x,y))
      print("Wet, steam, ignition, switch, douse, freeze, melt",grid.steamCount)
    end
    key("r",70);U.wait(30)
    assert(out.result=="run" and not screen() and not Field.locked)
    assert(pan.cameraPanX==s.basePanX and pan.cameraPanY==s.basePanY)
    assert(Player.cellX==ox and Player.cellY==oy)
    print("PASS "..mode);return
  end
  if mode=="switch" then
    choose("slot");U.tap(game,"a");U.wait(10)
    assert(s.index==2 and s.world.actors[1].species==7)
    U.hold(game,"right",15)
    assert(U.shot(game,os.getenv("RTB_OUT").."/switched.png"))
    choose("run");U.tap(game,"a");U.wait(45)
    assert(out.result=="run" and session.party[1]==lead)
    print("PASS switch");return
  elseif mode=="passive" or mode=="reload" then
    if mode=="reload" then
      assert(out.passiveFor(lead)=="cinder_step")
      assert(s.world.actors[1].battler.customPassive=="cinder_step")
      game.input.state.down=true
      U.tap(game,"b")
      U.wait(9)
      game.input.state.down=false
      print("CINDERS",#s.world.cinderTrails)
      assert(#s.world.cinderTrails>0)
      assert(U.shot(game,os.getenv("RTB_OUT").."/trail.png"))
    end
    choose("run");U.tap(game,"a")
    U.wait(60)
    assert(not screen() and not Stack.busy())
    if mode=="passive" then
      -- Guarantee the saved choice differs from the deterministic one.
      while out.passiveFor(lead)=="cinder_step" do lead.personality=lead.personality+1 end
      print("DEFAULT",out.passiveFor(lead))
      assert(not out.setPassive(lead,"capacitor"))
      assert(out.setPassive(lead,"cinder_step"))
      assert(out.passiveFor(lead)=="cinder_step")
      assert(game:saveGame()~=false)
    end
    assert(lead.kantoPassiveId==nil)
    print("PASS "..mode)
    return
  elseif mode=="catch" or mode=="box" then
    choose("ball");U.wait(8)
    assert(s.menu,"missing ball selector")
    assert(s.menu[s.cursor].ball==1)
    U.tap(game,"a");U.wait(12)
    assert(s.ball and s.ball.caught and s.ball.shakes==3)
    if mode=="catch" then assert(U.shot(game,os.getenv("RTB_OUT").."/throw.png")) end
    U.wait(310)
    print("CATCH",out.result,#session.party,s.caught and s.caught.location)
    assert(s.caught and s.caught.location==(mode=="box" and "pc" or "party"))
    assert(out.result=="catch" and Bag.get(session.bag,1)==0)
    if mode=="catch" then
      assert(#session.party==2)
      assert(out.passiveFor(session.party[2])==s.world.actors[2].battler.customPassive)
    end
    assert(not Stack.busy() and not Field.locked)
    print("PASS "..mode);return
  elseif mode=="loss" then
    for n=1,1200 do
      if not screen() then break end
      U.hold(game,"right",1)
    end
    U.wait(180)
    assert(out.result=="lose" and lead.hp>1 and lead.exp==exp)
    print("PASS loss");return
  elseif mode=="run" then choose("run");U.tap(game,"a") else
    for n=1,3000 do
      if mode=="win" and not s.shot and #s.world.projectiles>=1 then
        U.wait(6)
        s.shot=true
        assert(U.shot(game,os.getenv("RTB_OUT").."/ember.png"))
      end
      if not screen()then break end
      if s.evolving then U.tap(game,"a");U.wait(4)
      elseif trainer then
        local a=s.world.actors[1]
        local b=s.world.actors[s.targetId]
        local r=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
        -- Close the distance as the tactical opponent moves out of range.
        local chase=r>(s.double and 43 or 24)
        for dir,moving in pairs({right=a.x+3<b.x,left=b.x+3<a.x,up=b.y+3<a.y,down=a.y+3<b.y}) do
          game.input.state[dir]=chase and moving
          if chase and moving then table.insert(game.input.pressQueue,dir) end
        end
        if not s.fire then
          for j,key in ipairs(a.moves) do if key:match("FLAMETHROWER") or key:match("EMBER") or key:match("SLASH") then s.fire=tostring(j);break end end
          game:keypressed(s.fire or "1")
        end
        U.wait(1)
      elseif mode=="learn" then
        local a,b=s.world.actors[1],s.world.actors[2]
        if b.x>a.x+6 then table.insert(game.input.pressQueue,"right") elseif b.x<a.x-6 then table.insert(game.input.pressQueue,"left") end
        if b.y>a.y+4 then table.insert(game.input.pressQueue,"down") elseif b.y<a.y-4 then table.insert(game.input.pressQueue,"up") end
        game.input.state.right=b.x>a.x+6;game.input.state.left=b.x<a.x-6
        game.input.state.down=b.y>a.y+4;game.input.state.up=b.y<a.y-4
        U.hold(game,"a",1)
      elseif s.world.actors[1].moves[s.choice]:match("EMBER") then
        U.hold(game,"a",1)
      else U.tap(game,"select") end
    end
  end
  if s.fire then game:keyreleased(s.fire) end
  U.wait(90)
  print("RESULT",out.result,lead.hp,lead.exp,exp,Field.locked,Stack.busy())
  if trainer then
    for n=1,120 do
      if done() then break end
      U.tap(game,"a")
      U.wait(6)
    end
    print("Progress",done(),session.money,money,s.enemy)
    assert(done() and session.money>money and s.enemy>=3 and lead.exp>exp)
  end
  if mode=="learn" then
    assert(lead.level>level and require("src.core.game3.pokemon").knowsMove(lead,52),"no Ember")
  elseif mode=="evolve" then assert(lead.species==5,"no Charmeleon") end
  assert(out.result==(mode=="run" and "run" or "win") and not Field.locked and not Stack.busy())
  if mode=="win" then
    assert(lead.exp>exp and lead.pp[1]==pp and lead.ability==originalAbility)
    assert(s.world.actors[1].stamina<100 and s.shot)
    print("Audio cues",s.audio.pool.stats.played)
    assert(s.audio.closed and s.audio.pool.stats.played>=2)
  end
  print("PASS "..mode)
end

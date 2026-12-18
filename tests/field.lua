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
  local enabled = mode ~= "control"
  local loaded = false
  for _, loadedMod in ipairs(game.mods.loaded) do
    if loadedMod.manifest.id == "field_rush" then loaded = true end
  end
  assert(loaded == enabled, "unexpected enabled state")
  local route = "FR_ROUTE_1"
  game:_handleBootAction({action=(mode=="reload" or mode=="continue") and "continue" or "new_game", name="RED"})
  U.wait(240)
  local session = assert(game.session)
  local out=game.mods.exports.field_rush
  local Bag=require("src.core.game3.bag")
  if mode=="continue" then
    assert(session.map==route and #session.party==3 and Bag.get(session.bag,4)>=10)
    assert(session.party[1].species==4 and session.party[2].species==7 and session.party[3].species==1)
    print("PASS continue")
    return
  end
  if mode~="reload" then
  session.party = {}
  Rng.SeedRng(0x2026)
  Party.giveMon(session, 4, ({trainer=25,learn=6,evolve=15})[mode] or 10)
  if mode=="catch" or mode=="box" then
    if mode=="box" then for j=2,6 do Party.giveMon(session,7,6) end end
    assert(Bag.add(session.bag,1,1))
  end
  if mode=="demo" or mode=="switch" then
    Party.giveMon(session,7,10)
    Party.giveMon(session,1,10)
    assert(Bag.add(session.bag,4,10))
  end
  if mode=="loss" then session.party[1].hp=1 end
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
  if mode=="trainer" then
    local Objects = require("src.core.game3.objects")
    local Sight = require("src.core.game3.trainer_sight")
    local Space = require("src.core.game3.scripting.space")
    local Flags = require("src.core.game3.scripting.flags")
    local Trainers = require("src.core.game3.scripting.trainers")
    local route = "FR_VIRIDIAN_FOREST"
    Map.load(nil, game, route, {x = 5, y = 5, facing = "down"})
    U.wait(120)
    local function choose()
      for n = 2, 1, -1 do
        for _, lid in ipairs(Objects._order) do
          local o = Objects._byId[lid]
          local id = o and tonumber(o.trainerType) == 1 and Sight.getTrainerId(o)
          local t = id and Trainers.foeFromId(id)
          if t and t.party and #t.party >= n and not t.doubleBattle then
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
  walkToEncounter()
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
    U.tap(game,"a");U.wait(85)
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
  U.wait(90)
  print("RESULT",out.result,lead.hp,lead.exp,exp,Field.locked,Stack.busy())
  if mode=="trainer" then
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
  end
  print("PASS "..mode)
end

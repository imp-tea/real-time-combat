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
  local shotName=assert(os.getenv("RTB_CASE"))
  local mode=shotName
  local routeTrainer=mode=="route-trainer"
  -- Use the native leader scripts, including the local speaker and win flag.
  local gyms={
    ["gym-cerulean"]={"FR_CERULEAN_CITY_GYM",3,415},
    ["gym-vermilion"]={"FR_VERMILION_CITY_GYM",1,416},
    ["gym-saffron"]={"FR_SAFFRON_CITY_GYM",7,420},
    ["gym-celadon"]={"FR_CELADON_CITY_GYM",7,417},
    ["gym-fuchsia"]={"FR_FUCHSIA_CITY_GYM",7,418},
    ["gym-cinnabar"]={"FR_CINNABAR_ISLAND_GYM",8,419},
    ["gym-viridian"]={"FR_VIRIDIAN_CITY_GYM",8,350},
  }
  local gym=gyms[mode]
  local paperTrainer=mode=="forest-trainer" or mode=="gym-trainer" or gym
  if routeTrainer or paperTrainer then mode=(gym or mode=="gym-trainer") and "boss" or "trainer" end
  local forceArena=mode:match("^arena%-(.+)")
  local autoLegend=mode=="auto-legend"
  mode=forceArena or autoLegend and "legend" or mode
  local doublesDemo=mode=="doubles-demo"
  local street=mode=="double" or mode=="twins" or mode=="route16"
  local room=({
    ["league-lorelei"]={"LORELEIS",410},["league-bruno"]={"BRUNOS",411},
    ["league-agatha"]={"AGATHAS",412},["league-lance"]={"LANCES",413},
    ["league-champion"]={"CHAMPIONS",438},["league-rematch"]={"CHAMPIONS",739},
  })[mode]
  if room then mode="league-room" end
  local paperRocket=mode=="rocket" and game.mods.exports.papermon
  local league=mode=="league" or mode=="league-room"
  local projected=mode=="paired" or mode=="solo" or mode=="rival" or mode=="league" or mode=="challenge" or mode=="bench"
  local staged=mode=="owners" or mode=="tower-pair" or mode=="rematch"
  local trainer=mode=="between" or mode=="stop" or mode=="rocket" or mode=="boss" or doublesDemo or mode=="trainer" or street
  local tower=mode=="ghost" or mode=="mother"
  local scripted=staged or mode=="bench" or mode=="tower-single" or mode=="solo" or mode=="tutorial" or mode=="paired" or mode=="challenge"
  local special=scripted or tower or mode=="roamer" or mode=="legend" or mode=="scripted" or mode=="rival"
  local paperExtra=game.mods.exports.papermon and not forceArena and not autoLegend and
    (tower or mode=="pack" or mode=="duo" or mode=="tower-pair" or mode=="tower-single"
      or mode=="tutorial" or mode=="rival" or mode=="roamer" or mode=="legend" or mode=="scripted")
  local enabled = mode ~= "control"
  local loaded, mew = false, false
  for _, loadedMod in ipairs(game.mods.loaded) do
    if loadedMod.manifest.id == "field_rush" then loaded = true end
    if loadedMod.manifest.id == "example_mew_starter" then mew = true end
  end
  assert(loaded == enabled, "unexpected enabled state")
  if enabled and os.getenv("RTB_WITH_MEW") then assert(mew, "Mew Starter did not load") end
  if enabled and not os.getenv("RTB_LEGACY") then dofile(assert(os.getenv("RTB_PREPARE")))(game) end
  local renderer=require("src.render.Renderer")
  local originalSize,originalPass=renderer.worldViewSize,renderer.endWorldPass
  local route = "FR_ROUTE_1"
  game:_handleBootAction({action=(mode=="reload" or mode=="tm-reload" or mode=="continue" or mode=="doubles-continue") and "continue" or "new_game", name="RED"})
  U.wait(240)
  local session = assert(game.session)
  -- Automatic chooses an arena for the point-blank Route 16 opening.
  if forceArena or paperExtra or room or paperRocket or routeTrainer or paperTrainer or (mode=="route16" and game.mods.exports.papermon)
      or mode=="legend" and not autoLegend then
    session.modData.field_rush=session.modData.field_rush or {}
    session.modData.field_rush.arenaMode=forceArena and "always" or "field"
  end
  local out=game.mods.exports.field_rush
  local Bag=require("src.core.game3.bag")
  if mode=="tm-reload" then
    local m=assert(session.party[1])
    local pk=require("src.core.game3.pokemon")
    assert(Bag.get(session.bag,323)==1 and Bag.get(session.bag,339)==1)
    assert(not pk.knowsMove(m,15) and not pk.knowsMove(m,53))
    assert(require("src.core.game3.field_moves").partyMoveUser(session.party,"CUT")==m)
    assert(require("src.core.game3.item_use").checkTmPreflight(m,323)=="knows")
    game:keypressed("m");U.wait(4);game:keyreleased("m")
    assert(out.book.page.moves[1]=="004:MOVE_FLAMETHROWER")
    print("PASS tm-reload");return
  end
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
  Party.giveMon(session, mode=="water" and 7 or mode=="metapod" and 10 or 4, ({metapod=6,tm=15,tutor=15,candy=6,rocket=50,boss=gym and 80 or 45,league=75,["league-room"]=75,bench=39,water=14,trainer=25,mother=66,roamer=64,scripted=60,legend=60,double=39,twins=39,route16=39,owners=39,rematch=39,["tower-pair"]=42,["doubles-demo"]=39,rival=5,learn=6,["full-moves"]=6,evolve=15,between=15,stop=15})[mode] or 10)
  if doublesDemo or street or staged or mode=="paired" or mode=="solo" then Party.giveMon(session,7,37) end
  if mode=="bench" then Party.giveMon(session,7,37);Party.giveMon(session,1,37) end
  if mode=="legend" or mode=="scripted" then assert(Bag.add(session.bag,1,1)) end
  if mode=="pack" or mode=="duo" or mode=="catch" or mode=="box" or mode=="nickname" then
    if mode=="box" or mode=="nickname" then for _=2,6 do Party.giveMon(session,7,6) end end
    assert(Bag.add(session.bag,1,1))
  end
  if mode=="book" then Party.giveMon(session,7,10) end
  if mode=="demo" or mode=="forced" or mode=="switch" or mode=="terrain" or mode=="controls" then
    Party.giveMon(session,7,10)
    Party.giveMon(session,1,10)
    assert(Bag.add(session.bag,4,10))
  end
  if mode=="loss" or mode=="rival" then session.party[1].hp=1 end
  if mode=="full-moves" then
    local pk=require("src.core.game3.pokemon")
    local m=session.party[1]
    assert(pk.teachMove(m,53) and pk.teachMove(m,92))
  end
  if mode=="learn" or mode=="full-moves" or mode=="evolve" or mode=="metapod" or mode=="between" or mode=="stop" then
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
  local function ready(s)
    if forceArena then
      assert(s.ground.layout and s.ground.layout.rating.ok)
      if game.mods.exports.papermon then assert(s.paintCamera.paper and s.paintCamera.depth) end
    end
    local pages,sends=0,{}
    local opening=s.paintCamera
    for _=1,360 do
      assert(screen()==s and not s.failed,tostring(s.failed))
      if not (s.transfer or s.introPrompt or s.wildIntro or s.tutorial) then break end
      assert(s.world.time==0,"combat advanced during intro")
      local t=s.transfer
      if t and t.actor.team==1 and t.time>=.25 and not sends[t.actor.id] then
        assert(t.mode=="send" and t.trainer==s.ground.trainer and not t.actor.withdrawn)
        assert(not s.introPrompt and not s.wildIntro and not t.cried)
        assert(s.paintCamera.x==opening.x and s.paintCamera.y==opening.y)
        sends[t.actor.id]=t
        if mode=="win" or mode=="trainer" or mode=="double" or mode=="fish" then
          assert(U.shot(game,os.getenv("RTB_OUT").."/"..shotName.."-lead-"..t.actor.id..".png"))
        end
      end
      if not s.transfer and not s.unveiling and (s.introPrompt or s.tutorial and s.tutorial.index>0) then
        if s.tutorial and s.tutorial.index>0 then
          pages=pages+1
          if pages==5 or s.tutorial.group and pages==1 then
            assert(U.shot(game,os.getenv("RTB_OUT").."/"..shotName.."-tutorial.png"))
          end
        end
        game:keypressed("z");U.wait(1);game:keyreleased("z")
      end
      U.wait(2)
    end
    assert(not (s.transfer or s.introPrompt or s.wildIntro or s.tutorial),"stuck opening")
    if not os.getenv("RTB_LEGACY") then
      if s.lesson then
        assert(not next(sends),"unexpected player send-out")
      else
        for _,a in ipairs(s.world.actors) do
          if a.team==1 then
            local t=assert(sends[a.id],"missing opening send-out")
            assert(t.actor==a and t.cried and t.time>=t.duration and not a.withdrawn)
          end
        end
      end
    end
    if mode=="rival" then assert(pages>=9) end
    if s.double or s.pack then assert(pages==2 and session.modData.field_rush.kantoGroupTutorialSeen) end
    U.wait(3)
  end
  if mode=="services" then
    local Message=require("src.ui.game3.message")
    local before=table.concat(lead.moves,",")
    local cash=session.money
    for _,npc in ipairs({{"FR_FUCHSIA_CITY_HOUSE3",4,4,"forget"},{"FR_TWO_ISLAND_HOUSE",7,5,"remember"}}) do
      route=npc[1]
      place(npc[2],npc[3]+1)
      Player.facing,session.facing="up","up"
      assert(Map.current==route and not Field.locked)
      U.tap(game,"a");U.wait(30)
      assert(Message.isOpen(),"no greeting at "..route)
      local text=""
      for j=1,12 do
        if not Message.isOpen() then break end
        Message.skipReveal()
        U.wait(2)
        text=text.." "..Message.currentPage()
        if j==1 then assert(U.shot(game,os.getenv("RTB_OUT").."/"..npc[4]..".png")) end
        U.tap(game,"a");U.wait(8)
      end
      print(route,text)
      assert(text:find(npc[4]) and text:find("laid off"))
      U.wait(20)
      assert(not Field.locked and not Stack.busy() and session.money==cash)
      assert(table.concat(lead.moves,",")==before and lead.pp[1]==pp)
      game:keypressed("m");U.wait(4);game:keyreleased("m")
      assert(out.book)
      U.tap(game,"b");U.wait(4)
      assert(not out.book)
    end
    print("PASS services");return
  end
  if mode=="safari" then
    route="FR_SAFARI_ZONE_CENTER"
    place(15,15)
    dofile(assert(os.getenv("RTB_PREPARE")):gsub("prepare.lua$","native_safari.lua"))(game,U)
    return
  end
  local money=session.money
  if mode=="fish" then
    route="FR_PALLET_TOWN"
    place(8,9)
    local found
    for y=2,Map._def.midLayout.height-3 do
      for x=2,Map._def.midLayout.width-3 do
        if Collision.isWalkable(x,y) and not Collision.isWater(x,y) and Collision.isWater(x+1,y) then
          found={x,y};break
        end
      end
      if found then break end
    end
    assert(found,"no shore")
    place(found[1],found[2])
    assert(Field.tryFishingEncounter(0))
    U.wait(20)
    local s=assert(screen(),"rod fell through")
    assert(s.wildIntro and s.wildIntro.phase=="fishing" and s.world.time==0)
    assert(s.wildIntro.hook.cellX==found[1]+1)
    assert(U.shot(game,os.getenv("RTB_OUT").."/fish.png"))
    ready(s)
    assert(not s.wildIntro and s.world.time>0)
    game:gamepadpressed(nil,"back");U.wait(90);game:gamepadreleased(nil,"back");U.wait(80)
    assert(out.result=="run" and not screen() and Player.cellX==found[1])
    print("PASS fish");return
  elseif tower or mode=="roamer" then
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
    local locations={rocket="FR_ROCKET_HIDEOUT_B1F",boss="FR_PEWTER_CITY_GYM",double="FR_ROUTE_8",twins="FR_ROUTE_8",route16="FR_ROUTE_16"}
    if gym then
      locations.boss=gym[1]
      if gym[3]==416 then Flags.setFlag(Space.store,nil,"FLAG_FOUND_BOTH_VERMILION_GYM_SWITCHES",true) end -- Both switches found.
    end
    if routeTrainer then locations.trainer="FR_ROUTE_3" end
    route=doublesDemo and locations.double or locations[mode] or "FR_VIRIDIAN_FOREST"
    Map.load(nil, game, route, {x = 5, y = 5, facing = "down"})
    -- Clear earlier challengers so their sight scripts cannot preempt the leader.
    if gym then
      for _,npc in pairs(Objects._byId) do
        local tid=Sight.isTrainerType(npc) and Sight.getTrainerId(npc)
        if tid and tid~=gym[3] then Flags.setFlag(Space.store,nil,Flags.trainerFlagId(tid),true) end
      end
    end
    U.wait(120)
    local leaderId,leaderObject=gym and gym[3] or 414,gym and gym[2] or 1
    local function choose()
      for n = 2, 1, -1 do
        for _, lid in ipairs(Objects._order) do
          local o = Objects._byId[lid]
          local id = mode=="boss" and lid==leaderObject and leaderId or o and tonumber(o.trainerType) == 1 and Sight.getTrainerId(o)
          local t = id and Trainers.foeFromId(id)
          local target=mode=="twins" and 13 or mode=="route16" and 8
          if (not target or lid==target) and (mode~="boss" or id==leaderId) and t and t.party
            and #t.party>=n and (not not t.doubleBattle)==(doublesDemo or street) then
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
    if mode=="twins" then
      game:keypressed("m");U.wait(3);game:keyreleased("m")
      game:keypressed("p");U.wait(3);game:keyreleased("p")
      assert(session.modData.field_rush.soloPairs)
      U.tap(game,"b");U.wait(3)
    end
    U.tap(game, "a")
    for _=1,400 do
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
  if mode=="tm" or mode=="tutor" or mode=="candy" then
    local pk=require("src.core.game3.pokemon")
    local Use=require("src.core.game3.item_use")
    local menu=require("src.ui.game3.party_menu")
    local function tap(k)
      game:keypressed(k or "z");U.wait(2);game:keyreleased(k or "z");U.wait(6)
    end
    local function dismiss()
      for _=1,10 do if menu.mode~="message" then return end;tap() end
      error("Stuck in message")
    end
    local function history(m)
      local data=session.modData.field_rush
      local uid=table.concat({m.otId or 0,m.otSecretId or 0,m.personality},":")
      return assert(data.kantoLearnedMoves[uid],"Missing history")
    end
    if mode=="candy" then
      assert(Bag.add(session.bag,68,1))
      menu.show(session.party,nil,{session=session,bag=session.bag,item=68,mode="use"})
      U.wait(26);tap();U.wait(36)
      for _=1,8 do if menu.mode=="yesno" or not menu.open then break end;tap() end
      assert(menu.mode=="yesno" and lead.level==7 and history(lead).known.MOVE_EMBER,menu.mode)
      tap("x");assert(Bag.get(session.bag,68)==0)
    elseif mode=="tm" then
      assert(pk.moveSlotCount(lead)==4)
      local original=table.concat(lead.moves,",")
      assert(Bag.add(session.bag,323,2))
      local case=require("src.ui.game3.tm_case")
      case.show(session,session.bag);U.wait(15)
      assert(U.shot(game,os.getenv("RTB_OUT").."/case.png"))
      tap();tap();U.wait(28);assert(menu.mode=="use",menu.mode)
      tap();dismiss();assert(menu.mode=="yesno",menu.mode)
      tap();assert(menu.mode=="forget");tap();U.wait(16)
      assert(not menu.open and Bag.get(session.bag,323)==1)
      assert(history(lead).machines.MOVE_FLAMETHROWER)
      assert(Use.checkTmPreflight(lead,323)=="knows" and not Use.useTm(session,session.bag,323,1))
      assert(Bag.get(session.bag,323)==1)
      local ok,reason=Use.useTm(session,session.bag,294,1)
      assert(not ok and reason=="missing")
      -- Hidden Power is legal in FireRed but lacks a Charmander field recipe.
      assert(pk.canLearnTmItem(lead.species,298) and Bag.add(session.bag,298,1))
      ok,reason=Use.useTm(session,session.bag,298,1)
      assert(not ok and reason=="unsupported" and Bag.get(session.bag,298)==1)
      assert(Bag.add(session.bag,339,1) and Use.useTm(session,session.bag,339,1))
      assert(history(lead).machines.MOVE_CUT and Bag.get(session.bag,339)==1)
      local fm=require("src.core.game3.field_moves")
      assert(fm.partyMoveUser(session.party,"CUT")==lead)
      local vm={ctx={specialVars={}},store=session,adapters={}}
      require("src.core.game3.scripting.ops_a").dispatch(vm,{op="checkpartymove",15})
      assert(vm.ctx.specialVars[0x800D]==0 and vm.ctx.specialVars[0x8004]==4)
      case.close()
      menu.show(session.party,nil,{session=session});U.wait(28);tap()
      assert(menu._fieldMoveNames and menu._fieldMoveNames.CUT)
      assert(original==table.concat(lead.moves,",") and not pk.knowsMove(lead,15))
      menu.close()
      tap("m");assert(out.book.page.moves[1]=="004:MOVE_FLAMETHROWER")
      tap("x")
      Party.giveMon(session,7,10)
      assert(Use.checkTmPreflight(session.party[2],323)=="incompatible")
      assert(not Use.useTm(session,session.bag,323,2) and Bag.get(session.bag,323)==1)
      assert(game:saveGame()~=false)
      -- Test a spare native slot after taking the full-slot snapshot.
      Party.giveMon(session,4,10)
      assert(Use.useTm(session,session.bag,339,3) and pk.knowsMove(session.party[3],15))
      assert(Bag.get(session.bag,339)==1)
    else
      local tutor=require("src.core.game3.move_learn")
      local scripts=require("src.core.game3.scripting.natives_moveteach").BY_NAME
      local vars={[0x8005]=0}
      local ctx={specialVars=vars}
      local function teach(id,auto)
        local m=session.party[1]
        local original=table.concat(m.moves,",")
        assert(scripts.ChooseMonForMoveTutor(ctx,{}))
        U.wait(28)
        if not auto then tap() end
        dismiss()
        assert(ctx.nativePoll() and vars[0x800D]==1 and not menu.open,menu.mode)
        assert(original==table.concat(m.moves,",") and tutor.canMonLearnTutorMove(m,id)==tutor.ALREADY_KNOWS_MOVE)
      end
      teach(0)
      assert(history(lead).machines.MOVE_MEGA_PUNCH)
      -- Run each ordinary teaching special against an eligible individual
      -- with four slots occupied. The NPC dialogue and quest flags stay native.
      for id=1,tutor.TUTOR_MOVE_COUNT-1 do
        local move=tutor.tutorMove(id)
        local name=require("src.core.game3.constants.firered.moves").byId.MOVE_[move]
        local mon
        for species=1,151 do
          if tutor.canLearnTutorMove(species,id) then
            session.party={}
            Party.giveMon(session,species,5)
            local candidate=session.party[1]
            if tutor.canMonLearnTutorMove(candidate,id)==tutor.CAN_LEARN_MOVE then
              mon=candidate;break
            end
          end
        end
        assert(mon,name)
        for _,other in ipairs({10,33,45,52,55}) do
          if pk.moveSlotCount(mon)==4 then break end
          if other~=move and not pk.knowsMove(mon,other) then assert(pk.teachMove(mon,other)) end
        end
        print("Tutor",id,name,mon.species)
        vars[0x8005]=id
        teach(id)
        -- Field recipes use the older single-word names for some moves.
        local fieldName=({MOVE_SOFT_BOILED="MOVE_SOFTBOILED",MOVE_SELF_DESTRUCT="MOVE_SELFDESTRUCT"})[name] or name
        assert(history(mon).machines[fieldName],fieldName)
      end
      for n=0,2 do
        local row=tutor.CAPE_BRINK[n]
        Party.giveMon(session,row.species,40)
        session.party[1],session.party[#session.party]=session.party[#session.party],session.party[1]
        local m=session.party[1]
        m.friendship=254
        scripts.CapeBrinkGetMoveToTeachLeadPokemon(ctx,{})
        assert(vars[0x800D]==0)
        m.friendship=255
        scripts.CapeBrinkGetMoveToTeachLeadPokemon(ctx,{})
        assert(vars[0x800D]==1 and vars[0x8005]==row.tutor)
        teach(row.tutor,true)
        assert(history(m).machines[require("src.core.game3.constants.firered.moves").byId.MOVE_[row.move]])
        scripts.HasLearnedAllMovesFromCapeBrinkTutor(ctx)
        assert(vars[0x800D]==(n==2 and 1 or 0))
        scripts.CapeBrinkGetMoveToTeachLeadPokemon(ctx,{})
        assert(vars[0x800D]==0)
      end
    end
    print("PASS "..mode);return
  end
  if mode=="grant" then
    local ops=require("src.core.game3.scripting.ops_a")
    local vm={ctx={specialVars={}},store=session,adapters={}}
    local function script(op,...)
      assert(not ops.dispatch(vm,{op=op,...}))
    end
    script("setmonmove",0,0,53)
    script("setmonmove",0,0,92)
    game:keypressed("m");U.wait(4);game:keyreleased("m")
    local page=assert(out.book).page
    page.selectMove("004:MOVE_FLAMETHROWER")
    assert(page.rows[page.cursor]=="004:MOVE_FLAMETHROWER" and lead.moves[1]==92)
    U.tap(game,"b");U.wait(4)
    -- Emulate another mod selecting a status-only starter at Oak's lab.
    session.party,session.map={},"FR_OAKS_LAB"
    script("givemon",63,5)
    assert(session.party[1].species==63 and session.party[1].moves[1]==100)
    session.map=route
    game:keypressed("m");U.wait(4);game:keyreleased("m")
    local found
    for _,key in pairs(assert(out.book).page.moves) do if key=="063:MOVE_CONFUSION" then found=true end end
    assert(found,"starter has no attacking field move")
    print("PASS grant");return
  end
  if mode=="machine" then
    local pk=require("src.core.game3.pokemon")
    assert(pk.teachMove(lead,53))
    assert(pk.replaceMove(lead,4,92))
    game:keypressed("m");U.wait(4);game:keyreleased("m")
    local page=assert(out.book).page
    page.selectMove("004:MOVE_FLAMETHROWER")
    assert(page.rows[page.cursor]=="004:MOVE_FLAMETHROWER")
    game:keypressed("2");U.wait(3);game:keyreleased("2")
    assert(page.moves[2]=="004:MOVE_FLAMETHROWER" and lead.moves[4]==92)
    print("PASS machine");return
  end
  if mode=="book" then
    local function key(k)
      game:keypressed(k);U.wait(2);game:keyreleased(k);U.wait(3)
    end
    local space=require("src.core.game3.scripting.space").ensureBundle(nil)
    local stocked=0
    for _,npc in ipairs(space.events.FR_CELADON_CITY_DEPARTMENT_STORE_5F.objects) do
      for _,op in ipairs(space.scripts[npc.scriptKey] or {}) do
        if op.op=="pokemart" then
          for _,id in ipairs(require("src.core.game3.marts").itemsFor(op.items or op.ptr)) do
            if id==500 then stocked=stocked+1 end
          end
        end
      end
    end
    assert(stocked==1,"Celadon stock count "..stocked)
    local old=out.passiveFor(lead)
    local ItemUse=require("src.core.game3.item_use")
    local item=require("src.core.game3.items_data").info(500)
    assert(item and item.price==2000 and ItemUse.modEffect(500),"no capsule")
    assert(Bag.add(session.bag,500,1))
    assert(ItemUse.runModEffect(session,session.bag,500,lead,1))
    assert(Bag.get(session.bag,500)==0 and out.passiveFor(lead)~=old and lead.ability==originalAbility)
    local summary=require("src.ui.game3.summary_menu")
    summary.openMenu(session.party,1,{page=1,session=session})
    U.wait(25)
    assert(U.shot(game,os.getenv("RTB_OUT").."/skills.png"))
    assert(session.party[1]==lead and lead.ability==originalAbility)
    key("m")
    assert(out.book,"no summary shortcut")
    key("e");assert(out.book.index==2)
    key("x");assert(not out.book and summary.isOpen())
    summary.close();U.wait(10)
    key("m")
    local page=assert(out.book,"no field shortcut").page
    assert(U.shot(game,os.getenv("RTB_OUT").."/moves.png"))
    key("z");key("down");key("z")
    assert(page.mode=="details")
    assert(U.shot(game,os.getenv("RTB_OUT").."/details.png"))
    key("x");key("x")
    assert(page.mode=="list")
    key("down");key("down");key("2")
    assert(page.moves[2]:match("EMBER"))
    key("x");assert(not out.book)
  end
  if mode=="settings" then
    local function key(k)
      game:keypressed(k);U.wait(2);game:keyreleased(k);U.wait(2)
    end
    local text=require("src.core.game3.scripting.space").ensureBundle(nil).text
    local ir=require("src.core.game3.scripting.text_ir")
    assert(ir.toPlain(text["g3:0817e24d"]):match("stamina"),"missing stamina tip")
    assert(ir.toPlain(text["g3:08190ff8"]):match("ROCK TOMB"),"missing Brock TM tip")
    assert(not ir.toPlain(text["g3:0817e6f6"]):match("PARTY EXP SHARE"))
    assert(Bag.add(session.bag,13,2))
    key("m");key("right")
    assert(out.book.page.mode=="details")
    key("x");key("o")
    assert(out.book.option==1)
    local prefs=session.modData.field_rush
    prefs.staticCamera=false -- A saved dynamic-camera setting from 0.9.1.
    key("z")
    assert(prefs.holdToUse and not prefs.soloPairs)
    assert(U.shot(game,os.getenv("RTB_OUT").."/options.png"))
    key("down");key("down");key("z")
    assert(U.shot(game,os.getenv("RTB_OUT").."/bind.png"))
    key("z");key("v")
    assert(prefs.kantoControls.leftshoulder.key=="v","binding capture")
    key("x");key("x");key("x")
    assert(not out.book)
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
    for _=1,30 do
      U.hold(game,dir,1)
      if Player.moving then break end
    end
    for _=1,60 do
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
  if special or league then
    local bridge=require("src.core.game3.battle_bridge")
    local calls={}
    local function complete(result) calls[#calls+1]=result end
    done=function()return #calls==1 and calls[1]==out.result end
    if room then
      -- Start on the arrival warp. Let the native script walk the corridor
      -- and close the entrance before starting the battle.
      local Flags=require("src.core.game3.scripting.flags")
      local Space=require("src.core.game3.scripting.space")
      route="FR_POKEMON_LEAGUE_"..room[1].."_ROOM"
      local champion=room[1]=="CHAMPIONS"
      Flags.setVar(Space.store,nil,"VAR_MAP_SCENE_POKEMON_LEAGUE",champion and 4 or room[2]-410)
      Flags.setVar(Space.store,nil,"VAR_STARTER_MON",2)
      if room[2]==739 then
        Flags.setFlag(Space.store,nil,"FLAG_SYS_GAME_CLEAR",true)
        Flags.setFlag(Space.store,nil,"FLAG_SYS_CAN_LINK_WITH_RS",true)
      end
      if room[2]==413 then place(23,13) else place(6,champion and 19 or 12) end
      if not champion then
        for i=1,650 do if not Field.locked then break end;U.wait(1) end
        local npc=assert(require("src.core.game3.objects").find(1))
        print("League entry",Player.cellX,Player.cellY,npc.cellX,npc.cellY,Field.locked)
        assert(not Field.locked and Player.cellX==npc.cellX)
        if Player.cellY>npc.cellY+1 then U.hold(game,"up",10);U.wait(20) end
        assert(Player.cellY==npc.cellY+1)
      end
      for i=1,400 do
        if screen() or Battle.isActive() then break end
        U.tap(game,"a");U.wait(4)
      end
      local flag="FLAG_DEFEATED_"..(champion and "CHAMP" or room[1]:sub(1,-2))
      assert(not Flags.getFlag(Space.store,nil,flag))
      done=function()return Flags.getFlag(Space.store,nil,flag) end
    elseif league then
      if mode=="league-room" then
        route="FR_POKEMON_LEAGUE_LORELEIS_ROOM"
        place(6,11)
      end
      local t=require("src.core.game3.scripting.trainers").foeFromId(410)
      assert(bridge.start(nil,game,t,{trainerId=410,done=complete}))
    elseif mode=="bench" then
      local t=require("src.core.game3.scripting.trainers").foeFromId(484)
      assert(bridge.start(nil,game,t,{trainerId=484,double=true,done=complete}))
    elseif mode=="solo" then
      game:keypressed("m");U.wait(3);game:keyreleased("m")
      game:keypressed("p");U.wait(3);game:keyreleased("p")
      assert(session.modData.field_rush.soloPairs)
      U.tap(game,"b");U.wait(3)
      local t=require("src.core.game3.scripting.trainers").foeFromId(484)
      assert(bridge.start(nil,game,t,{trainerId=484,double=true,done=complete}))
    elseif mode=="tutorial" then
      assert(bridge.startWild(nil,game,{species=13,level=5,oldManTutorial=true},{oldManTutorial=true,done=complete}))
    elseif mode=="rematch" then
      route="FR_ROUTE_8"
      place(41,4)
      local t=assert(require("src.core.game3.scripting.trainers").foeFromId(533))
      assert(bridge.start(nil,game,t,{trainerId=533,double=true,done=complete}))
    elseif mode=="paired" or mode=="challenge" or mode=="tower-single" or staged then
      local paired=mode=="paired" or mode=="owners"
      local Objects=require("src.core.game3.objects")
      if mode=="owners" then
        -- The bridge also accepts two unrelated parties. Put these two
        -- actual Forest trainers side by side so both are in view.
        route="FR_VIRIDIAN_FOREST"
        place(47,46)
        Objects.setObjectXY(4,48,45)
      elseif mode=="tower-single" then
        route="FR_TRAINER_TOWER_1F"
        -- The tile below the trainer is a wall on the singles layout.
        place(14,13)
        assert(Collision.isWalkable(14,13))
        Objects.showObject(3)
      elseif mode=="tower-pair" then
        route="FR_TRAINER_TOWER_1F"
        place(11,11)
        Objects.showObject(2);Objects.showObject(5)
      end
      local t
      if paired then
        t=require("src.core.game3.scripting.trainers").foeFromId(102)
        t.items={13} -- Give only the first trainer one Potion.
      else
        local towerData=require("src.core.game3.trainer_tower")
        local kind=staged and towerData.CHALLENGE_TYPE.DOUBLE or towerData.CHALLENGE_TYPE.SINGLE
        local floor=assert(towerData.floor(kind,0))
        t=assert(towerData.battleFoe(session,floor,0))
        assert(t.party[1].level==level)
        print("Tower",t.trainerName,t.party[1].species,t.party[2].species,level)
      end
      assert(bridge.start(nil,game,t,{trainerId=paired and 102 or 0,twoOpponents=paired,
        trainerIdB=paired and 103 or nil,trainerTower=not paired,noWhiteout=true,done=complete}))
    elseif mode=="rival" then
      local t=require("src.core.game3.scripting.trainers").foeFromId(326)
      assert(bridge.start(nil,game,t,{trainerId=326,earlyRival=true,rivalFlags=1,
        firstBattle=true,noWhiteout=true,done=complete}))
    else
      local legend=mode=="legend"
      route=legend and "FR_SEAFOAM_ISLANDS_B4F" or "FR_ROUTE_12"
      if legend then place(9,3) else place(14,71) end
      require("src.core.game3.objects").showObject(legend and 3 or 5)
      assert(bridge.startWild(nil,game,{species=legend and 144 or 143,level=legend and 50 or 30,
        legendary=legend,wildScripted=true},{done=complete}))
    end
  else
    if mode=="pack" or mode=="duo" then
      local onStep=Encounters.onStep
      function Encounters.onStep(...)
        local enc=onStep(...)
        if enc then Rng.SeedRng(mode=="duo" and 20 or 0) end
        return enc
      end
    end
    walkToEncounter()
  end
  end
  U.wait(10)
  if mode=="control" then
    for _=1,200 do if Battle.isActive() then break end;U.wait(2) end
    assert(Battle.isActive() and not screen())
    print("PASS control")
    return
  end
  local s=assert(screen(),"no takeover")
  local paperPair=game.mods.exports.papermon~=nil and street
  if street then
    assert(s.paintCamera and (not not s.paintCamera.paper)==paperPair,"wrong doubles renderer")
  end
  if game.mods.exports.papermon and (routeTrainer or mode=="win" or mode=="water") then
    assert(s.paintCamera and s.paintCamera.paper,"missing 3D battle")
  end
  assert(s.world.actors[1].battler.ability==0 and s.world.actors[1].battler.customPassive)
  assert(s.world.actors[2].battler.ability==0)
  print("Encounter",s.method,#s.foes,s.trainerId,s.boss)
  -- The driver can snapshot the runtime bookkeeping for comparison with the
  -- private legacy library. Keep it inside this disposable test profile.
  if mode=="win" and os.getenv("RTB_COMPARE") then
    local lib=s.world.library
    local summary={}
    for _,name in ipairs({"arena_rules","timebase","dojo","tacticalFieldTrial","tacticalAI","moveCosts",
      "moveCategories","evolutionParents","learnsetHistory","scales","rescueScales","unownLayouts"}) do
      summary[name]=lib[name]
    end
    local encode=require("src.link.Json").encode
    local bodies=assert(io.open(os.getenv("RTB_COMPARE")..".bodies","wb"))
    for i=1,251 do
      bodies:write(encode(lib.bodies[tostring(i)]),"\n")
    end
    bodies:close()
    local file=assert(io.open(os.getenv("RTB_COMPARE"),"wb"))
    file:write(require("src.link.Json").encode(summary))
    file:close()
  end
  print("ACTIVE",s.world.actors[1].passiveName,s.world.actors[2].passiveName,table.concat(s.world.actors[1].moves,","))
  assert(not Battle.isActive())
  U.wait(30)
  assert(s.paintCamera and not s.failed,"native actor pass missing")
  if not os.getenv("RTB_LEGACY") then
    assert(renderer.worldViewSize==originalSize and renderer.endWorldPass==originalPass)
    if not s.lesson then assert(s.world.actors[1].withdrawn,"lead appeared early") end
  end
  local Audio=require("src.core.game3.audio")
  if autoLegend then
    assert(not s.fieldRating.ok and s.ground.layout and s.ground.layout.rating.ok)
    assert(s.ground.layout.theme=="cave" and not s.staticNpc)
    assert(Audio.currentSong().id==Audio.legendaryBattleSong(144))
    print("Seafoam",s.fieldRating.reason,s.fieldRating.score)
  elseif mode=="legend" or mode=="scripted" then
    assert(s.staticNpc and s.staticNpc.localId==(mode=="legend" and 3 or 5))
    local foe=s.world.actors[2]
    print("Stationary",s.staticNpc.px,s.staticNpc.py,foe.x+s.ground.ox-8,foe.y+s.ground.oy-8,foe.r)
    local path=assert(foe.spawnPath)
    assert(path[#path].x==foe.x and path[#path].y==foe.y)
    -- Articuno needs room to clear Red and the shore. Snorlax fits on
    -- its original tile. Both should have a reachable landing in the shot.
    local gap=(foe.x+s.ground.ox-s.staticNpc.px-8)^2+(foe.y+s.ground.oy-s.staticNpc.py-8)^2
    assert(gap<=(mode=="legend" and 4*16 or 0)^2)
    assert(U.shot(game,os.getenv("RTB_OUT").."/"..mode.."-opening.png"))
    if mode=="legend" then assert(Audio.currentSong().id==Audio.legendaryBattleSong(144)) end
  end
  if trainer or staged or projected or league or mode=="tower-single" then
    if projected then
      local expected=({league=77,rival=72,paired=20,solo=17,bench=17})[mode]
      local npc=assert(s.ground.rival,"projected trainer missing").npc
      print("Battle-only object",npc.graphicsId)
      assert(npc.projected and npc.graphicsId and (not expected or npc.graphicsId==expected))
      for _,id in ipairs(require("src.core.game3.objects").listActive()) do
        assert(require("src.core.game3.objects").find(id)~=npc)
      end
    elseif mode=="tower-single" then assert(s.ground.rival.npc.localId==3)
    elseif league then
      assert(s.ground.rival.npc.localId==1 and not s.ground.rival.npc.projected)
      assert(Audio.currentSong().id==Audio.role(room and room[1]=="CHAMPIONS" and "battleChampion" or "battleGymLeader"))
    end
    assert(s.ground.rival and s.ground.rival.path and s.transfer,"missing trainer")
    local pair=street or staged or projected and s.double
    local other=s.soloPairs and 3 or 4
    if pair then
      local expected=mode=="owners" and {3,4} or mode=="tower-pair" and {2,5} or mode=="route16" and {9,8} or {12,13}
      assert(s.pairTrainers,"missing partner")
      print("Owners",s.pairTrainers[1].npc.localId,s.pairTrainers[2].npc.localId,s.ground.rival.npc.localId)
      if mode=="twins" or mode=="route16" then assert(s.ground.rival==s.pairTrainers[2]) end
      for j,id in ipairs(expected) do
        local body=s.pairTrainers[j]
        assert((projected and body.npc.projected or body.npc.localId==id) and body.r==6 and s.world.actors[j==1 and 2 or other].fieldTrainer==body)
        assert(s.world.actors[j==1 and 2 or other].spawnPath)
      end
      assert(s.transfer.trainer==s.pairTrainers[1] and s.world.actors[other].withdrawn)
    end
    for _=1,180 do if s.transfer.time>.32 then break end;U.wait(1) end
    assert(U.shot(game,os.getenv("RTB_OUT").."/"..shotName.."-send.png"))
    if gym or room or paperRocket then
      local stage=s.ground
      assert(game.mods.exports.papermon.battle)
      assert(s.paintCamera.paper and s.paintCamera.depth and not stage.layout)
      if room then
        assert(s.trainerId==room[2] and stage.trainer.y-stage.rival.y>=32)
      end
      for _,body in ipairs({stage.trainer,stage.rival}) do
        local u,v=s.paintCamera.project((body.x+stage.ox-8)/16,(body.y+stage.oy-8)/16)
        assert(u>.28 and u<.72 and v>.12 and v<.96,shotName.." trainer out of frame")
      end
      if gym and gym[3]==416 then
        for y=6,7 do assert(stage.passable[y*stage.columns+5],"Vermilion gate still closed") end
      end
    end
    if pair then
      for _=1,90 do if s.transfer.actor.id==other and s.transfer.time>.31 then break end;U.wait(1) end
      assert(s.transfer.actor.id==other and s.transfer.trainer==s.pairTrainers[2])
      assert(U.shot(game,os.getenv("RTB_OUT").."/"..shotName.."-second.png"))
      if paperPair and mode=="double" then
        for _,owner in ipairs(s.pairTrainers) do
          local u=s.paintCamera.project((owner.x+s.ground.ox-8)/16,(owner.y+s.ground.oy-8)/16)
          assert(u>.28 and u<.72,"trainer behind a portrait during send-out")
        end
      end
    end
    for _=1,130 do if not s.transfer then break end;U.wait(1) end
    assert(not s.transfer and s.world.time<.1)
  end
  if mode=="win" then
    assert(s.introPrompt and s.wildIntro and s.world.time==0)
    assert(U.shot(game,os.getenv("RTB_OUT").."/intro.png"))
  end
  if mode=="boss" then
    -- Start on cooldown before any live frame, including the input taps
    -- for choosing the player's move. A charged cast cannot be interrupted.
    local enemy=s.world.actors[2]
    for _,move in pairs(enemy.moves) do enemy.cooldowns[move]=4 end
  end
  ready(s)
  for _=1,4 do
    if s.world.actors[1].moves[s.choice]:match("EMBER") then break end
    U.tap(game,"select")
  end
  assert(U.shot(game,os.getenv("RTB_OUT").."/"..shotName..".png"))
  if paperPair or paperTrainer then assert(s.paintCamera.paper,"lost 3D view during send-outs") end
  if paperExtra then assert(s.paintCamera.paper and s.paintCamera.depth and not s.ground.layout and not s.failed,shotName) end
  local function resolveKO()
    U.wait(10)
    local clock=s.world.time
    local function resumed()
      return not (s.cut or s.transfer or s.introPrompt or s.pending or s.world.winner)
    end
    for _=1,650 do
      if not screen() or resumed() then return end
      if s.evolving or s.learn[1] and not s.cut then return end
      if s.transfer and s.transfer.actor.team==2 and s.pairTrainers then
        local owner=s.transfer.actor.id==2 and 1 or 2
        assert(s.transfer.trainer==s.pairTrainers[owner])
        if s.transfer.mode=="recall" then
          s.recalls=s.recalls or {}
          s.recalls[owner]=true
        end
      end
      if s.cut and not s.cut.result then
        if s.cut.phase=="announce" and s.foeHalf then
          assert(s.cut.trainerName==(s.cut.actor.id==2 and s.trainerName or s.secondName))
          s.reserveSeen=true
        end
        if s.cut.phase=="dialogue" and s.foeHalf and s.speakers[s.page] then
          assert(s.cut.owner==s.speakers[s.page])
          s.heard=s.heard or {}
          s.heard[s.cut.owner]=true
        end
        assert(clock==s.world.time,"simulation running through KO")
        if s.cut.phase=="dialogue" and s.page==#s.pages and trainer then
          assert(s.pages[s.page]=="You won $"..(session.money-money).."!")
          s.prizeRead=true
        end
        if mode=="win" and s.cut.phase=="rewards" then
          assert(U.shot(game,os.getenv("RTB_OUT").."/rewards.png"))
        end
      end
      if s.cut and s.cut.statWindow and mode=="full-moves" then
        assert(U.shot(game,os.getenv("RTB_OUT").."/growth.png"))
      end
      if s.lossText or s.introPrompt or s.cut and (s.cut.phase=="faintText" or s.cut.phase=="rewards" or s.cut.phase=="dialogue" or s.cut.phase=="announce") then
        game:keypressed("z");U.wait(1);game:keyreleased("z")
      end
      -- A double battle can reach another KO on the first live tick.
      -- End this clock check as soon as control returns, even between taps.
      for _=1,2 do
        if resumed() then return end
        U.wait(1)
      end
    end
    error("KO sequence did not resume")
  end
  local function confirmMaster()
    U.wait(3)
    assert(s.captureFlow and s.captureFlow.phase=="confirmBall","no Master Ball confirmation")
    U.tap(game,"up");U.wait(3);U.tap(game,"a");U.wait(4)
    assert(s.ball and s.ball.caught,"throw not confirmed")
  end
  local function checkMusic()
    local song,src,worker=Audio.currentSong(),Audio._bgmSource,Audio._worker
    local volume,pos,cleanup=Audio._bgmVolume,Audio.bgmHeardPosition(),Audio.endSession
    print("Battle BGM",song and song.id,src,worker,Audio.bgmHeardPosition())
    return function()
      print("Restored BGM",Audio.currentSong() and Audio.currentSong().id,Audio._bgmSource,Audio._worker,Audio.bgmHeardPosition())
      assert(src and src==Audio._bgmSource and worker==Audio._worker and not s.musicHold)
      assert(Audio._bgmVolume==volume and Audio.endSession==cleanup)
      if screen() then
        assert(song==Audio.currentSong() and not Audio._bgmPaused)
        if pos then assert(Audio.bgmHeardPosition()>=pos) end
      else assert(Audio.currentSong().id==Audio.specialMapSong()) end
    end
  end
  local function finishCatch()
    local resumed=s.pack and checkMusic()
    local previous,pan,back,held,ducked
    local time=s.world.time
    local caught=s.ball and s.ball.caught
    for _=1,220 do
      if not screen() or mode=="pack" and not s.ball and not s.returnPan then
        if caught then
          assert(pan and previous,"missing capture handoff")
          if resumed then assert(held and ducked);resumed() end
          if mode=="pack" then assert(back and not s.captureTransition and not s.returnedToField) end
        end
        return
      end
      if s.returnPan then
        assert(not s.captureFlow and s.captureTransition)
        if s.returnPan.toActor then back=true else pan=true end
        assert(s.returnPan.duration==.8)
      end
      if resumed and not s.musicHold and s.ball and s.audio.musicGain<.5 then
        local volume=Audio._bgmSource:getVolume()
        assert(volume<=(Audio._bgmVolume or 1)*.51)
        ducked=true
      end
      assert(s.world.time==time,"combat advanced during capture")
      local phase=s.captureFlow and s.captureFlow.phase
      if phase then
        assert(s.returnedToField and pan)
        if resumed then
          held=assert(s.musicHold)
          assert(Audio.currentSong().id==require("src.core.game3.song_ids").MUS_CAUGHT)
          assert(held._bgmSource~=Audio._bgmSource and not held._bgmSource:isPlaying())
        end
      end
      if phase and phase~=previous then
        print("POST",phase);previous=phase
        if phase=="nickname" and mode=="catch" then
          assert(U.shot(game,os.getenv("RTB_OUT").."/nickname.png"))
        end
      end
      if s.ball and s.page then game:keypressed("z");U.wait(1);game:keyreleased("z")
      elseif phase=="nickname" and mode=="nickname" then
        assert(s.caught.pending and #session.party==6)
        U.tap(game,"a");U.wait(8)
        local naming=require("src.ui.game3.naming")
        assert(naming.isOpen() and s.captureFlow.phase=="naming")
        for _=1,10 do U.tap(game,"b");U.wait(2) end
        U.tap(game,"a");U.wait(4)
        s.nick=assert(naming._state.name)
        assert(#s.nick>0)
        assert(U.shot(game,os.getenv("RTB_OUT").."/naming.png"))
        U.tap(game,"start");U.wait(4);U.tap(game,"a");U.wait(4)
        assert(naming._state.pcPages and s.caught.pending)
      elseif phase=="nickname" then U.tap(game,"b")
      elseif phase then U.tap(game,"a") end
      U.wait(6)
    end
    error("stuck during capture "..tostring(previous))
  end
  local function choose(key)
    U.tap(game,"start");U.wait(3)
    assert(s.menu,"options did not open")
    for _=1,#s.menu do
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
      game:keypressed("r");U.wait(75);game:keyreleased("r");U.wait(55)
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
      for _=1,1500 do if not screen() then break end;if s.cut then resolveKO() else U.wait(1) end end
      game:keyreleased(tostring(slot))
      assert(out.result=="win")
    else
      assert(s.roamer)
      local b=s.world.actors[2]
      b.hp=b.hp-7
      local species,pid=b.species,b.battler.mon.personality
      game:keypressed("r");U.wait(75);game:keyreleased("r");U.wait(55)
      local r=session.roamer
      assert(out.result=="run" and r.active and r.hp==b.hp and r.species==species and r.personality==pid)
    end
    U.wait(50)
    assert(done() and not screen() and not Field.locked)
    print("PASS "..mode);return
  end
  if scripted then
    local function key(k,n)
      game:keypressed(k);U.wait(n or 2);game:keyreleased(k);U.wait(2)
    end
    if mode=="tutorial" then
      U.wait(20);key("z");key("c");assert(s.lesson==3)
      key("x");U.wait(475);key("z")
      assert(s.returnPan and s.returnPan.duration==.8 and not out.result)
      for _=1,55 do if not screen() then break end;U.wait(1) end
      assert(out.result=="catch" and #session.party==1 and lead.exp==exp and Bag.get(session.bag,4)==0)
    else
      local a=s.world.actors
      if mode=="bench" then
        local menu=require("src.ui.game3.party_menu")
        local ally=a[3]
        a[1].hp=0;resolveKO()
        assert(s.choosingReplacement and menu.open)
        local frozen=s.world.time
        U.tap(game,"down");U.tap(game,"a");U.tap(game,"a");U.wait(6)
        assert(menu.mode=="message","active ally accepted as reserve")
        for _=1,8 do if menu.mode=="battle_faint" then break end;U.tap(game,"a");U.wait(5) end
        U.tap(game,"down");U.tap(game,"a");U.tap(game,"a");U.wait(66)
        assert(s.introPrompt and s.index==3 and a[3]==ally and s.world.time==frozen)
        key("z")
      elseif mode=="solo" then
        assert(#a==3 and a[3].team==2 and a[3].groupSlot==2)
        key("e");assert(s.targetId==3)
        a[1].hp=0;resolveKO()
        assert(s.choosingReplacement and require("src.ui.game3.party_menu").mode=="battle_faint")
        U.tap(game,"down");U.tap(game,"a");U.tap(game,"a");U.wait(66)
        assert(s.introPrompt)
        key("z")
        assert(s.index==2 and a[1].team==1 and a[3].team==2)
      elseif mode=="paired" then
        assert(s.nativeRoster and s.foeHalf==2 and a[4].groupSlot==3)
        assert(s.aiItems.first.stock[13]==1 and not s.aiItems.second)
        -- Injure both owners. Only one has a Potion. Let the tactical
        -- policy select, wait out its reaction delay and spend it unaided.
        local injured=math.max(1,math.floor(a[2].maxHP*.2))
        a[2].hp,a[4].hp=injured,1
        -- Keep a stray hit on the 1 HP opponent from starting a second
        -- knockout while the test is checking the first trainer's reserve.
        a[4].statuses.endure={remaining=2}
        a[3].sleep=2
        U.wait(20)
        local stock=s.aiItems.first
        assert(stock.pending and stock.stock[13]==1)
        key("p")
        local frozen=s.world.time
        U.wait(45)
        assert(frozen==s.world.time and stock.stock[13]==1)
        key("p")
        for _=1,90 do if stock.used==1 then break end;U.wait(1) end
        print("Policy",stock.used,stock.stock[13],s.world.time,a[2].hp,injured,a[4].hp)
        assert(stock.used==1 and stock.stock[13]==0 and stock.last.actor==2 and a[2].hp>injured)
        assert(a[3].brain.target.team==2 and a[4].brain.target.team==1)
        s.aiItems.first.guardUntil=s.world.time+10
        s.aiItems.first.guardSeen={}
        s.aiItems.bind(a[4]);s.aiItems.bind(a[2])
        assert(a[2].statuses.mist and not a[4].statuses.mist)
        a[2].hp=0;resolveKO()
        assert(a[2].groupSlot==2 and a[4].groupSlot==3)
        a[1].hp=0;resolveKO()
        assert(s.index==2 and a[1].groupSlot==2)
      elseif mode=="owners" then
        assert(s.foeHalf==2 and s.secondName and s.secondName~=s.trainerName)
        a[2].hp=0;resolveKO()
        assert(a[2].groupSlot==2 and a[2].fieldTrainer==s.pairTrainers[1] and s.reserveSeen)
      elseif mode=="rematch" then
        assert(s.trainerId==533 and s.foes[1].level==28 and s.foes[2].level==28)
      else assert(s.exhibition) end
      for _=1,7 do
        if not screen() or s.cut then break end
        for _,actor in ipairs(a) do if actor.team==2 then actor.hp=0 end end
        resolveKO()
      end
      U.wait(60)
      assert(out.result=="win")
      if staged then assert(s.recalls[1] and s.recalls[2]) end
      if mode=="owners" then assert(s.heard[s.pairTrainers[1]] and s.heard[s.pairTrainers[2]]) end
      if s.exhibition then assert(session.money==money and exp==lead.exp)
      else assert(session.money>money) end
    end
    assert(done() and not screen() and not Field.locked)
    print("PASS "..mode);return
  end
  if special then
    assert(s.special)
    if mode=="rival" then
      for _=1,1300 do if not screen() then break end;if s.lossText then resolveKO() else U.hold(game,"right",1) end end
      U.wait(60)
      assert(out.result=="lose" and session.map==route and session.money==money and lead.hp>1)
    else
      game:keypressed("x");U.wait(1);game:keyreleased("x");confirmMaster();finishCatch()
      assert(out.result=="catch" and #session.party==2 and session.party[2].species==(mode=="legend" and 144 or 143))
    end
    assert(done() and not Field.locked and not screen())
    print("PASS "..mode);return
  end
  if mode=="metapod" then
    local Learn=require("src.core.game3.battle.learn_move")
    local prior=Learn.movesForLevels
    s.world.actors[2].hp=0
    resolveKO()
    assert(s.evolving and s.returnedToField and not s.returnPan)
    for _=1,380 do
      if not s.evolving then break end
      U.tap(game,"a");U.wait(4)
    end
    local q=assert(s.learn[1],"expected a field move on evolution")
    print("Gained",q.key)
    assert(q.key=="011:MOVE_HARDEN" and Learn.movesForLevels==prior)
    assert(U.shot(game,os.getenv("RTB_OUT").."/evolution-move.png"))
    U.tap(game,"left");U.wait(3);U.tap(game,"a");U.wait(60)
    assert(not screen() and out.result=="win" and lead.species==11)
    assert(not require("src.core.game3.pokemon").knowsMove(lead,106),"duplicate native Harden")
    game:keypressed("m");U.wait(4);game:keyreleased("m")
    assert(out.book.page.moves[4]==q.key and out.book.page.moves[1]=="011:MOVE_TACKLE")
    U.tap(game,"b");U.wait(4)
    print("PASS metapod");return
  end
  if mode=="full-moves" then
    s.world.actors[2].hp=0
    resolveKO()
    assert(s.learn[1].key=="004:MOVE_EMBER" and s.learn[2].id==52)
    U.tap(game,"b");U.wait(4)
    assert(#s.learn==1 and s.learn[1].id==52)
    U.tap(game,"left");U.wait(4);U.tap(game,"a");U.wait(70)
    assert(not screen() and lead.moves[4]==52 and lead.pp[1]==pp)
    game:keypressed("m");U.wait(4);game:keyreleased("m")
    local page=assert(out.book).page
    assert(page.moves[4]=="004:MOVE_TOXIC")
    page.selectMove("004:MOVE_EMBER")
    assert(page.rows[page.cursor]=="004:MOVE_EMBER" and page.cursor>4)
    print("PASS full-moves");return
  end
  if mode=="rocket" then
    local w=s.world
    assert(s.rocket and #s.foes>=2)
    w.actors[2].hp=math.floor(w.actors[2].maxHP*.38)
    U.wait(160)
    assert(#w.actors==2)
    U.wait(50)
    assert(#w.actors==3 and w.actors[3].battler.mon==s.foes[2])
    U.wait(65)
    assert(s.tutorial and s.tutorial.group)
    for _=1,2 do game:keypressed("z");U.wait(1);game:keyreleased("z");U.wait(4) end
    assert(U.shot(game,os.getenv("RTB_OUT").."/backup.png"))
    if paperRocket then
      for i=1,90 do
        if not s.tutorial then break end
        U.tap(game,"a")
      end
      U.wait(15)
      assert(not s.tutorial and s.paintCamera.paper and s.paintCamera.depth and not s.failed)
      local wide=s.paintCamera.tall
      assert(U.still(game,os.getenv("RTB_OUT").."/rocket-group.png"))
      w.actors[2].hp=0
      resolveKO()
      U.wait(30)
      assert(w.actors[2].withdrawn and w.actors[3].hp>0 and s.paintCamera.tall<wide)
      assert(U.still(game,os.getenv("RTB_OUT").."/rocket-survivor.png"))
    end
    for _=1,#s.foes do
      if not screen() then break end
      for _,a in ipairs(w.actors) do if a.team==2 then a.hp=0 end end
      resolveKO()
    end
    for _=1,90 do if done() then break end;U.tap(game,"a");U.wait(5)end
    assert(done() and not screen() and s.enemy==#s.foes+1 and session.money>money)
    print("PASS rocket");return
  end
  if mode=="between" or mode=="stop" then
    local actor,foe=s.world.actors[1],s.world.actors[2]
    local Scene=require("src.ui.game3.evolution_scene")
    local Learn=require("src.core.game3.battle.learn_move")
    local prior=Learn.movesForLevels
    local resumed=checkMusic()
    local key=actor.moves[1]
    actor.cooldowns[key]=3
    actor.stamina=actor.maxStamina-29;actor.staminaDelay=1
    foe.hp=0
    resolveKO()
    while s.learn[1] do U.tap(game,"b");U.wait(3) end
    assert(s.evolving and Scene.isOpen() and Scene._isBattle and not s.returnPan)
    assert(s.musicHold and not s.musicHold._bgmSource:isPlaying())
    assert(foe==s.world.actors[2] and not s.transfer)
    local t=s.world.time
    for _=1,600 do
      if not s.evolving then break end
      assert(s.world.time==t and s.world.actors[2]==foe)
      if Scene._state=="cycle" and mode=="stop" then U.tap(game,"b")
      elseif Scene._state=="congrats" or Scene._state=="cancel" then
        if not s.shot then assert(U.shot(game,os.getenv("RTB_OUT").."/"..mode.."-scene.png"));s.shot=true end
        U.tap(game,"a")
      end
      U.wait(3)
    end
    while s.learn[1] do U.tap(game,"b");U.wait(3) end
    assert(not s.evolving and Learn.movesForLevels==prior and s.shot)
    resumed()
    local expected=mode=="stop" and 4 or 5
    print("Evolution",actor.species,actor.maxStamina-actor.stamina,actor.cooldowns[actor.moves[1]],s.cut and s.cut.phase)
    assert(actor.species==expected and actor.battler.mon.species==expected and actor.battler.ability==0)
    assert(actor.battler.customPassive==out.passiveFor(actor.battler.mon))
    assert(actor.moves[1]:sub(5)==key:sub(5) and actor.cooldowns[actor.moves[1]]>2.8)
    assert(math.abs(actor.maxStamina-actor.stamina-29)<.001)
    assert(s.cut and s.cut.phase=="announce" and s.world.time==t)
    resolveKO()
    assert(s.world.actors[2]~=foe and actor.hp>0)
    assert(U.shot(game,os.getenv("RTB_OUT").."/"..mode.."-resume.png"))
    for _=1,#s.foes do
      if not screen() then break end
      s.world.actors[2].hp=0;resolveKO()
      assert(not s.evolving,"duplicate evolution at victory")
    end
    for _=1,100 do if done() then break end;U.tap(game,"a");U.wait(4) end
    assert(done() and out.result=="win" and lead.species==expected and not Field.locked)
    print("PASS "..mode);return
  end
  if mode=="duo" then
    local a=s.world.actors
    assert(s.pack and #a==3 and a[3].team==2)
    assert(a[1].lockTarget==2)
    a[2].hp=0
    resolveKO()
    assert(a[1].lockTarget==3 and a[1].selectedTarget==3,"lost lock after wild knockout")
    -- The bridge copies EXP out of the battle party at completion.
    local afterKO=s.party[1].exp
    assert(screen() and s.targetId==3 and afterKO>exp and lead.exp==exp)
    game:keypressed("x");U.wait(1);game:keyreleased("x");confirmMaster();finishCatch()
    assert(not screen() and out.result=="win" and s.enemy==2 and lead.exp==afterKO)
    assert(#session.party==2 and session.party[2].hp>0 and session.party[2].species==a[3].battler.mon.species)
    print("PASS duo");return
  end
  if mode=="pack" then
    local a=s.world.actors
    assert(s.pack and #a==4 and a[3].team==2 and a[4].team==2)
    game:keypressed("e");U.wait(2);game:keyreleased("e")
    assert(s.targetId==3)
    game:keypressed("x");U.wait(1);game:keyreleased("x");confirmMaster();finishCatch()
    assert(a[3].caught and s.targetId~=3 and #session.party==2 and session.party[2].hp>0)
    assert(lead.exp==exp and screen())
    a[2].hp,a[4].hp=0,0
    resolveKO()
    assert(not screen() and out.result=="win" and s.enemy==3 and lead.exp>exp)
    print("PASS pack");return
  end
  if mode=="boss" or league then
    assert(s.boss and s.aiTeam and s.aiSkill=="gym")
    if gym then
      assert(s.trainerId==gym[3] and s.ground.rival.npc.localId==gym[2] and not s.ground.rival.npc.projected)
      assert(s.paintCamera.depth and #s.foes>=2)
    else assert(#s.foes==(mode=="boss" and 3 or 6)) end
    local ace=s.foes[#s.foes]
    local a=s.world.actors[2]
    assert(#s.aiTeam.list(a)==#s.foes-2 and not s.aiTeam.valid(a,ace))
    if mode=="boss" and not gym then
      assert(s.foes[2].species==75 and ace.species==95)
      -- Let the policy choose a legal switch under a Perish Song countdown.
      local initial=a.brain
      assert(not a.attack and a.brain.tactics.skill=="gym")
      a.statuses.perish_song={remaining=1.45,duration=3}
      for _=1,80 do if s.transfer then break end;U.wait(1) end
      print("Brock switch",initial.reason,initial.tactics.switches,s.world.time)
      assert(s.transfer and s.transfer.mode=="recall" and initial.tactics.switches==1)
      U.wait(101)
      assert(s.foes[1].species==75 and s.foes[2].species==74)
      assert(s.brain~=initial and s.brain==s.world.actors[2].brain)
    end
    for n=1,#s.foes do
      local enemy=s.world.actors[2]
      if room then assert(s.paintCamera.paper and s.paintCamera.depth and not s.failed) end
      if gym then
        -- Some leaders use native four-move reserves.
        assert(#enemy.moves>0 and enemy.hp>0,("slot %d species %d HP %d"):format(n,enemy.species,enemy.hp))
        assert(s.paintCamera.paper and s.paintCamera.depth and not s.failed)
      else assert(#enemy.moves==8 and enemy.hp>0) end
      if n==#s.foes then
        assert(enemy.battler.mon==ace)
        if gym or room then assert(U.still(game,os.getenv("RTB_OUT").."/"..shotName.."-ace.png")) end
      end
      enemy.hp=0
      resolveKO()
    end
    for _=1,110 do if done() then break end;U.tap(game,"a");U.wait(6)end
    assert(done() and not screen() and out.result=="win" and session.money>money and lead.exp>exp)
    if room then assert(session.map==route and s.trainerId==room[2]) end
    if gym then assert(session.map==gym[1] and Player.cellX==session.x and Player.cellY==session.y) end
    print("PASS "..shotName);return
  end
  if mode=="twins" or mode=="route16" then
    local a=s.world.actors
    local other=mode=="twins" and 3 or 4
    game:gamepadpressed(nil,"b");U.wait(1);game:gamepadreleased(nil,"b")
    assert(a[1].lockTarget==other)
    if mode=="route16" then
      game:keypressed("q");U.wait(1);game:keyreleased("q")
      assert(not a[1].lockTarget)
    end
    a[other].hp=0;resolveKO()
    assert(a[other].withdrawn and s.recalls[2] and not s.recalls[1])
    assert(s.targetId==2 and a[1].lockTarget==(mode=="twins" and 2 or nil))
    a[2].hp=0;resolveKO()
    for _=1,110 do if done() then break end;U.tap(game,"a");U.wait(5) end
    assert(done() and s.recalls[1] and s.prizeRead and out.result=="win")
    print("PASS "..mode);return
  end
  if mode=="double" then
    local a=s.world.actors
    if s.paintCamera.paper then
      local function framed()
        local project=s.paintCamera.project
        for j,f in ipairs(a) do
          local u,v,tile=project((f.x+s.ground.ox-8)/16,(f.y+s.ground.oy-8)/16)
          print("Frame",j,u,v,tile)
          assert(u>.07 and u<.93 and v>tile*1.5 and v<.87,"fighter outside the view")
        end
      end
      framed()
      -- Only the second pair moves. Settle the camera without letting
      -- the simulation consume any inputs or change the result.
      local c,d=a[3],a[4]
      local cx,cy,dx,dy,age=c.x,c.y,d.x,d.y,s.age
      local before=s.paintCamera.tall
      c.x,c.y=a[1].x-6*16,a[1].y
      d.x,d.y=a[2].x+6*16,a[2].y+16
      s.age=age+2
      -- The same twins are bystanders in the wild Route 8 fixture.
      -- Here each one should appear exactly once, as a trainer.
      local collect=s.frame.collectActors
      local seen={}
      s.frame.collectActors=function(list,...)
        seen={}
        for _,part in ipairs(list) do
          local npc=part.eventObject
          if npc then seen[npc]=(seen[npc] or 0)+1 end
        end
        return collect(list,...)
      end
      assert(U.still(game,os.getenv("RTB_OUT").."/double-spread.png"))
      s.frame.collectActors=collect
      assert(seen[s.ground.rival.npc]==1 and seen[s.ground.partner.npc]==1,"duplicate or missing trainer")
      assert(s.paintCamera.tall>before+1,"second pair ignored")
      framed()
      c.x,c.y=a[1].x-3*16,a[1].y-2*16
      d.x,d.y=a[2].x+3*16,a[2].y+10*16
      s.age=age+4
      assert(U.still(game,os.getenv("RTB_OUT").."/double-depth.png"))
      framed()
      c.x,c.y,d.x,d.y,s.age=cx,cy,dx,dy,age+6
      assert(U.still(game,os.getenv("RTB_OUT").."/double-regroup.png"))
      s.age=age
    end
    assert(s.double and #a==4 and a[1].team==a[3].team and a[2].team==a[4].team)
    assert(a[1].lockTarget==2)
    game:keypressed("e");U.wait(2);game:keyreleased("e")
    assert(a[1].lockTarget==4 and s.targetId==4)
    if paperPair then assert(s.paintCamera.paper,"lost 3D view on target change") end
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
    U.wait(2)
    assert(U.shot(game,os.getenv("RTB_OUT").."/gamepad-moves.png"))
    assert(not s.keyboard and s.moveHud.slots[slot].pressed)
    local count=0
    for _=1,150 do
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
    if screen() and (s.cut or s.pending or w.winner) then resolveKO() end
    assert(not screen() and (out.result=="run" or out.result=="win"))
    print("PASS water");return
  end
  if mode=="settings" or mode=="camera" or mode=="moves" then
    local w=s.world
    local a,b=w.actors[1],w.actors[2]
    local function key(k,n)
      game:keypressed(k);U.wait(n or 2);game:keyreleased(k);U.wait(2)
    end
    assert(b.tacticalControlled and b.brain.tactics.skill=="wild" and not b.brain.tacticalFallback)
    b.sleep=20
    if mode=="settings" then
      assert(s.holdToUse and not s.frame.projection and renderer.worldViewSize==originalSize)
      assert(s.item==13)
      a.hp=a.maxHP-12
      key("x")
      assert(not s.itemHold and Bag.get(session.bag,13)==2)
      game:keypressed("x");U.wait(1)
      assert(s.itemHold)
      -- Advance the physical-input timestamp without stalling the test runner.
      s.itemHold.started=s.itemHold.started-.51
      U.wait(3);game:keyreleased("x");U.wait(3)
      assert(Bag.get(session.bag,13)==1 and a.hp==a.maxHP)
      key("v")
      assert(a.attack and a.attack.key=="004:MOVE_SCRATCH")
    elseif mode=="moves" then
      local names={"METAL_CLAW","DRAGON_CLAW","MEGA_PUNCH","ROCK_SLIDE"}
      -- Stage four authored Charizard-line recipes on their actual species.
      -- Input, cast acceptance, costs, feedback and painting run normally.
      b.maxHP,b.hp=4000,4000
      for n,name in ipairs(names) do
        local id="004:MOVE_"..name
        a.moves[n]=id
        a.stamina=a.maxStamina
        local prior=w.nextAttack
        game:keypressed(tostring(n))
        U.wait(7)
        assert(w.nextAttack>prior and a.stamina<a.maxStamina,name)
        assert(s.moveMessages[1].text:find(w.library.moves[id].name,1,true))
        assert(U.shot(game,os.getenv("RTB_OUT").."/"..name..".png"))
        game:keyreleased(tostring(n))
        for _=1,180 do
          if not a.attack and a.hurt<=0 and s.hitLag<=0 then break end
          U.wait(1)
        end
        assert(screen()==s and not a.attack and not s.failed,name)
      end
    else
      local met=math.max(1,lead.metLevel or 1)
      assert(a.maxStamina==92+math.floor((met-1)*.75+.5)+lead.level-met and a.staminaRegen==13.9)
      a.stamina,a.staminaDelay=20,.3
      local start=w.time
      U.wait(12);assert(a.stamina==20)
      U.wait(25)
      assert(math.abs(a.stamina-20-(w.time-start-.3)*13.9)<.001)
      local startView=s.paintCamera
      local width,height=originalSize(renderer)
      local function steady()
        assert(renderer.worldViewSize==originalSize and renderer.endWorldPass==originalPass)
        assert(not s.projected and not s.frame.projection and not s.canvas)
        assert(s.lastCamera.width==width and s.lastCamera.height==height)
        assert(s.paintCamera.x==startView.x and s.paintCamera.y==startView.y)
      end
      local origin=b.x
      b.x=a.x+165
      U.wait(42)
      steady()
      print("Fixed view",width,height,"Stamina",a.maxStamina,a.staminaRegen)
      assert(U.shot(game,os.getenv("RTB_OUT").."/distant-foe.png"))
      b.x=origin
      U.wait(20)
      steady()
      -- The flat field still supports Confusion without a renderer override.
      a.statuses.confuse={elapsed=.35,remaining=1,ticks=0}
      U.wait(5)
      assert(s.frame.fieldEffect and not s.failed)
      assert(U.shot(game,os.getenv("RTB_OUT").."/confusion.png"))
      steady()
      a.statuses.confuse=nil
      b.hp=0
      U.wait(10)
      steady()
      assert(s.cut.phase=="faint" and s.clock.rate==.4)
      local time=w.time
      assert(U.shot(game,os.getenv("RTB_OUT").."/knockout.png"))
      U.wait(15)
      steady()
      assert(s.cut.phase=="faint" and w.time==time)
      resolveKO()
      assert(out.result=="win" and not screen())
    end
    if screen() then key("r",70);U.wait(48) end
    assert(not screen() and not s.canvas and renderer.worldViewSize==originalSize and renderer.endWorldPass==originalPass)
    print("PASS "..mode);return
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
      key("p");assert(s.clock.rates.pause==0)
      local stopped=w.time
      U.wait(6);assert(w.time==stopped)
      key("p");assert(not s.clock.rates.pause)
      key("q");assert(not a.lockTarget)
      game:keypressed("j");U.wait(2)
      assert(a.manualAim and s.ax<-.9)
      key("3",8)
      game:keyreleased("j")
      assert(a.stamina<100 and s.choice==3)
      key("q");assert(a.lockTarget==2)
      for _=1,120 do
        if not a.attack and a.hurt==0 and s.hitLag<=0 and a.stamina>=45 then break end
        U.wait(1)
      end
      key("space");assert(a.dodge or a.dodgeCooldown>0)
      key("]");assert(s.selectedSlot==3 and s.clock.rates.selector==0)
      stopped=w.time;U.wait(10);assert(w.time==stopped)
      key("tab");assert(not s.transfer and s.notice=="Finish this action first.")
      for _=1,90 do if not a.dodge and a.dodgeRecovery<=0 and a.hurt<=0 then break end;U.wait(1) end
      key("tab");assert(s.transfer);U.wait(98);assert(s.index==3 and s.world==w)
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
      key("q")
      a.x,a.y=(row+.5)*16-g.ox,28-g.oy
      U.wait(4)
      local before=s.paintCamera.y
      U.hold(game,"up",52)
      print("Scroll",before,s.paintCamera.y,"world y",a.y+g.oy,"neighbors",#g.tiles-1)
      assert(a.y+g.oy<0 and s.paintCamera.y<before-27)
      U.wait(12)
      assert(math.abs(a.y+g.oy-s.paintCamera.y-pan._viewH/2)<=25)
      assert(session.map==route and Player.cellX==ox and Player.cellY==oy)
      assert(U.shot(game,os.getenv("RTB_OUT").."/seam.png"))
      local far=assert(g.region.byId.FR_CERULEAN_CITY)
      assert(far.cover and #Map.world>=#g.region.maps-1)
      local pending=#g.region.pending
      a.x,a.y=(far.ox+far.w/2)*16-g.ox,(far.oy+far.h/2)*16-g.oy
      U.wait(20)
      assert(#g.region.pending<pending and session.map==route)
      print("Distant",s.paintCamera.x,s.paintCamera.y,s.lastCamera.x,s.lastCamera.y,a.x+g.ox,a.y+g.oy,pan._viewW,pan._viewH)
      assert(math.abs(s.paintCamera.x+pan._viewW/2-a.x-g.ox)<=41)
      assert(math.abs(s.paintCamera.y+pan._viewH/2-a.y-g.oy)<=25)
      assert(U.shot(game,os.getenv("RTB_OUT").."/distant.png"))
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
      key("tab");U.wait(98)
      assert(s.index==2 and s.world==w and grid:burningAt(x,y))
      grid:wet(x,y,10);assert(not grid:burningAt(x,y))
      grid:freeze(x,y,10);assert(grid:iceAt(x,y))
      grid:heat(x,y,10,a,902,1);assert(grid:wetAt(x,y) and not grid:iceAt(x,y))
      print("Wet, steam, ignition, switch, douse, freeze, melt",grid.steamCount)
    end
    if mode=="scroll" then
      game:keypressed("r")
      for _=1,90 do if s.returnPan then break end;U.wait(1) end
      game:keyreleased("r")
      assert(s.returnPan)
      local clock=w.time
      local function distance()
        return math.abs(pan.cameraPanX-s.basePanX)+math.abs(pan.cameraPanY-s.basePanY)
      end
      local start=distance()
      local previous,midway=start,false
      for _=1,55 do
        if not s.returnPan then break end
        assert(screen()==s and not out.result and w.time==clock)
        local d=distance()
        assert(d<=previous,"camera moved away from Red")
        if d>start*.4 and d<start*.6 then midway=true end
        previous=d
        U.wait(1)
      end
      assert(midway and distance()==0,"expected a pan to Red before leaving combat")
      assert(s.lastCamera.x==math.floor(Player.px+8-s.lastCamera.width/2)+s.basePanX)
      assert(s.lastCamera.y==math.floor(Player.py+8-s.lastCamera.height/2)+s.basePanY)
    else
      key("r",70);U.wait(55)
    end
    assert(out.result=="run" and not screen() and not Field.locked)
    assert(pan.cameraPanX==s.basePanX and pan.cameraPanY==s.basePanY)
    assert(Player.cellX==ox and Player.cellY==oy)
    print("PASS "..mode);return
  end
  if mode=="book" then
    assert(s.world.actors[1].moves[2]:match("EMBER"))
    game:keypressed("2");U.wait(12);game:keyreleased("2")
    assert(s.choice==2 and s.world.actors[1].stamina<100)
    choose("run");U.tap(game,"a");U.wait(55)
    assert(out.result=="run" and lead.pp[1]==pp and lead.ability==originalAbility)
    print("PASS book");return
  end
  if mode=="forced" then
    s.world.actors[1].hp=0;resolveKO()
    local menu=require("src.ui.game3.party_menu")
    local summary=require("src.ui.game3.summary_menu")
    local frozen=s.world.time
    local function press(button)U.tap(game,button);U.wait(5)end
    local function moves()
      game:keypressed("m");U.wait(4);game:keyreleased("m")
      local view=assert(out.book,"moves missing")
      assert(view.viewOnly and view.mon==s.party[3])
      local key,fourth=view.page.moves[1],view.page.moves[4]
      game:keypressed("4");U.wait(3);game:keyreleased("4")
      assert(view.page.moves[1]==key and view.page.moves[4]==fourth)
      press("a");assert(view.page.mode=="details")
      assert(U.shot(game,os.getenv("RTB_OUT").."/replacement-detail.png"))
      press("b");press("b")
      assert(not out.book and s.choosingReplacement)
    end
    assert(s.choosingReplacement and menu.open and s.party[1].hp==0)
    assert(menu._party[1]==s.party[1] and menu.mode=="battle_faint")
    assert(U.shot(game,os.getenv("RTB_OUT").."/replacement.png"))
    press("b");assert(s.choosingReplacement and menu.open)
    press("a");press("a")
    assert(menu.mode=="message","fainted fighter accepted")
    for _=1,8 do if menu.mode=="battle_faint" then break end;press("a") end
    press("down");press("down")
    print("Replacement selection",menu.cursor,menu.mode)
    assert(menu.cursor==3)
    moves()
    press("a");press("down");press("a")
    assert(summary.isOpen() and summary._cursor==3)
    moves()
    press("right");U.wait(22);press("right");U.wait(22)
    assert(summary._page==summary.PAGE_MOVES and not summary._slide.active)
    assert(U.shot(game,os.getenv("RTB_OUT").."/replacement-tab.png"))
    press("a");U.wait(10)
    assert(summary._page==summary.PAGE_MOVES and not summary._slide.active)
    assert(U.shot(game,os.getenv("RTB_OUT").."/replacement-tab-details.png"))
    press("b");assert(summary.isOpen())
    press("b");U.wait(18)
    assert(not summary.isOpen() and menu.cursor==3 and menu.mode=="battle_faint")
    assert(frozen==s.world.time)
    press("a");press("a");U.wait(10)
    assert(s.transfer and s.transfer.mode=="send" and s.transfer.trainer==s.ground.trainer)
    assert(s.transfer.actor==s.world.actors[1] and s.world.time==frozen)
    assert(U.shot(game,os.getenv("RTB_OUT").."/replacement-send.png"))
    U.wait(55)
    assert(not s.choosingReplacement and s.index==3 and not s.transfer and s.world.actors[1].species==1)
    assert(s.introPrompt and s.world.time==frozen and not s.releaseSummary)
    press("a")
    choose("run");U.tap(game,"a");U.wait(55)
    assert(out.result=="run" and session.party[1].hp==0)
    print("PASS forced");return
  end
  if mode=="switch" then
    choose("slot")
    assert(U.shot(game,os.getenv("RTB_OUT").."/pause.png"))
    U.tap(game,"a");U.wait(20)
    assert(s.transfer and s.transfer.mode=="recall")
    local frozen=s.world.time
    assert(s.transfer.trainer==s.ground.trainer and s.transfer.actor==s.world.actors[1])
    U.wait(9)
    assert(U.shot(game,os.getenv("RTB_OUT").."/recall.png"))
    U.wait(26)
    assert(s.transfer and s.transfer.mode=="send" and frozen==s.world.time)
    assert(s.transfer.trainer==s.ground.trainer and s.transfer.actor==s.world.actors[1])
    assert(U.shot(game,os.getenv("RTB_OUT").."/switch-beam.png"))
    U.wait(15)
    assert(U.shot(game,os.getenv("RTB_OUT").."/send.png"))
    U.wait(32)
    assert(s.index==2 and s.world.actors[1].species==7)
    U.hold(game,"right",15)
    assert(U.shot(game,os.getenv("RTB_OUT").."/switched.png"))
    choose("run");U.tap(game,"a");U.wait(55)
    assert(out.result=="run" and session.party[1]==lead)
    print("PASS switch");return
  elseif mode=="passive" or mode=="reload" then
    if mode=="reload" then
      assert(out.passiveFor(lead)=="cinder_step")
      assert(s.world.actors[1].moves[2]:match("EMBER"),"field assignment did not persist")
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
      game:keypressed("m");U.wait(4);game:keyreleased("m")
      U.tap(game,"down");U.tap(game,"down")
      game:keypressed("2");U.wait(3);game:keyreleased("2")
      assert(out.book.page.moves[2]:match("EMBER"))
      U.tap(game,"b");U.wait(3)
      assert(game:saveGame()~=false)
    end
    assert(lead.kantoPassiveId==nil)
    print("PASS "..mode)
    return
  elseif mode=="catch" or mode=="box" or mode=="nickname" then
    choose("ball");U.wait(8)
    assert(s.menu,"missing ball selector")
    assert(s.menu[s.cursor].ball==1)
    U.tap(game,"a");confirmMaster();U.wait(7)
    assert(s.ball and s.ball.caught and s.ball.shakes==3)
    if mode=="catch" then assert(U.shot(game,os.getenv("RTB_OUT").."/throw.png")) end
    finishCatch()
    print("CATCH",out.result,#session.party,s.caught and s.caught.location)
    assert(s.caught and s.caught.location==(mode=="catch" and "party" or "pc"))
    if mode~="catch" then
      local Storage=require("src.core.game3.storage")
      local store=Storage.ensure(session)
      local boxed=Storage.getBoxMon(store,s.caught.box,s.caught.slot)
      assert(#session.party==6 and not s.caught.pending and boxed.species==s.caught.species)
      if mode=="nickname" then assert(boxed.nickname==s.nick and s.nick) end
    end
    assert(out.result=="catch" and Bag.get(session.bag,1)==0)
    if mode=="catch" then
      assert(#session.party==2)
      assert(out.passiveFor(session.party[2])==s.world.actors[2].battler.customPassive)
    end
    assert(not Stack.busy() and not Field.locked)
    print("PASS "..mode);return
  elseif mode=="loss" then
    for _=1,1200 do
      if not screen() then break end
      if s.lossText then resolveKO() else U.hold(game,"right",1) end
    end
    U.wait(180)
    assert(out.result=="lose" and lead.hp>1 and lead.exp==exp)
    print("PASS loss");return
  elseif mode=="run" then choose("run");U.tap(game,"a") else
    for _=1,3000 do
      if mode=="win" and not s.shot and #s.world.projectiles>=1 then
        U.wait(6)
        s.shot=true
        assert(U.shot(game,os.getenv("RTB_OUT").."/ember.png"))
      end
      if not screen()then break end
      if mode=="win" and s.cut and s.cut.contact then
        assert(s.hitLag==0 and s.clock.rate==.4)
        assert(U.shot(game,os.getenv("RTB_OUT").."/contact.png"))
      end
      if s.cut or s.introPrompt or s.lossText then
        resolveKO()
        if s.fire then game:keyreleased(s.fire);s.fire=nil end
      elseif s.learn[1] then
        local q=s.learn[1]
        print("Move offer",q.key or q.name)
        if mode=="learn" and q.key and q.key:match("EMBER") then
          assert(U.shot(game,os.getenv("RTB_OUT").."/assign.png"))
          U.tap(game,"left");U.wait(3);U.tap(game,"a");U.wait(3)
        else U.tap(game,"b");U.wait(4) end
      elseif s.evolving then
        assert(s.returnedToField and not s.returnPan)
        U.tap(game,"a");U.wait(4)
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
    for _=1,120 do
      if done() then break end
      U.tap(game,"a")
      U.wait(6)
    end
    print("Progress",done(),session.money,money,s.enemy)
    assert(done() and session.money>money and s.enemy>=3 and lead.exp>exp and s.prizeRead)
  end
  if mode=="learn" then
    assert(s.world.actors[1].moves[4]=="004:MOVE_EMBER")
    assert(lead.level>level and require("src.core.game3.pokemon").knowsMove(lead,52),"no Ember")
  elseif mode=="evolve" then assert(lead.species==5,"no Charmeleon") end
  assert(out.result==(mode=="run" and "run" or "win") and not Field.locked and not Stack.busy())
  if mode=="win" or mode=="trainer" then
    -- Both fixtures have one participant and no held item or trade bonus.
    local Experience=require("src.core.game3.battle.experience")
    local expected=0
    for _,foe in ipairs(s.foes) do
      expected=expected+Experience.gainFor(foe.species,foe.level,{trainer=trainer})
    end
    print("EXP earned / native",lead.exp-exp,expected)
    assert(lead.exp-exp==expected,"unexpected EXP modifier")
  end
  if mode=="win" then
    assert(lead.exp>exp and lead.pp[1]==pp and lead.ability==originalAbility)
    assert(s.world.actors[1].stamina<s.world.actors[1].maxStamina and s.shot)
    print("Audio cues",s.audio.pool.stats.played)
    assert(s.audio.closed and s.audio.pool.stats.played>=2)
  end
  print("PASS "..mode)
end

-- A Hoenn party and wild encounter on a real map in the active game.
local U=require("tests.drivers.util")
return function(game)
  assert(love.filesystem.getIdentity():match("^rtb%-test%-"))
  dofile(assert(os.getenv("RTB_PREPARE")))(game)
  local profile=require("src.core.game3.profile").active()
  local Pokemon=require("src.core.game3.pokemon")
  local Party=require("src.core.game3.party")
  local Map=require("src.core.game3.map")
  local Player=require("src.core.game3.player")
  local Bridge=require("src.core.game3.battle_bridge")
  local out=assert(game.mods.exports.field_rush)
  game:_handleBootAction({action="new_game",name="TEST"})
  U.wait(240)
  local session=assert(game.session)
  session.party={}
  require("src.core.game3.rng").SeedRng(0x2026)
  local function species(dex)return assert(Pokemon.speciesFromNational(dex)) end
  local case=os.getenv("RTB_CASE")
  local visitors=case=="visitors"
  local cover=visitors or case=="cover" or case=="surfaces" or case=="ridge" or case=="shore" or case=="crowd"
  for _,dex in ipairs({cover and 4 or 254,visitors and 1 or 257,260,386,351}) do Party.giveMon(session,species(dex),55) end
  -- Seed known native moves, as on an imported party.
  local starterMoves={cover and 53 or 348,visitors and 22 or 299,330,354}
  for slot,id in ipairs(starterMoves) do session.party[slot].moves[1]=id end
  local route=profile.family=="rse" and profile.map.enginePrefix.."ROUTE101" or "FR_ROUTE_1"
  if not game.data.maps[route] then route=profile.map.enginePrefix.."ROUTE_101" end
  local x,y=9,10
  if profile.family=="frlg" then y=18 end
  local elevation=os.getenv("RTB_CASE")=="elevation"
  if visitors or case=="crowd" then route,x,y="FR_ROUTE_8",37,5 end
  if case=="surfaces" then route,x,y="FR_ROUTE_8",43,3 end
  if case=="ridge" or case=="shore" then route,x,y="FR_ROUTE_12",14,107 end
  if elevation then route,x,y="FR_ROUTE_12",8,42 end
  Map.load(nil,game,route,{x=x,y=y,facing="right"})
  session.x,session.y,session.facing=x,y,"right"
  Player.cellX,Player.cellY,Player.px,Player.py=x,y,x*16,y*16
  Player.targetX,Player.targetY,Player.facing=x,y,"right"
  U.wait(90)
  print("Map",profile.id,session.map,Player.cellX,Player.cellY)
  if case=="headquarters" then case="indoors" end
  if case=="islands" then case="atlas" end
  if case=="party_perf" or case=="paper_perf" or case=="paper_arenas" or case=="paper_courts"
     or visitors or case=="attacks" or case=="moves3d" or case=="scenery" or case=="indoors" or case=="atlas" then
    return dofile(assert(os.getenv("RTB_PREPARE")):gsub("prepare.lua$",case..".lua"))(game,U,out)
  end
  if cover or elevation or os.getenv("RTB_CASE")=="occlusion" then
    return dofile(assert(os.getenv("RTB_PREPARE")):gsub("prepare.lua$","occlusion.lua"))(game,U,out)
  end
  if os.getenv("RTB_CASE")=="compatibility" then
    return dofile(assert(os.getenv("RTB_PREPARE")):gsub("prepare.lua$","compatibility.lua"))(game,U,profile,out)
  end
  local function tap(key)
    game:keypressed(key);U.wait(3);game:keyreleased(key);U.wait(3)
  end
  if os.getenv("RTB_CASE")=="regression" then
    return dofile(assert(os.getenv("RTB_PREPARE")):gsub("prepare.lua$","field_regression.lua"))(game,U,profile,out)
  end
  if os.getenv("RTB_CASE")=="arenas" then
    return dofile(assert(os.getenv("RTB_PREPARE")):gsub("prepare.lua$","arenas.lua"))(game,U,profile,out)
  end
  tap("m")
  local page=assert(out.book,"Known Moves did not open").page
  assert(page.moves[1]=="254:MOVE_LEAF_BLADE" and page.brief)
  assert(U.shot(game,os.getenv("RTB_OUT").."/gen3-moves.png"))
  tap("right")
  assert(page.mode=="details")
  assert(U.shot(game,os.getenv("RTB_OUT").."/gen3-details.png"))
  tap("x")
  tap("e")
  assert(out.book.page.moves[1]=="257:MOVE_BLAZE_KICK")
  tap("e")
  assert(out.book.page.moves[1]=="260:MOVE_MUDDY_WATER")
  tap("e")
  assert(out.book.page.moves[1]=="386:MOVE_PSYCHO_BOOST")
  tap("x")
  assert(not out.book)
  local result
  local checkItems=os.getenv("RTB_CASE")=="gen3"
  if checkItems then
    local bag=require("src.core.game3.bag")
    for _,id in ipairs({13,4,139}) do assert(bag.add(session.bag,id,2)) end
  end
  assert(Bridge.startWild(nil,game,{species=species(262),level=30},{done=function(r)result=r end}))
  for _=1,240 do if out.active then break end;U.wait(1) end
  local s=assert(out.active,"native battle fallback")
  local w=s.world
  assert(w.actors[1].species==254 and w.actors[2].species==262)
  local lib=w.library
  if os.getenv("RTB_CASE")=="arena-survey" then
    s.finish("run")
    U.wait(90)
    assert(not out.active)
    return dofile(assert(os.getenv("RTB_PREPARE")):gsub("prepare.lua$","arena_survey.lua"))(game,profile,lib)
  end
  local read=function(file) return assert(love.filesystem.load("mods/field_rush/"..file..".lua"))() end
  local native=read("native_move")
  local cost=read("loadout")(lib,native).cost
  local names={}
  local n=0
  for dex=1,386 do
    local key=tostring(dex)
    assert(Pokemon.national(species(dex))==dex)
    assert(lib.bodies[key].species_id==dex)
    assert(#lib.fieldMoves[key]>0 and #lib.defaultFieldMoves[key]>0,key)
    for _,row in ipairs(lib.fieldMoves[key]) do
      local r=assert(lib.moves[row.key])
      local id=native(r)
      assert(cost(row.key)>0 and id>0 and id<=354,row.key)
      names[r.name]=true
      assert(r.adaptation.species==dex and #r.release_events==8,row.key)
      for _,fx in ipairs(r.required_effects) do assert(lib.effects[tostring(fx)],row.key) end
      n=n+1
    end
  end
  local count=0
  for name in pairs(names) do count=count+1 end
  assert(count==(profile.family=="frlg" and 353 or 350),count)
  assert(lib.evolutionParents["254"]==253 and lib.evolutionParents["253"]==252)
  assert(lib.moves["367:MOVE_WHIRLPOOL"] and lib.moves["368:MOVE_WHIRLPOOL"])
  for i,key in ipairs({"254:MOVE_LEAF_BLADE","257:MOVE_BLAZE_KICK","260:MOVE_MUDDY_WATER","386:MOVE_PSYCHO_BOOST"}) do
    assert(native(assert(lib.moves[key]))==starterMoves[i],key)
  end
  print("Verified 386 species,",count,"techniques and",n,"field moves")
  U.wait(30)
  local function confirm() game:keypressed("z");U.wait(1);game:keyreleased("z") end
  for _=1,450 do
    assert(out.active==s and not s.failed,tostring(s.failed))
    if not (s.transfer or s.introPrompt or s.wildIntro or s.tutorial) then break end
    if s.introPrompt or s.tutorial then confirm() end
    U.wait(2)
  end
  -- Keep the target still before the first AI decision. A dodge already
  -- underway can otherwise carry it past the caster during the windup.
  local a,b=w.actors[1],w.actors[2]
  b.attack,b.dodge,b.sleep=nil,nil,5
  for _,key in pairs(b.moves) do b.cooldowns[key]=600 end
  U.wait(20)
  assert(w.time>0 and s.paintCamera and out.active==s and not s.failed,tostring(s.failed))
  assert(a.moves[1]=="254:MOVE_LEAF_BLADE",a.moves[1])
  if checkItems then
    for _,id in ipairs({13,4,139}) do
      if id~=13 then
        game:gamepadpressed(nil,"dpdown");U.wait(2);game:gamepadreleased(nil,"dpdown")
      end
      if id==139 then a.heldItemCue={id=id,untilTime=w.time+1} end
      assert(U.shot(game,os.getenv("RTB_OUT").."/item-"..id..".png"))
      assert(s.item==id and s.selectorHud.itemIcon,"missing item "..id.." selected "..tostring(s.item))
    end
    a.heldItemCue=nil
    s.clock:set("selector",nil)
    print("PASS battle item icons",profile.id)
  end
  -- Exercise the real animation atlas and portrait crops on every host game.
  local art=s.portraits:artFor(1)
  for _,box in ipairs({assert(art.bounds),assert(art.trainerBounds)}) do
    assert(box.w>0 and box.h>0 and (box.w<64 or box.h<64),"Uncropped HUD portrait")
  end
  local shiny=a.shiny
  a.shiny=true
  s.shinyAppearance.start(s,a)
  U.wait(4)
  assert(s.shinyEntries[a] and s.shinyEntries[a].time>0 and not s.failed)
  assert(U.shot(game,os.getenv("RTB_OUT").."/shiny.png"))
  a.shiny=shiny
  U.wait(45)
  assert(not (s.shinyEntries and s.shinyEntries[a]) and not s.failed)
  if os.getenv("RTB_CASE")=="upgraded" then
    return dofile(assert(os.getenv("RTB_PREPARE")):gsub("prepare.lua$","upgraded_moves.lua"))(game,s,U)
  end
  b.hp,b.maxHP=4000,4000
  b.x,b.y=a.x+22,a.y
  a.cooldowns[a.moves[1]]=0
  game:keypressed("1");U.wait(6);game:keyreleased("1")
  assert(a.attack and a.attack.key==a.moves[1] and a.stamina<a.maxStamina,"Leaf Blade cast")
  assert(U.shot(game,os.getenv("RTB_OUT").."/gen3.png"))
  U.wait(90)
  assert(out.active==s and not s.failed and b.hp<4000,"Leaf Blade contact")
  dofile(assert(os.getenv("RTB_PREPARE")):gsub("prepare.lua$","gen3_calls.lua"))(game,s,U)
  if profile.id=="firered" then
    dofile(assert(os.getenv("RTB_PREPARE")):gsub("prepare.lua$","gen3_moves.lua"))(game,s,U)
  end
  -- Switch to a real Castform so the HUD and the fighter draw the
  -- same weather form without mutating the saved monster or its typing.
  b.sleep=30
  s.replace(a,5)
  U.wait(15)
  local castform=w.actors[1]
  b.x,b.y=castform.x+52,castform.y
  castform.lockTarget,castform.facing=nil,0
  local original=castform.battler.type1
  assert(castform.species==351)
  for _,entry in ipairs({{"clear",0},{"sun",1},{"rain",2},{"hail",3},{"sand",0}}) do
    local weather,form=unpack(entry)
    w.weather=weather~="clear" and {name=weather,duration=6,remaining=6} or nil
    U.wait(22)
    local body=lib.castform[weather]
    assert((body and body.form or 0)==form)
    local portrait=s.portraits:artFor(1)
    assert(portrait.pokemon==Pokemon.monFrontPic(session.party[5],form) and portrait.pokemon)
    assert(castform.battler.type1==original and not s.failed)
    if profile.id=="firered" then
      assert(U.shot(game,os.getenv("RTB_OUT").."/castform-"..weather..".png"))
    end
    if body then
      castform.shiny=true
      U.wait(3)
      castform.shiny=false
    end
  end
  w.weather={name="rain",duration=6,remaining=.05}
  U.wait(16)
  assert(not w.weather and s.portraits:artFor(1).pokemon==Pokemon.monFrontPic(session.party[5],0))
  s.replace(castform,1)
  U.wait(20)
  assert(w.actors[1].species==254)
  print("PASS Castform",profile.id)
  local temporary={}
  for k in pairs(w.borrowedRecipes) do temporary[#temporary+1]=k end
  assert(#temporary>=10)
  b.hp=0
  for _=1,700 do
    if result then break end
    if s.cut or s.introPrompt then confirm() end
    U.wait(3)
  end
  assert(result=="win" and not out.active and out.result=="win",tostring(result))
  for _,key in ipairs(temporary) do assert(not lib.moves[key],key.." leaked after battle") end
  assert(session.party[1].species==species(254) and session.party[1].moves[1]==348)
  if profile.family=="rse" then
    -- Native trainer 414 is Beck in Hoenn, Brock in Kanto.
    U.wait(60)
    local foe=assert(require("src.core.game3.scripting.trainers").foeFromId(414))
    local team=foe.party
    result=nil
    assert(Bridge.start(nil,game,foe,{trainerId=414,done=function(r)result=r end}))
    for _=1,240 do if out.active then break end;U.wait(1) end
    local t=assert(out.active,"trainer fallback")
    assert(not t.boss and not t.rocket and #t.foes==#team)
    for i,m in ipairs(team) do assert(t.foes[i].species==m.species) end
    for _=1,1200 do
      if result then break end
      if t.cut or t.introPrompt or t.tutorial then confirm() end
      if not (t.cut or t.transfer or t.introPrompt) and t.world.time>0 then
        t.world.actors[2].hp=0
      end
      U.wait(3)
    end
    assert(result=="win" and not out.active and out.result=="win","trainer completion")
  end
  U.wait(90)
  dofile(assert(os.getenv("RTB_PREPARE")):gsub("prepare.lua$","native_safari.lua"))(game,U)
  print("PASS gen3",profile.id)
end

-- Exercise the input hooks, host Summary and opening paths on imported maps.
return function(game,U,profile,out)
  local Map=require("src.core.game3.map")
  local P=require("src.core.game3.player")
  local C=require("src.core.game3.collision")
  local Bridge=require("src.core.game3.battle_bridge")
  local Summary=require("src.ui.game3.summary_menu")
  local session=game.session
  local hoenn=profile.family=="rse"
  local rs=profile.font.nativeLayout=="rs"
  local function tap(key)
    game:keypressed(key);U.wait(2);game:keyreleased(key);U.wait(2)
  end
  local function pad(button)
    game:gamepadpressed(nil,button);U.wait(2);game:gamepadreleased(nil,button);U.wait(2)
  end
  local function shot(name)assert(U.shot(game,os.getenv("RTB_OUT").."/"..name..".png")) end
  local function place(id,x,y)
    Map.load(nil,game,id,{x=x,y=y,facing="right"})
    session.x,session.y,session.facing=x,y,"right"
    P.cellX,P.cellY,P.px,P.py=x,y,x*16,y*16
    P.targetX,P.targetY,P.facing=x,y,"right"
    U.wait(60)
  end
  local route=session.map
  game:keypressed("left")
  for _=1,20 do if P.moving then break end;U.wait(1) end
  assert(P.moving,"did not start walking")
  game:gamepadpressed(nil,"b")
  pad("leftshoulder")
  game:gamepadreleased(nil,"b")
  game:keyreleased("left")
  assert(out.book and out.book.index==1,"LB lost while moving")
  pad("dpleft");assert(out.book and out.book.page.mode=="list")
  pad("rightshoulder");assert(out.book.index==2)
  pad("leftshoulder");assert(out.book.index==1)
  pad("b");assert(not out.book)
  U.wait(30)
  assert(not P.moving and not require("src.ui.game3.stack").busy())
  pad("leftshoulder");tap("left");assert(out.book)
  tap("right");assert(out.book.page.mode=="details")
  pad("start");assert(not out.book)
  print("PASS moving LB, left, party navigation and close",profile.id)

  -- The same loadout must be editable from Summary without changing PP.
  local mon=session.party[1]
  local original,pp=table.concat(mon.moves,","),table.concat(mon.pp,",")
  Summary.openMenu(session.party,1,{page=1,session=session})
  U.wait(35);tap("right");U.wait(24)
  local screen=Summary._nativeDelegate or Summary
  assert(screen._page==Summary.PAGE_MOVES)
  shot("summary-moves")
  pad("a");shot("summary-options");pad("dpdown");pad("a")
  shot("summary-details")
  pad("b");pad("dpup");pad("a")
  shot("summary-assign")
  pad("dpdown");pad("a")
  assert(screen._cursor==1 and screen._page==Summary.PAGE_MOVES)
  tap("m");assert(out.book and out.book.mon==mon)
  assert(not out.book.page.moves[1] and out.book.page.moves[2]=="254:MOVE_LEAF_BLADE")
  tap("x")
  -- Reopen the tab after the shortcut and assign the same move back.
  tap("down");tap("1");tap("m")
  assert(out.book.page.moves[1]=="254:MOVE_LEAF_BLADE")
  tap("x")
  if hoenn then
    tap("right");U.wait(24)
    if rs then assert(screen._page==3)
    else assert(require("src.ui.game3.rse.summary_menu").page(screen)==3) end
    shot("summary-contest")
    tap("left");U.wait(24)
  end
  tap("left");U.wait(24);assert(screen._page==Summary.PAGE_SKILLS)
  tap("x");U.wait(30);assert(not Summary.isOpen())
  assert(table.concat(mon.moves,",")==original and table.concat(mon.pp,",")==pp)
  local cancelled=false
  Summary.openMenu(session.party,1,{session=session,mode="select_move",moveToLearn=52,
    onSelectMove=function(slot)assert(slot==nil);cancelled=true end})
  U.wait(35);tap("x");U.wait(35)
  assert(cancelled and not Summary.isOpen(),"native PP selection did not close")
  print("PASS RTC Summary and native move selection",profile.id)

  local prefs=session.modData.field_rush
  local function checkPath(s,a,from)
    local path=assert(a.spawnPath,"missing spawn path")
    local stage=s.ground
    assert(path[1].x==from.x and path[1].y==from.y)
    assert(path[#path].x==a.x and path[#path].y==a.y)
    local prev=path[1]
    for _,node in ipairs(path) do
      local x,y=math.floor((node.x+stage.ox)/16),math.floor((node.y+stage.oy)/16)
      assert(C.inBounds(x,y) and C.isWalkable(x,y) and not C.warpAt(x,y),x..","..y)
      assert(math.abs(prev.x-node.x)+math.abs(prev.y-node.y)<=16)
      assert(not (not hoenn and y==37 and (x<12 or x>13)),"behind Route 1 fence")
      prev=node
    end
  end
  local function encounter(name,x,y,mode)
    place(name,x,y)
    assert(C.isGrass(x,y))
    prefs.arenaMode=mode
    assert(Bridge.startWild(nil,game,{species=1,level=4},{}))
    U.wait(10)
    local s=assert(out.active,"native fallback in "..name)
    if s.ground.layout then
      assert(mode=="auto" and s.ground.layout.rating.ok)
    else
      local team=s.world.actors
      checkPath(s,team[1],s.ground.trainer)
      for i=2,#team do checkPath(s,team[i],team[1]) end
      if mode=="field" then
        s.replace(team[1],2)
        assert(not s.failed and team[1].groupSlot==2)
        checkPath(s,team[1],s.ground.trainer)
      end
    end
    print("PASS placement",name,mode,s.fieldRating and s.fieldRating.reason)
    s.finish("run");U.wait(90);assert(not out.active)
  end
  local id=hoenn and profile.map.enginePrefix.."PETALBURG_WOODS" or route
  for _,mode in ipairs({"field","auto"}) do encounter(id,8,hoenn and 11 or 35,mode) end
  if not hoenn then print("PASS regression",profile.id);return end

  if rs then
    local mon=session.party[3]
    Summary.openMenu(session.party,3,{page=3,session=session});U.wait(35);tap("z");U.wait(12)
    local screen=assert(Summary._nativeDelegate)
    assert(screen._state=="detail")
    screen._tick=0
    shot("native-selector")
    tap("z");tap("down")
    assert(screen._state=="swap")
    screen._tick=0
    shot("native-swap")
    tap("x");tap("x")
    pad("leftshoulder");assert(out.book and out.book.mon==mon)
    pad("b");assert(not out.book and Summary.isOpen())
    Summary.close()
    print("PASS native selector",profile.id)
  end

  -- Start at the bag after the chase. Let the real Route 101 script give
  -- the starter, suspend for the encounter and take the player to the lab.
  local Rse=require("src.core.game3.rse.init")
  local Choose=require("src.ui.game3.rse.starter_choose")
  local function advanceUntil(done)
    for _=1,400 do
      if done() then return true end
      U.tap(game,"a");U.wait(7)
    end
  end
  session.party={}
  prefs.arenaMode="auto"
  Rse.setVar("VAR_ROUTE101_STATE",2)
  place(route,7,15)
  session.facing,P.facing="up","up"
  local before=(session.gameStats or {})[7] or 0
  assert(advanceUntil(Choose.isOpen),"starter bag did not open")
  U.wait(60)
  if profile.id=="sapphire" then tap("right") elseif profile.id=="emerald" then tap("left") end
  assert(advanceUntil(function()return out.active end),"Birch rescue not in RTC")
  local s=out.active
  assert(s.birch and s.firstBattle and s.tutorial)
  local w=s.world
  local a,b=w.actors[1],w.actors[2]
  assert(#w.actors==2 and b.species==(rs and 261 or 263) and b.battler.mon.level==2)
  local starter=assert(session.party[1])
  assert(a.species==({ruby=255,sapphire=258,emerald=252})[profile.id] and starter.level==5)
  if rs then assert(session.gameStats[7]==before+1) end
  for _=1,500 do
    assert(out.active==s and not s.failed,tostring(s.failed))
    if w.time>0 then break end
    if s.introPrompt or s.tutorial then tap("z") end
    U.wait(2)
  end
  assert(w.time>0)
  b.sleep=20
  shot("rescue")
  game:gamepadpressed(nil,"back");U.wait(80);game:gamepadreleased(nil,"back")
  assert(out.active==s and not s.returnPan and s.runTime==0)
  U.tap(game,"start");U.wait(3);assert(s.menu and #s.menu==1 and not s.menu[1].run);tap("x")
  assert(not s.menu)
  b.hp=0;U.wait(10)
  local dialogue
  for _=1,450 do
    if not out.active then break end
    if s.cut and s.cut.phase=="faintText" and not dialogue then shot("dialogue");dialogue=true end
    if s.cut then tap("z") else U.wait(4) end
  end
  assert(dialogue,"missing faint message")
  assert(not s.failed and out.result=="win" and not out.active)
  assert(advanceUntil(function()return session.map~=route end),"rescue script did not resume")
  assert(session.map:find("PROFESSOR_BIRCHS_LAB") and Rse.var("VAR_ROUTE101_STATE")==3)
  assert(#session.party==1 and session.party[1]==starter)
  U.wait(80);shot("lab")
  print("PASS Birch starter, battle and lab",profile.id)
  print("PASS regression",profile.id)
end

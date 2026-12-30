-- Render the authored Kanto courts and each procedural terrain in a
-- disposable profile. Only step the battle, leaving field scripts paused.
return function(game,U,out)
  local P=require("src.core.game3.player")
  local Map=require("src.core.game3.map")
  local Objects=require("src.core.game3.objects")
  local Bridge=require("src.core.game3.battle_bridge")
  local Trainers=require("src.core.game3.scripting.trainers")
  local Bg=require("src.core.game3.battle.bg")
  local pipes=require("src.render.Pipelines")
  local session=game.session
  local id="papermon:hd"
  local original,draw=pipes.level(id),pipes.drawWorld
  session.modData.field_rush=session.modData.field_rush or {}
  session.modData.field_rush.kantoGroupTutorialSeen=true
  local cases={
    {"misty","CERULEAN_CITY_GYM",415,3},{"surge","VERMILION_CITY_GYM",416,1},
    {"erika","CELADON_CITY_GYM",417,7},{"koga","FUCHSIA_CITY_GYM",418,7},
    {"sabrina","SAFFRON_CITY_GYM",420,7},{"blaine","CINNABAR_ISLAND_GYM",419,8},
    {"giovanni","VIRIDIAN_CITY_GYM",350,8},{"brock","PEWTER_CITY_GYM",414,1},
    {"route","ROUTE_1","GRASS"},{"forest","VIRIDIAN_FOREST","GRASS"},
    {"cave","MT_MOON_1F","CAVE"},{"mountain","ROUTE_9","MOUNTAIN"},
    {"ocean","ROUTE_19","WATER"},{"beach","ROUTE_19","SAND"},
    {"harbor","FIVE_ISLAND_HARBOR","PLAIN"},{"urban","PEWTER_CITY","PLAIN"},
    {"industrial","POWER_PLANT","BUILDING"},{"indoor","PLAYERS_HOUSE_1F","BUILDING"},
    {"volcanic","MT_EMBER_EXTERIOR","MOUNTAIN"},{"desert","ROUTE_4","SAND"},
    {"underwater","ROUTE_19","UNDERWATER"},
    {"ruins","SEVEN_ISLAND_TANOBY_RUINS_LIPTOO_CHAMBER","CAVE"},
  }
  local function run(level,name,map,kind,lid)
    local tag=name..(level==3 and "-hgss" or "-3d")
    local function shot(part)
      assert(U.still(game,os.getenv("RTB_OUT").."/"..tag..(part or "")..".png"))
    end
    local key="FR_"..map
    P.surfing=false
    Map.load(nil,game,key,{x=2,y=2,facing="up"})
    require("src.ui.game3.map_preview_screen").reset()
    local def=game.data.maps[key]
    local layout=Map.ensureMidLayout(game,key)
    local x,y=9,8
    if lid then
      local npc=assert(Objects.find(lid))
      x,y=npc.cellX,npc.cellY+1
    end
    session.x,session.y,session.facing=x,y,"up"
    P.cellX,P.cellY,P.px,P.py=x,y,x*16,y*16
    P.targetX,P.targetY,P.facing=x,y,"up"
    P.updateElevation(x,y)
    print("Staging",tag,layout.pair);io.stdout:flush()
    session.modData.field_rush.arenaMode=lid and "auto" or "always"
    if lid then
      assert(Bridge.start(nil,game,assert(Trainers.foeFromId(kind)),{trainerId=kind,npcId=lid,done=function()end}))
    else
      -- Select the encounter terrain deterministically, even in rooms
      -- without wild encounters. The arena generator and placement run normally.
      local resolve=Bg.resolveFromBehavior
      Bg.resolveFromBehavior=function()return assert(Bg.TERRAIN[kind])end
      assert(Bridge.startWild(nil,game,{species=7,level=42},{}))
      Bg.resolveFromBehavior=resolve
    end
    local s=assert(out.active,tag)
    local t=assert(s.ground.layout,tag)
    assert((t.leader or t.theme)==name,tag.." got "..(t.leader or t.theme))
    -- Pause enemy actions, including trainer switches, during pad tests.
    local a,b=s.world.actors[1],s.world.actors[2]
    b.brain.nextDecision=10
    if s.aiTeam then s.aiTeam.apply=function()return false end end
    for i=1,600 do
      if s.introPrompt or s.tutorial then s.edges={dodge=true} end
      s:update(1/60)
      if s.world.time>0 then break end
    end
    assert(s.world.time>0 and not s.failed,tostring(s.failed))
    if #t.pads>0 then s.world.time=5.85;s:update(1/60) end
    shot()
    assert(s.paintCamera.paper and s.paintCamera.depth and not s.floorCanvas,tag.." no depth")
    for _,body in ipairs({a,b}) do
      local u,v=s.paintCamera.project((body.x-8)/16,(body.y-8)/16)
      assert(u>0 and u<1 and v>0 and v<1,tag.." off screen")
    end
    if name=="misty" then
      local dryX,dryY=a.x,a.y
      a.x,a.y=12*16,6*16
      assert(s.surfaces:conductive(s.surfaces:index(a.x,a.y)))
      for i=1,22 do s:update(1/60) end
      assert(a.waterBlend==1 and a.waterTerrain==1,"pool entry")
      shot("-pool")
      a.x,a.y=dryX,dryY
      for i=1,22 do s:update(1/60) end
      assert(a.waterBlend==0 and a.waterTerrain==0,"pool exit")
    elseif #t.pads>0 then
      if name=="surge" then
        local contacts=0
        for k,material in pairs(t.floor) do
          if material=="wire" then
            local px,py=(k%t.columns+.5)*16,(math.floor(k/t.columns)+.5)*16
            assert(s.ground.passable[k] and s.surfaces:conductive(s.surfaces:index(px,py)))
            contacts=contacts+1
          end
        end
        assert(contacts==16)
      end
      local pad=t.pads[1]
      local hp,sp=a.hp,a.stamina
      a.x,a.y=pad.x+2,pad.y
      s.world.time=5.89
      for i=1,15 do s:update(1/60) end
      assert(s.world.time>=6,tag.." stalled at "..s.world.time)
      local cell=s.surfaces:at(pad.x,pad.y)
      if t.effect=="warp" then assert(a.padExit==t.pads[2])
      elseif t.effect=="poison" then assert(cell and cell.sludge)
      elseif t.effect=="sand" then assert(cell and cell.sand)
      elseif t.effect=="fire" then assert(a.hp<hp)
      else assert(t.effect=="charge" and a.stamina<sp) end
      shot("-trigger")
    end
    assert(session.map==key and game.data.maps[key]==def and def.midLayout==layout)
    assert(P.px==x*16 and P.py==y*16 and pipes.level(id)==level)
    s.finish(lid and "win" or "run")
    for i=1,120 do if not out.active then break end;s:update(1/60) end
    assert(not out.active and not s.failed and pipes.drawWorld==draw,tag)
    assert(session.map==key and game.data.maps[key]==def and def.midLayout==layout)
    assert(P.px==x*16 and P.py==y*16 and pipes.level(id)==level)
    print("CHECK",tag);io.stdout:flush()
  end
  for _,level in ipairs({1,3}) do
    pipes.setLevel(id,level)
    for _,row in ipairs(cases) do run(level,unpack(row)) end
  end
  pipes.setLevel(id,original)
  print("PASS Papermon arenas",#cases*2)
end

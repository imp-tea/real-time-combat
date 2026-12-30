-- Exercise trainer placement across indoor layouts in a disposable FireRed
-- profile. The separate gym-* cases go through the leaders' actual scripts.
return function(game,U,out)
  local P=require("src.core.game3.player")
  local C=require("src.core.game3.collision")
  local Objects=require("src.core.game3.objects")
  local Map=require("src.core.game3.map")
  local Bridge=require("src.core.game3.battle_bridge")
  local Trainers=require("src.core.game3.scripting.trainers")
  local Sight=require("src.core.game3.trainer_sight")
  local Space=require("src.core.game3.scripting.space")
  local Flags=require("src.core.game3.scripting.flags")
  local api=assert(game.mods.exports.papermon).battle
  local session=game.session
  session.modData.field_rush=session.modData.field_rush or {}
  session.modData.field_rush.arenaMode="field"
  -- Map, speaker, trainer record. The lobby has no resident trainer.
  local offices=os.getenv("RTB_CASE")=="headquarters"
  local cases=offices and {
    {"ROCKET_HIDEOUT_B1F",1,359},{"ROCKET_HIDEOUT_B2F",1,363},
    {"ROCKET_HIDEOUT_B3F",2,364},{"ROCKET_HIDEOUT_B4F",5,367},{"ROCKET_HIDEOUT_B4F",1,348},
    {"SILPH_CO_1F",0},{"SILPH_CO_2F",3,373},{"SILPH_CO_3F",1,375},{"SILPH_CO_3F",3,338,"unlocked"},
    {"SILPH_CO_4F",1,377},{"SILPH_CO_5F",4,340},{"SILPH_CO_6F",10,381},
    {"SILPH_CO_7F",1,432},{"SILPH_CO_8F",2,386},{"SILPH_CO_9F",4,387},
    {"SILPH_CO_10F",1,345},{"SILPH_CO_11F",4,390},{"SILPH_CO_11F",3,349},
  } or {
    {"CERULEAN_CITY_GYM",1,234},{"VERMILION_CITY_GYM",2,220},{"SAFFRON_CITY_GYM",1,282},
    {"FUCHSIA_CITY_GYM",7,418},{"SAFFRON_CITY_DOJO",1,321},
    {"SSANNE_1F_ROOM2",1,126},{"SSANNE_1F_ROOM5",1,422},{"SSANNE_1F_ROOM7",1,421},
    {"SSANNE_2F_ROOM2",1,223},{"SSANNE_2F_ROOM4",1,483},{"SSANNE_B1F_ROOM1",1,224},
    {"SSANNE_B1F_ROOM2",1,138},{"SSANNE_B1F_ROOM3",1,139},{"SSANNE_B1F_ROOM4",1,137},
    {"SILPH_CO_3F",3,338},{"SILPH_CO_7F",9,342},
    {"POKEMON_TOWER_3F",2,442},{"POKEMON_TOWER_4F",1,445},
    {"POKEMON_TOWER_5F",1,448},{"POKEMON_TOWER_6F",1,451},
    {"POKEMON_MANSION_1F",1,335},{"POKEMON_MANSION_2F",1,216},
    {"POKEMON_MANSION_3F",1,218},{"POKEMON_MANSION_B1F",2,219},
  }
  local function checkPanels(s,shot)
    local stage,w=s.ground,s.world
    assert(#stage.barriers==50,"missing maze panels")
    local a=w.actors[1]
    -- Hit the south wall away from the portraits and status indicators.
    a.x,a.y=6.5*16-stage.ox,15.5*16-stage.oy
    local before=w.beforeActorStep
    w.beforeActorStep=function(actor,input,dt)
      for k in pairs(input) do input[k]=nil end
      if actor==a then input.mx,input.my=0,1 end
      before(actor,input,dt)
    end
    -- The opening can still be in recovery when the first live frame arrives.
    for i=1,90 do
      U.wait(1)
      if a.y+a.r+stage.oy>=16*16-.01 then break end
    end
    U.wait(6)
    w.beforeActorStep=before
    local hits=0
    for _,panel in ipairs(stage.barriers) do
      if panel.revealedAt then
        assert(panel.x+stage.ox==6*16 and panel.y+stage.oy==16*16)
        hits=hits+1
      end
    end
    assert(hits==1 and a.y+a.r+stage.oy<=16*16+.01,"invisible wall contact")
    shot("-panel")
  end
  local function scene(name,lid,tid,door)
    local id="FR_"..name
    local tag=name:lower().."-"..lid
    if door then
      Flags.setFlag(Space.store,nil,"FLAG_SILPH_3F_DOOR_1",true)
      tag=tag.."-"..door
    end
    print("Staging",tag,tid);io.stdout:flush()
    Map.load(nil,game,id,{x=4,y=4,facing="up"})
    -- Start the encounter explicitly below. Prevent a second trainer's
    -- sight event from taking the field during setup or after exit.
    for _,other in pairs(Objects._byId) do
      local t=Sight.isTrainerType(other) and Sight.getTrainerId(other)
      if t then Flags.setFlag(Space.store,nil,Flags.trainerFlagId(t),true) end
    end
    local npc=tid and assert(Objects.find(lid))
    local x,y,face=17,16,"up"
    if npc then x,y=npc.cellX,npc.cellY+1 end
    if tid==234 then x,y,face=npc.cellX-1,npc.cellY,"right" end
    assert(C.isWalkable(x,y) and not C.isWater(x,y) and not C.warpAt(x,y) and not Objects.at(x,y))
    session.x,session.y,session.facing=x,y,face
    P.cellX,P.cellY,P.px,P.py=x,y,x*16,y*16
    P.targetX,P.targetY,P.facing=x,y,face
    P.updateElevation(x,y)
    U.wait(28)
    if tid then
      local foe=assert(Trainers.foeFromId(tid))
      assert(Bridge.start(nil,game,foe,{trainerId=tid,npcId=lid,done=function()end}))
    else
      assert(Bridge.startWild(nil,game,{species=7,level=45},{}))
    end
    local s=assert(out.active,tag)
    local stage=s.ground
    assert(not stage.layout)
    if tid then assert(stage.rival.npc==npc and s.trainerId==tid) end
    if tid==348 then
      assert(stage.trainer.y>=7*16 and stage.rival.y>=7*16,"trainers trapped behind the desk")
      assert(math.abs(stage.trainer.x-stage.rival.x)>=4*16)
    end
    local function tile(cx,cy)
      return (cy-stage.oy/16)*stage.columns+cx-stage.ox/16
    end
    if tid==234 then
      assert(stage.water[tile(8,12)] and not stage.water[tile(9,12)])
    elseif tid==220 then
      assert(not stage.passable[tile(5,6)] and not stage.passable[tile(3,10)],"gate or bin lost collision")
    elseif tid==282 or offices then
      -- Two Saffron header entries beside the exit are ordinary floor.
      -- Use the same active warp set as the engine's movement code.
      local active=0
      for _,pad in ipairs(game.data.maps[id].warps) do
        if C.warpAt(pad.x,pad.y) then
          local k=tile(pad.x,pad.y)
          assert(not stage.passable[k] or stage.noSpawn[k],"warp accepted a landing")
          active=active+1
        end
      end
      if tid==282 then assert(active==31) -- 30 pads and the central exit.
      else assert(active>0) end
      if name=="SILPH_CO_3F" then
        -- The map script stamps the locked Card Key door over four floor tiles.
        for y=12,13 do for x=9,10 do
          assert((not not stage.passable[tile(x,y)])==(door=="unlocked"))
        end end
      end
      if tid==363 or tid==364 then
        local count=0
        for cy=0,stage.rows-1 do for cx=0,stage.columns-1 do
          if C.isSpinTile(C.behavior(cx,cy)) then
            local k=tile(cx,cy)
            assert(not stage.passable[k] or stage.noSpawn[k],"spin tile accepted a landing")
            count=count+1
          end
        end end
        assert(count==(tid==363 and 42 or 16))
      end
    end
    local function shot(suffix)
      assert(U.still(game,os.getenv("RTB_OUT").."/"..tag..suffix..".png"))
      assert(not s.failed,tag)
      local cam=assert(s.paintCamera)
      assert(cam.paper and cam.depth,tag)
      for _,a in ipairs(s.world.actors) do
        local u,v,scale=api.project((a.x+stage.ox-8)/16,(a.y+stage.oy-8)/16)
        assert(u>0 and u<1 and v>0 and v<1 and scale>0,tag.." off screen")
      end
    end
    local sent
    for i=1,400 do
      if s.world.time>0 then break end
      if not sent and s.transfer and s.transfer.time>.32 then shot("-send");sent=true end
      if s.introPrompt then game:keypressed("z");U.wait(2);game:keyreleased("z");U.wait(2)
      else U.wait(2) end
    end
    assert(sent and s.world.time>0,tag)
    for _,a in ipairs(s.world.actors) do
      local k=math.floor(a.y/16)*stage.columns+math.floor(a.x/16)
      assert(stage.passable[k] and not stage.noSpawn[k],tag.." unsafe landing")
    end
    U.wait(16)
    shot("")
    if tid==418 then checkPanels(s,shot) end
    if tid==363 or tid==375 then
      -- Trigger the real deployment logic without waiting for the cooldown.
      local w=s.world
      for n=3,4 do
        for i=2,n-1 do w.actors[i].hp=math.floor(w.actors[i].maxHP*.35) end
        s.rocket.nextCall=w.time
        for i=1,120 do
          if s.transfer and s.transfer.time>.32 then break end
          U.wait(1)
        end
        assert(#w.actors==n and s.transfer and s.transfer.actor==w.actors[n] and s.transfer.trainer==stage.rival)
        local a=w.actors[n]
        local k=math.floor(a.y/16)*stage.columns+math.floor(a.x/16)
        assert(stage.passable[k] and not stage.noSpawn[k] and a.battler.mon==s.foes[n-1])
        shot("-throw"..n)
        for i=1,180 do
          if not s.transfer and not s.tutorial and session.modData.field_rush.kantoGroupTutorialSeen then break end
          if s.tutorial and s.tutorial.index>0 then game:keypressed("z");U.wait(1);game:keyreleased("z") end
          U.wait(2)
        end
        U.wait(6)
        assert(not s.transfer and not s.tutorial)
        shot("-group"..n)
      end
    end
    s.finish("run");U.wait(90)
    assert(not out.active and not s.failed and session.map==id and P.cellX==x and P.cellY==y)
  end
  for _,row in ipairs(cases) do scene(unpack(row)) end
  print("PASS Papermon "..os.getenv("RTB_CASE"),#cases)
end

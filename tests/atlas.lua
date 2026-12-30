-- Exercise the stock Kanto and Sevii fields through the battle bridge.
-- The atlas also covers rooms where only a mod or script could start a fight.
return function(game,U,out)
  local Map=require("src.core.game3.map")
  local Catalog=require("src.import.gba.map_catalog")
  local groups=require("src.core.game3.constants.firered.map_groups").groups
  local C=require("src.core.game3.collision")
  local P=require("src.core.game3.player")
  local Objects=require("src.core.game3.objects")
  local Bridge=require("src.core.game3.battle_bridge")
  local Encounters=require("src.core.game3.encounters")
  local api=assert(game.mods.exports.papermon).battle
  local session=game.session
  session.modData.field_rush=session.modData.field_rush or {}
  session.modData.field_rush.arenaMode="field"
  session.modData.field_rush.kantoGroupTutorialSeen=true

  local function load(id)
    P.surfing=false
    Map.load(nil,game,id,{x=2,y=2,facing="up"})
    require("src.ui.game3.map_preview_screen").reset()
    local m=Map.ensureMidLayout(game,id)
    return m.trueWidth or m.width,m.trueHeight or m.height
  end
  local function place(x,y,face,wet)
    session.x,session.y,session.facing=x,y,face
    P.cellX,P.cellY,P.px,P.py=x,y,x*16,y*16
    P.targetX,P.targetY,P.facing=x,y,face
    P.currentElevation,P.elevation,P.surfing=0,3,wet
    P.updateElevation(x,y)
  end
  local function check(tag,s)
    local id,x,y,wet=session.map,P.cellX,P.cellY,P.surfing
    -- Advance only the battle clock. Avoid triggering unrelated entry
    -- scripts, forced walks and cutscenes between staged fights.
    for i=1,600 do
      if s.introPrompt then s.edges={dodge=true} end
      s:update(1/60)
      if s.world.time>0 then break end
    end
    assert(s.world.time>0 and not s.ground.layout and out.active==s,tag)
    assert(U.still(game,os.getenv("RTB_OUT").."/"..tag..".png"))
    local cam=assert(s.paintCamera)
    assert(cam.paper and cam.depth and not s.failed,tag.." no depth")
    for _,a in ipairs(s.world.actors) do
      local u,v,scale=api.project((a.x+s.ground.ox-8)/16,(a.y+s.ground.oy-8)/16)
      assert(u>0 and u<1 and v>0 and v<1 and scale>0,tag.." off screen")
    end
    s.finish("run")
    for i=1,120 do if not out.active then break end;s:update(1/60) end
    assert(not out.active and not s.failed and session.map==id and P.cellX==x and P.cellY==y,tag)
    assert((not not P.surfing)==(not not wet),tag)
    print("CHECK",tag,x,y,wet,cam.tall);io.stdout:flush()
  end
  local function clear(x,y)
    local b=C.behavior(x,y)
    return (C.isWater(x,y) or C.isWalkable(x,y)) and not C.warpAt(x,y) and not Objects.at(x,y)
      and not C.isWarpMetatileBehavior(b) and not C.isSpinTile(b) and not C.isWaterfall(b)
      and not C.isThinIce(b) and not C.isCrackedIce(b)
  end
  if os.getenv("RTB_CASE")=="islands" then
    local Trainers=require("src.core.game3.scripting.trainers")
    local Pokemon=require("src.core.game3.pokemon")
    -- Map, local actor, trainer record or negative National Dex number.
    local cases={
      {"FR_SSANNE_DECK",1,135},{"FR_POKEMON_TOWER_7F",2,369},{"FR_CELADON_CITY_GAME_CORNER",11,357},
      {"FR_VICTORY_ROAD_2F",1,167},{"SEVII_ONE_ISLAND_KINDLE_ROAD",12,557},
      {"FR_THREE_ISLAND_BOND_BRIDGE",1,523},{"FR_FIVE_ISLAND_ROCKET_WAREHOUSE",1,541},
      {"FR_SIX_ISLAND_PATTERN_BUSH",1,609},{"FR_SEVEN_ISLAND_SEVAULT_CANYON",1,591},
      {"FR_CERULEAN_CAVE_B1F",3,-150},{"FR_POWER_PLANT",6,-145},{"FR_SEAFOAM_ISLANDS_B4F",3,-144},
      {"FR_MT_EMBER_SUMMIT",1,-146},{"FR_NAVEL_ROCK_BASE",1,-249},{"FR_NAVEL_ROCK_SUMMIT",1,-250},
    }
    for _,row in ipairs(cases) do
      local id,lid,tid=unpack(row)
      local tag=id.."-"..math.abs(tid)
      print("Staging",tag);io.stdout:flush()
      load(id)
      Objects.showObject(lid)
      local npc=assert(Objects.find(lid))
      -- Ho-Oh hovers five tiles north of the end of the summit path.
      local approaches=tid==-250 and {{0,5,"up"}} or {{0,1,"up"},{0,-1,"down"},{1,0,"left"},{-1,0,"right"}}
      local face
      for _,d in ipairs(approaches) do
        local x,y=npc.cellX+d[1],npc.cellY+d[2]
        if clear(x,y) and not C.isWater(x,y) then
          face=d[3];place(x,y,face,false);break
        end
      end
      assert(face,tag.." no approach")
      local opts={done=function()end}
      if tid>0 then
        opts.trainerId,opts.npcId,opts.double=tid,lid,tid==557
        assert(Bridge.start(nil,game,assert(Trainers.foeFromId(tid)),opts))
      else
        assert(Bridge.startWild(nil,game,{species=assert(Pokemon.speciesFromNational(-tid)),level=50,
          legendary=true,wildScripted=true},opts))
      end
      local s=assert(out.active,tag)
      if tid<0 then assert(s.staticNpc==npc,tag)
      elseif opts.double then assert(s.pairTrainers and s.ground.partner and #s.world.actors==4,tag)
      else assert(s.ground.rival.npc==npc and s.trainerId==tid,tag) end
      if tid==-250 then
        local lead,bird=s.world.actors[1],s.world.actors[2]
        assert(lead.y>bird.y and math.abs(lead.x-bird.x)>=24,"Ho-Oh obscures the lead")
      end
      check(tag,s)
    end
    -- The triangle has vanished by the time the Birth Island battle starts.
    load("FR_BIRTH_ISLAND_EXTERIOR")
    Objects.hideObject(1)
    assert(clear(15,13))
    place(15,13,"up",false)
    assert(Bridge.startWild(nil,game,{species=assert(Pokemon.speciesFromNational(386)),level=30,
      legendary=true,wildScripted=true},{done=function()end}))
    local s=assert(out.active)
    assert(not s.staticNpc and s.world.actors[2].species==386)
    check("FR_BIRTH_ISLAND_EXTERIOR-386",s)
    print("PASS Papermon trainers and scripted encounters",#cases+1)
    return
  end

  local function stage(id,surf)
    local w,h=load(id)
    local tag=id..(surf and "-surf" or "")
    -- Prefer room to deploy on the same surface as the avatar. A lone
    -- traversable shore cell is not a usable land formation.
    local best,bx,by,wet,hasWater=math.huge
    for y=0,h-1 do for x=0,w-1 do
      if clear(x,y) then
        local water=C.isWater(x,y)
        if water then hasWater=true end
        local score=((x-w*.5)^2+(y-h*.5)^2)/math.max(w,h)+(water and 55 or 0)
        if surf and not water then score=math.huge end
        if score<best then
          for j=y-1,y+1 do for i=x-2,x+2 do
            if i<0 or i>=w or j<0 or j>=h or not clear(i,j) or C.isWater(i,j)~=water then score=score+20 end
          end end
          if score<best then best,bx,by,wet=score,x,y,water end
        end
      end
    end end
    assert(bx,"no field tile "..tag)
    place(bx,by,"up",wet)
    assert(Bridge.startWild(nil,game,{species=7,level=45},{terrain=wet and "surf" or nil}))
    local s=assert(out.active,tag.." no takeover")
    local g=s.ground
    local spin=0
    for y=0,h-1 do for x=0,w-1 do
      local b=C.behavior(x,y)
      if C.isSpinTile(b) then spin=spin+1 end
      if C.isSpinTile(b) or C.isWaterfall(b) or C.isThinIce(b) or C.isCrackedIce(b) then
        local k=(y-g.oy/16)*g.columns+x-g.ox/16
        assert(not g.passable[k] or g.noSpawn[k],tag.." unsafe landing tile")
      end
    end end
    if id=="FR_FIVE_ISLAND_ROCKET_WAREHOUSE" then assert(spin==116) end
    if id=="FR_VIRIDIAN_CITY_GYM" then assert(spin==12) end
    check(tag,s)
    return hasWater and not wet
  end
  local count,extra=0,0
  for group,entry in ipairs(groups) do
    if group>1 then -- Skip link facilities.
      for num=0,entry.count-1 do
        local id=assert(Catalog.mapIdFor(group-1,num))
        if not id:find("PROTOTYPE") and not id:find("UNUSED") then
          count=count+1
          local encounters=Encounters.tableFor(id)
          if stage(id) and encounters and encounters.water then
            stage(id,true)
            extra=extra+1
          end
        end
      end
    end
  end
  assert(count==412,count)
  print("PASS Papermon fields",count,"additional Surf battles",extra)
end

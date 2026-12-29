-- Opt-in survey of opening positions on imported maps. Runs only in the
-- disposable gen3 driver. No battles are resolved or written to a save.
return function(game,profile,lib)
  local function read(name,...)
    return assert(love.filesystem.load("mods/field_rush/"..name..".lua"))(...)
  end
  local K=read("kernel")
  for _,scales in ipairs({lib.scales,lib.rescueScales}) do
    for id,t in pairs(scales) do K["data.species_scales"][tonumber(id)]=t end
  end
  local sim,ground,policy=K.sim,read("ground"),read("encounter_policy")
  local arena=read("arena",policy,read)
  local region=read("battle_region",arena.terrain,arena.ghosts)
  local layout,space=read("arena_layout"),read("arena_space")
  local groups=read("wild_groups")(sim,ground,nil,policy,lib)
  local P=require("src.core.game3.player")
  local C=require("src.core.game3.collision")
  local O=require("src.core.game3.objects")
  local Map=require("src.core.game3.map")
  local Sight=require("src.core.game3.trainer_sight")
  local Trainers=require("src.core.game3.scripting.trainers")
  local Pokemon=require("src.core.game3.pokemon")
  local Enc=require("src.core.game3.encounters")
  local Rng=require("src.core.game3.rng")
  local session=game.session
  session.modData.field_rush.arenaMode="auto"
  local hoenn=profile.family=="rse"
  local file=assert(io.open(os.getenv("RTB_OUT").."/"..profile.id.."-openings.csv","w"))
  file:write("game,map,kind,terrain,x,y,trainer,approach,lead,opponent,actors,score,dodges,lanes,area,room,gap,reason,old_field,cutoff_only,field,final_score\n")
  local totals={trainer=0,wild=0}
  local old,current=0,0
  local seed=20261229+profile.id:byte(1)
  local pick=love.math.newRandomGenerator(seed)
  local function choose(t)return t[pick:random(#t)] end
  local function position(x,y)
    P.cellX,P.cellY,P.px,P.py=x,y,x*16,y*16
    P.targetX,P.targetY,P.surfing=x,y,C.isWater(x,y)
    P.currentElevation,P.elevation=0,3
    P.updateElevation(x,y)
    session.x,session.y=x,y
  end
  local function available(x,y)
    return C.inBounds(x,y) and (C.isWalkable(x,y) or C.isWater(x,y))
      and not C.warpAt(x,y) and not O.blocks(x,y,nil,0)
  end

  -- Use the installed simulator's species radii, trainers' actual leads,
  -- and the same party sizes and placement code used at battle start.
  local function opening(foe,terrain,approach)
    local tid=foe.trainerId
    local kind=tid and "trainer" or "wild"
    local double=tid and foe.doubleBattle
    local o={foe=foe,trainerId=tid,trainerClass=foe.trainerClass,wild=not tid}
    local lead=choose(hoenn and {252,255,258} or {1,4,7})
    local level=foe.level
    if level>=16 then lead=lead+1 end
    if level>=36 then lead=lead+1 end
    local foes=tid and foe.party or groups.rows(game,o,{level=level})
    local w=sim.new(lib)
    local s={game=game,session=session,hoenn=hoenn,world=w,foes=foes,trainerId=tid,
      trainerClass=foe.trainerClass,wild=not tid,method=not tid and "step" or nil,
      double=double,terrain=terrain,encounter=o}
    local n=tid and (double and 4 or 2) or #foes+1
    for j=1,n do
      local team=(j==1 or double and j==3) and 1 or 2
      local a=w.actors[j] or sim.new(lib).actors[team]
      w.actors[j],a.id,a.team=a,j,team
      local dex
      if team==1 then dex=j==1 and lead or 25
      else dex=Pokemon.national(foes[double and j/2 or j-1].species) end
      sim.setSpecies(w,a,assert(dex))
    end
    assert(arena.build(s,sim,region,ground,o),session.map)
    local final=assert(s.fieldRating)
    local r=s.initialFieldRating or final
    assert((final.ok==true)==(s.ground.layout==nil))
    assert(not s.ground.openingRank)
    if s.initialFieldRating then
      assert(not r.ok and final.ok and space.rate(s.ground,w,sim,ground).ok)
      for _,a in ipairs(w.actors) do
        local path=assert(a.spawnPath)
        assert(path[#path].x==a.x and path[#path].y==a.y)
      end
    end
    local before=space.accepts(r,73)
    local reason=r.reason
    if r.score>0 and not r.ok then
      if r.dodges<3 then reason="dodges"
      elseif r.lanes<1 then reason="lanes"
      else reason="score" end
    end
    file:write(table.concat({profile.id,session.map,kind,terrain,P.cellX,P.cellY,tid or "",
      approach,lead,w.actors[2].species,n,r.score>0 and r.score or "",r.dodges or "",
      r.lanes or "",r.area or "",r.room or "",r.gap or "",reason,before and 1 or 0,r.ok and 1 or 0,final.ok and 1 or 0,
      final.score>0 and final.score or ""},","),"\n")
    totals[kind]=totals[kind]+1
    if before then old=old+1 end
    if final.ok then current=current+1 end
  end

  -- Pick one sight-line position per trainer and advance them to the tile
  -- beside the player as in the approach script. Also allow talking directly.
  local dirs={up={0,-1},down={0,1},left={-1,0},right={1,0}}
  local function trainer(npc,foe)
    local x,y=npc.cellX,npc.cellY
    local sight,talk={},{}
    for _,dir in ipairs({"up","down","left","right"}) do
      local dx,dy=unpack(dirs[dir])
      for i=1,math.max(1,tonumber(npc.sight) or 0) do
        local px,py=x+i*dx,y+i*dy
        if available(px,py) then
          position(px,py)
          local spot={px,py,px-dx,py-dy}
          if Sight.checkLineOfSight(npc,P,game) then sight[#sight+1]=spot
          elseif i==1 and O.elevationsCompatible(npc.currentElevation,P.currentElevation) then
            talk[#talk+1]=spot
          end
        end
      end
    end
    if #sight+#talk==0 then return end
    local px,py,tx,ty=unpack(choose(#sight>0 and sight or talk))
    position(px,py)
    local ox,oy=npc.px,npc.py
    npc.cellX,npc.cellY,npc.px,npc.py=tx,ty,tx*16,ty*16
    opening(foe,P.surfing and "water" or "land",#sight>0 and "sight" or "talk")
    npc.cellX,npc.cellY,npc.px,npc.py=x,y,ox,oy
  end
  local function wild(id,m)
    local cells={land={},water={}}
    local rules=Enc.rules()
    for y=0,(m.trueHeight or m.height)-1 do
      for x=0,(m.trueWidth or m.width)-1 do
        if available(x,y) then
          P.surfing=C.isWater(x,y)
          local terrain=Enc.terrainAt(x,y)
          if rules.classify then terrain=rules.classify(C.behavior(x,y),terrain) end
          if cells[terrain] then table.insert(cells[terrain],{x,y}) end
        end
      end
    end
    for _,terrain in ipairs({"land","water"}) do
      local pool=cells[terrain]
      -- Sample without replacement within each map and terrain. Roll the
      -- native step encounter repeatedly at that tile, including cooldown.
      for _=1,math.min(6,#pool) do
        local i=pick:random(#pool)
        local xy=pool[i]
        pool[i]=pool[#pool]
        pool[#pool]=nil
        position(unpack(xy))
        for attempt=1,256 do
          local foe=Enc.onStep(id,terrain,{x=xy[1],y=xy[2]})
          if foe then opening(foe,terrain,"step");break end
        end
      end
    end
  end
  local events=require("src.core.game3.scripting.space").bundle.events
  local maps={}
  for id,row in pairs(events) do
    local wanted=Enc.tableFor(id)
    for _,def in ipairs(row.objects or row.objectEvents or {}) do
      if Sight.isTrainerType({def=def}) then wanted=true;break end
    end
    local skip=id:find("SAFARI_ZONE") or id:find("BATTLE_PYRAMID") or id:find("UNUSED")
      or profile.id=="sapphire" and id:find("MAGMA_HIDEOUT")
      or profile.id=="ruby" and id:find("AQUA_HIDEOUT")
    if wanted and game.data.maps[id] and not skip then maps[#maps+1]=id end
  end
  table.sort(maps)
  for index,id in ipairs(maps) do
    Map.load(nil,game,id,{x=1,y=1,facing="down"})
    assert(session.map==id)
    Rng.SeedRng(seed+index)
    local seen={}
    for _,lid in ipairs(O.listActive()) do
      local npc=O.find(lid)
      local tid=npc and npc.visible and not npc.hidden and Sight.isTrainerType(npc) and Sight.getTrainerId(npc)
      if tid and not seen[tid] and not layout.leader(profile.id,tid) then
        local foe=Trainers.foeFromId(tid)
        if foe then trainer(npc,foe);seen[tid]=true end
      end
    end
    if Enc.tableFor(id) then wild(id,game.data.maps[id].midLayout) end
    file:flush()
  end
  file:close()
  assert(totals.trainer>100 and totals.wild>100 and current>=old)
  print("PASS arena survey",profile.id,totals.trainer,totals.wild,old,current)
end

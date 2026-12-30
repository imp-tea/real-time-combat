-- Interoperate with other Gen 3 mods at the native encounter boundary.
local mod,load=...
local Pipelines=require("src.render.Pipelines")
local Runtime=require("src.mods.Runtime")
local Gen3=require("src.mods.Gen3Compat")
local Compat={}

local paperId="papermon:hd"
local newPaper,newScene
-- Tailor the pitch for open floors, tall roofs, dense trees and cliffs.
local pitches={
  FR_VIRIDIAN_FOREST=69, FR_THREE_ISLAND_BERRY_FOREST=69, FR_SIX_ISLAND_PATTERN_BUSH=69,
  FR_ROUTE_21_NORTH=46, FR_ROUTE_21_SOUTH=46, FR_SAFFRON_CITY_CONNECTION=77,
  FR_CERULEAN_CAVE_2F=69, FR_VICTORY_ROAD_2F=69, FR_MT_EMBER_SUMMIT=69,
  FR_SAFARI_ZONE_CENTER=56, FR_SAFARI_ZONE_NORTH=56, FR_SAFARI_ZONE_WEST=56, FR_SAFARI_ZONE_EAST=56,
  FR_PALLET_TOWN=56, FR_VIRIDIAN_CITY=56, FR_PEWTER_CITY=77, FR_CERULEAN_CITY=69,
  FR_VERMILION_CITY=56, FR_LAVENDER_TOWN=77, FR_CELADON_CITY=77, FR_FUCHSIA_CITY=56,
  FR_SAFFRON_CITY=56, FR_CINNABAR_ISLAND=69,
  FR_MT_MOON_1F=52, FR_MT_MOON_B1F=56, FR_MT_MOON_B2F=69, FR_MT_EMBER_EXTERIOR=52,
  FR_PLAYERS_HOUSE_1F=56, FR_PEWTER_CITY_GYM=56,
  FR_CERULEAN_CITY_GYM=56, FR_VERMILION_CITY_GYM=56, FR_SAFFRON_CITY_GYM=56,
  FR_CINNABAR_ISLAND_GYM=56,
  FR_VIRIDIAN_CITY_GYM=56, FR_SAFFRON_CITY_DOJO=56,
  FR_POKEMON_LEAGUE_LORELEIS_ROOM=56, FR_POKEMON_LEAGUE_BRUNOS_ROOM=56,
  FR_POKEMON_LEAGUE_AGATHAS_ROOM=56, FR_POKEMON_LEAGUE_LANCES_ROOM=56,
  FR_POKEMON_LEAGUE_CHAMPIONS_ROOM=56,
}
-- Town, route, cave and interior. Check the actual catalog slot since
-- Route 21 is split in two and some One Island IDs start with SEVII_.
local pitchByType={[1]=69,[3]=62,[4]=62,[8]=62}
local function fieldPitch(id,def)
  local catalog=require("src.import.gba.map_catalog")
  local group,num=catalog.groupNumFor(id)
  -- Group zero contains link facilities. Keep unknown and test rooms flat.
  if not group or group==0 or catalog.mapIdFor(group,num)~=id
      or id:find("PROTOTYPE") or id:find("UNUSED") then return end
  if id:match("^FR_ROUTE_%d+$") then return 46 end
  if id:match("^FR_SSANNE_%w+_ROOM%d+$") then return 60 end
  return pitches[id] or pitchByType[def.mapType]
end
local function battleView(s)
  if s.hoenn or s.terrain=="underwater" and not s.ground.layout then return end
  local level=Pipelines.level(paperId)
  if Pipelines.worldPipeline()~=paperId or level~=1 and level~=3 then return end
  local pitch=s.ground.layout and 56 or fieldPitch(s.session.map,s.ground.tiles[1].def)
  if not pitch then return end
  if s.ground.surfing or s.terrain=="water" or s.terrain=="surf" or (s.method and s.method:match("^rod")) then
    pitch=math.max(pitch,69)
  end
  -- Every trainer needs a known position for the throw, including both owners in pairs.
  if s.double then
    if s.wild or not s.pairTrainers or not s.ground.partner
        or #s.world.actors~=(s.soloPairs and 3 or 4) then return end
  elseif s.ground.partner or #s.world.actors~=(s.pack and #s.foes+1 or 2) then return end
  if not s.wild and not s.ground.rival then return end
  local paper=s.game.mods.exports.papermon
  local api=paper and paper.battle
  if not (type(api)=="table" and api.api==1 and type(api.draw)=="function"
      and type(api.project)=="function") then return end
  newPaper=newPaper or load("papermon.lua",load("papermon_depth.lua",mod),load("papermon_flames.lua"))
  local installed=mod.find and mod.find("papermon")
  local version=installed and installed.version
  local scene
  if s.ground.layout or level==3 then
    newScene=newScene or load("papermon_scene.lua",load("papermon_arena.lua"))
    scene=newScene(s,version)
    if not scene then return end
  end
  return newPaper(api,version,mod,pitch,level,scene)
end

-- The bridge copies party members. Vivid can display a reserve, even
-- another of the lead's species. The bundled PMD follower uses slot one.
local function fieldFilter(s)
  local exports=s.game.mods.exports
  local vivid=exports.wilds_of_hoenn
  local trigger=vivid and vivid.battleTrigger
  local pending=s.wild and trigger and trigger.pendingId
  local adapter=vivid and vivid.followerAdapter
  local renderer=adapter and adapter.renderer
  local companion=adapter and adapter.mon
  if exports.mystery_dungeon_follower then
    local npc=require("src.world.game3.Follower").current()
    if npc and npc.sprite and npc.sprite.pmdTicks~=nil then
      renderer,companion=npc.sprite,s.session.party[1]
    end
  end
  if not (renderer or pending) then return end
  local slot
  if companion and companion.personality then
    for i,m in ipairs(s.party) do
      if m.personality==companion.personality and m.species==companion.species then
        slot=i
        break
      end
    end
  end
  return function(list)
    -- A partner that has been sent out stays in its ball after recall.
    local hide=renderer and (not slot or s.fighters[slot] or s.bench[slot] or s.party[slot].hp<=0)
    if not (pending or hide) then return end
    local enemy,buddy
    for j=#list,1,-1 do
      local a=list[j]
      if pending and a.kind=="wild_mon" and a.i==pending then
        enemy=table.remove(list,j)
      elseif hide and a.kind=="follower" and (a.renderer==renderer or a.real==renderer) then
        buddy=table.remove(list,j)
      end
    end
    -- Vivid's Papermon panels put emotes and sparkles at the owner's
    -- feet. Remove the attached marks along with the hidden sprite.
    if vivid and (enemy or buddy) then
      for j=#list,1,-1 do
        local a=list[j]
        if a.mark and a.renderer and ((enemy and a.x==enemy.x and a.y==enemy.y)
            or (buddy and a.x==buddy.x and a.y==buddy.y)) then table.remove(list,j) end
      end
    end
  end
end

-- A field owner that declines a frame leaves a black map. Bypass both
-- selectors while RTC draws, without changing levels, options or caches.
-- SuperVoxel's required pipeline cannot be switched off with setLevel.
local flatBattle={[paperId]=true,supervoxel69=true}
function Compat.attach(s)
  s.filterFieldActors=fieldFilter(s)
  if not (Pipelines.get(paperId) or Pipelines.get("supervoxel69")) then return end
  local paper=battleView(s)
  local function active()
    return not s.closed and s.game.session==s.session
  end
  local function filter(select)
    return function()
      local id,def=select()
      if active() and flatBattle[id] and not (paper and id==paperId and Pipelines.level(id)==paper.level) then return nil end
      return id,def
    end
  end
  local draw=Pipelines.drawWorld
  local function render(id,ctx)
    if id~=paperId or not paper or not active() or ctx.game~=s.game then return draw(id,ctx) end
    if not s.frame or s.evolving or s.returnedToField and not s.returnPan then
      if paper.scene then paper.scene.ready=nil end
      return draw(id,ctx)
    end
    local fence=require("src.render.GraphicsFence")
    local ok,image=pcall(fence.call,paper.draw,paper,s,ctx,draw,id)
    if ok and image then return image end
    -- The API may decline a view on compact GPUs. Release ownership
    -- before display.lua asks again so this very frame can draw flat.
    if not ok then mod.log:warn("Papermon battle view: "..tostring(image)) end
    paper:close()
    paper=nil
  end
  if paper then Pipelines.drawWorld=render end
  local world,owner=Pipelines.worldPipeline,Pipelines.fieldOwner
  local battleWorld,battleOwner=filter(world),filter(owner)
  Pipelines.worldPipeline,Pipelines.fieldOwner=battleWorld,battleOwner
  local detach=s.detach
  s.detach=function()
    if Pipelines.drawWorld==render then Pipelines.drawWorld=draw end
    if paper then paper:close();paper=nil end
    if Pipelines.worldPipeline==battleWorld then Pipelines.worldPipeline=world end
    if Pipelines.fieldOwner==battleOwner then Pipelines.fieldOwner=owner end
    detach()
  end
end

-- Vivid Worlds' herd intro, wild doubles and Sweet Scent stat drop use
-- the turn-based state machine. Ordinary visible encounters use startWild.
function Compat.nativeWild(exports,opts)
  if not opts.wildsOfHoenn then return false end
  local vivid=exports.wilds_of_hoenn
  local patch=vivid and vivid.enginePatch
  return not patch or (patch.wildDoubleActive and patch.wildDoubleActive())
    or (patch.wildHerdActive and patch.wildHerdActive())
    or (vivid.battleTrigger and vivid.battleTrigger.pendingLured)
end

-- The bridge emits the events itself, but builds their payloads from
-- Battle.getState(), which is absent (or left over from a native fight).
-- Fill in just the event record before subscribers see it. Never install
-- an RTC fight as native battle state, even while running a done callback.
function Compat.notify(s,name,callback,result)
  if not Runtime.wants(name) then return callback(result) end
  local remove=Runtime.events:once(name,function(event)
    local o,actors=s.encounter,s.world.actors
    local player,enemy=actors[1].battler,actors[2].battler
    event.battle={fieldRush=true,wild=s.wild,double=s.double,player=player,enemy=enemy,
      playerParty=s.party,foeParty=s.foes,trainerId=s.trainerId,trainerClass=o.trainerClass,
      trainerName=o.trainerName,trainerClassName=o.trainerClassName}
    if name=="battle.started" then
      local mon=enemy.mon
      event.speciesId,event.species,event.level=mon.species,Gen3.speciesName(mon.species),mon.level
    end
  end,math.huge,"field_rush")
  local ok,err=pcall(callback,result)
  remove()
  if not ok then error(err,0) end
end

return Compat

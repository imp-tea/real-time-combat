-- Interoperate with other Gen 3 mods at the native encounter boundary.
local Pipelines=require("src.render.Pipelines")
local Runtime=require("src.mods.Runtime")
local Gen3=require("src.mods.Gen3Compat")
local Compat={}

-- A field owner that declines a frame leaves a black map. Bypass both
-- selectors while RTC draws, without changing levels, options or caches.
-- SuperVoxel's required pipeline cannot be switched off with setLevel.
local flatBattle={["papermon:hd"]=true,supervoxel69=true}
function Compat.attach(s)
  local vivid=s.game.mods.exports.wilds_of_hoenn
  local trigger=vivid and vivid.battleTrigger
  if s.wild and trigger then s.vividId=trigger.pendingId end
  s.vividFollower=vivid and vivid.followerAdapter and vivid.followerAdapter.renderer
  if not (Pipelines.get("papermon:hd") or Pipelines.get("supervoxel69")) then return end
  local function filter(select)
    return function()
      local id,def=select()
      if not s.closed and s.game.session==s.session and flatBattle[id] then return nil end
      return id,def
    end
  end
  local world,owner=Pipelines.worldPipeline,Pipelines.fieldOwner
  local battleWorld,battleOwner=filter(world),filter(owner)
  Pipelines.worldPipeline,Pipelines.fieldOwner=battleWorld,battleOwner
  local detach=s.detach
  s.detach=function()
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

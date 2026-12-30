-- Interoperate with other Gen 3 mods at the native encounter boundary.
local mod,load=...
local Pipelines=require("src.render.Pipelines")
local Runtime=require("src.mods.Runtime")
local Gen3=require("src.mods.Gen3Compat")
local Compat={}

local paperId="papermon:hd"
local newPaper
local function battleView(s)
  if Pipelines.worldPipeline()~=paperId or Pipelines.level(paperId)~=1 then return end
  -- Ordinary land encounters on Kanto's numbered routes. Every trainer
  -- needs a known position for the throw, including both owners in pairs.
  if not s.session.map:match("^FR_ROUTE_%d+$") or s.ground.layout or s.ground.surfing
      or s.terrain=="water" or s.terrain=="surf" or s.terrain=="underwater"
      or (s.method and s.method:match("^rod")) then return end
  if s.special or s.roamer or s.staticNpc or s.lesson or s.rocket then return end
  if s.double then
    if s.wild or not s.pairTrainers or not s.ground.partner
        or #s.world.actors~=(s.soloPairs and 3 or 4) then return end
  elseif s.ground.partner or #s.world.actors~=2 then return end
  if (s.wild and #s.foes~=1) or (not s.wild and not s.ground.rival) then return end
  local paper=s.game.mods.exports.papermon
  local api=paper and paper.battle
  if not (type(api)=="table" and api.api==1 and type(api.draw)=="function"
      and type(api.project)=="function") then return end
  newPaper=newPaper or load("papermon.lua",load("papermon_depth.lua",mod),load("papermon_flames.lua"))
  local installed=mod.find and mod.find("papermon")
  return newPaper(api,installed and installed.version)
end

-- A field owner that declines a frame leaves a black map. Bypass both
-- selectors while RTC draws, without changing levels, options or caches.
-- SuperVoxel's required pipeline cannot be switched off with setLevel.
local flatBattle={[paperId]=true,supervoxel69=true}
function Compat.attach(s)
  local vivid=s.game.mods.exports.wilds_of_hoenn
  local trigger=vivid and vivid.battleTrigger
  if s.wild and trigger then s.vividId=trigger.pendingId end
  s.vividFollower=vivid and vivid.followerAdapter and vivid.followerAdapter.renderer
  if not (Pipelines.get(paperId) or Pipelines.get("supervoxel69")) then return end
  local paper=battleView(s)
  local function active()
    return not s.closed and s.game.session==s.session
  end
  local function filter(select)
    return function()
      local id,def=select()
      if active() and flatBattle[id] and not (paper and id==paperId and Pipelines.level(id)==1) then return nil end
      return id,def
    end
  end
  local draw=Pipelines.drawWorld
  local function render(id,ctx)
    if id~=paperId or not paper or not active() or ctx.game~=s.game or not s.frame
        or s.evolving or s.returnedToField and not s.returnPan then return draw(id,ctx) end
    local fence=require("src.render.GraphicsFence")
    local ok,image=pcall(fence.call,paper.draw,paper,s,ctx)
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

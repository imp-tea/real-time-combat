-- Map the bridge roster to the people who throw, recall and speak. A
-- scripted fight can have no active object at all, or start through a
-- different script from the one attached to its overworld sprite.
local Policy=...
local Objects=require("src.core.game3.objects")
local Sight=require("src.core.game3.trainer_sight")
local Space=require("src.core.game3.scripting.space")
local P=require("src.core.game3.player")
local Rematches=require("src.core.game3.vs_seeker_data")
local Stage={}

-- League scripts branch to separate first-clear and rematch battles.
for slot,room in ipairs({"LORELEIS","BRUNOS","AGATHAS","LANCES"}) do
  Policy.trainers["FR_POKEMON_LEAGUE_"..room.."_ROOM"]={[409+slot]=1,[734+slot]=1}
end
local function kantoBase(id)
  local row=Rematches.REMATCHES[Rematches.byAny[id]]
  return row and row[1] or id
end
local function distance(npc)return math.abs(npc.px-P.px)+math.abs(npc.py-P.py)end
local function visible(lid)
  local npc=lid and Objects.find(lid)
  if npc and npc.visible and not npc.hidden and distance(npc)<=128 then return npc end
end

-- Use the same facility-class tables and floor slots as FireRed's
-- SetTrainerTowerNPCGraphics. Knockout floors have three separate fights.
local function tower(s)
  local Tower=require("src.core.game3.trainer_tower")
  local pack=Tower.pack() or {}
  local class=s.encounter.foe.trainerClass
  local index=Tower.floorIndexForMap(s.session.map)
  if s.double then
    local row=(pack.doublesTrainerInfo or {})[class] or {}
    return index and visible(2),index and visible(5),row.objGfx1,row.objGfx2
  end
  local row=(pack.singlesTrainerInfo or {})[class]
  local floor=index and Tower.floor(Tower.getChallengeId(s.session),index)
  local lid=3
  if floor and floor.challengeType==Tower.CHALLENGE_TYPE.KNOCKOUT then
    lid=nil
    for j,t in ipairs(floor.trainers) do
      if t.name==s.encounter.foe.trainerName and t.facilityClass==class then lid=({4,2,3})[j];break end
    end
  end
  return index and visible(lid),nil,row and row.objGfx
end

-- Resolve an absent trainer from the imported events. Inspect a copy so the
-- sight helper's trainer-ID cache never writes through to a map definition.
local function graphics(tid,side)
  local found
  for map,events in pairs(Space.bundle.events) do
    local pair=Policy.pairs[map] and Policy.pairs[map][tid]
    local fixed=pair and pair[side] or Policy.trainers[map] and Policy.trainers[map][tid]
    for _,def in ipairs(events.objects or events.objectEvents or {}) do
      if fixed and (def.localId or def.index)==fixed or not fixed and Sight.getTrainerId({def=def})==tid then
        local gid=tonumber(def.graphicsId or def.graphics)
        if gid and gid<240 then
          if found and found~=gid then return end -- ambiguous script
          found=gid
        end
      end
    end
  end
  return found
end

function Stage.find(s)
  local id=s.session.map
  if s.exhibition then return tower(s) end
  local function base(id) return s.hoenn and id or kantoBase(id) end
  local tid=base(s.trainerId)
  local ctx=Space.vm and Space.vm.ctx
  local speaker=ctx and (ctx.selectedLocalId or ctx.specialVars and ctx.specialVars[0x800F])
  local function find(t,explicit)
    local talking=explicit
    if not talking and ctx and ctx.trainerBattleOpponentA and t~=0
        and base(ctx.trainerBattleOpponentA)==t then talking=speaker end
    local npc=visible(Policy.objectId(id,t,talking,Objects,Sight))
    if npc and npc.localId==talking then
      local other=Sight.getTrainerId(npc)
      if other and base(other)~=t then return end
    end
    return npc
  end
  local first,second,partner
  if s.foeHalf then
    partner=base(s.trainerIdB)
    first,second=find(tid,s.npcId),find(partner,s.npcIdB)
  elseif s.double then
    local owners=Policy.pairOwners(id,tid,Objects,Sight)
    if not s.hoenn then
      for _,rows in pairs(Policy.pairs) do if rows[tid] then partner=tid end end
    end
    if owners then
      partner=tid
      first,second=visible(owners[1]),visible(owners[2])
    end
  end
  if not partner then first=find(tid,s.npcId) end
  local left=not first and graphics(tid,1)
  local right=partner and not second and graphics(partner,2)
  if partner and (not (first or left) or not (second or right) or first and first==second) then return end
  local reverse=second and (speaker==second.localId or first and speaker~=first.localId and distance(second)<distance(first))
  return first,second,left,right,reverse
end

-- A visual stand-in exists only in the battle's actor list. Pick an open,
-- dry tile with a clear throw, without spawning a persistent map entity.
function Stage.project(stage,world,sim,gid,other,side)
  local red=stage.trainer
  local best,npc=math.huge
  for dy=-3,3 do for dx=-4,4 do
    local x,y=red.x+dx*16,red.y+dy*16
    local key=math.floor(y/16)*stage.columns+math.floor(x/16)
    local score=(dx-3)^2+(dy-side)^2
    local px,py=x+stage.ox-8,y+stage.oy-8
    if score<best and dx*dx+dy*dy>=4 and stage.dry[key]
        and not (other and other.px==px and other.py==py)
        and not sim.wallTime(world,red.x,red.y,x-red.x,y-red.y,6) then
      best=score
      npc={projected=true,graphicsId=gid,px=px,py=py,facing=dx>0 and "left" or "right"}
    end
  end end
  return npc
end
function Stage.collect(list,stage,body)
  local npc=body and body.npc
  if not (npc and npc.projected) then return end
  list[#list+1]={kind="npc",i=#list+1,eventObject=npc,graphicsId=npc.graphicsId,
    x=npc.px,y=npc.py,sortY=npc.py,elevation=stage.elevation,facing=npc.facing,walkPhase=0}
end
return Stage

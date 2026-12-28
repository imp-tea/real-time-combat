-- Check the identity decisions separately from rendering. Use the shipped
-- policy and stock VS Seeker index with a small set of synthetic events.
local dir=assert(arg[1],"Expected a Real Time Combat mod directory").."/"
local engine=assert(arg[2],"Expected the engine checkout").."/"
local prefix="src.core.game3."
local objects,ctx,events={},{},{}
package.loaded[prefix.."player"]={px=32,py=32}
package.loaded[prefix.."objects"]={
  find=function(id)return objects[id]end,
  listActive=function()
    local ids={}
    for id in pairs(objects) do ids[#ids+1]=id end
    return ids
  end,
}
package.loaded[prefix.."trainer_sight"]={getTrainerId=function(n)
  return n and (n.trainerId or n.def and n.def.trainerId)
end}
package.loaded[prefix.."scripting.space"]={bundle={events=events},vm={ctx=ctx}}
package.loaded[prefix.."vs_seeker_data"]=dofile(engine.."src/core/game3/vs_seeker_data.lua")
local stage=assert(loadfile(dir.."staging.lua"))(dofile(dir.."encounters.lua"))
local battle={trainerId=499,session={map="FR_ROUTE_3"}}
objects[9]={localId=9,visible=true,px=32,py=48,trainerId=89}
assert(stage.find(battle)==objects[9])

-- A non-trainer speaker from a prior script cannot claim another fight.
objects[1]={localId=1,visible=true,px=48,py=32}
battle.trainerId,battle.session.map=102,"FR_ROUTE_1"
ctx.trainerBattleOpponentA,ctx.selectedLocalId=89,1
events.FR_VIRIDIAN_FOREST={objects={{localId=3,graphicsId=20}}}
local first,_,gid=stage.find(battle)
assert(not first and gid==20)
ctx.trainerBattleOpponentA=102
assert(stage.find(battle)==objects[1])
objects[1].trainerId=103
assert(not stage.find(battle))
events.another={objects={{localId=7,graphicsId=17,trainerId=102}}}
local other,_,ambiguous=stage.find(battle)
assert(not other and not ambiguous)

-- Knockout floors order scripted objects differently from their party rows.
local floor={challengeType=2,trainers={}}
package.loaded[prefix.."trainer_tower"]={
  pack=function()return {}end,floorIndexForMap=function()return 0 end,
  getChallengeId=function()return 2 end,floor=function()return floor end,
  CHALLENGE_TYPE={KNOCKOUT=2},
}
battle.session.map="FR_TRAINER_TOWER_1F"
battle.exhibition,battle.trainerId=true,0
for j,lid in ipairs({4,2,3}) do
  objects[lid]={localId=lid,visible=true,px=16*j,py=16}
  floor.trainers[j]={name="Trainer "..j,facilityClass=5}
  battle.encounter={foe={trainerName=floor.trainers[j].name,trainerClass=5}}
  assert(stage.find(battle)==objects[lid])
end
print("PASS staging single rematch, speaker identity, ambiguous event and knockout slots")

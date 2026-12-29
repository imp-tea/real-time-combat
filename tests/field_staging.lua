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
local stage=assert(loadfile(dir.."staging.lua"))(dofile(dir.."encounter_policy.lua"))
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

-- Exercise the same transfer clock for a recall and the next send-out.
-- Both directions must trace the same arc, even on short, vertical throws.
local transfer=dofile(dir.."transfer.lua")
local trainer={x=64,y=48}
for _,x in ipairs({40,64,88}) do
  local a={x=x,y=72,withdrawn=true}
  local cries=0
  local s={world={nextAttack=5},audio={cry=function(_,actor,reason)
    assert(actor==a and reason=="send")
    cries=cries+1
  end}}
  transfer.start(s,a,trainer,"send",nil,.25)
  local sent=s.transfer
  assert(not a.withdrawn and a.firstIncomingCast==5 and transfer.pose(sent).alpha==0)
  transfer.update(s,.25)
  assert(sent.time==0 and cries==0)
  local ax,ay=trainer.x+sent.side*6,trainer.y-3
  local bx,by=a.x,a.y-10
  local mx,my=transfer.point(ax,ay,bx,by,.5,sent.side)
  assert((mx-trainer.x)*sent.side>0 and my<math.min(ay,by))
  transfer.update(s,.65)
  assert(transfer.pose(sent).alpha==1 and cries==1)
  transfer.update(s,.26)
  assert(not s.transfer and not a.withdrawn and cries==1)
  transfer.start(s,a,trainer,"recall")
  assert(transfer.progress(s.transfer)==1 and s.transfer.side==sent.side)
  transfer.update(s,.7)
  assert(not s.transfer and a.withdrawn and cries==1)
end
print("PASS arcing send-out, delayed reveal, single cry and recall")

-- A capture can take the camera to Red and back to the same battle.
-- A pre-existing field offset belongs to the map, even at the midpoint.
local panX,panY
package.loaded["src.render.Renderer"]={worldViewSize=function()return 240,160 end}
package.loaded[prefix.."field_view"]={setCameraPanning=function(x,y)panX,panY=x,y end}
local camera=dofile(dir.."camera.lua")
local exit=dofile(dir.."battle_exit.lua")({})
local view={field=function()end}
local function frame(s)camera.frame(s,view)end
local s={
  basePanX=7,basePanY=-5,ground={ox=-80,oy=-80},
  scrollX=216,scrollY=72,world={actors={{x=230,y=60}}},
  clock={set=function()end},game={input={reset=function()end}},
}
frame(s)
assert(panX==103 and panY==-53)
local landed=false
exit.returnToField(s,function()
  assert(panX==7 and panY==-5 and not s.returnPan)
  landed=true
end)
exit.stepReturn(s,.2,frame)
assert(panX==88 and panY==-45 and not landed)
exit.stepReturn(s,.2,frame)
assert(panX==55 and panY==-29 and not landed)
exit.stepReturn(s,.4,frame)
assert(landed and s.returnedToField)
frame(s)
assert(panX==7 and panY==-5)
exit.resumeCapture(s,function()
  assert(panX==103 and panY==-53 and not s.returnedToField)
end)
exit.stepReturn(s,.4,frame)
assert(panX==55 and panY==-29)
exit.stepReturn(s,.4,frame)
assert(not s.returnPan and not s.returnedToField)
print("PASS eased camera return, preserved field offset and reverse capture pan")

-- Check the same cycle used by the controller and by knockout recovery.
local sim=dofile(dir.."kernel.lua").sim
local controls=dofile(dir.."controls.lua")(sim,{slots={}})
local actors={}
for i=1,5 do
  actors[i]={id=i,team=(i==1 or i==3) and 1 or 2,hp=10,statuses={},
    x=i*16,y=16,hurtX=0,hurtY=0,emitterX=0,emitterY=0,sleep=0}
end
local group={world={actors=actors,time=1},reacquireTarget=true}
local player=actors[1]
player.selectedTarget=2
actors[2].hp=0
actors[4].withdrawn=true
actors[5].teleportLockUntil=2
controls.cycle(group)
assert(not player.lockTarget and group.reacquireTarget)
group.world.time=2
controls.cycle(group)
assert(player.lockTarget==5 and player.selectedTarget==5 and not group.reacquireTarget)
actors[4].withdrawn=nil
controls.cycle(group)
assert(player.lockTarget==4 and player.selectedTarget==4)
print("PASS target cycling skips allies, fainted, withdrawn and hidden opponents")

-- Additional opponents use the engine's picker and the weights that belong
-- to the supplied pool, even when a companion mod provides a custom pool.
local pool={slots={{species=16,level=4},{species=19,level=6}},weights={0,100}}
local picks=0
package.loaded[prefix.."encounters"]={_h={
  pick_slot=function(slots,weights)
    assert(slots==pool.slots and weights==pool.weights)
    picks=picks+1
    return slots[2]
  end,
  level_of=function(row)return row.level end,
  wild_level_allowed_by_repel=function(level)return level>=5 end,
}}
package.loaded[prefix.."pokemon"]={national=function(id)return id end}
package.loaded[prefix.."rng"]={Random=function()return 0 end}
for _,name in ipairs({"dex","audio","song_ids"}) do package.loaded[prefix..name]={} end
local wild=dofile(dir.."wild_groups.lua")(sim,{waterCell=function()return false end},nil,
  dofile(dir.."encounter_policy.lua"),{bodies={["19"]={}}})
local first={species=16,level=4,wildPool=pool}
local rows=wild.rows({session={map="FR_ROUTE_1"}},{foe=first,wildGroupSize=2},{level=4})
assert(picks==1 and #rows==2 and rows[1]==first and rows[2].species==19 and rows[2].level==6)
print("PASS wild group selection respects the supplied encounter pool")

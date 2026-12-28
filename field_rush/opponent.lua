-- Only augment a matching native boss lineup. A trainer modified by
-- another mod keeps its own roster and native move choices.
local module,K,Ground,Loadout,Stamina,Items,lib,Flow=...
local Trainers=require("src.core.game3.scripting.trainers")
local Pokemon=require("src.core.game3.pokemon")
local model=module("ai_model")(K,Ground,Loadout.cost,module("ai_effects"),module("ai_actions"),
  module("ai_fields"),module("ai_control"),module("ai_zones"),module("ai_copying"),
  module("ai_survival"),module("ai_conditions"),module("ai_strikes"),module("ai_mobility"),
  module("ai_areas"),module("ai_reactive"),module("ai_team"),module("ai_groups"),module("ai_passives"))
local trial=module("ai_trial")(false,false,lib.tacticalAI==true)
local tactical=module("tactical_ai")(K,model,Stamina.dodgeCost,module("ai_behavior"),trial,module("ai_prediction"))
local ai=module("wild_ai")(K.sim,Ground,Loadout.cost,K.behaviors,Stamina.dodgeCost,tactical)
local stock=module("ai_items_runtime")(K,Items,module("ai_items")(K,model),trial)
-- Trainer and class numbers overlap between regions.
local hoenn=require("src.core.game3.profile").active().family=="rse"
local leaders=module("leaders",hoenn and require("src.core.game3.constants").active().trainer_classes.byName)
if not hoenn then
  leaders.movesets=module("gym_movesets")
  leaders.lateParties=module("late_boss_parties")
  leaders.validate(lib)
end
local Team=module("ai_team_runtime")(K,Flow,trial)
local M={brain=ai}
function M.roster(s,o,rows)
  if s.exhibition then return rows end
  local id=s.trainerId
  s.trainerClass=o.trainerClass or o.foe.trainerClass or (Trainers.get(id) or {}).class
  local original=Trainers.foeFromId(id)
  if original and s.foeHalf then
    original=require("src.core.game3.battle_bridge").twoOpponentFoe(original,s.trainerIdB)
  end
  if not original or #original.party~=#rows then return rows end
  for j,m in ipairs(original.party) do
    if m.species~=rows[j].species or m.level~=rows[j].level then return rows end
    for i=1,4 do if (m.moves or {})[i]~=(rows[j].moves or {})[i] then return rows end end
  end
  s.nativeRoster=true
  if s.double or not (leaders.movesets[id] or leaders.lateParties[id]) then return rows end
  s.boss=true
  return leaders.party(id,rows)
end
function M.moves(s,m,slot)
  if s.boss then return leaders.moves(lib,s.trainerId,Pokemon.national(m.species),slot) end
  if s.nativeRoster or s.wild and not s.towerGhost or s.exhibition then
    local owner=s.foeHalf and slot>s.foeHalf and s.trainerIdB or s.trainerId
    local moves=Loadout.enemy(m,owner,s.exhibition,s.hoenn)
    if #moves>0 then return moves end
  end
end
function M.init(s,o,switch)
  s.aiSkill=leaders.aiSkill(o.trainerId,s.trainerClass or o.trainerClass,s.exhibition)
  if s.foeHalf then
    local other=Trainers.get(s.trainerIdB) or {}
    s.partnerSkill=leaders.aiSkill(s.trainerIdB,other.class)
    s.partnerTuning=leaders.tuning(s.trainerIdB,other.class)
  end
  s.leaderTuning=leaders.tuning(o.trainerId,s.trainerClass or o.trainerClass)
  trial.attach(s,o)
  tactical.attach(s.world)
  s.brains=s.brains or {}
  for j=2,#s.world.actors do M.reset(s,s.world.actors[j]) end
  if not s.group and s.trainerId and #s.foes>1 then
    Team.attach(s,{
      switch=switch,
      replacement=function(actor)
        local seen=s.brain and s.brain.tactics and s.brain.tactics.lastVisible
        if seen then
          local best=model.team.context(s,actor,seen).team.best
          if best then return best.token end
        end
        local list=s.aiTeam.list(actor)
        return list[1] and list[1].token
      end,
      inspect=function(m)
        local b=require("src.core.game3.battle.state").makeBattler(m,"enemy")
        return {hp=m.hp,maxHP=m.maxHp,type1=b.type1,type2=b.type2,moves=s.kits[m]}
      end,
    })
  end
  if s.exhibition then return end
  local function inventory(foe,first)
    s.aiItems=nil
    stock.attach(s,trial.items(s,{foe=foe}),{
      owns=function(a)return a.team==2 and (not s.foeHalf or (a.groupSlot<=s.foeHalf)==first)end,
      supported=function(a)return tactical.supported(s.world,a)end,
      notice=function(message)s.notice,s.timer,s.noticeUntil=message,1.5,s.age+1.5 end,
    })
    return s.aiItems
  end
  local left=inventory(o.foe,true)
  if s.foeHalf then
    local right=inventory(Trainers.foeFromId(s.trainerIdB),false)
    s.aiItems={
      first=left,second=right,
      step=function()
        if left then left.step() end
        if right then right.step() end
      end,
      bind=function(actor)
        if left then left.bind(actor) end
        if right then right.bind(actor) end
      end,
    }
  end
end
-- A replacement never inherits its predecessor's stale observations,
-- decision timer or target. Delay the second enemy in a pair as in Rush.
function M.reset(s,a)
  local partner=s.foeHalf and a.groupSlot>s.foeHalf
  a.labSkill=a.team==1 and "trainer" or partner and s.partnerSkill or nil
  a.tuning=a.team==2 and (partner and s.partnerTuning or s.leaderTuning) or nil
  a.brain=ai.new(a,s.world.time,nil,a.tuning)
  if s.double and a.team==2 and a.id~=2 then a.brain.nextDecision=s.world.time+.65 end
  s.brains[a.id]=a.brain
  if a.id==2 then s.brain=a.brain end
end
function M.input(s,a)
  if a.hp<=0 or a.withdrawn then return {} end
  if not a.brain then M.reset(s,a) end
  return ai.input(s,a,a.brain)
end
return M

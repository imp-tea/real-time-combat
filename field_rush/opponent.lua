-- Keep the native rosters and move choices. Only import decision-making
-- and skill profiles, so a trainer edit from another mod still takes effect.
local module,K,Ground,Loadout,Stamina,Items=...
local model=module("ai_model")(K,Ground,Loadout.cost,module("ai_effects"),module("ai_actions"),
  module("ai_fields"),module("ai_control"),module("ai_zones"),module("ai_copying"),
  module("ai_survival"),module("ai_conditions"),module("ai_strikes"),module("ai_mobility"),
  module("ai_areas"),module("ai_reactive"),module("ai_team"),module("ai_groups"),module("ai_passives"))
local trial=module("ai_trial")(false,false,true)
local tactical=module("tactical_ai")(K,model,Stamina.dodgeCost,module("ai_behavior"),trial,module("ai_prediction"))
local ai=module("wild_ai")(K.sim,Ground,Loadout.cost,K.behaviors,Stamina.dodgeCost,tactical)
local stock=module("ai_items_runtime")(K,Items,module("ai_items")(K,model),trial)
local leaders=module("leaders")
local M={}
function M.init(s,o)
  s.aiSkill=leaders.aiSkill(o.trainerId,o.trainerClass)
  s.leaderTuning=leaders.tuning(o.trainerId,o.trainerClass)
  trial.attach(s,o)
  tactical.attach(s.world)
  s.brains={}
  -- Native paired-trainer rows carry separate inventories. Never let one
  -- trainer spend the other's stock, or let an AI spend items on our ally.
  if not s.foeHalf and not s.exhibition then
    stock.attach(s,trial.items(s,o),{
      supported=function(actor)return actor.team==2 and tactical.supported(s.world,actor)end,
      notice=function(message)s.notice,s.timer=message,1.5 end,
    })
  end
end
function M.input(s,a)
  if a.hp<=0 then return {} end
  if not a.brain then a.brain=ai.new(a,s.world.time,nil,s.leaderTuning) end
  s.brains[a.id]=a.brain
  if a.id==2 then s.brain=a.brain end
  return ai.input(s,a,a.brain)
end
return M

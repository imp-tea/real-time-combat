local mod,load,profile=...
local function module(name,...)return load(name..".lua",...)end
local K=module("kernel")
local Sim=K.sim
local lib=module("library")
for _,name in ipairs(lib.parts) do
  for group,rows in pairs(load(name)) do for key,v in pairs(rows) do lib[group][key]=v end end
end
for id,t in pairs(lib.rescueScales or {}) do K["data.species_scales"][tonumber(id)]=t end
local Pokemon=require("src.core.game3.pokemon")
local Camera=module("camera")
local Arena=module("arena",module("encounters"),Camera,module)
local Region=module("battle_region",Arena.terrain,Arena.ghosts)
local Collision=require("src.core.game3.collision")
local Exp=require("src.core.game3.battle.experience")
local Catch=require("src.core.game3.battle.catching")
local Prize=require("src.core.game3.battle.prize")
local Bag=require("src.core.game3.bag")
local Rng=require("src.core.game3.rng")
local foe=module("stock_foe")
local native=module("native_move")
local Loadout=module("loadout")(lib,native)
local Stats=module("misty_stats")(K,module("misty_palettes"))
local Held=module("held_items")
local Damage=module("damage",native,Stats,K.behaviors,Held,module("field_formula",lib.moveCategories))
local unownKey=module("unown_key")
local Conditions=module("conditions")
local Balance=module("balance")
local Stamina=module("stamina")
local Channel=module("channel")(K,Stamina)
local Revision=module("move_revision")(K,Stamina,Channel)
local Early=module("early_moves")(K,Channel)
local Setup=module("setup_moves")(K)
local Tactics=module("tactics_moves")(K,Early,Setup)
local Zones=module("zone_moves")(K)
local Tricks=module("trick_moves")(K)
local Finisher=module("finisher_moves")(K)
local Moon=module("moon_moves")(K,Stamina)
local Shots=module("shot_moves")(K)
local Status=module("status_timing")(K)
local Ground=module("ground")
local Terrain=module("ground_terrain")(Collision,require("src.core.game3.mb"))
local Surface=module("surfaces")(K,Ground,Terrain)
local Clash=module("clashes")(K,native,Surface)
local Passive=profile.rules
local families={}
for _,name in ipairs({"fire_flying","grass_poison","ground_rock","ice_psychic","bug_ghost","dragon_dark","steel"}) do
  families[#families+1]=module(name.."_passives")
end
local emitters=module("emitters")
local flames=module("flames",module("flame_sources",K,emitters))
local water=module("water_moves",K,emitters)
local Items=module("items")(K.behaviors,Conditions)
local Rock=module("rock_terrain",native)
local Water=module("water")
Water.Moves,Water.Ledges=water,module("ledges")
local Impact=module("impact")
local Flow=module("battle_flow")(K)
local Exit=module("battle_exit")(Flow)
local Rules={camera=Camera,items=Items,ground=Ground,fields=module("ground_zones")(K,Channel,Terrain),
  water=Water,rock=Rock,impact=Impact,vines=module("vines")(K),electric=module("electric")(K),
  zones=Zones,setup=Setup,tricks=Tricks,finisher=Finisher,emitters=emitters,flames=flames,stats=Stats,
  status=Status,shots=Shots,flow=Flow,complex=module("complex_moves")(K,Finisher,Loadout,native),
  vermilion=module("vermilion_moves")(K),finale=module("surge_finale")(K,Flow,Impact),
  momentum=module("momentum_moves")(K),celadon=module("celadon_moves")(K,Loadout,Status.damaging),
  erika=module("erika_moves")(K),scope=module("scope_moves")(K),held=Held,
  roster=module("roster_moves")(K,Stats)}
Rules.electric.Moves=module("electric_moves",K,Rules.electric.stroke,lib.moves)
local art=module("move_art",module,K,lib,emitters,Rules.vines,Terrain,Rules.fields)
Rules.art=art
local function settings(session)
  session.modData=session.modData or {}
  session.modData.field_rush=session.modData.field_rush or {}
  return session.modData.field_rush
end
Rules.bindings=module("bindings",mod.game,settings)
Rules.bindings.icons=module("input_icons",Rules.bindings)
Rules.hold=module("item_hold")
local Vfx=module("vfx_feedback")(K,lib,module("vfx"),Ground,flames,water,Rules.electric.Moves,art.SteelMoves,art.DragonMoves,art.MoveArt)
local AI=module("opponent",module,K,Ground,Loadout,Stamina,Items,lib,Flow)
local pools=module("encounters")
pools.activeWeights=function(pool)return pool.weights end
local Groups=module("wild_groups")(Sim,Ground,AI.brain,pools,lib)
local Rockets=module("rocket_reinforcements")(Sim,Ground,AI.brain,lib,Groups)
local Cinema=module("cinematic")
local UI=module("draw",mod,module,K,lib,Loadout,Rules)
local Ghost=module("tower_ghost")
local Sound=module("sound",module,K)
local Clock=module("battle_clock")
local Transfer=module("transfer")
local Shiny=module("shiny_appearance")(mod)
local Pad=module("controls")(Sim,Rules.bindings,Rules.hold,UI.controls)
local Special=module("special",module,Sim,Ground,Sound,Pad)
local Entrance=module("entrance",module,lib,Cinema,Groups,Ghost,Vfx,Rules.bindings)
local ids={}
for key,r in pairs(lib.moves) do
  local ok,id=pcall(native,r)
  if ok then
    local index=tonumber(key:match("^(%d+):"))*1000+id
    -- Rescue techniques can share a damage/sound ID with a native move.
    if not ids[index] or not r.rescueTechnique then ids[index]=key end
  end
end
local function moves(m)
  local keys={}
  for _,id in ipairs(m.moves or {}) do
    local key=ids[Pokemon.national(m.species)*1000+id]
    if key then keys[#keys+1]=key end
  end
  return keys
end
local book=module("book",mod,module,profile,lib,Loadout,native,K,moves,Rules.bindings)
local function bindStats(s,a,m)
  local p=assert(s.identities[m] or profile.passive(s.session,m),"no passive")
  Damage.bind(a,m)
  -- Zero means no native ability. nil would make Damage.calc fall back to
  -- battler.mon.ability and stack the stock ability on top of the passive.
  a.battler.ability=0
  a.battler.customPassive,a.passiveName=p.id,p.name
  a.negativeDurationScale=p.id=="shed_skin" and .7 or nil
  a.controlLossScale=p.id=="majestic" and .75 or nil
end
local Evolution=module("evolve",book,Sim,Stamina,Damage,bindStats,Sound.music)
local function bind(s,a,m)
  Sim.setSpecies(s.world,a,Pokemon.national(m.species))
  a.unownForm=a.species==201 and unownKey(m.personality) or nil
  a.moves=a.team==1 and book.slots(s.session,m) or s.kits[m]
  if s.started then
    for _,key in pairs(a.moves) do a.cooldowns[key]=Sim.config(lib.moves[key]).cooldown or 0 end
  end
  Stamina.bind(s,a,m)
  if a.team==1 and a.id~=1 then
    a.maxStamina,a.staminaRegen=Stamina.stats(m)
    a.stamina=a.maxStamina
  end
  if a.team==1 then a.fieldBadges=s.fieldBadges end
  bindStats(s,a,m)
  Damage.refreshWalkSpeed(s,a)
  Conditions.bind(a,m)
  a.label=Pokemon.name(m.species)
  Rules.vermilion.enter(s.world,a)
  a.onHealthChange=function(actor,amount,attack)
    Impact.healthChange(s,actor,amount,attack)
    if amount<0 and actor.hp<=0 and s.world.onLethalDamage then s.world.onLethalDamage(actor) end
  end
  a.onMoveStaminaSpent=function(actor,amount)
    if s.world.moveStaminaSpent then s.world.moveStaminaSpent(actor,amount) end
  end
  a.hasWallShelter=function(actor)return s.world.wallShelter and s.world.wallShelter(actor) end
  a.onFieldStatChange=function(actor)if s.world.checkHeldItems then s.world.checkHeldItems(actor) end end
end
local function available(s,team,from,delta,owner)
  local list=team==1 and s.party or s.foes
  for offset=1,#list do
    local slot=(from-1+offset*delta)%#list+1
    local m=list[slot]
    local free=m.hp>0 and not Pokemon.isEgg(m)
    if team==2 and s.foeHalf then
      free=free and ((slot<=s.foeHalf)==(owner==2))
    end
    for _,a in ipairs(s.world.actors) do
      if a.team==team and a.groupSlot==slot then free=false end
    end
    if free then return slot end
  end
end
local function enter(s,actor,slot)
  local player=actor.team==1
  local m=(player and s.party or s.foes)[slot]
  actor.groupSlot=slot
  bind(s,actor,m)
  actor.battler.partyIndex=slot
  actor.battler.side=player and "player" or "enemy"
  if player then
    local last=s.bench[slot]
    if last then
      actor.stamina=math.max(0,actor.maxStamina-(last.maxStamina-last.stamina))
      actor.staminaDelay,actor.dodgeCooldown=last.staminaDelay,last.dodgeCooldown
      s.bench[slot]=nil
    end
    if Rules.held.item(actor)==Rules.held.ids.AMULET_COIN then s.amulet=true end
    if (s.guardSpecUntil or 0)>s.world.time then
      actor.statuses.mist={fromBag=true,remaining=s.guardSpecUntil-s.world.time,duration=10}
    end
    s.fighters[slot]=actor
    s.participants[slot]=true
    if actor.id==1 then
      s.index,s.slot,s.choice=slot,slot,1
      for _,target in ipairs(s.world.actors) do
        if target.team==2 and target.hp>0 and target.credits then target.credits[slot]=true end
      end
    end
  elseif not s.towerGhost then
    if s.pack or s.rocket then actor.credits={[s.index]=true} end
    require("src.core.game3.battle.state").markOpponentSeen(s,actor.battler)
  end
end
local function build(s)
  local w=Sim.new(lib)
  local flags=require("src.core.game3.scripting.flags")
  local space=require("src.core.game3.scripting.space")
  s.fieldBadges={badges={}}
  for _,n in ipairs({1,3,5,7}) do
    s.fieldBadges.badges[n]=flags.hasBadge(space.active and space.store or s.session,n)
  end
  s.bench={}
  s.world=w
  s.fighters={}
  if s.pack then
    for j=3,#s.foes+1 do
      local actor=Sim.new(lib).actors[2]
      actor.id=j
      w.actors[j]=actor
    end
  elseif s.double then
    local extra=Sim.new(lib)
    local data=s.session.modData and s.session.modData.field_rush
    s.soloPairs=data and data.soloPairs
    for j=s.soloPairs and 2 or 1,2 do
      local index=#w.actors+1
      extra.actors[j].id=index
      w.actors[index]=extra.actors[j]
    end
  end
  for j,a in ipairs(w.actors) do
    a.team=(j==1 or j==3 and s.double and not s.soloPairs) and 1 or 2
    local slot=j==1 and s.index or j==2 and 1 or available(s,a.team,0,1,a.id)
    if not slot then return false end
    enter(s,a,slot)
  end
  if not Arena.build(s,Sim,Region,Ground,s.encounter) then return false end
  for _,a in ipairs(w.actors) do Sim.toggleLock(w,a) end
  s.selectedSlot=available(s,1,s.index,1) or s.index
  s.team,s.partyRoster,s.opponents=s.party,s.party,s.foes
  s.group=s.double or s.pack
  local hook=Ground.fishingCast({method=s.method})
  if hook then
    local stage,map=s.ground,s.game.data.maps[s.session.map]
    hook.x,hook.y=(hook.cellX+.5)*16-stage.ox,(hook.cellY+.5)*16-stage.oy
    hook.events,hook.mapWidth={},map.width
    for _,events in ipairs({map.coordEvents or {},map.bgEvents or {}}) do
      for _,event in ipairs(events) do hook.events[event.y*map.width+event.x]=true end
    end
    if not Ground.placeWild(stage,w,w.actors[2],Sim,hook) then return false end
    Cinema.startWild(s,hook)
  end
  s.teamSlots={}
  for j=1,#s.party do s.teamSlots[j]=j end
  Items.select(s,0)
  Rock.bind(w,Sim)
  w.contactDamage,w.residualDamage,w.scaleDamage=Damage.contact,Damage.residual,Balance.damage
  if s.trainerId==416 then w.moveMatchup=Damage.surgeMatchup end
  w.emission=emitters.capture
  s.flameFields=nil

  s.held={}
  w.stepChannel=function(actor,cast,recipe)
    if Sim.config(recipe).revision=="hydro" then Revision.hydro(s,actor,cast,recipe)
    else Channel.step(s,actor,cast,recipe) end
  end
  Revision.attach(s)
  Rules.vines.attach(w)
  Rules.electric.attach(w)
  w.beamAim=function(actor,beam,target)
    if actor.id==1 and (actor.manualAim or not actor.lockTarget) then return s.ax,s.ay end
    if actor.aiAim and actor.manualAim then return actor.aiAim.x-beam.x,actor.aiAim.y-beam.y end
    if Sim.trackable(target) then return target.x+target.hurtX-beam.x,target.y+target.hurtY-beam.y end
  end
  Early.attach(s)
  Setup.attach(s)
  Tactics.attach(s)
  Zones.attach(s)
  Tricks.attach(s)
  Finisher.attach(s)
  Moon.attach(s)
  Rules.complex.attach(s,Ground)
  Stats.attach(s)
  Status.attach(s)
  Flow.attach(s,{identity=function(a)return a.battler.mon end,
    healthy=function(m)return m.hp>0 end,reserve=function(a)
      if a.team==2 and s.aiTeam then
        local chosen=s.aiTeam.valid(a,a.aiReserveToken)
        local first=s.aiTeam.list(a)[1]
        return chosen or first and first.token
      end
      if a.id==1 and s.selectedSlot~=s.index then return s.party[s.selectedSlot] end
      local slot=available(s,a.team,a.groupSlot,1,a.id)
      return (a.team==1 and s.party or s.foes)[slot]
    end})
  Rules.momentum.attach(s)
  Rules.erika.attach(s)
  Rules.celadon.attach(s)
  Rules.scope.attach(s)
  Rules.vermilion.attach(s)
  Rules.finale.attach(s,function(state,actor,arrived)
    local reserve=state.tFlow.adapters.reserve(actor)
    if not reserve then return false end
    if actor.team==2 and state.aiTeam then return state.switchEnemy(reserve,arrived) end
    for j,m in ipairs(actor.team==1 and state.party or state.foes) do
      if m==reserve then
        state.replace(actor,j)
        if arrived then arrived(state.world.actors[actor.id]) end
        return true
      end
    end
  end)
  Shots.attach(s)
  Rules.fields.attach(s)
  Water.attach(s,Ground)
  Water.Ledges.attach(s)
  UI.attack.attach(s)
  w.onNoEffect=function(_,a)Impact.noEffect(s,a)end
  w.onAccuracyMiss=function(_,a)Impact.missed(s,a)end
  w.onDamageHit=function(target,attack,damage,r,armored,hitIndex)
    local t=Sim.config(r)
    Impact.hit(s,target,attack,damage,t,armored,hitIndex)
    -- This controller advances age one tick at a time.
    target.impact.start=s.age
    if r.move_type=="ELECTRIC" and not armored then target.hurt=target.hurt+.15 end
  end
  Surface.attach(s)
  Clash.attach(s)
  Passive.attach(s,K,families[1],families[2],families[3],families[4],families[5],families[6],families[7],Status.damaging)
  Rules.roster.attach(s)
  Rules.held.attach(s,K,native,Conditions)
  Vfx.attach(s)
  w.focusedOpponent=function(actor)return Sim.target(w,actor)end
  local function base(key)
    if key=="dodge" then return Stamina.dodgeCost end
    local t=Sim.config(lib.moves[key])
    if t.revision=="hydro" or t.revision=="solar" then return 0,t end
    return t.channel and t.pulse_cost or Loadout.cost(key),t
  end
  w.payAction=function(actor,key)
    local cost,t=base(key)
    if actor.stamina<w.actionCost(actor,key,cost) then
      if actor.id==1 then Impact.tooTired(s,actor) end
      return false
    end
    return Moon.pay(actor,key,cost,t and t.channel,lib,w.passiveCostScale(actor,key))
  end
  w.cost=function(a,key)return Moon.cost(a,key,base(key),lib)*w.passiveCostScale(a,key) end
  w.actionCost=function(actor,key,cost)
    return Moon.cost(actor,key,cost,lib)*w.passiveCostScale(actor,key)
  end
  w.target=function(actor)return Sim.target(w,actor)end
  s.choice=1
  return true
end
local function sync(s)
  for _,a in ipairs(s.world.actors) do
    Conditions.sync(a)
    a.battler.mon.hp=a.hp
  end
end
-- A knockout has already awarded XP when we show these choices. Do not
-- advance the kernel or repeat the award while a prompt is on screen.
local function victory(s)
  local gain=0
  if not s.wild and not s.exhibition then
    local prize={double=s.double and not s.foeHalf,moneyMultiplier=s.amulet and 2 or 1}
    gain=Prize.awardTrainerWin(s.session,s.trainerId,prize)
    if s.foeHalf then gain=gain+Prize.awardTrainerWin(s.session,s.trainerIdB,prize) end
  end
  local function finish()s.finish("win")end
  if s.trainerId then
    s.pages=Entrance.closing(s,gain)
    s.page,s.afterSpeech=1,finish
    s.cut={phase="dialogue",time=0,owner=s.speakers[1]}
    return
  end
  finish()
end
local function replace(s,old,slot)
  local w=s.world
  local fresh=Sim.new(lib).actors[old.team]
  fresh.id,fresh.team,fresh.x,fresh.y=old.id,old.team,old.x,old.y
  fresh.fieldTrainer=old.fieldTrainer
  Rules.roster.leave(w,old)
  Stats.leave(old)
  Flow.leave(s,old)
  Rules.fields.leave(w,old)
  Rules.complex.leave(old)
  Status.leave(w,old)
  Shots.leave(w,old)
  Rules.celadon.leave(old)
  Rules.erika.leave(old)
  Setup.clearBind(w,old)
  old.withdrawn=true
  if old.team==1 then
    s.fighters[old.groupSlot]=nil
    if old.hp>0 then
      if not old.nativeCondition or old.nativeCondition.kind~="numb" then old.statuses.numb=nil end
      s.bench[old.groupSlot]=old
    end
  end
  w.actors[old.id]=fresh
  enter(s,fresh,slot)
  if fresh.id==1 then
    local target=Sim.target(w,fresh) or w.actors[2]
    -- A remote knockout should not pull the fight back across map seams.
    local remote=old.hp<=0 and Flow.outOfTrainerRange(s,old)
    if not remote or not Ground.placeReplacement(s.ground,w,fresh,target,Sim,nil,target) then
      Ground.placeSendOut(s.ground,w,fresh,s.ground.trainer,target,Sim)
    end
    fresh.facing=Sim.facing(target.x-fresh.x,target.y-fresh.y)
    s.switchReady=w.time+3
  elseif fresh.team==2 and fresh.fieldTrainer then
    Ground.placeSendOut(s.ground,w,fresh,fresh.fieldTrainer,w.actors[1],Sim)
    fresh.facing=Sim.facing(w.actors[1].x-fresh.x,w.actors[1].y-fresh.y)
    if s.rocket then
      s.rocket.deployed[slot]=fresh.id
      s.rocket.nextCall=w.time+Rockets.interval
    end
  end
  if fresh.id~=1 then AI.reset(s,fresh) end
  if s.aiItems and fresh.team==2 then s.aiItems.bind(fresh) end
  if not s.animating then s.audio:cry(fresh,"entry") end
  w.winner=nil
  Sim.toggleLock(w,fresh)
  s.selectedSlot=available(s,1,s.index,1) or s.index
end
-- Only the presentation clock advances between recall and send-out.
local function switch(s,slot)
  local actor=s.world.actors[1]
  local trainer=s.ground.trainer
  s.animating=true
  Transfer.start(s,actor,trainer,"recall",function()
    replace(s,actor,slot)
    Transfer.start(s,s.world.actors[1],trainer,"send",function()s.animating=nil end)
  end)
end
local function reserves(s)
  local rows={}
  for n,m in ipairs(s.party) do
    if s.towerGhost~="hidden" and not s.fighters[n] and m.hp>0 and not Pokemon.isEgg(m) then
      rows[#rows+1]={slot=n,label=Pokemon.displayMonName(m).."   Lv."..m.level.."   "..m.hp.."/"..m.maxHp.." HP"}
    end
  end
  return rows
end
local function resume(s)
  local w=s.world
  -- A simultaneous final KO must finish without requesting an unused lead.
  local enemies=false
  for _,m in ipairs(s.foes) do if m.hp>0 then enemies=true;break end end
  if enemies and w.actors[1].hp<=0 then
    local choices=reserves(s)
    if #choices>0 then
      -- Keep the original party order and battle HP, including fainted
      -- members. In doubles the living ally is already on the field.
      local order,eligible={},{}
      for j in ipairs(s.party) do order[j]=j end
      for _,row in ipairs(choices) do eligible[row.slot]=true end
      s.choosingReplacement=true
      book.replacement(s)
      s.attack,s.dodge,s.pendingChannel,s.itemHold=nil,nil,nil,nil
      s.keys,s.edges,s.held={},{},{}
      s.game.input:reset()
      w.winner=nil
      require("src.ui.game3.party_menu").show(s.party,s.session.move_overlay,{
        session=s.session,battle=true,mode="battle_faint",activeSlot=s.index,battleOrder=order,
        validate=function(slot)
          if not eligible[slot] then return "That Pokemon can't battle!" end
        end,
        onSelect=function(slot)
          if s.closed or s.session~=s.game.session or not eligible[slot] then return end
          s.releaseSummary()
          s.choosingReplacement=nil
          s.game.input:reset()
          w.projectiles,w.effects,w.trails,w.beams,w.bursts,w.groundMarks={},{},{},{},{},{}
          s.animating=true
          replace(s,w.actors[1],slot)
          s.introText,s.introPrompt="Go, "..w.actors[1].label.."!",true
          s.accumulator=0
          Transfer.start(s,w.actors[1],s.ground.trainer,"send",function()
            s.animating=nil
            resume(s)
          end)
        end,
      })
      return
    end
  end
  for _,a in ipairs(w.actors) do
    if a.hp<=0 and (not a.withdrawn or a.recalled) then
      a.recalled=nil
      local nextSlot=available(s,a.team,0,1,a.id)
      if s.rocket and a.team==2 and Groups.living(s)>0 then nextSlot=nil end
      if nextSlot and a.team==2 and s.ground.rival then
        s.animating=true
        replace(s,a,nextSlot)
        local trainer=a.fieldTrainer or s.ground.rival
        local replacement=w.actors[a.id]
        s.introText=Entrance.owner(s,replacement).." sent out "..replacement.label.."!"
        s.introPrompt=true
        Transfer.start(s,replacement,trainer,"send",function()
          s.animating=nil
          resume(s)
        end)
        return
      elseif nextSlot then replace(s,a,nextSlot) else a.withdrawn=true end
    end
  end
  local alive={}
  for _,a in ipairs(w.actors) do if a.hp>0 then alive[a.team]=true end end
  if not alive[1] then return s.finish("lose") end
  if not alive[2] then return victory(s) end
  -- Retain player control when only the ally is left.
  if w.actors[1].hp<=0 and w.actors[3] and w.actors[3].team==1 and w.actors[3].hp>0 then
    local dead,ally=w.actors[1],w.actors[3]
    w.actors[1],w.actors[3]=ally,dead
    ally.id,dead.id,s.index,s.choice=1,3,ally.groupSlot,1
    s.slot=ally.groupSlot
    ally.brain,ally.aiAim,ally.tacticalControlled=nil,nil,false
    s.brains[3]=nil
    for _,actor in ipairs(w.actors) do
      if actor.team==2 then actor.lockTarget,actor.selectedTarget=1,1 end
    end
  end
  w.winner,s.lossRead,s.finishPlayed=nil,nil,nil
  for _,a in ipairs(w.actors) do
    if a.hp>0 and a.lockTarget and w.actors[a.lockTarget].hp<=0 then
      a.lockTarget=nil
      Sim.toggleLock(w,a)
    end
  end
end
local function teach(s,awards,before)
  for _,award in ipairs(awards) do
    if #award.result.levels>0 then
      s.leveled[award.partyIndex]=true
      local actor=s.fighters[award.partyIndex] or s.bench[award.partyIndex]
      if actor then
        actor.hp,actor.maxHP=award.mon.hp,award.mon.maxHp
        Damage.refreshWalkSpeed(s,actor)
        Stamina.refresh(actor,actor.battler.mon)
      end
      book.offer(s,award.mon,before[award.mon])
      local learns=require("src.core.game3.battle.learn_move").movesForLevels(award.mon,award.result.levels)
      for _,row in ipairs(learns) do
        if not Pokemon.knowsMove(award.mon,row.moveId) and not Pokemon.teachMove(award.mon,row.moveId) then
          s.learn[#s.learn+1]={mon=award.mon,id=row.moveId,name=Pokemon.moveName(row.moveId),slot=5}
        end
      end
    end
    s.total=s.total+award.result.gained
  end
end
-- The bridge pays out once. Reuse the cinematic clock for each fallen
-- opponent, including simultaneous KOs, before resuming the same world.
local function advance(s)
  local w=s.world
  local shots={}
  sync(s)
  for _,b in ipairs(w.actors) do
    if b.team==2 and b.hp<=0 and not b.rewarded then
      b.rewarded=true
      local shot={actor=b,rewards={}}
      shots[#shots+1]=shot
      local st={fieldRush=true,session=s.session,playerParty=s.party,player=w.actors[1].battler,wild=s.wild}
      if s.rocket then s.rocket.defeated=s.rocket.defeated+1 end
      b.battler.participants=b.credits or s.participants
      shot.award=function()
        if not s.exhibition then
          local before={}
          for _,m in ipairs(s.party) do before[m]=book.before(s.session,m) end
          local awards=Exp.awardFoe(st,b.battler,{trainer=not s.wild})
          for _,award in ipairs(awards) do
            local result=award.result
            if result.gained>0 then
              local text=Pokemon.displayMonName(award.mon).." gained "..result.gained.." EXP!"
              shot.rewards[#shot.rewards+1]={text=text}
              for _,level in ipairs(result.steps or {}) do
                if level.grewTo then
                  shot.rewards[#shot.rewards+1]={mon=award.mon,levelStep=level,
                    text=Pokemon.displayMonName(award.mon).." grew to Lv. "..level.grewTo.."!"}
                end
              end
            end
          end
          teach(s,awards,before)
        end
      end
      s.enemy=s.enemy+1
    end
  end
  if s.aiTeam then s.aiTeam.orderReplacement(w.actors[2]) end
  if not s.double then s.participants={[s.index]=true} end
  s.pending=nil
  local function showNext()
    local shot=table.remove(shots,1)
    if not shot then
      if #s.learn==0 then resume(s) end
      return
    end
    shot.award()
    Cinema.start(s,nil,shot.rewards)
    local c=s.cut
    c.actor,c.fallen=shot.actor,shot.actor.label
    c.owner=c.actor.fieldTrainer
    c.groupContinue=not s.wild
    -- Announce the next opponent before the throw. The cut holds focus
    -- through the send-out and reveal, then pans back to the player.
    local slot=s.trainerId and not s.rocket and available(s,2,0,1,c.actor.id)
    if slot then
      c.trainerName=Entrance.owner(s,c.actor)
      c.nextName=Pokemon.name(s.foes[slot].species)
      c.deploy=function()
        s.animating=c.owner and true or nil
        replace(s,shot.actor,slot)
        if c.owner then
          Transfer.start(s,w.actors[shot.actor.id],c.owner,"send",function()s.animating=nil end)
        end
      end
    end
    c.resume=function()
      shot.actor.withdrawn,shot.actor.recalled=true,true
      showNext()
    end
  end
  showNext()
end
local function notice(s,msg)
  s.notice,s.timer,s.noticeUntil=msg,1.5,s.age+1.5
end
local function balls(s)
  local list={}
  for _,row in ipairs(Bag.listPocket(s.session.bag,"POKE_BALLS")) do
    if row.qty>0 and Catch.isBall(row.id) then list[#list+1]=row end
  end
  return list
end
local function throw(s,id,chance,confirmed)
  local row=balls(s)[s.ballIndex]
  if id then row={id=id} end
  if s.towerGhost then return notice(s,"Cannot catch a ghost") end
  if not s.safari and Flow.outOfTrainerRange(s,s.world.actors[1]) then return notice(s,Flow.rangeMessage) end
  if not row then return notice(s,"No balls") end
  local Storage=require("src.core.game3.storage")
  local session,b=s.session,Groups.selected(s)
  if not b or b.hp<=0 or b.withdrawn then return end
  if #session.party>=6 and not Storage.findOpenSlot(Storage.ensure(session)) then
    return notice(s,"Storage full")
  end
  if row.id==1 and not confirmed then
    return Sound.capture.confirmMasterBall(s,function()throw(s,1,nil,true)end)
  end
  if not s.safari then sync(s) end
  local t={mon=b.battler.mon,species=b.battler.species,type1=b.battler.type1,type2=b.battler.type2,status=Conditions.fieldStatus(b)}
  local st={wild=true,session=session,turn=1+math.floor(s.world.time/5),terrain=s.terrain or "land"}
  if s.safari then
    st.safari,st.safariState=true,s.safari
    if not chance then
      if not Special.spend(s) then Special.react(s);return end
      if s.safari.pilot then return true end
      s.safari.ready=s.age+1
    end
  elseif not Bag.remove(session.bag,row.id,1) then return notice(s,"No balls") end
  s.ballIndex=1
  local caught,shakes
  if chance then caught,shakes=Special.pilot.roll(chance,Rng.Random)
  else caught,shakes=Catch.tryCatch(row.id,t,st,session,Rng.Random) end
  s.pages=Entrance.capture(s,b,caught,shakes)
  if not caught then
    Sound.capture.begin(s,false,shakes,b,row.id,chance)
  else
    Sound.capture.begin(s,true,shakes,t,row.id,chance)
  end
  s.ball.actor=b
end
local function captured(s)
  if not s.pack then return s.finish("catch") end
  local actor,music=s.ball.actor,s.ball.battleMusic
  actor.rewarded,actor.caught,actor.withdrawn=true,true,true
  actor.attack,actor.dodge,actor.hp=nil,nil,0
  actor.battler.mon.hp=0
  s.page,s.pages,s.ball,s.caught=nil,nil,nil,nil
  if not Groups.cycle(s) then
    if s.enemy>1 then return victory(s) end
    return s.finish("catch")
  end
  Sound.music.resume(s,music)
  s.resumeCapture(function()resume(s)end)
end
local function options(s)
  local rows=reserves(s)
  if s.wild then
    for j,b in ipairs(balls(s)) do
      if not s.towerGhost then rows[#rows+1]={ball=j,label=(b.name or tostring(b.id)).."  x"..b.qty} end
    end
    rows[#rows+1]={run=true,label="Run away"}
  end
  rows[#rows+1]={label="Resume fight"}
  return rows
end
local function consumeLag(s,budget)
  -- Impact.consume assumes the frame was prepaid. Here the simulation
  -- owns the age counter and charges only the substeps that actually run.
  local age=s.age
  local left=Impact.consume(s,budget)
  s.age=age
  return left
end
local function update(s,dt)
  if s.ground.region then s.ground.region:approach(s.ground,s.world) end
  local i=s.game.input
  local w=s.world
  local a,b=w.actors[1],w.actors[2]
  if s.evolving or s.choosingReplacement or s.itemPartyOpen or s.captureFlow then s.itemHold=nil;return end
  if s.transfer or s.cut or s.ball or w.winner or s.pending or s.tutorial or a.hp<=0 then
    s.itemHold=nil
    s.clock:set("selector",nil)
    s.clock:set("pause",nil)
  end
  if s.staticCamera and s.hitLag>0 and (s.pending or w.winner) then
    dt=consumeLag(s,dt)
    if dt<=0 then return end
  end
  if not s.menu then
    Shiny.update(s,dt)
    Flow.advanceBlastVisuals(s,dt)
  end
  -- Let particles and damage numbers expire during a cinematic. The
  -- combat clock, cooldowns and opponent decisions remain suspended.
  if s.transfer or s.cut or s.lossText then
    Vfx.update(s,dt)
    Impact.updateNumbers(s,dt)
  end
  if s.transfer then
    s.age=s.age+dt
    s.edges={}
    Transfer.update(s,dt)
    return
  end
  if s.cut then
    s.age=s.age+dt
    local edges=s.edges or {}
    s.edges={}
    if edges.dodge or edges.upItem or i:wasPressed("a") then
      if s.page then
        if s.page<#s.pages then
          s.page=s.page+1
          s.cut.owner=s.speakers[s.page] or s.cut.owner
        else
          s.cut,s.pages,s.page=nil,nil,nil
          s.afterSpeech()
        end
        return
      end
      Cinema.advance(s)
    end
    if s.cut and not s.transfer then Cinema.update(s,dt,s.finish,Transfer) end
    return
  end
  if Entrance.step(s,dt) then return end
  if s.learn[1] then
    local q=s.learn[1]
    if i:wasPressed("left") or i:wasPressed("up") then q.slot=(q.slot-2)%5+1 end
    if i:wasPressed("right") or i:wasPressed("down") then q.slot=q.slot%5+1 end
    if i:wasPressed("a") or i:wasPressed("b") then
      if q.slot<=4 and not i:wasPressed("b") then
        if q.key then book.assign(s.session,q)
        elseif not Pokemon.replaceMove(q.mon,q.slot,q.id) then return end
      end
      table.remove(s.learn,1)
      if #s.learn==0 then
        for j,m in ipairs(s.party) do
          local actor=s.fighters[j] or s.bench[j]
          if actor then book.refresh(s,actor,m) end
        end
        local after=s.afterLearn or resume
        s.afterLearn=nil
        after(s)
      end
    end
    return
  end
  if s.lesson then return Special.step(s,dt,throw) end
  if s.ball then
    s.age=s.age+dt
    Sound.capture.step(s)
    local e=s.edges or {}
    s.edges={}
    if s.page and Sound.capture.canConfirm(s) and (e.dodge or e.upItem or i:wasPressed("a")) then
      if s.page<#s.pages then s.page=s.page+1;return end
      if s.ball.caught then
        s.captureTransition=true
        s.toField(function()
          Sound.capture.post(s,captured)
          s.caught=s.captureFlow and s.captureFlow.result
        end)
      else
        s.page,s.pages,s.ball=nil,nil,nil
        if s.safari then Special.react(s) end
      end
    end
    return
  end
  if s.safari then
    if s.edges and s.edges.pause then
      s.clock:set("pause",not s.clock.rates.pause and 0 or nil)
      s.edges={}
      return
    end
    if s.clock.rates.pause then s.edges={};return end
    return Special.step(s,dt,throw)
  end
  if s.roamer and w.time>=8 and not w.winner and b.hp>0 and not b.attack and not b.dodge
      and b.hurt<=0 and b.sleep<=0 and not (b.statuses.freeze or b.statuses.stun or b.statuses.root)
      and Flow.canVoluntary(s,b,"escape") then
    sync(s);return s.finish("run")
  end
  if s.notice and not s.timer and s.noticeUntil and s.age>=s.noticeUntil then s.notice=nil end
  if s.timer then
    s.timer=s.timer-dt
    if s.timer<=0 then s.notice,s.timer=nil,nil end
  end
  if w.winner or s.pending then
    if a.hp<=0 and not s.finishPlayed and not s.staticCamera then
      Cinema.finishShot(s)
      return
    end
    if a.hp<=0 and not a.withdrawn then
      local edges=s.edges or {}
      s.edges={}
      s.age=s.age+dt
      if not s.lossText then
        s.lossText=a.label.." fainted!"
      elseif edges.dodge or edges.upItem or i:wasPressed("a") then
        s.lossText,s.lossRead=nil,true
        Transfer.start(s,a,s.ground.trainer,"recall",function()a.recalled=true end)
      end
      return
    end
    advance(s)
    return
  end
  if s.menu and s.edges and s.edges.pause then
    s.edges={}
    s.menu=nil
    return
  end
  if s.menu then
    if i:wasPressed("b") or i:wasPressed("start") then s.menu=nil;return end
    if i:wasPressed("right") or i:wasPressed("down") then s.cursor=s.cursor%#s.menu+1 end
    if i:wasPressed("left") or i:wasPressed("up") then s.cursor=(s.cursor-2)%#s.menu+1 end
    if i:wasPressed("a") then
      local row=s.menu[s.cursor]
      s.menu=nil
      if row.run then
        local ok,why=Flow.canVoluntary(s,a,"escape")
        if not ok then return notice(s,why) end
        sync(s);return s.finish("run")
      end
      if row.ball then
        if Flow.outOfTrainerRange(s,a) then return notice(s,Flow.rangeMessage) end
        s.ballIndex=row.ball
        return throw(s)
      end
      if row.slot then
        sync(s)
        local ok,why=Flow.canVoluntary(s,a,"switch")
        if not ok then return notice(s,why) end
        if w.time<s.switchReady then return notice(s,"Switch cooling down") end
        switch(s,row.slot)
        s.switchReady=w.time+3
      end
    end
    return
  end
  if i:wasPressed("start") then
    s.menu=options(s);s.cursor=1;s.itemHold=nil
    s.clock:set("selector",nil);s.clock:set("pause",nil)
    return
  end
  local request=Pad.read(s,i,dt)
  if request.paused then return end
  if request.run then
    local ok,why=Flow.canVoluntary(s,a,"escape")
    if not ok then return notice(s,why) end
    sync(s);return s.finish("run")
  end
  if s.towerGhost=="hidden" then
    s.age=s.age+dt
    Ghost.walk(s,request,dt,Sim)
    return
  end
  if request.party or request.item then
    if request.party then s.selectedSlot=available(s,1,s.selectedSlot,request.party) or s.index
    else Items.select(s,request.item) end
    if not s.clock.rates.pause then s.clock:set("selector",0) end
    return
  end
  if request.switch and s.selectedSlot~=s.index then
    if a.attack or a.dodge or a.hurt>0 or a.sleep>0 or a.dodgeRecovery>0 then return notice(s,"Finish this action first.") end
    local ok,why=Flow.canVoluntary(s,a,"switch")
    if not ok then return notice(s,why) end
    if w.time<s.switchReady then return notice(s,"Switch cooling down") end
    sync(s);switch(s,s.selectedSlot);s.switchReady=w.time+3
    return
  end
  if request.use then
    if Flow.outOfTrainerRange(s,a) then return notice(s,Flow.rangeMessage) end
    Items.use(s,throw,notice)
    if s.outcome=="run" then sync(s);return s.finish("run") end
    return
  end
  local rocket=s.rocket
  if rocket and w.time>=rocket.nextCall and Groups.living(s)<Rockets.limit and rocket:reserve() and rocket:losing() then
    local plan=rocket:prepare()
    if plan then
      local actor=plan.actor
      actor.battler.side,actor.battler.partyIndex="enemy",plan.slot
      actor.credits={[s.index]=true}
      rocket:deploy(plan,Transfer)
      actor.brain=s.brains[actor.id]
      Sim.toggleLock(w,actor)
      return
    end
    rocket.nextCall=w.time+1
  end
  if s.hitLag>0 then
    dt=consumeLag(s,dt)
    if dt<=0 then return end
  end
  s.accumulator=s.accumulator+math.min(dt,.1)
  local tick=1/120
  while s.accumulator>=tick and not w.winner and not s.pending and s.hitLag<=0 do
    s.accumulator=s.accumulator-tick
    s.age=s.age+tick
    local asleep={}
    for j,f in ipairs(w.actors) do
      asleep[j]=f.sleep>0
      local rate=f.tuning and f.tuning.stamina or 1
      if f.hp>0 then Stamina.recover(f,tick,false,rate) end
    end
    for _,rest in pairs(s.bench) do
      Stamina.recover(rest,tick,true)
      for key,t in pairs(rest.cooldowns) do rest.cooldowns[key]=math.max(0,t-tick) end
      rest.dodgeCooldown=math.max(0,rest.dodgeCooldown-tick)
    end
    if s.aiItems then
      s.aiItems.step()
      -- A revive can reorder the bench ahead of the current enemy.
      if not s.group and s.enemySlot then
        w.actors[2].groupSlot=s.enemySlot
        w.actors[2].battler.partyIndex=s.enemySlot
      end
    end
    local inputs={request}
    for j=2,#w.actors do inputs[j]=AI.input(s,w.actors[j]) end
    inputs=Surface.steerAI(s,inputs)
    if s.aiTeam and s.aiTeam.apply(inputs) then break end
    Sim.step(w,tick,inputs)
    Cinema.follow(s,tick)
    s.audio:sync()
    Vfx.update(s,tick)
    if not w.winner then Rock.step(w,Sim) end
    Impact.updateNumbers(s,tick)
    request.dodge=false
    for j,f in ipairs(w.actors)do
      if f.hp<=0 and not f.withdrawn then s.pending=true end
      Conditions.sync(f)
      if asleep[j] and f.sleep==0 and f.hp>0 then f.wokeAt=s.age end
    end
    if s.hitLag>0 and not (w.winner or s.pending) then
      s.accumulator=consumeLag(s,s.accumulator)
    end
    if (w.winner or s.pending) and not s.staticCamera then
      s.accumulator=0
      if a.hp<=0 then Cinema.finishShot(s) else advance(s) end
      break
    end
  end
end
local function prepare(g,o,method,opts)
  require("src.core.game3.battle.moves").loadRomPack(o.cache)
  local s={game=g,learnChoice=book.choice,method=method,kits={},identities={},encounter=o,session=o.session,gbaCanvas=true,party=o.playerParty,foes={},enemy=1,
    npcId=opts.npcId,npcIdB=opts.npcIdB,foeHalf=o.foeHalf,trainerIdB=o.trainerIdB,exhibition=o.trainerTower,
    wild=o.wild,trainerId=o.trainerId,clock=Clock.new(),blackout=0,accumulator=0,age=0,hitLag=0,healthNumbers={},intro=0,
    runTime=0,switchReady=0,ax=1,ay=0,keyboard=true,double=o.double,trainerPic=o.trainerPicId,
    special=o.wildScripted or o.legendary or o.earlyRival or o.firstBattle,leveled={},learn={},total=0,ballIndex=1,participants={}}
  local preferences=settings(o.session)
  s.staticCamera,s.holdToUse=preferences.staticCamera,preferences.holdToUse
  for i,m in ipairs(s.party) do
    if not Pokemon.isEgg(m) and m.hp>0 then
      if not next(book.slots(o.session,m)) then return end
      s.index=s.index or i
    end
  end
  if not s.index then return end
  s.participants[s.index]=true
  s.terrain=o.terrain
  s.roamer=o.roamer
  s.legendary=o.legendary
  s.towerGhost=Ghost.classify(o.session,o)
  if o.foe.ghost and not s.towerGhost then return end
  if s.towerGhost then
    s.ghostOpacity=1
    s.special=true
  end
  local policy=not o.wild and require("src.core.game3.battle.profile").get(o.session).trainerParty
  local rows=o.foe.party or {o.foe}
  if s.towerGhost=="hidden" then rows={{species=92,level=1,personality=0,item=0}} end
  if method=="step" and o.wild and not (s.special or o.safari or o.roamer or o.tutorial or o.double) then
    rows=Groups.rows(g,o,s.party[s.index])
    s.pack=#rows>1
  elseif not o.wild then
    rows=AI.roster(s,o,rows)
  end
  for slot,row in ipairs(rows) do
    local m=foe(row,nil,policy,o.wild)
    if o.wild then m.otId=o.session.trainerId or o.session.id;m.otSecretId=Catch.playerSecretId(o.session) end
    if s.trainerId then
      local owner=s.foeHalf and slot>s.foeHalf and s.trainerIdB or s.trainerId
      m.fieldTrainerSlot=slot
      s.identities[m]=Passive.resolve({species=m.species,otId=owner,personality=row.personality or slot,
        kantoPassiveSpecies=m.species,kantoPassiveId=row.kantoPassiveId})
    end
    Exp.syncExpToLevel(m)
    s.kits[m]=AI.moves(s,m,slot) or moves(m)
    if #s.kits[m]==0 then return end
    s.foes[#s.foes+1]=m
  end
  if not s.foes[1] or not build(s) then return end
  if not Special.prepare(s,o) then return end
  s.writeRoamer=function(row)
    local actor=s.world.actors[2]
    row.hp,row.status=actor.hp,Conditions.fieldStatus(actor)
    row.sleep=row.status=="SLP" and math.max(1,math.ceil(actor.sleep)) or 0
  end
  if s.ground.rival and not s.double and not s.exhibition and Rockets.eligible(s) then
    Rockets.attach(s,bind)
    s.world.actors[2].credits={[s.index]=true}
  end
  s.switchEnemy=function(mon,arrived)
    local w,trainer=s.world,s.ground.rival
    if not trainer or s.transfer then return false end
    local actor=w.actors[2]
    local slot=actor.groupSlot
    for j=slot+1,#s.foes do
      if s.foes[j]==mon and mon.hp>0 then
        sync(s)
        s.enemyPassReady=w.time+7
        s.animating=true
        Transfer.start(s,actor,trainer,"recall",function()
          s.foes[slot],s.foes[j]=mon,s.foes[slot]
          replace(s,actor,slot)
          if arrived then arrived(w.actors[2]) end
          Transfer.start(s,w.actors[2],trainer,"send",function()s.animating=nil end)
        end)
        return true
      end
    end
    return false
  end
  Evolution(s)
  AI.init(s,o,s.switchEnemy)
  module("combat_feed")(s)
  s.audio=Sound.new(s)
  s.shinyAppearance=Shiny
  for _,a in ipairs(s.world.actors) do
    if not s.lesson and not (s.safari and a.team==1) and not (s.ground.rival and a.team==2) then Shiny.start(s,a,1) end
  end
  s.drawHud,s.event=UI.hud,Pad.event
  s.close=function(self)
    Cinema.closeStats(self)
    if self.releaseSummary then self.releaseSummary() end
    if self.releaseEvolution then self.releaseEvolution() end
    if self.captureFlow then
      if self.caught and self.caught.pending then Catch.givePending(self.session,self.caught) end
      Sound.capture.cancel(self)
    end
    Sound.music.release(self)
    Arena.close(self)
  end
  s.replace=function(actor,slot)sync(s);replace(s,actor,slot)end
  s.attach=Arena.attach
  s.toField=function(done,result)
    s.edges={}
    Exit.returnToField(s,function()
      s.cut=nil
      done()
    end)
    if result then s.cut={phase="toField",time=0,result=result,returnDuration=s.returnPan.duration} end
  end
  s.resumeCapture=function(done)
    s.edges={}
    Exit.resumeCapture(s,done)
  end
  s.update=function(self,dt)
    if self.returnPan then
      if self.cut then self.cut.time=self.cut.time+dt end
      Exit.stepReturn(self,dt)
      if not self.closed and not self.evolving then UI.update(self,dt) end
      return
    end
    if not self.started then
      self.started=true
      Entrance.start(self)
      if self.ground.rival then
        local w=self.world
        local other=w.actors[self.soloPairs and 3 or 4]
        local function second()
          if other then Transfer.start(self,other,other.fieldTrainer,"send",function()self.intro=0 end) else self.intro=0 end
        end
        if other then other.withdrawn=true end
        self.intro=1.15
        Transfer.start(self,w.actors[2],w.actors[2].fieldTrainer,"send",second,self.ground.retreatDuration or .82)
      end
    end
    dt=self.clock:step(dt)
    update(self,dt)
    if mod.exports.active==self and not self.evolving then
      self.swapRemaining=math.max(0,self.switchReady-self.world.time)
      self.clock:set("menu",self.menu and 0 or nil)
      self.audio:update(dt)
      UI.update(self,self.menu and 0 or dt)
    end
  end
  return s
end
return {prepare=prepare,book=book,park=function()
  return module("park",mod,module,lib,K,Water,UI,Sound,foe)
end}

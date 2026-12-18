local mod,load=...
local function module(name,...)return load(name..".lua",...)end
local K=module("kernel")
local Sim=K.sim
local lib=module("library")
for _,name in ipairs(lib.parts) do
  for group,rows in pairs(load(name)) do for key,v in pairs(rows) do lib[group][key]=v end end
end
for id,t in pairs(lib.rescueScales or {}) do K["data.species_scales"][tonumber(id)]=t end
local Pokemon=require("src.core.game3.pokemon")
local Arena=module("arena")
local Region=module("battle_region")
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
local Damage=module("damage",native,Stats,K.behaviors)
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
local Passive=module("type_passives")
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
local Rules={arena=Arena,items=Items,ground=Ground,fields=module("ground_zones")(K,Channel,Terrain),
  water=Water,rock=Rock,impact=Impact,vines=module("vines")(K),electric=module("electric")(K),
  zones=Zones,setup=Setup,tricks=Tricks,finisher=Finisher,emitters=emitters,flames=flames,stats=Stats,
  status=Status,shots=Shots,flow=Flow,complex=module("complex_moves")(K,Finisher,Loadout,native),
  vermilion=module("vermilion_moves")(K),finale=module("surge_finale")(K,Flow,Impact),
  momentum=module("momentum_moves")(K),celadon=module("celadon_moves")(K,Loadout,Status.damaging),
  erika=module("erika_moves")(K),scope=module("scope_moves")(K),held=module("held_items"),
  roster=module("roster_moves")(K,Stats)}
Rules.electric.Moves=module("electric_moves",K,Rules.electric.stroke,lib.moves)
local Vfx=module("vfx_feedback")(K,lib,module("vfx"),Ground,flames,water,Rules.electric.Moves)
local AI=module("opponent",module,K,Ground,Loadout,Stamina,Items)
local UI=module("draw",mod,module,K,lib,Loadout,Rules)
local Ghost=module("tower_ghost")
local Sound=module("sound",module,K)
local Clock=module("battle_clock")
local Pad=module("controls")(Sim)
local ids={}
for key,r in pairs(lib.moves) do
  local ok,id=pcall(native,r)
  if ok then ids[tonumber(key:match("^(%d+):"))*1000+id]=key end
end
local function moves(m)
  local keys={}
  for _,id in ipairs(m.moves or {}) do
    local key=ids[Pokemon.national(m.species)*1000+id]
    if key then keys[#keys+1]=key end
  end
  return keys
end
local function identity(m)
  local ot=m.otId or 0
  local secret=ot>=65536 and math.floor(ot/65536) or m.otSecretId or 0
  return table.concat({ot%65536,secret%65536,m.personality or 0,m.species},"/")
end
local function passive(session,m)
  local key=identity(m)
  local data=session.modData and session.modData.field_rush
  local copy={species=m.species,personality=m.personality,otId=m.otId,otSecretId=m.otSecretId,
    kantoPassiveSpecies=m.species,kantoPassiveId=data and data.passives and data.passives[key]}
  return Passive.resolve(copy),key
end
-- The engine saves this extension table. No extra fields on party or PC records.
mod.exports.passiveFor=function(m)
  local ability=passive(mod.game.session,m)
  return ability and ability.id
end
mod.exports.setPassive=function(m,id)
  local session=mod.game.session
  if not session or not m.personality or mod.exports.active then return false end
  local allowed=false
  for _,v in ipairs(Passive.pool(m.species) or {}) do if v.id==id then allowed=true end end
  if not allowed then return false end
  session.modData=session.modData or {}
  local data=session.modData.field_rush or {passives={}}
  session.modData.field_rush=data
  data.passives[identity(m)]=id
  return true
end
local function bind(s,a,m)
  local p=assert(passive(s.session,m),"no passive")
  Sim.setSpecies(s.world,a,Pokemon.national(m.species))
  a.moves=moves(m)
  a.stamina=100
  if a.team==1 then a.fieldBadges=s.fieldBadges end
  Damage.bind(a,m)
  -- Zero means no native ability. nil would make Damage.calc fall back to
  -- battler.mon.ability and stack the stock ability on top of the passive.
  a.battler.ability=0
  a.battler.customPassive,a.passiveName=p.id,p.name
  a.negativeDurationScale=p.id=="shed_skin" and .7 or nil
  a.controlLossScale=p.id=="majestic" and .75 or nil
  Damage.refreshWalkSpeed(s,a)
  Conditions.bind(a,m)
  a.label=Pokemon.name(m.species)
  Rules.vermilion.enter(s.world,a)
  a.onMoveStaminaSpent=function(actor,amount)
    if s.world.moveStaminaSpent then s.world.moveStaminaSpent(actor,amount) end
  end
  a.hasWallShelter=function(actor)return s.world.wallShelter and s.world.wallShelter(actor) end
  a.onFieldStatChange=function(actor)if s.world.checkHeldItems then s.world.checkHeldItems(actor) end end
end
local function available(s,team,from,delta)
  local list=team==1 and s.party or s.foes
  for offset=1,#list do
    local slot=(from-1+offset*delta)%#list+1
    local m=list[slot]
    local free=m.hp>0 and not Pokemon.isEgg(m)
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
      actor.stamina,actor.staminaDelay=last.stamina,last.staminaDelay
      actor.dodgeCooldown,actor.cooldowns=last.dodgeCooldown,last.cooldowns
      s.bench[slot]=nil
    end
    if Rules.held.item(actor)==Rules.held.ids.AMULET_COIN then s.amulet=true end
    s.fighters[slot]=actor
    s.participants[slot]=true
    if actor.id==1 then s.index=slot;s.choice=1 end
  elseif not s.towerGhost then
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
  if s.double then
    local extra=Sim.new(lib)
    for j=1,2 do
      extra.actors[j].id=j+2
      w.actors[j+2]=extra.actors[j]
    end
  end
  for j,a in ipairs(w.actors) do
    a.team=j%2==1 and 1 or 2
    local slot=j==1 and s.index or j==2 and 1 or available(s,a.team,0,1)
    if not slot then return false end
    enter(s,a,slot)
  end
  if not Arena.build(s,Sim,Region) then return false end
  for _,a in ipairs(w.actors) do Sim.toggleLock(w,a) end
  s.selectedSlot=available(s,1,s.index,1) or s.index
  s.team,s.partyRoster,s.opponents=s.party,s.party,s.foes
  s.group=s.double
  s.teamSlots={}
  for j=1,#s.party do s.teamSlots[j]=j end
  Items.select(s,0)
  Rock.bind(w,Sim)
  w.contactDamage,w.residualDamage,w.scaleDamage=Damage.contact,Damage.residual,Balance.damage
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
      local slot=available(s,a.team,a.groupSlot,1)
      return (a.team==1 and s.party or s.foes)[slot]
    end})
  Rules.momentum.attach(s)
  Rules.erika.attach(s)
  Rules.celadon.attach(s)
  Rules.scope.attach(s)
  Rules.vermilion.attach(s)
  Rules.finale.attach(s,function(state,actor,arrived)
    local slot=available(state,actor.team,actor.groupSlot,1)
    if slot then state.replace(actor,slot);if arrived then arrived()end;return true end
  end)
  Shots.attach(s)
  Rules.fields.attach(s)
  Water.attach(s,Ground)
  Water.Ledges.attach(s)
  w.onNoEffect=function(_,a)Impact.noEffect(s,a)end
  w.onAccuracyMiss=function(_,a)Impact.missed(s,a)end
  w.onDamageHit=function(target,attack,damage,r,armored)
    local t=Sim.config(r)
    Impact.hit(s,target,attack,damage,t.damage or 0,t.channel,armored)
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
    return Moon.pay(actor,key,cost,t and t.channel,lib,w.passiveCostScale(actor,key))
  end
  w.cost=function(a,key)return Moon.cost(a,key,base(key),lib)*w.passiveCostScale(a,key) end
  w.actionCost=function(actor,key,cost)
    return Moon.cost(actor,key,cost,lib)*w.passiveCostScale(actor,key)
  end
  s.choice,s.delay=1,.5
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
  if not s.wild then Prize.awardTrainerWin(s.session,s.trainerId,{double=s.double,moneyMultiplier=s.amulet and 2 or 1}) end
  local pending=require("src.core.game3.evolution").pending(s.party,s.leveled,s.session)
  local function nextEvolution()
    local entry=table.remove(pending,1)
    if not entry then return s.finish("win") end
    s.evolving=true
    require("src.ui.game3.evolution_scene").start(entry.mon,entry.toSpecies,
      {session=s.session,canStop=true,isBattle=false,onDone=nextEvolution})
  end
  nextEvolution()
end
local function replace(s,old,slot)
  local w=s.world
  local fresh=Sim.new(lib).actors[old.team]
  fresh.id,fresh.team,fresh.x,fresh.y=old.id,old.team,old.x,old.y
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
    if old.hp>0 then s.bench[old.groupSlot]=old end
  end
  w.actors[old.id]=fresh
  enter(s,fresh,slot)
  if s.aiItems then s.aiItems.bind(fresh) end
  s.audio:cry(fresh,"entry")
  w.winner=nil
  Sim.toggleLock(w,fresh)
  s.selectedSlot=available(s,1,s.index,1) or s.index
end
local function resume(s)
  local w=s.world
  for _,a in ipairs(w.actors) do
    if a.hp<=0 and not a.withdrawn then
      local nextSlot=available(s,a.team,0,1)
      if nextSlot then replace(s,a,nextSlot) else a.withdrawn=true end
    end
  end
  local alive={}
  for _,a in ipairs(w.actors) do if a.hp>0 then alive[a.team]=true end end
  if not alive[1] then return s.finish("lose") end
  if not alive[2] then return victory(s) end
  -- Retain player control when only the ally is left.
  if w.actors[1].hp<=0 and w.actors[3] and w.actors[3].hp>0 then
    local dead,ally=w.actors[1],w.actors[3]
    w.actors[1],w.actors[3]=ally,dead
    ally.id,dead.id,s.index,s.choice=1,3,ally.groupSlot,1
  end
  w.winner=nil
  for _,a in ipairs(w.actors) do
    if a.hp>0 and a.lockTarget and w.actors[a.lockTarget].hp<=0 then
      a.lockTarget=nil
      Sim.toggleLock(w,a)
    end
  end
end
local function teach(s,awards)
  for _,award in ipairs(awards) do
    if #award.result.levels>0 then
      s.leveled[award.partyIndex]=true
      local actor=s.fighters[award.partyIndex]
      if actor then
        actor.hp,actor.maxHP=award.mon.hp,award.mon.maxHp
        Damage.refreshWalkSpeed(s,actor)
      end
      local learns=require("src.core.game3.battle.learn_move").movesForLevels(award.mon,award.result.levels)
      for _,row in ipairs(learns) do
        if not Pokemon.teachMove(award.mon,row.moveId) then
          s.learn[#s.learn+1]={mon=award.mon,id=row.moveId,name=Pokemon.moveName(row.moveId),slot=5}
        end
      end
    end
    s.total=s.total+award.result.gained
  end
end
local function advance(s)
  local w=s.world
  sync(s)
  for _,b in ipairs(w.actors) do
    if b.team==2 and b.hp<=0 and not b.rewarded then
      b.rewarded=true
      local st={session=s.session,playerParty=s.party,player=w.actors[1].battler,wild=s.wild}
      b.battler.participants=s.participants
      teach(s,Exp.awardFoe(st,b.battler,{trainer=not s.wild}))
      s.enemy=s.enemy+1
    end
  end
  if not s.double then s.participants={[s.index]=true} end
  s.pending=nil
  if #s.learn==0 then resume(s) end
end
local function notice(s,msg)
  s.notice,s.timer=msg,1.25
end
local function balls(s)
  local list={}
  for _,row in ipairs(Bag.listPocket(s.session.bag,"POKE_BALLS")) do
    if row.qty>0 and Catch.isBall(row.id) then list[#list+1]=row end
  end
  return list
end
local function throw(s,id)
  local row=balls(s)[s.ballIndex]
  if id then row={id=id} end
  if s.towerGhost then return notice(s,"Cannot catch a ghost") end
  if Flow.outOfTrainerRange(s,s.world.actors[1]) then return notice(s,Flow.rangeMessage) end
  if not row then return notice(s,"No balls") end
  local Storage=require("src.core.game3.storage")
  local session,b=s.session,s.world.actors[2]
  if #session.party>=6 and not Storage.findOpenSlot(Storage.ensure(session)) then
    return notice(s,"Storage full")
  end
  sync(s)
  local t={mon=b.battler.mon,species=b.battler.species,type1=b.battler.type1,type2=b.battler.type2,status=Conditions.fieldStatus(b)}
  local st={wild=true,session=session,turn=1+math.floor(s.world.time/5),terrain=s.terrain or "land"}
  if not Bag.remove(session.bag,row.id,1) then return notice(s,"No balls") end
  s.ballIndex=1
  local caught,shakes=Catch.tryCatch(row.id,t,st,session,Rng.Random)
  if not caught then
    Sound.capture.begin(s,false,shakes,b,row.id)
    return
  end
  t.mon.status=t.status
  local result=Catch.storeCaught(session,t,row.id)
  if not result.success then Bag.add(session.bag,row.id,1);return notice(s,"Storage full") end
  s.caught=result
  Sound.capture.begin(s,true,shakes,b,row.id)
end
local function options(s)
  local rows={}
  for n,m in ipairs(s.party) do
    if s.towerGhost~="hidden" and not s.fighters[n] and m.hp>0 and not Pokemon.isEgg(m) then
      rows[#rows+1]={slot=n,label="Switch: "..Pokemon.name(m.species).."  "..m.hp.." HP"}
    end
  end
  if s.wild then
    for j,b in ipairs(balls(s)) do
      if not s.towerGhost then rows[#rows+1]={ball=j,label=(b.name or tostring(b.id)).."  x"..b.qty} end
    end
    rows[#rows+1]={run=true,label="Run away"}
  end
  rows[#rows+1]={label="Resume fight"}
  return rows
end
local function update(s,dt)
  local i=s.game.input
  local w=s.world
  local a,b=w.actors[1],w.actors[2]
  if s.evolving or s.itemPartyOpen then return end
  if s.learn[1] then
    local q=s.learn[1]
    if i:wasPressed("left") then q.slot=(q.slot-2)%5+1 end
    if i:wasPressed("right") then q.slot=q.slot%5+1 end
    if i:wasPressed("a") or i:wasPressed("b") then
      if q.slot<=4 and not i:wasPressed("b") and not Pokemon.replaceMove(q.mon,q.slot,q.id) then return end
      table.remove(s.learn,1)
      if #s.learn==0 then resume(s) end
    end
    return
  end
  if s.ball then
    s.age=s.age+dt
    Sound.capture.step(s)
    if s.page then
      s.page,s.ball=nil,nil
      if s.caught then
        s.pause=.8
        notice(s,"Caught! "..s.caught.location)
      else
        notice(s,"It broke free!")
      end
    end
    return
  end
  if s.caught then
    s.pause=s.pause-dt
    if s.pause<=0 then s.finish("catch") end
    return
  end
  if s.unveiling then
    s.age=s.age+dt
    s.ghostOpacity=math.max(0,s.ghostOpacity-dt/.75)
    if s.ghostOpacity==0 then
      s.ghostOpacity,s.unveiling=nil,nil
      require("src.core.game3.battle.state").markOpponentSeen(s,b.battler)
      s.audio:cry(b,"encounter")
      notice(s,"The ghost was Marowak!")
    end
    return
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
    s.pause=(s.pause or .55)-dt
    if s.pause<=0 then s.pause=nil;advance(s) end
    return
  end
  if s.edges and s.edges.pause then
    s.edges={}
    if s.menu then s.menu=nil else s.menu=options(s);s.cursor=1 end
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
      if row.ball then s.ballIndex=row.ball;return throw(s) end
      if row.slot then
        sync(s)
        local ok,why=Flow.canVoluntary(s,a,"switch")
        if not ok then return notice(s,why) end
        if w.time<s.switchReady then return notice(s,"Switch cooling down") end
        replace(s,a,row.slot)
        s.switchReady=w.time+3
      end
    end
    return
  end
  if i:wasPressed("start") then s.menu=options(s);s.cursor=1;return end
  local request=Pad.read(s,i,dt)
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
  if request.party then s.selectedSlot=available(s,1,s.selectedSlot,request.party) or s.index end
  if request.switch and s.selectedSlot~=s.index then
    local ok,why=Flow.canVoluntary(s,a,"switch")
    if not ok then return notice(s,why) end
    if w.time<s.switchReady then return notice(s,"Switch cooling down") end
    sync(s);replace(s,a,s.selectedSlot);s.switchReady=w.time+3
    return
  end
  if request.item then Items.select(s,request.item) end
  if request.use then
    if Flow.outOfTrainerRange(s,a) then return notice(s,Flow.rangeMessage) end
    Items.use(s,throw,notice)
    if s.outcome=="run" then sync(s);return s.finish("run") end
    return
  end
  if s.hitLag>0 then s.hitLag=math.max(0,s.hitLag-dt)
    if s.hitFeedback then s.hitFeedback.age=s.hitFeedback.age+dt end
    return
  end
  s.accumulator=s.accumulator+math.min(dt,.1)
  local tick=1/120
  while s.accumulator>=tick and not w.winner and not s.pending and s.hitLag<=0 do
    s.accumulator=s.accumulator-tick
    s.age=s.age+tick
    local inputs={request}
    for j=2,#w.actors do inputs[j]=w.time>s.delay and AI.input(s,w.actors[j]) or {} end
    if s.aiItems then s.aiItems.step() end
    local hp={}
    for j,f in ipairs(w.actors)do hp[j]=f.hp end
    Sim.step(w,tick,Surface.steerAI(s,inputs))
    Vfx.update(s,tick)
    Rock.step(w,Sim)
    Impact.updateNumbers(s,tick)
    request.dodge=false
    for j,f in ipairs(w.actors)do
      if hp[j]~=f.hp then Impact.healthChange(s,f,f.hp-hp[j],f.impact) end
      if f.hp<=0 and not f.withdrawn then s.pending=true end
      local rate=f.team==2 and s.leaderTuning and s.leaderTuning.stamina or 1
      Stamina.recover(f,tick,14*rate*(f.statuses.numb and .5 or 1))
    end
    for _,rest in pairs(s.bench) do
      Stamina.recover(rest,tick,rest.statuses.numb and 4 or 8)
      for key,t in pairs(rest.cooldowns) do rest.cooldowns[key]=math.max(0,t-tick) end
      rest.dodgeCooldown=math.max(0,rest.dodgeCooldown-tick)
    end
  end
end
local function prepare(g,o)
  require("src.core.game3.battle.moves").loadRomPack(o.cache)
  local s={game=g,session=o.session,gbaCanvas=true,party=o.playerParty,foes={},enemy=1,
    wild=o.wild,trainerId=o.trainerId,clock=Clock.new(),accumulator=0,age=0,hitLag=0,healthNumbers={},intro=0,
    runTime=0,switchReady=0,ax=1,ay=0,keyboard=true,double=o.double,trainerPic=o.trainerPicId,
    special=o.wildScripted or o.legendary or o.earlyRival or o.firstBattle,leveled={},learn={},total=0,ballIndex=1,participants={}}
  for i,m in ipairs(s.party) do
    if not Pokemon.isEgg(m) and m.hp>0 then
      if #moves(m)==0 then return end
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
    s.unveiling=s.towerGhost=="mother"
    s.special=true
  end
  local policy=not o.wild and require("src.core.game3.battle.profile").get(o.session).trainerParty
  local rows=o.foe.party or {o.foe}
  if s.towerGhost=="hidden" then rows={{species=92,level=1,personality=0,item=0}} end
  for _,row in ipairs(rows) do
    local m=foe(row,nil,policy,o.wild)
    if o.wild then m.otId=o.session.trainerId or o.session.id;m.otSecretId=Catch.playerSecretId(o.session) end
    Exp.syncExpToLevel(m)
    if #moves(m)==0 then return end
    s.foes[#s.foes+1]=m
  end
  if not s.foes[1] or not build(s) then return end
  s.writeRoamer=function(row)
    local actor=s.world.actors[2]
    row.hp,row.status=actor.hp,Conditions.fieldStatus(actor)
    row.sleep=row.status=="SLP" and math.max(1,math.ceil(actor.sleep)) or 0
  end
  AI.init(s,o)
  s.audio=Sound.new(s)
  s.draw,s.drawHud,s.close,s.event=UI.draw,UI.hud,Arena.close,Pad.event
  s.replace=function(actor,slot)sync(s);replace(s,actor,slot)end
  s.update=function(self,dt)
    if not self.started then
      self.started=true
      if not self.towerGhost then self.audio:cry(self.world.actors[2],"encounter") end
    end
    update(self,dt)
    if mod.exports.active==self and not self.evolving then
      self.clock.rate=self.menu and 0 or 1
      self.audio:update(dt)
      UI.update(self,self.menu and 0 or dt)
    end
  end
  return s
end
return {prepare=prepare}

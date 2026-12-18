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
local Player=require("src.core.game3.player")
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
local Surface=module("surfaces")(K,{nativeWater=function(g,x,y)return g.sample(x,y,Collision.isWater)end},
  {sample=function(s,p)return {kind=s.ground.sample(p.x,p.y,Collision.isGrass) and "grass" or "stone"}end})
local Clash=module("clashes")(K,native,Surface)
local Passive=module("type_passives")
local families={}
for _,name in ipairs({"fire_flying","grass_poison","ground_rock","ice_psychic","bug_ghost","dragon_dark","steel"}) do
  families[#families+1]=module(name.."_passives")
end
local emitters=module("emitters")
local flames=module("flames",module("flame_sources",K,emitters))
local water=module("water_moves",K,emitters)
local draw=module("draw",mod,K,lib,emitters,flames,water)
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
end
local function build(s)
  local w=Sim.new(lib)
  s.world=w
  w.w,w.h,w.walls=240,160,{}
  local a,b=w.actors[1],w.actors[2]
  bind(s,a,s.party[s.index])
  bind(s,b,s.foes[s.enemy])
  local function sample(x,y,f)
    return f(Player.cellX+math.floor((x-112)/16),Player.cellY+math.floor((y-72)/16))
  end
  s.ground={sample=sample}
  for y=-8,152,16 do for x=0,224,16 do
    if not sample(x+8,y+8,Collision.isWalkable) then
      w.walls[#w.walls+1]={x=x,y=y,w=16,h=16}
    end
  end end
  w.walls[#w.walls+1]={x=0,y=0,w=240,h=32}
  w.walls[#w.walls+1]={x=0,y=136,w=240,h=24}
  -- Keep the trainer out of the spawn points. Attacks can pass in front.
  local function place(actor,goal)
    local best=math.huge
    for y=48,128,4 do for x=12,228,4 do
      local d=(x-goal)^2+(y-108)^2
      if (x-120)^2+(y-80)^2>20^2 and d<best and (actor==a or (x-a.x)^2+(y-a.y)^2>35^2) and not Sim.wallTime(w,x,y,0,0,actor.r) then
        actor.x,actor.y,best=x,y,d
      end
    end end
    return best<math.huge
  end
  if not place(a,84) or not place(b,156) then return false end
  Sim.toggleLock(w,a)
  Sim.toggleLock(w,b)
  w.contactDamage,w.residualDamage,w.scaleDamage=Damage.contact,Damage.residual,Balance.damage
  w.emission=emitters.capture
  s.flameFields=nil
  s.fighters=w.actors
  s.held={}
  w.stepChannel=function(actor,cast,recipe)
    if Sim.config(recipe).revision=="hydro" then Revision.hydro(s,actor,cast,recipe)
    else Channel.step(s,actor,cast,recipe) end
  end
  Revision.attach(s)
  Early.attach(s)
  Setup.attach(s)
  Tactics.attach(s)
  Zones.attach(s)
  Tricks.attach(s)
  Finisher.attach(s)
  Moon.attach(s)
  Stats.attach(s)
  Status.attach(s)
  Shots.attach(s)
  Surface.attach(s)
  Clash.attach(s)
  w.focusedOpponent=function(a)return Sim.target(w,a)end
  Passive.attach(s,K,families[1],families[2],families[3],families[4],families[5],families[6],families[7],Status.damaging)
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
  require("src.core.game3.battle.state").markOpponentSeen(s,b.battler)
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
  if not s.wild then Prize.awardTrainerWin(s.session,s.trainerId,{}) end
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
local function resume(s)
  if not s.foes[s.enemy] then return victory(s) end
  s.participants[s.index]=true
  assert(build(s),"no room for replacement")
end
local function teach(s,awards)
  for _,award in ipairs(awards) do
    if #award.result.levels>0 then
      s.leveled[award.partyIndex]=true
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
  local a,b=w.actors[1],w.actors[2]
  if b.hp<=0 then
    local st={session=s.session,playerParty=s.party,player=a.battler,wild=s.wild}
    st.player.partyIndex=s.index
    b.battler.participants=s.participants
    teach(s,Exp.awardFoe(st,b.battler,{trainer=not s.wild}))
    s.enemy=s.enemy+1
    s.participants={}
  end
  if a.hp<=0 then
    s.index=nil
    for i,m in ipairs(s.party) do if m.hp>0 and not Pokemon.isEgg(m) then s.index=i;break end end
    if not s.index then return s.finish("lose") end
  end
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
local function throw(s)
  local row=balls(s)[s.ballIndex]
  if not row then return notice(s,"No balls") end
  local Storage=require("src.core.game3.storage")
  local session,b=s.session,s.world.actors[2]
  if #session.party>=6 and not Storage.findOpenSlot(Storage.ensure(session)) then
    return notice(s,"Storage full")
  end
  sync(s)
  local t={mon=b.battler.mon,species=b.battler.species,type1=b.battler.type1,type2=b.battler.type2,status=Conditions.fieldStatus(b)}
  local st={wild=true,session=session,turn=1+math.floor(s.world.time/5),terrain="land"}
  if not Bag.remove(session.bag,row.id,1) then return notice(s,"No balls") end
  s.ballIndex=1
  if not Catch.tryCatch(row.id,t,st,session,Rng.Random) then return notice(s,"It broke free!") end
  t.mon.status=t.status
  local result=Catch.storeCaught(session,t,row.id)
  if not result.success then Bag.add(session.bag,row.id,1);return notice(s,"Storage full") end
  s.caught=result
  s.pause=.8
  notice(s,"Caught! "..result.location)
end
local function options(s)
  local rows={}
  for n,m in ipairs(s.party) do
    if n~=s.index and m.hp>0 and not Pokemon.isEgg(m) then
      rows[#rows+1]={slot=n,label="Switch: "..Pokemon.name(m.species).."  "..m.hp.." HP"}
    end
  end
  if s.wild then
    for j,b in ipairs(balls(s)) do
      rows[#rows+1]={ball=j,label=(b.name or tostring(b.id)).."  x"..b.qty}
    end
    rows[#rows+1]={run=true,label="Run away"}
  end
  rows[#rows+1]={label="Resume fight"}
  return rows
end
local buttons={"leftshoulder","rightshoulder","triggerleft","triggerright"}
local function update(s,dt)
  local i=s.game.input
  local w=s.world
  local a,b=w.actors[1],w.actors[2]
  if s.evolving then return end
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
  if s.caught then
    s.pause=s.pause-dt
    if s.pause<=0 then s.finish("catch") end
    return
  end
  if s.timer then
    s.timer=s.timer-dt
    if s.timer<=0 then s.notice,s.timer=nil,nil end
  end
  if w.winner then
    s.pause=(s.pause or .55)-dt
    if s.pause<=0 then s.pause=nil;advance(s) end
    return
  end
  if s.menu then
    if i:wasPressed("b") or i:wasPressed("start") then s.menu=nil;return end
    if i:wasPressed("right") or i:wasPressed("down") then s.cursor=s.cursor%#s.menu+1 end
    if i:wasPressed("left") or i:wasPressed("up") then s.cursor=(s.cursor-2)%#s.menu+1 end
    if i:wasPressed("a") then
      local row=s.menu[s.cursor]
      s.menu=nil
      if row.run then sync(s);return s.finish("run") end
      if row.ball then s.ballIndex=row.ball;return throw(s) end
      if row.slot then
        sync(s)
        s.index=row.slot
        s.participants[s.index]=true
        assert(build(s),"no space to switch")
      end
    end
    return
  end
  if i:wasPressed("start") then s.menu=options(s);s.cursor=1;return end
  if i:wasPressed("select") then s.choice=s.choice%#a.moves+1 end
  local function down(k)return i:isDown(k) and 1 or 0 end
  local input={mx=down("right")-down("left"),my=down("down")-down("up"),dodge=i:wasPressed("b")}
  if i:isDown("a") or i:wasPressed("a") then input.attack=a.moves[s.choice] end
  for j,k in ipairs(buttons) do s.held[k]=j==s.choice and input.attack~=nil end
  if s.hitLag>0 then s.hitLag=math.max(0,s.hitLag-dt);return end
  s.clock=s.clock+math.min(dt,.1)
  local tick=1/120
  while s.clock>=tick and not w.winner and s.hitLag<=0 do
    s.clock=s.clock-tick
    local ai=w.time>s.delay and Sim.ai(w,2) or {}
    Sim.step(w,tick,{input,ai})
    flames.update(s,tick,false)
    input.dodge=false
    Stamina.recover(a,tick,14)
    Stamina.recover(b,tick,14)
  end
end
local function prepare(g,o)
  require("src.core.game3.battle.moves").loadRomPack(o.cache)
  local s={game=g,session=o.session,gbaCanvas=true,party=o.playerParty,foes={},enemy=1,
    wild=o.wild,trainerId=o.trainerId,clock=0,hitLag=0,leveled={},learn={},total=0,ballIndex=1,participants={}}
  for i,m in ipairs(s.party) do
    if not Pokemon.isEgg(m) and m.hp>0 then
      if #moves(m)==0 then return end
      s.index=s.index or i
    end
  end
  if not s.index then return end
  s.participants[s.index]=true
  local policy=not o.wild and require("src.core.game3.battle.profile").get(o.session).trainerParty
  for _,row in ipairs(o.foe.party or {o.foe}) do
    local m=foe(row,nil,policy,o.wild)
    if o.wild then m.otId=o.session.trainerId or o.session.id;m.otSecretId=Catch.playerSecretId(o.session) end
    Exp.syncExpToLevel(m)
    if #moves(m)==0 then return end
    s.foes[#s.foes+1]=m
  end
  if not s.foes[1] or not build(s) then return end
  s.draw=draw
  s.update=update
  return s
end
return {prepare=prepare}

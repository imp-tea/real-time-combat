-- Smoke-test every distinct imported attack with its own caster, animation,
-- wind-up and release. See attacks.lua for pixel and timing assertions.
return function(game,U,out)
  local Bridge=require("src.core.game3.battle_bridge")
  local Pokemon=require("src.core.game3.pokemon")
  local Party=require("src.core.game3.party")
  local Types=require("src.core.game3.battle.types")
  require("src.ui.game3.map_name_popup").dismiss()
  local session=game.session
  assert(game.mods.exports.papermon and session.map=="FR_ROUTE_1")
  session.modData.field_rush=session.modData.field_rush or {}
  session.modData.field_rush.arenaMode="field"
  local function start(dex)
    session.party[1].hp=session.party[1].maxHp
    require("src.core.game3.rng").SeedRng(0x2026)
    assert(Bridge.startWild(nil,game,{species=assert(Pokemon.speciesFromNational(dex)),level=45},{}))
    local s=assert(out.active)
    for i=1,360 do
      if s.introPrompt then s.edges={dodge=true} end
      s:update(1/60)
      if s.world.time>0 then break end
    end
    assert(s.world.time>0 and not s.ground.layout)
    return s
  end
  local function finish(s)
    s.finish("run")
    for i=1,180 do if not out.active then break end;s:update(1/60) end
    assert(not out.active and not s.failed)
  end
  local initial=start(1)
  local library=initial.world.library
  local keys,names={},{}
  for key,r in pairs(library.moves) do
    local name=key:match("^%d%d%d:MOVE_(.+)$")
    if name and not r.labOnly and not r.borrowedFrom then
      if not keys[name] then names[#names+1]=name end
      if not keys[name] or key<keys[name] then keys[name]=key end
    end
  end
  finish(initial)
  table.sort(names)
  print("Catalog",#names);io.stdout:flush()
  local function cast(name,site,x,y)
    local key=keys[name]
    local dex=tonumber(key:sub(1,3))
    -- A wild opponent has no bench. Use a real player party for moves
    -- that call or switch to a reserve.
    local team=name=="ASSIST" or name=="HELPING_HAND" or name=="BATON_PASS"
    local party=session.party
    if team then
      session.party={}
      assert(Party.giveMon(session,Pokemon.speciesFromNational(dex),55))
      session.party[2]=party[2]
    end
    local s=start(team and 7 or dex)
    local w,stage=s.world,s.ground
    local a,b=w.actors[1],w.actors[2]
    if team then a,b=b,a end
    local r=assert(w.library.moves[key])
    assert(b.species==dex)
    local function place(actor,col)
      assert(stage.passable[(y-stage.oy/16)*stage.columns+col-stage.ox/16])
      actor.x,actor.y=(col+.5)*16-stage.ox,(y+.5)*16-stage.oy
    end
    local close=r.behavior.kind=="melee" or r.behavior.kind=="strike"
    place(b,x);place(a,x+(close and 1 or 3))
    b.facing,a.facing=2,6
    b.lockTarget,b.moves[1]=a.id,key
    b.stamina=b.maxStamina
    s.age=s.age+5
    -- Supply the prerequisites of conditional actions without bypassing
    -- their real canAttack, payment or targeting logic.
    b.hp=math.ceil(b.maxHP*.7)
    if name=="SLEEP_TALK" or name=="SNORE" then
      b.sleep=5;b.moves[2]="143:MOVE_TACKLE"
    elseif name=="MIRROR_MOVE" or name=="MIMIC" then
      local move=assert(w.metronomePool[1])
      a.lastReleasedMove=move
      b.mirrorMemory={key=move,time=w.time,source=a}
    elseif name=="PSYCH_UP" then w.mistyStats.set(a,"test",5,{stages={attack=2}})
    elseif name=="SPIT_UP" or name=="SWALLOW" then b.stockpile=2
    elseif name=="RECYCLE" then b.potionHeal=20
    elseif name=="CONVERSION" then b.lastDamageType=Types.ID.FIRE
    elseif name=="CONVERSION_2" then b.lastIncomingType=Types.ID.FIRE
    elseif name=="IMPRISON" then b.moves[2]=a.moves[1] end
    local before=w.beforeActorStep
    local attack
    w.beforeActorStep=function(actor,input,dt)
      for k in pairs(input) do input[k]=nil end
      if actor==b then
        input.aimx,input.aimy=a.x,a.y-8
        if not attack then input.attack=key end
        if r.tuning.channel then b.aiChannelHeld=true end
      end
      before(actor,input,dt)
    end
    local function draw(tag)
      s.paintCamera=nil
      if tag then
        assert(U.still(game,os.getenv("RTB_OUT").."/catalog/"..name:lower().."-"..site..tag..".png"))
      else game:draw() end
      assert(not s.failed and s.paintCamera and s.paintCamera.paper and s.paintCamera.depth,key.." lost depth")
    end
    for tick=1,360 do
      s:update(1/60)
      attack=attack or b.attack
      if not attack then
        print("REJECT",key,w.moveUnavailable(b,key))
        finish(s);session.party=party;return false
      end
      assert((attack.slotKey or attack.key)==key,key)
      if tick==1 then draw() end
      if attack.released or attack.age>=attack.release or b.attack~=attack then break end
      assert(tick<360,key.." never released")
    end
    for i=1,10 do s:update(1/60) end
    draw("")
    -- Delayed hits are still showing a targeting ring at release.
    if name=="FUTURE_SIGHT" or name=="DOOM_DESIRE" then
      local eye=assert(w.futureStrikes[1])
      for i=1,240 do
        if eye.armed then break end
        s:update(1/60)
      end
      assert(eye.armed,key.." did not activate")
      draw("-active")
    end
    finish(s)
    session.party=party
    print("CAST",key,site);io.stdout:flush()
    return true
  end
  local count=0
  for i,name in ipairs(names) do
    print("Staging",i,name);io.stdout:flush()
    if cast(name,"open",12,21) then count=count+1 end
    if cast(name,"trees",9,24) then count=count+1 end
  end
  assert(#names==353 and count==2*#names,count)
  print("PASS Papermon catalog",#names,count)
end

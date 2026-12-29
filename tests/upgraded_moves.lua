-- Run in a disposable encounter. Synchronize the release tick to check the
-- same cover, timing and recipient cases as Kanto Rush's battle_rules.lua.
return function(game,s,U)
  local w,g=s.world,s.surfaces
  local a,b=w.actors[1],w.actors[2]
  local kernel=assert(love.filesystem.load("mods/field_rush/kernel.lua"))()
  for id,scale in pairs(w.library.rescueScales) do kernel["data.species_scales"][tonumber(id)]=scale end
  local S,B,dt=kernel.sim,kernel.behaviors,1/120
  local tackle="019:MOVE_TACKLE"
  local x,y=g:center(g:index(a.x,a.y))
  assert(s.vfx.enabled and s.vfx.rally and s.vfx.guard)
  -- Isolate damage and delayed healing from randomly assigned passives.
  a.battler.customPassive,b.battler.customPassive=nil,nil
  b.battler.type1,b.battler.type2=0,0
  w.solidBodies,g.base={},{}
  local function reset(gap)
    a.x,a.y=x,y
    b.x,b.y=x+gap,y
    for _,actor in ipairs({a,b}) do
      actor.invulnerable,actor.hurt,actor.dodgeRecovery,actor.sleep=0,0,0,0
      actor.attack,actor.knockback,actor.lockTarget,actor.dodge=nil,nil,nil,nil
      actor.weaken,actor.weakenStages=0,nil
      actor.cooldowns,actor.stamina,actor.staminaDelay={},actor.maxStamina,0
      actor.manualAim=true
    end
    w.walls,w.projectiles,s.hitLag,s.hitFeedback={},{},0,nil
    s.vfx.trauma=0
  end
  local function prepare(key,gap)
    reset(gap)
    w.beams={}
    S.setSpecies(w,a,tonumber(key:sub(1,3)))
    a.statuses,b.statuses={},{}
    b.hp,b.maxHP=1000,1000
  end
  local function cast(actor,key,dir)
    if not S.attack(w,actor,key,actor.x+dir*100,actor.y+actor.emitterY,{}) then
      error(key.." rejected: "..tostring(w.moveUnavailable(actor,key) or s.notice))
    end
    local c=actor.attack
    c.age=c.release
    return c
  end
  local function windup(actor,key,dir,remaining)
    local c=cast(actor,key,dir)
    c.age=c.release-(remaining+dt)
    return c
  end
  do
    local dance,growth,bite="123:MOVE_SWORDS_DANCE","001:MOVE_GROWTH","041:MOVE_LEECH_LIFE"
    local oldCells,oldWebs,growing,spreadable=g.cells,g.webCount,g.growing,g.spreadable
    local hp,statsA,statsB,weather=a.hp,a.mistyStatContributions,b.mistyStatContributions,w.weather
    local function start(key,gap)
      prepare(key,gap or 56)
      a.hp,a.mistyStatContributions,b.mistyStatContributions=a.maxHP,{},{}
      g.cells,g.webCount,g.growing,g.spreadable,w.weather={},0,{},{},nil
    end
    local function release(key)
      local c=cast(a,key,1)
      S.step(w,dt,{})
      assert(c.released,key)
      return c
    end
    local function web(dx)
      local cell=g:at(a.x+dx,a.y)
      return cell and cell.web
    end
    start(dance)
    for _,dx in ipairs({-32,-24,16,24}) do g:webPatch(a.x+dx,a.y,1) end
    w.walls={{x=a.x+20,y=a.y-16,w=2,h=32}}
    local c=windup(a,dance,1,.2)
    S.step(w,dt,{})
    assert(not c.released and g.webCount==4)
    c.age=c.release
    S.step(w,dt,{})
    assert(web(-32) and not web(-24) and not web(16) and web(24) and g.webCount==2)
    assert(w.mistyStats.stage(a,"attack")==2)
    start(dance)
    b.statuses.snatch={remaining=2}
    g:webPatch(a.x,a.y,1);g:webPatch(b.x,b.y,1)
    assert(release(dance).supportRecipient==b and web(0) and not web(56))
    assert(w.mistyStats.stage(b,"attack")==2 and w.mistyStats.stage(a,"attack")==0)

    start(growth)
    local team=a.team or a.id
    local function plant(dx,owner)
      local i=g:index(a.x+dx,a.y)
      local cell=g:cell(i,true)
      cell.seedTeam=owner.team or owner.id
      g.growing[i],g.spreadable[i]=1,true
      return cell
    end
    local own,enemy,far,blocked=plant(-16,a),plant(0,b),plant(-40,a),plant(24,a)
    w.walls={{x=a.x+12,y=a.y-16,w=2,h=32}}
    w.weather={name="sun",duration=6,remaining=6}
    release(growth)
    assert(own.grassTeam==team and not own.seedTeam and not own.wet)
    assert(g:at(a.x-24,a.y).grassTeam==team and not g.spreadable[g:index(a.x-16,a.y)])
    assert(enemy.seedTeam and far.seedTeam and blocked.seedTeam)
    assert(w.mistyStats.stage(a,"attack")==1 and w.mistyStats.stage(a,"spAtk")==1)
    start(growth)
    local stolen=plant(56,b)
    b.statuses.snatch={remaining=2}
    assert(release(growth).supportRecipient==b and stolen.grassTeam==(b.team or b.id))
    assert(w.mistyStats.stage(b,"spAtk")==1 and w.mistyStats.stage(b,"attack")==0)

    -- The two motes signify an actual heal, including a capped heal.
    -- Neither a full-health hit nor a miss should send them back.
    local function drains()
      local count=0
      for _,e in ipairs(s.vfx.bug) do if e.drain then count=count+1 end end
      return count
    end
    for _,gap in ipairs({24,80}) do
      start(bite,gap)
      local before=drains()
      release(bite)
      assert((b.hp<1000)==(gap==24) and drains()==before)
    end
    start(bite,24)
    a.hp=a.maxHP-1
    local before=drains()
    release(bite)
    assert(b.hp<=998 and a.hp==a.maxHP and drains()==before+1)
    a.hp,a.mistyStatContributions,b.mistyStatContributions,w.weather=hp,statsA,statsB,weather
    g.cells,g.webCount,g.growing,g.spreadable=oldCells,oldWebs,growing,spreadable
    print("PASS Swords Dance clears exposed webs, Growth spreads allied seeds, Snatch and Leech Life healing cues")
  end
  do
    local sun,refresh="196:MOVE_MORNING_SUN","222:MOVE_REFRESH"
    local rest,wish,recycle="143:MOVE_REST","175:MOVE_WISH","137:MOVE_RECYCLE"
    local hp,potion,cells,weather=a.hp,a.potionHeal,g.cells,w.weather
    local function start(key)
      prepare(key,60)
      a.hp,g.cells,w.weather=math.floor(a.maxHP*.25),{},nil
      return a.hp
    end
    local function release(key)
      local c=cast(a,key,1)
      S.step(w,dt,{})
      assert(c.released,key)
      return c
    end
    local function block()
      w.walls={{x=a.x+5,y=a.y-16,w=2,h=32}}
    end
    local before=start(sun)
    w.weather={name="rain",duration=6,remaining=6}
    g:depositSludge(a.x-24,a.y,1,b)
    for _,dx in ipairs({-32,-24,0,16}) do g:freeze(a.x+dx,a.y,1,b) end
    block()
    local c=windup(a,sun,1,.1)
    S.step(w,dt,{})
    assert(g:iceAt(a.x,a.y) and a.hp==before)
    c.age=c.release
    S.step(w,dt,{})
    local edge=g:at(a.x-24,a.y)
    assert(c.released and a.hp==before+math.floor(.25*a.maxHP))
    assert(g:wetAt(a.x,a.y) and edge.wet and edge.sludge and not edge.ice and not edge.frostUntil)
    assert(g:iceAt(a.x-32,a.y) and g:iceAt(a.x+16,a.y))

    start(refresh)
    for _,dx in ipairs({-16,-8,0,8}) do g:depositSludge(a.x+dx,a.y,1,b,w.time+1,87) end
    g:freeze(a.x-8,a.y,1)
    block()
    B.status(a,{status='burn',status_duration=2},w,b)
    B.status(a,{status='slow',status_duration=2,status_multiplier=.5},w,b)
    assert(a.statuses.burn and a.statuses.slow)
    release(refresh)
    assert(not a.statuses.burn and a.statuses.slow and not g:at(a.x,a.y))
    for _,dx in ipairs({-16,-8,8}) do assert(g:at(a.x+dx,a.y).sludge) end

    local notify,events=w.onDelayedHeal,{}
    w.onDelayedHeal=function(target,n,amount)
      events[#events+1]={target,n,amount}
      if notify then notify(target,n,amount) end
    end
    before=start(rest)
    release(rest)
    assert(a.restPending and #events==0)
    B.wakeOnHit(a)
    S.step(w,dt,{})
    assert(a.hp==before and not a.restPending and #events==0)
    before=start(rest)
    release(rest)
    a.sleep=dt
    S.step(w,dt,{})
    assert(not a.restPending and #events==1 and events[1][2]=="REST" and events[1][3]==math.floor(.5*a.maxHP))
    assert(a.hp==before+events[1][3])
    before=start(wish)
    release(wish)
    assert(w.wishRemaining(a)>1.9 and a.hp==before and #events==1)
    for _=1,245 do S.step(w,dt,{}) end
    assert(w.wishRemaining(a)==0 and #events==2 and events[2][1]==a and events[2][2]=="WISH")
    assert(events[2][3]==math.floor(.25*a.maxHP) and a.hp==before+events[2][3],
      ("Wish healed %d, HP %d -> %d/%d"):format(events[2][3],before,a.hp,a.maxHP))
    w.onDelayedHeal=notify
    before=start(recycle)
    a.potionHeal=a.maxHP
    local used=release(recycle)
    assert(not a.potionHeal and used.recycledHP==math.floor(.15*a.maxHP) and a.hp==before+used.recycledHP)
    a.hp,a.potionHeal,g.cells,w.weather=hp,potion,cells,weather
    print("PASS Morning Sun thaw and Refresh cleanup respect cover, Rest and Wish timing, Recycle cap")
  end
  do
    local curl,roll="074:MOVE_DEFENSE_CURL","074:MOVE_ROLLOUT"
    local previous,events=w.onGuardTrigger,{}
    w.onGuardTrigger=function(target,foe,name,c)
      events[#events+1]=name
      if previous then previous(target,foe,name,c) end
    end
    for i,key in ipairs({"007:MOVE_PROTECT","107:MOVE_DETECT","148:MOVE_SAFEGUARD"}) do
      prepare(key,28)
      cast(a,key,1)
      S.step(w,dt,{})
      assert(#events==i-1)
      if i==3 then
        assert(not B.status(a,{status="numb",status_duration=5},w,b) and not a.statuses.numb)
      else
        local strike={key=tackle,id=w.nextAttack,dx=-1,dy=0}
        assert(not S.hitConnects(w,b,a,w.library.moves[tackle],strike))
        if i==2 then assert(not a.statuses.detect and a.dodge);a.dodge=nil end
      end
      assert(#events==i and events[i]==key:match("MOVE_(.+)$"),key)
    end
    w.onGuardTrigger=previous

    -- Defense Curl and Harden use the same stat slot. Only a live curl
    -- powers the opener. Spending a boosted roll still advances one step.
    local O=w.oContactMoves
    local function defense(key,snatch)
      prepare(key,52)
      if snatch then b.statuses.snatch={remaining=2} end
      cast(a,key,1)
      S.step(w,dt,{})
    end
    defense("011:MOVE_HARDEN")
    assert(a.statuses.defense_up and O.rollPower(1,a,w)==12)
    defense(curl,true)
    assert(O.rollPower(1,a,w)==12 and O.rollPower(1,b,w)==24)
    defense(curl)
    assert(O.rollPower(1,a,w)==24 and w.rolloutNext(a)==1)
    w.mistyStats.haze(w,a)
    assert(O.rollPower(1,a,w)==12)
    defense(curl)
    a.statuses.defense_up.remaining=dt
    S.step(w,dt,{})
    assert(O.rollPower(1,a,w)==12)
    defense(curl)
    b.x=a.x+96
    for i,power in ipairs({24,24,48,96,192}) do
      reset(96)
      local c=cast(a,roll,1)
      S.step(w,dt,{})
      assert(c.rolloutUse==i and c.mistyNativePower==power and not c.hadHit)
    end
    assert(w.rolloutNext(a)==1)
    print("PASS guards react on contact, Snatch transfers Defense Curl and only Rollout's opener gains power")
  end
  do
    local key="129:MOVE_SPLASH"
    local oldCells,oldBase,oldMud=g.cells,g.base,w.mudPatches
    local ix,iy=a.splashInputX,a.splashInputY
    for _,launch in ipairs({"puddle","water","dry","ice","mud","interrupted"}) do
      g.cells,g.base,w.mudPatches={},{},{}
      prepare(key,82)
      local x,y=a.x,a.y
      local origin=g:index(x,y)
      if launch=="water" then g.base[origin]="water"
      elseif launch~="dry" then
        g:wet(x,y,1)
        if launch=="ice" then g:cell(origin,true).ice=true end
        if launch=="mud" then w.mudPatches={{x=x,y=y,radius=8,age=0,pulse=0}} end
      end
      local wet=launch=="puddle" or launch=="water"
      a.splashInputX,a.splashInputY=1,0
      cast(a,key,1)
      S.step(w,dt,{})
      assert(a.splashHop and not g:wetAt(x+16,y),launch)
      -- Check takeoff once. Losing the puddle in midair should not dry out the hop.
      g.cells[origin]=nil
      if launch=="interrupted" then B.interrupt(a) end
      for _=1,26 do S.step(w,dt,{}) end
      assert(not a.splashHop and (g:wetAt(x+16,y) or false)==wet,launch)
      assert(not g:wetAt(x+32,y) and b.hp==1000,launch)
    end
    g.cells,g.base,w.mudPatches=oldCells,oldBase,oldMud
    a.splashInputX,a.splashInputY=ix,iy
    print("PASS Splash carries water only from a wet takeoff to a completed landing")
  end

  -- Exercise every new renderer on an actual learned recipe. Sample the
  -- windup, release and follow-through while the field scene is active.
  local moves={
    "SWORDS_DANCE GROWTH BELLY_DRUM BULK_UP AGILITY FOCUS_ENERGY CALM_MIND COSMIC_POWER",
    "RECOVER SOFTBOILED MORNING_SUN MOONLIGHT REFRESH REST WISH RECYCLE",
    "PROTECT DETECT COUNTER MIRROR_COAT BARRIER REFLECT LIGHT_SCREEN SAFEGUARD",
    "HARDEN DEFENSE_CURL AMNESIA MEDITATE SHARPEN RAGE MINIMIZE TELEPORT",
    "LEER GLARE SCARY_FACE MEAN_LOOK FORESIGHT TICKLE YAWN WHIRLWIND",
    "ATTRACT CHARM LOVELY_KISS SWEET_KISS SWAGGER SWEET_SCENT SMOKESCREEN FLASH",
    "BLOCK DISABLE ENCORE IMPRISON LOCK_ON MIND_READER ODOR_SLEUTH PSYCH_UP",
    "CAMOUFLAGE DOUBLE_TEAM ENDURE SUBSTITUTE PAIN_SPLIT PERISH_SONG CURSE SPLASH",
  }
  local byName={}
  for key,r in pairs(w.library.moves) do
    local name=key:match(":MOVE_(.+)$")
    if name and not r.borrowedFrom and (not byName[name] or key<byName[name]) then byName[name]=key end
  end
  local count=0
  for _,group in ipairs(moves) do
    for name in group:gmatch("%S+") do
      local key=assert(byName[name],name)
      local cue=assert(s.audio.auto:profile(key),key)
      assert(cue.status=="curated_next_wave" and cue.release,key)
      prepare(key,24)
      w.zones,w.effects={},{}
      a.hp,a.moves,a.restPending,a.substitute=math.floor(a.maxHP*.8),{key},nil,nil
      -- Lock-On requires a target. Imprison needs a shared move and a
      -- second move the opponent can still use after the seal.
      a.lockTarget=b.id
      if name=="IMPRISON" then
        a.moves[2]=tackle
        b.moves={tackle,"025:MOVE_QUICK_ATTACK"}
      end
      a.mistyStatContributions,b.mistyStatContributions={},{}
      if name=="PSYCH_UP" then
        w.mistyStats.set(b,"test",7,{stages={attack=2}})
        assert(w.mistyStats.stage(b,"attack")==2)
      end
      a.potionHeal=name=="RECYCLE" and 20 or nil
      local c=cast(a,key,1)
      c.age=c.release*.65
      game:draw()
      c.age=c.release
      for tick=1,42 do
        S.step(w,dt,{})
        s.vfx:update(dt)
        if tick==2 or tick==16 or tick==40 then
          s.audio:sync()
          game:draw()
          assert(not s.failed and not s.closed,key.." "..tostring(s.failed))
        end
      end
      assert(c.released,key)
      if name=="PSYCH_UP" then assert(w.mistyStats.stage(a,"attack")==2) end
      count=count+1
    end
  end
  assert(count==64)
  print("PASS 64 upgraded move casts, renderers and audio profiles")
end

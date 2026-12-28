-- Run against the installed kernel. Keep the fixture's HP/stats and switch
-- PMD bodies to exercise the actual move recipes, cues and renders.
return function(game,s,U)
  local w=s.world
  local a,b=w.actors[1],w.actors[2]
  local kernel=assert(love.filesystem.load("mods/field_rush/kernel.lua"))()
  for id,scale in pairs(w.library.rescueScales) do kernel["data.species_scales"][tonumber(id)]=scale end
  local S,B=kernel.sim,kernel.behaviors
  local x,y=a.x,a.y
  local oldMoves,oldHP,terrain=a.moves,a.hp,s.terrain
  local function reset(key)
    for _=1,300 do
      if not a.attack and not a.knockback and s.hitLag<=0 then break end
      U.wait(1)
    end
    assert(not a.attack and not s.closed and not s.failed,key)
    S.setSpecies(w,a,tonumber(key:sub(1,3)))
    a.x,a.y,a.moves,a.hp,a.hurt=x,y,{key},a.maxHP,0
    a.stamina,a.cooldowns[key],a.invulnerable=a.maxStamina,0,0
    b.x,b.y,b.hp,b.sleep,b.invulnerable,b.knockback=x+22,y,b.maxHP,30,0,nil
  end
  local function start(key)
    assert(S.attack(w,a,key,b.x,b.y),key)
    assert(a.stamina<a.maxStamina and a.cooldowns[key]>0,key)
    return assert(a.attack)
  end
  local function released(c)
    for _=1,300 do if c.released then break end;U.wait(1) end
    assert(c.released and not s.failed and not s.closed,c.key)
  end
  local function hit(key)
    local c={key=key,id=w.nextAttack,dx=-1,dy=0,facing=6,age=0,release=0,released=true,hit={}}
    w.nextAttack=w.nextAttack+1
    a.invulnerable=0
    assert(S.hit(w,b,a,w.library.moves[key],a.x,a.y,c,1,nil,nil,{confirmed=true}),key)
  end
  -- No eligible teammate means no roll, no payment and no cooldown.
  local assist="300:MOVE_ASSIST"
  reset(assist)
  local party=s.party
  s.party={party[1],{isEgg=true,species=412}}
  local rng=w.rngState
  assert(not S.attack(w,a,assist,b.x,b.y))
  assert(a.stamina==a.maxStamina and a.cooldowns[assist]==0 and w.rngState==rng)
  s.party=party
  local options=w.assistOptions(a)
  assert(options[1]=="257:MOVE_BLAZE_KICK" and #options>1)
  w.rngState=1
  local c=start(assist)
  assert(c.slotKey==assist and c.key:match(":MOVE_BLAZE_KICK$"),c.key)
  released(c)
  U.wait(48)
  assert(b.hp<b.maxHP and a.lastReleasedMove==assist and not a.cooldowns[c.key])
  assert(a.moves[1]==assist and w.library.moves[c.key].body_clip==w.library.moves[assist].body_clip)
  print("PASS Assist")
  local coat="325:MOVE_MAGIC_COAT"
  reset(coat)
  released(start(coat))
  assert(a.statuses.magic_coat)
  hit("001:MOVE_TACKLE")
  assert(a.hp<a.maxHP and a.statuses.magic_coat)
  local late=w.time+4.6
  for _=1,800 do if w.time>=late then break end;U.wait(1) end
  assert(w.time>=late and a.statuses.magic_coat,"Magic Coat ended early")
  b.statuses.magic_coat={remaining=5}
  a.weaken,b.weaken=0,0
  hit("001:MOVE_GROWL")
  assert(not a.statuses.magic_coat and b.statuses.magic_coat and a.weaken==0 and b.weaken>0)
  b.statuses.magic_coat=nil
  hit("001:MOVE_GROWL")
  assert(a.weaken>0)
  reset(coat)
  released(start(coat))
  local expires=w.time+5.1
  for _=1,900 do if w.time>=expires then break end;U.wait(1) end
  assert(not a.statuses.magic_coat,"Magic Coat duration")
  print("PASS Magic Coat")
  local bide="258:MOVE_BIDE"
  reset(bide)
  released(start(bide))
  local stance=assert(a.statuses.bide)
  local started=w.time
  assert(stance.remaining>1.9 and stance.remaining<=2)
  assert(B.blocked(a,"move") and B.blocked(a,"attack") and B.blocked(a,"dodge"))
  local function waitUntil(t)
    for _=1,900 do
      if not a.statuses.bide or stance.remaining<=2-t then return end
      U.wait(1)
    end
    error("Bide stalled")
  end
  hit("001:MOVE_TACKLE")
  local lost=a.maxHP-a.hp
  assert(lost>0 and stance.lost==lost)
  S.periodicDamage(w,b,a,1,"burn")
  waitUntil(1)
  assert(a.statuses.bide and b.hp==b.maxHP and stance.lost==lost)
  local before=a.hp
  hit("001:MOVE_TACKLE")
  lost=lost+before-a.hp
  assert(stance.lost==lost and before>a.hp)
  waitUntil(1.9)
  assert(a.statuses.bide and b.hp==b.maxHP)
  waitUntil(2.1)
  assert(not a.statuses.bide and not b.statuses.bide and b.maxHP-b.hp==2*lost,tostring(b.maxHP-b.hp).." vs "..2*lost)
  assert(math.abs(w.time-started-2)<.1,"Bide duration")
  print("PASS Bide",lost,b.maxHP-b.hp)
  reset(bide)
  released(start(bide))
  stance=assert(a.statuses.bide)
  waitUntil(2.1)
  assert(not a.statuses.bide and b.hp==b.maxHP,"Bide must not reuse old damage")
  local key="270:MOVE_NATURE_POWER"
  local calls={"STUN_SPORE","RAZOR_LEAF","EARTHQUAKE","HYDRO_PUMP","SURF","BUBBLEBEAM",
    "ROCK_SLIDE","SHADOW_BALL","SWIFT","SWIFT"}
  assert(w.natureMove(a))
  for i,move in ipairs(calls) do
    reset(key)
    s.terrain=i-1
    local cast=start(key)
    assert(cast.slotKey==key and cast.key:match(":MOVE_"..move.."$"),cast.key)
    released(cast)
    U.wait(50)
    assert(a.lastReleasedMove==key and not a.cooldowns[cast.key],move)
    if move=="BUBBLEBEAM" then assert(cast.shots==3 and cast.channelStopped) end
    assert(not s.failed and not s.closed,move)
    print("Nature Power",i-1,move)
  end
  reset("254:MOVE_LEAF_BLADE")
  s.terrain,a.moves,a.hp=terrain,oldMoves,oldHP
  print("PASS Nature Power")
end
